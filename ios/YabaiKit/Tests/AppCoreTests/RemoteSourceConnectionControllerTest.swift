import AppCore
import CoreModel
import FeatureSettings
import Testing

@MainActor struct RemoteSourceConnectionControllerTest {
  @Test func cancelSignInPreservesStoredAccountsAndNeverCancelsSync() async throws {
    let f = RemoteSourceTestFixture(backup: true)
    for remote in [f.kavita, f.grimmory] {
      let source = remote.sourceType
      try f.coordinator.connectServer(
        source: source, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
      try f.coordinator.cancelConnect(source: source, updateState: f.updateState)
      let state = f.state.connection(source)
      #expect(state.hasStoredSession && !state.isConnecting)
      #expect(state.activeAction == nil && state.message == nil)
      try f.coordinator.refreshServerLibrary(
        source: source, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
      try f.coordinator.cancelConnect(source: source, updateState: f.updateState)
      #expect(f.state.connection(source).isConnecting)
      try await f.drain()
      #expect(remote.requests(.connect).isEmpty)
      #expect(remote.requests(.sync).count == 1)
    }
  }

  @Test("Kavita full sync opens library and closes only its series")
  func kavitaFullSyncOpensLibraryAndClosesOnlyItsSeries() async throws {
    let f = RemoteSourceTestFixture()
    let controller = f.factory.create(f.kavita)
    controller.refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    #expect(f.state.connection(.KAVITA).message == "Syncing Kavita library.")
    #expect(f.state.connection(.KAVITA).activeAction == .sync)
    try await f.drain()
    #expect(f.kavita.requests(.sync).last != nil)
    #expect(f.kavita.requests(.fastSync).last == nil)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == nil)
    #expect(f.state.selectedItemId == nil)
    #expect(f.state.selectedSource == .KAVITA)
    #expect(f.state.topLevel == .Library)
    #expect(f.pages.clearedSourceTypes == [.KAVITA])
  }

  @Test func aFullSyncThatEndsWhileASeriesIsOpenLeavesItOpen() async throws {
    let f = RemoteSourceTestFixture()
    f.state.activeReader = nil
    f.factory.create(f.kavita).refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    f.state.topLevel = .Library
    try await f.drain()
    #expect(f.kavita.requests(.sync).last != nil)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == "kavita-series")
    #expect(f.state.topLevel == .Library)
    #expect(!f.state.connection(.KAVITA).isConnecting)
  }

  @Test func aFullSyncThatEndsWhileABookIsOpenLeavesItOpen() async throws {
    let f = RemoteSourceTestFixture()
    for place in [TopLevelDestination.Settings, .Library, .Lists] {
      f.factory.create(f.kavita).refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
      f.state.topLevel = place
      f.state.activeReader = .CBZ
      f.state.selectedItemId = "open-item"
      try await f.drain()
      #expect(f.state.topLevel == place)
      #expect(f.state.activeReader == .CBZ)
      #expect(f.state.selectedItemId == "open-item")
      #expect(!f.state.connection(.KAVITA).isConnecting)
    }
  }

  @Test("Kavita fast sync from settings closes its series and keeps unchanged pages")
  func kavitaFastSyncFromSettingsClosesItsSeriesAndKeepsUnchangedPages() async throws {
    let f = RemoteSourceTestFixture()
    try f.coordinator.fastSyncServerLibrary(
      source: .KAVITA, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    #expect(f.state.connection(.KAVITA).message == "Fast syncing Kavita library.")
    try await f.drain()
    #expect(f.kavita.requests(.fastSync).last != nil)
    #expect(f.kavita.requests(.sync).last == nil)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == nil)
    #expect(f.pages.clearedSourceTypes.isEmpty)
  }

  @Test("Kavita selected library refresh uses fast sync and preserves context")
  func kavitaSelectedLibraryRefreshUsesFastSyncAndPreservesContext() async throws {
    let f = RemoteSourceTestFixture()
    f.coordinator.refreshSelectedRemoteLibrary(
      stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    #expect(f.kavita.requests(.fastSync).last != nil)
    #expect(f.kavita.requests(.sync).last == nil)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == "kavita-series")
    #expect(f.state.selectedItemId == "open-item")
    #expect(f.state.topLevel == .Settings)
  }

  @Test("Grimmory selected refresh is light and settings sync is full")
  func grimmorySelectedRefreshIsLightAndSettingsSyncIsFull() async throws {
    let f = RemoteSourceTestFixture()
    f.state.selectedSource = .GRIMMORY
    f.coordinator.refreshSelectedRemoteLibrary(
      stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    #expect(f.state.connection(.GRIMMORY).activeAction == .fastSync)
    try await f.drain()
    #expect(f.grimmory.requests(.fastSync).count == 1)
    #expect(f.grimmory.requests(.sync).isEmpty)
    #expect(f.state.selectedItemId == "open-item")
    try f.coordinator.refreshServerLibrary(
      source: .GRIMMORY, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    #expect(f.grimmory.requests(.fastSync).count == 1)
    #expect(f.grimmory.requests(.sync).count == 1)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == "kavita-series")
    #expect(f.pages.clearedSourceTypes.isEmpty)
  }

  @Test("local library refresh is a no-op")
  func localLibraryRefreshIsANoOp() async throws {
    let f = RemoteSourceTestFixture()
    f.state.selectedSource = .LOCAL
    let before = f.state
    f.coordinator.refreshSelectedRemoteLibrary(
      stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    #expect(f.state == before)
    #expect(f.kavita.requests(.fastSync).last == nil)
    #expect(f.grimmory.requests(.fastSync).isEmpty)
  }

  @Test("missing Kavita session retains the fast-sync message and current series")
  func missingKavitaSessionRetainsTheFastSyncMessageAndCurrentSeries() async throws {
    let f = RemoteSourceTestFixture()
    f.kavita.typedSessionFlow.set(nil)
    try f.coordinator.fastSyncServerLibrary(
      source: .KAVITA, stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    try await f.drain()
    #expect(f.state.connection(.KAVITA).message == "Connect to Kavita before fast syncing the library.")
    #expect(f.state.connection(.KAVITA).isError)
    #expect(f.state.selectedSeriesKeys[.KAVITA] == "kavita-series")
    #expect(f.kavita.requests(.fastSync).last == nil)
  }

  @Test func catalogFailureClearsOnRetryEvenWhenSuccessCarriesAWarning() async throws {
    let f = RemoteSourceTestFixture()
    func refresh() {
      f.coordinator.refreshSelectedRemoteLibrary(
        stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    }
    f.kavita.failed.withLock { $0 = true }
    refresh()
    try await f.drain()
    let failed = f.state.connection(.KAVITA)
    #expect(failed.catalogRefreshFailed && failed.isError)
    #expect(!f.state.connection(.GRIMMORY).catalogRefreshFailed)
    var warning = failed
    warning.catalogRefreshFailed = false
    #expect(failed != warning)

    // The fixture returns its prepared connection on success, including the old warning flag.
    f.kavita.failed.withLock { $0 = false }
    refresh()
    #expect(!f.state.connection(.KAVITA).catalogRefreshFailed)
    try await f.drain()
    let recovered = f.state.connection(.KAVITA)
    #expect(recovered.isError && !recovered.catalogRefreshFailed)
    #expect(f.kavita.requests(.fastSync).count == 2)
  }
}
