package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryBrowseState
import com.example.unifiedreader.feature.library.LibrarySeriesOrder
import com.example.unifiedreader.feature.library.LibraryBrowseStateCoordinator
import com.example.unifiedreader.feature.library.sanitizeLibraryGridCellSizeDp
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

class AppLibraryBrowseController @Inject constructor(
    private val libraryBrowseStateCoordinator: LibraryBrowseStateCoordinator,
) {
    fun restoreState(
        updateState: AppUiStateUpdater,
    ) {
        val initialState = libraryBrowseStateCoordinator.restoreState()
        updateState { state -> state.withLibraryBrowseState(initialState) }
    }

    fun onLibraryFiltersChanged(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        filters: LibraryFilterState,
        // A list's library mode puts a source's own filters back after leaving it.
        sourceType: SourceType = currentState.selectedSource,
        // A list's library mode doesn't keep its picks: the library's own come back after it.
        persist: Boolean = true,
    ) {
        updateLibraryBrowseState(
            updateState = { transform -> updateState { state -> transform(state).withoutFiltersAside(sourceType) } },
        ) { state ->
            libraryBrowseStateCoordinator.updateFilters(
                currentState = state,
                selectedSource = sourceType,
                filters = filters,
            )
        }
        if (!persist) return
        scope.launch {
            libraryBrowseStateCoordinator.persistFilters(
                sourceType = sourceType,
                filters = filters,
            )
        }
    }

    fun onLibrarySearchQueryChanged(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        query: String,
    ) {
        val sourceType = currentState.selectedSource
        updateLibraryBrowseState(
            updateState = updateState,
        ) { state ->
            libraryBrowseStateCoordinator.updateSearchQuery(
                currentState = state,
                selectedSource = sourceType,
                query = query,
            )
        }
    }

    fun clearLibraryFilters(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        val sourceType = currentState.selectedSource
        updateLibraryBrowseState(
            updateState = updateState,
        ) { state ->
            libraryBrowseStateCoordinator.clearFilters(
                currentState = state,
                selectedSource = sourceType,
            )
        }
        scope.launch {
            libraryBrowseStateCoordinator.persistFilters(
                sourceType = sourceType,
                filters = LibraryFilterState(),
            )
        }
    }

    /** Another sort starts in its own order; the current one picked again turns round. */
    fun onLibrarySortModeChanged(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        sortMode: LibrarySortMode,
    ) {
        val sourceType = currentState.selectedSource
        if (currentState.isSeriesBrowseActive) {
            // Series share the sort action and its scroll reset, but never change the source's sort.
            val unreadFirst = sortMode == LibrarySeriesOrder.UnreadFirst.mode
            if (unreadFirst == currentState.librarySeriesUnreadFirst) return
            updateLibraryBrowseState(updateState) { libraryBrowseStateCoordinator.updateSeriesUnreadFirst(it, unreadFirst) }
            scope.launch { libraryBrowseStateCoordinator.persistSeriesUnreadFirst(unreadFirst) }
            return
        }
        val reversed = sortMode == currentState.selectedLibrarySortMode && !currentState.selectedLibrarySortReversed
        updateLibraryBrowseState(
            updateState = updateState,
        ) { state ->
            libraryBrowseStateCoordinator.updateSortMode(
                currentState = state,
                selectedSource = sourceType,
                sortMode = sortMode,
                reversed = reversed,
            )
        }
        scope.launch {
            libraryBrowseStateCoordinator.persistSortMode(
                sourceType = sourceType,
                sortMode = sortMode,
                reversed = reversed,
            )
        }
    }

    fun onLibraryFilterPanelsChanged(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        sourceType: SourceType,
        panels: List<LibraryFilterPanel>,
    ) {
        val nextBrowseState = libraryBrowseStateCoordinator.updateFilterPanels(
            currentState = currentState.toLibraryBrowseState(),
            selectedSource = sourceType,
            panels = panels,
        )
        updateLibraryBrowseState(
            updateState = updateState,
        ) {
            nextBrowseState
        }
        scope.launch {
            libraryBrowseStateCoordinator.persistFilters(
                sourceType = sourceType,
                filters = nextBrowseState.filtersBySource[sourceType] ?: LibraryFilterState(),
            )
            libraryBrowseStateCoordinator.persistFilterPanels(
                sourceType = sourceType,
                panels = panels,
            )
        }
    }

    fun onLibraryGridCellSizeChanged(
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        gridCellSizeDp: Int,
    ) {
        val sanitizedGridCellSizeDp = sanitizeLibraryGridCellSizeDp(gridCellSizeDp)
        updateLibraryBrowseState(
            updateState = updateState,
        ) { state ->
            libraryBrowseStateCoordinator.updateGridCellSizeDp(
                currentState = state,
                gridCellSizeDp = sanitizedGridCellSizeDp,
            )
        }
        scope.launch {
            libraryBrowseStateCoordinator.persistGridCellSizeDp(sanitizedGridCellSizeDp)
        }
    }

    fun onLibraryFadeReadItemsChanged(
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        fadeReadItems: Boolean,
    ) {
        updateLibraryBrowseState(
            updateState = updateState,
        ) { state ->
            libraryBrowseStateCoordinator.updateFadeReadItems(
                currentState = state,
                fadeReadItems = fadeReadItems,
            )
        }
        scope.launch {
            libraryBrowseStateCoordinator.persistFadeReadItems(fadeReadItems)
        }
    }

    fun onLibraryCoverAsPrintedChanged(
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        coverAsPrinted: Boolean,
    ) {
        updateLibraryBrowseState(
            updateState = updateState,
        ) { state ->
            libraryBrowseStateCoordinator.updateCoverAsPrinted(
                currentState = state,
                coverAsPrinted = coverAsPrinted,
            )
        }
        scope.launch {
            libraryBrowseStateCoordinator.persistCoverAsPrinted(coverAsPrinted)
        }
    }

    private inline fun updateLibraryBrowseState(
        updateState: AppUiStateUpdater,
        crossinline transform: (LibraryBrowseState) -> LibraryBrowseState,
    ) {
        updateState {
            it.withLibraryBrowseState(
                transform(it.toLibraryBrowseState()),
            )
        }
    }
}
