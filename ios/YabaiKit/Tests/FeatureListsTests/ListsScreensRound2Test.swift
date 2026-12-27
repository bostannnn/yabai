import CoreModel
import FeatureLibrary
import SwiftUI
import Synchronization
import Testing

@testable import FeatureLists
@testable import YabaiUI

@MainActor struct ListsScreensRound2Test {
  let fixture = ListsBrowseTest()

  @Test(arguments: [false, true]) func selectionAcrossPlacesKeepsBothPayloadIDs(pin: Bool) throws {
    let payload = Mutex<[String]>([])
    var actions = listsScreenActions()
    actions.onPin = { lists, value in
      #expect(value)
      payload.withLock { $0 = lists.map(\.id) }
    }
    actions.onHide = { lists, value in
      #expect(value)
      payload.withLock { $0 = lists.map(\.id) }
    }
    let state = try ListsScreenState(catalog: fixture.catalog(), actions: actions)
    state.select(["list:a"])
    try state.setFilter(.Server(.KAVITA))
    state.tap(fixture.readingList)
    #expect(state.route.selection == ["list:a", "kavita:shelf:1"])
    if pin { state.pinSelection() } else { state.hideSelection() }
    #expect(payload.withLock { $0 } == ["list:a", "kavita:shelf:1"])
    #expect(state.route.selection == nil)
    state.selectAll()
    #expect(state.route.selection == ["kavita:shelf:1", "kavita:collection:2"])
  }

  @Test func collectionKeepsSeriesAndBookCaptions() throws {
    let collection = CollectionSeriesTest()
    let byID = try listItemsById(collection.all, [collection.collection])
    let list = try collection.collection.toUserList(byID)
    let state = try ListsPageAndSheetsAddedTest().page(list, list.books(byID, [:]))
    let saga = try #require(state.shown.first { $0.title == "Saga" })
    let dune = try #require(state.shown.first { $0.title == "Dune" })
    #expect(saga.book.item?.isSeriesContainer() == true)
    #expect(dune.book.item?.isSeriesContainer() == false)
    #expect(saga.isSeries && !dune.isSeries)
    #expect(saga.line == "2 issues")
    #expect(dune.line == "EPUB")
    try state.update(
      list: list,
      books: list.books(
        byID,
        [
          collection.novel.id:
            ItemProgressSummary(label: "Reading", fraction: 0.25, currentPage: 25, pageCount: 100)
        ]))
    #expect(state.shown.first { $0.title == "Dune" }?.line == "Page 25 of 100")
  }

  @Test func emptySavedFiltersChipKeepsCountAndEditAction() throws {
    let picks = SmartListFilter(
      sourceType: .GRIMMORY, filters: LibraryFilterState(readingStatuses: [.NOT_STARTED]))
    let spec = SmartListSpec(rules: picks.filters.toListRules(picks.sourceType), filter: picks)
    #expect(!spec.rules.rules.isEmpty)
    let list = testList("list:filters", name: "Not started", kind: .Smart).copy {
      $0.order = .DateAdded
      $0.smart = spec
    }
    var edits = 0
    var narrowings = 0
    let state = try UserListPageState(
      list: list, books: [], onOpenBook: { _ in },
      onEdit: { edits += 1 }, onFilters: { _ in narrowings += 1 })
    let page = UserListPage(
      state: state, contentTopInset: 0, onSetOrder: { _ in },
      onSetHideFinished: { _ in }, onRename: { _, _ in }, onDelete: {})
    #expect(state.listItems.isEmpty)
    let chip = try #require(page.filtersChip)
    #expect(chip.badgeCount == 1)
    chip.onClick()
    #expect(edits == 1)
    #expect(narrowings == 0)
    try state.update(list: fixture.mine, books: [])
    #expect(page.filtersChip == nil)
    // Use resolved items so this is the ordinary narrowing branch.
    let ordinary = testList(entries: [entry("a", 0)])
    try state.update(list: ordinary, books: ordinary.books(items("a"), [:]))
    let narrowing = try #require(page.filtersChip)
    narrowing.onClick()
    #expect(narrowings == 1 && edits == 1)
    try state.update(list: fixture.collection, books: ordinary.books(items("a"), [:]))
    #expect(page.filtersChip == nil)
  }

  @Test func captionsRecomputeOnlyWhenInputsChange() throws {
    let book = listBook("night").copy { $0.title = "Night Journey" }
    let reading = fixture.readingList.copy {
      $0.name = "Night order"
      $0.entries = [book.toUserListEntry(position: 0, addedAtEpochMillis: 1), entry("other", 1)]
    }
    let catalog = fixture.catalog(servers: [reading])
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    var counts: [ListsScreenState.CaptionComputation: Int] = [:]
    state.onCaptionComputation = { counts[$0, default: 0] += 1 }
    try state.setQuery("Night")
    #expect(counts[.row, default: 0] > 0)
    #expect(counts[.book, default: 0] > 0)
    #expect(
      state.rows.flatMap(\.cells).compactMap { $0.bookLines[book.id] } == ["In Night order, 1 of 2"]
    )
    func draw() throws {
      let before = counts
      let screen = ListsScreen(state: state, contentTopInset: 0)
      if let value = state.presentations[reading.id] {
        try render(ListFolder(key: .init(value.list.id, "all"), presentation: value, line: value.folderLine, size: AppListFolderDefaults.phone(),
                              art: .init(cover: libraryListCover), state: state))
      }
      for row in state.rows {
        if let first = row.cells.first {
          switch first.cell {
          case .Rows, .Books: try render(screen.drawingRow(row, width: 100))
          default: break
          }
        }
      }
      #expect(counts == before)
    }
    try draw()
    try draw()
    let beforeSelection = counts
    state.select([reading.id])
    try state.synchronize()
    #expect(counts == beforeSelection)
    try draw()
    let afterSelection = counts
    try state.update(catalog: catalog, underWay: nil, itemsById: [:], choices: state.choices)
    #expect(counts == afterSelection)
    func changes(_ change: () throws -> Void) throws {
      let before = counts
      try change()
      #expect(counts[.row, default: 0] > before[.row, default: 0])
      #expect(counts[.book, default: 0] > before[.book, default: 0])
      try draw()
    }
    try changes { try state.setQuery("Night ".lowercased()) }
    try changes { try state.setChoice(.init(kind: .All, sort: .Size, view: .Covers)) }
    let changed = fixture.catalog(
      own: [fixture.mine.copy { $0.name = "Night Run revised" }], servers: [reading])
    try changes {
      try state.update(catalog: changed, underWay: nil, itemsById: [:], choices: state.choices)
    }
    let progressed = fixture.catalog(
      own: changed.own, servers: changed.server, progress: [book.id: finished()])
    try changes {
      try state.update(catalog: progressed, underWay: nil, itemsById: [:], choices: state.choices)
    }
    #expect(counts[.tile, default: 0] > 0)
    #expect(state.presentations[reading.id]?.tileCaption == "Reading list · 1 of 2 read")
    #expect(
      state.rows.flatMap(\.cells).compactMap { $0.listLines[reading.id] } == [
        "Kavita · reading list · 1 of 2 read · 2019–2020"
      ])
  }

  @Test func placePagesUseFoldersForEverySavedChoice() throws {
    let many = (1...24).map {
      fixture.server("kavita:shelf:\($0)", "Shelf \($0)", .ServerReadingList, .KAVITA, 1)
    }
    let catalog = fixture.catalog(servers: many)
    for view in ListsView.allCases {
      for sort in ListsSort.allCases {
        for kind in ListsKind.allCases {
          let choice = ListsPlaceChoice(kind: kind, sort: sort, view: view)
          let state = try ListsScreenState(
            catalog: catalog,
            choices: ListsChoices(places: ["server:KAVITA": choice]),
            route: ListsRouteState(filter: .Server(.KAVITA)), actions: listsScreenActions())
          #expect(state.page?.choice.view == .Covers)
          #expect(state.columns == 1)
          #expect(
            state.cells.filter { if case .Folder = $0.cell { true } else { false } }.count == 24)
          #expect(!state.cells.contains { if case .Rows = $0.cell { true } else { false } })
          let piles = state.rows.filter {
            if case .Folder = $0.cells.first?.cell { true } else { false }
          }
          #expect(piles.count == 1)
          #expect(piles.allSatisfy { $0.cells.count == 24 })
          if state.page?.choice.sort == .Name {
            #expect(state.cells.contains { if case .Folder("main", _, _, 0, _, _, _) = $0.cell { true } else { false } })
            #expect(state.letterStrip.contains("S"))
            let index = try #require(state.letterTargets["S"])
            state.reportScroll(index: index, offset: 0)
            #expect(state.currentLetter == "S")
          }
        }
      }
    }
  }

  private func render<V: View>(_ view: V) throws {
    let renderer = ImageRenderer(
      content: view.frame(width: 393).fixedSize(horizontal: false, vertical: true)
        .appTheme(DesignTokens.graphite))
    #expect(try #require(renderer.cgImage).width == 393)
  }
}
