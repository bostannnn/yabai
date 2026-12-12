import FeatureSettings

extension AppUiState {
  func toSettingsState() -> SettingsState { SettingsState(themeMode: themeMode) }

  func withSettingsState(_ settingsState: SettingsState) -> AppUiState {
    var state = self
    state.themeMode = settingsState.themeMode
    return state
  }
}
