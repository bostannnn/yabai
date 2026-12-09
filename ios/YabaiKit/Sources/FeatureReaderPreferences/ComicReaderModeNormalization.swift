import CoreModel
import Foundation

public struct LibraryModeNormalizationPlan: Hashable, Sendable {
  public var seriesOverrideUpdatesByKey: ModelStringMap<ComicReaderMode?>
  public var itemOverrideUpdatesByItemId: ModelStringMap<ComicReaderMode?>
  public init(
    seriesOverrideUpdatesByKey: ModelStringMap<ComicReaderMode?> = [:],
    itemOverrideUpdatesByItemId: ModelStringMap<ComicReaderMode?> = [:]
  ) {
    self.seriesOverrideUpdatesByKey = seriesOverrideUpdatesByKey
    self.itemOverrideUpdatesByItemId = itemOverrideUpdatesByItemId
  }
  public var isEmpty: Bool {
    seriesOverrideUpdatesByKey.isEmpty && itemOverrideUpdatesByItemId.isEmpty
  }
}

public func buildComicReaderModeReconciliationPlan(
  preferences: ComicReaderModePreferences, items: [ReadableItem],
  itemOverridesByItemId: ModelStringMap<ComicReaderMode>
) -> LibraryModeNormalizationPlan {
  var plan = LibraryModeNormalizationPlan()
  var nextPreferences = preferences
  for (seriesKey, currentOverride) in preferences.seriesModesByKey {
    guard let delimiter = seriesKey.range(of: "::", options: .literal) else { continue }
    let libraryId = String(seriesKey[..<delimiter.lowerBound])
    guard nonblank(libraryId) != nil else { continue }
    let inherited = preferences.libraryModesById[libraryId] ?? .paged
    if currentOverride == inherited {
      plan.seriesOverrideUpdatesByKey[seriesKey] = .some(nil)
      nextPreferences.seriesModesByKey[seriesKey] = nil
    }
  }
  for item in items where item.kind == .COMIC {
    guard let current = itemOverridesByItemId[item.id] else { continue }
    let normalized = normalizeComicItemModeOverride(
      item: item, selectedMode: current, preferences: nextPreferences)
    if normalized != current { plan.itemOverrideUpdatesByItemId[item.id] = .some(normalized) }
  }
  return plan
}
