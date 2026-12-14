import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SettingsStateCoordinatorTest {
  @Test("restore state uses current preferences")
  func test1() {
    let coordinator = SettingsStateCoordinator(
      preferencesStore: FakeSettingsPreferencesStore(
        initialPreferences: SettingsPreferences(themeMode: .dark)))
    #expect(coordinator.restoreState() == SettingsState(themeMode: .dark))
  }
  @Test("select theme mode returns null when unchanged")
  func test2() {
    let coordinator = SettingsStateCoordinator(preferencesStore: FakeSettingsPreferencesStore())
    #expect(
      coordinator.selectThemeMode(currentState: SettingsState(themeMode: .light), themeMode: .light)
        == nil)
  }
  @Test("select theme mode returns updated state when changed")
  func test3() {
    let coordinator = SettingsStateCoordinator(preferencesStore: FakeSettingsPreferencesStore())
    #expect(
      coordinator.selectThemeMode(
        currentState: SettingsState(themeMode: .system), themeMode: .graphite)
        == ThemeModeSelection(state: SettingsState(themeMode: .graphite), themeMode: .graphite))
  }
  @Test("persist theme mode delegates to preferences store")
  func test4() async throws {
    let preferencesStore = FakeSettingsPreferencesStore()
    let coordinator = SettingsStateCoordinator(preferencesStore: preferencesStore)
    try await coordinator.persistThemeMode(.dark)
    #expect(preferencesStore.preferencesFlow.value.themeMode == .dark)
  }
}

private final class FakeSettingsPreferencesStore: SettingsPreferencesStore {
  let preferencesFlow: CurrentValueFlow<SettingsPreferences>
  init(initialPreferences: SettingsPreferences = SettingsPreferences()) {
    preferencesFlow = CurrentValueFlow(initialPreferences)
  }
  func setThemeMode(_ themeMode: ThemeMode) async throws {
    preferencesFlow.set(SettingsPreferences(themeMode: themeMode))
  }
}
