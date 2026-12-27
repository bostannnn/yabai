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
 * whole window, beside the pane or the strip. A list that can slide is as wide as the window, and beside the books the
 * grid's end margin takes in what hangs out of it.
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
    val (open, strip, whole) = remember(width, places, start, end, gridCellSizeDp, fontScale) {
        Triple(rows(places.shown(narrow = false)), rows(places.shown(narrow = true)), rows(places.window))
    }
    val narrow = slide.narrow
    val deal = remember(open, strip, width, narrow) { LibraryDeal(open.columns(width), strip.columns(width), narrow) }
    LibrarySlideRows(slide, deal, grid, leading, contextKey)
    return if (slide.cover.covers) whole else if (narrow) strip else open
}

private fun LibraryRows.columns(width: Dp) =
    librarySlideColumns(presentation.selectedGridSize.columnCount, start, width - start - end, libraryGridHorizontalSpacingDp)
