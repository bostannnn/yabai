package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.ui.components.AppCoverPileState
import com.example.unifiedreader.ui.components.LocalRailStatusGround
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.rememberLoopCoverGround

/**
 * The colour behind the library, as large as the window. The list lies on it, and the clock and the battery stand on
 * it from edge to edge: the rail draws the piece over itself.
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
    val overRail = LocalRailStatusGround.current
    DisposableEffect(overRail, ground) {
        overRail?.draw = ground
        onDispose { if (overRail?.draw === ground) overRail.draw = null }
    }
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
            clipRect(bottom = bar) { ground() }
            val part = shown()
            val start = beside[0].toFloat()
            val end = start + edges.calculateLeftPadding(layoutDirection).toPx() + part.width
            val from = if (layoutDirection == LayoutDirection.Ltr) start else size.width - end
            val to = if (layoutDirection == LayoutDirection.Ltr) end else size.width - start
            clipRect(left = from, top = bar, right = to, bottom = bar + part.height) { ground() }
        },
    )
}
