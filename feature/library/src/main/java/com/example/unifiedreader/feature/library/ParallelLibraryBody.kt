package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.changedToDown
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.theme.AppMotion

private val TabletFilterInset = 14.dp
private const val PaneFontLimit = 1.3f
// Leave four Large columns at 1280 dp after the rail, gutters and grid gaps.
// The width bounds still protect narrow panes and keep wide screens adaptive.
private const val PaneShare = 0.336f

internal fun readingPaneWidth(width: Dp, height: Dp, fontScale: Float): Dp? {
    if (width < AppWindowWidth.ExpandedMinDp.dp || width <= height || fontScale > PaneFontLimit) return null
    return (width * PaneShare).coerceIn(350.dp, 420.dp)
}

/** Filters docked beside the list. On a wide tablet they lie in the pane's place. */
internal class LibraryDockedFilters(
    val open: Boolean,
    /** Set until the panel has gone. */
    val there: Boolean,
    val close: () -> Unit,
    val panel: @Composable (Modifier) -> Unit,
)

/**
 * The library's list and what stands beside it: the books you are reading ([pane]) or the docked [filters], or
 * nothing, and then the list has the window for itself.
 */
@Composable
internal fun ParallelLibraryBody(
    pane: LibraryPaneContent?,
    filters: LibraryDockedFilters,
    joinTools: Boolean,
    topInset: Dp,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val room = readingPaneWidth(maxWidth, maxHeight, LocalDensity.current.fontScale)
        if (pane != null && room != null) {
            // The bar for picked books takes room from the list; the books beside it stay where they are.
            val bar = LocalLibraryEdges.current.calculateBottomPadding() -
                WindowInsets.appSystemBars.asPaddingValues().calculateBottomPadding()
            LibraryListBesidePane(
                LibrarySlidePlaces(maxWidth, room), maxHeight + bar.coerceAtLeast(0.dp), pane, filters, joinTools, content,
            )
        } else {
            LibraryListAlone(maxWidth, room, filters, joinTools, topInset, content)
        }
    }
}

@Composable
private fun LibraryListAlone(
    window: Dp,
    pane: Dp?,
    filters: LibraryDockedFilters,
    joinTools: Boolean,
    topInset: Dp,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    val gutter = appGutter()
    val side = if (filters.there) pane ?: (AppLayout.sheetWidth + gutter) else 0.dp
    val room = window - side - gutter * 2
    val tools = joinedTabletTools(joinTools && pane != null, room)
    val top = if (tools != null) TabletFilterInset else topInset + AppLayout.contentTop
    val bottom = if (tools != null) TabletFilterInset else AppLayout.contentBottom
    Row(Modifier.fillMaxSize()) {
        filters.panel(Modifier.width(side).fillMaxHeight().padding(start = gutter, end = AppLayout.gridGap, top = top, bottom = bottom))
        BoxWithConstraints(Modifier.weight(1f).fillMaxHeight()) {
            content(LibraryListFrame(slide = null, tools, window, stacked = false, commandRoom = room))
        }
    }
}

/** The books on their colour, and the list as a sheet that slides over them. */
@Composable
private fun LibraryListBesidePane(
    places: LibrarySlidePlaces,
    height: Dp,
    pane: LibraryPaneContent,
    filters: LibraryDockedFilters,
    joinTools: Boolean,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    var strip by rememberSaveable { mutableStateOf(false) }
    val slide = rememberLibrarySlide(places, strip = strip && !filters.open)
    val fontScale = LocalDensity.current.fontScale
    val metrics = remember(places, height, fontScale, pane.reading.content) {
        libraryPaneMetrics(places.pane, height, fontScale, pane.reading.content)
    }
    BindPaneButton(hidden = strip && !filters.open) {
        // The filters lie in the pane's place, so hiding it puts them away too.
        strip = filters.open || !strip
        if (filters.open) filters.close()
    }
    val margins = appGutter() * 2
    val tools = joinedPaneTools(joinTools)
    Box(Modifier.fillMaxSize().librarySlideDrag(slide, enabled = !filters.open && !pane.setAside) { strip = it }) {
        LibraryPane(slide, metrics, pane, covered = filters.open)
        filters.panel(Modifier.width(places.pane).fillMaxHeight().padding(TabletFilterInset))
        BoxWithConstraints(
            Modifier.align(Alignment.TopEnd).width(places.listWidth).fillMaxHeight().librarySlidWith(slide).libraryListSheet(),
        ) {
            content(
                LibraryListFrame(
                    slide, tools, places.window,
                    // Decided beside the open pane and kept beside the strip, so the covers don't change height on the way.
                    stacked = places.shown(narrow = false) - margins < TabletCommandWidth * fontScale.coerceAtLeast(1f),
                    commandRoom = places.shown(slide.narrow) - margins,
                ),
            )
        }
    }
}

/** What the page is not about for now: it stays in place, faded, and takes no taps. A drag still scrolls the page. */
@Composable
internal fun SetAside(active: Boolean, content: @Composable () -> Unit) {
    val alpha by animateFloatAsState(if (active) SetAsideAlpha else 1f, AppMotion.effects(), label = "setAside")
    val quiet = if (!active) Modifier else {
        Modifier
            .pointerInput(Unit) {
                awaitPointerEventScope {
                    while (true) {
                        awaitPointerEvent(PointerEventPass.Initial).changes
                            .forEach { change -> if (change.changedToDown()) change.consume() }
                    }
                }
            }
            .clearAndSetSemantics {}
    }
    Box(quiet.graphicsLayer { this.alpha = alpha }) { content() }
}

@Composable
private fun BindPaneButton(hidden: Boolean, toggle: () -> Unit) {
    val header = LocalHeader.current ?: return
    val press by rememberUpdatedState(toggle)
    val action = remember(hidden) { ReadingPaneAction(hidden) { press() } }
    DisposableEffect(header, action) {
        header.paneToggle = action
        onDispose { if (header.paneToggle === action) header.paneToggle = null }
    }
}
