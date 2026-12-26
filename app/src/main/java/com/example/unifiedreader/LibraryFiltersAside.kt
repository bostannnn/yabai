package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode

/**
 * What the library of [source] showed before its series [seriesKey] was opened from a list. A list (Finished, a
 * collection) promises the whole series, so the filters wait here, never saved, until the reader leaves it.
 */
data class LibraryFiltersAside(
    val source: SourceType,
    val seriesKey: String,
    val filters: LibraryFilterState,
)

/** The library on [series] with every issue, in one step: the grid is computed once, with the filters gone. */
internal fun AppUiState.openedFromList(series: ReadableItem): AppUiState {
    val source = series.sourceType
    val seriesKey = series.remoteId ?: return this
    val home = withFiltersBack()
    return home.copy(
        topLevel = TopLevelDestination.Library,
        selectedSource = source,
        selectedItemId = null,
        activeReader = null,
        selectedReaderOpenMode = ReaderOpenMode.Default,
        selectedReaderItem = null,
        selectedSeriesKeys = mapOf(source to seriesKey),
        libraryFiltersBySource = home.libraryFiltersBySource - source,
        libraryFiltersAside = home.libraryFiltersBySource[source]?.let { LibraryFiltersAside(source, seriesKey, it) },
    )
}

/** Every state passes here: once the series is left, however that happened, its library has its own filters again. */
internal fun AppUiState.withFiltersBackAfterSeries(): AppUiState {
    val aside = libraryFiltersAside ?: return this
    return if (selectedSource == aside.source && selectedSeriesKeys[aside.source] == aside.seriesKey) this else withFiltersBack()
}

/** The filters the library of [source] has by itself, also while a series from a list holds them back. */
internal fun AppUiState.ownLibraryFilters(source: SourceType): LibraryFilterState =
    withFiltersBack().libraryFiltersBySource[source] ?: LibraryFilterState()

/** Filters picked for [source] replace the ones held back. */
internal fun AppUiState.withoutFiltersAside(source: SourceType): AppUiState =
    if (libraryFiltersAside?.source == source) copy(libraryFiltersAside = null) else this

private fun AppUiState.withFiltersBack(): AppUiState = libraryFiltersAside?.let { aside ->
    copy(libraryFiltersBySource = libraryFiltersBySource + (aside.source to aside.filters), libraryFiltersAside = null)
} ?: this
