import CoreCommon
import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SettingsPreferencesStoreTest {
  @Test("data store persists theme mode for startup cache reads")
  func persistence() async throws {
    let suite = "slice19.settings.\(UUID().uuidString)"
    let scope = TaskScope()
    defer {
      scope.cancel()
      UserDefaults.standard.removePersistentDomain(forName: suite)
      UserDefaults.standard.removePersistentDomain(forName: suite + ".startup")
    }
    let startup = UserDefaultsStartupPreferences(suiteName: suite + ".startup")
    let data = UserDefaultsPreferencesDataStore(suiteName: suite)
    let store = UserDefaultsSettingsPreferencesStore(
      dataStore: data, startupPreferences: startup, scope: scope)
    try await store.setThemeMode(.dark)
    #expect(
      try await settingsFirstValue(store.preferencesFlow) { $0.themeMode == .dark }.themeMode
        == .dark)
    #expect(loadStartupSettingsPreferences(startupPreferences: startup).themeMode == .dark)
  }

  @Test(
    "legacy shared preferences migrate into data store",
    .disabled(
      "No older iOS install: no legacy SharedPreferences or migration, per the port decision."))
  func legacyMigration() {}

  @Test("io fallback retries and resumes preferences observation")
  func retry() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let startup = SettingsRecordingStartupPreferences()
    startup.putStringCommitted(ThemeMode.dark.storageValue, forKey: KEY_THEME_MODE)
    let data = SettingsControlledDataStore()
    let store = UserDefaultsSettingsPreferencesStore(
      dataStore: data, startupPreferences: startup, scope: scope, ioRetryDelayMillis: 0)
    #expect(store.preferencesFlow.value.themeMode == .dark)
    _ = try await settingsFirstValue(data.collections) { $0 == 1 }
    startup.putStringCommitted(ThemeMode.light.storageValue, forKey: KEY_THEME_MODE)
    data.fail()
    #expect(
      try await settingsFirstValue(store.preferencesFlow) { $0.themeMode == .light }.themeMode
        == .light)
    _ = try await settingsFirstValue(data.collections) { $0 == 2 }
    // Fallback is emitted without committing a data-store value to the startup cache.
    #expect(startup.commits.value == 2)
    data.emit(PreferencesSnapshot([KEY_THEME_MODE: .string(ThemeMode.light.storageValue)]))
    _ = try await settingsFirstValue(startup.commits) { $0 == 3 }
    data.emit(PreferencesSnapshot([KEY_THEME_MODE: .string(ThemeMode.dark.storageValue)]))
    #expect(
      try await settingsFirstValue(store.preferencesFlow) { $0.themeMode == .dark }.themeMode
        == .dark)
    #expect(loadStartupSettingsPreferences(startupPreferences: startup).themeMode == .dark)
  }

  @Test("added: nil startup value starts in System")
  func addedNilStartup() {
    let scope = TaskScope()
    defer { scope.cancel() }
    let startup = SettingsRecordingStartupPreferences()
    let store = UserDefaultsSettingsPreferencesStore(
      dataStore: SettingsControlledDataStore(), startupPreferences: startup, scope: scope)
    #expect(loadStartupSettingsPreferences(startupPreferences: startup).themeMode == .system)
    #expect(store.preferencesFlow.value.themeMode == .system)
    #expect(startup.commits.value == 0)
  }

  @Test("added: unknown startup and data-store values resolve to System")
  func addedUnknownStored() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let startup = SettingsRecordingStartupPreferences()
    startup.putStringCommitted("unknown", forKey: KEY_THEME_MODE)
    #expect(loadStartupSettingsPreferences(startupPreferences: startup).themeMode == .system)
    startup.putStringCommitted("dark", forKey: KEY_THEME_MODE)
    let data = SettingsControlledDataStore()
    let store = UserDefaultsSettingsPreferencesStore(
      dataStore: data, startupPreferences: startup, scope: scope)
    #expect(store.preferencesFlow.value.themeMode == .dark)
    _ = try await settingsFirstValue(data.collections) { $0 == 1 }
    data.emit(PreferencesSnapshot([KEY_THEME_MODE: .string("future-theme")]))
    #expect(
      try await settingsFirstValue(store.preferencesFlow) { $0.themeMode == .system }.themeMode
        == .system)
    #expect(startup.getString(KEY_THEME_MODE) == "system")
  }

  @Test("added: setThemeMode commits the startup cache before returning without a flow emission")
  func addedSynchronousCommit() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let startup = SettingsRecordingStartupPreferences()
    let data = SettingsControlledDataStore()
    let store = UserDefaultsSettingsPreferencesStore(
      dataStore: data, startupPreferences: startup, scope: scope)
    try await store.setThemeMode(.graphite)
    #expect(startup.getString(KEY_THEME_MODE) == "graphite")
    #expect(startup.commits.value == 1)
    #expect(startup.applies.value == 0)
    #expect(data.snapshot.string(KEY_THEME_MODE) == "graphite")
    #expect(store.preferencesFlow.value.themeMode == .system)
  }

  @Test("added: cancellation from an edit propagates without updating startup")
  func addedCancellation() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let startup = SettingsRecordingStartupPreferences()
    let store = UserDefaultsSettingsPreferencesStore(
      dataStore: FailingSettingsDataStore(), startupPreferences: startup, scope: scope)
    await #expect(throws: CancellationError.self) { try await store.setThemeMode(.dark) }
    #expect(startup.commits.value == 0)
  }
}

private struct FailingSettingsDataStore: PreferencesDataStore {
  var data: ModelFlow<PreferencesSnapshot> { ModelFlow { AsyncThrowingStream { $0.finish() } } }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    throw CancellationError()
  }
}
