package com.example.unifiedreader.feature.lists

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.feature.library.LibraryBesideFrame
import com.example.unifiedreader.feature.library.LibraryBooksBeside
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** As large as the name of a series in the library. */
internal const val WideNameSize = 26

@Composable
internal fun ListPageWide(
    grid: LazyGridState,
    width: Dp,
    cellSizeDp: Int,
    list: UserList,
    narrowing: ListNarrowing,
    library: ListPageLibrary,
    picking: Boolean,
    onOpenBook: (UserListBook) -> Unit,
    onBack: () -> Unit,
    row: ListPageRow,
    commands: @Composable () -> Unit,
    introduction: @Composable () -> Unit,
    tiles: LazyGridScope.(LibraryBesideFrame) -> Unit,
) {
    val books = narrowing.books
    val pile by rememberListPile(list.name, books, library.facts)
    val hidden = rememberSaveable(list.id) { mutableStateOf(false) }
    val strip = hidden.value
    val flight = LocalListFlight.current
    val places = remember(flight) { ListPanePlaces() }
    SideEffect {
        flight?.page?.pane = places
        flight?.page?.hasScrolled = { false }
        places.strip = strip
    }
    val edges = LocalLibraryEdges.current
    val direction = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    BoxWithConstraints(Modifier.fillMaxSize().padding(edges)) {
        // The folder travels across the page, even though the sheet also spans the rail.
        val pageWidth = constraints.maxWidth
        LibraryBooksBeside(
            pile, width, strip, { hidden.value = it }, picking, library.coverUrl, library.onVisible,
            onRead = { item -> books.firstOrNull { it.item?.id == item.id }?.let(onOpenBook) },
            onDetails = library.onDetails, grid = grid, cellSizeDp = cellSizeDp, contextKey = list.id,
            modifier = Modifier.onPlaced { places.sheet = it }.graphicsLayer {
                val slide = if (flight?.plan != null) sheetBelow(flight.progress) else 0f
                translationX = direction * slide * pageWidth
            },
            coversWindow = { flight?.isFlying != true || flight.isUnderClock },
            presence = { if (flight?.plan != null) 1f - sheetBelow(flight.progress) else 1f },
            landing = { item, rank, turned -> places.cover(item, rank, turned, flight) },
        ) { frame ->
            val showRail = frame.showRail
            SideEffect { flight?.page?.isOverClock = showRail != null }
            val canGoBack = !picking && !narrowing.isOpen && flight?.isFlying != true && !LocalAppScreenLeaving.current
            BackHandler(enabled = showRail != null && canGoBack) { showRail?.invoke() }
            Column(Modifier.fillMaxSize()) {
                if (picking) frame.Selection(row.selection)
                else frame.Commands(title = { WideName(list.name, onBack, showRail) }, commands, row.menu)
                WideGrid(frame, grid, introduction, tiles)
            }
        }
    }
}

@Composable
private fun WideGrid(
    frame: LibraryBesideFrame,
    grid: LazyGridState,
    introduction: @Composable () -> Unit,
    tiles: LazyGridScope.(LibraryBesideFrame) -> Unit,
) {
    LazyVerticalGrid(
        columns = frame.columns, state = grid, modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = frame.start, end = frame.end, bottom = AppLayout.contentBottom),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        wholeLine("introduction") {
            Column(Modifier.belowTheRow(), verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) { introduction() }
        }
        tiles(frame)
    }
}

/** As far below the row of commands as the covers are where nothing is said before them. */
private fun Modifier.belowTheRow(): Modifier = layout { measurable, constraints ->
    val lines = measurable.measure(constraints)
    val above = if (lines.height > 0) AppLayout.gridGap.roundToPx() else 0
    layout(lines.width, lines.height + above) { lines.placeRelative(0, above) }
}

@Composable
private fun WideName(name: String, onBack: () -> Unit, showRail: (() -> Unit)?) {
    val colors = LocalLoopColors.current
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        LoopIconButton(LoopIcons.Left, if (showRail == null) "Back to lists" else "Show the navigation", showRail ?: onBack)
        Text(
            name, Modifier.weight(1f, fill = false).semantics { heading() },
            color = colors.onBackground, style = AppListFolderDefaults.nameStyle(WideNameSize),
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}
