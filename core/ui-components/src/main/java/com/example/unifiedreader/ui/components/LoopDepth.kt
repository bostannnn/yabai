package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The spotlight jacket alone gets a separate cast shadow. Its mask stays fixed as the
 * press shortens the throw. Scrolling grids keep a single platform elevation layer. */
@Composable
fun Modifier.loopCoverDepth(shape: Shape, pressure: (() -> Float)?): Modifier {
    val colors = LocalLoopColors.current
    if (colors.highContrast) return border(1.dp, colors.onBackground, shape)
    val raised = if (pressure == null) {
        shadow(AppCoverShape.elevation, shape, clip = false)
    } else {
        dropShadow(shape) {
            val lift = 1f - pressure().coerceIn(0f, 1f)
            radius = 14.dp.toPx()
            offset = Offset(2.dp.toPx() * lift, (3.dp + 7.dp * lift).toPx())
            alpha = 0.12f + 0.17f * lift
        }.dropShadow(shape) {
            radius = 3.dp.toPx()
            offset = Offset(0f, 2.dp.toPx())
            alpha = 0.25f
        }
    }
    return raised.drawWithCache {
        val outline = shape.createOutline(size, layoutDirection, this)
        val light = Brush.linearGradient(
            0f to Color.White.copy(alpha = 0.32f),
            0.45f to Color.White.copy(alpha = 0.08f),
            1f to Color.Black.copy(alpha = 0.36f),
        )
        val rim = Stroke(1.2.dp.toPx())
        onDrawWithContent {
            drawContent()
            drawOutline(outline, light, style = rim)
        }
    }
}

private const val ReadingGlassShadowAlpha = 0.047f

/** Light on the circular controls above the reading field. */
fun Modifier.loopReadingGlass(): Modifier = dropShadow(CircleShape) {
    radius = 6.dp.toPx()
    offset = Offset(0f, 2.dp.toPx())
    alpha = ReadingGlassShadowAlpha
}
    .background(
        Brush.linearGradient(listOf(Color.White.copy(alpha = 0.29f), Color.White.copy(alpha = 0.13f))),
        CircleShape,
    )
    .border(1.dp, readingGlassEdge, CircleShape)

private val readingGlassEdge = Brush.verticalGradient(
    0f to Color.White.copy(alpha = 0.50f),
    0.45f to Color.White.copy(alpha = 0.08f),
    1f to Color.White.copy(alpha = 0.196f),
)

private val glassEdge = Brush.verticalGradient(
    0f to Color.White.copy(alpha = 0.37f),
    0.45f to Color.White.copy(alpha = 0.08f),
    1f to Color.White.copy(alpha = 0.14f),
)

@Composable
fun Modifier.loopDockGlass(): Modifier {
    val colors = LocalLoopColors.current
    if (colors.highContrast) {
        return background(colors.raised, CircleShape).border(1.dp, colors.onBackground, CircleShape)
    }
    return dropShadow(CircleShape) {
        radius = 12.dp.toPx()
        offset = Offset(0f, 4.dp.toPx())
        alpha = 0.24f
    }.appGlass(CircleShape, colors.raised, tintAlpha = 0.64f, edgeColor = Color.Transparent)
        .border(1.dp, glassEdge, CircleShape)
}
