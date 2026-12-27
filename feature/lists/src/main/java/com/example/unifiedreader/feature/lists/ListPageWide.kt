package com.example.unifiedreader.feature.lists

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
import androidx.compose.material3.Icon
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
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.library.LibraryBesideFrame
import com.example.unifiedreader.feature.library.LibraryBooksBeside
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal val WideNameStyle = ListPageNameStyle.copy(fontSize = 24.sp, letterSpacing = (-0.8).sp)

@Composable
internal fun ListPageWide(
    grid: LazyGridState,
    width: Dp,
    cellSizeDp: Int,
    list: UserList,
    narrowing: ListNarrowing,
    library: ListPageLibrary,
    picking: Boolean,
    bar: Dp,
    onOpenBook: (UserListBook) -> Unit,
    onBack: () -> Unit,
    menu: @Composable () -> Unit,
    select: @Composable () -> Unit,
    chips: @Composable () -> Unit,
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
        places.folder = books.take(AppListFolderDefaults.Covers).map { it.item?.id ?: it.entry.itemId }
    }
    val edges = LocalLibraryEdges.current
    val direction = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    BoxWithConstraints(Modifier.fillMaxSize().padding(edges)) {
        LibraryBooksBeside(
            pile, width, strip, { hidden.value = it }, picking, library.coverUrl, library.onVisible,
            onRead = { item -> books.firstOrNull { it.item?.id == item.id }?.let(onOpenBook) },
            onDetails = library.onDetails, grid = grid, cellSizeDp = cellSizeDp, contextKey = list.id,
            modifier = Modifier.graphicsLayer {
                val slide = if (flight?.plan != null) sheetBelow(flight.progress) else 0f
                translationX = direction * slide * size.width
            },
            presence = { if (flight?.plan != null) 1f - sheetBelow(flight.progress) else 1f },
            landing = { item, rank, turned -> places.cover(item, rank, turned, flight) },
        ) { frame ->
            Column(Modifier.fillMaxSize()) {
                if (!picking) {
                    frame.Commands(title = { WideName(list.name, narrowing, onBack, flight) }, select, chips, menu)
                }
                val top = if (picking) (bar - edges.calculateTopPadding()).coerceAtLeast(Dp.Hairline) else Dp.Hairline
                WideGrid(frame, grid, top, introduction, tiles)
            }
        }
    }
}

@Composable
private fun WideGrid(
    frame: LibraryBesideFrame,
    grid: LazyGridState,
    top: Dp,
    introduction: @Composable () -> Unit,
    tiles: LazyGridScope.(LibraryBesideFrame) -> Unit,
) {
    LazyVerticalGrid(
        columns = frame.columns, state = grid, modifier = Modifier.fillMaxSize().padding(top = top),
        contentPadding = PaddingValues(start = frame.start, end = frame.end, bottom = AppLayout.contentBottom),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        wholeLine("introduction") {
            Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) { introduction() }
        }
        tiles(frame)
    }
}

@Composable
private fun WideName(name: String, narrowing: ListNarrowing, onBack: () -> Unit, flight: ListFlight?) {
    val colors = LocalLoopColors.current
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppIconButton(onClick = onBack) { Icon(AppIcons.ArrowBack, "Back to lists", tint = colors.onBackground) }
        Text(
            name, Modifier.weight(1f, fill = false).semantics { heading() }.onPlaced { flight?.page?.name = it }
                .graphicsLayer { alpha = if (flight?.hidesName == true) 0f else 1f },
            color = colors.onBackground, style = WideNameStyle, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        val shown = appCount(narrowing.shown.size)
        val count = if (narrowing.narrows) "$shown of ${appCount(narrowing.books.size)}" else shown
        Text(count, color = colors.muted, maxLines = 1)
    }
}
