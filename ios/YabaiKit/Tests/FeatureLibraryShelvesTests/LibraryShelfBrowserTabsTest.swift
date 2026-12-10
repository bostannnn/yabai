import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelfBrowserTabsTest {
  @Test("just started books stay out of In progress") func justStarted() {
    let read = shelfComic("read-into")
    let first = shelfComic("first-page")
    let opened = shelfComic("opened")
    let state = LibraryShelvesStateComputer(
      seriesContinuationResolver: LibrarySeriesContinuationResolver()
    ).compute(
      LibraryShelvesInput(
        selectedSource: .LOCAL, items: [read, first, opened],
        progressByItemId: [
          read.id: ItemProgressSummary(
            label: "", fraction: 0.5, currentPage: 4, pageCount: 8, lastReadAtEpochMillis: 100),
          first.id: ItemProgressSummary(
            label: "", fraction: 0.125, currentPage: 1, pageCount: 8, lastReadAtEpochMillis: 300),
          opened.id: ItemProgressSummary(label: "", fraction: 0, lastReadAtEpochMillis: 200),
        ]))
    #expect(state.continueReading.map(\.item.id) == [read.id])
  }
  @Test("See all's tabs are the shelves with books, and the open one even when empty") func tabs() {
    let shelves = LibraryShelvesState(
      continueReading: [
        ContinueReadingShelfItem(item: shelfComic("a"), progress: shelfProgress("", fraction: 0.5))
      ],
      recentlyFinished: [
        RecentlyFinishedShelfItem(
          item: shelfComic("b"),
          progress: shelfProgress("Finished", fraction: 1, lastReadAt: 1, isFinished: true))
      ])
    let reading = shelves.browserTabs(selected: .ContinueReading)
    let next = shelves.browserTabs(selected: .NextInSeries)
    #expect(
      reading.map(\.0) == [.ContinueReading, .RecentlyFinished] && reading.map(\.1) == [1, 1])
    #expect(
      next.map(\.0) == [.ContinueReading, .NextInSeries, .RecentlyFinished]
        && next.map(\.1) == [1, 0, 1])
    #expect(LibraryShelvesState().browserState(.ContinueReading).books.isEmpty)
  }
  @Test("See all's tiles say what the home strip says") func tileText() throws {
    let issue = shelfComic("2")
    let entries = try LibraryShelfBrowserState.ContinueReading(items: [
      ContinueReadingShelfItem(
        item: issue,
        progress: ItemProgressSummary(
          label: "Resume on page 3 of 8", fraction: 0.375, currentPage: 3, pageCount: 8))
    ]).browserEntries(nowEpochMillis: 0)
    #expect(entries.count == 1)
    let entry = try #require(entries.first)
    #expect(entry.title == "Star Courier")
    #expect(entry.supportingText == continueReadingSupportingText(issue))
    #expect(entry.trailingText == "38%" && entry.progressFraction == 0.375)
  }
  @MainActor @Test("each shelf keeps its own sort and layout across a save") func saver() throws {
    let state = LibraryShelfBrowserViewState()
    state.setSortMode(.ContinueReading, .Title)
    state.setShowsList(.RecentlyFinished, true)
    let restored = try LibraryShelfBrowserViewState.restore(state.save())
    #expect(
      restored.sortMode(.ContinueReading) == .Title
        && restored.sortMode(.RecentlyFinished) == .ShelfOrder)
    #expect(restored.showsList(.RecentlyFinished) && !restored.showsList(.ContinueReading))
  }
}
