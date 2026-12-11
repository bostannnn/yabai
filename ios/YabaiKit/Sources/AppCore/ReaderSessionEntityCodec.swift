import CoreDatabase
import CoreModel
import FeatureReaderComics
import FeatureReaderCore

extension ReaderSessionStateEntity {
  func toSnapshot() -> ReaderSessionSnapshot {
    var preferences = ModelStringMap<String>()
    for (key, value) in [
      (ComicsReadingDirectionKey, readingDirection), (ComicsPageFitModeKey, pageFitMode),
      (ComicsSpreadModeKey, spreadMode),
    ] where nonblank(value) != nil { preferences[key] = value }
    for (key, value) in preferencesJson.toReaderPreferencesMap() { preferences[key] = value }
    return ReaderSessionSnapshot(itemId: itemId, pageCount: pageCount, preferences: preferences)
  }
}
extension ReaderSessionSnapshot {
  func toEntity(clock: @Sendable () -> Int64 = { currentEpochMillis() }) -> ReaderSessionStateEntity
  {
    ReaderSessionStateEntity(
      itemId: itemId, page: nil, pageCount: pageCount,
      readingDirection: preferences[ComicsReadingDirectionKey] ?? "",
      pageFitMode: preferences[ComicsPageFitModeKey] ?? "",
      spreadMode: preferences[ComicsSpreadModeKey] ?? "",
      preferencesJson: preferences.toReaderPreferencesJson(), updatedAtEpochMillis: clock())
  }
}
