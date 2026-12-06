// Port of RemoteDownloadRequestScope.kt. Keep behavior aligned with Android.
import Foundation

public func trackedRemoteDownloadItemIds(selectedItem: ReadableItem, items: [ReadableItem])
  -> ModelStringSet
{
  var result = ModelStringSet(
    resolveRemoteDownloadActionItems(selectedItem: selectedItem, items: items).map(\.id))
  result.insert(selectedItem.id)
  if let key = selectedItem.kavitaSeriesGroupKey() { result.insert(kavitaSeriesContainerId(key)) }
  if let key = selectedItem.stumpSeriesGroupKey() { result.insert(stumpSeriesContainerId(key)) }
  return result
}
