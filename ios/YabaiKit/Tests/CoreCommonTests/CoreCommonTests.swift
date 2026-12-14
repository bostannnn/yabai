import CoreModel
import Foundation
import Testing

@testable import CoreCommon

struct TaskScopeTests {
  @Test("cancellation reaches running tasks and later launches start cancelled")
  func cancellation() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let started = CurrentValueFlow(false)
    let observed = CurrentValueFlow(false)
    let task = scope.launch {
      started.set(true)
      do { try await Task.sleep(for: .seconds(30)) } catch {
        observed.set(Task.isCancelled)
        throw error
      }
    }
    _ = try await firstValue(started) { $0 }
    scope.cancel()
    #expect(try await firstValue(observed) { $0 })
    _ = await task.result
    let later = CurrentValueFlow(false)
    let cancelledLaunch = scope.launch { later.set(Task.isCancelled) }
    try await cancelledLaunch.value
    #expect(later.value)
    #expect(scope.trackedTaskCount == 0)
  }
  @Test("a cancellation handler can launch on the scope it is being cancelled by (review P2)")
  func cancellationHandlerCanReenterScope() async throws {
    let scope = TaskScope()
    let ready = CurrentValueFlow(false)
    let returned = CurrentValueFlow(false)
    let reentered = CurrentValueFlow(false)
    let task = scope.launch {
      try await withTaskCancellationHandler {
        ready.set(true)
        try await Task.sleep(for: .seconds(30))
      } onCancel: {
        scope.launch { reentered.set(Task.isCancelled) }
        returned.set(true)
      }
    }
    _ = try await firstValue(ready) { $0 }
    scope.cancel()
    #expect(returned.value)
    _ = await task.result
    #expect(try await firstValue(reentered) { $0 })
  }
  @Test("finished tasks are forgotten, including failed tasks")
  func forgotten() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    for _ in 0..<100 { try await scope.launch {}.value }
    _ = await scope.launch { throw TestFailure.unsupported }.result
    #expect(scope.trackedTaskCount == 0)
  }
}

struct UserDefaultsPreferencesDataStoreTests {
  @Test(
    "edits reach existing and new collectors, removed keys disappear, and suite instances share writes"
  )
  func observationAndPersistence() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let first = fixture.dataStore
    let second = fixture.dataStore
    let snapshots = CurrentValueFlow<[PreferencesSnapshot]>([])
    let collector = fixture.scope.launch {
      for try await snapshot in second.data { snapshots.update { $0.append(snapshot) } }
    }
    _ = try await firstValue(snapshots) { $0.count == 1 }
    try await first.edit {
      $0["name"] = .string("Sepia")
      $0["enabled"] = .boolean(true)
    }
    let seen = try await firstValue(snapshots) { $0.count == 2 }
    #expect(seen.last?.string("name") == "Sepia")
    #expect(seen.last?.boolean("enabled") == true)
    #expect(
      try await firstValue(first.data) { $0.string("name") == "Sepia" }.boolean("enabled") == true)
    try await second.edit { $0["name"] = nil }
    let removed = try await firstValue(snapshots) { $0.count == 3 }
    #expect(removed.last?.string("name") == nil)
    #expect(
      try await firstValue(first.data) { $0.string("name") == nil }.boolean("enabled") == true)
    fixture.scope.cancel()
    _ = await collector.result
  }
  @Test("persistent snapshots retain insertion order and literal key identity")
  func literalOrderedKeys() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    try await fixture.dataStore.edit {
      $0["z"] = .string("first")
      $0["é"] = .string("composed")
      $0["e\u{301}"] = .boolean(true)
      $0["a"] = .string("last")
    }
    let snapshot = try await firstValue(fixture.dataStore.data) { _ in true }
    #expect(snapshot.values.keys.map(textKey) == ["z", "é", "e\u{301}", "a"].map(textKey))
    #expect(snapshot.string("é") == "composed")
    #expect(snapshot.boolean("e\u{301}") == true)
  }
  @Test("simultaneous edits on one suite are serialized without losing keys")
  func serializedEdits() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let first = fixture.dataStore
    let second = fixture.dataStore
    try await withThrowingTaskGroup(of: Void.self) { group in
      for index in 0..<30 {
        group.addTask {
          try await (index.isMultiple(of: 2) ? first : second).edit {
            $0["key\(index)"] = .boolean(true)
          }
        }
      }
      try await group.waitForAll()
    }
    #expect(try await firstValue(first.data) { $0.values.count == 30 }.values.count == 30)
  }
  @Test("a failed edit is atomic and never notifies observers")
  func failedEdit() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = fixture.dataStore
    do {
      try await store.edit {
        $0["name"] = .string("discard")
        throw TestFailure.unsupported
      }
      Issue.record("Expected the mutation to throw")
    } catch TestFailure.unsupported {}
    #expect(try await firstValue(store.data) { _ in true }.values.isEmpty)
  }
  @Test("a reopened suite reads persisted values after all earlier stores are released")
  func reopenedSuite() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    try await fixture.dataStore.edit { $0["saved"] = .string("Dusk") }
    #expect(try await firstValue(fixture.dataStore.data) { _ in true }.string("saved") == "Dusk")
  }
  @Test("non-IO errors terminate observation without retry")
  func nonIOError() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let received = CurrentValueFlow(0)
    let task = scope.launch {
      try await collectPreferences(dataStore: data, ioRetryDelayMillis: 0) { _ in
        received.update { $0 += 1 }
      }
    }
    _ = try await firstValue(data.collections) { $0 == 1 }
    data.fail(TestFailure.unsupported)
    do {
      try await task.value
      Issue.record("Expected non-IO failure")
    } catch TestFailure.unsupported {}
    #expect(data.collections.value == 1)
    #expect(received.value == 0)
  }
}
