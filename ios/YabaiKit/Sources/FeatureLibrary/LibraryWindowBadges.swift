import CoreModel
import Foundation

public struct LibraryWindowBadges: Hashable, Sendable, ModelCopying {
  public var displayProgressByItemId: ModelStringMap<ItemProgressSummary>
  public var displayRatingByItemId: ModelStringMap<LibraryRatingBadgeState>
  public var downloadActionAvailability: RemoteDownloadActionAvailability
  public var locallyAvailableItemIds: ModelStringSet
  public init(
    displayProgressByItemId: ModelStringMap<ItemProgressSummary> = [:],
    displayRatingByItemId: ModelStringMap<LibraryRatingBadgeState> = [:],
    downloadActionAvailability: RemoteDownloadActionAvailability =
      RemoteDownloadActionAvailability(), locallyAvailableItemIds: ModelStringSet = []
  ) {
    self.displayProgressByItemId = displayProgressByItemId
    self.displayRatingByItemId = displayRatingByItemId
    self.downloadActionAvailability = downloadActionAvailability
    self.locallyAvailableItemIds = locallyAvailableItemIds
  }
}
extension ModelStringMap {
  func overlaidBy(_ other: Self) -> Self {
    if isEmpty { return other }
    if other.isEmpty { return self }
    var result = self
    for (key, value) in other { result[key] = value }
    return result
  }
}
extension ModelStringSet {
  func unionWith(_ other: Self) -> Self {
    if isEmpty { return other }
    if other.isEmpty { return self }
    var result = self
    for value in other { result.insert(value) }
    return result
  }
}
extension LibraryItemActionContext {
  public func withWindowBadges(_ windowBadges: LibraryWindowBadges) -> Self {
    copy {
      $0.progressByItemId = windowBadges.displayProgressByItemId.overlaidBy(progressByItemId)
      $0.locallyAvailableItemIds = locallyAvailableItemIds.unionWith(
        windowBadges.locallyAvailableItemIds)
      $0.downloadableItemIds = downloadableItemIds.unionWith(
        windowBadges.downloadActionAvailability.downloadableItemIds)
      $0.deletableDownloadedItemIds = deletableDownloadedItemIds.unionWith(
        windowBadges.downloadActionAvailability.deletableDownloadedItemIds)
      $0.downloadingItemIds = downloadingItemIds.unionWith(
        windowBadges.downloadActionAvailability.activeDownloadingItemIds)
    }
  }
}
internal struct LibraryWindowSignature: Hashable, Sendable {
  let size: Int
  let firstId: [UInt16]?
  let lastId: [UInt16]?
  init(_ items: [ReadableItem]) {
    size = items.count
    firstId = items.first.map { textKey($0.id) }
    lastId = items.last.map { textKey($0.id) }
  }
}
internal func resolveLibraryWindowBadges(
  renderedItems: [ReadableItem], resolver: ([ReadableItem]) async throws -> LibraryWindowBadges,
  isNeeded: Bool = true, emit: (LibraryWindowBadges) async throws -> Void
) async rethrows {
  if renderedItems.isEmpty || !isNeeded {
    try await emit(LibraryWindowBadges())
    return
  }
  if renderedItems.count > 30 { try await emit(resolver(Array(renderedItems.prefix(30)))) }
  try await emit(resolver(renderedItems))
}
public func computeLibraryWindowBadges(
  source: SourceType, rootItems: [ReadableItem], issuesBySeriesKey: ModelStringMap<[ReadableItem]>,
  memberItems: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>,
  ratingByItemId: ModelStringMap<Int>, downloadedItemIds: ModelStringSet,
  locallyAvailableItemIds: ModelStringSet, downloadingItemIds: ModelStringSet
) -> LibraryWindowBadges {
  var progress = progressByItemId
  let container = containerFactory(source)
  if let container {
    progress = progress.overlaidBy(
      buildCompletedRootSeriesProgressByItemId(
        issuesBySeriesKey: issuesBySeriesKey, progressByItemId: progressByItemId,
        seriesContainerId: container))
  }
  var ratings = ModelStringMap<LibraryRatingBadgeState>()
  for (id, rating) in ratingByItemId where progressByItemId[id]?.isComplete == true {
    ratings[id] = itemRatingBadgeState(rating)
  }
  if let container {
    ratings.putSeriesAverageRatings(
      issuesBySeriesKey: issuesBySeriesKey, ratingByItemId: ratingByItemId,
      seriesContainerId: container)
  }
  let downloads = buildRemoteDownloadActionAvailability(
    sourceItems: rootItems, allItems: rootItems + memberItems, downloadedItemIds: downloadedItemIds,
    downloadingItemIds: downloadingItemIds)
  return LibraryWindowBadges(
    displayProgressByItemId: progress, displayRatingByItemId: ratings,
    downloadActionAvailability: downloads, locallyAvailableItemIds: locallyAvailableItemIds)
}
