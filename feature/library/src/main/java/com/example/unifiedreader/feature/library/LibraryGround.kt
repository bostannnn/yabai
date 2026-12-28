package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.ui.components.AppCoverPileState
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppBackLayerKeeper
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LocalAppSheetPlace
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.components.rememberLoopCoverGround
import com.example.unifiedreader.ui.components.rememberLoopCoverTones

/**
 * The colour behind the library, as large as the window, where no back layer lies under the screens
 * ([LendLibraryGround]) or a page covers its sheet with a colour of its own. The list lies on it, and the clock stands on it.
 *
 * Below the status bar only [shown] of it is drawn, from the library's start edge and the status bar. It is read while
 * drawing: the colour is three gradients, and nobody sees them under the covers.
 */
@Composable
internal fun LibraryGround(
    pile: AppCoverPileState,
    tones: List<LoopCoverTones>,
    modifier: Modifier = Modifier,
    shown: DrawScope.() -> Size,
) {
    val ground = rememberLoopCoverGround(pile, tones)
    val edges = LocalLibraryEdges.current
    val window = LocalWindowInfo.current
    // What stands beside the library in the window: the rail. Set by the layout, which comes before the drawing.
    val beside = remember { intArrayOf(0) }
    Spacer(
        modifier.layout { measurable, constraints ->
            val top = edges.calculateTopPadding().roundToPx()
            val left = edges.calculateLeftPadding(layoutDirection).roundToPx()
            val right = edges.calculateRightPadding(layoutDirection).roundToPx()
            val library = constraints.maxWidth + left + right
            val rail = (window.containerSize.width - library).coerceAtLeast(0)
            beside[0] = rail
            val height = constraints.maxHeight + top + edges.calculateBottomPadding().roundToPx()
            val placeable = measurable.measure(Constraints.fixed(library + rail, height))
            layout(constraints.maxWidth, constraints.maxHeight) {
                placeable.place(if (layoutDirection == LayoutDirection.Ltr) -left - rail else -left, -top)
            }
        }.drawBehind {
            val bar = edges.calculateTopPadding().toPx()
            val part = shown()
            val width = edges.calculateLeftPadding(layoutDirection).toPx() + part.width
            val pane = libraryGroundPane(size, bar, beside[0].toFloat(), Size(width, part.height), layoutDirection)
            // Keep the bar and pane in one draw even when the inset ends between pixels.
            withTransform({
                clipRect(bottom = pane.bottom)
                if (pane.left > 0f) clipRect(top = pane.top, right = pane.left, clipOp = ClipOp.Difference)
                if (pane.right < size.width) clipRect(left = pane.right, top = pane.top, clipOp = ClipOp.Difference)
            }) { ground() }
        },
    )
}

internal fun libraryGroundPane(size: Size, bar: Float, rail: Float, part: Size, direction: LayoutDirection): Rect {
    val start = rail.coerceIn(0f, size.width)
    val end = (rail + part.width).coerceIn(start, size.width)
    val top = bar.coerceIn(0f, size.height)
    val bottom = (bar + part.height).coerceIn(top, size.height)
    return if (direction == LayoutDirection.Ltr) Rect(start, top, end, bottom)
    else Rect(size.width - end, top, size.width - start, bottom)
}

/**
 * The window's back layer takes the colours of [pile] for as long as this page is there and [coversWindow]. A page of
 * the library [stays]: the colour of its front book is kept when the page is left. An unread cover (null in [tones])
 * takes nothing over, so a page that comes back doesn't turn the window grey first.
 */
@Composable
internal fun LendLibraryGround(
    pile: AppCoverPileState,
    tones: List<LoopCoverTones?>,
    stays: Boolean,
    coversWindow: () -> Boolean = { true },
) {
    val keeper = LocalAppBackLayerKeeper.current ?: LocalAppBackLayer.current ?: return
    val front = tones.getOrNull(pile.settled)
    val known = remember(pile) { mutableStateOf(false) }
    val leaving = LocalAppScreenLeaving.current
    SideEffect {
        if (front == null || leaving) return@SideEffect
        known.value = true
        if (stays) keeper.kept = front
    }
    val now = rememberLoopCoverTones(pile, tones.map { it ?: loopCoverTones(null) })
    if (front != null || known.value) LendLibraryGround(now, coversWindow)
}

/** The same for a page with one colour, such as a list's. */
@Composable
fun LendLibraryGround(tones: () -> LoopCoverTones, coversWindow: () -> Boolean = { true }) {
    val layer = LocalAppBackLayer.current ?: return
    val latest by rememberUpdatedState(coversWindow)
    val covers by remember { derivedStateOf { latest() } }
    if (covers) LendWhileShown(layer::page, tones)
}

/** Tells the window's frame where this page's sheet begins, in pixels from the page's start and top. Read while drawing. */
@Composable
internal fun LendSheetEdge(edge: Density.() -> Offset) {
    val place = LocalAppSheetPlace.current ?: return
    val density = LocalDensity.current
    val latest by rememberUpdatedState(edge)
    LendWhileShown(place::edge, remember(density) { { with(density) { latest() } } })
}
