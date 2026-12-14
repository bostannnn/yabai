import AppCore
import CoreModel
import Foundation
import Testing

@MainActor struct RemoteSourceConnectionAddedTest {
  @Test func addedBothFormsKeepPrimaryAndBackupAndOnlyAccountEditsClearLibraries() throws {
    let f = RemoteSourceTestFixture(backup: true)
    for (source, remote) in f.sources {
      let session = try #require(remote.sessionFlow.value)
      let backup = try #require(session.backupBaseUrl)
      var current = f.state.connection(source)
      #expect(current.baseUrl == session.baseUrl)
      #expect(current.backupBaseUrl == backup)
      current.availableLibraries = [source == .KAVITA ? comicsLibrary : booksLibrary]
      current.isError = true
      current.message = "Previous error"
      current.activeAction = .sync
      f.state = f.state.withConnection(source, current)
      try f.coordinator.onServerDisplayNameChanged(
        source: source, displayName: "Home", updateState: f.updateState)
      let edited = f.state.connection(source)
      #expect(edited.message == nil && !edited.isError && edited.activeAction == nil)
      #expect(edited.availableLibraries == current.availableLibraries)
      #expect(edited.hasStoredSession)
      try f.coordinator.onServerPasswordChanged(source: source, password: "changed", updateState: f.updateState)
      #expect(f.state.connection(source).availableLibraries == current.availableLibraries)
      try f.coordinator.onServerBackupBaseUrlChanged(
        source: source, backupBaseUrl: "https://new.example", updateState: f.updateState)
      #expect(f.state.connection(source).availableLibraries.isEmpty)
      #expect(f.state.connection(source).baseUrl == session.baseUrl)
      #expect(f.state.connection(source).hasStoredSession)
      try f.coordinator.onServerUsernameChanged(source: source, username: "guest", updateState: f.updateState)
      #expect(!f.state.connection(source).hasStoredSession)
    }
  }

  @Test func addedBothControllersCarryBackupAndRejectOverlappingSignInAndSync() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    for remote in [f.kavita, f.grimmory] {
      let controller = f.factory.create(remote)
      controller.connect(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
      controller.connect(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
      controller.refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
      #expect(f.state.connection(remote.sourceType).activeAction == .connect)
      try await f.drain()
      let request = try persistenceSingle(remote.requests(.connect))
      #expect(request.baseUrl == remote.sessionFlow.value?.baseUrl)
      #expect(request.backupBaseUrl == remote.sessionFlow.value?.backupBaseUrl)
      #expect(remote.requests(.sync).isEmpty)
      #expect(f.state.connection(remote.sourceType).activeAction == nil)
    }
    #expect(f.pages.clearedSourceTypes == [.KAVITA])
    #expect(f.libraries.saved.withLock { $0.count } == 1)
    #expect(try await f.libraries.getCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader") == [comicsLibrary])
  }

  @Test func addedProgressIsOrderedAndDrainedBeforeTerminalState() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    try f.coordinator.fastSyncServerLibrary(
      source: .KAVITA, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope,
      preserveLibraryContext: true)
    try await f.drain()
    let history = f.published.map { $0.connection(.KAVITA) }
    #expect(history.compactMap(\.syncProgressLabel) == ["Connecting", "Library", "Books"])
    #expect(history.compactMap(\.syncProgressFraction) == [0.1, 0.7, 0.7])
    #expect(history.last?.activeAction == nil)
    #expect(history.last?.message == "Synced")
    #expect(f.state.selectedItemId == "open-item")
    #expect(f.kavita.requests(.fastSync).first?.backupBaseUrl == "https://backup.kavita.example")
  }

  @Test func addedInvalidAndFailedPreparationsNeverNavigateOrClearPages() async throws {
    let f = RemoteSourceTestFixture()
    let controller = f.factory.create(f.kavita)
    f.kavita.invalid.withLock { $0 = true }
    controller.connect(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    #expect(f.state.connection(.KAVITA).message == "Invalid address")
    controller.refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    #expect(f.state.connection(.KAVITA).activeAction == nil)
    #expect(f.kavita.calls.withLock { $0.isEmpty })
    f.kavita.invalid.withLock { $0 = false }
    f.kavita.failed.withLock { $0 = true }
    controller.connect(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    #expect(f.state.connection(.KAVITA).message == "Connect failed")
    controller.refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    #expect(f.state.connection(.KAVITA).message == "Sync failed")
    #expect(f.state.connection(.KAVITA).activeAction == nil)
    #expect(f.pages.clearedSourceTypes.isEmpty)
    #expect(f.state.topLevel == .Settings)
    #expect(f.state.selectedItemId == "open-item")
  }

  @Test func addedCancelledHttpConnectThrowsCancellationAndPublishesNoFailure() async throws {
    let f = RemoteSourceTestFixture()
    f.kavita.connectError.withLock { $0 = URLError(.cancelled) }
    let job = try #require(f.factory.create(f.kavita).connect(
      stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope))
    let pending = f.state
    do {
      try await job.value
      Issue.record("Expected cancellation")
    } catch is CancellationError {}
    #expect(f.state == pending)
    #expect(!f.state.connection(.KAVITA).isError)
    #expect(f.pages.clearedSourceTypes.isEmpty)
  }

  @Test func addedSignedOutSessionCancelsOldLibraryReadBeforeApplyingLogout() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    defer { f.scope.cancel() }
    let reading = ReaderTestGate(), cancelled = ReaderTestGate()
    f.libraries.beforeRead.withLock { work in
      work = {
        reading.open()
        defer { if Task.isCancelled { cancelled.open() } }
        try await Task.sleep(for: .seconds(5))
      }
    }
    let controller = f.factory.create(f.kavita)
    let observation = f.scope.launch {
      try await controller.observeStoredSession(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    try await libraryWait { reading.opened.value }
    f.kavita.typedSessionFlow.set(nil)
    try await libraryWait { !f.state.connection(.KAVITA).hasStoredSession }
    #expect(cancelled.opened.value)
    #expect(f.state.connection(.KAVITA).availableLibraries.isEmpty)
    observation.cancel()
    _ = await observation.result
    try await f.drain()
  }

  @Test func addedAccountEditDuringLibraryReadDiscardsOldLibraries() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    defer { f.scope.cancel() }
    let started = ReaderTestGate(), release = ReaderTestGate()
    try await f.libraries.replaceCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader",
      libraries: [comicsLibrary])
    f.libraries.beforeRead.withLock { work in
      work = {
        started.open()
        try await release.wait()
      }
    }
    let controller = f.factory.create(f.kavita)
    let observation = f.scope.launch {
      try await controller.observeStoredSession(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    try await libraryWait { started.opened.value }
    controller.form.onUsernameChanged(username: "guest", updateState: f.updateState)
    let edits = f.published.count
    release.open()
    try await libraryWait { f.published.count > edits }
    #expect(f.state.connection(.KAVITA).username == "guest")
    #expect(f.state.connection(.KAVITA).availableLibraries.isEmpty)
    observation.cancel()
    _ = await observation.result
  }

  @Test func addedFailedLibraryReadLeavesOtherSessionCollectorRunning() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    f.libraries.beforeRead.withLock { $0 = { throw PersistenceTestError.expected } }
    let task = f.scope.launch {
      try await f.coordinator.observeStoredSessions(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    try await libraryWait { f.libraries.reads.withLock { $0 } == 1 }
    f.grimmory.typedSessionFlow.update { $0?.displayName = "Renewed" }
    try await libraryWait { f.state.connection(.GRIMMORY).displayName == "Renewed" }
    task.cancel()
    _ = await task.result
    try await f.drain()
  }

  @Test func addedMissingKeyThrowsWhileLocalSelectedRefreshIsOptional() {
    let f = RemoteSourceTestFixture()
    do {
      try f.coordinator.onServerDisplayNameChanged(
        source: .LOCAL, displayName: "Local", updateState: f.updateState)
      Issue.record("getValue must fail on an unregistered key")
    } catch RemoteSourceLookupError.missingController(.LOCAL) {
    } catch { Issue.record(error) }
  }

  @Test func addedImmediateObservationAppliesBothSessionsInInjectedOrderBeforeSuspending() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    let coordinator = AppRemoteSourcesCoordinator(
      sources: [.GRIMMORY: f.grimmory, .KAVITA: f.kavita], controllerFactory: f.factory)
    f.kavita.typedSessionFlow.update { $0?.displayName = "K" }
    f.grimmory.typedSessionFlow.update { $0?.displayName = "G" }
    f.published.removeAll()
    let observation = Task.immediate {
      try await coordinator.observeStoredSessions(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    #expect(f.published.count == 2)
    #expect(f.published.first?.connection(.GRIMMORY).displayName == "G")
    #expect(f.published.first?.connection(.KAVITA).displayName == "Kavita")
    #expect(f.state.connection(.KAVITA).displayName == "K")
    observation.cancel()
    _ = await observation.result
    try await f.drain()
  }
}
