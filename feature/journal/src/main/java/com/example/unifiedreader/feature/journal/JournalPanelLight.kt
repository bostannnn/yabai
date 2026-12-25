package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.size
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LoopLight

/** An oval of light on a panel; [center] and [radius] are fractions of the panel's size. No colour is the panel's own. */
private class Glow(val center: Offset, val radius: Size, val color: Color? = null, val alpha: Float = LoopLight.ShineAlpha)

private val PanelGlows = listOf(
    Glow(center = Offset(0.87f, 0.14f), radius = Size(0.97f, 0.96f)),
    Glow(center = Offset(0.05f, 1.04f), radius = Size(0.45f, 0.36f)),
)
private val BeamGlows = listOf(
    Glow(center = Offset(0.42f, 0.40f), radius = Size(0.52f, 0.86f)),
    Glow(center = Offset(0.84f, 0.06f), radius = Size(0.36f, 0.62f), color = Color(0xFFFF7977), alpha = 0.26f),
    Glow(center = Offset(0.68f, 1.02f), radius = Size(0.38f, 0.56f), color = Color(0xFF31BCFF), alpha = 0.28f),
)
private val BeamStart = Color(0xFFFF9BE8).copy(alpha = 0.34f)
private val BeamEnd = Color(0xFF6FC8FF).copy(alpha = 0.16f)
private const val BeamMiddle = 0.45f
private const val BeamMiddleAlpha = 0.30f
private const val BeamLines = 24

/** The beam's edges, fractions of the panel: its first line and its last run from the start to the end through two turns. */
private val BeamTop = listOf(Offset(0f, 0.77f), Offset(0.38f, 0.23f), Offset(0.58f, 1.03f), Offset(1f, 0.68f))
private val BeamBottom = listOf(Offset(0f, 0.75f), Offset(0.38f, 0.52f), Offset(0.58f, 0.69f), Offset(1f, 0.74f))

/** The ground, the light falling from the top end, and its echo in the bottom corner; the time panel has a beam of its own. */
internal fun Modifier.journalLight(light: LoopLight, beam: Boolean): Modifier = drawWithCache {
    val ground = Brush.linearGradient(listOf(light.ground, light.fade))
    val lines = if (beam) beamLines(size) else null
    val stroke = Stroke(width = 1.dp.toPx())
    val beamBrush = Brush.horizontalGradient(
        0f to BeamStart, BeamMiddle to light.shine.copy(alpha = BeamMiddleAlpha), 1f to BeamEnd,
    )
    onDrawBehind {
        drawRect(ground)
        for (glow in if (beam) BeamGlows else PanelGlows) draw(glow, glow.color ?: light.shine)
        if (lines != null) drawPath(lines, beamBrush, style = stroke)
    }
}

private fun DrawScope.draw(glow: Glow, color: Color) {
    withTransform({
        translate(size.width * glow.center.x, size.height * glow.center.y)
        scale(size.width * glow.radius.width, size.height * glow.radius.height, pivot = Offset.Zero)
    }) {
        drawCircle(
            brush = Brush.radialGradient(listOf(color.copy(alpha = glow.alpha), color.copy(alpha = 0f)), center = Offset.Zero, radius = 1f),
            radius = 1f,
            center = Offset.Zero,
        )
    }
}

/** Fine lines that run together across the panel, wide at the left and nearly one at the right. */
private fun beamLines(size: Size): Path = Path().apply {
    repeat(BeamLines) { index ->
        val points = BeamTop.zip(BeamBottom) { top, bottom ->
            val at = lerp(top, bottom, index.toFloat() / (BeamLines - 1))
            Offset(at.x * size.width, at.y * size.height)
        }
        val (first, second, end) = points.drop(1)
        moveTo(points.first().x, points.first().y)
        cubicTo(first.x, first.y, second.x, second.y, end.x, end.y)
    }
}
