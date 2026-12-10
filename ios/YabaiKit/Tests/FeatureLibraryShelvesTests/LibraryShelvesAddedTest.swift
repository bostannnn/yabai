import CoreModel
import FeatureLibrary
import Foundation
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelvesAddedTest {
  @MainActor @Test("Added: saved form Codable round trip preserves the flat string list")
  func savedForm() throws {
    let state = LibraryShelfBrowserViewState()
    state.setSortMode(.ContinueReading, .Progress)
    state.setSortMode(.NextInSeries, .Series)
    state.setShowsList(.ContinueReading, true)
    state.scrolled = true
    let saved = state.save()
    #expect(
      saved.strings == [
        "ContinueReading", "Progress", "true", "NextInSeries", "Series", "false",
        "RecentlyFinished", "ShelfOrder", "false",
      ])
    let data = try JSONEncoder().encode(saved)
    #expect(try JSONDecoder().decode([String].self, from: data) == saved.strings)
    let decoded = try JSONDecoder().decode(LibraryShelfBrowserSavedForm.self, from: data)
    let restored = try LibraryShelfBrowserViewState.restore(decoded)
    #expect(restored.save() == saved && !restored.scrolled)
  }
  @MainActor
  @Test("Added: unknown names and incomplete rows throw; duplicate kinds retain any true layout")
  func unknownName() throws {
    #expect(throws: LibraryShelfBrowserRestoreError.self) {
      try LibraryShelfBrowserViewState.restore(.init(strings: ["Unknown", "Title", "true"]))
    }
    #expect(throws: LibraryShelfBrowserRestoreError.self) {
      try LibraryShelfBrowserViewState.restore(
        .init(strings: ["ContinueReading", "unknown", "false"]))
    }
    #expect(throws: LibraryShelfBrowserRestoreError.self) {
      try LibraryShelfBrowserViewState.restore(.init(strings: ["ContinueReading", "Title"]))
    }
    let state = try LibraryShelfBrowserViewState.restore(
      .init(strings: [
        "ContinueReading", "Title", "TRUE", "ContinueReading", "Series", "false", "NextInSeries",
        "Author", "yes",
      ]))
    #expect(state.sortMode(.ContinueReading) == .Series && state.showsList(.ContinueReading))
    #expect(!state.showsList(.NextInSeries))
    #expect(
      try LibraryShelfBrowserViewState.restore(.init(strings: [])).sortMode(.ContinueReading)
        == .ShelfOrder)
  }
  @Test("Added: reading card's only in-progress book hides that tab without hiding other shelves")
  func onlyReadingCard() {
    let item = shelfComic("one")
    let state = LibraryShelvesState(
      continueReading: [.init(item: item, progress: shelfProgress(fraction: 0.5))],
      recentlyFinished: [shelfFinished(1)])
    let tabs = libraryShelfTabCounts(state, readingCardItemId: item.id)
    #expect(tabs.map(\.0) == [.Finished] && tabs.map(\.1) == [1])
    #expect(state.browserState(.ContinueReading).count == 1)
    #expect(
      libraryShelfTabCounts(state, readingCardItemId: nil).map(\.0) == [.InProgress, .Finished])
  }
  @Test(
    "Added: every browser sort keeps Kotlin case ties and leading articles; search includes metadata"
  ) func sortingAndSearch() throws {
    let titles = ["The Apple", "apple", "APPLE", "A Zebra"]
    let entries = try LibraryShelfBrowserState.ContinueReading(
      items: titles.enumerated().map { index, title in
        ContinueReadingShelfItem(
          item: shelfBook(
            id: String(index), title: title, author: index < 3 ? "Same Author" : "Zed",
            series: index < 3 ? "Same Series" : "Zed",
            addedAtEpochMillis: Int64(index == 3 ? 5 : 10)),
          progress: shelfProgress(
            fraction: index == 3 ? 0.8 : 0.5, lastReadAt: Int64(index == 3 ? 20 : 10)))
      }
    ).browserEntries(nowEpochMillis: 1000)
    let expected: [(ShelfBrowserSortMode, [String?])] = [
      (.ShelfOrder, ["0", "1", "2", "3"]), (.RecentActivity, ["3", "0", "1", "2"]),
      (.Progress, ["3", "0", "1", "2"]),
      (.Title, ["3", "1", "2", "0"]), (.Series, ["1", "2", "0", "3"]),
      (.Author, ["1", "2", "0", "3"]), (.DateAdded, ["0", "1", "2", "3"]),
    ]
    for (mode, ids) in expected {
      #expect(entries.sortedFor(mode).map(\.item.remoteId) == ids, "\(mode)")
    }
    #expect(entries.searchedBy("APPLE").map(\.item.remoteId) == ["1", "2", "0"])
    #expect(entries.searchedBy("Same Author").map(\.item.remoteId) == ["1", "2", "0"])
    #expect(entries.searchedBy("Same Series").map(\.item.remoteId) == ["1", "2", "0"])
    #expect(entries.searchedBy(" \n").map(\.item.id) == entries.map(\.item.id))
    #expect(
      shelfBrowserSortModes(kind: .ContinueReading, items: entries.map(\.item))
        == ShelfBrowserSortMode.allCases)
    #expect(
      shelfBrowserSortModes(kind: .NextInSeries, items: [shelfComic("1")]) == [
        .ShelfOrder, .RecentActivity, .Title, .Series,
      ])
    #expect(ShelfBrowserSortMode.ShelfOrder.label(.ContinueReading) == "Last read")
    #expect(ShelfBrowserSortMode.ShelfOrder.label(.RecentlyFinished) == "Recently finished")
  }
  @Test("Added: date labels honor a non-UTC day and year boundary") func dateBoundary() throws {
    let zone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let finished = shelfFinished(try shelfMillis("2026-01-01T00:30:00Z"))
    let now = try shelfMillis("2026-01-09T12:00:00Z")
    #expect(finished.tileMetaText(nowEpochMillis: now, zone: zone) == "31 Dec 2025")
    #expect(finished.tileMetaText(nowEpochMillis: now, zone: .gmt) == "1 Jan")
    let october = shelfFinished(try shelfMillis("2026-10-18T00:30:00Z"))
    #expect(
      october.tileMetaText(nowEpochMillis: try shelfMillis("2026-10-26T12:00:00Z"), zone: zone)
        == "17 Oct")
  }
  @Test("Added: shelf cache uses content equality, promotes reads and evicts at twelve")
  func cacheLRU() {
    let computer = LibraryShelvesStateComputer(
      seriesContinuationResolver: LibrarySeriesContinuationResolver())
    func input(_ id: Int) -> LibraryShelvesInput {
      let item = shelfComic(String(id))
      return LibraryShelvesInput(
        selectedSource: .LOCAL, items: [item],
        progressByItemId: [item.id: shelfProgress(fraction: 0.4, lastReadAt: Int64(id + 1))])
    }
    for id in 0..<12 { _ = computer.compute(input(id)) }
    _ = computer.compute(input(0))
    #expect(computer.stateCacheHits == 1)
    _ = computer.compute(input(12))
    _ = computer.compute(input(0))
    #expect(computer.stateCacheHits == 2)
    _ = computer.compute(input(1))
    #expect(computer.stateCacheHits == 2)
  }
  @Test("Added: state helpers retain ordered distinct items and loading state") func stateHelpers()
  {
    let a = shelfComic("a")
    let b = shelfComic("b")
    let c = shelfComic("c")
    let state = LibraryShelvesState(
      continueReading: [.init(item: a, progress: shelfProgress(fraction: 0.5))],
      nextInSeries: [.init(item: b, currentItem: a, lastActivityAtEpochMillis: 10)],
      recentlyFinished: [.init(item: c, progress: shelfProgress(fraction: 1))])
    #expect(state.allItems().map(\.id) == [a.id, b.id, c.id])
    #expect(state.hasContent && state.asLoading().isLoading && state.asLoading().ready() == state)
    #expect(
      LibraryShelvesState.placeholderLoading().isLoading
        && !LibraryShelvesState.placeholderLoading().hasContent)
    #expect(
      state.browserState(.NextInSeries).title == "Up next"
        && state.browserState(.RecentlyFinished).books == [c])
  }
  @Test("Added: browser prefetch offsets, filters, deduplication and direction limits")
  func browserPrefetch() throws {
    let items = (0..<9).map {
      shelfBook(id: String($0), title: "Book \($0)", author: "", series: "", addedAtEpochMillis: 0)
    }
    var entries = try LibraryShelfBrowserState.ContinueReading(
      items: items.map { .init(item: $0, progress: shelfProgress(fraction: 0.5)) }
    ).browserEntries(nowEpochMillis: 0)
    entries.append(contentsOf: entries.prefix(1))
    func targets(
      _ direction: ShelfBrowserCoverPrefetchScrollDirection, scrolling: Bool = true, limit: Int = 6
    ) throws -> [ShelfBrowserCoverPrefetchTarget] {
      try shelfBrowserCoverPrefetchTargets(
        visibleItemIndices: [-1, 0] + Array(1...11), entries: entries, variant: .Grid,
        isScrollInProgress: scrolling, scrollDirection: direction, maxTargetsWhileScrolling: limit
      ) { item, _ in item.remoteId == "1" ? " " : item.id }
    }
    #expect(try targets(.Forward).map(\.item.remoteId) == ["3", "4", "5", "6", "7", "8"])
    #expect(try targets(.Backward).map(\.item.remoteId) == ["0", "2", "3", "4", "5", "6"])
    #expect(try targets(.Idle).map(\.item.remoteId) == targets(.Backward).map(\.item.remoteId))
    #expect(try targets(.Forward, scrolling: false).count == 8)
    #expect(throws: ShelfPrefetchError.self) { try targets(.Forward, limit: -1) }
    #expect(shelfBrowserCoverImageVariant(showListView: true, gridCellSizeDp: 240) == .ShelfRow)
    for size in [120, 176, 240] {
      #expect(
        shelfBrowserCoverImageVariant(showListView: false, gridCellSizeDp: size)
          == libraryGridCoverImageVariant(gridCellSizeDp: size))
    }
    let local = try LibraryShelfBrowserState.ContinueReading(items: [
      .init(item: shelfComic("local"), progress: shelfProgress(fraction: 0.5))
    ]).browserEntries(nowEpochMillis: 0)
    #expect(
      try shelfBrowserCoverPrefetchTargets(
        visibleItemIndices: [1], entries: local, variant: .Grid, isScrollInProgress: false,
        scrollDirection: .Idle, maxTargetsWhileScrolling: 6
      ) { _, _ in "local" }.isEmpty)
  }
  @Test("Added: local and Stump continuations and tied shelf ordering") func sourceAndTies() {
    for source in [SourceType.LOCAL, .GRIMMORY, .STUMP] {
      let first = shelfIssue(id: "1", issueNumber: "1", sourceType: source)
      let second = shelfIssue(id: "2", issueNumber: "2", sourceType: source)
      let state = LibraryShelvesStateComputer(
        seriesContinuationResolver: LibrarySeriesContinuationResolver()
      ).compute(
        .init(
          selectedSource: source, items: [first, second],
          progressByItemId: [first.id: shelfProgress(fraction: 0.5, lastReadAt: 100)]))
      #expect(state.nextInSeries.map(\.item.id) == [second.id])
    }
  }
}
