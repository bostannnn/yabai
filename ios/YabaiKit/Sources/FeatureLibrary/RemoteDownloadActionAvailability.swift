import CoreModel
import Foundation

public struct RemoteDownloadActionAvailability: Hashable, Sendable, ModelCopying {
  public var downloadableItemIds: ModelStringSet
  public var deletableDownloadedItemIds: ModelStringSet
  public var activeDownloadingItemIds: ModelStringSet
  public init(
    downloadableItemIds: ModelStringSet = [], deletableDownloadedItemIds: ModelStringSet = [],
    activeDownloadingItemIds: ModelStringSet = []
  ) {
    self.downloadableItemIds = downloadableItemIds
    self.deletableDownloadedItemIds = deletableDownloadedItemIds
    self.activeDownloadingItemIds = activeDownloadingItemIds
  }
}

public func buildRemoteDownloadActionAvailability(
  sourceItems: [ReadableItem], allItems: [ReadableItem], downloadedItemIds: ModelStringSet,
  downloadingItemIds: ModelStringSet
) -> RemoteDownloadActionAvailability {
  let known = ModelStringMap((sourceItems + allItems).map { ($0.id, $0) })
  var active = downloadingItemIds
  for id in downloadingItemIds {
    if let item = known[id] {
      for tracked in trackedRemoteDownloadItemIds(selectedItem: item, items: allItems) {
        active.insert(tracked)
      }
    }
  }
  return buildRemoteDownloadActionAvailability(
    sourceItems: sourceItems, downloadedItemIds: downloadedItemIds, activeDownloadingItemIds: active
  ) {
    resolveRemoteDownloadActionItems(selectedItem: $0, items: allItems)
  }
}
internal func buildRemoteDownloadActionAvailability(
  sourceItems: [ReadableItem], downloadedItemIds: ModelStringSet,
  activeDownloadingItemIds: ModelStringSet, actionItemsProvider: (ReadableItem) -> [ReadableItem]
) -> RemoteDownloadActionAvailability {
  var downloadable = ModelStringSet()
  var deletable = ModelStringSet()
  for item in sourceItems where item.supportsOfflineDownload() {
    let actions = actionItemsProvider(item)
    if actions.isEmpty { continue }
    if !activeDownloadingItemIds.contains(item.id)
      && actions.contains(where: { !downloadedItemIds.contains($0.id) })
    {
      downloadable.insert(item.id)
    }
    if actions.contains(where: { downloadedItemIds.contains($0.id) }) { deletable.insert(item.id) }
  }
  return RemoteDownloadActionAvailability(
    downloadableItemIds: downloadable, deletableDownloadedItemIds: deletable,
    activeDownloadingItemIds: activeDownloadingItemIds)
}
extension ReadableItem {
  public func supportsOfflineDownload() -> Bool {
    switch sourceType {
    case .GRIMMORY: AppReadableFormats.contains(format)
    case .KAVITA: AppReadableFormats.contains(format) || (sourceType == .KAVITA && isSeriesContainer())
    case .STUMP: ComicReaderFormats.contains(format) || (sourceType == .STUMP && isSeriesContainer())
    case .LOCAL: false
    }
  }
}
