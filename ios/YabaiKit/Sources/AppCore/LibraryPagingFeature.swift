import CoreModel

public enum LibraryPagingFeature {
  public static func isPageable(_ state: AppUiState) -> Bool {
    guard !state.selectedLibrarySortReversed, state.selectedSource.profile.libraryGridPagesFromDatabase, !state.isSeriesBrowseActive,
      nonblank(state.selectedLibrarySearchQuery) == nil
    else { return false }
    let filters = state.selectedLibraryFilters
    switch state.selectedLibrarySortMode {
    case .LAST_READ, .DATE_ADDED:
      return filters.readingStatuses.isEmpty && filters.fileLocations.isEmpty
        && filters.pages == nil
        && filters.places.isEmpty && filters.times.isEmpty && filters.moods.isEmpty
    case .TITLE, .AUTHOR, .SERIES: return filters.isEmpty
    case .ISSUE_COUNT, .PAGES: return false
    }
  }
}
