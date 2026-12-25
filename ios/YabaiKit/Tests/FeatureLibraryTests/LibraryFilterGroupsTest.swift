import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterGroupsTest {
  @Test("the default order heads each group that shows two sections or more") func test1() throws {
    let headings = libraryFilterGroupHeadings(
      sections: defaultVisibleLibraryFilterPanels(SourceType.GRIMMORY))

    libraryAssertEqual([0: "Which books", 5: "What kind", 8: "Who, where, when"], headings)
  }

  @Test("a custom order that splits a group shows no headings") func test2() throws {
    let panels = [
      LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre, LibraryFilterPanel.Format,
    ]

    libraryAssertEqual(ModelOrderedMap<Int, String>(), libraryFilterGroupHeadings(sections: panels))
  }

  @Test("a section with one value to choose stays out unless something is picked in it")
  func test3() throws {
    let facets = LibraryFilterFacets(
      formats: [FormatType.EPUB], libraries: ["1"], languages: ["English", "english"])

    #expect(
      !(LibraryFilterPanel.Format.offersChoice(
        filterState: LibraryFilterState(), filterFacets: facets)))
    #expect(
      !(LibraryFilterPanel.Library.offersChoice(
        filterState: LibraryFilterState(), filterFacets: facets)))
    #expect(
      !(LibraryFilterPanel.Language.offersChoice(
        filterState: LibraryFilterState(), filterFacets: facets)))
    #expect(
      LibraryFilterPanel.Library.offersChoice(
        filterState: LibraryFilterState(libraries: ["1"]), filterFacets: facets))
    #expect(
      LibraryFilterPanel.Genre.offersChoice(filterState: LibraryFilterState(), filterFacets: facets)
    )
  }

  @Test("library chips are named by the library's title") func test4() throws {
    let facets = LibraryFilterFacets(
      libraries: ["1", "2"], counts: LibraryFilterFacetCounts(libraries: ["1": 3, "2": 9]))

    var offered = LibraryFilterOffered()
    let chips = try libraryFilterTopChips(
      panel: LibraryFilterPanel.Library, state: LibraryFilterState(), facets: offered.steady(facets),
      limit: LibraryFilterPanel.Library.topChipLimit,
      libraryTitlesById: ["1": "Books", "2": "Comics"])

    libraryAssertEqual(["Comics", "Books"], chips.map { $0.label })
  }
}
