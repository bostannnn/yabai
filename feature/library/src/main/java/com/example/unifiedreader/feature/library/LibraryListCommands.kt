package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.movableContentOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalLoopIconButtonSize
import com.example.unifiedreader.ui.components.LoopIconButtonSize
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The row over the covers of a wide tablet: what the list shows at its start, and at its end the app's own tools with
 * Filter and Sort. A search under way takes the heading's place, which then names the results in a row of its own; so
 * does the list that books are picked for. Covers with less room than [TabletCommandWidth] give Filter and Sort a row,
 * and what the page of a series offers before them ([lead]).
 */
@Composable
internal fun LibraryListCommands(
    frame: LibraryListFrame,
    tools: TabletLibraryTools,
    showConnectionStatus: Boolean,
    inSeries: Boolean,
    heading: @Composable () -> Unit,
    lead: @Composable () -> Unit = {},
    commands: @Composable () -> Unit,
) {
    val searching = tools.isSearching
    val offers = !searching && !tools.isPicking
    val shownHeading by rememberUpdatedState(heading)
    val shownLead by rememberUpdatedState(lead)
    val shownCommands by rememberUpdatedState(commands)
    // They keep what they hold, an open menu too, when a search or a narrow list gives them the other row.
    val title = remember { movableContentOf { shownHeading() } }
    val offered = remember { movableContentOf { shownLead() } }
    val filterAndSort = remember { movableContentOf { shownCommands() } }
    LibraryCommandRows {
        LibraryCommandLine(
            frame, fill = searching,
            start = {
                val adding = tools.adding
                if (searching) tools.field() else if (adding != null) TabletSelection(adding) else title()
            },
        ) {
            if (offers && !frame.stacked) offered()
            tools.search(showConnectionStatus, frame.slide != null)
            if (!searching && !frame.stacked) filterAndSort()
            tools.actions(inSeries)
        }
        if (searching) {
            LibraryCommandLine(frame, start = title) { filterAndSort() }
        } else if (frame.stacked) {
            LibraryCommandLine(
                frame,
                start = {
                    // Large text gives them a third row before it cuts one of them off.
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                        itemVerticalAlignment = Alignment.CenterVertically,
                    ) {
                        if (offers) offered()
                        filterAndSort()
                    }
                },
            ) {}
        }
    }
}

/** The rows over the covers of a wide tablet, with their buttons in their own size. */
@Composable
internal fun LibraryCommandRows(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    CompositionLocalProvider(LocalLoopIconButtonSize provides LoopIconButtonSize.Command) {
        Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap), content = content)
    }
}

/**
 * False while the page is put together. Its row comes a frame after its covers, and gives them more room: they go
 * straight to their places then, instead of sliding up behind a book that closes.
 */
@Composable
internal fun rememberLibrarySettled(hasRow: Boolean): State<Boolean> {
    val settled = remember(hasRow) { mutableStateOf(false) }
    LaunchedEffect(settled) {
        repeat(FramesToSettle) { withFrameNanos {} }
        settled.value = true
    }
    return settled
}

private const val FramesToSettle = 3

/** The covers go under the row, which has the list's round corner. */
@Composable
internal fun Modifier.libraryCommandGround(frame: LibraryListFrame): Modifier = background(
    LocalLoopColors.current.background,
    if (frame.slide == null && LocalAppBackLayer.current == null) RectangleShape else RoundedCornerShape(topStart = LibraryListRadius),
)

/**
 * [start] goes with the list. [end] stays at the window's edge while the list slides, and what it leaves of the room
 * is what [start] gets; with [fill], all of it.
 */
@Composable
internal fun LibraryCommandLine(
    frame: LibraryListFrame,
    start: @Composable () -> Unit,
    fill: Boolean = false,
    end: @Composable () -> Unit,
) {
    Layout(
        content = {
            Box { start() }
            Row(
                Modifier.librarySlideStays(frame.slide),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.CenterVertically,
            ) { end() }
        },
    ) { (startOf, endOf), constraints ->
        val room = if (frame.slide == null) constraints.maxWidth else frame.commandRoom.roundToPx().coerceAtMost(constraints.maxWidth)
        val loose = constraints.copy(minWidth = 0, minHeight = 0)
        val last = endOf.measure(loose.copy(maxWidth = room))
        val gap = if (last.width > 0) AppLayout.headingGap.roundToPx() else 0
        val left = (room - last.width - gap).coerceAtLeast(0)
        val first = startOf.measure(loose.copy(minWidth = if (fill) left else 0, maxWidth = left))
        val height = maxOf(first.height, last.height)
        layout(constraints.maxWidth, height) {
            first.placeRelative(0, (height - first.height) / 2)
            last.placeRelative(constraints.maxWidth - last.width, (height - last.height) / 2)
        }
    }
}

/** How the library's list lies in its window: beside the books you are reading ([slide]) or alone. */
internal class LibraryListFrame(
    val slide: LibrarySlide?,
    /** The app's search, downloads and more, when the list's own row holds them. */
    val tools: TabletLibraryTools?,
    /** The width of the window without the pane and the strip. */
    val window: Dp,
    /** Filter and Sort have a row of their own. */
    val stacked: Boolean,
    /** How wide that row is now. */
    val commandRoom: Dp,
)

/** From the list's upper edge to the covers, before the row has been measured. */
internal val LibraryListFrame.commandHeight: Dp
    get() = TabletCommandTop + TabletCommandHeight - TabletCommandFoot + if (stacked) TabletCommandHeight + AppLayout.headingGap else 0.dp
