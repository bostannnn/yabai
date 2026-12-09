// Port of RemoteDownloadRequestScope.kt. Keep behavior aligned with Android.
import Foundation

public func trackedRemoteDownloadItemIds(selectedItem: ReadableItem, items: [ReadableItem])
  -> ModelStringSet
{
  var result: ModelStringSet = [selectedItem.id]
  for item in resolveRemoteDownloadActionItems(selectedItem: selectedItem, items: items) {
    result.insert(item.id)
  }
  if let key = selectedItem.kavitaSeriesGroupKey() { result.insert(kavitaSeriesContainerId(key)) }
  if let key = selectedItem.stumpSeriesGroupKey() { result.insert(stumpSeriesContainerId(key)) }
  return result
}
