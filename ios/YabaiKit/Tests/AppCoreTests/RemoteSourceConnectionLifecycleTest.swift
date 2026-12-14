import AppCore
import CoreModel
import Testing

@MainActor struct RemoteSourceConnectionLifecycleTest {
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
