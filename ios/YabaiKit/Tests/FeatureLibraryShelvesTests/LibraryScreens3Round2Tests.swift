import CoreModel
import FeatureLibrary
import Testing

@MainActor struct LibraryFoldScreens3Round2Tests {
  private func screen() -> LibraryScreenState {
    let books = (1...60).map { shelfComic(String($0)) }
    var input = LibraryScreenInput(source: .LOCAL, browseContextKey: "reading", items: books)
    let page = LibraryFoldPage()
    page.update(items: books, progressByItemId: [:])
    input.foldPage = page
    input.sortMode = .LAST_READ
    let state = LibraryScreenState(input: input)
    state.reportViewport(position: .init(index: 31, offset: 1400), visible: [31, 32, 33], scrolling: false)
    return state
  }

  @Test func reselectingCurrentSortMustKeepScrollPosition() {
    let state = screen()
    let command = state.scrollCommand
    var input = state.input
    input.sortMode = .LAST_READ
    state.update(input)
    #expect(state.scrollCommand == command && state.visibleIndices == [31, 32, 33])
    #expect(state.scrollPosition == .init(index: 31, offset: 1400))
    input.sortMode = .TITLE
    input.browseContextKey = "title"
    state.update(input)
    #expect(state.visibleIndices.isEmpty && state.scrollPosition == .init(index: 1))
    #expect(state.pendingScrollRestore == nil && state.scrollCommand?.position == .init(index: 1))
  }

  @Test func reselectingCurrentLayoutKeepsTheGridPosition() {
    let state = screen()
    let command = state.scrollCommand
    var input = state.input
    state.update(input)
    #expect(state.scrollCommand == command && state.visibleIndices == [31, 32, 33])
    #expect(state.scrollPosition == .init(index: 31, offset: 1400))
    input.gridIdentityKey = "different-grid"
    input.gridCellSizeDp = 240
    state.update(input)
    #expect(state.visibleIndices.isEmpty && state.scrollPosition == .init(index: 1))
    #expect(state.pendingScrollRestore == nil && state.scrollCommand?.position == .init(index: 1))
  }

  @Test func closingReopenedSearchClearsBothQueries() {
    let home = screen()
    let books = [shelfComic("alpha"), shelfComic("metro")]
    let controller = LibrarySearchPanelController()
    for book in books {
      let search = LibrarySearchPanelState(controller: controller, query: "", source: .LOCAL,
        sourceItems: books, results: books, library: home)
      #expect(controller.isOpen && search.query.isEmpty)
      search.setQuery(book.title)
      search.update(sourceItems: books, results: [book], filters: .init(), panels: [], sorting: .init(),
                    progress: [:], localIDs: [])
      #expect(search.shown == [book])
      search.leave(.Cancel)
      search.finishClosing()
      #expect(!controller.isOpen && search.query.isEmpty)
      #expect(home.itemCount == 60 && home.scrollPosition.index == 31)
    }
  }

  @Test func remountingTheOpenPanelRetainsTheQueryAndResults() {
    let home = screen()
    let books = [shelfComic("alpha"), shelfComic("metro")]
    let metro = shelfComic("metro")
    let search = LibrarySearchPanelState(query: "", source: .LOCAL, sourceItems: books, results: books, library: home)
    search.setQuery("metro")
    for _ in 0..<2 {
      _ = LibrarySearchPanel(state: search)
      search.update(sourceItems: books, results: [metro], filters: .init(), panels: [], sorting: .init(),
                    progress: [:], localIDs: [])
      #expect(search.controller.isOpen && search.query == "metro" && search.shown == [metro])
    }
    search.leave(.Cancel)
    search.finishClosing()
    #expect(search.query.isEmpty && home.itemCount == 60)
  }
}
