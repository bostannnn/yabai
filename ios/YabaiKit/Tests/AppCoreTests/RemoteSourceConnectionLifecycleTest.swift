import AppCore
import CoreModel
import Testing

@MainActor struct RemoteSourceConnectionLifecycleTest {
  @Test func eachConnectReportsItsOwnResultEvenWhenValidationRepeats() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    var results: [Bool] = []
    func submit() throws {
      try f.coordinator.connectServer(source: .KAVITA, stateProvider: f.stateProvider,
        updateState: f.updateState, scope: f.scope) { results.append($0) }
    }
    f.kavita.invalid.withLock { $0 = true }
    try submit()
    try submit()
    #expect(results == [false, false])
    f.kavita.invalid.withLock { $0 = false }
    f.kavita.failed.withLock { $0 = true }
    try submit()
    try await f.drain()
    #expect(results == [false, false, false])
    f.kavita.failed.withLock { $0 = false }
    try submit()
    try await f.drain()
    #expect(results == [false, false, false, true])
  }

  @Test func lateEditsCannotOrphanSignIn() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    let controller = f.factory.create(f.kavita)
    let job = try #require(controller.connect(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope))
    let active = f.state.connection(.KAVITA)
    let form = controller.form
    form.onBaseUrlChanged(baseUrl: "https://typo.example", updateState: f.updateState)
    form.onBackupBaseUrlChanged(backupBaseUrl: "https://backup.example", updateState: f.updateState)
    form.onUsernameChanged(username: "typo", updateState: f.updateState)
    form.onDisplayNameChanged(displayName: "typo", updateState: f.updateState)
    form.onPasswordChanged(password: "typo", updateState: f.updateState)
    #expect(f.state.connection(.KAVITA) == active)
    controller.cancelConnect(updateState: f.updateState)
    _ = await job.result
    let restored = f.state.connection(.KAVITA)
    #expect(!restored.isConnecting && restored.hasStoredSession && restored.activeAction == nil)
    #expect(restored.baseUrl == "https://kavita.example")
  }

  @Test("leaving the account form puts the saved server back")
  func leavingTheAccountFormPutsTheSavedServerBack() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    let library = Library(id: "kavita-library", sourceType: .KAVITA, title: "Comics")
    try await f.libraries.replaceCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader", libraries: [library])
    let observation = f.scope.launch {
      try await f.coordinator.observeStoredSessions(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    try await libraryWait { f.state.connection(.KAVITA).availableLibraries == [library] }
    let form = f.factory.create(f.kavita).form
    form.onBaseUrlChanged(baseUrl: "https://typo.example", updateState: f.updateState)
    form.onPasswordChanged(password: "typed", updateState: f.updateState)
    #expect(!f.state.connection(.KAVITA).hasStoredSession)

    try f.coordinator.cancelConnect(source: .KAVITA, updateState: f.updateState)

    let restored = f.state.connection(.KAVITA)
    #expect(restored.baseUrl == "https://kavita.example")
    #expect(restored.password == "")
    #expect(restored.hasStoredSession)
    #expect(restored.availableLibraries == [library])
    observation.cancel()
    _ = await observation.result
    try await f.drain()
  }

  @Test("leaving an untouched account form keeps the server's last error")
  func leavingAnUntouchedAccountFormKeepsTheServersLastError() throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    f.factory.create(f.kavita).form.update(f.updateState) {
      $0.message = "The server stopped responding."
      $0.isError = true
    }

    try f.coordinator.cancelConnect(source: .KAVITA, updateState: f.updateState)

    let connection = f.state.connection(.KAVITA)
    #expect(connection.hasStoredSession && connection.isError)
    #expect(connection.message == "The server stopped responding.")
  }

  @Test("a server's libraries stay while it syncs and after a sync that failed")
  func aServersLibrariesStayWhileItSyncsAndAfterASyncThatFailed() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    f.kavita.failed.withLock { $0 = true }
    let library = Library(id: "kavita-library", sourceType: .KAVITA, title: "Comics")
    try await f.libraries.replaceCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader", libraries: [library])
    let observation = f.scope.launch {
      try await f.coordinator.observeStoredSessions(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    try await libraryWait { f.state.connection(.KAVITA).availableLibraries == [library] }

    f.factory.create(f.kavita).refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    #expect(f.state.connection(.KAVITA).isConnecting)
    #expect(f.state.connection(.KAVITA).availableLibraries == [library])

    try await libraryWait { f.state.connection(.KAVITA).isError }
    #expect(!f.state.connection(.KAVITA).isConnecting)
    #expect(f.state.connection(.KAVITA).availableLibraries == [library])
    observation.cancel()
    _ = await observation.result
    try await f.drain()
  }

  @Test("initialize and observe visit every collected source and restore cached libraries")
  func initializeAndObserveVisitEveryCollectedSourceAndRestoreCachedLibraries() async throws {
    let f = RemoteSourceTestFixture()
    defer { f.scope.cancel() }
    for (_, source) in f.sources {
      let connection = f.factory.create(source).form.connection(f.state)
      #expect(connection.hasStoredSession)
      #expect(connection.baseUrl == source.sessionFlow.value?.baseUrl)
    }
    let library = Library(id: "kavita-library", sourceType: .KAVITA, title: "Comics")
    try await f.libraries.replaceCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader", libraries: [library])
    let observation = f.scope.launch {
      try await f.coordinator.observeStoredSessions(
        scope: f.scope, stateProvider: f.stateProvider, updateState: f.updateState)
    }
    try await libraryWait { f.state.connection(.KAVITA).availableLibraries == [library] }
    #expect(f.state.connection(.KAVITA).availableLibraries == [library])
    f.kavita.typedSessionFlow.update { $0?.displayName = "K" }
    f.grimmory.typedSessionFlow.update { $0?.displayName = "G" }
    try await libraryWait {
      f.state.connection(.KAVITA).displayName == "K"
        && f.state.connection(.GRIMMORY).displayName == "G"
        && !f.state.connection(.KAVITA).availableLibraries.isEmpty
    }
    #expect(f.state.connection(.KAVITA).displayName == "K")
    #expect(f.state.connection(.GRIMMORY).displayName == "G")
    #expect(f.state.connection(.KAVITA).availableLibraries == [library])
    observation.cancel()
    _ = await observation.result
    try await f.drain()
  }

  @Test("connect delegates through the map without navigating or syncing")
  func connectDelegatesThroughTheMapWithoutNavigatingOrSyncing() async throws {
    let f = RemoteSourceTestFixture()
    for source in [SourceType.KAVITA, .GRIMMORY] {
      try f.coordinator.connectServer(
        source: source, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    }
    #expect(f.state.connection(.KAVITA).message == "Connecting to Kavita.")
    #expect(f.state.connection(.GRIMMORY).message == "Connecting to Grimmory.")
    try await f.drain()
    #expect(f.kavita.requests(.connect).last != nil)
    #expect(f.grimmory.requests(.connect).last != nil)
    #expect(f.state.topLevel == .Settings)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == "kavita-series")
    #expect(Set(f.pages.clearedSourceTypes) == [.KAVITA])
  }
}
