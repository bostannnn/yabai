package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridLayoutInfo
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.flow.filterNotNull

/*
 * The library's list as the sheet over the books: its heading, the room below a short list, and where a new list opens.
 */

/** The window's row and the heading's. The covers start after them. */
private const val WindowRow = 0
internal const val LibraryFoldListRow = 1

/** Where a list opens over the books: a change of view, order or library neither opens nor closes the header. */
internal class LibraryFoldStart {
    private var shown: LazyGridState? = null
    var startsUp = false

    /** A pile that [spreads] brings the list up under its covers, so it starts where it lies now, not where it was left. */
    fun position(saved: LibraryScrollPosition, spreads: Boolean = false): LibraryScrollPosition {
        val before = shown
        return when {
            !spreads && saved.index >= LibraryFoldListRow -> saved
            before != null -> Snapshot.withoutReadObservation {
                if (before.firstVisibleItemIndex > WindowRow) Up else LibraryScrollPosition(WindowRow, before.firstVisibleItemScrollOffset)
            }
            startsUp -> Up
            else -> saved
        }
    }

    /** Called after each drawn frame with the list on screen. */
    fun record(grid: LazyGridState) {
        shown = grid
    }

    private companion object {
        val Up = LibraryScrollPosition(LibraryFoldListRow, 0)
    }
}

/** The list as it lies over one page: what its heading, its end and its letters have to know. */
@Stable
internal class LibraryFoldSheet(
    /** The heading stays at the top. Not with large text or in a low window: there it would take the covers' room. */
    val sticky: Boolean,
    /** How high the room below a short list has to be; null for a list that needs none. */
    val room: (() -> Int)?,
    val touch: LibraryPileTouch,
    private val density: Density,
) {
    var heading by mutableIntStateOf(0)

    /** So much at the top of the list is not covers. */
    fun pinned(): Int = if (sticky) heading else 0

    fun lettersTop(): Dp = LibraryFoldBar + if (sticky) with(density) { heading.toDp() } else AppLayout.contentTop
}

/** The list of [page], which ends with item [last], in a library [height] high. */
@Composable
internal fun rememberLibraryFoldSheet(
    page: LibraryFoldPage,
    grid: LazyGridState,
    contextKey: String,
    last: Int,
    height: Dp,
    sticky: Boolean,
): LibraryFoldSheet {
    val density = LocalDensity.current
    val touch = remember { LibraryPileTouch() }
    val room = with(density) {
        val view = (height - LibraryFoldBar).roundToPx()
        rememberLibraryFoldRoom(grid, contextKey, last, view, AppLayout.gridGap.roundToPx())
    }
    val stays = sticky && !page.metrics.startsUp && density.fontScale < LargeFoldText
    return remember(stays, room, density) { LibraryFoldSheet(stays, room, touch, density) }
}

/**
 * The grid as a sheet that starts below the bar, lifted from there while the list is alone. So it is higher than the room
 * below the bar and [hangs] out of the window by that, and never ends above the window's foot.
 */
@Composable
internal fun Modifier.libraryListOver(page: LibraryFoldPage?, hangs: Dp): Modifier {
    if (page == null) return this
    val colors = LocalLoopColors.current
    return libraryPushedList {
        padding(top = LibraryFoldBar).hangingBy(hangs).graphicsLayer { translationY = page.lift(this) }.libraryFoldSheet(page.fold, colors.background, colors.hair, LibraryListRadius)
    }
}

/** How far the grid of [page] hangs out of the window. On a way that begins or ends with the header open it is that much more. */
@Composable
internal fun libraryListHangs(page: LibraryFoldPage?): Dp {
    if (page == null) return 0.dp
    val cover = page.sheet.cover
    val onTheWay = !cover.isAway && !cover.isThere && !LocalAppScreenLeaving.current
    return page.rise + if (onTheWay) page.metrics.range else 0.dp
}

private fun Modifier.hangingBy(room: Dp) = layout { measurable, constraints ->
    val height = constraints.maxHeight + room.roundToPx()
    val placeable = measurable.measure(constraints.copy(minHeight = height, maxHeight = height))
    layout(placeable.width, constraints.maxHeight) { placeable.place(0, 0) }
}

/** The bar's name and tools, on a list that covers the bar. They grow as the sheet rises, so the heading below keeps its place. */
@Composable
internal fun LibraryCoveringBar(sheet: LibraryListSheet, modifier: Modifier = Modifier) {
    val cover = sheet.cover
    val tools = LocalHeader.current?.tools ?: return
    if (cover.isAway && !cover.covers) return
    LibrarySheetRow(
        tools,
        modifier.clipToBounds().layout { measurable, constraints ->
            val row = measurable.measure(constraints)
            sheet.row = row.height
            layout(row.width, (row.height * cover.share).roundToInt()) { row.place(0, 0) }
        }.graphicsLayer { alpha = cover.share },
        name = tools.name,
    )
}

/** The heading's row, the same one with and without the books behind the list; on a phone's list alone it has the [grabber] too. */
internal fun LazyGridScope.libraryHeadingItem(
    sheet: LibraryFoldSheet?,
    grabber: Boolean,
    start: Dp,
    end: Dp,
    content: @Composable ColumnScope.() -> Unit,
) {
    val heading: @Composable () -> Unit = {
        Column { if (grabber) LibraryFoldHeading(start, end, onHeight = { sheet?.heading = it }, content = content) else content() }
    }
    if (sheet?.sticky == true) {
        stickyHeader(key = HeadingKey, contentType = LibraryScreenContentTypes.FilterSummary) { heading() }
    } else {
        item(key = HeadingKey, contentType = LibraryScreenContentTypes.FilterSummary, span = { GridItemSpan(maxLineSpan) }) { heading() }
    }
}

/** The number of books in progress, for the button that shows them in the list; null when one lies there or none. While they come the button says so still. */
internal fun libraryInProgress(
    source: SourceType,
    filters: LibraryFilterState,
    viewCounts: Map<LibraryView, Int>,
    onPile: Int,
    pick: (LibraryFilterState) -> Unit,
): LibraryPileCommand? {
    val count = viewCounts[LibraryView.InProgress] ?: onPile
    if (count < 2) return null
    val number = formatCount(count)
    return LibraryPileCommand(LoopIcons.PileN, "$number in progress", number) {
        if (filters.libraryView(source) != LibraryView.InProgress) pick(filters.withView(LibraryView.InProgress, source))
    }
}

/** The list comes up for what was picked and for what has to be shown, and goes back down when that was all it came up for. */
@Composable
internal fun LibraryFoldMoves(
    page: LibraryFoldPage,
    contextKey: String,
    picksChanged: Boolean,
    held: Boolean,
    backToPile: Boolean,
) {
    val fold by rememberUpdatedState(page.fold)
    // A list that was alone from the start goes to the open header after that.
    var cameUp by rememberSaveable { mutableStateOf(page.sheet.cover.covers) }
    val heldBefore = remember { booleanArrayOf(held) }
    // Whether the books lay open before that. The list of a filter has its own place already when it comes.
    val lay = remember { booleanArrayOf(false) }
    LaunchedEffect(held, page.fold) {
        if (!held) snapshotFlow { page.fold.isUp }.collect { up -> lay[0] = !up }
    }
    LaunchedEffect(held) {
        if (held) {
            cameUp = cameUp || lay[0]
        } else if (cameUp) {
            cameUp = false
            // The list that comes now has to be there: where the last one stood says nothing.
            withFrameNanos {}
            if (fold.grid.firstVisibleItemIndex <= LibraryFoldListRow && fold.grid.firstVisibleItemScrollOffset == 0) fold.open()
        }
    }
    LaunchedEffect(contextKey) {
        val cleared = heldBefore[0] && !held
        heldBefore[0] = held
        if (backToPile) fold.open() else if (picksChanged && !cleared) fold.bringUp()
    }
}

/**
 * "All books", Filter and Sort. It stays at the list's top, on the list's own ground, which reaches out over the
 * margins of [start] and [end]; the covers slip under a soft edge.
 */
@Composable
internal fun LibraryFoldHeading(
    start: Dp,
    end: Dp,
    onHeight: (Int) -> Unit,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = LocalLoopColors.current
    val ground = colors.background
    val grab = colors.onBackground.copy(alpha = GrabAlpha)
    val report by rememberUpdatedState(onHeight)
    Column(
        modifier.fillMaxWidth().testTag(LibraryListTopTag)
            .drawBehind {
                val left = -start.toPx()
                val wide = size.width + (start + end).toPx()
                drawRect(ground, Offset(left, 0f), Size(wide, size.height))
                val soft = SoftEdge.toPx()
                drawRect(
                    Brush.verticalGradient(listOf(ground, Color.Transparent), startY = size.height, endY = size.height + soft),
                    Offset(left, size.height), Size(wide, soft),
                )
                val grabber = Size(GrabWidth.toPx(), GrabHeight.toPx())
                drawRoundRect(grab, Offset(left + (wide - grabber.width) / 2, GrabTop.toPx()), grabber, CornerRadius(grabber.height / 2))
            }
            .layout { measurable, constraints ->
                val placeable = measurable.measure(constraints)
                // The buttons are higher to the touch than they look, and the covers lie as near as they look.
                val height = placeable.height - HeadingTuck.roundToPx()
                report(height)
                layout(placeable.width, height) { placeable.place(0, 0) }
            }
            .padding(top = AppLayout.gridGap),
        content = content,
    )
}

/** Below a few books: as much room as the list needs to come all the way up. */
@Composable
fun LibraryFoldTail(room: () -> Int, modifier: Modifier = Modifier) {
    Spacer(
        modifier.layout { measurable, constraints ->
            val height = max(0, room())
            val placeable = measurable.measure(constraints.copy(minHeight = height, maxHeight = height))
            layout(placeable.width, height) { placeable.place(0, 0) }
        },
    )
}

/**
 * How high [LibraryFoldTail] has to be under a list that ends with item [last] in a [view] so high. Before the list
 * has been laid out it is as high as the view, so a list that gets short while it is up stays up.
 */
@Composable
fun rememberLibraryFoldRoom(grid: LazyGridState, contextKey: String, last: Int, view: Int, gap: Int): (() -> Int)? {
    if (last > FewBooks) return null
    val room = remember(grid, contextKey, last, view) { mutableIntStateOf(view) }
    LaunchedEffect(room, gap) {
        snapshotFlow { grid.layoutInfo.roomBelow(last, gap) }.filterNotNull().collect { room.intValue = it }
    }
    return remember(room) { { room.intValue } }
}

/** Null while the end of the list hasn't been laid out and the list isn't up: it could be anywhere. */
private fun LazyGridLayoutInfo.roomBelow(last: Int, gap: Int): Int? {
    val end = visibleItemsInfo.firstOrNull { it.index == last }
    val heading = visibleItemsInfo.firstOrNull { it.index == LibraryFoldListRow }
    val first = visibleItemsInfo.firstOrNull { it.index > LibraryFoldListRow }
    val head = heading?.size?.height ?: 0
    // The heading may be held at the top. The first cover tells where the list itself starts.
    val top = first?.let { it.offset.y - gap - head } ?: heading?.offset?.y
    return when {
        end != null && top != null -> max(0, viewportSize.height - afterContentPadding - gap - (end.offset.y + end.size.height - top))
        // More books than the window holds.
        end == null && top != null && top <= 0 -> 0
        else -> null
    }
}

internal const val LibraryListTopTag = "library-list-top"
private const val HeadingKey = "filter-summary"

/** More than this many covers fill any window, in the largest size too. */
private const val FewBooks = 60

private val SoftEdge = 10.dp
private val HeadingTuck = 10.dp
private val GrabWidth = 36.dp
private val GrabHeight = 4.dp
private val GrabTop = 7.dp
private const val GrabAlpha = 0.2f
