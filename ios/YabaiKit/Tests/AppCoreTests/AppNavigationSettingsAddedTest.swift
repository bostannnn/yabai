@testable import AppCore
import CoreCommon
import CoreModel
import FeatureNavigation
import FeatureSettings
import Testing

@MainActor
final class NavigationTestState {
  var state = AppUiState(topLevel: .Settings, selectedItemId: "kept")
  var updates = 0
  var update: AppUiStateUpdater {
    { transform in
      self.updates += 1
      self.state = transform(self.state)
    }
  }
}

private final class NavigationPreferences: SourceNavigationPreferencesStore {
  let preferencesFlow = CurrentValueFlow(SourceNavigationPreferences())
  let connected = CurrentValueFlow<ModelOrderedSet<SourceType>?>(nil)
  let delayedOrder: [SourceType]?
  init(delaying order: [SourceType]? = nil) { delayedOrder = order }
  func setSourceOrder(sourceOrder: [SourceType]) async throws {
    if sourceOrder == delayedOrder { try await Task.sleep(for: .milliseconds(30)) }
    preferencesFlow.set(.init(sourceOrder: sourceOrder))
  }
  func lastConnectedSources() -> ModelOrderedSet<SourceType>? { connected.value }
  func setLastConnectedSources(sources: ModelOrderedSet<SourceType>) { connected.set(sources) }
}

private final class ThemePreferences: SettingsPreferencesStore {
  let preferencesFlow = CurrentValueFlow(SettingsPreferences(themeMode: .paper))
  let delayedTheme: ThemeMode?
  init(delaying theme: ThemeMode? = nil) { delayedTheme = theme }
  func setThemeMode(_ themeMode: ThemeMode) async throws {
    if themeMode == delayedTheme { try await Task.sleep(for: .milliseconds(30)) }
    preferencesFlow.set(.init(themeMode: themeMode))
  }
}

@MainActor
struct AppNavigationSettingsAddedTest {
  @Test func p1ThemeWritesKeepLastSelection() async throws {
    let owner = NavigationTestState()
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = ThemePreferences(delaying: .paper)
    let controller = AppSettingsController(settingsStateCoordinator: .init(preferencesStore: store))
    controller.onThemeModeSelected(currentState: owner.state, updateState: owner.update, scope: scope, themeMode: .paper)
    controller.onThemeModeSelected(currentState: owner.state, updateState: owner.update, scope: scope, themeMode: .graphite)
    try await drainReaderScope(scope)
    #expect(owner.state.themeMode == .graphite)
    #expect(store.preferencesFlow.value.themeMode == owner.state.themeMode)
  }

  @Test func p1MoveThenReorderPersistsLastOrder() async throws {
    let owner = NavigationTestState()
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = NavigationPreferences(delaying: [.KAVITA, .LOCAL, .GRIMMORY])
    let controller = AppNavigationController(sourceNavigationStateCoordinator: .init(preferencesStore: store))
    controller.moveSource(
      currentState: owner.state, updateState: owner.update, scope: scope, sourceType: .LOCAL, direction: .up)
    let order: [SourceType] = [.GRIMMORY, .KAVITA, .LOCAL]
    controller.reorderSources(currentState: owner.state, updateState: owner.update, scope: scope, sourceOrder: order)
    try await drainReaderScope(scope)
    #expect(owner.state.sourceOrder == order)
    #expect(store.preferencesFlow.value.sourceOrder == order)
  }

  @Test func moveReorderAndRecordImmediatelyUpdateStateAndPersistOnlyChanges() async throws {
    let owner = NavigationTestState()
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = NavigationPreferences()
    let controller = AppNavigationController(
      sourceNavigationStateCoordinator: .init(preferencesStore: store))
    #expect(controller.initialState() == owner.state.toSourceNavigationState())
    controller.moveSource(
      currentState: owner.state, updateState: owner.update, scope: scope, sourceType: .KAVITA, direction: .up)
    #expect(owner.updates == 0)
    controller.moveSource(
      currentState: owner.state, updateState: owner.update, scope: scope, sourceType: .LOCAL, direction: .up)
    #expect(owner.state.sourceOrder == [.KAVITA, .LOCAL, .GRIMMORY])
    try await drainReaderScope(scope)
    #expect(controller.initialState() == owner.state.toSourceNavigationState())
    controller.reorderSources(
      currentState: owner.state, updateState: owner.update, scope: scope, sourceOrder: [.GRIMMORY, .GRIMMORY])
    #expect(owner.state.sourceOrder == [.GRIMMORY, .KAVITA, .LOCAL])
    #expect(owner.state.selectedSource == .KAVITA)
    try await drainReaderScope(scope)
    controller.reorderSources(
      currentState: owner.state, updateState: owner.update, scope: scope, sourceOrder: owner.state.sourceOrder)
    for _ in 0..<2 {
      controller.recordConnectedSources(
        currentState: owner.state, updateState: owner.update, connectedSources: [.GRIMMORY])
    }
    #expect(owner.updates == 3)
    #expect(owner.state.lastConnectedSources == [.GRIMMORY])
    #expect(controller.initialState() == owner.state.toSourceNavigationState())
    #expect(owner.state.selectedItemId == "kept")
    #expect(owner.state.topLevel == .Settings)
  }

  @Test func missingSelectionUsesStartupSourceAndKnownSessionsOverrideLastConnected() {
    var state = AppUiState().withSourceNavigationState(
      .init(sourceOrder: [.GRIMMORY, .LOCAL], lastConnectedSources: [.KAVITA]))
    #expect(state.selectedSource == .LOCAL)
    #expect(state.navigationConnectedServers == [.KAVITA])
    state.connections[.KAVITA] = .init(source: .KAVITA, hasStoredSession: false, isSessionKnown: true)
    state.connections[.GRIMMORY] = .init(source: .GRIMMORY, hasStoredSession: true, isSessionKnown: true)
    #expect(state.serverSessions == [.KAVITA: false, .GRIMMORY: true])
    #expect(state.navigationConnectedServers == [.GRIMMORY])
  }

  @Test func restoreAndSelectThemePreserveOtherStateAndIgnoreDuplicateSelection() async throws {
    let owner = NavigationTestState()
    let scope = TaskScope()
    defer { scope.cancel() }
    let preferences = ThemePreferences()
    let controller = AppSettingsController(settingsStateCoordinator: .init(preferencesStore: preferences))
    controller.restoreState(updateState: owner.update)
    #expect(owner.state.toSettingsState() == SettingsState(themeMode: .paper))
    for _ in 0..<2 {
      controller.onThemeModeSelected(
        currentState: owner.state, updateState: owner.update, scope: scope, themeMode: .graphite)
    }
    #expect(owner.updates == 2)
    #expect(owner.state.themeMode == .graphite)
    #expect(owner.state.selectedItemId == "kept")
    try await drainReaderScope(scope)
    #expect(preferences.preferencesFlow.value.themeMode == .graphite)
  }
}
