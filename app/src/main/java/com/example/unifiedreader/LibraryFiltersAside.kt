package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode

/**
 * What the library of [source] showed before its series [seriesKey] was opened. The library's view, filters and search
 * choose which series are there, never which issues an open one shows, so they wait here until the reader leaves it.
 * What is picked or searched on the series' own page belongs to that visit: it is never saved and goes with it.
 */
data class LibraryFiltersAside(
    val source: SourceType,
    val seriesKey: String,
    val filters: LibraryFilterState,
    val searchQuery: String,
)

/** The library on [series] in one step, so the grid is computed once. */
internal fun AppUiState.openedFromList(series: ReadableItem): AppUiState {
    val seriesKey = series.remoteId ?: return this
    return copy(
        topLevel = TopLevelDestination.Library,
        selectedSource = series.sourceType,
        selectedItemId = null,
        activeReader = null,
        selectedReaderOpenMode = ReaderOpenMode.Default,
        selectedReaderItem = null,
        selectedSeriesKeys = mapOf(series.sourceType to seriesKey),
    )
}

/**
 * Every state passes here, however a series was opened or left (a tap, a list, Back, another server, a restart):
 * an open one has its library's filters and search set aside, and one that was left has given them back.
 */
internal fun AppUiState.withSeriesFiltersApart(): AppUiState {
    val openKey = selectedSeriesKeys[selectedSource]?.takeIf { isSeriesBrowseActive }
    val asideKey = libraryFiltersAside?.takeIf { it.source == selectedSource }?.seriesKey
    return when {
        openKey == null -> withFiltersBack()
        openKey == asideKey -> this
        else -> withFiltersBack().withFiltersAside(openKey)
    }
}

private fun AppUiState.withFiltersAside(seriesKey: String): AppUiState = copy(
    libraryFiltersBySource = libraryFiltersBySource - selectedSource,
    librarySearchQueriesBySource = librarySearchQueriesBySource - selectedSource,
    libraryFiltersAside = LibraryFiltersAside(selectedSource, seriesKey, selectedLibraryFilters, selectedLibrarySearchQuery),
)

/** The filters the library of [source] has by itself, also while an open series holds them back. */
internal fun AppUiState.ownLibraryFilters(source: SourceType): LibraryFilterState =
    withFiltersBack().libraryFiltersBySource[source] ?: LibraryFilterState()

/** The libraries as they are without the visit to an open series. */
internal fun AppUiState.withFiltersBack(): AppUiState {
    val aside = libraryFiltersAside ?: return this
    val filters = libraryFiltersBySource - aside.source
    val searches = librarySearchQueriesBySource - aside.source
    return copy(
        libraryFiltersBySource = if (aside.filters.isEmpty) filters else filters + (aside.source to aside.filters),
        librarySearchQueriesBySource = if (aside.searchQuery.isEmpty()) searches else searches + (aside.source to aside.searchQuery),
        libraryFiltersAside = null,
    )
}
