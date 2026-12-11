import CoreDatabase
import CoreModel

@testable import FeatureLists

actor FakeServerListDao: ServerListsDao {
  nonisolated let lists = CurrentValueFlow(ModelStringMap<ServerListEntity>())
  nonisolated let items = CurrentValueFlow<[ServerListItemEntity]>([])
  nonisolated func observeLists() -> ModelFlow<[ServerListEntity]> {
    mapListsFlow(lists) { $0.values }
  }
  nonisolated func observeItems() -> ModelFlow<[ServerListItemEntity]> { items.flow }
  func getList(listId: String) -> ServerListEntity? { lists.value[listId] }
  func getLists(sourceType: String, kind: String) -> [ServerListEntity] {
    lists.value.values.filter { textEquals($0.sourceType, sourceType) && textEquals($0.kind, kind) }
  }
  func getItems(listId: String) -> [ServerListItemEntity] {
    items.value.filter { textEquals($0.listId, listId) }.sorted { $0.position < $1.position }
  }
  func upsertList(list: ServerListEntity) { lists.update { $0[list.id] = list } }
  func upsertLists(_ rows: [ServerListEntity]) { for row in rows { upsertList(list: row) } }
  func replaceKind(
    sourceType: String, kind: String, lists rows: [ServerListEntity],
    items new: [ServerListItemEntity]
  ) {
    let ids = ModelStringSet(getLists(sourceType: sourceType, kind: kind).map(\.id))
    items.update { $0.removeAll { ids.contains($0.listId) } }
    lists.update {
      $0 = ModelStringMap(
        $0.filter {
          !textEquals($0.value.sourceType, sourceType) || !textEquals($0.value.kind, kind)
        }.map { ($0.key, $0.value) })
    }
    upsertLists(rows)
    upsertItems(new)
  }
  func upsertItems(_ rows: [ServerListItemEntity]) {
    let keys = Set(rows.map { ListsPair(textKey($0.listId), textKey($0.itemId)) })
    items.update {
      $0 = $0.filter { !keys.contains(ListsPair(textKey($0.listId), textKey($0.itemId))) } + rows
    }
  }
  func replaceItems(listId: String, itemIds: [String]) {
    items.update { $0.removeAll { textEquals($0.listId, listId) } }
    upsertItems(
      itemIds.enumerated().map {
        ServerListItemEntity(listId: listId, itemId: $0.element, position: $0.offset)
      })
  }
  func addItems(listId: String, itemIds: [String]) {
    let existing = getItems(listId: listId)
    let ids = ModelStringSet(getItems(listId: listId).map(\.itemId))
    var next = (existing.map(\.position).max() ?? -1) + 1
    let added = distinctText(itemIds).filter { !ids.contains($0) }.map { id in
      defer { next += 1 }
      return ServerListItemEntity(listId: listId, itemId: id, position: next)
    }
    if !added.isEmpty { upsertItems(added) }
  }
  func deleteItems(listId: String, itemIds: [String]) {
    let ids = ModelStringSet(itemIds)
    items.update { $0.removeAll { textEquals($0.listId, listId) && ids.contains($0.itemId) } }
  }
  func deleteList(listId: String) {
    items.update { $0.removeAll { textEquals($0.listId, listId) } }
    lists.update { $0[listId] = nil }
  }
}
