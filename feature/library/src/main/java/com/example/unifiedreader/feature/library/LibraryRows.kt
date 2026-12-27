package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.components.appGutter

/** How the grid lays its rows out: its margins and its columns. */
@Immutable
internal data class LibraryRows(val start: Dp, val end: Dp, val presentation: LibraryGridPresentation)

/**
 * The rows of a list [width] wide in [frame]. Loop keeps the covers as near as possible to the size they have in the
 * whole window, at every width. A list that can slide is as wide as the window, and the grid's end margin takes in what
 * hangs out of it.
 */
@Composable
internal fun rememberLibraryRows(
    frame: LibraryListFrame,
    width: Dp,
    railBesideGrid: Boolean,
    gridCellSizeDp: Int,
    grid: LazyGridState,
    leading: Int,
    contextKey: String,
): LibraryRows {
    val gutter = appGutter()
    val fontScale = LocalDensity.current.fontScale
    val slide = frame.slide
    val start = gutter
    val end = if (railBesideGrid) libraryGridNavigationEndPaddingDp else gutter
    val rows = { shown: Dp ->
        val presentation = libraryGridPresentation(shown, start, end, gridCellSizeDp, frame.window)
            .forTextScale(fontScale, shown - start - end)
        LibraryRows(start, end + (width - shown), presentation)
    }
    if (slide == null) return remember(width, frame.window, start, end, gridCellSizeDp, fontScale) { rows(width) }
    val places = slide.places
    val all = remember(width, places, start, end, gridCellSizeDp, fontScale) {
        LibraryWidth.entries.associateWith { rows(places.shown(it)) }
    }
    val columns = remember(all, width) { all.mapValues { it.value.columns(width) } }
    LibrarySlideRows(slide, columns, grid, leading, contextKey)
    return all.getValue(slide.laid)
}

private fun LibraryRows.columns(width: Dp) =
    librarySlideColumns(presentation.selectedGridSize.columnCount, start, width - start - end, libraryGridHorizontalSpacingDp)
