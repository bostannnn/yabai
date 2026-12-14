import CoreModel

extension AppUiState {
  public func readerCompletionOrder(currentItemId: String) -> [String] {
    guard let ids = readerListContext?.itemIds, ids.contains(where: { textEquals($0, currentItemId) })
    else { return [] }
    return ids
  }
}

public func listCompletionCandidates(
  found: [ReadableItem], fallbackItems: [ReadableItem], orderedItemIds: [String]
) -> [ReadableItem] {
  let foundIDs = ModelStringSet(found.map(\.id))
  let wanted = ModelStringSet(orderedItemIds)
  return found + fallbackItems.filter { wanted.contains($0.id) && !foundIDs.contains($0.id) }
}
