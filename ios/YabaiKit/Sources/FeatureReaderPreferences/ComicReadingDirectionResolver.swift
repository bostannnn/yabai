import CoreModel

public struct ComicReadingDirectionPreferences: Hashable, Sendable {
  public var libraryDirectionsById: ModelStringMap<ComicReadingDirection>
  public var seriesDirectionsByKey: ModelStringMap<ComicReadingDirection>
  public init(
    libraryDirectionsById: ModelStringMap<ComicReadingDirection> = [:],
    seriesDirectionsByKey: ModelStringMap<ComicReadingDirection> = [:]
  ) {
    self.libraryDirectionsById = libraryDirectionsById
    self.seriesDirectionsByKey = seriesDirectionsByKey
  }
}

public func resolveInheritedComicReadingDirection(
  item: ReadableItem, preferences: ComicReadingDirectionPreferences
) -> ComicReadingDirection {
  item.comicSeriesPreferenceKey().flatMap { preferences.seriesDirectionsByKey[$0] }
    ?? preferences.libraryDirectionsById[item.libraryId] ?? .ltr
}

public func resolveComicReadingDirection(
  item: ReadableItem, itemOverride: ComicReadingDirection?,
  preferences: ComicReadingDirectionPreferences
) -> ComicReadingDirection {
  itemOverride ?? resolveInheritedComicReadingDirection(item: item, preferences: preferences)
}

public func normalizeComicSeriesDirectionOverride(
  item: ReadableItem, selectedDirection: ComicReadingDirection,
  preferences: ComicReadingDirectionPreferences
) -> ComicReadingDirection? {
  let inherited = preferences.libraryDirectionsById[item.libraryId] ?? .ltr
  return selectedDirection == inherited ? nil : selectedDirection
}

public func normalizeComicItemDirectionOverride(
  item: ReadableItem, selectedDirection: ComicReadingDirection,
  preferences: ComicReadingDirectionPreferences
) -> ComicReadingDirection? {
  let inherited = resolveInheritedComicReadingDirection(item: item, preferences: preferences)
  return selectedDirection == inherited ? nil : selectedDirection
}
