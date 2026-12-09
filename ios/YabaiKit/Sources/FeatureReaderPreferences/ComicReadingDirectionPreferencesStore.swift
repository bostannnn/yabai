import CoreCommon
import CoreModel

public protocol ComicReadingDirectionPreferencesStore: Sendable {
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var preferencesFlow: CurrentValueFlow<ComicReadingDirectionPreferences> { get }
  func setLibraryDirection(libraryId: String, direction: ComicReadingDirection) async throws
  func setSeriesDirectionOverride(seriesKey: String, direction: ComicReadingDirection?) async throws
}

public final class UserDefaultsComicReadingDirectionPreferencesStore:
  ComicReadingDirectionPreferencesStore
{
  public let isHydratedFlow = CurrentValueFlow(false)
  public let preferencesFlow = CurrentValueFlow(ComicReadingDirectionPreferences())
  private let dataStore: any PreferencesDataStore
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "comic_reading_direction_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    let hydration = isHydratedFlow
    let preferences = preferencesFlow
    scope.launch {
      try await collectPreferences(dataStore: dataStore, ioRetryDelayMillis: ioRetryDelayMillis) {
        snapshot in
        let mapped = toComicReadingDirectionPreferences(snapshot)
        hydration.set(true)
        preferences.set(mapped)
      }
    }
  }
  public func setLibraryDirection(libraryId: String, direction: ComicReadingDirection) async throws
  {
    try await dataStore.edit {
      $0[LIBRARY_DIRECTION_PREFIX + encodeComicPreferenceId(libraryId)] = .string(
        direction.rawValue)
    }
  }
  public func setSeriesDirectionOverride(seriesKey: String, direction: ComicReadingDirection?)
    async throws
  {
    try await dataStore.edit {
      $0[SERIES_DIRECTION_PREFIX + encodeComicPreferenceId(seriesKey)] = direction.map {
        .string($0.rawValue)
      }
    }
  }
}

private func toComicReadingDirectionPreferences(_ snapshot: PreferencesSnapshot)
  -> ComicReadingDirectionPreferences
{
  var result = ComicReadingDirectionPreferences()
  for (key, value) in snapshot.values {
    guard case .string(let raw) = value, let parsed = ComicReadingDirection(rawValue: raw) else {
      continue
    }
    if literalPrefix(key, LIBRARY_DIRECTION_PREFIX),
      let id = decodeComicPreferenceId(
        String(decoding: key.utf16.dropFirst(LIBRARY_DIRECTION_PREFIX.utf16.count), as: UTF16.self))
    {
      result.libraryDirectionsById[id] = parsed
    } else if literalPrefix(key, SERIES_DIRECTION_PREFIX),
      let id = decodeComicPreferenceId(
        String(decoding: key.utf16.dropFirst(SERIES_DIRECTION_PREFIX.utf16.count), as: UTF16.self))
    {
      result.seriesDirectionsByKey[id] = parsed
    }
  }
  return result
}

internal let COMIC_READING_DIRECTION_DATASTORE_NAME = "comic_reading_direction_preferences"
internal let LIBRARY_DIRECTION_PREFIX = "library_direction."
internal let SERIES_DIRECTION_PREFIX = "series_direction."
internal let DATASTORE_IO_RETRY_DELAY_MILLIS: Int64 = 1_000
