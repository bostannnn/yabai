import CoreDatabase
import CoreModel

public func planRemoteCatalogRefresh(
  sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
  stored: StoredRemoteCatalog
) -> RemoteCatalogDelta? {
  let storedById = ModelStringMap(stored.items.map { ($0.id, $0) })
  let upsertItems = items.filter { item in
    guard let old = storedById[item.id] else { return true }
    return old != item.copy { $0.updatedAtEpochMillis = old.updatedAtEpochMillis }
  }
  let incomingIds = ModelStringSet(items.map(\.id))
  let removeItemIds = ModelStringSet(storedById.keys.filter { !incomingIds.contains($0) })
  let librariesChanged =
    libraries.sorted { textLess($0.id, $1.id) }
    != stored.libraries.sorted { textLess($0.id, $1.id) }
  if upsertItems.isEmpty && removeItemIds.isEmpty && !librariesChanged { return nil }
  return RemoteCatalogDelta(
    sourceType: sourceType, libraries: libraries, upsertItems: upsertItems,
    removeItemIds: removeItemIds)
}
