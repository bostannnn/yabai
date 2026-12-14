import AppCore
import CoreCommon
import FeatureLibrary
import FeatureNavigation
import FeatureReaderPreferences
import FeatureSettings
import FeatureTranslation

public struct AppPreferences: Sendable {
  public let startupTheme: ThemeMode
  public let navigation: UserDefaultsSourceNavigationPreferencesStore
  public let settings: UserDefaultsSettingsPreferencesStore
  public let browse: UserDefaultsLibraryBrowsePreferencesStore
  public let direction: UserDefaultsComicReadingDirectionPreferencesStore
  public let mode: UserDefaultsComicReaderModePreferencesStore
  public let display: ReaderDisplayPreferences
  public let translation: PreferencesTranslationPreferencesStore
  public let route: SharedPreferencesAppActiveRouteStore
  public let order: SharedPreferencesColdStartLibraryOrderStore
  public let localState: SharedPreferencesRemoteItemLocalStateCache
  public let syncTimes: SourceSyncTimeStore

  init(_ config: YabaiAppConfiguration, scope: TaskScope) {
    func data(_ name: String) -> UserDefaultsPreferencesDataStore {
      .init(suiteName: config.suiteName(name))
    }
    func startup(_ name: String) -> UserDefaultsStartupPreferences {
      .init(suiteName: config.suiteName(name))
    }
    let theme = startup("unified_reader_startup_preferences")
    startupTheme = loadStartupSettingsPreferences(startupPreferences: theme).themeMode
    settings = .init(dataStore: data("unified_reader_app_preferences"), startupPreferences: theme, scope: scope)
    navigation = .init(
      dataStore: data("unified_reader_source_navigation_preferences"),
      startupPreferences: startup("unified_reader_source_navigation_startup_preferences"), scope: scope)
    browse = .init(
      dataStore: data("unified_reader_library_browse_preferences"),
      startupPreferences: startup("unified_reader_library_browse_startup_preferences"), scope: scope)
    direction = .init(dataStore: data("comic_reading_direction_preferences"), scope: scope)
    mode = .init(dataStore: data("comic_reader_mode_preferences"), scope: scope)
    display = .init(
      pageNumbers: UserDefaultsReaderPageNumberPreferencesStore(
        dataStore: data("reader_page_number_preferences"), scope: scope),
      pageColor: UserDefaultsReaderPageColorPreferencesStore(
        dataStore: data("reader_page_color_preferences"), scope: scope))
    translation = .init(store: data("translation"), scope: scope)
    route = .init(preferences: startup("unified_reader_active_route"))
    order = .init(preferences: startup("cold_start_library_order"))
    localState = .init(preferences: startup("remote_item_local_state_cache"))
    syncTimes = .init(suiteName: config.suiteName("source_sync_times"))
  }
}
