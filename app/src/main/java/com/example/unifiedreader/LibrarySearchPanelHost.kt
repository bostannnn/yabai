package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.filterPanel
import com.example.unifiedreader.core.model.filteringBy
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibrarySearchPanel
import com.example.unifiedreader.feature.library.LibrarySearchPanelOutcome
import com.example.unifiedreader.feature.library.buildVisibleLibraryItems
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * The library's search panel, open or not. It opens out of where the bar's field was then, and keeps
 * its own words: the library behind it stays as it is until Show all.
 */
@Stable
internal class LibrarySearchPanelController {
    var isOpen by mutableStateOf(false)
        private set
    var query by mutableStateOf("")

    /** Where the bar's field is now; [openedFrom] is where it was when the panel opened. */
    var anchor by mutableStateOf<Rect?>(null)
    var openedFrom by mutableStateOf<Rect?>(null)
        private set

    private val setAside = mutableMapOf<LibraryScreenKey, LibraryFilterState>()

    fun open(currentQuery: String) {
        query = currentQuery
        openedFrom = anchor
        isOpen = true
    }

    fun close() {
        isOpen = false
    }

    /** Show all turned [filters] off, so the grid shows every match. */
    fun setAside(screen: LibraryScreenKey, filters: LibraryFilterState) {
        if (!filters.isEmpty) setAside[screen] = filters
    }

    /** The filters to put back now that [screen] shows [query] with [filters], or null. A series that was left keeps none. */
    fun filtersToRestore(screen: LibraryScreenKey, query: String, filters: LibraryFilterState): LibraryFilterState? {
        setAside.keys.retainAll { it.seriesKey == null || it == screen }
        val kept = setAside[screen] ?: return null
        return when {
            // Other filters were picked since: those are the ones wanted now.
            !filters.isEmpty && filters != kept -> null.also { setAside.remove(screen) }
            filters.isEmpty && query.isBlank() -> kept.also { setAside.remove(screen) }
            else -> null
        }
    }
}

/** What the panel shows: the books [query] finds. Older words' books stay up until the new ones are found. */
internal data class LibrarySearchFindings(val query: String, val items: List<ReadableItem>)

/** Every book of the open source (or series) that [query] names, whatever the library's filters hide. */
internal fun AppUiState.searchWholeSource(query: String): List<ReadableItem> = buildVisibleLibraryItems(
    sourceItems = sourceItems,
    filterState = LibraryFilterState(),
    searchQuery = query,
    sortMode = selectedLibrarySortMode,
    sortReversed = selectedLibrarySortReversed,
    forceSeriesIssueOrder = isSeriesBrowseActive,
)

/**
 * Draws the open panel over the library and acts on how it was left. Cancel and a picked book leave the
 * library as it was, as Spotlight leaves nothing behind. Show all takes the search to All books, with the
 * filters set aside until that search is cleared; a tag becomes a filter in its place.
 */
@Composable
internal fun LibrarySearchPanelHost(
    controller: LibrarySearchPanelController,
    uiState: AppUiState,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onSearchQueryChanged: (String) -> Unit,
    onFiltersChanged: (LibraryFilterState) -> Unit,
    onOpenItem: (ReadableItem) -> Unit,
    // Filters set aside for a search and put back after it are not a new choice to remember.
    onFiltersSetAside: (LibraryFilterState) -> Unit = onFiltersChanged,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
) {
    val source = uiState.selectedSource
    val setFiltersAside by rememberUpdatedState(onFiltersSetAside)
    val screen = libraryScreenKey(uiState)
    LaunchedEffect(screen, uiState.selectedLibrarySearchQuery, uiState.selectedLibraryFilters) {
        controller.filtersToRestore(screen, uiState.selectedLibrarySearchQuery, uiState.selectedLibraryFilters)
            ?.let { setFiltersAside(it) }
    }
    if (!controller.isOpen) return
    // In a series the tags don't apply (its filters keep their own facets).
    val tagPool = if (uiState.isSeriesBrowseActive) emptyList() else uiState.sourceItems
    val query = controller.query
    val found by produceState(LibrarySearchFindings("", emptyList()), query, uiState.sourceItems, uiState.isSeriesBrowseActive) {
        if (query.isNotBlank()) {
            value = LibrarySearchFindings(query, withContext(Dispatchers.Default) { uiState.searchWholeSource(query) })
        }
    }
    LibrarySearchPanel(
        query = query,
        onQueryChange = { controller.query = it },
        placeholder = "Search ${uiState.selectedLibraryContextTitle ?: source.displayName()}",
        results = if (query.isBlank()) uiState.sourceItems else found.items,
        resultsAreCurrent = query.isBlank() || found.query == query,
        selectedSource = source,
        inSeries = uiState.isSeriesBrowseActive,
        tagPool = tagPool,
        filterPanels = uiState.selectedLibraryFilterPanels,
        progressByItemId = uiState.displayProgressByItemId,
        locallyAvailableItemIds = uiState.locallyAvailableRemoteItemIds,
        coverImageUrlProvider = coverImageUrlProvider,
        onCoverVisible = onCoverVisible,
        anchor = controller.openedFrom,
        onClosed = { outcome ->
            controller.close()
            when (outcome) {
                LibrarySearchPanelOutcome.Cancel -> Unit
                LibrarySearchPanelOutcome.ShowAll -> {
                    controller.setAside(screen, uiState.selectedLibraryFilters)
                    onSearchQueryChanged(controller.query)
                    if (!uiState.selectedLibraryFilters.isEmpty) onFiltersSetAside(LibraryFilterState())
                }
                is LibrarySearchPanelOutcome.Open -> onOpenItem(outcome.item)
                is LibrarySearchPanelOutcome.FilterByTag -> {
                    if (outcome.chip.filterPanel in uiState.selectedLibraryFilterPanels) {
                        onFiltersChanged(uiState.selectedLibraryFilters.filteringBy(outcome.chip))
                    }
                    onSearchQueryChanged("")
                }
            }
        },
    )
}

@Composable
internal fun rememberLibrarySearchPanelController(): LibrarySearchPanelController = remember { LibrarySearchPanelController() }
