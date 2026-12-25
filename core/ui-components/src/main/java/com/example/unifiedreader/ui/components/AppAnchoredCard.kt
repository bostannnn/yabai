package com.example.unifiedreader.ui.components

import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.input.pointer.PointerInputScope
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

/** Room to leave around what an [AppAnchoredCard] points at, such as a selection's handles and toolbar. */
data class AppAnchoredCardClearance(val above: Dp = 0.dp, val below: Dp = 0.dp, val beside: Dp = 0.dp)

/**
 * A small card that opens at something on screen rather than at an edge: a word you selected
 * in a book, on the sheets' own surface. It sits under [anchor] with a 12 gap after [clearance],
 * or over it when there isn't room below, and stays inside the window's gutter. A window too short
 * for either, a phone on its side, puts it beside [anchor], so it never covers what it is about.
 * A tap anywhere else or Back calls [onDismissRequest] (a drag isn't a tap); the card has no scrim,
 * so what it points at stays readable. Without an anchor it sits in the middle of the slot.
 *
 * [dismissOnOutsideTap] false passes every touch outside the card to what is under it, for a card
 * that follows something the page owns (a text selection): the page's own tap closes it then,
 * and a long press or a drag on the page works as if the card weren't there.
 *
 * The caller places it in a full-size slot whose coordinates [anchor] is in (pixels).
 */
@Composable
fun AppAnchoredCard(
    anchor: Rect?,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    maxWidth: Dp = AppAnchoredCardDefaults.maxWidth,
    dismissOnOutsideTap: Boolean = true,
    clearance: AppAnchoredCardClearance = AppAnchoredCardClearance(),
    content: @Composable ColumnScope.() -> Unit,
) {
    BackHandler(onBack = onDismissRequest)
    val gutter = appGutter()
    val latestDismiss by rememberUpdatedState(onDismissRequest)
    Box(
        modifier = modifier
            .fillMaxSize()
            .then(
                if (dismissOnOutsideTap) {
                    Modifier.pointerInput(Unit) { detectStillTap { latestDismiss() } }
                } else {
                    Modifier
                },
            ),
    ) {
        Layout(content = { AnchoredPanel(content) }) { measurables, constraints ->
            val gutterPx = gutter.roundToPx()
            val gapPx = AppAnchoredCardDefaults.gap.roundToPx()
            val window = IntSize(constraints.maxWidth, constraints.maxHeight)
            val cleared = anchor?.let {
                Rect(
                    left = it.left - clearance.beside.toPx(), top = it.top - clearance.above.toPx(),
                    right = it.right + clearance.beside.toPx(), bottom = it.bottom + clearance.below.toPx(),
                )
            }
            val beside = cleared?.let {
                val least = IntSize(AppAnchoredCardDefaults.minWidth.roundToPx(), AppAnchoredCardDefaults.minHeight.roundToPx())
                anchoredCardSide(it, window, gutterPx, gapPx, least)
            }
            val width = minOf(maxWidth.roundToPx(), beside?.room ?: (window.width - 2 * gutterPx)).coerceAtLeast(0)
            val placeable = measurables.single().measure(
                Constraints(maxWidth = width, maxHeight = (constraints.maxHeight - 2 * gutterPx).coerceAtLeast(0)),
            )
            val card = IntSize(placeable.width, placeable.height)
            val position = beside?.place(cleared, card, window, gutterPx, gapPx)
                ?: placeAnchoredCard(cleared, card, window, gutterPx, gapPx)
            layout(constraints.maxWidth, constraints.maxHeight) {
                placeable.place(position)
            }
        }
    }
}

/** The card itself, on the sheets' surface, growing in as it opens. */
@Composable
private fun AnchoredPanel(content: @Composable ColumnScope.() -> Unit) {
    val visible = remember { MutableTransitionState(false).apply { targetState = true } }
    AnimatedVisibility(
        visibleState = visible,
        enter = fadeIn(AppMotion.effects()) + scaleIn(AppMotion.spatial(), initialScale = 0.96f),
        exit = fadeOut(AppMotion.effects()) + scaleOut(AppMotion.spatial(), targetScale = 0.96f),
    ) {
        val colors = LocalLoopColors.current
        AppPanel(
            // Taps on the card stay on the card.
            modifier = Modifier.sheetShadow(AppPanelDefaults.shape, colors).pointerInput(Unit) { detectTapGestures { } },
            color = colors.sheetBase(),
            contentColor = colors.onBackground,
            border = BorderStroke(1.dp, colors.sheetEdge()),
        ) {
            Column(Modifier.sheetLight(colors, custom = null).padding(AppLayout.inset), content = content)
        }
    }
}

/** A tap that stays put: a finger that moves past the touch slop before lifting is a drag, not a tap. */
private suspend fun PointerInputScope.detectStillTap(onTap: () -> Unit) {
    awaitEachGesture {
        val down = awaitFirstDown()
        var moved = false
        var change = down
        // Until the finger lifts, or something else takes the gesture.
        while (change.pressed && !change.isConsumed) {
            change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: return@awaitEachGesture
            if ((change.position - down.position).getDistance() > viewConfiguration.touchSlop) moved = true
        }
        if (!change.pressed && !change.isConsumed && !moved) {
            change.consume()
            onTap()
        }
    }
}

object AppAnchoredCardDefaults {
    val maxWidth: Dp = 380.dp
    val gap: Dp = 12.dp

    /** Less room than this both under and over the anchor, and the card goes beside it. */
    val minHeight: Dp = 240.dp

    /** The narrowest the card gets beside its anchor. */
    val minWidth: Dp = 280.dp
}

/** The side of the anchor the card goes to, and how wide it can be there. */
internal data class AnchoredCardSide(val after: Boolean, val room: Int) {
    fun place(anchor: Rect, card: IntSize, window: IntSize, gutter: Int, gap: Int) = IntOffset(
        x = if (after) anchor.right.roundToInt() + gap else anchor.left.roundToInt() - gap - card.width,
        y = (anchor.center.y - card.height / 2f).roundToInt()
            .coerceIn(gutter, (window.height - gutter - card.height).coerceAtLeast(gutter)),
    )
}

/**
 * The room beside the anchor where the window is too short to put a card under or over it. Null when
 * there is room under or over it, or less than [least] on either side: then [placeAnchoredCard] decides.
 */
internal fun anchoredCardSide(
    anchor: Rect,
    window: IntSize,
    gutter: Int,
    gap: Int,
    least: IntSize,
): AnchoredCardSide? {
    val tallest = maxOf(anchor.top, window.height - anchor.bottom).roundToInt() - gap - gutter
    if (tallest >= least.height) return null
    val before = anchor.left.roundToInt() - gap - gutter
    val after = window.width - anchor.right.roundToInt() - gap - gutter
    return AnchoredCardSide(after >= before, maxOf(before, after)).takeIf { it.room >= least.width }
}

/**
 * Where the card goes, kept pure for tests: centred on the anchor, under it if it fits, else
 * over it, else wherever has more room; always inside the gutter.
 */
fun placeAnchoredCard(
    anchor: Rect?,
    card: IntSize,
    window: IntSize,
    gutter: Int,
    gap: Int,
): IntOffset {
    val maxX = (window.width - gutter - card.width).coerceAtLeast(gutter)
    val maxY = (window.height - gutter - card.height).coerceAtLeast(gutter)
    if (anchor == null) {
        return IntOffset((window.width - card.width) / 2, (window.height - card.height) / 2)
    }
    val x = (anchor.center.x - card.width / 2f).roundToInt().coerceIn(gutter, maxX)
    val below = anchor.bottom.roundToInt() + gap
    val above = anchor.top.roundToInt() - gap - card.height
    val y = when {
        below + card.height <= window.height - gutter -> below
        above >= gutter -> above
        window.height - anchor.bottom > anchor.top -> below
        else -> above
    }.coerceIn(gutter, maxY)
    return IntOffset(x, y)
}
