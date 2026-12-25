package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.changedToDown
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

val LocalLibraryReadingPane = staticCompositionLocalOf { false }

private val TabletFilterInset = 14.dp
private const val PaneFontLimit = 1.3f
private const val SetAsideAlpha = 0.38f
// Leave four Large columns at 1280 dp after the rail, gutters and grid gaps.
// The width bounds still protect narrow panes and keep wide screens adaptive.
private const val PaneShare = 0.336f

internal fun readingPaneWidth(width: Dp, height: Dp, fontScale: Float, dockWidth: Dp = 0.dp): Dp? {
    if (width < AppWindowWidth.ExpandedMinDp.dp || width <= height || fontScale > PaneFontLimit) return null
    // Reserve room for the grid heading, its actions and covers while the filter dock is visible.
    val available = width - dockWidth
    val paneWidth = (available * PaneShare).coerceIn(350.dp, 420.dp)
    return paneWidth.takeIf { available - it >= 400.dp }
}

/** The grid always keeps its logical top row, including when its shelves move to the side.
 * Paging, letter jumps and saved item indices therefore use the same coordinates on rotation. */
@Composable
internal fun ParallelLibraryBody(
    enabled: Boolean,
    combineTools: Boolean,
    topInset: Dp,
    dockWidth: Dp,
    topSetAside: Boolean,
    top: (@Composable (LibraryGridMetrics) -> Unit)?,
    content: @Composable RowScope.((@Composable (LibraryGridMetrics) -> Unit)?, TabletLibraryTools?, Modifier, Dp) -> Unit,
) {
    var hidden by rememberSaveable { mutableStateOf(false) }
    val paneScroll = rememberScrollState()
    val gutter = appGutter()
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val width = readingPaneWidth(maxWidth, maxHeight, LocalDensity.current.fontScale)
        val shelves = enabled && top != null
        val filters = dockWidth > 0.dp
        val beside = shelves && !hidden && width != null && !filters
        val shelfAction = remember(hidden, width != null) {
            ReadingShelfAction(hidden, { hidden = !hidden }, pane = width != null)
        }
        if (shelves) BindShelfMenu(shelfAction)
        val inHeader = LocalHeader.current != null
        val side = occupiedPaneWidth(filters, beside, width, dockWidth)
        val tools = joinedTabletTools(combineTools && width != null, 0.dp, maxWidth - side - gutter * 2)
        val paneTop = if (tools != null) 0.dp else topInset + AppLayout.contentTop
        Row(Modifier.fillMaxSize()) {
            if (beside) {
                ReadingPane(paneScroll, gutter, Modifier.width(width).padding(top = paneTop)) {
                    SetAside(topSetAside) { top(LibraryGridMetrics()) }
                }
            }
            val slot: (@Composable (LibraryGridMetrics) -> Unit)? = if (top == null) null else {
                @Composable { metrics ->
                    if (!shelves) SetAside(topSetAside) { top(metrics) } else Column {
                        if (!hidden && !beside && !filters) SetAside(topSetAside) { top(metrics) }
                        ShelfControl(inHeader, shelfAction)
                    }
                }
            }
            val panel = filterFrame(side, gutter, paneTop, tools != null)
            content(slot, tools, panel, this@BoxWithConstraints.maxWidth)
        }
    }
}

/** The shelves beside the grid, with a hairline between the two. */
@Composable
private fun ReadingPane(scroll: ScrollState, gutter: Dp, modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val hair = LocalLoopColors.current.hair
    Column(
        modifier.fillMaxHeight()
            .drawBehind {
                val x = if (layoutDirection == LayoutDirection.Ltr) size.width else 0f
                drawLine(hair, Offset(x, 0f), Offset(x, size.height), 1.dp.toPx())
            }
            .verticalScroll(scroll)
            .padding(start = gutter, end = AppLayout.gridGap, bottom = AppLayout.contentBottom),
    ) {
        CompositionLocalProvider(LocalLibraryReadingPane provides true) { content() }
    }
}

/** What the page is not about for now: it stays in place, faded, and takes no taps. A drag still scrolls the page. */
@Composable
private fun SetAside(active: Boolean, content: @Composable () -> Unit) {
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

private fun filterFrame(side: Dp, gutter: Dp, paneTop: Dp, joined: Boolean): Modifier =
    Modifier.width(side).fillMaxHeight().padding(
        start = gutter,
        end = AppLayout.gridGap,
        top = if (joined) TabletFilterInset else paneTop,
        bottom = if (joined) TabletFilterInset else AppLayout.contentBottom,
    )

private fun occupiedPaneWidth(filters: Boolean, beside: Boolean, width: Dp?, fallback: Dp): Dp =
    if (filters || beside) width ?: fallback else 0.dp

@Composable
private fun BindShelfMenu(action: ReadingShelfAction) {
    val header = LocalHeader.current ?: return
    DisposableEffect(header, action) {
        header.shelfToggle = action
        onDispose { if (header.shelfToggle === action) header.shelfToggle = null }
    }
}

@Composable
private fun ShelfControl(inHeader: Boolean, action: ReadingShelfAction) {
    if (inHeader) return
    AppTextButton(
        onClick = action.open,
        colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
    ) {
        Icon(action.icon, null)
        Text(action.label, Modifier.padding(start = AppLayout.headingGap))
    }
}
