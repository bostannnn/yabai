import CoreModel
import Testing

@testable import FeatureLists

struct RuledServerListStoreTest {
  let dao = FakeServerListDao()
  let russian = ListRules(rules: [ListRule(field: .Tag, operator: .AnyOf, values: ["Russia"])])
  func magicClient() -> FakeShelfClient {
    let client = FakeShelfClient(kind: .ServerMagicShelf, rules: russian)
    client.shelves = [
      RemoteShelfContents(
        shelf: RemoteShelf(remoteId: "5", name: "Russian", itemCount: 1, rules: russian.encode()),
        itemIds: ["grimmory:item:1"])
    ]
    client.itemsByShelf = ["5": ["grimmory:item:1"], "6": ["grimmory:item:1"]]
    return client
  }
  @Test("a server's shelves and magic shelves refresh without wiping each other") func kinds()
    async throws
  {
    let plain = FakeShelfClient()
    plain.shelves = [
      RemoteShelfContents(
        shelf: RemoteShelf(remoteId: "3", name: "Biographies", itemCount: 0), itemIds: [])
    ]
    let shelves = RoomServerShelfStore(dao: dao, client: plain)
    let magic = RoomServerShelfStore(dao: dao, client: magicClient())
    try await shelves.refresh()
    try await magic.refresh()
    try await shelves.refresh(force: true)
    #expect(try await firstValue(shelves.shelves).map { $0.remote.name } == ["Biographies"])
    let rows = try await firstValue(magic.shelves)
    #expect(rows.count == 1)
    let shelf = try #require(rows.first)
    #expect(shelf.kind == .ServerMagicShelf)
    #expect(shelf.id == "grimmory:magic:5")
    let list = try shelf.toUserList([
      "grimmory:item:1": book("grimmory:item:1")
    ])
    #expect(list.smart?.rules == russian)
    #expect(list.entries.map(\.itemId) == ["grimmory:item:1"])
  }
  @Test("a magic shelf made here is kept with its rules and the books the server picked")
  func create() async throws {
    let client = magicClient()
    let magic = RoomServerShelfStore(dao: dao, client: client)
    let id = try await magic.createRuled(name: "Short Russian classics", rules: russian)
    let rows = try await firstValue(magic.shelves).filter { $0.id == id }
    #expect(rows.count == 1)
    let made = try #require(rows.first)
    #expect(made.remote.name == "Short Russian classics")
    #expect(made.remote.rules == russian.encode())
    #expect(made.itemIds == ["grimmory:item:1"])
    #expect(client.created == russian)
  }
  private func book(_ id: String) -> ReadableItem {
    ReadableItem(id: id, sourceType: .GRIMMORY, libraryId: "lib", title: id, format: .EPUB)
  }
}
