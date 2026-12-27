import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryPageRangeModelTest {
  private let end = Float(LibraryPagePositionEnd)

  @Test("no filter spans the whole track and a range sits on its stops") func test1() throws {
    libraryAssertEqual(0...end, libraryPageSliderPositions(range: nil))
    libraryAssertEqual(
      Float(LibraryPageStops.firstIndex(of: 150)!)...Float(LibraryPageStops.firstIndex(of: 300)!),
      libraryPageSliderPositions(range: LibraryPageRange(min: 150, max: 300)))
  }

  @Test("a typed bound sits between the stops around it and past the last stop at the end")
  func test2() throws {

    libraryAssertEqual(
      Float(LibraryPageStops.firstIndex(of: 100)!) + 0.4, libraryPagePosition(pageCount: 120),
      0.0001)
    libraryAssertEqual(end, libraryPagePosition(pageCount: 2_000))
    libraryAssertEqual(0, libraryPagePosition(pageCount: 0))
  }

  @Test("the moved handle snaps to a stop and the other stays put") func test3() throws {
    let current: ClosedRange<Float> = 7.4...11

    let snapped = try snapLibraryPagePositions(current: current, moved: 7.4...12.6)

    libraryAssertEqual(7.4...13, snapped)
  }

  @Test("handles on the first and last stops mean no bound") func test4() throws {
    libraryAssertNil(try libraryPageRangeAt(positions: 0...end, current: nil))
    libraryAssertEqual(
      LibraryPageRange(min: 150),
      try libraryPageRangeAt(
        positions: Float(LibraryPageStops.firstIndex(of: 150)!)...end, current: nil))
    libraryAssertEqual(
      LibraryPageRange(max: 50),
      try libraryPageRangeAt(
        positions: 0...Float(LibraryPageStops.firstIndex(of: 50)!), current: nil))
  }

  @Test("a handle between stops keeps its typed bound and the switch carries over") func test5()
    throws
  {
    let current = LibraryPageRange(min: 120, max: 300, includeUnknown: true)

    let moved = try libraryPageRangeAt(
      positions: libraryPagePosition(pageCount: 120)...Float(LibraryPageStops.firstIndex(of: 500)!),
      current: current)

    libraryAssertEqual(LibraryPageRange(min: 120, max: 500, includeUnknown: true), moved)
  }

  @Test("typed bounds swap when the lower is above the upper and empty bounds clear the filter")
  func test6() throws {
    libraryAssertEqual(
      LibraryPageRange(min: 100, max: 400),
      libraryPageRange(min: 400, max: 100, includeUnknown: false))
    libraryAssertNil(libraryPageRange(min: nil, max: nil, includeUnknown: true))
    libraryAssertNil(libraryPageRange(min: 0, max: nil, includeUnknown: false))
  }

  @Test("the histogram lights every bar the handles cover") func test7() throws {
    let stops = LibraryPageStops
    libraryAssertEqual(
      LibraryPageBarRange(first: stops.firstIndex(of: 150)!, last: stops.firstIndex(of: 300)! - 1),
      libraryPageHighlightedBars(
        positions: libraryPageSliderPositions(range: LibraryPageRange(min: 150, max: 300))))

    libraryAssertEqual(
      LibraryPageBarRange(first: stops.firstIndex(of: 100)!, last: stops.firstIndex(of: 100)!),
      libraryPageHighlightedBars(
        positions: libraryPagePosition(pageCount: 120)...libraryPagePosition(pageCount: 140)))
  }

  @Test("labels name the range the way the sheet and the chip show it") func test8() throws {
    libraryAssertEqual("Any", libraryPageRangeText(range: nil, locale: libraryTestLocale))
    libraryAssertEqual(
      "150–300",
      libraryPageRangeText(range: LibraryPageRange(min: 150, max: 300), locale: libraryTestLocale))
    libraryAssertEqual(
      "1,000+", libraryPageRangeText(range: LibraryPageRange(min: 1_000), locale: libraryTestLocale)
    )
    libraryAssertEqual(
      "Up to 50", libraryPageRangeText(range: LibraryPageRange(max: 50), locale: libraryTestLocale))
    libraryAssertEqual(
      "150–300 pages",
      libraryPageRangeChipLabel(
        range: LibraryPageRange(min: 150, max: 300), locale: libraryTestLocale))
    libraryAssertEqual(
      "Up to 50 pages or unknown",
      libraryPageRangeChipLabel(
        range: LibraryPageRange(max: 50, includeUnknown: true), locale: libraryTestLocale))
    libraryAssertEqual(
      "Known lengths", libraryPageRangeChipLabel(range: .init(), locale: libraryTestLocale))
    libraryAssertEqual(
      "1 book has no page count", libraryUnknownLengthText(count: 1, locale: libraryTestLocale))
    libraryAssertEqual(
      "114 books have no page count",
      libraryUnknownLengthText(count: 114, locale: libraryTestLocale))
  }

  @Test("fields take digits only") func test9() throws {
    libraryAssertEqual("120", libraryPageBoundInput(text: "1a2-0"))
    libraryAssertEqual(120, parseLibraryPageBound(text: "120"))
    libraryAssertNil(parseLibraryPageBound(text: ""))
  }

  @Test("the applied chip names the range and its x clears it") func test10() throws {
    let state = LibraryFilterState(pages: LibraryPageRange(min: 150, max: 300))

    let applied = appliedLibraryFilters(
      state: state, panels: [LibraryFilterPanel.Pages], libraryTitlesById: [:])

    libraryAssertEqual(["150–300 pages"], applied.map(\.label))
    libraryAssertEqual(LibraryFilterState(), try librarySingle(applied).without)
    libraryAssertEqual(1, LibraryFilterPanel.Pages.selectedCount(filterState: state))
  }

  @Test("a page range survives being saved") func test11() throws {
    let ranges = [
      LibraryPageRange(min: 150, max: 300), LibraryPageRange(max: 50, includeUnknown: true),
      LibraryPageRange(min: 1_000),
    ]

    ranges.forEach { range in
      libraryAssertEqual(range, decodeLibraryPageRange(value: encodeLibraryPageRange(range: range)))
    }
    libraryAssertNil(encodeLibraryPageRange(range: nil))
    libraryAssertNil(decodeLibraryPageRange(value: "garbage"))
    libraryAssertNil(decodeLibraryPageRange(value: "::1"))
  }
}
