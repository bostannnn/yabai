import CoreModel
import FeatureLibrary
import Foundation
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelvesAddedTest {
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
      pile: [.init(item: c, progress: nil, lastReadAtEpochMillis: 10)])
    #expect(state.allItems().map(\.id) == [a.id, b.id, c.id])
    #expect(state.hasContent && state.asLoading().isLoading && state.asLoading().ready() == state)
    #expect(
      LibraryShelvesState.placeholderLoading().isLoading
        && !LibraryShelvesState.placeholderLoading().hasContent)
  }
  @Test("Added: local and Grimmory continuations and tied shelf ordering") func sourceAndTies() {
    for source in [SourceType.LOCAL, .GRIMMORY] {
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
  @MainActor @Test("Added: Filters, In progress and Continue all skip a newly opened sample")
  func addedJustStartedSampleStaysOffShelf() throws {
    let books = (1...9).map {
      ReadableItem(id: "grimmory:\($0)", sourceType: .GRIMMORY, libraryId: "books",
                   title: "Book \($0)", format: .EPUB)
    }
    let progress = ModelStringMap(books.enumerated().map { index, item in
      (item.id, shelfProgress(fraction: index == 8 ? 0.005 : 0.37, lastReadAt: Int64(index + 1)))
    })
    let filters = try LibraryDerivedStateComputer().compute(
      .init(selectedSource: .GRIMMORY, libraries: [], items: books, progressByItemId: progress))
    let count = filters.selectedLibraryFilterFacets.counts.readingStatuses[.IN_PROGRESS]
    let shelves = LibraryShelvesStateComputer(seriesContinuationResolver: .init()).compute(
      .init(selectedSource: .GRIMMORY, items: books, progressByItemId: progress))
    var resumed: ReadableItem?
    let page = LibraryFoldPage(read: { resumed = $0 })
    page.update(libraryPileOf(entries: shelves.pile, order: nil, isLoading: false) {
      LibraryPileBook(entry: $0, progress: $0.progress)
    })
    page.readFront()
    #expect(count == 8)
    #expect(filters.selectedLibraryFilterFacets.counts.views[.InProgress] == count)
    let eligible = Array(books.dropLast().reversed())
    #expect(shelves.continueReading.map(\.item) == eligible)
    #expect(page.books.map(\.item) == eligible)
    #expect(resumed == eligible.first)
  }
}
