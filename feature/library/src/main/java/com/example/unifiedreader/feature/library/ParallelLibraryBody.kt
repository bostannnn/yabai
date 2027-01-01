package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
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
 * for itself. Whether there is a side for the books at all, [beside], is decided once for the whole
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
        val places = room?.let { librarySlidePlaces(maxWidth, it) }
        if (places != null && (pane != null || places.rail > 0.dp)) {
            val over = cover ?: remember { LibrarySheetCover(covers = pane == null) }
            val position = libraryPosition()
            val slide = rememberLibrarySlide(places, position, over)
            if (!over.covers) BindPaneButton(position)
            LendListSlide(slide)
            LendListSheet(slide.sheet)
            LibraryListBesidePane(places, height, pane, slide, picking, joinTools, ofSeries, content)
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
    BoxWithConstraints(Modifier.fillMaxSize()) {
        content(LibraryListFrame(slide = null, tools, window, stacked = false, commandRoom = room))
    }
}

/** The books on their colour, and the list as a sheet that slides over them, and over the rail. */
@Composable
internal fun LibraryListBesidePane(
    places: LibrarySlidePlaces,
    height: Dp,
    pane: LibraryPaneContent?,
    slide: LibrarySlide,
    picking: Boolean,
    joinTools: Boolean,
    ofSeries: Boolean = false,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    val over = slide.cover
    val change: (LibraryWidth) -> Unit = { it.chosenOn(slide.position, bare = over.covers) }
    LendSheetEdge { slide.sheetCorner(this) }
    val fontScale = LocalDensity.current.fontScale
    val margins = appGutter() * 2
    val tools = joinedPaneTools(joinTools)
    // Not while books are picked, nor while the sheet is on its way over the books.
    val stable = !over.covers || over.isThere || over.dragging
    // Live search replaces the grid immediately, so the grip disappears without a fade.
    val liveSearch = LocalLibrarySearchPage.current != null && !LocalAppScreenLeaving.current
    val held = !liveSearch && !picking && stable
    val grip = if (liveSearch) null else animateFloatAsState(if (held) 1f else 0f, AppMotion.effects(), label = "grip")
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
        Box(Modifier.fillMaxSize().librarySlidWith(slide).libraryListSheet(slide, grip)) {
            BoxWithConstraints(Modifier.fillMaxSize()) {
                // Decided beside the open pane and kept in the other places, so the covers don't change height on the way.
                val narrowest = places.shown(if (pane == null) LibraryWidth.Rail else LibraryWidth.Pane) - margins
                content(
                    LibraryListFrame(
                        slide, tools, places.window, stacked = !ofSeries && narrowest < TabletCommandWidth * fontScale.coerceAtLeast(1f),
                        commandRoom = places.shown(slide.laid) - margins,
                    ),
                )
            }
            if (held) LibraryListHandle(slide, change)
        }
    }
}

internal fun LibraryWidth.chosenOn(position: LibraryListPosition, bare: Boolean) = when {
    bare && this != LibraryWidth.Full -> position.showRail()
    else -> position.choose(this)
}

@Composable
private fun libraryPosition(): LibraryListPosition = LocalHeader.current?.position ?: rememberLibraryListPosition(store = null)

/** Each visit from Lists starts at the rail and leaves the Library's saved width alone. */
@Composable
internal fun rememberOwnPosition(contextKey: String): LibraryListPosition {
    val scope = rememberCoroutineScope()
    val position = remember(contextKey) { LibraryListPosition(LibraryWidth.Rail, LibraryWidth.Rail, scope) }
    LaunchedEffect(position, position.width, position.throws) { position.go(position.width) }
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
