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
        updateState { state -> state.copy(libraryFiltersAside = null).withLibraryBrowseState(initialState) }
    }

    /** Filters picked on the open page, or the library's own of [ofLibrary]: a list's library mode sets those and puts them back. */
    fun onLibraryFiltersChanged(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        filters: LibraryFilterState,
        ofLibrary: SourceType? = null,
        // Null for a list's library mode, which doesn't keep its picks: the library's own come back after it.
        saveIn: CoroutineScope?,
    ) {
        val sourceType = ofLibrary ?: currentState.selectedSource
        // What is picked on a series' page stays with that visit (see LibraryFiltersAside).
        val inSeries = ofLibrary == null && currentState.isSeriesBrowseActive
        updateLibraryBrowseState(
            updateState = if (inSeries) updateState else updateState.ofLibraries(ofLibrary, preview = saveIn == null),
        ) { state ->
            libraryBrowseStateCoordinator.updateFilters(
                currentState = state,
                selectedSource = sourceType,
                filters = filters,
            )
        }
        if (inSeries) return
        saveIn?.launch {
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
        if (currentState.isSmartListPreview) return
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
    ) = onLibraryFiltersChanged(currentState, updateState, LibraryFilterState(), saveIn = scope)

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
            currentState = currentState.withFiltersBack().toLibraryBrowseState(),
            selectedSource = sourceType,
            panels = panels,
        )
        updateLibraryBrowseState(
            updateState = updateState.ofLibraries(),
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

/** Changes the libraries' own filters: what an open series had picked for itself goes. */
private fun AppUiStateUpdater.ofLibraries(listSource: SourceType? = null, preview: Boolean = false): AppUiStateUpdater = { transform ->
    invoke { state ->
        val changed = transform(state.withFiltersBack())
        // Only entering or leaving a smart list supplies an explicit source. Ordinary filter taps keep the mode.
        if (listSource == null) changed else changed.copy(smartListPreviewSource = listSource.takeIf { preview })
    }
}
