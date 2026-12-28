import CoreCommon
import CoreModel

public struct ComicReaderModePreferences: Hashable, Sendable {
  public var libraryModesById: ModelStringMap<ComicReaderMode>
  public var seriesModesByKey: ModelStringMap<ComicReaderMode>
  public init(
    libraryModesById: ModelStringMap<ComicReaderMode> = [:],
    seriesModesByKey: ModelStringMap<ComicReaderMode> = [:]
  ) {
    self.libraryModesById = libraryModesById
    self.seriesModesByKey = seriesModesByKey
  }
}

public protocol ComicReaderModePreferencesStore: Sendable {
  var hasLoadedPreferencesFlow: CurrentValueFlow<Bool> { get }
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var preferencesFlow: CurrentValueFlow<ComicReaderModePreferences> { get }
  func setLibraryMode(libraryId: String, mode: ComicReaderMode) async throws
  func setSeriesModeOverride(seriesKey: String, mode: ComicReaderMode?) async throws
}

public extension ComicReaderModePreferencesStore {
  var hasLoadedPreferencesFlow: CurrentValueFlow<Bool> { isHydratedFlow }
}

public final class UserDefaultsComicReaderModePreferencesStore: ComicReaderModePreferencesStore {
  public let hasLoadedPreferencesFlow = CurrentValueFlow(false)
  public let isHydratedFlow = CurrentValueFlow(false)
  public let preferencesFlow = CurrentValueFlow(ComicReaderModePreferences())
  private let dataStore: any PreferencesDataStore
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "comic_reader_mode_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    let loaded = hasLoadedPreferencesFlow
    let hydration = isHydratedFlow
    let preferences = preferencesFlow
    scope.launch {
      try await collectComicPreferences(dataStore: dataStore, ioRetryDelayMillis: ioRetryDelayMillis) {
        snapshot in
        let mapped = toComicReaderModePreferences(snapshot ?? PreferencesSnapshot())
        preferences.set(mapped)
        hydration.set(true)
        if snapshot != nil { loaded.set(true) }
      }
    }
  }
  public func setLibraryMode(libraryId: String, mode: ComicReaderMode) async throws {
    try await dataStore.edit {
      $0[LIBRARY_MODE_PREFIX + encodeComicPreferenceId(libraryId)] = .string(mode.rawValue)
    }
  }
  public func setSeriesModeOverride(seriesKey: String, mode: ComicReaderMode?) async throws {
    try await dataStore.edit {
      $0[SERIES_MODE_PREFIX + encodeComicPreferenceId(seriesKey)] = mode.map {
        .string($0.rawValue)
      }
    }
  }
}

private func toComicReaderModePreferences(_ snapshot: PreferencesSnapshot)
  -> ComicReaderModePreferences
{
  var result = ComicReaderModePreferences()
  for (key, value) in snapshot.values {
    guard case .string(let raw) = value, let parsed = ComicReaderMode(rawValue: raw) else {
      continue
    }
    if literalPrefix(key, LIBRARY_MODE_PREFIX),
      let id = decodeComicPreferenceId(
        String(decoding: key.utf16.dropFirst(LIBRARY_MODE_PREFIX.utf16.count), as: UTF16.self))
    {
      result.libraryModesById[id] = parsed
    } else if literalPrefix(key, SERIES_MODE_PREFIX),
      let id = decodeComicPreferenceId(
        String(decoding: key.utf16.dropFirst(SERIES_MODE_PREFIX.utf16.count), as: UTF16.self))
    {
      result.seriesModesByKey[id] = parsed
    }
  }
  return result
}

internal let COMIC_READER_MODE_DATASTORE_NAME = "comic_reader_mode_preferences"
internal let LIBRARY_MODE_PREFIX = "library_mode."
internal let SERIES_MODE_PREFIX = "series_mode."
