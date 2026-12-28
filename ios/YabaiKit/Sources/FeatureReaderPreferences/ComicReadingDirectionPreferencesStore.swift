import CoreCommon
import CoreModel

public protocol ComicReadingDirectionPreferencesStore: Sendable {
  var hasLoadedPreferencesFlow: CurrentValueFlow<Bool> { get }
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var preferencesFlow: CurrentValueFlow<ComicReadingDirectionPreferences> { get }
  func setLibraryDirection(libraryId: String, direction: ComicReadingDirection) async throws
  func setSeriesDirectionOverride(seriesKey: String, direction: ComicReadingDirection?) async throws
}

public extension ComicReadingDirectionPreferencesStore {
  var hasLoadedPreferencesFlow: CurrentValueFlow<Bool> { isHydratedFlow }
}

public final class UserDefaultsComicReadingDirectionPreferencesStore:
  ComicReadingDirectionPreferencesStore
{
  public let hasLoadedPreferencesFlow = CurrentValueFlow(false)
  public let isHydratedFlow = CurrentValueFlow(false)
  public let preferencesFlow = CurrentValueFlow(ComicReadingDirectionPreferences())
  private let dataStore: any PreferencesDataStore
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "comic_reading_direction_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    let loaded = hasLoadedPreferencesFlow
    let hydration = isHydratedFlow
    let preferences = preferencesFlow
    scope.launch {
      try await collectComicPreferences(dataStore: dataStore, ioRetryDelayMillis: ioRetryDelayMillis) {
        snapshot in
        let mapped = toComicReadingDirectionPreferences(snapshot ?? PreferencesSnapshot())
        preferences.set(mapped)
        hydration.set(true)
        if snapshot != nil { loaded.set(true) }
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

// Like collectPreferences, but keep the I/O fallback distinct from a successfully read
// empty store. The fallback can unblock the UI, never destructive reconciliation.
func collectComicPreferences(
  dataStore: any PreferencesDataStore, ioRetryDelayMillis: Int64,
  receive: @Sendable (PreferencesSnapshot?) -> Void
) async throws {
  while true {
    do {
      for try await snapshot in dataStore.data {
        try Task.checkCancellation()
        receive(snapshot)
      }
      return
    } catch is PreferencesIOError {
      try Task.checkCancellation()
      receive(nil)
      if ioRetryDelayMillis > 0 { try await Task.sleep(for: .milliseconds(ioRetryDelayMillis)) }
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
