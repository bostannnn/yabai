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
    let current: [String]
    if removed.isEmpty {
      current = try await refreshedIds(store)
      // The forward move only names catalog books. Hidden IDs keep their slots.
      let expected = try fullOrder(originalIds, after.itemIds)
      guard current.elementsEqual(expected, by: textEquals) else {
        throw ListsError.illegalState("this list was changed somewhere else.")
      }
    } else {
      try Task.checkCancellation()
      do {
        try await store.setInShelf(listId: list.id, items: removed.map { $0.asReadableItem() }, inShelf: true)
        current = try await refreshedIds(store)
      } catch {
        try await recover(store, from: error)
      }
    }
    do {
      if before.isServerShelf {
        try await store.setOrder(listId: list.id, order: before.order)
      } else {
        let order = removed.isEmpty ? originalIds
          : restoredOrder(original: originalIds, current: current, removed: after.removedItemIds)
        try await store.reorder(listId: list.id, orderedItemIds: order)
      }
    } catch {
      try await recover(store, from: error)
    }
    try Task.checkCancellation()
    try checkRestored(current)
  }

  private func recover(_ store: any ServerShelfStore, from error: any Error) async throws -> Never {
    if isCancellation(error) { throw CancellationError() }
    try Task.checkCancellation()
    // A server can accept a prefix of the batch before rejecting a book.
    let recovery = try await runSuspendCatching { try await refreshedIds(store) }
    try Task.checkCancellation()
    if case .success(let ids) = recovery { try checkRestored(ids) }
    throw error
  }

  private func refreshedIds(_ store: any ServerShelfStore) async throws -> [String] {
    try Task.checkCancellation()
    try await store.refreshList(listId: list.id, force: true)
    let shelves = try await store.shelves.first { _ in true }
    try Task.checkCancellation()
    guard let current = shelves?.first(where: { textEquals($0.id, list.id) }) else {
      throw ListsError.illegalState("This list is unavailable")
    }
    return current.itemIds
  }

  private func checkRestored(_ ids: [String]) throws {
    let restored = ModelStringSet(ids)
    let missing = removed.filter { !restored.contains($0.itemId) }
    if !missing.isEmpty {
      let titles = missing.prefix(3).map(\.title).joined(separator: ", ")
      throw ListsError.illegalState("Could not restore " + titles + (missing.count > 3 ? ", ..." : ""))
    }
  }
}

/// Keep the server's surviving books in order. A run of restored neighbours
/// follows its last surviving predecessor, even if that predecessor moved.
func restoredOrder(original: [String], current: [String], removed: ModelStringSet) -> [String] {
  let present = ModelStringSet(current)
  var predecessor: String?
  var front: [String] = []
  var following = ModelStringMap<[String]>()
  for id in original where present.contains(id) {
    if !removed.contains(id) {
      predecessor = id
    } else if let predecessor {
      following[predecessor, default: []].append(id)
    } else {
      front.append(id)
    }
  }
  var result = front
  for id in current where !removed.contains(id) {
    result.append(id)
    if let neighbours = following[id] { result.append(contentsOf: neighbours) }
  }
  return result
}
