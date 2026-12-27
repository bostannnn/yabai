package com.example.unifiedreader

import com.example.unifiedreader.feature.library.LibraryBrowseState

internal fun AppUiState.toLibraryBrowseState(): LibraryBrowseState = LibraryBrowseState(
    filtersBySource = libraryFiltersBySource,
    searchQueriesBySource = librarySearchQueriesBySource,
    sortsBySource = librarySortsBySource,
    reversedSorts = libraryReversedSorts,
    filterPanelsBySource = libraryFilterPanelsBySource,
    gridCellSizeDp = libraryGridCellSizeDp,
    fadeReadItems = libraryFadeReadItems,
    seriesUnreadFirst = librarySeriesUnreadFirst,
    coverAsPrinted = libraryCoverAsPrinted,
)

internal fun AppUiState.withLibraryBrowseState(
    browseState: LibraryBrowseState,
): AppUiState = copy(
    libraryFiltersBySource = browseState.filtersBySource,
    librarySearchQueriesBySource = browseState.searchQueriesBySource,
    librarySortsBySource = browseState.sortsBySource,
    libraryReversedSorts = browseState.reversedSorts,
    libraryFilterPanelsBySource = browseState.filterPanelsBySource,
    libraryGridCellSizeDp = browseState.gridCellSizeDp,
    libraryFadeReadItems = browseState.fadeReadItems,
    librarySeriesUnreadFirst = browseState.seriesUnreadFirst,
    libraryCoverAsPrinted = browseState.coverAsPrinted,
)
