// Port of RemoteDownloadRequestScope.kt. Keep behavior aligned with Android.
import Foundation

public func trackedRemoteDownloadItemIds(selectedItem: ReadableItem, items: [ReadableItem])
  -> ModelStringSet
{
  var result: ModelStringSet = [selectedItem.id]
  for item in resolveRemoteDownloadActionItems(selectedItem: selectedItem, items: items) {
    result.insert(item.id)
  }
  // seriesGroupKey only exists when this source has a grouping policy.
  if let key = selectedItem.seriesGroupKey(),
    let id = try? seriesContainerId(sourceType: selectedItem.sourceType, seriesKey: key)
  { result.insert(id) }
  return result
}
