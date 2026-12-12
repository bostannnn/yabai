import CoreCommon
import FeatureSettings

@MainActor
public final class AppSettingsController {
  private let coordinator: SettingsStateCoordinator
  private let writer = SerialWriter()

  public init(settingsStateCoordinator: SettingsStateCoordinator) {
    coordinator = settingsStateCoordinator
  }

  public func restoreState(updateState: AppUiStateUpdater) {
    let initial = coordinator.restoreState()
    updateState { $0.withSettingsState(initial) }
  }

  public func onThemeModeSelected(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope, themeMode: ThemeMode
  ) {
    guard let selection = coordinator.selectThemeMode(
      currentState: currentState.toSettingsState(), themeMode: themeMode)
    else { return }
    updateState { $0.withSettingsState(selection.state) }
    writer.enqueue(on: scope) { [coordinator] in
      try await coordinator.persistThemeMode(selection.themeMode)
    }
  }
}
