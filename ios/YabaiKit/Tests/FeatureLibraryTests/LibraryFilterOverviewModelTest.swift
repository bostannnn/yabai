import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterOverviewModelTest {
  @Test("each kind of choice has its own form") func test1() throws {
    libraryAssertEqual(LibraryFilterSectionStyle.Tiles, LibraryFilterPanel.Library.sectionStyle)
    libraryAssertEqual(
      LibraryFilterSectionStyle.Tiles, LibraryFilterPanel.ReadingStatus.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Tiles, LibraryFilterPanel.Mood.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Checks, LibraryFilterPanel.Language.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Checks, LibraryFilterPanel.Location.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.TopChips, LibraryFilterPanel.Genre.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Letters, LibraryFilterPanel.Publisher.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Stacks, LibraryFilterPanel.Series.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Timeline, LibraryFilterPanel.When.sectionStyle)
    libraryAssertEqual(LibraryFilterSectionStyle.Length, LibraryFilterPanel.Pages.sectionStyle)
  }

  @Test("past six libraries the tiles are the five with most books and a tile for the rest")
  func test2() throws {
    let ids = (1...9).map(String.init)
    let facets = LibraryFilterFacets(
      libraries: ids,
      counts: LibraryFilterFacetCounts(libraries: ModelStringMap(ids.map { ($0, 100 - Int($0)!) })))

    let tiles = try libraryFilterTiles(
      panel: LibraryFilterPanel.Library, state: LibraryFilterState(libraries: ["9"]),
      facets: facets, libraryTitlesById: ModelStringMap(ids.map { ($0, "Library \($0)") }),
      maxTiles: 6)

    libraryAssertEqual(["1", "2", "3", "4", "5", "9"], tiles.tiles.map { $0.key })
    libraryAssertEqual(3, tiles.moreCount)
    libraryAssertEqual(["Library 6", "Library 7"], tiles.moreNames)
  }

  @Test("four libraries all fit as tiles") func test3() throws {
    let facets = LibraryFilterFacets(libraries: ["1", "2", "3", "4"])

    let tiles = try libraryFilterTiles(
      panel: LibraryFilterPanel.Library, state: LibraryFilterState(), facets: facets,
      libraryTitlesById: [:], maxTiles: 6)

    libraryAssertEqual(4, tiles.tiles.count)
    libraryAssertEqual(0, tiles.moreCount)
  }

  @Test("the timeline puts named periods after the pile their first year falls in") func test4()
    throws
  {
    let facets = LibraryFilterFacets(
      times: ["1940s", "1910s", "World War II", "Cold War", "1800s", "Some Old Days"],
      counts: LibraryFilterFacetCounts(times: [
        "1940s": 9, "1910s": 2, "world war ii": 5, "cold war": 1, "1800s": 4, "some old days": 3,
      ]))

    let rows = libraryFilterTimelineRows(
      state: LibraryFilterState(times: ["1940s"]), facets: facets)

    libraryAssertEqual(
      ["1800s", "1910s", "World War II", "1940s", "Cold War", "Some Old Days"],
      rows.map { $0.value })
    #expect(try librarySingle(rows.filter { $0.value == "1940s" }).selected)
    #expect(try librarySingle(rows.filter { $0.value == "Cold War" }).period)
  }

  @Test("a whole century leads its decades as a stop of its own") func test5() throws {
    let facets = LibraryFilterFacets(times: ["1910s", "20th century", "1800s"])

    let rows = libraryFilterTimelineRows(state: LibraryFilterState(), facets: facets)

    libraryAssertEqual(["1800s", "20th century", "1910s"], rows.map { $0.value })
    #expect(rows.allSatisfy { !($0.period) })
  }

  @Test("a named period with no known year has no place on the line") func test6() throws {
    libraryAssertNil(libraryNamedPeriodOrder(label: "The long afternoon"))
    libraryAssertEqual(3930.5, libraryNamedPeriodOrder(label: "World War II")!, 0.0)
    libraryAssertEqual(1019.5, libraryNamedPeriodOrder(label: "Victorian era")!, 0.0)
  }

  @Test("length tiles count the slider's bars they cover") func test7() throws {
    let bars = LibraryPageStops.dropLast(1).map { _ in 1 }
    let histogram = LibraryPageHistogram(bars: bars)

    libraryAssertEqual(8, try LibraryLengthBucket.Short.count(histogram: histogram))
    libraryAssertEqual(3, try LibraryLengthBucket.Medium.count(histogram: histogram))
    libraryAssertEqual(2, try LibraryLengthBucket.Long.count(histogram: histogram))
    libraryAssertEqual(2, try LibraryLengthBucket.VeryLong.count(histogram: histogram))
  }

  @Test("tapping lengths builds a span with no holes and drops back to nothing") func test8() throws
  {
    let short = libraryLengthRangeToggling(range: nil, bucket: LibraryLengthBucket.Short)
    libraryAssertEqual(LibraryPageRange(min: nil, max: 149), short)

    let shortToLong = libraryLengthRangeToggling(range: short, bucket: LibraryLengthBucket.Long)
    libraryAssertEqual(LibraryPageRange(min: nil, max: 499), shortToLong)
    libraryAssertEqual(
      ModelOrderedSet(LibraryLengthBucket.allCases.prefix(3)),
      libraryLengthBuckets(range: shortToLong))

    libraryAssertNil(libraryLengthRangeToggling(range: short, bucket: LibraryLengthBucket.Short))
  }

  @Test("a slider pick is no run of lengths, and a tile replaces it") func test9() throws {
    let picked = LibraryPageRange(min: 40, max: 250, includeUnknown: true)

    libraryAssertNil(libraryLengthBuckets(range: picked))
    libraryAssertEqual(
      LibraryPageRange(min: 500, max: nil, includeUnknown: true),
      libraryLengthRangeToggling(range: picked, bucket: LibraryLengthBucket.VeryLong))
  }

  @Test("a letter opens the page at that letter's label")
  func test10() throws {
      let groups = [
        LibraryFacetPageGroup(
          title: SelectedGroupTitle,
          values: [LibraryFacetPageValue(value: "Bunin", label: "Bunin", count: 3, selected: true)]),
        LibraryFacetPageGroup(
          title: "A",
          values: [
            LibraryFacetPageValue(
              value: "Akhmatova", label: "Akhmatova", count: 1, selected: false),
            LibraryFacetPageValue(value: "Aksakov", label: "Aksakov", count: 2, selected: false),
          ]),
        LibraryFacetPageGroup(
          title: "C",
          values: [
            LibraryFacetPageValue(value: "Chekhov", label: "Chekhov", count: 5, selected: false)
          ]),
      ]

      libraryAssertEqual(3, libraryFacetPageLetterIndex(groups, "A"))
      libraryAssertEqual(6, libraryFacetPageLetterIndex(groups, "C"))
      libraryAssertNil(libraryFacetPageLetterIndex(groups, "Z"))
  }

  @Test("a series line says how far you are")
  func test11() throws {
      libraryAssertEqual("41 · 12 read", libraryFilterSeriesLine(41, 12))
      libraryAssertEqual("9 · all read", libraryFilterSeriesLine(9, 9))
      libraryAssertEqual("6", libraryFilterSeriesLine(6, 0))
  }
}
