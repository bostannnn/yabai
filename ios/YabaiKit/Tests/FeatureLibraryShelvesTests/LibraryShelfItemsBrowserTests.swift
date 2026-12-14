import CoreModel
import FeatureLibrary
import Foundation
import Synchronization
import Testing
@testable import FeatureLibraryShelves

func browserComic(_ id: String) -> ReadableItem {
  .init(id: "kavita:item:\(id)", sourceType: .KAVITA, libraryId: "kavita:library:comics", remoteId: id,
    title: "Akira \(id)", format: .CBZ, comicMetadata: .init(series: "Akira", issueTitle: "Issue \(id)", issueNumber: id))
}
func browserProgress() -> ItemProgressSummary {
  .init(label: "Resume on page 3", fraction: 0.3, currentPage: 3, pageCount: 10, lastReadAtEpochMillis: 100)
}
func browserShelves(_ ids: [String]) -> LibraryShelvesState {
  .init(continueReading: ids.map { .init(item: browserComic($0), progress: browserProgress()) })
}
@MainActor struct LibraryShelfItemsBrowserInstrumentationTests {
  @Test func shelfItemsBrowserMoreActionsOpensTheBookPage() throws {
    let item = browserComic("continue-2"); let opened = Mutex<ReadableItem?>(nil)
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["continue-2"]), kind: .ContinueReading,
      actionContext: .init(onOpenItemPage: { item in opened.withLock { $0 = item } }))
    #expect(state.tabs.map { $0.0.title } == ["In progress"])
    // iPhone decision: long press -> Book page replaces the tile's More actions dots.
    let first = try #require(state.contextActions(for: item).first)
    #expect(first.title == "Book page")
    first.action(); #expect(opened.withLock { $0 } == item)
  }
  @Test func seeAllOpensBrowserAndBackReturnsToShelves() throws {
    var activeKind: LibraryShelfBrowserKind?
    let shelves = browserShelves((1...5).map { "continue-see-all-\($0)" })
    let zone = LibraryShelvesZoneState(state: shelves, onBrowseShelf: { activeKind = $0 })
    #expect(zone.selectedShelf == .ContinueReading)
    zone.seeAll(); #expect(activeKind == .ContinueReading)
    let state = try LibraryShelfItemsBrowserState(shelves: shelves, kind: #require(activeKind), onBack: { activeKind = nil })
    // iPhone adaptation: search is the tab's external search, the native bar names the shelf.
    #expect(state.kind.title == "In progress" && state.search.placeholder == "Search shelves")
    #expect(state.tabs.map(\.1) == [5]) // No separate “5 items” subtitle.
    state.back(); #expect(activeKind == nil)
    #expect(zone.selectedShelf == .ContinueReading)
  }
  @Test func shelfItemsBrowserExternalSearchFiltersWithoutEmbeddedSearch() throws {
    let first = browserComic("alpha"); let second = browserComic("metro")
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["alpha", "metro"]), kind: .ContinueReading)
    state.setSearchQuery("metro")
    #expect(!state.visibleItems.contains(first) && state.visibleItems == [second])
    #expect(state.entries.map(\.supportingText) == ["Issue metro"])
    // The browser view contains no search field; this is the same owner the tab search writes.
    #expect(state.search.query == "metro")
  }
}
@MainActor struct LibraryShelfItemsBrowserAddedTests {
  @Test func browserMarqueesWaitForBothOptionsAndDeletionToDismiss() throws {
    let state = try LibraryShelfItemsBrowserState(
      shelves: browserShelves((1...30).map(String.init)), kind: .ContinueReading)
    #expect(state.usesOptionsSheet && state.marqueesEnabled)
    state.options.open()
    #expect(!state.marqueesEnabled)
    state.options.dismiss()
    #expect(state.marqueesEnabled)
    state.deleteImportedItem = shelfComic("2")
    #expect(!state.marqueesEnabled)
    state.options.open()
    state.deleteImportedItem = nil
    #expect(!state.marqueesEnabled)
    state.options.dismiss()
    #expect(state.marqueesEnabled)
  }

  @Test func added_tabs_keep_empty_selected_shelf_query_and_per_shelf_options() throws {
    let shelves = LibraryShelvesState(continueReading: browserShelves(["alpha", "metro"]).continueReading,
      recentlyFinished: [.init(item: browserComic("done"), progress: .init(label: "Finished", fraction: 1, isFinished: true))])
    let state = try LibraryShelfItemsBrowserState(shelves: shelves, kind: .ContinueReading)
    #expect(state.tabs.map(\.0) == [.ContinueReading, .RecentlyFinished])
    state.selectOption(section: "sort", option: "Title"); state.selectOption(section: "layout", option: "list")
    state.setSearchQuery("Akira"); try state.selectKind(.RecentlyFinished)
    #expect(state.search.query == "Akira" && !state.showsList && state.sortMode == .ShelfOrder)
    try state.selectKind(.ContinueReading)
    #expect(state.showsList && state.sortMode == .Title)
    try state.update(shelves: .init(recentlyFinished: shelves.recentlyFinished), actionContext: .init(), browseContextKey: "shelves", gridCellSizeDp: 96)
    #expect(state.tabs.map(\.0) == [.ContinueReading, .RecentlyFinished] && state.tabs.first?.1 == 0)
    #expect(state.visibleItems.isEmpty)
  }
  @Test func added_options_sheet_slider_and_choices_only_menu() throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["1"]), kind: .ContinueReading)
    #expect(state.usesOptionsSheet && state.options.showGridSizeOptions && !state.options.showFadeReadItems)
    #expect(state.options.optionSections.map(\.title) == ["Sort", "Layout"])
    #expect(state.options.optionSections[0].options.map(\.label) == ["Last read", "Recent activity", "Progress", "Title", "Series"])
    state.options.open(); state.options.setCoverSize(position: 0)
    #expect(state.gridCellSizeDp == 70 && state.options.saved.expanded)
    state.options.select(sectionID: "sort", optionID: "Progress")
    #expect(state.sortMode == .Progress && !state.options.saved.expanded)
    state.options.select(sectionID: "layout", optionID: "list")
    #expect(state.showsList && !state.usesOptionsSheet && !state.options.showGridSizeOptions && state.coverVariant == .ShelfRow)
    state.options.select(sectionID: "layout", optionID: "grid")
    #expect(!state.showsList && state.usesOptionsSheet)
  }
  @Test func added_external_search_back_clears_before_leaving_and_resets_on_close_context() throws {
    var leaves = 0; var edits: [String] = []
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["alpha", "metro"]), kind: .ContinueReading, onBack: { leaves += 1 })
    state.onSearchQueryChanged = { edits.append($0) }
    state.search.setQuery("no match") // Host may write the exposed search owner directly.
    #expect(state.visibleItems.isEmpty && state.emptyTitle == "Nothing matches “no match”")
    state.back(); #expect(leaves == 0 && state.search.query.isEmpty && state.visibleItems.count == 2)
    state.back(); #expect(leaves == 1 && !state.search.isOpen)
    state.search.update(context: "new", isOpen: true); state.setSearchQuery("metro")
    try state.update(shelves: browserShelves(["alpha", "metro"]), actionContext: .init(), browseContextKey: "other", gridCellSizeDp: 96)
    #expect(state.search.query.isEmpty && state.visibleItems.count == 2)
    #expect(edits == ["no match", "", "metro", ""])
  }
  @Test func added_sort_fallback_scroll_resets_saved_roundtrip_and_entrance_clock() throws {
    let book = browserComic("1").copy { $0.addedAtEpochMillis = 100 }
    let shelves = LibraryShelvesState(continueReading: [.init(item: book, progress: browserProgress())])
    let state = try LibraryShelfItemsBrowserState(shelves: shelves, kind: .ContinueReading)
    state.selectOption(section: "sort", option: "DateAdded")
    #expect(state.sortMode == .DateAdded)
    state.reportViewport(indices: [1], offset: 100, scrolling: true)
    #expect(state.viewState.scrolled && state.direction == .Forward)
    let reset = state.scrollReset
    state.setSearchQuery("Akira"); #expect(state.scrollReset > reset && !state.viewState.scrolled)
    state.selectOption(section: "layout", option: "list")
    let saved = try JSONDecoder().decode(LibraryShelfItemsSavedState.self, from: JSONEncoder().encode(state.saved))
    let restored = try LibraryShelfItemsBrowserState(shelves: shelves, kind: .ContinueReading, saved: saved)
    #expect(restored.showsList && restored.search.query == "Akira" && restored.sortMode == .DateAdded)
    try state.update(shelves: browserShelves(["1"]), actionContext: .init(), browseContextKey: "shelves", gridCellSizeDp: 96)
    #expect(state.sortMode == .ShelfOrder)
    let entered = ShelfSwitchEntranceState(switchedAt: 100, now: 399)
    #expect(entered.offset == 12); entered.enter(); #expect(entered.offset == 0)
    #expect(ShelfSwitchEntranceState(switchedAt: 100, now: 400).offset == 0)
  }
  @Test func added_prefetch_delays_direction_dedupe_generation_and_variant() async throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves((0..<9).map(String.init)), kind: .ContinueReading)
    let delay = Mutex<[Int64]>([]); let seen = Mutex<[String]>([])
    let owner = ShelfBrowserVisibleCoverPrefetcher()
    let request = ShelfBrowserCoverPrefetchRequest(visibleItemIndices: Array(0...9), isScrollInProgress: true, scrollDirection: .Forward)
    func run(_ generation: Int64, _ suffix: String, _ variant: LibraryCoverImageVariant = .Grid) async throws {
      try await owner.run(context: "shelves", generation: generation, entries: state.entries, request: request, variant: variant,
        key: { "\($0.id):\($1):\(suffix)" }, visible: { item, _ in seen.withLock { $0.append(item.id) } },
        sleep: { ms in try Task.checkCancellation(); delay.withLock { $0.append(ms) }; await Task.yield() })
    }
    try await run(0, "v0")
    #expect(seen.withLock { $0 } == (3..<9).map { browserComic(String($0)).id })
    #expect(delay.withLock { $0 } == [96] + Array(repeating: 32, count: 6))
    try await run(0, "v0"); #expect(seen.withLock { $0.count } == 6)
    try await run(1, "v1"); #expect(seen.withLock { $0.count } == 12)
    try await run(2, "v1"); #expect(seen.withLock { $0.count } == 12) // Generation does not clear remembered keys.
    try await run(2, "v1", .ShelfRow); #expect(seen.withLock { $0.count } == 18)
  }
  @Test func added_prefetch_cancellation_no_signal_and_dispose_resets_scrolling() async throws {
    let state = try LibraryShelfItemsBrowserState(shelves: browserShelves(["1"]), kind: .ContinueReading)
    let seen = Mutex(0)
    do {
      try await state.prefetch.run(context: "x", generation: 0, entries: state.entries,
        request: .init(visibleItemIndices: [0, 1], isScrollInProgress: false, scrollDirection: .Idle), variant: .Grid,
        key: { item, _ in item.id }, visible: { _, _ in seen.withLock { $0 += 1 } }, sleep: { _ in throw CancellationError() })
      Issue.record("Expected cancellation")
    } catch is CancellationError {} catch { throw error }
    #expect(seen.withLock { $0 } == 0)
    var reports: [Bool] = []; state.onCoverViewportScrollingChanged = { reports.append($0) }
    state.reportViewport(indices: [1], offset: 30, scrolling: true); state.dispose()
    #expect(reports == [true, false])
  }
}
