import CoreModel
import Testing

@testable import FeatureLists

struct ListsSourceOrderTest {
  @Test("catalog sections chips and overview rows follow the rail") func rail() throws {
    let lists = [SourceType.KAVITA, .GRIMMORY].map { source in
      UserList(
        id: source.rawValue, name: source.rawValue, description: nil, kind: .ServerShelf,
        order: .Title, hideFinished: false, createdAtEpochMillis: 0, updatedAtEpochMillis: 0,
        lastOpenedAtEpochMillis: 0, entries: [],
        server: ServerListRef(sourceType: source, remoteId: source.rawValue, isOwned: true))
    }
    let catalog = ListsCatalog(
      own: [], server: lists, preferences: [:], showing: ListsShowing(), progressByItemId: [:],
      sourceOrder: [.GRIMMORY, .LOCAL, .KAVITA])
    let expected: [SourceType] = [.GRIMMORY, .KAVITA]
    #expect(catalog.servers == expected)
    #expect(catalog.places.dropFirst(2).map(\.first) == expected.map(ListsFilter.Server))
    #expect(try catalog.overview().servers.map { $0.filter.sourceType } == expected)
    #expect(catalog.server == lists)
  }
}
