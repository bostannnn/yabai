import AppCore
import CoreModel
import Testing

@testable import CoreCommon

@MainActor struct RemoteSourceConnectionRegressionTest {
  @Test func cancelledLibraryLookupKeepsObservingLogoutAndClearsLibraries() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    f.libraries.beforeRead.withLock { $0 = { throw CancellationError() } }
    let controller = f.factory.create(f.kavita)
    let observation = Task.immediate {
      try await controller.observeStoredSession(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    defer { observation.cancel(); f.scope.cancel() }
    // Let the lookup exit independently. Only the listener should remain in the scope.
    try await libraryWait { f.libraries.reads.withLock { $0 } == 1 && f.scope.trackedTaskCount <= 1 }
    #expect(f.state.connection(.KAVITA).hasStoredSession)
    #expect(f.state.connection(.KAVITA).backupBaseUrl == "https://backup.kavita.example")
    controller.form.update(f.updateState) { $0.availableLibraries = [comicsLibrary] }
    f.kavita.typedSessionFlow.set(nil)
    try await libraryWait { !f.state.connection(.KAVITA).hasStoredSession || f.scope.trackedTaskCount == 0 }
    #expect(!f.state.connection(.KAVITA).hasStoredSession)
    #expect(f.state.connection(.KAVITA).availableLibraries.isEmpty)
    observation.cancel()
    _ = await observation.result
    try await f.drain()
  }

  @Test func scopeCancellationDuringLookupCleanupDiscardsQueuedLogout() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    let reading = ReaderTestGate(), cleaning = ReaderTestGate(), release = ReaderTestGate()
    // Cleanup must remain suspended even though the lookup itself is already cancelled.
    let cleanup = Task { try await release.wait() }
    f.libraries.beforeRead.withLock { work in
      work = {
        reading.open()
        do {
          try await Task.sleep(for: .seconds(5))
        } catch {
          cleaning.open()
          try await cleanup.value
          throw error
        }
      }
    }
    let controller = f.factory.create(f.kavita)
    let observation = Task.immediate {
      try await controller.observeStoredSession(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    defer { release.open(); observation.cancel(); f.scope.cancel() }
    try await libraryWait { reading.opened.value }
    f.kavita.typedSessionFlow.set(nil)
    try await libraryWait { cleaning.opened.value }
    let before = f.published.count
    f.scope.cancel()
    release.open()
    _ = await observation.result
    try await f.drain()
    #expect(f.published.count == before)
    #expect(f.state.connection(.KAVITA).hasStoredSession)
  }

  @Test func mainActorProgressSurvivesScopeCancellationInSameTurn() async throws {
    let f = RemoteSourceTestFixture()
    f.kavita.mainActorProgress.withLock { report in
      report = { onProgress in
        onProgress(.init(message: "Reading progress", fraction: 0.6))
        let current = f.state.connection(.KAVITA)
        f.scope.cancel()
        #expect(current.syncProgressLabel == "Reading progress")
        #expect(current.syncProgressFraction == 0.6)
      }
    }
    defer { f.kavita.mainActorProgress.withLock { $0 = nil } }
    f.factory.create(f.kavita).refresh(
      stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    let final = f.state.connection(.KAVITA)
    #expect(final.syncProgressLabel == "Reading progress")
    #expect(final.syncProgressFraction == 0.6)
    #expect(final.isConnecting && final.activeAction == .sync && !final.isError)
  }

  @Test func successfulRetryAfterRenewalLogoutAndRestoreClearsSignInErrorWithoutEdits() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    defer { f.scope.cancel() }
    for remote in [f.kavita, f.grimmory] {
      let source = remote.sourceType
      let controller = f.factory.create(remote)
      let observation = Task.immediate {
        try await controller.observeStoredSession(
          scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
      }
      defer { observation.cancel() }
      func signIn() async throws {
        let job = try #require(controller.connect(
          stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope))
        try await job.value
      }
      remote.failed.withLock { $0 = true }
      try await signIn()
      #expect(f.state.connection(source).isError)
      var renewed = try #require(remote.typedSessionFlow.value)
      renewed.displayName = "Renewed"
      remote.typedSessionFlow.set(renewed)
      try await libraryWait { f.state.connection(source).displayName == "Renewed" }
      remote.typedSessionFlow.set(nil)
      try await libraryWait { !f.state.connection(source).hasStoredSession }
      remote.typedSessionFlow.set(renewed)
      try await libraryWait { f.state.connection(source).hasStoredSession }
      #expect(f.state.connection(source).isError)
      remote.failed.withLock { $0 = false }
      try await signIn()
      let result = f.state.connection(source)
      #expect(result.message == "Connected")
      #expect(!result.isError, "Successful retry for \(source)")
      #expect(result.hasStoredSession && result.password.isEmpty)
      #expect(!result.isConnecting && result.activeAction == nil)
      observation.cancel()
      _ = await observation.result
    }
  }
}
