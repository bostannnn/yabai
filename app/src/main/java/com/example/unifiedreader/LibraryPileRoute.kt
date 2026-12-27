package com.example.unifiedreader

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileBook
import com.example.unifiedreader.feature.library.LibraryReadingOrderCard
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.library.libraryListSlidesUp
import com.example.unifiedreader.feature.library.libraryPileOf
import com.example.unifiedreader.feature.library.librarySeriesPile
import com.example.unifiedreader.feature.library.sortedInCanonicalSeriesIssueOrder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * One of the library's screens, below the status bar and beside a cutout; its colour may go on under both.
 * [content] is told whether the window is a phone's, where the list slides up over the books you are reading, or a
 * tablet's on its side, where they stand beside each other.
 */
@Composable
internal fun LibraryPage(content: @Composable (listSlidesUp: Boolean) -> Unit) {
    BoxWithConstraints(Modifier.fillMaxSize().padding(LocalLibraryEdges.current)) {
        content(libraryListSlidesUp(maxWidth, maxHeight, LocalDensity.current.fontScale))
    }
}

/**
 * The open series, or the books you are reading in the shown library. A library
 * that is empty, not connected or out of reach shows its page without a header.
 */
@Composable
internal fun rememberLibraryPile(
    state: AppUiState,
    order: LibraryReadingOrderCard?,
    readingTimeLeftMillis: (ReadableItem, ItemProgressSummary) -> Long?,
): LibraryPile? {
    if (state.isSeriesBrowseActive) return rememberSeriesPile(state, readingTimeLeftMillis)
    // The library's shelves are put away while it is searched. Its colour stays, so the books do too.
    var kept by remember(state.selectedSource) { mutableStateOf<LibraryPile?>(null) }
    val searching = state.selectedLibrarySearchQuery.isNotBlank()
    val loading = !state.isSelectedSourceHydrated || state.isEmptyCatalogSyncing()
    val nothingThere = state.sourceItems.isEmpty() && (!loading || !state.hasStoredSessionFor(state.selectedSource))
    val pile = when {
        searching -> kept ?: LibraryPile(isLoading = true)
        nothingThere -> null
        else -> pileToShow(rememberPileOf(state, order, loading, readingTimeLeftMillis), state.isEmptyCatalogSyncing(), kept)
    }
    if (pile != null && !searching && !pile.isLoading) kept = pile
    return pile
}

/** Source membership is unfiltered but in server order. Search and the choice of grid order leave this pile alone. */
@Composable
private fun rememberSeriesPile(
    state: AppUiState,
    readingTimeLeftMillis: (ReadableItem, ItemProgressSummary) -> Long?,
): LibraryPile? {
    val loading = !state.isSelectedSourceHydrated
    val issues = state.sourceItems
    if (issues.isEmpty() && !loading) return null
    val progress = state.displayProgressByItemId
    val pages = state.displayPageCountByItemId
    val pile by produceState(LibraryPile(isLoading = true), issues, progress, pages, loading, readingTimeLeftMillis) {
        value = withContext(Dispatchers.Default) {
            librarySeriesPile(issues.sortedInCanonicalSeriesIssueOrder(), progress, loading, pages, readingTimeLeftMillis)
        }
    }
    return pile
}

/**
 * While the books you are reading aren't known, the header stays as it was ([kept]), so that the list below keeps its
 * place. A library on its first sync has nothing in progress yet, and gets the short header at once.
 */
internal fun pileToShow(now: LibraryPile, firstSync: Boolean, kept: LibraryPile?): LibraryPile = when {
    now.books.isNotEmpty() || !now.isLoading -> now
    firstSync -> LibraryPile()
    else -> kept ?: now
}

@Composable
private fun rememberPileOf(
    state: AppUiState,
    order: LibraryReadingOrderCard?,
    loading: Boolean,
    readingTimeLeftMillis: (ReadableItem, ItemProgressSummary) -> Long?,
): LibraryPile {
    val shelves = state.libraryShelvesState
    return remember(shelves, order, loading, state.displayProgressByItemId, state.displayPageCountByItemId, readingTimeLeftMillis) {
        libraryPileOf(shelves.pile, order, isLoading = loading || shelves.isLoading) { entry ->
            val progress = state.displayProgressByItemId[entry.item.id] ?: entry.progress
            LibraryPileBook(
                entry = entry,
                progress = progress,
                pageCount = state.displayPageCountByItemId[entry.item.id],
                timeLeftMillis = progress?.let { readingTimeLeftMillis(entry.item, it) },
            )
        }
    }
}

/** Whether [source] has a server session saved; Local always has its books. */
internal fun AppUiState.hasStoredSessionFor(source: SourceType): Boolean =
    source == SourceType.LOCAL || connection(source).hasStoredSession
