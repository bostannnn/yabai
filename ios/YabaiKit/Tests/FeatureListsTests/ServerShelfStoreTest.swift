import CoreModel
import FeatureLibrary
import Synchronization
import Testing

@testable import FeatureLists

struct ServerShelfStoreTest {
  let client = FakeShelfClient(), dao = FakeServerListDao(), clock = CurrentValueFlow<Int64>(1000)
  func store(_ client: FakeShelfClient? = nil) -> RoomServerShelfStore<FakeServerListDao> {
    RoomServerShelfStore(dao: dao, client: client ?? self.client, now: { clock.value })
  }
  func rows(_ store: RoomServerShelfStore<FakeServerListDao>) async throws -> [ServerShelf] {
    try await firstValue(store.shelves)
  }
  @Test("opening Lists again within the cooldown reads nothing, and force reads at once")
  func cooldown() async throws {
    let store = store()
    client.shelves = [contents("3", "Book club", ["12"])]
    try await store.refresh()
    clock.update { $0 += ShelfRefreshCooldownMillis - 1 }
    try await store.refresh()
    #expect(client.fetchCount == 1)
    try await store.refresh(force: true)
    #expect(client.fetchCount == 2)
    clock.update { $0 += ShelfRefreshCooldownMillis }
    try await store.refresh()
    #expect(client.fetchCount == 3)
  }
  @Test("a failed refresh keeps what was there and waits out the cooldown too") func failure()
    async throws
  {
    let store = store()
    client.shelves = [contents("3", "Book club", ["12"])]
    try await store.refresh()
    clock.update { $0 += ShelfRefreshCooldownMillis }
    client.failFetch = true
    do { try await store.refresh() } catch {}
    clock.update { $0 += 1 }
    try await store.refresh()
    #expect(client.fetchCount == 2)
    #expect(try await rows(store).map { $0.remote.name } == ["Book club"])
  }
  @Test("nothing is read or dropped while the source is not connected") func disconnected()
    async throws
  {
    let store = store()
    client.shelves = [contents("3", "Book club", ["12"])]
    try await store.refresh()
    client.connected = false
    try await store.refresh(force: true)
    #expect(try await rows(store).map { $0.remote.name } == ["Book club"])
  }
  @Test("a refresh keeps the order and Hide finished chosen here and drops shelves that went")
  func preserves() async throws {
    let store = store()
    client.shelves = [
      contents("3", "Book club", ["12", "40"], sortField: "title"),
      contents("4", "Next summer", [], sortField: "addedOn"),
    ]
    try await store.refresh()
    let id = serverShelfId(.GRIMMORY, "3")
    #expect(try await rows(store).map(\.order) == [.Title, .DateAdded])
    try await store.setOrder(listId: id, order: .DateAdded)
    try await store.setHideFinished(listId: id, hideFinished: true)
    client.shelves = [contents("3", "Reading club", ["40"])]
    try await store.refresh(force: true)
    let shelves = try await rows(store)
    #expect(shelves.count == 1)
    let shelf = try #require(shelves.first)
    #expect(shelf.remote.name == "Reading club")
    #expect(shelf.order == .DateAdded)
    #expect(shelf.hideFinished)
    #expect(shelf.itemIds == ["grimmory:item:40"])
  }
  @Test("a book goes on the shelf only once the server took it") func membership() async throws {
    let store = store()
    client.shelves = [contents("3", "Book club", [])]
    try await store.refresh()
    let id = serverShelfId(.GRIMMORY, "3")
    try await store.setInShelf(
      listId: id, items: [book("12"), localBook("x")],
      inShelf: true)
    #expect(try single(await rows(store)).itemIds == ["grimmory:item:12"])
    #expect(client.membershipCalls == [ListsPair(ListsPair("3", ["grimmory:item:12"]), true)])
    client.failWrites = true
    await #expect(throws: ListsError.illegalState("Refused.")) {
      try await store.removeFromShelf(listId: id, itemIds: ["grimmory:item:12"])
    }
    #expect(try single(await rows(store)).itemIds == ["grimmory:item:12"])
  }
  @Test("a new shelf is kept even when its books could not go on it") func failedAdd() async throws
  {
    let store = store()
    client.failMembership = true
    await #expect(throws: ListsError.illegalState("Refused.")) {
      try await store.createShelf(name: "  Book club ", items: [book("12")])
    }
    let shelves = try await rows(store)
    #expect(shelves.count == 1)
    #expect(shelves.first?.remote.name == "Book club")
    #expect(shelves.first?.itemIds == [])
  }
  @Test("renaming and deleting go to the server first") func renameDelete() async throws {
    let store = store()
    client.shelves = [contents("3", "Book club", [], icon: "book", isPublic: true)]
    try await store.refresh()
    let id = serverShelfId(.GRIMMORY, "3")
    try await store.rename(listId: id, name: "Reading club")
    #expect(client.renamed.count == 1)
    #expect(client.renamed.first?.icon == "book")
    #expect(try single(await rows(store)).remote.name == "Reading club")
    try await store.delete(listId: id)
    #expect(client.deleted == ["3"])
    #expect(try await rows(store).isEmpty)
  }
  @Test("a shelf as a list holds the library's books on it and has no Your order") func asList()
    throws
  {
    let shelf = ServerShelf(
      id: "grimmory:shelf:3", sourceType: .GRIMMORY,
      remote: RemoteShelf(remoteId: "3", name: "Book club"), order: .Title, hideFinished: false,
      itemIds: ["grimmory:item:12", "grimmory:item:gone"])
    let list = try shelf.toUserList(["grimmory:item:12": book("12")])
    #expect(list.entries.map(\.itemId) == ["grimmory:item:12"])
    #expect(list.orders == [.DateAdded, .Title])
    #expect(!list.isReadingOrder)
    #expect(list.isEditable)
    #expect(list.tileCaption([:]) == "Shelf · 1 book")
    #expect(
      try !shelf.copy {
        $0.remote.isOwned = false
        $0.remote.isPublic = true
      }.toUserList([:]).isEditable)
  }
  @Test("a shelf's editor starts from the books as the page shows them") func editor() throws {
    let shelf = ServerShelf(
      id: "grimmory:shelf:3", sourceType: .GRIMMORY,
      remote: RemoteShelf(remoteId: "3", name: "Book club"), order: .Title, hideFinished: false,
      itemIds: ["grimmory:item:2", "grimmory:item:1"])
    let draft = try shelf.toUserList([
      "grimmory:item:1": book("1").copy { $0.title = "Alpha" },
      "grimmory:item:2": book("2").copy { $0.title = "Beta" },
    ]).toDraft()
    #expect(draft.isServerShelf)
    #expect(draft.itemIds == ["grimmory:item:1", "grimmory:item:2"])
  }
  @Test(
    "an ordered list read without its books keeps them, and reads them again when its count changed"
  ) func countChange() async throws {
    let client = FakeShelfClient(isOrdered: true)
    let store = store(client)
    client.itemsByShelf = ["4": ["k:1", "k:2"]]
    client.shelves = [
      RemoteShelfContents(
        shelf: RemoteShelf(remoteId: "4", name: "Eclipse War", itemCount: 2), itemIds: nil)
    ]
    try await store.refresh()
    let list = try single(await rows(store))
    #expect(list.itemIds == ["k:1", "k:2"])
    #expect(list.isOrdered)
    #expect(list.order == .Custom)
    #expect(client.itemFetches == 1)
    try await store.refresh(force: true)
    #expect(client.itemFetches == 1)
    client.itemsByShelf = ["4": ["k:1", "k:2", "k:3"]]
    client.shelves = [
      RemoteShelfContents(
        shelf: RemoteShelf(remoteId: "4", name: "Eclipse War", itemCount: 3), itemIds: nil)
    ]
    try await store.refresh(force: true)
    #expect(try single(await rows(store)).itemIds == ["k:1", "k:2", "k:3"])
  }
  @Test(
    "reordering an ordered list moves each book on the server, around books the library doesn't hold"
  ) func reorder() async throws {
    let client = FakeShelfClient(isOrdered: true)
    let store = store(client)
    client.itemsByShelf = ["4": ["a", "hidden", "b", "c"]]
    client.shelves = [
      RemoteShelfContents(
        shelf: RemoteShelf(remoteId: "4", name: "Eclipse War", itemCount: 4), itemIds: nil)
    ]
    try await store.refresh()
    try await store.reorder(listId: serverShelfId(.GRIMMORY, "4"), orderedItemIds: ["c", "a", "b"])
    #expect(try single(await rows(store)).itemIds == ["c", "hidden", "a", "b"])
    #expect(client.itemsByShelf["4"] == ["c", "hidden", "a", "b"])
  }
  @Test("the full order fills the named books' places and leaves the others") func full() throws {
    #expect(try fullOrder(["a", "x", "b", "c"], ["c", "a", "b"]) == ["c", "x", "a", "b"])
  }
  @Test("a new shelf's order follows the server's sort when it says date added") func initial() {
    #expect(initialShelfOrder("addedOn") == .DateAdded)
    #expect(initialShelfOrder("title") == .Title)
    #expect(initialShelfOrder(nil) == .Title)
  }
  func contents(
    _ id: String, _ name: String, _ ids: [String], sortField: String? = nil, icon: String? = nil,
    isPublic: Bool = false
  ) -> RemoteShelfContents {
    RemoteShelfContents(
      shelf: RemoteShelf(
        remoteId: id, name: name, icon: icon, isPublic: isPublic, sortField: sortField),
      itemIds: ids.map { "grimmory:item:\($0)" })
  }
  func book(_ id: String) -> ReadableItem {
    ReadableItem(
      id: "grimmory:item:\(id)", sourceType: .GRIMMORY, libraryId: "grimmory:library:1",
      remoteId: id, title: "Book \(id)", format: .EPUB)
  }
  private func localBook(_ id: String) -> ReadableItem {
    ReadableItem(
      id: "local:\(id)", sourceType: .LOCAL, libraryId: "local", title: "Local \(id)", format: .EPUB
    )
  }
}
