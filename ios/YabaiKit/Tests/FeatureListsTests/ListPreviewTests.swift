import FeatureLibrary
import Observation
import Synchronization
import CoreModel
import Testing
@testable import FeatureLists

@MainActor struct ListPreviewTests {
  @Test func changedCoverAndReadingOrderRefreshOnlyAffectedTiles() throws {
    let fixture = ListsBrowseTest()
    let book = listBook("night").copy { $0.title = "Night" }
    let entry = book.toUserListEntry(position: 0, addedAtEpochMillis: 1)
    let list = fixture.readingList.copy { $0.entries = [entry, entry] }
    let catalog = fixture.catalog(servers: [list])
    let screen = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    var tiles = 0
    screen.onCaptionComputation = { if $0 == .tile { tiles += 1 } }
    let revision = screen.revision
    let items = ModelStringMap([(book.id, book.copy { $0.title = "Updated" })])
    try screen.update(catalog: catalog, underWay: nil, itemsById: items, choices: screen.choices)
    #expect(screen.revision == revision)
    #expect(screen.presentations[list.id]?.coverItems.first?.title == "Updated")
    #expect(tiles == 1)
    try screen.setQuery("Night")
    let lines = screen.rows.flatMap(\.cells).compactMap { $0.bookLines[book.id] }
    #expect(lines == ["In Eclipse War, 1 of 2"])
    let changed = list.copy { $0.entries = [entry.copy { $0.position = 2 }, entry.copy { $0.itemId = "other" }] }
    try screen.update(catalog: fixture.catalog(servers: [changed]), underWay: nil,
                      itemsById: items, choices: screen.choices)
    #expect(tiles == 2)
    #expect(screen.rows.flatMap(\.cells).compactMap { $0.bookLines[book.id] } == ["In Eclipse War, 2 of 2"])
  }
}

extension ListPreviewTests {
  @Test func replacementLookupPublishesMetadataAndFoundBookOutsideCoverSlots() throws {
    let books = (1...6).map { listBook(String($0)) }
    let list = testList(entries: books.enumerated().map {
      $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: 0)
    })
    let catalog = ListsBrowseTest().catalog(own: [list], servers: [])
    let lookup = ListsItemLookup(ModelStringMap(books.map { ($0.id, $0) }))
    let screen = try ListsScreenState(catalog: catalog, underWay: nil, lookup: lookup,
      choices: .init(), route: nil, actions: listsScreenActions())
    try screen.setQuery("Book 6")
    let row = try #require(screen.searchResult.books.first)
    let id = row.entry.itemId
    let revision = screen.revision
    let changed = Mutex(false)
    withObservationTracking {
      _ = screen.itemsById[id]
    } onChange: {
      changed.withLock { $0 = true }
    }
    try screen.update(catalog: catalog, underWay: nil, lookup: lookup, choices: .init())
    #expect(!changed.withLock { $0 })
    var replacement = lookup.itemsById
    replacement[id]?.title = "Renamed"
    replacement[id]?.coverUrl = "new-cover"
    replacement["2"]?.comicMetadata = .init(series: "Updated series")
    try screen.update(catalog: catalog, underWay: nil, itemsById: replacement, choices: .init())
    try screen.synchronize()
    #expect(changed.withLock { $0 })
    #expect(screen.revision == revision)
    #expect(screen.searchResult.books == [row])
    #expect(screen.itemsById[id]?.title == "Renamed")
    #expect(screen.itemsById[id]?.coverUrl == "new-cover")
    let tile = try #require(screen.presentations[list.id])
    #expect(tile.coverItems.map(\.id) == ["1", "2", "3", "4"])
    #expect(tile.coverItems[1].comicMetadata?.series == "Updated series")
    replacement["4"]?.coverUrl = "slot-four"
    try screen.update(catalog: catalog, underWay: nil, itemsById: replacement, choices: .init())
    #expect(screen.presentations[list.id]?.coverItems.last?.coverUrl == "slot-four")
    let reordered = list.copy { $0.entries[5].position = -1 }
    try screen.update(catalog: ListsBrowseTest().catalog(own: [reordered], servers: []),
                      underWay: nil, itemsById: replacement, choices: .init())
    #expect(screen.presentations[list.id]?.coverItems.map(\.id) == ["6", "1", "2", "3"])
    #expect(screen.presentations[list.id]?.coverItems.first?.coverUrl == "new-cover")
    #expect(screen.rows.flatMap(\.cells).compactMap { $0.bookLines[id] } == ["In List, 1 of 6"])
  }

  @Test func finishedCountFollowsDuplicatesKindOrderAndRemoval() throws {
    let f = ListsBrowseTest()
    let list = testList(entries: [entry("a", 0), entry("a", 1), entry("b", 2)])
    let screen = try ListsScreenState(catalog: f.catalog(own: [list], servers: []),
                                      actions: listsScreenActions())
    func change(_ value: UserList, _ progress: ModelStringMap<ItemProgressSummary>) throws {
      try screen.update(catalog: f.catalog(own: [value], servers: [], progress: progress),
                        underWay: nil, itemsById: [:], choices: .init())
      let tile = try #require(screen.presentations[value.id])
      #expect(tile.fraction == value.readFraction(progress))
      #expect(tile.tileCaption == value.tileCaption(progress))
    }
    try change(list, ["a": finished()])
    #expect(screen.presentations[list.id]?.fraction == Float(2) / 3)
    try change(list, ["a": finished(2), "other": finished()])
    let byTitle = list.copy { $0.order = .Title }
    try change(byTitle, ["a": finished()])
    try change(byTitle.copy { $0.kind = .ServerReadingList }, ["a": finished()])
    #expect(screen.presentations[list.id]?.tileCaption == "Reading list · 2 of 3 read")
    try change(list, ["a": finished()])
    try change(list, [:])
    #expect(screen.presentations[list.id]?.fraction == nil)
  }

  @Test func hiddenPreviewFollowsExpandedFoldAndSearch() throws {
    let f = ListsBrowseTest()
    let list = f.readingList
    let catalog = f.catalog(servers: [list], preferences: [list.id: .init(hidden: true)])
    let screen = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    #expect(screen.presentations[list.id] == nil)
    try screen.setFilter(.Server(.KAVITA))
    try screen.toggleFold(.Hidden)
    #expect(screen.presentations[list.id]?.list == list)
    try screen.setQuery("Eclipse")
    #expect(screen.searchResult.lists.isEmpty)
    #expect(screen.presentations[list.id] == nil)
    try screen.setQuery("")
    #expect(screen.presentations[list.id]?.list == list)
    try screen.toggleFold(.Hidden)
    #expect(screen.presentations[list.id] == nil)
  }
}

extension ListPreviewTests {
  @Test func searchKeepsFirstMatchingEntryDistinctListsAndStableTopSixty() {
    let first = entry("dup", 0).copy { $0.title = "Miss"; $0.primaryText = nil }
    let match = first.copy { $0.title = "Alpha"; $0.primaryText = "Needle" }
    let ties = (0..<65).map { i in
      entry("tie-\(i)", i).copy { $0.title = i.isMultiple(of: 2) ? "Needle" : "NEEDLE" }
    }
    let a = testList("a", name: "Needle", entries: [first] + ties + [match, match])
    let b = testList("b", name: "NEEDLE", entries: [match.copy { $0.title = "Needle" }])
    let f = ListsBrowseTest()
    let catalog = f.catalog(own: [a, b, a], servers: [])
    let result = catalog.search("  nEeDlE  ", .All)
    #expect(result.lists.map(\.id) == ["a", "b", "a"])
    #expect(result.books.first?.entry == match)
    #expect(result.books.first?.lists.map(\.id) == ["a", "b"])
    #expect(result.books.map(\.entry.itemId) == ["dup"] + ties.prefix(59).map(\.itemId))
  }

  /// The rule of the Library's own search: any case, ё as е, the words in any order, all in one name.
  @Test func searchFindsWordsInAnyOrder() {
    let names = ["Moon over Salt Harbour", "Серия Ёж", "Café", "Salt", "Night"]
    let f = ListsBrowseTest()
    let catalog = f.catalog(own: names.map { testList($0, name: $0, entries: []) }, servers: [])
    for (query, found) in [
      ("harbour moon", ["Moon over Salt Harbour"]), ("SALT", ["Moon over Salt Harbour", "Salt"]),
      ("еж", ["Серия Ёж"]), ("ёж сер", ["Серия Ёж"]), ("cafe\u{301}", ["Café"]), ("salt night", []), (" ", []),
    ] {
      #expect(catalog.search(query, .All).lists.map(\.name) == found, "\(query)")
    }
  }
}
