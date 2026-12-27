package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.appSystemBars

private const val PaneFontLimit = 1.3f
// Leave four Large columns at 1280 dp after the rail, gutters and grid gaps.
// The width bounds still protect narrow panes and keep wide screens adaptive.
private const val PaneShare = 0.336f

fun readingPaneWidth(width: Dp, height: Dp, fontScale: Float): Dp? {
    if (width < AppWindowWidth.ExpandedMinDp.dp || width <= height || fontScale > PaneFontLimit) return null
    return (width * PaneShare).coerceIn(350.dp, 420.dp)
}

/**
 * The library's list and what stands beside it: the books you are reading ([pane]) or nothing, and
 * then the list has the window for itself. The page [ofSeries] always has, and its row more to hold.
 */
@Composable
internal fun ParallelLibraryBody(
    pane: LibraryPaneContent?,
    joinTools: Boolean,
    ofSeries: Boolean,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val room = readingPaneWidth(maxWidth, maxHeight, LocalDensity.current.fontScale)
        if (pane != null && room != null) {
            // The bar for picked books takes room from the list; the books beside it stay where they are.
            val bar = LocalLibraryEdges.current.calculateBottomPadding() -
                WindowInsets.appSystemBars.asPaddingValues().calculateBottomPadding()
            LibraryListBesidePane(
                LibrarySlidePlaces(maxWidth, room), maxHeight + bar.coerceAtLeast(0.dp), pane, joinTools, content,
            )
        } else {
            LibraryListAlone(maxWidth, joinTools && (room != null || ofSeries), ofSeries, content)
        }
    }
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

/** The books on their colour, and the list as a sheet that slides over them. */
@Composable
internal fun LibraryListBesidePane(
    places: LibrarySlidePlaces,
    height: Dp,
    pane: LibraryPaneContent,
    joinTools: Boolean,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    val host = pane.host
    val preference = LocalHeader.current?.strip ?: rememberSaveable { mutableStateOf(false) }
    val strip = host?.hidden ?: preference.value
    val change = host?.onHiddenChange ?: { hidden: Boolean -> preference.value = hidden }
    val slide = rememberLibrarySlide(places, strip = strip, cover = pane.cover)
    val fontScale = LocalDensity.current.fontScale
    val metrics = remember(places, height, fontScale, pane.reading.content) {
        libraryPaneMetrics(places.pane, height, fontScale, pane.reading.content)
    }
    if (host == null) {
        if (!slide.cover.covers) BindPaneButton(hidden = strip) { change(!strip) }
        LendListSlide(slide)
        LendListSheet(slide.sheet)
    }
    val margins = appGutter() * 2
    val tools = joinedPaneTools(joinTools)
    Box(Modifier.fillMaxSize().librarySlideDrag(slide, enabled = !pane.setAside && !slide.cover.covers, onLetGo = change)) {
        LibraryPane(slide, metrics, pane)
        BoxWithConstraints(
            Modifier.fillMaxSize().librarySlidWith(slide).then(host?.sheet ?: Modifier).libraryListSheet(slide.cover),
        ) {
            content(
                LibraryListFrame(
                    slide, tools, places.window,
                    // Decided beside the open pane and kept in the other places, so the covers don't change height on the way.
                    stacked = places.shown(narrow = false) - margins < TabletCommandWidth * fontScale.coerceAtLeast(1f),
                    commandRoom = places.shown(slide.narrow, slide.cover.covers) - margins,
                ),
            )
        }
    }
}

@Composable
private fun BindPaneButton(hidden: Boolean, toggle: () -> Unit) {
    val header = LocalHeader.current ?: return
    val press by rememberUpdatedState(toggle)
    val action = remember(hidden) { ReadingPaneAction(hidden) { press() } }
    LendWhileShown(header::paneToggle, action)
}
