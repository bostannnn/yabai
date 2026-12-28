package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.movableContentOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.appOverhang
import com.example.unifiedreader.ui.components.appGutter
import kotlin.math.abs

/** The sheet of a list opened from Lists. It uses the same two widths as a series. */
@Composable
fun LazyGridState.LibraryBooksBeside(
    paneWidth: Dp,
    picking: Boolean,
    cellSizeDp: Int,
    contextKey: String,
    modifier: Modifier = Modifier,
    content: @Composable (LibraryBesideFrame) -> Unit,
) {
    val position = rememberOwnPosition(contextKey)
    val cover = remember { LibrarySheetCover(covers = true) }
    BoxWithConstraints(modifier.fillMaxSize()) {
        val places = librarySlidePlaces(maxWidth, paneWidth)
        val slide = rememberLibrarySlide(places, position, cover)
        LendListSlide(slide)
        LibraryListBesidePane(places, maxHeight, pane = null, slide, picking, joinTools = false) { frame ->
            val rows = rememberLibraryRows(frame, maxWidth, false, cellSizeDp, this@LibraryBooksBeside, leading = 1, contextKey)
            content(LibraryBesideFrame(frame, rows))
        }
    }
}

/** The grid has one full-width introduction before its covers. The controls follow the window's end edge. */
class LibraryBesideFrame internal constructor(
    private val frame: LibraryListFrame,
    private val rows: LibraryRows,
) {
    val start: Dp get() = rows.start
    val end: Dp get() = rows.end
    val columns: GridCells get() = GridCells.Fixed(rows.presentation.selectedGridSize.columnCount)
    val moving: Boolean get() = frame.slide?.moves == true
    val showRail: (() -> Unit)? get() = frame.slide?.position?.backFromFull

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
