import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterSheetModelTest {
  private let authorFacets = LibraryFilterFacets(
    authors: ["Ruth Amari", "Lena Aster", "Tomas Ellery", "Анна Лесная", "Илья Горский"],
    counts: LibraryFilterFacetCounts(authors: [
      "ruth amari": 1, "lena aster": 2, "tomas ellery": 1, "анна лесная": 1, "илья горский": 3,
    ]))

  @Test("picked values are pinned under Selected and leave their letter") func test1() throws {
    let groups = libraryFacetPageGroups(
      panel: LibraryFilterPanel.Author, state: LibraryFilterState(authors: ["Анна Лесная"]),
      facets: authorFacets, libraryTitlesById: [:])

    libraryAssertEqual([SelectedGroupTitle, "A", "E", "Г"], groups.map(\.title))
    libraryAssertEqual(["Анна Лесная"], groups.first!.values.map(\.label))
    #expect(try librarySingle(groups.first!.values).selected)

    libraryAssertEqual(["Ruth Amari", "Lena Aster"], groups[1].values.map(\.label))
    libraryAssertEqual(2, groups[1].values[1].count)
  }

  @Test("a search keeps only matching values") func test2() throws {
    let groups = libraryFacetPageGroups(
      panel: LibraryFilterPanel.Author, state: LibraryFilterState(), facets: authorFacets,
      libraryTitlesById: [:], query: " ast ")

    libraryAssertEqual(["A"], groups.map(\.title))
    libraryAssertEqual(["Lena Aster"], try librarySingle(groups).values.map(\.label))
  }

  @Test("a picked value the facets no longer have still shows, at zero") func test3() throws {
    let groups = libraryFacetPageGroups(
      panel: LibraryFilterPanel.Author, state: LibraryFilterState(authors: ["Gone Author"]),
      facets: authorFacets, libraryTitlesById: [:])

    let picked = try librarySingle(groups.first!.values)
    libraryAssertEqual("Gone Author", picked.label)
    libraryAssertEqual(0, picked.count)
  }

  @Test("libraries show by title and group by it") func test4() throws {
    let groups = libraryFacetPageGroups(
      panel: LibraryFilterPanel.Library, state: LibraryFilterState(),
      facets: LibraryFilterFacets(libraries: ["2", "1"]),
      libraryTitlesById: ["1": "Manga", "2": "Books"])

    libraryAssertEqual(["B", "M"], groups.map(\.title))
    libraryAssertEqual("2", try librarySingle(groups.first!.values).value)

    libraryAssertNil(try librarySingle(groups.first!.values).count)
  }

  @Test("the row summary names up to two picks, then how many more") func test5() throws {
    let state = LibraryFilterState(languages: ["English", "Русский", "Deutsch"])

    libraryAssertNil(
      libraryFacetSelectionSummary(
        panel: LibraryFilterPanel.Author, state: state, libraryTitlesById: [:]))
    libraryAssertEqual(
      "English",
      libraryFacetSelectionSummary(
        panel: LibraryFilterPanel.Language, state: LibraryFilterState(languages: ["English"]),
        libraryTitlesById: [:]))
    libraryAssertEqual(
      "Deutsch, English +1",
      libraryFacetSelectionSummary(
        panel: LibraryFilterPanel.Language, state: state, libraryTitlesById: [:]))
    libraryAssertEqual(
      "Manga",
      libraryFacetSelectionSummary(
        panel: LibraryFilterPanel.Library, state: LibraryFilterState(libraries: ["1"]),
        libraryTitlesById: ["1": "Manga"]))
  }

  @Test("format chips keep every format the source has, with counts") func test6() throws {
    let facets = LibraryFilterFacets(
      formats: [FormatType.EPUB],
      counts: LibraryFilterFacetCounts(formats: [FormatType.EPUB: 12, FormatType.PDF: 0]))

    let options = libraryFilterChipOptions(
      panel: LibraryFilterPanel.Format, state: LibraryFilterState(formats: [FormatType.EPUB]),
      facets: facets)

    libraryAssertEqual(["EPUB", "PDF"], ModelStringSet(options.map(\.label)))
    let epub = try librarySingle(options.filter { $0.label == "EPUB" })
    #expect(epub.selected)
    libraryAssertEqual(12, epub.count)
    libraryAssertEqual(LibraryFilterState(), epub.toggled)
    libraryAssertEqual(0, try librarySingle(options.filter { $0.label == "PDF" }).count)
  }

  @Test("reading status chips are always the three statuses") func test7() throws {
    let options = libraryFilterChipOptions(
      panel: LibraryFilterPanel.ReadingStatus, state: LibraryFilterState(),
      facets: LibraryFilterFacets())

    libraryAssertEqual(LibraryReadingStatus.allCases.map { $0.rawValue }, options.map(\.key))
    libraryAssertNil(options.first!.count)
    #expect(!(options.contains(where: { $0.selected })))
  }

  @Test("facet pages are the long lists only") func test8() throws {
    #expect(!(LibraryFilterPanel.Format.opensAsPage))
    #expect(!(LibraryFilterPanel.ReadingStatus.opensAsPage))
    #expect(LibraryFilterPanel.Author.opensAsPage)
    #expect(LibraryFilterPanel.Library.opensAsPage)
    #expect(
      libraryFilterChipOptions(
        panel: LibraryFilterPanel.Author, state: LibraryFilterState(), facets: authorFacets
      ).isEmpty)
  }

  @Test("labels for the counts") func test9() throws {
    libraryAssertEqual(
      "Showing 14 of 21", libraryFilterShowingLabel(shownCount: 14, totalCount: 21))
    libraryAssertEqual("Showing all 21", libraryFilterShowingLabel(shownCount: 21, totalCount: 21))
    libraryAssertEqual("No books yet", libraryFilterShowingLabel(shownCount: 0, totalCount: 0))
    libraryAssertEqual("Showing 0 of 21", libraryFilterShowingLabel(shownCount: 0, totalCount: 21))
    libraryAssertEqual("Showing 3", libraryFilterShowingLabel(shownCount: 3, totalCount: nil))
    libraryAssertEqual(
      "Showing 96 of 2,094", libraryFilterShowingLabel(shownCount: 96, totalCount: 2094))
    libraryAssertEqual(
      "Showing all 2,094", libraryFilterShowingLabel(shownCount: 2094, totalCount: 2094))
    libraryAssertEqual("Show 1 book", libraryFilterShowButtonLabel(shownCount: 1))
    libraryAssertEqual("Show 14 books", libraryFilterShowButtonLabel(shownCount: 14))
    libraryAssertEqual(
      5,
      libraryFacetValueCount(
        panel: LibraryFilterPanel.Author, state: LibraryFilterState(), facets: authorFacets))
  }

  @Test("the matching count adds up the formats the filter keeps") func test10() throws {

    let counts = LibraryFilterFacetCounts(formats: [FormatType.CBZ: 180, FormatType.EPUB: 124])

    libraryAssertEqual(
      304, libraryFilterMatchingCount(state: LibraryFilterState(genres: ["Drama"]), counts: counts))
    libraryAssertEqual(
      124,
      libraryFilterMatchingCount(
        state: LibraryFilterState(formats: [FormatType.EPUB]), counts: counts))
    libraryAssertNil(
      libraryFilterMatchingCount(state: LibraryFilterState(), counts: LibraryFilterFacetCounts()))
  }
}
