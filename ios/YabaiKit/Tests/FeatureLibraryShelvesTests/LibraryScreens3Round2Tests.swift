import CoreModel
import FeatureLibrary
import Testing
@testable import FeatureLibraryShelves

@MainActor struct LibraryShelfScreens3Round2Tests {
  @Test func reselectingCurrentSortMustKeepScrollPosition() throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves((1...60).map(String.init)), kind: .ContinueReading)
    state.reportViewport(indices: [31, 32, 33], offset: 1400, scrolling: false)
    let reset = state.scrollReset
    #expect(state.options.label == "Last read")
    state.selectOption(section: "sort", option: "ShelfOrder")
    #expect(state.scrollReset == reset)
    #expect(state.visibleIndices == [31, 32, 33])
    #expect(state.viewState.scrolled)
    state.selectOption(section: "sort", option: "Title")
    #expect(state.scrollReset == reset + 1)
    #expect(state.visibleIndices.isEmpty && !state.viewState.scrolled)
  }

  @Test func reselectingCurrentListLayoutMustKeepScrollPosition() throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves((1...60).map(String.init)), kind: .ContinueReading)
    state.selectOption(section: "layout", option: "list")
    state.reportViewport(indices: [31, 32, 33], offset: 1400, scrolling: false)
    let reset = state.scrollReset
    state.selectOption(section: "layout", option: "list")
    #expect(state.scrollReset == reset)
    #expect(state.visibleIndices == [31, 32, 33])
    #expect(state.viewState.scrolled)
    state.selectOption(section: "layout", option: "grid")
    #expect(state.scrollReset == reset + 1)
    #expect(state.visibleIndices.isEmpty && !state.viewState.scrolled)
  }

  @Test func closingReopenedRetainedBrowserMustClearQueryAgain() throws {
    let shelves = browserShelves(["alpha", "metro"])
    let state = try LibraryShelfItemsBrowserState(shelves: shelves, kind: .ContinueReading)
    state.setSearchQuery("alpha")
    #expect(state.visibleItems == [browserComic("alpha")])
    state.closed()
    #expect(state.search.query.isEmpty && state.visibleItems.count == 2)
    try state.update(shelves: shelves, actionContext: .init(), browseContextKey: "shelves", gridCellSizeDp: 96)
    #expect(state.search.isOpen)
    state.setSearchQuery("metro")
    #expect(state.visibleItems == [browserComic("metro")])
    state.closed()
    #expect(state.search.query.isEmpty)
    #expect(state.visibleItems.count == 2)
  }

  @Test func mountReopensSearchWithoutClearingAnOpenQuery() throws {
    let shelves = browserShelves(["alpha", "metro"])
    let state = try LibraryShelfItemsBrowserState(shelves: shelves, kind: .ContinueReading)
    state.setSearchQuery("alpha")
    state.closed()
    state.opened() // The browser view's onAppear callback.
    #expect(state.search.isOpen)
    state.setSearchQuery("metro")
    state.dispose() // An overlay stops viewport work without closing the browser.
    state.opened()
    try state.update(shelves: shelves, actionContext: .init(), browseContextKey: "shelves", gridCellSizeDp: 96)
    #expect(state.search.query == "metro" && state.visibleItems == [browserComic("metro")])
    state.closed()
    #expect(state.search.query.isEmpty && state.visibleItems.count == 2)
  }
}
