import CoreModel
import FeatureLibrary

extension Array where Element == ReadableItem {
  public func byIdOf(_ lists: [FinishedList]) -> ModelStringMap<ReadableItem> {
    let wanted = ModelStringSet(lists.flatMap(\.itemIds))
    guard !wanted.isEmpty else { return [:] }
    return ModelStringMap(filter { wanted.contains($0.id) }.map { ($0.id, $0) })
  }
}

extension UserListPageState {
  public func filterFacets(tagKindOf: (String) -> LibraryTagKind) -> LibraryFilterFacets {
    let progress = ModelStringMap(books.map { ($0.item?.id ?? $0.entry.itemId, $0.progress) })
    func status(_ item: ReadableItem) -> LibraryReadingStatus? { (progress[item.id] ?? nil).readingStatus() }
    return buildContextualLibraryFilterFacets(
      items: listItems, filters: narrowing, downloadedRemoteItemIds: onDeviceItemIds,
      readingStatusProvider: status
    ).withTagFacets(buildLibraryTagFilterFacets(
      items: listItems, filters: narrowing, tagKindOf: tagKindOf, downloadedRemoteItemIds: onDeviceItemIds,
      readingStatusProvider: status))
  }
}
