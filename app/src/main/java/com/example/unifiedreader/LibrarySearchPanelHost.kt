package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.snapshotFlow
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.filterPanel
import com.example.unifiedreader.core.model.filteringBy
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryPanelSearch
import com.example.unifiedreader.feature.library.LibrarySearchCatalog
import com.example.unifiedreader.feature.library.LibrarySearchFindings
import com.example.unifiedreader.feature.library.LibrarySearchPage
import com.example.unifiedreader.feature.library.LibrarySearchPanel
import com.example.unifiedreader.feature.library.LibrarySearchPanelOutcome
import com.example.unifiedreader.feature.library.LibrarySearchRequest
import com.example.unifiedreader.feature.library.LocalLibrarySearchDispatcher
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting

/** Search the whole open source (or series), whatever the library's filters hide. */
internal fun AppUiState.searchWholeSource(query: String, sorting: LibraryTagSorting) = LibrarySearchRequest(
    query = query,
    catalog = orderedGridSearchCatalog ?: LibrarySearchCatalog(sourceItems),
    inSeries = isSeriesBrowseActive,
    sorting = sorting,
    panels = selectedLibraryFilterPanels,
)

/** The page is drawn by the list, but clearing Show all also restores filters while search is closed. */
@Composable
internal fun librarySearchPage(
    controller: LibrarySearchPanelController,
    uiState: AppUiState,
    viewModel: AppViewModel,
    persistFilters: Boolean,
): LibrarySearchPage? {
    if (uiState.topLevel != TopLevelDestination.Library) return null
    val setAside: (LibraryFilterState) -> Unit = { viewModel.onLibraryFiltersChanged(it, persist = false) }
    RestoreFiltersAfterSearch(controller, uiState, libraryScreenKey(uiState), setAside)
    val page: LibrarySearchPage = { issues ->
        LibrarySearchPanelHost(
            controller, uiState, viewModel::coverImageUrlFor, viewModel::onLibrarySearchQueryChanged,
            { viewModel.onLibraryFiltersChanged(it, persist = persistFilters) }, viewModel::onItemSelected,
            setAside, viewModel::ensureCoverCached, issues,
        )
    }
    return page.takeIf { controller.isOpen }
}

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
    issues: @Composable () -> Unit = {},
) {
    val source = uiState.selectedSource
    val screen = libraryScreenKey(uiState)
    if (!controller.isOpen) return
    val searchItems = uiState.orderedGridSearchCatalog?.items ?: uiState.sourceItems
    // In a series the tags don't apply (its filters keep their own facets).
    val tagPool = if (uiState.isSeriesBrowseActive) emptyList() else searchItems
    val query = controller.query
    val found = rememberSearchFindings(uiState, query, source)
    LibrarySearchPanel(
        query = query,
        onQueryChange = { controller.query = it },
        placeholder = "Search ${uiState.selectedLibraryContextTitle ?: source.displayName()}",
        results = if (query.isBlank()) searchItems else found.items,
        resultsAreCurrent = query.isBlank() || found.query == query,
        selectedSource = source,
        inSeries = uiState.isSeriesBrowseActive,
        tagPool = tagPool,
        tagSuggestions = found.suggestions.takeUnless { query.isBlank() }.orEmpty(),
        progressByItemId = uiState.displayProgressByItemId,
        locallyAvailableItemIds = uiState.locallyAvailableRemoteItemIds,
        coverImageUrlProvider = coverImageUrlProvider,
        onCoverVisible = onCoverVisible,
        anchor = controller.openedFrom,
        issues = issues,
        onClosed = { outcome ->
            controller.close()
            when (outcome) {
                LibrarySearchPanelOutcome.Cancel -> Unit
                LibrarySearchPanelOutcome.ShowAll -> if (!uiState.isSmartListPreview) {
                    controller.setAside(screen, uiState.selectedLibraryFilters)
                    onSearchQueryChanged(query)
                    if (!uiState.selectedLibraryFilters.isEmpty) onFiltersSetAside(LibraryFilterState())
                }
                is LibrarySearchPanelOutcome.Open -> onOpenItem(outcome.item)
                is LibrarySearchPanelOutcome.FilterByTag -> {
                    if (outcome.chip.filterPanel in uiState.selectedLibraryFilterPanels) {
                        onFiltersChanged(LibraryFilterState().filteringBy(outcome.chip))
                    }
                    onSearchQueryChanged("")
                }
            }
        },
    )
}

/** Puts back the filters that were set aside for a search, once that search is cleared. */
@Composable
private fun RestoreFiltersAfterSearch(
    controller: LibrarySearchPanelController,
    uiState: AppUiState,
    screen: LibraryScreenKey,
    onFiltersSetAside: (LibraryFilterState) -> Unit,
) {
    val setFiltersAside by rememberUpdatedState(onFiltersSetAside)
    LaunchedEffect(screen, uiState.selectedLibrarySearchQuery, uiState.selectedLibraryFilters, uiState.isSmartListPreview) {
        // The preview masks the query. Only clearing the library's real search should restore its filters.
        if (uiState.isSmartListPreview) return@LaunchedEffect
        controller.filtersToRestore(screen, uiState.selectedLibrarySearchQuery, uiState.selectedLibraryFilters)
            ?.let { setFiltersAside(it) }
    }
}

@Composable
internal fun rememberLibrarySearchPanelController(): LibrarySearchPanelController = remember { LibrarySearchPanelController() }

/** The books and tags [query] finds. The page checks the returned query before showing its rows. */
@Composable
private fun rememberSearchFindings(uiState: AppUiState, query: String, source: SourceType): LibrarySearchFindings {
    val dispatcher = LocalLibrarySearchDispatcher.current
    val sorting = LocalLibraryTagSorting.current.sortingFor(source) ?: LibraryTagSorting()
    val request by rememberUpdatedState(uiState.searchWholeSource(query, sorting))
    return produceState(LibrarySearchFindings("", emptyList(), emptyList()), dispatcher) {
        LibraryPanelSearch(dispatcher).collect(snapshotFlow { request }) { value = it }
    }.value
}
