package com.example.unifiedreader.ui.components

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.GraphicsLayerScope
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors
import kotlin.math.roundToInt
import kotlinx.coroutines.flow.first

/** What the sheets above a surface do to it. */
internal data class SheetPush(val depth: Float, val fromSide: Boolean) {
    companion object { val None = SheetPush(0f, false) }
}

/**
 * The page under every sheet of the app. As a sheet comes in, the page steps back from its edge: towards its own
 * middle under a sheet from the bottom, towards the rail under one from the side. Apply once, on the app's root.
 */
@Composable
fun Modifier.stepsBackForSheets(): Modifier {
    val stack = LocalAppSheetStack.current
    val colors = LocalLoopColors.current
    if (stack == null || colors.highContrast) return this
    val phone = currentAppWindowWidth() == AppWindowWidth.Compact
    val corner = if (phone) SheetMotionDefaults.phoneCorner else SheetMotionDefaults.tabletCorner
    val behind = colors.behindPage()
    val push by pagePushInStep(stack)
    val moved by remember(stack) { derivedStateOf { push.depth > 0f } }
    return drawBehind { if (moved) drawRect(behind) }.graphicsLayer { pageStepBack(push, corner) }
}

/** The page is a window of its own next to the sheet's: a step of it that nobody can see is not worth a frame. */
internal fun SheetPush.inWholePixels(): SheetPush = copy(depth = (depth * PageSteps).roundToInt() / PageSteps)

/**
 * How far the page has stepped back, one frame at a time. When a frame came late the queues of both windows are full,
 * and from then on each waits for the other on every step. So the page sits the next frame out, which empties its
 * queue: under a sheet that is moving nobody sees it stand still for a sixtieth of a second.
 */
@Composable
private fun pagePushInStep(stack: AppSheetStack): State<SheetPush> {
    val shown = remember(stack) { mutableStateOf(SheetPush.None) }
    val frame = SecondNanos / (LocalView.current.display?.refreshRate ?: DefaultRefresh)
    LaunchedEffect(stack, frame) {
        var last = 0L
        while (true) {
            snapshotFlow { stack.pagePush().inWholePixels() }.first { it != shown.value }
            withFrameNanos { now ->
                if (!cameLate(now - last, frame)) shown.value = stack.pagePush().inWholePixels()
                last = now
            }
        }
    }
    return shown
}

/** A gap of a frame or a few. After a longer one the page was at rest and its queue is empty. */
internal fun cameLate(gapNanos: Long, frameNanos: Float): Boolean = gapNanos / frameNanos in LateFrames

private fun LoopColors.behindPage(): Color =
    if (background.luminance() < Half) Color.Black else onBackground.copy(alpha = PaperBehind).compositeOver(background)

internal fun GraphicsLayerScope.pageStepBack(push: SheetPush, corner: Dp) {
    if (push.depth <= 0f) return
    val scale = 1f - push.depth * if (push.fromSide) SheetMotionDefaults.pageShrinkSide else SheetMotionDefaults.pageShrinkBottom
    scaleX = scale
    scaleY = scale
    if (push.fromSide) transformOrigin = TransformOrigin(0f, Half) else translationY = PageDrop.toPx() * push.depth
    // Drawn once and then moved as a picture: a grid of covers is too much to draw again for every step.
    compositingStrategy = CompositingStrategy.Offscreen
    // The corners are round before the edge is far enough from the glass to show a square one.
    shape = RoundedCornerShape(corner * (push.depth * CornerLead).coerceAtMost(1f))
    clip = true
}

/** A sheet under another one: it steps back along its own edge, so its rim stays in sight behind the new one. */
internal fun GraphicsLayerScope.sheetStepBack(push: SheetPush, middle: Float = Half) {
    if (push.depth <= 0f) return
    val scale = 1f - push.depth * if (push.fromSide) SheetShrinkSide else SheetShrinkBottom
    scaleX = scale
    scaleY = scale
    transformOrigin = TransformOrigin(Half, middle)
    if (push.fromSide) translationX = -SheetShiftSide.toPx() * push.depth else translationY = -SheetShiftBottom.toPx() * push.depth
}

/** The dimming of a covered surface: Loop's 22 %, as deep as the sheet above has come in. */
internal fun Modifier.sheetShade(layer: SheetLayer): Modifier = drawWithContent {
    drawContent()
    val depth = layer.push().depth
    if (depth > 0f) drawRect(AppSheetDefaults.scrim.copy(alpha = AppSheetDefaults.dim * depth))
}

internal object SheetMotionDefaults {
    val phoneCorner = 46.dp
    val tabletCorner = 30.dp
    const val pageShrinkBottom = 0.075f
    const val pageShrinkSide = 0.045f
}

private const val PaperBehind = 0.16f
private val PageDrop = 4.dp
private const val PageSteps = 90f
private const val DefaultRefresh = 60f
private val LateFrames = 1.5f..12f
private const val CornerLead = 4f
private const val SheetShrinkBottom = 0.06f
private const val SheetShrinkSide = 0.03f
private val SheetShiftBottom = 16.dp
private val SheetShiftSide = 46.dp
private const val SecondNanos = 1_000_000_000f
private const val Half = 0.5f
