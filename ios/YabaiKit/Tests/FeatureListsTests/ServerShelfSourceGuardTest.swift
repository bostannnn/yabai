import CoreDatabase
import CoreModel
import Testing

@testable import FeatureLists

struct ServerShelfSourceGuardTest {
  @Test("unknown shelf is omitted while all known sources retain shelf fields order and counts", arguments: ["BOOKORBIT", "STUMP"])
  func sources(unknownSource: String) {
    for source in SourceType.allCases {
      let row = shelf(source.rawValue)
      let items = [
        ServerListItemEntity(listId: "shelf", itemId: "second", position: 1),
        ServerListItemEntity(listId: "shelf", itemId: "first", position: 0),
      ]
      let expected = ServerShelf(
        id: row.id, sourceType: source,
        remote: RemoteShelf(
          remoteId: "remote", name: "Shelf", icon: "book", iconType: "symbol", isPublic: true,
          isOwned: false, sortField: "title", itemCount: 2, rules: "rules", startYear: 2000,
          endYear: 2020), order: .DateAdded, hideFinished: true, itemIds: ["first", "second"])
      #expect(row.toModelOrNull(items: items) == expected)
      #expect(row.copy { $0.sourceType = unknownSource }.toModelOrNull(items: items) == nil)
      let visible = [
        row,
        row.copy {
          $0.id = "hidden"
          $0.sourceType = unknownSource
        },
      ].compactMap { $0.toModelOrNull(items: items) }
      #expect(visible == [expected])
      #expect(visible.reduce(0) { $0 + $1.remote.itemCount } == 2)
      #expect(
        row.copy { $0.kind = UserListKind.ServerReadingList.rawValue }.toModelOrNull(items: items)
          == expected.copy {
            $0.order = .Custom
            $0.isOrdered = true
            $0.kind = .ServerReadingList
          })
    }
  }
  @Test("store omits unknown shelves and retains their stored rows while disconnected", arguments: ["BOOKORBIT", "STUMP"])
  func offline(unknownSource: String) async throws {
    let dao = FakeServerListDao()
    let known = shelf(SourceType.GRIMMORY.rawValue)
    let hidden = known.copy {
      $0.id = "hidden"
      $0.sourceType = unknownSource
    }
    let client = FakeShelfClient()
    client.connected = false
    await dao.upsertLists([known, hidden])
    let store = RoomServerShelfStore(dao: dao, client: client)
    try await store.refresh()
    let visible = try await firstValue(store.shelves)
    #expect(visible == [try #require(known.toModelOrNull(items: []))])
    #expect(visible.reduce(0) { $0 + $1.remote.itemCount } == 2)
    #expect(await dao.getList(listId: hidden.id) == hidden)
  }
  @Test("known shelf still uses existing defaults for unknown kind and order") func defaults()
    throws
  {
    let row = shelf(SourceType.GRIMMORY.rawValue).copy {
      $0.kind = "FUTURE"
      $0.orderMode = "FUTURE"
    }
    let result = try #require(row.toModelOrNull(items: []))
    #expect(result.kind == .ServerShelf)
    #expect(result.order == .Title)
    #expect(!result.isOrdered)
  }
  func shelf(_ source: String) -> ServerListEntity {
    ServerListEntity(
      id: "shelf", sourceType: source, kind: UserListKind.ServerShelf.rawValue, remoteId: "remote",
      name: "Shelf", icon: "book", iconType: "symbol", isPublic: true, isOwned: false,
      remoteSortField: "title", remoteItemCount: 2, orderMode: UserListOrder.DateAdded.rawValue,
      hideFinished: true, syncedAtEpochMillis: 123, rules: "rules", startYear: 2000, endYear: 2020)
  }
}
