import CoreModel

extension DownloadEntry {
  internal func displayItemForDownloads(itemResolver: (String) -> ReadableItem?) throws
    -> ReadableItem?
  {
    let preferredItemId: String
    if status == .Completed && totalItemCount > 1 {
      preferredItemId = selectedItemId
    } else if let currentItemId {
      preferredItemId = currentItemId
    } else if completedItemIds.count == 1, let first = completedItemIds.first(where: { _ in true })
    {
      preferredItemId = first
    } else if actionItems.count == 1, let first = actionItems.first {
      preferredItemId = first.id
    } else {
      preferredItemId = selectedItemId
    }
    if let item = itemResolver(preferredItemId) ?? itemResolver(selectedItemId) { return item }
    return try (actionItems.first { textEquals($0.id, preferredItemId) } ?? actionItems.first)?
      .toReadableItem()
  }
}
