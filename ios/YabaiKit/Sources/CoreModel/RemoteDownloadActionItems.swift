// Port of RemoteDownloadActionItems.kt. Keep behavior aligned with Android.
import Foundation

public func resolveRemoteDownloadActionItems(selectedItem: ReadableItem, items: [ReadableItem])
  -> [ReadableItem]
{
  if selectedItem.isKavitaSeriesContainer() {
    return selectedItem.remoteId.map { key in items.filter { $0.belongsToKavitaSeries(key) } } ?? []
  }
  if selectedItem.isStumpSeriesContainer() {
    return selectedItem.remoteId.map { key in items.filter { $0.belongsToStumpSeries(key) } } ?? []
  }
  return [selectedItem]
}
