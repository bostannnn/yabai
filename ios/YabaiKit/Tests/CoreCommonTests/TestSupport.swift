import CoreCommon
import CoreModel
import Foundation
import Synchronization
import Testing

enum TestFailure: Error { case timeout, ended, unsupported }

func firstValue<Value: Equatable & Sendable>(
  _ flow: CurrentValueFlow<Value>, where predicate: @escaping @Sendable (Value) -> Bool
) async throws -> Value {
  try await firstValue(flow.flow, where: predicate)
}

func firstValue<Value: Sendable>(
  _ flow: ModelFlow<Value>, where predicate: @escaping @Sendable (Value) -> Bool
) async throws -> Value {
  try await withThrowingTaskGroup(of: Value.self) { group in
    group.addTask {
      for try await value in flow { if predicate(value) { return value } }
      throw TestFailure.ended
    }
    group.addTask {
      try await Task.sleep(for: .seconds(3))
      throw TestFailure.timeout
    }
    defer { group.cancelAll() }
    guard let value = try await group.next() else { throw TestFailure.ended }
    return value
  }
}

struct StoreFixture: Sendable {
  let suiteName = "slice12.tests.\(UUID().uuidString)"
  let scope = TaskScope()
  var dataStore: UserDefaultsPreferencesDataStore {
    UserDefaultsPreferencesDataStore(suiteName: suiteName)
  }
  var startup: UserDefaultsStartupPreferences {
    UserDefaultsStartupPreferences(suiteName: suiteName + ".startup")
  }
  func clean() {
    scope.cancel()
    UserDefaults.standard.removePersistentDomain(forName: suiteName)
    UserDefaults.standard.removePersistentDomain(forName: suiteName + ".startup")
  }
}

/// Replay-one flow with an explicit failure gate, so tests observe fallback before recovery.
final class FlowBackedPreferencesDataStore: PreferencesDataStore {
  private struct State {
    var snapshot: PreferencesSnapshot?
    var observers: [UUID: AsyncThrowingStream<PreferencesSnapshot, any Error>.Continuation] = [:]
  }
  private let state = Mutex(State())
  let collections = CurrentValueFlow(0)
  var data: ModelFlow<PreferencesSnapshot> {
    ModelFlow { [self] in
      AsyncThrowingStream { continuation in
        let id = UUID()
        state.withLock {
          $0.observers[id] = continuation
          if let snapshot = $0.snapshot { continuation.yield(snapshot) }
        }
        continuation.onTermination = { [weak self] _ in
          self?.state.withLock { $0.observers[id] = nil }
        }
        collections.update { $0 += 1 }
      }
    }
  }
  func emit(_ snapshot: PreferencesSnapshot) {
    state.withLock {
      $0.snapshot = snapshot
      for observer in $0.observers.values { observer.yield(snapshot) }
    }
  }
  func fail(_ error: any Error = PreferencesIOError()) {
    let observers = state.withLock {
      let observers = Array($0.observers.values)
      $0.observers.removeAll()
      $0.snapshot = nil
      return observers
    }
    for observer in observers { observer.finish(throwing: error) }
  }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    try state.withLock {
      var mutable = MutablePreferences($0.snapshot ?? PreferencesSnapshot())
      try mutation(&mutable)
      $0.snapshot = mutable.snapshot
      for observer in $0.observers.values { observer.yield(mutable.snapshot) }
    }
  }
}
