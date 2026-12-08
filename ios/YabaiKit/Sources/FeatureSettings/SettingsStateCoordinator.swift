public struct SettingsState: Hashable, Sendable {
  public var themeMode: ThemeMode
  public init(
    themeMode: ThemeMode = .system
  ) {
    self.themeMode = themeMode
  }
}

public struct ThemeModeSelection: Hashable, Sendable {
  public var state: SettingsState
  public var themeMode: ThemeMode
  public init(
    state: SettingsState,
    themeMode: ThemeMode
  ) {
    self.state = state
    self.themeMode = themeMode
  }
}

public final class SettingsStateCoordinator: Sendable {
  private let preferencesStore: any SettingsPreferencesStore
  public init(preferencesStore: any SettingsPreferencesStore) {
    self.preferencesStore = preferencesStore
  }
  public func restoreState() -> SettingsState {
    SettingsState(themeMode: preferencesStore.preferencesFlow.value.themeMode)
  }
  public func selectThemeMode(currentState: SettingsState, themeMode: ThemeMode)
    -> ThemeModeSelection?
  {
    guard currentState.themeMode != themeMode else { return nil }
    return ThemeModeSelection(state: SettingsState(themeMode: themeMode), themeMode: themeMode)
  }
  public func persistThemeMode(_ themeMode: ThemeMode) async throws {
    try await preferencesStore.setThemeMode(themeMode)
  }
}
