// Port of RemoteDownloadActionItems.kt. Keep behavior aligned with Android.
import Foundation

public func resolveRemoteDownloadActionItems(selectedItem: ReadableItem, items: [ReadableItem])
  -> [ReadableItem]
{
  if selectedItem.isSeriesContainer() {
    return selectedItem.remoteId.map { key in
      items.filter { $0.sourceType == selectedItem.sourceType && $0.belongsToSeries(key) }
    } ?? []
  }
  return [selectedItem]
}
