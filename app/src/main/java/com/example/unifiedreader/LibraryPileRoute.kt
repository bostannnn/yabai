package com.example.unifiedreader

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileComputer
import com.example.unifiedreader.feature.library.LibraryPileInput
import com.example.unifiedreader.feature.library.LibraryReadingOrderCard
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.library.libraryListSlidesUp
import com.example.unifiedreader.feature.library.libraryPickingBar
import com.example.unifiedreader.feature.library.libraryPileOf
import com.example.unifiedreader.feature.library.pileScope

/**
 * One of the library's screens, below the status bar and beside a cutout; its colour may go on under both.
 * [content] is told whether the window is a phone's, where the list slides up over the books you are reading, or a
 * tablet's on its side, where they stand beside each other. The bar for picked books doesn't change that.
 */
@Composable
internal fun LibraryPage(content: @Composable (listSlidesUp: Boolean) -> Unit) {
    BoxWithConstraints(Modifier.fillMaxSize().padding(LocalLibraryEdges.current)) {
        content(libraryListSlidesUp(maxWidth, maxHeight + libraryPickingBar(), LocalDensity.current.fontScale))
    }
}

/**
 * The books you are reading in the shown library. A series has none, only its issues; and a library
 * that is empty, not connected or out of reach shows its page without a header.
 */
@Composable
internal fun rememberLibraryPile(
    state: AppUiState,
    order: LibraryReadingOrderCard?,
    computer: LibraryPileComputer,
): LibraryPile? {
    if (state.isSeriesBrowseActive) return null
    // The library's shelves are put away while it is searched. Its colour stays, so the books do too.
    var kept by remember(state.selectedSource) { mutableStateOf<LibraryPile?>(null) }
    val searching = state.selectedLibrarySearchQuery.isNotBlank()
    val loading = !state.isSelectedSourceHydrated || state.isEmptyCatalogSyncing()
    val nothingThere = state.sourceItems.isEmpty() && (!loading || !state.hasStoredSessionFor(state.selectedSource))
    val pile = when {
        searching -> kept ?: LibraryPile(isLoading = true)
        nothingThere -> null
        else -> pileToShow(rememberPileOf(state, order, loading, computer), state.isEmptyCatalogSyncing(), kept)
    }
    if (pile != null && !searching && !pile.isLoading) kept = pile
    return pile
}

/**
 * While the books you are reading aren't known, the header stays as it was ([kept]), so that the list below keeps its
 * place. A library on its first sync has nothing in progress yet, and gets the short header at once.
 */
internal fun pileToShow(now: LibraryPile, firstSync: Boolean, kept: LibraryPile?): LibraryPile = when {
    now.books.isNotEmpty() || !now.isLoading -> now
    firstSync -> LibraryPile(scope = now.scope)
    else -> kept?.takeIf { it.scope == now.scope } ?: now
}

@Composable
private fun rememberPileOf(
    state: AppUiState,
    order: LibraryReadingOrderCard?,
    loading: Boolean,
    computer: LibraryPileComputer,
): LibraryPile {
    val shelves = state.libraryShelvesState
    val journal = state.journalSnapshot
    val entries = shelves.pile
    val progress = state.displayProgressByItemId
    val pages = state.displayPageCountByItemId
    val busy = loading || shelves.isLoading
    val scope = state.selectedLibraryFilters.pileScope(state.selectedSource)
    if (entries.isEmpty() && order == null) return LibraryPile(isLoading = busy, scope = scope)
    return key(state.selectedSource, scope) {
        // Keep the last complete pile during refresh. Reserve the right header on a first visit.
        val initial = remember {
            if (scope == null && entries.size <= 1) libraryPileOf(entries, order, isLoading = busy)
            else LibraryPile(isLoading = true, scope = scope)
        }
        val pile by produceState(
            initial, IdentityBox(entries), order, IdentityBox(journal.sessions), IdentityBox(journal.events),
            IdentityBox(progress), IdentityBox(pages),
        ) {
            val start = LibraryPerfLog.startNanos()
            val ordered = computer.compute(LibraryPileInput(entries, order, scope), journal, progress, pages)
            AppCatalogPerf.of(state.items)?.line("pileOrderMs=${LibraryPerfLog.elapsed(start)} pile=${ordered.books.size}")
            value = ordered
        }
        if (busy) pile.copy(isLoading = true) else pile
    }
}

/** Whether [source] has a server session saved; Local always has its books. */
internal fun AppUiState.hasStoredSessionFor(source: SourceType): Boolean =
    source == SourceType.LOCAL || connection(source).hasStoredSession
