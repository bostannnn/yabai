import CoreModel

public func resolveInheritedComicReaderMode(
  item: ReadableItem, preferences: ComicReaderModePreferences
) -> ComicReaderMode {
  item.comicSeriesPreferenceKey().flatMap { preferences.seriesModesByKey[$0] }
    ?? preferences.libraryModesById[item.libraryId] ?? .paged
}

public func resolveComicReaderMode(
  item: ReadableItem, itemOverride: ComicReaderMode?, preferences: ComicReaderModePreferences
) -> ComicReaderMode {
  itemOverride ?? resolveInheritedComicReaderMode(item: item, preferences: preferences)
}

public func normalizeComicSeriesModeOverride(
  item: ReadableItem, selectedMode: ComicReaderMode, preferences: ComicReaderModePreferences
) -> ComicReaderMode? {
  let inherited = preferences.libraryModesById[item.libraryId] ?? .paged
  return selectedMode == inherited ? nil : selectedMode
}

public func normalizeComicItemModeOverride(
  item: ReadableItem, selectedMode: ComicReaderMode, preferences: ComicReaderModePreferences
) -> ComicReaderMode? {
  let inherited = resolveInheritedComicReaderMode(item: item, preferences: preferences)
  return selectedMode == inherited ? nil : selectedMode
}
