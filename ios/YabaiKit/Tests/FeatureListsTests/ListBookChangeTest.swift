import CoreModel
import Testing
@testable import FeatureLists

struct ListBookChangeTest {
  private func book(_ name: String) -> ReadableItem {
    ReadableItem(id: "grimmory:item:" + name, sourceType: .GRIMMORY, libraryId: "library",
                 title: name, format: .CBZ)
  }

  @Test func removeAllKeepsEachEntryEvenWithoutACatalogAndPreservesTheDateAdded() throws {
    let entries = [book("one").toUserListEntry(position: 0, addedAtEpochMillis: 100),
                   book("two").toUserListEntry(position: 1, addedAtEpochMillis: 200)]
    let list = testList(entries: entries).copy { $0.order = .DateAdded }
    let change = ListBookChange(list: list, picked: ModelStringSet(entries.map(\.itemId)), remove: true)
    #expect(change.after.itemIds.isEmpty)
    #expect(change.removed == entries)
    let rows = change.removed.map { $0.toEntity(listId: list.id) }
    #expect(try wantToReadList(1).toModel(entries: rows).entries == entries)
    #expect(rows.allSatisfy { $0.listId == list.id })
  }

  @Test func serverFailureShowsAtMostThreeMissingTitlesInRemovalOrder() async throws {
    let books = ["one", "two", "three", "four"].map(book)
    let ids = books.map(\.id)
    let client = FakeShelfClient(isOrdered: true)
    client.shelves = [.init(shelf: .init(remoteId: "4", name: "Club"), itemIds: ids)]
    let store = RoomServerShelfStore(dao: FakeServerListDao(), client: client)
    try await store.refresh()
    let shelf = try single(await firstValue(store.shelves))
    var catalog = ModelStringMap<ReadableItem>()
    for book in books { catalog[book.id] = book }
    let list = try shelf.toUserList(catalog)
    let change = ListBookChange(list: list, picked: ModelStringSet(ids), remove: true)
    try await store.removeFromShelf(listId: list.id, itemIds: ids)
    client.itemsByShelf = ["4": []]
    await #expect(throws: ListsError.illegalState("Could not restore one, two, three, ...")) {
      try await change.undo(store: store, originalIds: ids)
    }
  }

  @Test(arguments: [false, true])
  func serverUndoRestoresHiddenPlacesAndReportsSilentlySkippedTitles(skips: Bool) async throws {
    let first = book("one"), last = book("two")
    let original = [first.id, "hidden", last.id]
    let client = FakeShelfClient(isOrdered: true)
    client.shelves = [.init(shelf: .init(remoteId: "4", name: "Club"), itemIds: original)]
    let store = RoomServerShelfStore(dao: FakeServerListDao(), client: client)
    try await store.refresh()
    let shelf = try single(await firstValue(store.shelves))
    let list = try shelf.toUserList([first.id: first, last.id: last])
    let change = ListBookChange(list: list, picked: skips ? [first.id, last.id] : [first.id], remove: true)
    try await store.removeFromShelf(listId: list.id, itemIds: Array(change.after.removedItemIds))
    client.itemsByShelf = ["4": skips ? ["hidden", first.id] : ["hidden", last.id, first.id]]
    do {
      try await change.undo(store: store, originalIds: shelf.itemIds)
      #expect(!skips)
      #expect(client.membershipCalls.last == ListsPair(ListsPair("4", [first.id]), true))
    } catch let error as ListsError {
      #expect(skips)
      #expect(error == .illegalState("Could not restore two"))
      #expect(shelfChangeFailedMessage(sourceName: "Grimmory", error: error).contains("Could not restore two"))
    }
    let expected = skips ? [first.id, "hidden"] : original
    #expect(client.itemsByShelf["4"] == expected)
    #expect(try single(await firstValue(store.shelves)).itemIds == expected)
  }
}

extension ListBookChangeTest {
  @Test func restoredBooksFollowTheirNearestRemainingNeighbour() {
    func check(_ old: String, _ removed: String, _ now: String, _ expected: String) {
      let result = restoredOrder(original: old.map(String.init), current: now.map(String.init),
                                 removed: ModelStringSet(removed.map(String.init)))
      #expect(result.joined() == expected, "Undo \(removed) in \(old) after refresh to \(now)")
    }
    check("ABC", "B", "ACB", "ABC")
    check("ABC", "B", "CAB", "CAB")
    check("ABC", "B", "AXCB", "ABXC")
    check("ABCD", "C", "DAC", "DAC")
    check("ABC", "A", "CBA", "ACB")
    check("ABCDE", "BCD", "EADCB", "EABCD")
    check("AhBC", "B", "hCAB", "hBCA")
    check("ABCDE", "BCD", "AEDB", "ABDE")
  }

  @Test func undoRemovalKeepsAnotherReadersOrderAndNewBooks() async throws {
    let a = book("A"), b = book("B"), c = book("C")
    let original = [a.id, b.id, c.id]
    let client = FakeShelfClient(isOrdered: true)
    client.shelves = [.init(shelf: .init(remoteId: "4", name: "Club"), itemIds: original)]
    let store = RoomServerShelfStore(dao: FakeServerListDao(), client: client)
    try await store.refresh()
    let shelf = try single(await firstValue(store.shelves))
    let list = try shelf.toUserList([a.id: a, b.id: b, c.id: c])
    let change = ListBookChange(list: list, picked: [b.id], remove: true)
    try await store.removeFromShelf(listId: list.id, itemIds: [b.id])
    client.itemsByShelf = ["4": [c.id, a.id, "new", b.id]]
    try await change.undo(store: store, originalIds: original)
    let expected = [c.id, a.id, b.id, "new"]
    #expect(client.itemsByShelf["4"] == expected)
    #expect(try single(await firstValue(store.shelves)).itemIds == expected)
  }

  @Test(arguments: [false, true])
  func undoMoveRefreshesAndRequiresTheExactOrderIncludingHiddenIds(conflict: Bool) async throws {
    let a = book("A"), b = book("B")
    let original = [a.id, "hidden", b.id]
    let client = FakeShelfClient(isOrdered: true)
    client.shelves = [.init(shelf: .init(remoteId: "4", name: "Club"), itemIds: original)]
    let store = RoomServerShelfStore(dao: FakeServerListDao(), client: client)
    try await store.refresh()
    let shelf = try single(await firstValue(store.shelves))
    let list = try shelf.toUserList([a.id: a, b.id: b])
    let change = ListBookChange(list: list, picked: [b.id], remove: false)
    client.itemsByShelf = ["4": original]
    try await store.refreshList(listId: list.id, force: true)
    try await store.reorder(listId: list.id, orderedItemIds: change.after.itemIds)
    #expect(client.itemsByShelf["4"] == [b.id, "hidden", a.id])
    client.moves = []
    if conflict {
      let elsewhere = [b.id, a.id, "hidden"]
      client.itemsByShelf = ["4": elsewhere]
      await #expect(throws: ListsError.illegalState("this list was changed somewhere else.")) {
        try await change.undo(store: store, originalIds: original)
      }
      #expect(client.moves.isEmpty && client.itemsByShelf["4"] == elsewhere)
      #expect(try single(await firstValue(store.shelves)).itemIds == elsewhere)
    } else {
      try await change.undo(store: store, originalIds: original)
      #expect(client.itemsByShelf["4"] == original)
    }
    #expect(client.itemFetches == 2 && client.membershipCalls.isEmpty)
  }

  @Test(arguments: [false, true])
  func failedBatchRefreshesEvenDuringCooldownAndReportsOnlyMissingBooks(offline: Bool) async throws {
    let a = book("A"), b = book("B")
    let ids = [a.id, b.id]
    let client = FakeShelfClient(isOrdered: true)
    client.shelves = [.init(shelf: .init(remoteId: "4", name: "Club"), itemIds: ids)]
    let store = RoomServerShelfStore(dao: FakeServerListDao(), client: client)
    try await store.refresh()
    let shelf = try single(await firstValue(store.shelves))
    let list = try shelf.toUserList([a.id: a, b.id: b])
    let change = ListBookChange(list: list, picked: ModelStringSet(ids), remove: true)
    try await store.refreshList(listId: list.id, force: true)
    // The local list is empty. The remote accepted A before failing on B.
    client.itemsByShelf = ["4": [a.id]]
    client.failMembership = true
    client.failItemFetch = offline
    let reason = offline ? "Refused." : "Could not restore B"
    await #expect(throws: ListsError.illegalState(reason)) {
      try await change.undo(store: store, originalIds: ids)
    }
    #expect(client.itemFetches == 2 && client.moves.isEmpty)
    #expect(try single(await firstValue(store.shelves)).itemIds == (offline ? [] : [a.id]))
  }
}
