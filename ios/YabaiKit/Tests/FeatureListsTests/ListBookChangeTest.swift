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
