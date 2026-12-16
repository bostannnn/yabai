import CoreModel
import Testing
@testable import FeatureLibrary

@MainActor struct LoopCatalogTests {
    @Test func cancelAndCommitWithoutOpening() {
        let books = [slice55Book("one"), slice55Book("two")]
        var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "test", items: books)
        input.selectAnyItem = true
        var opened = 0
        var finished: [String] = []
        var callbacks = LibraryScreenCallbacks()
        callbacks.onItemSelected = { _ in opened += 1 }
        callbacks.onMarkSelectionRead = { ids, read in if read { finished = ids } }
        let state = LibraryScreenState(input: input, callbacks: callbacks)
        state.startSelection(item: books[0])
        state.tap(books[1])
        #expect(state.selectedIds == ["one", "two"])
        state.closeSelection()
        #expect(state.selectedIds.isEmpty && !state.selectionMode)
        state.startSelection()
        state.selectAll()
        state.performSelection(.markRead(true))
        #expect(finished == ["one", "two"])
        #expect(opened == 0 && !state.selectionMode)
    }

    @Test func statusBandsTrackCountsTogglesAndReset() {
        let counts = LibraryFilterFacetCounts(readingStatuses: [.NOT_STARTED: 6, .IN_PROGRESS: 4, .FINISHED: 2])
        let sheet = LibraryFilterSheetState(panels: [.ReadingStatus], facets: .init(counts: counts), shownCount: 12)
        #expect(sheet.tiles(.ReadingStatus).tiles.compactMap { $0.count } == [6, 4, 2])
        for index in [1, 2] { sheet.apply(sheet.tiles(.ReadingStatus).tiles[index].toggled) }
        #expect(sheet.filters.readingStatuses.count == 2)
        sheet.apply(sheet.tiles(.ReadingStatus).tiles[1].toggled)
        #expect(sheet.filters.readingStatuses == [.FINISHED])
        sheet.clearAll()
        #expect(sheet.filters.isEmpty)
    }

    @Test func recentTitlesRespectVisibleScopeAndDoNotSubmitOnBlank() {
        let books = (0...9).map { slice55Book(String($0)) }
        var progress: ModelStringMap<ItemProgressSummary> = [:]
        for (index, book) in books.enumerated() {
            progress[book.id] = ItemProgressSummary(label: "Resume", fraction: 0.3, lastReadAtEpochMillis: Int64(index))
        }
        let state = LibrarySearchPanelState(query: "", source: .GRIMMORY, sourceItems: books,
                                            results: Array(books.prefix(9)), progress: progress)
        #expect(state.sections == [.books, .showAll])
        #expect(state.showAllLabel == "Show all 9 in All books")
        #expect(state.shown.map { $0.id } == ["8", "7", "6", "5", "4", "3"])
        state.submit()
        #expect(!state.isClosing)
        state.setQuery("new")
        state.update(sourceItems: books, results: [], filters: .init(), panels: [], sorting: .init(), progress: progress, localIDs: [])
        #expect(state.sections == [.noMatches])
        state.setQuery("")
        state.update(sourceItems: books, results: Array(books.prefix(1)), filters: .init(), panels: [], sorting: .init(), progress: progress, localIDs: [])
        #expect(state.sections == [.hint, .showAll])
        state.choose(.ShowAll, forQuery: "")
        state.finishClosing()
        #expect(state.outcome == .ShowAll && !state.controller.isOpen)
    }
}
