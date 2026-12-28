package com.example.unifiedreader.feature.lists

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.library.LibraryBesideFrame
import com.example.unifiedreader.feature.library.LibraryBooksBeside
import com.example.unifiedreader.feature.library.LendLibraryGround
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.library.libraryClockIsWhite
import com.example.unifiedreader.feature.library.readingPaneWidth
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal fun listPaneWidth(width: Dp, height: Dp, scale: Float, empty: Boolean): Dp? =
    if (empty) null else readingPaneWidth(width, height, scale)

/** As large as the name of a series in the library. */
internal const val WideNameSize = 26

@Composable
internal fun ListPageWide(
    grid: LazyGridState,
    width: Dp,
    cellSizeDp: Int,
    list: UserList,
    narrowing: ListNarrowing,
    tones: LoopCoverTones,
    picking: Boolean,
    onBack: () -> Unit,
    row: ListPageRow,
    commands: @Composable () -> Unit,
    introduction: @Composable () -> Unit,
    tiles: LazyGridScope.(LibraryBesideFrame) -> Unit,
) {
    val flight = LocalListFlight.current
    LendLibraryGround({ tones }) { flight?.isFlying != true || flight.isUnderClock }
    grid.LibraryBooksBeside(width, picking, cellSizeDp, list.id, Modifier.padding(LocalLibraryEdges.current)) { frame ->
        val showRail = frame.showRail
        val whiteClock = libraryClockIsWhite(onColour = true)
        SideEffect { flight?.page?.reportWidePage(whiteClock) { grid.firstVisibleItemIndex > 0 } }
        val canGoBack = !picking && !narrowing.isOpen && flight?.isFlying != true && !LocalAppScreenLeaving.current
        BackHandler(enabled = showRail != null && canGoBack) { showRail?.invoke() }
        Column(Modifier.fillMaxSize()) {
            if (picking) frame.Selection(row.selection)
            else frame.Commands(title = { WideName(list.name, onBack, showRail) }, commands, row.menu)
            WideGrid(frame, grid, introduction, tiles)
        }
    }
}

/** The clock follows the live mix of paper and cover colour, even before Back can restore the rail. */
internal fun ListPagePlaces.reportWidePage(whiteClock: Boolean, scrolled: () -> Boolean) {
    hasRow = true
    hasScrolled = scrolled
    isOverClock = !whiteClock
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
