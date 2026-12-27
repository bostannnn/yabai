import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterSheetModelTest {
  private let coded = LibraryFilterFacets(
    languages: ["en", "ja", "English", "eng"],
    counts: .init(languages: ["en": 4, "ja": 2, "english": 3, "eng": 1]))

  @Test func namedPicksUseTheSameSpellingRuleOnEveryPanel() throws {
    for panel in [LibraryFilterPanel.Author, .Series, .Publisher, .Genre, .Tag, .Language, .SetIn, .When, .Mood] {
      let picked = LibraryFilterState().toggling(panel: panel, value: "FANTASY")
      #expect(picked.toggling(panel: panel, value: "Fantasy").isEmpty)
    }
    let ids = LibraryFilterState(libraries: ["X"]).toggling(panel: .Library, value: "x")
    #expect(ids.libraries.count == 2)
    let state = LibraryFilterState(genres: ["FANTASY", "fantasy"])
    let facets = LibraryFilterFacets(genres: ["Fantasy", "Mystery"])
    let top = try libraryFilterTopChips(panel: .Genre, state: state, facets: facets, limit: 0)
    #expect(top.count == 1 && top.first?.selected == true && top.first?.toggled.isEmpty == true)
    let match = try libraryFilterFindGroups(query: "fant", panels: [.Genre], state: state,
      facets: facets, libraryTitlesById: [:])
    #expect(match.first?.matches.first?.selected == true)
    let groups = libraryFacetPageGroups(panel: .Genre, state: state, facets: facets, libraryTitlesById: [:])
    #expect(groups.first?.title == SelectedGroupTitle && groups.first?.values.first?.selected == true)
    let places = try libraryFilterPlaceRows(state: .init(places: ["united states", "BOSTON"]),
      facets: .init(places: ["United States", "Boston"]), limit: 0)
    #expect(places.map(\.selected) == [true, true])
    #expect(places.map(\.city) == [false, true])
  }

  @Test func languagesReadAsNamesAndOneNameIsOneChoice() {
    var languages = LibraryFilterLanguages(coded, .init())
    #expect(languages.facets.languages == ["English", "Japanese"])
    #expect(languages.facets.counts.countOf(.Language, "English") == 8)
    let restored = languages.restore(.init(languages: ["English"]))
    #expect(restored.languages == ["en", "English", "eng"])
  }

  @Test @MainActor func anotherPickKeepsSavedLanguageCodes() {
    var saved = LibraryFilterState(languages: ["en"])
    let sheet = LibraryFilterSheetState(panels: [.Language, .Format], filters: saved, facets: coded,
                                        shownCount: 4, onFilterStateChanged: { saved = $0 })
    #expect(sheet.filters.languages == ["English"])
    sheet.apply(sheet.filters.copy { $0.formats = [.EPUB] })
    #expect(saved.languages == ["en"] && saved.formats == [.EPUB])
    sheet.apply(.init())
    #expect(saved == .init())
  }

  @Test func appliedLanguageChipRemovesAllCodes() {
    let chips = appliedLibraryFilters(state: .init(languages: ["en", "English", "ja"]),
                                      panels: [.Language], libraryTitlesById: [:])
    #expect(chips.map(\.label) == ["English", "Japanese"])
    #expect(chips.first?.without.languages == ["ja"])
  }

  @Test func aPickChangesTheCountsAndNotTheOrder() throws {
    var offered = LibraryFilterOffered()
    _ = offered.steady(.init(languages: ["en", "eng", "ja", "ru"]))
    func languages(_ counts: ModelStringMap<Int>) throws -> [LibraryFilterChipOption] {
      let raw = LibraryFilterFacets(languages: counts.keys.sorted(by: textLess), counts: .init(languages: counts))
      let named = LibraryFilterLanguages(offered.steady(raw), .init())
      return try libraryFilterTopChips(panel: .Language, state: named.state, facets: named.facets, limit: 6)
    }
    let first = try languages(["ja": 5, "ru": 1, "en": 4, "eng": 3])
    #expect(first.map(\.label) == ["English", "Japanese", "Russian"])
    #expect(first.map(\.count) == [7, 5, 1])
    let next = try languages(["ja": 5, "ru": 1, "fr": 9])
    #expect(next.map(\.label) == ["English", "Japanese", "Russian", "French"])
    #expect(next.map(\.count) == [0, 5, 1, 9])
  }

  @Test func shortSectionsRankOnceAndAppendNewValues() throws {
    var offered = LibraryFilterOffered()
    var raw = LibraryFilterFacets(libraries: ["A", "B"], genres: ["A", "B"],
                                  languages: ["ja", "en", "eng"], moods: ["A", "B"])
    _ = offered.steady(raw)
    raw.counts = .init(libraries: ["b": 3], genres: ["b": 3], languages: ["ja": 5, "en": 3, "eng": 3], moods: ["b": 3])
    let first = LibraryFilterLanguages(offered.steady(raw), .init()).facets
    #expect(first.languages == ["English", "Japanese"])
    #expect(first.libraries == ["B", "A"] && first.moods == ["B", "A"])
    raw.languages = ["ja", "fr"]
    raw.libraries = ["A", "C"]
    raw.moods = ["A", "C"]
    raw.counts = .init(libraries: ["a": 8, "c": 9], genres: ["a": 8], languages: ["ja": 8, "fr": 9], moods: ["a": 8, "c": 9])
    let next = LibraryFilterLanguages(offered.steady(raw), .init()).facets
    for panel in [LibraryFilterPanel.Library, .Language, .Mood, .Genre] {
      let chips = try libraryFilterTopChips(panel: panel, state: .init(), facets: next, limit: 3)
      let expected = panel == .Language ? ["English", "Japanese", "French"] : panel == .Genre ? ["A", "B"] : ["B", "A", "C"]
      #expect(chips.map(\.label) == expected)
      #expect(chips.first?.count == (panel == .Genre ? 8 : 0))
    }
  }

  @Test func previouslyOfferedValuesStayWithZeroCounts() {
    var offered = LibraryFilterOffered()
    _ = offered.steady(.init(formats: [.EPUB, .PDF], libraries: ["Home"], genres: ["Mystery"],
                             languages: ["ja"], moods: ["Quiet"]))
    let narrowed = offered.steady(.init(formats: [.EPUB], counts: .init(formats: [.EPUB: 5])))
    let options = libraryFilterChipOptions(panel: .Format, state: .init(formats: [.EPUB]), facets: narrowed)
    #expect(options.map(\.label) == ["PDF", "EPUB"])
    #expect(options.map(\.available) == [false, true])
    #expect(narrowed.genres.isEmpty && narrowed.libraries == ["Home"])
    #expect(narrowed.languages == ["ja"] && narrowed.moods == ["Quiet"])
  }

  @Test @MainActor func aSectionOnceShownKeepsItsPlace() {
    let panels: [LibraryFilterPanel] = [.Genre, .Language, .Author]
    let sheet = LibraryFilterSheetState(panels: panels, facets: .init(authors: ["A"], genres: ["Mystery"]), shownCount: 1)
    #expect(sheet.sections == [.Genre, .Author])
    sheet.update(panels: panels, filters: .init(), facets: .init(authors: ["A"]),
                 libraryTitlesById: [:], shownCount: 1, totalCount: nil)
    #expect(sheet.sections == [.Genre, .Author])
    #expect(sheet.withChoice == [.Author])
  }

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
