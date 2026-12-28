package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.movableContentOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.ui.components.appOverhang
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.abs

/** A pile beside a grid, in a window with [paneWidth] from [readingPaneWidth]. */
@Composable
fun BoxWithConstraintsScope.LibraryBooksBeside(
    pile: LibraryPile,
    paneWidth: Dp,
    hidden: Boolean,
    onHiddenChange: (Boolean) -> Unit,
    picking: Boolean,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onRead: (ReadableItem) -> Unit,
    onDetails: ((ReadableItem) -> Unit)?,
    grid: LazyGridState,
    cellSizeDp: Int,
    contextKey: String,
    modifier: Modifier = Modifier,
    presence: () -> Float = { 1f },
    coversWindow: () -> Boolean = { true },
    landing: (@Composable (item: ReadableItem, rank: Int, turned: Boolean) -> Modifier)? = null,
    content: @Composable (LibraryBesideFrame) -> Unit,
) {
    val reading = rememberLibraryPiledBooks(pile, onRead) { onDetails?.invoke(it) }
    val host = LibraryPaneHost(hidden, onHiddenChange, modifier, { onDetails != null && !it.isSeriesContainer() }, presence, coversWindow)
    val pane = LibraryPaneContent(
        reading, null, picking, coverImageUrlProvider, onCoverVisible, host,
    )
    CompositionLocalProvider(LocalPileLanding provides landing) {
        // AppSheetHost clips Lists at the navigation rail. Only the Library draws its own sheet across it.
        val places = LibrarySlidePlaces(maxWidth, paneWidth)
        LibraryListBesidePane(places, maxHeight, pane, cover = null, picking, ofSeries = false, joinTools = false) { frame ->
            val rows = rememberLibraryRows(frame, maxWidth, false, cellSizeDp, grid, leading = 1, contextKey)
            content(LibraryBesideFrame(frame, rows, host.paneAction(checkNotNull(frame.slide).position)))
        }
    }
}

/** The grid has one full-width introduction before its covers. The controls follow the window's end edge. */
class LibraryBesideFrame internal constructor(
    private val frame: LibraryListFrame,
    private val rows: LibraryRows,
    private val toggle: ReadingPaneAction,
) {
    val start: Dp get() = rows.start
    val end: Dp get() = rows.end
    val columns: GridCells get() = GridCells.Fixed(rows.presentation.selectedGridSize.columnCount)
    val moving: Boolean get() = frame.slide?.moves == true

    @Composable
    fun card(index: Int): Modifier = Modifier.librarySlideCard(frame.slide, index)

    @Composable
    fun Commands(
        title: @Composable () -> Unit,
        filterAndSort: @Composable () -> Unit,
        menu: @Composable () -> Unit,
        modifier: Modifier = Modifier,
    ) {
        val current by rememberUpdatedState(filterAndSort)
        val filters = remember { movableContentOf { current() } }
        LibraryCommandRows(modifier.commandRow()) {
            LibraryCommandLine(frame, start = title, fill = true) {
                ReadingPaneButton(toggle, LocalLoopColors.current.onBackground)
                if (!frame.stacked) filters()
                menu()
            }
            if (frame.stacked) LibraryCommandLine(frame, start = filters) {}
        }
    }

    /** What is picked among the books, in the place of [Commands]. */
    @Composable
    fun Selection(tools: @Composable () -> Unit, modifier: Modifier = Modifier) {
        Box(modifier.commandRow().height(TabletCommandHeight), Alignment.Center) {
            LibraryCommandLine(frame, start = tools, fill = true) {}
        }
    }
}

/** As far from the sheet's top and the covers as the library's row. */
@Composable
private fun Modifier.commandRow(): Modifier =
    appOverhang(bottom = TabletCommandFoot).padding(horizontal = appGutter()).padding(top = TabletCommandTop)

internal val LocalPileLanding = compositionLocalOf<(@Composable (ReadableItem, Int, Boolean) -> Modifier)?> { null }

/** Only visible neighbours can receive a cover. The opposite cover of an even pile is already transparent. */
@Composable
internal fun Modifier.pileLanding(reading: LibraryPiledBooks, index: Int): Modifier {
    val landing = LocalPileLanding.current ?: return this
    val front = reading.pile.settled
    val count = reading.books.size
    val away = abs(index - front)
    val rank = minOf(away, count - away)
    val visible = rank <= 2 && (count <= 2 || rank * 2 != count)
    return if (visible) then(landing(reading.books[index].item, rank, front != 0)) else this
}
