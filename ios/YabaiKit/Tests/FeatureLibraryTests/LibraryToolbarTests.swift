import CoreModel
import SwiftUI
import Testing

@testable import FeatureLibrary

@MainActor struct LibraryToolbarTests {
  @Test func selectionKeepsTheScopeOfFilteredResultsAndListEdits() {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "home", items: [slice55Book()])
    input.selectAnyItem = true
    let screen = LibraryScreenState(input: input)
    #expect(!screen.showsSelectionGridOnly)
    screen.startSelection()
    #expect(screen.showsSelectionGridOnly)
    input.searchQuery = "Japan"
    screen.update(input)
    #expect(!screen.showsSelectionGridOnly)
    input.searchQuery = ""
    input.filters = .init(tags: ["Japan"])
    screen.update(input)
    #expect(!screen.showsSelectionGridOnly)
    input.filters = .init()
    input.addingToList = "Summer"
    screen.update(input)
    #expect(!screen.showsSelectionGridOnly)
    #expect(screen.selectionMode)
  }

  @Test func selectionBackToTopTargetsTheScrollEdgeWithTheFoldHeld() {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "home", items: [slice55Book()])
    input.foldPage = LibraryFoldPage()
    input.selectAnyItem = true
    input.initialScrollPosition = .init(index: 10)
    let screen = LibraryScreenState(input: input)
    screen.startSelection()
    #expect(screen.holdsFold && !screen.showsSelectionGridOnly && !screen.shelvesHidden)
    screen.backToTop()
    #expect(screen.pendingScrollRestore == nil)
    #expect(screen.scrollCommand?.targetsTopEdge == true)
  }

  @Test func sharedSortControlsDoNotRetainTheLibrary() {
    weak var owner: LibraryScreenState?
    let controls: LibraryBrowseControlsState
    do {
      let screen = LibraryScreenState(input: .init(source: .LOCAL, browseContextKey: "home"))
      owner = screen
      controls = screen.browseControls
    }
    #expect(owner == nil)
    controls.select(sectionID: "sort", optionID: LibrarySortMode.AUTHOR.rawValue)
  }

  #if os(macOS)
  @Test func moreTracksTheCurrentSortAndCoverSizeWithoutAMountedGridToolbar() async throws {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "home", items: [slice55Book()])
    input.sortMode = .LAST_READ
    let screen = LibraryScreenState(input: input)
    var slots = LibraryScreenSlots()
    slots.headingActions = nil
    let mount = ScreenTestMount(
      LibraryScreen(state: screen, slots: slots).environment(\.libraryCoverAsPrinted, true))
    defer { mount.close() }
    let menu = screen.browseControls
    try await mount.settle { menu.coverAsPrinted }
    #expect(menu.label == LibrarySortMode.LAST_READ.label)
    var chosen: LibrarySortMode?
    screen.callbacks.onSortModeChanged = { chosen = $0 }
    input.sortMode = .TITLE
    input.gridCellSizeDp = LibraryCoverSize.Huge.cellSizeDp
    screen.update(input)
    try await mount.settle { menu.label == LibrarySortMode.TITLE.label && menu.coverSize == .Huge }
    #expect(menu === screen.browseControls)
    menu.select(sectionID: "sort", optionID: LibrarySortMode.AUTHOR.rawValue)
    #expect(chosen == .AUTHOR)
  }
  #endif
}
