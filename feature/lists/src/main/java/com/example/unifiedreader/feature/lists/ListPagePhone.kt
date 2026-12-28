package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.library.LibraryFoldTail
import com.example.unifiedreader.feature.library.LibraryGridMetrics
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.library.observeLibraryDock
import com.example.unifiedreader.feature.library.rememberLibraryFoldRoom
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun BoxWithConstraintsScope.ListPagePhone(
    grid: LazyGridState,
    list: UserList,
    empty: Boolean,
    hasPlaces: Boolean,
    shown: Int,
    tones: LoopCoverTones?,
    bar: Dp,
    bottom: Dp,
    cellSizeDp: Int,
    onScrolledChanged: (Boolean) -> Unit,
    header: @Composable (Modifier) -> Unit,
    heading: @Composable (Modifier) -> Unit,
    keep: (@Composable (Modifier) -> Unit)?,
    tiles: LazyGridScope.(Modifier) -> Unit,
) {
    val top = if (empty) bar + AppLayout.contentTop else Dp.Hairline
    val sheet = rememberListPageSheet(grid, if (empty) top else bar, empty)
    ReportsScroll(sheet, onScrolledChanged)
    val density = LocalDensity.current
    val last = 1 + maxOf(1, shown) + if (keep == null) 0 else 1
    val room = if (empty) null else with(density) {
        rememberLibraryFoldRoom(grid, list.id, last, (maxHeight - bar).roundToPx(), AppLayout.gridGap.roundToPx())
    }
    val sticky = density.fontScale < LargeText
    val rises = remember(sheet) { Modifier.graphicsLayer { translationY = sheet.lift } }
    val paper = LocalLoopColors.current.background
    ListPageGround(sheet, tones, Modifier.matchParentSize())
    if (hasPlaces) ListEmptyPlaces(sheet, cellSizeDp, Modifier.matchParentSize().padding(listPagePadding(Dp.Hairline, Dp.Hairline)))
    LazyVerticalGrid(
        columns = LibraryGridMetrics(cellSizeDp),
        state = grid,
        modifier = if (empty) Modifier else Modifier.fillMaxSize().padding(top = bar).roundSheetEdge().observeLibraryDock(),
        contentPadding = listPagePadding(top, bottom),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        wholeLine("header") {
            val place = if (empty) Modifier else Modifier.behindSheet(sheet).padding(top = AppLayout.contentTop)
            header(place.padding(bottom = AppLayout.inset))
        }
        if (!empty) {
            val line = rises.background(paper).padding(vertical = AppLayout.headingGap)
            val tools = @Composable { heading(line) }
            if (sticky) stickyHeader(key = "books-heading") { tools() }
            else wholeLine("books-heading", tools)
        }
        if (keep != null) wholeLine("keep-downloaded") { keep(rises) }
        tiles(rises)
        if (room != null) wholeLine("tail") { LibraryFoldTail(room) }
    }
}

@Composable
private fun ReportsScroll(sheet: ListPageSheet, onScrolledChanged: (Boolean) -> Unit) {
    val scrolled by remember(sheet) { derivedStateOf { sheet.scrolled } }
    LaunchedEffect(scrolled, onScrolledChanged) { onScrolledChanged(scrolled) }
    val flight = LocalListFlight.current ?: return
    SideEffect {
        flight.page.hasRow = false
        flight.page.isOverClock = false
        flight.page.hasScrolled = { sheet.scrolled }
    }
}

@Composable
private fun listPagePadding(top: Dp, bottom: Dp): PaddingValues {
    val gutter = appGutter()
    val edges = LocalLibraryEdges.current
    val direction = LocalLayoutDirection.current
    return PaddingValues(
        start = gutter + edges.calculateStartPadding(direction),
        end = gutter + edges.calculateEndPadding(direction),
        top = top,
        bottom = AppLayout.contentBottom + bottom,
    )
}

private const val LargeText = 1.3f
