import AppCore
import CoreModel
import Testing

struct LibraryPagingFeatureTest {
  private func state(_ filters: LibraryFilterState, _ sort: LibrarySortMode = .LAST_READ)
    -> AppUiState
  {
    AppUiState(
      selectedSource: .KAVITA, libraryFiltersBySource: [.KAVITA: filters],
      librarySortsBySource: [.KAVITA: sort])
  }
  @Test(arguments: LibrarySortMode.allCases)
  func reversedNeverPages(_ mode: LibrarySortMode) {
    var ui = state(.init(), mode)
    ui.librarySortReversedBySource[.KAVITA] = true
    #expect(!LibraryPagingFeature.isPageable(ui))
    #expect(!ui.toLibraryDerivedStateInput().pagedGridActive)
  }

  @Test("content filters page from SQL") func contentFiltersPageFromSQL() {
    #expect(LibraryPagingFeature.isPageable(state(.init(formats: [.CBZ]))))
  }
  @Test("runtime filters keep the in-memory grid") func runtimeFiltersKeepTheInMemoryGrid() {
    #expect(!LibraryPagingFeature.isPageable(state(.init(readingStatuses: [.FINISHED]))))
    #expect(!LibraryPagingFeature.isPageable(state(.init(pages: .init(min: 150)))))
  }
  @Test("the pages sort keeps the in-memory grid") func thePagesSortKeepsTheInMemoryGrid() {
    #expect(!LibraryPagingFeature.isPageable(state(.init(), .PAGES)))
  }
}
