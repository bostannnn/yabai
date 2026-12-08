import CoreCommon
import CoreModel

public struct SettingsPreferences: Hashable, Sendable {
  public var themeMode: ThemeMode
  public init(
    themeMode: ThemeMode = .system
  ) {
    self.themeMode = themeMode
  }
}

public protocol SettingsPreferencesStore: Sendable {
  var preferencesFlow: CurrentValueFlow<SettingsPreferences> { get }
  func setThemeMode(_ themeMode: ThemeMode) async throws
}

public final class UserDefaultsSettingsPreferencesStore: SettingsPreferencesStore {
  public let preferencesFlow: CurrentValueFlow<SettingsPreferences>
  private let dataStore: any PreferencesDataStore
  private let startupPreferences: any StartupPreferences

  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "unified_reader_app_preferences"),
    startupPreferences: any StartupPreferences = UserDefaultsStartupPreferences(
      suiteName: "unified_reader_startup_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    self.startupPreferences = startupPreferences
    preferencesFlow = CurrentValueFlow(
      loadStartupSettingsPreferences(startupPreferences: startupPreferences))
    let flow = preferencesFlow
    scope.launch {
      while true {
        do {
          for try await snapshot in dataStore.data {
            try Task.checkCancellation()
            let preferences = SettingsPreferences(
              themeMode: .fromStorageValue(snapshot.string(KEY_THEME_MODE)))
            writeStartupPreferences(startupPreferences, preferences)
            flow.set(preferences)
          }
          try Task.checkCancellation()
          return
        } catch {
          try Task.checkCancellation()
          guard error is PreferencesIOError else { throw error }
          // Kotlin emits the latest startup cache on IO failure without writing it back.
          flow.set(loadStartupSettingsPreferences(startupPreferences: startupPreferences))
          if ioRetryDelayMillis > 0 { try await Task.sleep(for: .milliseconds(ioRetryDelayMillis)) }
        }
      }
    }
  }
  public func setThemeMode(_ themeMode: ThemeMode) async throws {
    try await dataStore.edit { $0[KEY_THEME_MODE] = .string(themeMode.storageValue) }
    writeStartupPreferences(startupPreferences, SettingsPreferences(themeMode: themeMode))
  }
}

public func loadStartupSettingsPreferences(
  startupPreferences: any StartupPreferences = UserDefaultsStartupPreferences(
    suiteName: "unified_reader_startup_preferences")
) -> SettingsPreferences {
  SettingsPreferences(themeMode: readStartupThemeMode(startupPreferences: startupPreferences))
}

private func readStartupThemeMode(startupPreferences: any StartupPreferences) -> ThemeMode {
  .fromStorageValue(startupPreferences.getString(KEY_THEME_MODE))
}
private func writeStartupPreferences(
  _ startupPreferences: any StartupPreferences, _ preferences: SettingsPreferences
) {
  startupPreferences.putStringCommitted(preferences.themeMode.storageValue, forKey: KEY_THEME_MODE)
}

internal let SETTINGS_PREFERENCES_DATASTORE_NAME = "unified_reader_app_preferences"
internal let STARTUP_SHARED_PREFERENCES_NAME = "unified_reader_startup_preferences"
internal let KEY_THEME_MODE = "theme_mode"
internal let DATASTORE_IO_RETRY_DELAY_MILLIS: Int64 = 1_000
