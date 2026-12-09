import CoreModel
import Foundation

public struct LibraryDirectionNormalizationPlan: Hashable, Sendable {
  public var seriesOverrideUpdatesByKey: ModelStringMap<ComicReadingDirection?>
  public var itemOverrideUpdatesByItemId: ModelStringMap<ComicReadingDirection?>
  public init(
    seriesOverrideUpdatesByKey: ModelStringMap<ComicReadingDirection?> = [:],
    itemOverrideUpdatesByItemId: ModelStringMap<ComicReadingDirection?> = [:]
  ) {
    self.seriesOverrideUpdatesByKey = seriesOverrideUpdatesByKey
    self.itemOverrideUpdatesByItemId = itemOverrideUpdatesByItemId
  }
  public var isEmpty: Bool {
    seriesOverrideUpdatesByKey.isEmpty && itemOverrideUpdatesByItemId.isEmpty
  }
}

public func buildComicReadingDirectionReconciliationPlan(
  preferences: ComicReadingDirectionPreferences, items: [ReadableItem],
  itemOverridesByItemId: ModelStringMap<ComicReadingDirection>
) -> LibraryDirectionNormalizationPlan {
  var plan = LibraryDirectionNormalizationPlan()
  var nextPreferences = preferences
  for (seriesKey, currentOverride) in preferences.seriesDirectionsByKey {
    guard let delimiter = seriesKey.range(of: "::", options: .literal) else { continue }
    let libraryId = String(seriesKey[..<delimiter.lowerBound])
    guard nonblank(libraryId) != nil else { continue }
    let inherited = preferences.libraryDirectionsById[libraryId] ?? .ltr
    if currentOverride == inherited {
      plan.seriesOverrideUpdatesByKey[seriesKey] = .some(nil)
      nextPreferences.seriesDirectionsByKey[seriesKey] = nil
    }
  }
  for item in items where item.kind == .COMIC {
    guard let current = itemOverridesByItemId[item.id] else { continue }
    let normalized = normalizeComicItemDirectionOverride(
      item: item, selectedDirection: current, preferences: nextPreferences)
    if normalized != current { plan.itemOverrideUpdatesByItemId[item.id] = .some(normalized) }
  }
  return plan
}
