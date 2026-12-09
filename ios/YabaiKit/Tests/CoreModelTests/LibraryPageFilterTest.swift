import Foundation
import Testing

@testable import CoreModel

struct LibraryPageFilterTest {

  private func item(
    _ id: String, _ format: FormatType, _ pageCount: Int?, _ source: SourceType = .LOCAL
  ) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: source, libraryId: "library", title: id, format: format,
      pageCount: pageCount)
  }

  @Test("a range holds both of its bounds and an open end holds everything past it")
  func case1() throws {
    let range = LibraryPageRange(min: 150, max: 300)
    #expect(range.contains(150))
    #expect(range.contains(300))
    #expect(!range.contains(149))
    #expect(!range.contains(301))
    #expect(LibraryPageRange(min: 500).contains(5000))
    #expect(LibraryPageRange(max: 50).contains(1))
  }
  @Test("an item without a page count fits only when unknown lengths are kept")
  func case2() throws {
    #expect(!LibraryPageRange(min: 10).matches(nil))
    #expect(LibraryPageRange(min: 10, includeUnknown: true).matches(nil))
    #expect(LibraryPageRange(min: 10).matches(10))
  }
  @Test("page counts are the ones the book page shows")
  func case3() throws {
    #expect(item("comic", .CBZ, 24, .KAVITA).libraryPageCount() == 24)
    #expect(item("kavita-epub", .EPUB, 12, .KAVITA).libraryPageCount() == nil)
    #expect(item("grimmory-epub", .EPUB, 320, .GRIMMORY).libraryPageCount() == 320)
    #expect(item("pdf", .PDF, 0, .LOCAL).libraryPageCount() == nil)
  }
  @Test("the pages filter keeps items in range and drops unknown lengths unless asked")
  func case4() throws {
    let issue = item("issue", .CBZ, 24)
    let volume = item("volume", .CBZ, 190)
    let novel = item("novel", .EPUB, 410, .GRIMMORY)
    let unknown = item("unknown", .EPUB, nil)
    let items = [issue, volume, novel, unknown]
    #expect(
      applyLibraryFilters(
        items: items, filters: LibraryFilterState(pages: LibraryPageRange(min: 150, max: 500))) == [
          volume, novel,
        ])
    #expect(
      applyLibraryFilters(
        items: items,
        filters: LibraryFilterState(pages: LibraryPageRange(max: 50, includeUnknown: true))) == [
          issue, unknown,
        ])
  }
  @Test("a page count provider decides a series tile's length")
  func case5() throws {
    let series = item("series", .CBZ, nil)
    #expect(
      applyLibraryFilters(
        items: [series], filters: LibraryFilterState(pages: LibraryPageRange(min: 150)),
        pageCountProvider: { _ in 24 + 180 }) == [series])
  }
  @Test("the pages sort puts the shortest first, ties by title and unknown lengths last")
  func case6() throws {
    let unknown = item("Unknown", .EPUB, nil)
    let long = item("Long", .CBZ, 400)
    let shortB = item("Beta", .CBZ, 24)
    let shortA = item("alpha", .CBZ, 24)
    let series = item("Series", .CBZ, nil)
    #expect(
      applyLibrarySort(
        items: [unknown, long, shortB, series, shortA], sortMode: .PAGES,
        pageCountOf: { $0 == series ? 212 : $0.libraryPageCount() }) == [
          shortA, shortB, series, long, unknown,
        ])
  }
  @Test("the histogram counts each item in the bar its length falls in and the unknown ones apart")
  func case7() throws {
    let short = item("short", .CBZ, 24)
    let long = item("long", .CBZ, 2400)
    let series = item("series", .CBZ, nil)
    let unknown = item("unknown", .EPUB, nil)
    let histogram = buildLibraryPageHistogram([short, long, series, unknown]) {
      $0 == series ? 22 + 28 + 210 : $0.libraryPageCount()
    }
    let bars = histogram.bars
    #expect(bars.count == LibraryPageStops.count - 1)
    #expect(bars[libraryPageBarIndex(24)] == 1)
    #expect(bars[libraryPageBarIndex(260)] == 1)
    #expect(bars.last == 1)
    #expect(bars.reduce(0, +) == 3)
    #expect(histogram.unknown == 1)
    #expect(histogram.hasKnownLengths)
  }
  @Test("the histogram is counted with every filter but pages applied")
  func case8() throws {
    let comic = item("comic", .CBZ, 24)
    let pdf = item("pdf", .PDF, 300)
    let facets = buildContextualLibraryFilterFacets(
      items: [comic, pdf],
      filters: LibraryFilterState(formats: [.CBZ], pages: LibraryPageRange(min: 200)))
    #expect(facets.pages.bars.reduce(0, +) == 1)
    #expect(facets.pages.bars[libraryPageBarIndex(24)] == 1)
    #expect(facets.counts.formats[.CBZ] == 0)
    #expect(facets.counts.formats[.PDF] == 1)
  }
  @Test("a hidden pages panel drops its range")
  func case9() throws {
    let state = LibraryFilterState(pages: LibraryPageRange(min: 100))
    #expect(!state.isEmpty)
    #expect(state.visibleInPanels([.Format]).isEmpty)
    #expect(state.visibleInPanels([.Pages]) == state)
  }
  @Test("every source offers its panels group by group with pages last")
  func case10() throws {
    for source in SourceType.allCases {
      let panels = availableLibraryFilterPanels(source)
      #expect(panels.last == .Pages)
      #expect(panels.first == .Library)
      let groups = panels.map { LibraryFilterGroup.allCases.firstIndex(of: $0.group)! }
      #expect(groups == groups.sorted())
    }
  }
}
