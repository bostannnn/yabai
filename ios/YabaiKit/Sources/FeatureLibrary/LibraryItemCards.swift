import CoreModel

extension ReadableItem {
  internal func isDownloaded(downloadedItemIds: ModelStringSet) -> Bool {
    downloadedItemIds.contains(id)
  }
}
internal func shouldPrefetchRemoteCover(item: ReadableItem) -> Bool { item.sourceType != .LOCAL }
