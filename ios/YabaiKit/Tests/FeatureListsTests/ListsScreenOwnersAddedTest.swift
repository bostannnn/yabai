import CoreModel
import FeatureLibrary
import Foundation
import Synchronization
import Testing
import YabaiUI

@testable import FeatureLists

func listsScreenActions() -> ListsScreenActions {
  .init(
    onFilterChange: { _ in }, onPlaceChoiceChange: { _, _ in }, onOpenList: { _ in },
    onContinue: { _ in }, onOpenBook: { _ in }, onPin: { _, _ in }, onHide: { _, _ in },
    onEdit: { _ in }, onSelectionChange: { _ in }, onShowWhatListsShows: {})
}
@MainActor struct ListsScreenOwnersAddedTest {
  let fixture = ListsBrowseTest()
  @Test func addedPlaceChoicesSavedScrollAndBack() throws {
    let state = try ListsScreenState(catalog: fixture.catalog(), actions: listsScreenActions())
    try state.setFilter(.Server(.KAVITA))
    try state.setChoice(.init(kind: .All, sort: .Name, view: .Rows))
    #expect(state.page?.choice.sort == .Name)
    #expect(state.page?.choice.view == .Covers)
    state.reportScroll(index: 4, offset: 17)
    let saved = try JSONDecoder().decode(
      ListsScreenState.Snapshot.self, from: JSONEncoder().encode(state.save()))
    let restored = try ListsScreenState(
      catalog: fixture.catalog(), saved: saved, actions: listsScreenActions())
    #expect(restored.shown == .Server(.KAVITA))
    #expect(restored.route.gridState.firstVisibleItemIndex == 4)
    #expect(restored.route.gridState.firstVisibleItemScrollOffset == 17)
    #expect(try restored.back())
    #expect(restored.shown == .All)
    #expect(restored.route.gridState.firstVisibleItemIndex == 0)
    #expect(try !restored.back())
  }
  @Test func addedCatalogCellsAndIndependentKeys() throws {
    let catalog = fixture.catalog()
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    #expect(
      state.cells.contains {
        if case .Folder(_, let list, _, _, _, _, _) = $0.cell { list.kind == .WantToRead } else { false }
      })
    #expect(state.cells.contains { if case .Folder(_, let list, _, _, _, _, _) = $0.cell { list.server != nil } else { false } })
    let revision = state.revision
    state.selectAll()
    try state.synchronize()
    #expect(state.revision == revision)
    try state.setFilter(.Yours)
    try state.setChoice(.init(kind: .Smart, sort: .Name, view: .Covers))
    #expect(state.page?.groups.flatMap(\.lists).map(\.id) == [fixture.smart.id])
  }
  @Test func finishedEndsThePileAfterW() throws {
    let winter = fixture.list("winter", "Winter fiction", .User, 1)
    let done = fixture.list(UserListIds.Finished, "Finished", .Finished, 1)
    let catalog = fixture.catalog(own: [fixture.wantToRead, winter, done])
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    try state.setFilter(.Yours)
    try state.setChoice(.init(kind: .All, sort: .Name, view: .Covers))
    let rows = state.rows.map { row in
      row.cells.compactMap { cell -> String? in
        if case .Folder(_, let list, _, _, _, _, _) = cell.cell { return list.name }
        return nil
      }
    }.filter { !$0.isEmpty }
    #expect(rows == [["Want to read", "Winter fiction", "Finished"]])
  }

  @Test func addedLettersAndFolds() throws {
    let many = (1...24).map { fixture.server("s:\($0)", "Shelf \($0)", .ServerShelf, .GRIMMORY, 1) }
    let catalog = fixture.catalog(servers: many, preferences: [many[0].id: .init(hidden: true)])
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    try state.setFilter(.Server(.GRIMMORY))
    try state.setChoice(.init(kind: .All, sort: .Name, view: .Rows))
    #expect(state.page?.letters?.contains("S") == true)
    #expect(state.cells.contains { if case .Folder("main", _, _, 0, _, _, _) = $0.cell { true } else { false } })
    let index = try #require(state.letterTargets["S"])
    state.reportScroll(index: index, offset: 0); #expect(state.currentLetter == "S")
    try state.toggleFold(.Hidden)
    #expect(
      state.cells.contains {
        if case .Rows("hidden", _, _, _, _, _, _, _) = $0.cell { true } else { false }
      })
    try state.setFilter(.Yours)
    #expect(state.openFold == nil)
  }
  @Test(arguments: UserListKind.allCases) func addedLongPressMenuPerKind(kind: UserListKind) throws
  {
    var list = testList(kind: kind)
    if [.ServerShelf, .ServerReadingList, .ServerMagicShelf, .ServerCollection].contains(kind) {
      list.server = .init(sourceType: .GRIMMORY, remoteId: "1", isOwned: false)
    }
    let menu = listMenuActions(
      list: list, preference: .init(), onPin: { _ in }, onHide: { _ in }, onSelect: {}, onEdit: {})
    #expect(menu.map(\.title) == ["Pin to the top", "Hide from Lists", "Select several", "Edit"])
    let edit = try #require(menu.last)
    #expect(edit.enabled == (!kind.worksItselfOut && list.isEditable))
    if kind == .Stalled || kind == .Finished {
      #expect(edit.supporting == "Works itself out from your reading")
    } else if !list.isEditable {
      #expect(edit.supporting == "Someone else's: read-only")
    }
    let pinned = listMenuActions(
      list: list, preference: .init(pinnedAtEpochMillis: 1, hidden: true), onPin: { _ in },
      onHide: { _ in }, onSelect: {}, onEdit: {})
    #expect(pinned.prefix(2).map(\.title) == ["Unpin", "Show again"])
  }
  @Test func addedSelectionPinHideAndTap() throws {
    let pins = Mutex<[String]>([])
    let hides = Mutex<[String]>([])
    var actions = listsScreenActions()
    actions.onPin = { lists, pin in if pin { pins.withLock { $0 = lists.map(\.id) } } }
    actions.onHide = { lists, hide in if hide { hides.withLock { $0 = lists.map(\.id) } } }
    let state = try ListsScreenState(catalog: fixture.catalog(), actions: actions)
    state.selectAll()
    let expected = state.selectedLists.map(\.id)
    state.pinSelection()
    #expect(pins.withLock { $0 } == expected)
    #expect(state.route.selection == nil)
    state.selectAll()
    state.hideSelection()
    #expect(hides.withLock { $0 } == expected)
    state.select([])
    state.tap(fixture.mine)
    #expect(state.route.selection?.contains(fixture.mine.id) == true)
    state.tap(fixture.mine)
    #expect(state.route.selection?.isEmpty == true)
  }
  @Test func addedSearchListsBooksAndNoMatch() throws {
    let book = listBook("one").copy { $0.title = "Night Journey" }
    let list = testList(
      name: "Night reading", entries: [book.toUserListEntry(position: 0, addedAtEpochMillis: 1)])
    let state = try ListsScreenState(
      catalog: fixture.catalog(own: [list], servers: []), actions: listsScreenActions())
    try state.setQuery("Night")
    #expect(state.searchResult.lists.count == 1)
    #expect(state.searchResult.books.count == 1)
    #expect(
      state.cells.contains {
        if case .Rows(_, _, _, _, _, _, _, "Night") = $0.cell { true } else { false }
      })
    try state.setQuery("no such title")
    #expect(state.searchResult.lists.isEmpty && state.searchResult.books.isEmpty)
    #expect(
      state.cells.contains { if case .NoMatch("no such title") = $0.cell { true } else { false } })
  }
  @Test func aSearchPicksAmongItsResultsWhereverTheyAre() throws {
    let mine = testList("list:mine", name: "Harbour mine")
    let state = try ListsScreenState(
      catalog: fixture.catalog(own: [fixture.mine, mine]), actions: listsScreenActions())
    try state.setFilter(.Yours)
    try state.setQuery("eclipse")
    let found = try #require(state.searchResult.lists.first)
    #expect(state.searchResult.lists.count == 1 && found.server != nil)
    state.select(ModelStringSet([found.id]))
    #expect(state.pickable.map(\.id) == [found.id])
    state.tap(found)
    #expect(state.route.selection == [])
    state.selectAll()
    #expect(state.route.selection == [found.id])
    // Without words the open place's lists are there to pick, as before.
    state.select(nil)
    try state.endSearch()
    state.selectAll()
    #expect(state.route.selection == ModelStringSet(state.pickable.map(\.id)))
    #expect(state.pickable.contains { $0.id == mine.id } && !state.pickable.contains { $0.id == found.id })
  }

  @Test func theSearchKeyOpensTheFirstResultAndAMissingIssueItsList() throws {
    let opened = Mutex<[String]>([])
    var actions = listsScreenActions()
    actions.onOpenList = { list in opened.withLock { $0.append(list.id) } }
    actions.onOpenBook = { item in opened.withLock { $0.append(item.id) } }
    var book = listBook("one").copy { $0.title = "Night Journey"; $0.kind = .BOOK }
    book.bookMetadata = .init(authors: ["Clara North"])
    var missing = entry("cbl:salt#3", 1)
    missing.title = "Salt Road 3"
    let list = testList(
      "list:order", name: "Winter", entries: [book.toUserListEntry(position: 0, addedAtEpochMillis: 1), missing])
    let state = try ListsScreenState(catalog: fixture.catalog(own: [list], servers: []), actions: actions)
    func submit(_ words: String) throws -> [String] {
      opened.withLock { $0 = [] }
      try state.setQuery(words)
      state.submit()
      return opened.withLock { $0 }
    }
    #expect(try submit("") == [] && submit("no such title") == [])
    #expect(try submit("winter") == [list.id])
    #expect(try submit("journey") == [book.id])
    // The author is on the row, so their name finds the book.
    #expect(try submit("north clara") == [book.id])
    #expect(state.searchResult.books.first?.entry.context == "Clara North")
    #expect(try submit("salt") == [list.id])
    let lines = state.rows.flatMap(\.cells).compactMap { $0.bookLines[missing.itemId] }
    #expect(lines == ["Not in your library · In Winter, 2 of 2"])
  }

  @Test func searchIgnoresAccentsInListsAndTheirBooks() {
    var book = listBook("one").copy { $0.title = "Pokémon"; $0.kind = .BOOK }
    book.bookMetadata = .init(authors: ["José Saramago"])
    let list = testList("list:cafe", name: "Café", entries: [book.toUserListEntry(position: 0, addedAtEpochMillis: 1)])
    let index = ListsSearchIndex([list])
    #expect(index.find("cafe").lists == [list] && index.find("CAFÉ").lists == [list])
    #expect(index.find("pokemon").books.map(\.entry.itemId) == [book.id])
    #expect(index.find("jose").books.map(\.entry.itemId) == [book.id])
  }

  @Test func resultsStartAtTheTopFromEveryListAndTheFoldersComeBackWhereTheyWere() throws {
    let state = try ListsScreenState(catalog: fixture.catalog(), actions: listsScreenActions())
    try state.setFilter(.Yours)
    let place = ListsGridState(firstVisibleItemIndex: 2, firstVisibleItemScrollOffset: 40)
    state.reportScroll(index: 2, offset: 40)
    state.route.searchOpen = true
    try state.synchronize()
    // The folders stay until the first letter.
    #expect(state.route.gridState == place && state.cells.contains { $0.cell.inDrawer })
    var resets = state.scrollReset
    for query in ["e", "eclipse"] {
      try state.setQuery(query)
      #expect(state.route.gridState == .init() && state.scrollReset == resets + 1)
      resets += 1
      state.reportScroll(index: 1, offset: 10)
    }
    // Your lists were open, and the match is on the server.
    #expect(state.searchResult.lists.map(\.name) == [fixture.readingList.name])
    #expect(state.cells.allSatisfy { $0.top == 0 && $0.bottom == 0 })
    #expect(state.route.canGoBack && state.route.back())
    try state.synchronize()
    #expect(!state.route.searching && state.shown == .Yours)
    #expect(state.route.gridState == place && state.scrollReset == resets + 1)
  }
  @Test func aWideTabletShowsThreeListsAndTwoBooksInALine() throws {
    let books = (1...5).map { entry("night \($0)", $0) }
    let lists = (1...4).map { testList("n\($0)", name: "Night \($0)", entries: books) }
    let state = try ListsScreenState(catalog: fixture.catalog(own: lists, servers: []), actions: listsScreenActions())
    try state.resizeGrid(columns: 3)
    try state.setQuery("night")
    let lines = state.cells.compactMap { cell -> Int? in
      switch cell.cell {
      case .Rows(_, let lists, _, _, _, _, _, _): lists.count
      case .Books(let books, _, _, _): books.count
      default: nil
      }
    }
    #expect(lines == [3, 1, 2, 2, 1])
  }
  @Test func thePlacesAndToolsStayAboveTheRows() throws {
    let list = testList(entries: [entry("a", 0)])
    let next = UserListBook(entry: entry("a", 0), item: listBook("a"), progress: started(2))
    let state = try ListsScreenState(
      catalog: fixture.catalog(own: [list]),
      underWay: .init(list: list, next: next, position: 1, count: 1, finishedCount: 0),
      actions: listsScreenActions())
    func scrolls(_ kind: (ListsCell) -> Bool) -> Bool { state.cells.contains { kind($0.cell) } }
    let isTool: (ListsCell) -> Bool = { switch $0 { case .Places, .Tools: true; default: false } }
    #expect(state.cells.first.map { if case .Card = $0.cell { true } else { false } } == true)
    #expect(state.cells.first?.top == 0 && !scrolls(isTool) && state.page == nil)
    try state.setFilter(.Yours)
    #expect(state.cells.first?.top == 0 && !scrolls(isTool) && state.page != nil)
    try state.setQuery("Night")
    #expect(state.cells.first?.top == 0 && !scrolls(isTool))
  }
}
