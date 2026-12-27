package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppRailRoom
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.theme.AppMotion

private const val PaneFontLimit = 1.3f
// Leave four Large columns at 1280 dp after the rail, gutters and grid gaps.
// The width bounds still protect narrow panes and keep wide screens adaptive.
private const val PaneShare = 0.336f

fun readingPaneWidth(width: Dp, height: Dp, fontScale: Float): Dp? {
    if (width < AppWindowWidth.ExpandedMinDp.dp || width <= height || fontScale > PaneFontLimit) return null
    return (width * PaneShare).coerceIn(350.dp, 420.dp)
}

/**
 * The library's list and what stands beside it: the books you are reading ([pane]) or nothing. On a wide tablet it is a
 * sheet that goes between its widths; its [cover] takes it over the books. The page [ofSeries] always has the whole row
 * for itself, and more to hold. Whether there is a side for the books at all, [beside], is decided once for the whole
 * page ([libraryListSlidesUp]). While books are [picking] the list keeps its width.
 */
@Composable
internal fun ParallelLibraryBody(
    pane: LibraryPaneContent?,
    cover: LibrarySheetCover?,
    beside: Boolean,
    picking: Boolean,
    joinTools: Boolean,
    ofSeries: Boolean,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        // The bar for picked books takes room from the list; the books beside it stay where they are.
        val height = maxHeight + libraryPickingBar()
        val room = if (beside) readingPaneWidth(maxWidth, height, LocalDensity.current.fontScale) else null
        val before = if (LocalAppBackLayer.current != null) LocalAppRailRoom.current else 0.dp
        if (room != null && (pane != null || before > 0.dp)) {
            val bars = WindowInsets.appSystemBars.asPaddingValues().calculateStartPadding(LocalLayoutDirection.current)
            val inset = bars.coerceAtMost(before)
            LibraryListBesidePane(
                LibrarySlidePlaces(maxWidth, room, rail = before - inset, inset = inset), height,
                pane, cover, picking, ofSeries, joinTools, content,
            )
        } else {
            LibraryListAlone(maxWidth, joinTools && (room != null || ofSeries), ofSeries, content)
        }
    }
}

/** What the bar for picked books takes of the library's height, besides the system's own bar. */
@Composable
fun libraryPickingBar(): Dp {
    val system = WindowInsets.appSystemBars.asPaddingValues().calculateBottomPadding()
    return (LocalLibraryEdges.current.calculateBottomPadding() - system).coerceAtLeast(0.dp)
}

@Composable
private fun LibraryListAlone(
    window: Dp,
    joinTools: Boolean,
    ofSeries: Boolean,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    val room = window - appGutter() * 2
    val tools = joinedTabletTools(joinTools, room, always = ofSeries)
    val stacked = ofSeries && room < SeriesCommandWidth * LocalDensity.current.fontScale.coerceAtLeast(1f)
    BoxWithConstraints(Modifier.fillMaxSize()) {
        content(LibraryListFrame(slide = null, tools, window, stacked, commandRoom = room))
    }
}

/** The books on their colour, and the list as a sheet that slides over them, and over the rail. */
@Composable
internal fun LibraryListBesidePane(
    places: LibrarySlidePlaces,
    height: Dp,
    pane: LibraryPaneContent?,
    cover: LibrarySheetCover?,
    picking: Boolean,
    ofSeries: Boolean,
    joinTools: Boolean,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    val host = pane?.host
    val over = cover ?: remember { LibrarySheetCover(covers = pane == null) }
    val slide = if (host == null) rememberLibrarySlide(places, libraryPosition(), over)
        else rememberLibrarySlide(places, rememberOwnPosition(host.hidden), over, HostWidths)
    val position = slide.position
    val change: (LibraryWidth) -> Unit = { it.chosenOn(position, host, bare = over.covers) }
    LendSheetEdge { slide.sheetCorner(this) }
    if (host == null) {
        if (!over.covers) BindPaneButton(position)
        LendListSlide(slide)
        LendListSheet(slide.sheet)
    }
    val fontScale = LocalDensity.current.fontScale
    val margins = appGutter() * 2
    val tools = joinedPaneTools(joinTools)
    // Not while books are picked, nor while the sheet is on its way over the books.
    val held = !picking && !(over.covers && !over.isThere)
    val grip = animateFloatAsState(if (held) 1f else 0f, AppMotion.effects(), label = "grip")
    Box(
        Modifier.fillMaxSize().startingAtRail(places.rail)
            .librarySlideDrag(slide, enabled = held, onLetGo = change),
    ) {
        if (pane != null) {
            val metrics = remember(places, height, fontScale, pane.reading.content) {
                libraryPaneMetrics(places.pane, height, fontScale, pane.reading.content)
            }
            Box(Modifier.fillMaxSize().padding(start = places.rail)) { LibraryPane(slide, metrics, pane) }
        }
        Box(Modifier.fillMaxSize().librarySlidWith(slide).then(host?.sheet ?: Modifier).libraryListSheet(slide, grip = { grip.value })) {
            BoxWithConstraints(Modifier.fillMaxSize()) {
                // Decided beside the open pane and kept in the other places, so the covers don't change height on the way.
                val narrowest = places.shown(if (pane == null) LibraryWidth.Rail else LibraryWidth.Pane) - margins
                val need = if (ofSeries) SeriesCommandWidth else TabletCommandWidth
                content(
                    LibraryListFrame(
                        slide, tools, places.window, stacked = narrowest < need * fontScale.coerceAtLeast(1f),
                        commandRoom = places.shown(slide.laid) - margins,
                    ),
                )
            }
            if (held) LibraryListHandle(slide, change)
        }
    }
}

private fun LibraryWidth.chosenOn(position: LibraryListPosition, host: LibraryPaneHost?, bare: Boolean) = when {
    host != null -> host.onHiddenChange(this == LibraryWidth.Strip)
    bare && this != LibraryWidth.Full -> position.showRail()
    else -> position.choose(this)
}

private val HostWidths = listOf(LibraryWidth.Strip, LibraryWidth.Pane)

@Composable
private fun libraryPosition(): LibraryListPosition = LocalHeader.current?.position ?: rememberLibraryListPosition(store = null)

/** A page with its own pane goes only between that and its strip. */
@Composable
private fun rememberOwnPosition(strip: Boolean): LibraryListPosition {
    val scope = rememberCoroutineScope()
    val width = if (strip) LibraryWidth.Strip else LibraryWidth.Pane
    val position = remember { LibraryListPosition(width, width, scope) }
    SideEffect { position.choose(width) }
    LaunchedEffect(position, width, position.throws) { position.go(width) }
    return position
}

/** As wide as the page and the [rail] before it, and placed over both. */
private fun Modifier.startingAtRail(rail: Dp): Modifier = layout { measurable, constraints ->
    val before = rail.roundToPx()
    val placeable = measurable.measure(Constraints.fixed(constraints.maxWidth + before, constraints.maxHeight))
    layout(constraints.maxWidth, constraints.maxHeight) { placeable.placeRelative(-before, 0) }
}

@Composable
private fun BindPaneButton(position: LibraryListPosition) {
    val header = LocalHeader.current ?: return
    val shown = position.width == LibraryWidth.Pane
    val action = remember(position, shown) {
        ReadingPaneAction(hidden = !shown) { position.choose(if (shown) LibraryWidth.Strip else LibraryWidth.Pane) }
    }
    LendWhileShown(header::paneToggle, action)
}
