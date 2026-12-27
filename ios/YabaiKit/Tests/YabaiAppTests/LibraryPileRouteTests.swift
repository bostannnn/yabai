import AppCore
import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import Testing
@testable import YabaiApp

@MainActor struct LibraryPileRouteTests {
  let loading = LibraryPile(isLoading: true)
  let nothing = LibraryPile()
  let item = ReadableItem(id: "a", sourceType: .LOCAL, libraryId: "l", title: "A", format: .EPUB)

  private var entry: LibraryPileEntry {
    .init(item: item, progress: nil, lastReadAtEpochMillis: 1)
  }

  @Test func aFirstSyncHasTheShortHeaderFromItsStartToItsEnd() {
    let syncing = pileToShow(loading, firstSync: true, kept: nil)
    for pile in [syncing, pileToShow(loading, firstSync: false, kept: syncing),
                 pileToShow(nothing, firstSync: false, kept: syncing)] {
      #expect(pile.books.isEmpty && !pile.isLoading)
    }
  }

  @Test func booksShowAsSoonAsTheyAreKnown() {
    for busy in [false, true] {
      let books = LibraryPile(books: [.init(entry: entry)], isLoading: busy)
      let shown = pileToShow(books, firstSync: false, kept: nothing)
      #expect(shown.books.map(\.entry) == [entry])
      #expect(shown.isLoading == busy)
    }
  }

  @Test func aLibraryReadFromTheDeviceWaitsAtFullHeightAndOneThatIsKnownKeepsItsBooks() {
    let waiting = pileToShow(loading, firstSync: false, kept: nil)
    #expect(waiting.isLoading && waiting.books.isEmpty)
    let books = LibraryPile(books: [.init(entry: entry)])
    let shown = pileToShow(loading, firstSync: false, kept: books)
    #expect(!shown.isLoading && shown.books.map(\.entry) == [entry])
  }

  @Test func onlyFinishedPilesSurviveSearchAndTheyStayWithTheirSource() throws {
    let route = LibraryPileRoute()
    var ui = AppUiState(selectedSource: .LOCAL, sourceItems: [item])
    func refresh() { route.update(ui, actions: .init(), read: { _ in }) }
    ui.libraryShelvesState.pile = [entry]
    refresh()
    let page = try #require(route.current)
    #expect(page.front?.item == item)
    ui.librarySearchQueriesBySource[.LOCAL] = "A"
    refresh()
    #expect(page.isLoading && page.books.isEmpty)
    ui.librarySearchQueriesBySource[.LOCAL] = ""
    ui.hydratedSources = [.LOCAL]
    ui.displayProgressByItemId[item.id] = .init(label: "Half", fraction: 0.5)
    ui.displayPageCountByItemId[item.id] = 120
    refresh()
    ui.librarySearchQueriesBySource[.LOCAL] = "B"
    ui.libraryShelvesState = .init()
    refresh()
    #expect(page.front?.progress?.fraction == 0.5 && page.front?.pageCount == 120)
    ui = AppUiState(selectedSource: .GRIMMORY)
    refresh()
    #expect(route.current == nil)
    ui.librarySearchQueriesBySource[.GRIMMORY] = "C"
    refresh()
    #expect(route.current !== page && route.current?.isLoading == true)
    ui = AppUiState(selectedSource: .LOCAL, hydratedSources: [.LOCAL])
    refresh()
    #expect(route.current == nil)
    ui = AppUiState(selectedSource: .KAVITA, selectedSeriesKeys: [.KAVITA: "series"], sourceItems: [item])
    refresh()
    #expect(route.current == nil)
  }

  @Test func theRouteKeepsTheFrontAcrossTabsAndResetsItAfterReading() async throws {
    try await withFrame { frame, _ in
      var second = entry
      second.item.id = "b"
      let books = [item, second.item]
      var ui = AppUiState(selectedSource: .LOCAL, items: books, hydratedSources: [.LOCAL],
                          sourceItems: books, visibleItems: books, libraryBrowseContextKey: "local")
      ui.libraryShelvesState.pile = [entry, second]
      let route = frame.library
      route.update(ui)
      let home = try #require(route.home)
      let page = try #require(home.input.foldPage)
      #expect(home.leadingCount == 2)
      page.pile.show(1)
      ui.topLevel = .Journal
      route.update(ui)
      ui.topLevel = .Library
      route.update(ui)
      #expect(route.home?.input.foldPage === page && page.front?.item == second.item)
      ui.selectedItemId = second.item.id
      ui.activeReader = .EPUB
      route.update(ui)
      ui.activeReader = nil
      route.update(ui)
      #expect(page.front?.item == item)
    }
  }
}
