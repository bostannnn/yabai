import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelfTabCountsTest {
  private func reading(_ id: String) -> ContinueReadingShelfItem {
    ContinueReadingShelfItem(
      item: ReadableItem(id: id, sourceType: .LOCAL, libraryId: "local", title: id, format: .EPUB),
      progress: ItemProgressSummary(label: "", fraction: 0.4))
  }
  @Test("In progress counts the whole shelf, as the header and See all do") func wholeShelf() {
    let result = libraryShelfTabCounts(
      LibraryShelvesState(continueReading: [reading("a"), reading("b"), reading("c")]))
    #expect(result.map(\.0) == [.InProgress])
    #expect(result.map(\.1) == [3])
  }
  @MainActor @Test("In progress stays visible when the reading card holds its only book") func onlyBook() {
    // On iPhone the user chose to keep the tab and the card's book visible (2026-12-13).
    let entry = reading("a")
    let zone = LibraryShelvesZoneState(state: .init(continueReading: [entry]))
    #expect(zone.tabs.map(\.0) == [.InProgress] && zone.tabs.map(\.1) == [1])
    #expect(zone.stripItems == [entry.item])
    #expect(libraryShelfTabCounts(.init()).isEmpty)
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
    let zone = LibraryShelvesZoneState(state: shelves, onItemSelected: { resumed = $0 })
    zone.continueReading()
    var opened: LibraryShelfBrowserKind?
    zone.onBrowseShelf = { opened = $0 }
    zone.seeAll()
    #expect(count == 8)
    #expect(filters.selectedLibraryFilterFacets.counts.views[.InProgress] == count)
    let eligible = Array(books.dropLast().reversed())
    #expect(zone.tabs.first?.1 == 8)
    #expect(zone.cardItem == eligible.first)
    #expect(resumed == eligible.first)
    #expect(zone.stripItems == Array(eligible.dropFirst()))
    #expect(opened == .ContinueReading)
    let browser = try LibraryShelfItemsBrowserState(shelves: shelves, kind: #require(opened))
    #expect(browser.visibleItems == eligible)
  }
  @MainActor @Test("Preview fills all twelve slots when the featured book is last")
  func addedReadingOrderCardBeyondStripLimit() throws {
    let entries = (1...13).reversed().map { number in
      ContinueReadingShelfItem(
        item: shelfComic(String(number)),
        progress: shelfProgress(fraction: 0.25, lastReadAt: Int64(number)))
    }
    let oldest = try #require(entries.last)
    let order = LibraryReadingOrderCard(
      item: oldest.item, progress: oldest.progress, overline: "Next", readLabel: "Continue",
      thenLine: nil, onRead: {}, onOpenList: {})
    let shelves = LibraryShelvesState(continueReading: entries)
    let zone = LibraryShelvesZoneState(state: shelves, actionContext: .init(readingOrderCard: order))
    #expect(zone.cardItem == oldest.item)
    #expect(zone.tabs.first?.1 == 13)
    #expect(zone.stripItems == entries.prefix(12).map(\.item))
    #expect(shelves.browserState(.ContinueReading).books == entries.map(\.item))
  }
}
