import FeatureLibrary

extension AppUiState {
  public func toLibraryBrowseState() -> LibraryBrowseState {
    LibraryBrowseState(
      filtersBySource: libraryFiltersBySource, searchQueriesBySource: librarySearchQueriesBySource,
      sortsBySource: librarySortsBySource, sortReversedBySource: librarySortReversedBySource,
      filterPanelsBySource: libraryFilterPanelsBySource,
      gridCellSizeDp: libraryGridCellSizeDp,
      fadeReadItems: libraryFadeReadItems, seriesUnreadFirst: librarySeriesUnreadFirst,
      coverAsPrinted: libraryCoverAsPrinted)
  }
  public func withLibraryBrowseState(_ browse: LibraryBrowseState) -> Self {
    var state = self
    state.libraryFiltersBySource = browse.filtersBySource
    state.librarySearchQueriesBySource = browse.searchQueriesBySource
    state.librarySortsBySource = browse.sortsBySource
    state.librarySortReversedBySource = browse.sortReversedBySource
    state.libraryFilterPanelsBySource = browse.filterPanelsBySource
    state.libraryGridCellSizeDp = browse.gridCellSizeDp
    state.libraryFadeReadItems = browse.fadeReadItems
    state.librarySeriesUnreadFirst = browse.seriesUnreadFirst
    state.libraryCoverAsPrinted = browse.coverAsPrinted
    return state
  }
}
