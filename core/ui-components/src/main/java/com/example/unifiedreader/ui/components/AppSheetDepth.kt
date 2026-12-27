package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors
import kotlin.math.cos
import kotlin.math.sin

private const val SheetMix = 0.70f
private const val TabMix = 0.45f
private const val SheetStop = 0.46f
private const val SheetTilt = 12.0
private const val TabTilt = 13.0
private const val BlackFloor = 0.10f
private const val BlackEdge = 0.16f
private const val ContrastEdge = 0.65f
private const val InsetLight = 0.043f
private const val CastAlpha = 1f / 3
private const val ReaderCastAlpha = 2f / 15
private val ReaderShadowOffset = (-16).dp

// Both OLED and high contrast have black grounds. Keep the existing raised floor on black
// paper, including detail sheets which explicitly pass the theme background as their container.
internal val LoopColors.solidPanels: Boolean get() = highContrast || background == Color.Black

internal fun LoopColors.sheetBase(container: Color? = null): Color = when {
    container != null && container != background -> container
    background == Color.Black -> onBackground.copy(alpha = BlackFloor).compositeOver(background)
    highContrast -> raised
    else -> background
}

internal fun LoopColors.sheetSurface(): Color =
    if (solidPanels) sheetBase() else raised.copy(alpha = SheetMix).compositeOver(background)

internal fun LoopColors.tabSurface(): Color =
    if (solidPanels) sheetBase() else raised.copy(alpha = TabMix).compositeOver(background)

internal fun LoopColors.sheetEdge(): Color = when {
    highContrast -> onBackground.copy(alpha = ContrastEdge)
    background == Color.Black -> onBackground.copy(alpha = BlackEdge)
    else -> hair
}

// CSS measures angles clockwise from the top. Project the box onto the slope so the same
// 168° light reaches 46% on both a tall sheet and a wide, shallow one.
internal fun Size.gradientAxis(degreesFromVertical: Double): Pair<Offset, Offset> {
    val tilt = Math.toRadians(degreesFromVertical)
    val direction = Offset(sin(tilt).toFloat(), cos(tilt).toFloat())
    val half = direction * ((direction.x * width + direction.y * height) / 2f)
    val middle = Offset(width / 2f, height / 2f)
    return middle - half to middle + half
}

internal fun Modifier.sheetLight(colors: LoopColors, custom: Color?, readerBottom: Boolean = false): Modifier {
    if (colors.solidPanels || (custom != null && custom != colors.background)) return this
    return drawWithCache {
        val (start, end) = size.gradientAxis(SheetTilt)
        val light = Brush.linearGradient(
            0f to colors.sheetSurface(), SheetStop to colors.sheetBase(), start = start, end = end,
        )
        val highlight = if (readerBottom) colors.hair else Color.White.copy(alpha = InsetLight)
        val line = 1.dp.toPx()
        onDrawBehind {
            drawRect(light)
            drawLine(highlight, Offset(0f, line), Offset(size.width, line), line)
        }
    }
}

/** A local shadow, independent of the stationary window scrim. No sampling of the content below. */
internal fun Modifier.sheetShadow(
    shape: Shape,
    colors: LoopColors,
    opacity: () -> Float = { 1f },
    readerBottom: Boolean = false,
    slide: () -> Float = { 0f },
): Modifier {
    if (colors.solidPanels) return this
    return dropShadow(shape) {
        // The phone reader casts a softer shadow upwards onto the exposed page.
        radius = (if (readerBottom) 27.dp else 32.dp).toPx()
        offset = Offset(0f, (if (readerBottom) ReaderShadowOffset else 12.dp).toPx() + slide())
        alpha = (if (readerBottom) ReaderCastAlpha else CastAlpha) * opacity()
    }
}

/** Paint inside the pane inset but outside the scrollable tab row so the light stays still. */
@Composable
fun Modifier.readerTabLight(): Modifier {
    val colors = LocalLoopColors.current
    return drawWithCache {
        val (start, end) = size.gradientAxis(TabTilt)
        val light = Brush.linearGradient(listOf(colors.tabSurface(), colors.sheetBase()), start, end)
        val line = 1.dp.toPx()
        onDrawBehind {
            drawRect(light)
            val y = size.height - line / 2f
            drawLine(colors.hair, Offset(0f, y), Offset(size.width, y), line)
        }
    }
}
