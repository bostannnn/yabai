package com.example.unifiedreader.feature.library

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.snapshots.Snapshot
import com.example.unifiedreader.core.model.LibraryFilterState

/** The window's row and the heading's. The covers start after them. */
private const val WindowRow = 0
internal const val LibraryFoldListRow = 1

/** Where a list opens over the books: a change of view, order or library neither opens nor closes the header. */
internal class LibraryFoldStart {
    private var shown: LazyGridState? = null
    var startsUp = false

    /** A pile that [spreads] brings the list up under its covers, so it starts where it lies now, not where it was left. */
    fun position(saved: LibraryScrollPosition, spreads: Boolean = false): LibraryScrollPosition {
        val before = shown
        return when {
            !spreads && saved.index >= LibraryFoldListRow -> saved
            before != null -> Snapshot.withoutReadObservation {
                if (before.firstVisibleItemIndex > WindowRow) Up else LibraryScrollPosition(WindowRow, before.firstVisibleItemScrollOffset)
            }
            startsUp -> Up
            else -> saved
        }
    }

    /** Called after each drawn frame with the list on screen. */
    fun record(grid: LazyGridState) {
        shown = grid
    }

    private companion object {
        val Up = LibraryScrollPosition(LibraryFoldListRow, 0)
    }
}

internal data class LibraryGridStart(
    val grid: LazyGridState,
    val position: LibraryScrollPosition,
    val picksChanged: Boolean,
)

/** Only a handle return or its Undo supplies an explicit [arrival] ahead of ordinary scroll memory. */
@Composable
@OptIn(ExperimentalFoundationApi::class)
internal fun rememberLibraryGridStart(
    browseContextKey: String,
    gridStateKey: Any,
    filterState: LibraryFilterState,
    initialScrollPosition: LibraryScrollPosition,
    arrival: LibraryScrollPosition?,
    leadingContentItemCount: Int,
    folded: Boolean,
    alone: Boolean,
    spreads: Boolean,
): LibraryGridStart {
    val contextPicks = remember { LibraryContextPicks() }
    val readingHeader = LocalHeader.current
    val picksChanged = remember(browseContextKey) { contextPicks.changedFor(browseContextKey, filterState) }
    val foldStart = remember { LibraryFoldStart() }
    foldStart.startsUp = libraryStartsWithListUp() || alone
    val startPosition = remember(browseContextKey, initialScrollPosition, leadingContentItemCount) {
        if (arrival != null) return@remember arrival
        if (folded) foldStart.position(initialScrollPosition, spreads) else libraryStartScrollPosition(
            saved = initialScrollPosition,
            picksChanged = picksChanged,
            // The joined toolbar holds the heading, and nothing stands above the covers under it.
            resultsRowIndex = if (readingHeader.holdsLibraryHeading()) 0 else leadingContentItemCount - 1,
        )
    }
    val gridState = remember(gridStateKey) {
        LazyGridState(
            firstVisibleItemIndex = startPosition.index,
            firstVisibleItemScrollOffset = startPosition.offset,
            prefetchStrategy = LibraryGridScrollPrefetchStrategy,
        )
    }
    SideEffect {
        contextPicks.record(browseContextKey, filterState)
        foldStart.record(gridState)
    }
    return LibraryGridStart(gridState, startPosition, picksChanged)
}
