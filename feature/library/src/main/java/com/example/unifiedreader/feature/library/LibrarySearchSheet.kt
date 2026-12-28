package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridItemScope
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appGutter

/** The app supplies search and its outcomes. The sheet supplies its space and the series' grid before typing. */
typealias LibrarySearchPage = @Composable (issues: @Composable () -> Unit) -> Unit

val LocalLibrarySearchPage = compositionLocalOf<LibrarySearchPage?> { null }

/** A series and a sliding list already have their paper. On a phone use the very sheet following the fold. */
@Composable
internal fun LibrarySearchSheet(
    search: LibrarySearchPage,
    page: LibraryFoldPage?,
    frame: LibraryListFrame,
    rows: LibraryRows,
    series: LibrarySeriesPage?,
    card: @Composable LazyGridItemScope.(ReadableItem, Int) -> Unit,
) {
    val gutter = appGutter()
    val edge = if (frame.slide == null) 0.dp else rows.end - gutter
    val paper = if (page == null) Modifier else Modifier.librarySheetAlone(page.sheet)
    val top = if (frame.slide != null) AppLayout.contentTop else AppLayout.gridGap
    Box(
        Modifier.fillMaxSize().then(paper).padding(top = top, end = edge)
            .consumeWindowInsets(LocalLibraryEdges.current),
    ) {
        search {
            if (series != null) {
                LazyVerticalGrid(
                    columns = GridCells.Fixed(rows.presentation.selectedGridSize.columnCount),
                    contentPadding = PaddingValues(
                        start = gutter, end = gutter, top = AppLayout.gridGap, bottom = AppLayout.contentBottom,
                    ),
                    verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
                    horizontalArrangement = Arrangement.spacedBy(libraryGridHorizontalSpacingDp),
                ) {
                    itemsIndexed(series.grid, key = { _, item -> item.id }) { index, item -> card(item, index) }
                }
            }
        }
    }
}
