import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterGroupsTest {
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
      limit: OpenValueLimit,
      libraryTitlesById: ["1": "Books", "2": "Comics"])

    libraryAssertEqual(["Comics", "Books"], chips.map { $0.label })
  }
}
