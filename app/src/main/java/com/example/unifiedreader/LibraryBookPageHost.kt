package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import com.example.unifiedreader.core.model.filterPanel
import com.example.unifiedreader.core.model.filteringBy
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.facetMetadata
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryBookPage
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryWindowBadges

internal fun AppUiState.bookPageProgress(itemId: String?, window: LibraryWindowBadges): Map<String, ItemProgressSummary> {
    if (itemId == null || libraryHasAllBadges || itemId in displayProgressByItemId) return displayProgressByItemId
    val summary = window.displayProgressByItemId[itemId]
        ?: setAsideByItemId[itemId]?.takeUnless { itemId in window.readingStatusByItemId }
            ?.let { ItemProgressSummary("", 0f, setAside = it) }
    return if (summary == null) displayProgressByItemId else displayProgressByItemId + (itemId to summary)
}

/**
 * The book page over the library for [itemId], opened by the "•••" under a cover or the reading
 * card's Details. It follows the item as the library updates and closes if the item goes away.
 * [onBack] returns to the book whose page this one was opened from, when there is one.
 */
@Composable
internal fun LibraryBookPageHost(
    uiState: AppUiState,
    itemId: String,
    actionContext: LibraryItemActionContext,
    onItemSelected: (ReadableItem) -> Unit,
    onShowItem: (ReadableItem) -> Unit,
    onBack: (() -> Unit)?,
    onDeleteImportedItem: (ReadableItem) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    // Where a series is a filter and not a screen: the library with that series, and nothing that hides a part of it.
    onShowWholeSeries: (LibraryFilterState) -> Unit = onFilterStateChanged,
    pagedBook: ReadableItem? = null,
    onDismiss: () -> Unit,
) {
    val item = remember(itemId, uiState.items, uiState.sourceItems, uiState.libraryShelvesState, pagedBook) {
        uiState.sourceItems.firstOrNull { it.id == itemId }
            ?: uiState.items.firstOrNull { it.id == itemId }
            ?: uiState.libraryShelvesState.allItems().firstOrNull { it.id == itemId }
            ?: pagedBook?.takeIf { it.id == itemId }
    }
    if (item == null) {
        LaunchedEffect(itemId) { onDismiss() }
        return
    }
    // The books of its source: the issues and books, and on Kavita the series too.
    val pool = remember(item.sourceType, uiState.items, uiState.sourceItems) {
        (uiState.sourceItems + uiState.items)
            .filter { other -> other.sourceType == item.sourceType }
            .distinctBy(ReadableItem::id)
    }
    val filters = uiState.selectedLibraryFilters
    val panels = uiState.selectedLibraryFilterPanels
    val seriesContainer = remember(item, uiState.sourceItems) {
        val containerId = item.seriesGroupKey()?.let { key -> seriesContainerId(item.sourceType, key) }
        containerId?.let { id -> uiState.sourceItems.firstOrNull { it.id == id } }
    }
    LibraryBookPage(
        item = item,
        relatedPool = pool,
        actionContext = actionContext.copy(bookFilterPanels = panels),
        onOpen = onItemSelected,
        onShowBook = onShowItem,
        onBack = onBack,
        onDeleteImported = onDeleteImportedItem,
        onDismiss = onDismiss,
        // A tag filters the library by it and the page makes way; one Filters doesn't show stays put.
        onFilterByTag = { chip ->
            if (chip.filterPanel in panels) {
                onFilterStateChanged(filters.filteringBy(chip))
                onDismiss()
            }
        },
        // On Kavita the series is a screen of its own; elsewhere it is a filter.
        onSeeAllInSeries = when {
            seriesContainer != null -> { _: ReadableItem -> onItemSelected(seriesContainer) }
            LibraryFilterPanel.Series in panels && !uiState.isSeriesBrowseActive -> { book: ReadableItem ->
                book.facetMetadata().series.firstOrNull()?.let { series ->
                    onShowWholeSeries(LibraryFilterState(series = setOf(series)))
                }
            }
            else -> null
        },
    )
}
