import CoreModel

/// The Undo action keeps the original entries even if the catalog changes.
public struct ListBookChange: Sendable {
  public let list: UserList
  public let before: UserListDraft
  public let removed: [UserListEntry]
  public let after: UserListDraft

  public init(list: UserList, picked: ModelStringSet, remove: Bool) {
    self.list = list
    before = list.toDraft()
    removed = remove ? list.entries.filter { picked.contains($0.itemId) } : []
    after = list.changingBooks(remove ? ModelStringSet(removed.map(\.itemId)) : picked, remove: remove)
  }

  public func undo(store: any UserListStore) async throws {
    if removed.isEmpty {
      try await store.setOrder(listId: list.id, order: before.order)
      try await store.reorder(listId: list.id, orderedItemIds: before.itemIds)
    } else {
      try await store.restoreEntries(list: list, removed: removed)
    }
  }

  public func undo(store: any ServerShelfStore, originalIds: [String]) async throws {
    if !removed.isEmpty {
      try await store.setInShelf(listId: list.id, items: removed.map { $0.asReadableItem() }, inShelf: true)
      try await store.refreshList(listId: list.id, force: true)
    }
    if before.isServerShelf {
      try await store.setOrder(listId: list.id, order: before.order)
    } else {
      try await store.reorder(listId: list.id, orderedItemIds: originalIds)
    }
    guard !removed.isEmpty else { return }
    let shelves = try await store.shelves.first { _ in true }
    try Task.checkCancellation()
    guard let current = shelves?.first(where: { textEquals($0.id, list.id) }) else {
      throw ListsError.illegalState("This list is unavailable")
    }
    let restored = ModelStringSet(current.itemIds)
    let missing = removed.filter { !restored.contains($0.itemId) }
    if !missing.isEmpty {
      let titles = missing.prefix(3).map(\.title).joined(separator: ", ")
      throw ListsError.illegalState("Could not restore " + titles + (missing.count > 3 ? ", ..." : ""))
    }
  }
}
