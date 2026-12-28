package com.example.unifiedreader.feature.journal

import androidx.compose.runtime.Composable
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
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LoopLight
import kotlin.math.PI
import kotlin.math.sin

private const val DriftMillis = 10_000L
private const val GlideMillis = 8_000L
private const val SwayMillis = 6_000L

/** Centres, travel and radii are fractions of the panel. Each pool follows a sine with its own half-period. */
private class Glow(
    val center: Offset,
    val travel: Offset,
    val halfPeriod: Long,
    val radius: Size,
    val color: Color? = null,
    val alpha: Float = LoopLight.ShineAlpha,
) {
    fun brush(shine: Color): Brush {
        val tint = color ?: shine
        return Brush.radialGradient(listOf(tint.copy(alpha = alpha), tint.copy(alpha = 0f)), center = Offset.Zero, radius = 1f)
    }
}

private val PanelGlows = listOf(
    Glow(Offset(0.87f, 0.14f), Offset(0.08f, 0f), GlideMillis, Size(0.97f, 0.96f)),
    Glow(Offset(0.05f, 1.04f), Offset(0.12f, -0.06f), DriftMillis, Size(0.45f, 0.36f)),
)
private val BeamGlows = listOf(
    Glow(Offset(0.42f, 0.40f), Offset(0.1f, 0f), DriftMillis, Size(0.52f, 0.86f)),
    Glow(Offset(0.84f, 0.06f), Offset(0.1f, 0f), SwayMillis, Size(0.36f, 0.62f), Color(0xFFFF7977), 0.26f),
    Glow(Offset(0.68f, 1.02f), Offset(-0.14f, 0f), GlideMillis, Size(0.38f, 0.56f), Color(0xFF31BCFF), 0.28f),
)
private val BeamStart = Color(0xFFFF9BE8).copy(alpha = 0.34f)
private val BeamEnd = Color(0xFF6FC8FF).copy(alpha = 0.16f)
private const val BeamMiddle = 0.45f
private const val BeamMiddleAlpha = 0.30f
private const val BeamLines = 24

/** The beam's edges, fractions of the panel: its first line and its last run from the start to the end through two turns. */
private val BeamTop = listOf(Offset(0f, 0.77f), Offset(0.38f, 0.23f), Offset(0.58f, 1.03f), Offset(1f, 0.68f))
private val BeamBottom = listOf(Offset(0f, 0.75f), Offset(0.38f, 0.52f), Offset(0.58f, 0.69f), Offset(1f, 0.74f))
private val BeamGlide = listOf(Offset(0f, 0.08f), Offset(0f, 0.13f), Offset(0.1f, 0f), Offset(0f, -0.09f))
private val BeamSway = listOf(Offset.Zero, Offset(0.1f, 0f), Offset(0f, -0.14f), Offset.Zero)

// Only the four shifts change. All panels share the same 24 unshifted curves in panel coordinates.
private class BeamLine(fraction: Float) {
    val start = lerp(BeamTop.first(), BeamBottom.first(), fraction)
    val first = lerp(BeamTop[1], BeamBottom[1], fraction)
    val second = lerp(BeamTop[2], BeamBottom[2], fraction)
    val end = lerp(BeamTop.last(), BeamBottom.last(), fraction)
}

private val BeamCurves = Array(BeamLines) { BeamLine(it.toFloat() / (BeamLines - 1)) }

private val Hairline = Stroke(width = Stroke.HairlineWidth)

private fun wave(millis: Long, halfPeriod: Long): Float =
    sin(PI * (millis % (2 * halfPeriod)) / halfPeriod).toFloat()

internal fun journalGlowCenter(beam: Boolean, index: Int, millis: Long): Offset {
    val glow = (if (beam) BeamGlows else PanelGlows)[index]
    return glow.center + glow.travel * wave(millis, glow.halfPeriod)
}

internal fun journalBeamShift(point: Int, millis: Long): Offset =
    BeamGlide[point] * wave(millis, GlideMillis) + BeamSway[point] * wave(millis, SwayMillis)

/** The ground, the light falling from the top end, and its echo in the bottom corner; the time panel has a beam of its own. */
@Composable
internal fun Modifier.journalLight(light: LoopLight, beam: Boolean): Modifier {
    val motion = rememberJournalMotion(lightTick = if (beam) JournalBeamTickMillis else JournalLightTickMillis)
    return then(motion.visibility).drawWithCache {
        val ground = Brush.linearGradient(listOf(light.ground, light.fade))
        val glows = if (beam) BeamGlows else PanelGlows
        val brushes = glows.map { it.brush(light.shine) }
        val lines = if (beam) Path() else null
        // A stroke with a width is rasterised in software each tick (6 ms on the tablet); hairlines stay on the GPU.
        val hairs = 1.dp.toPx().toInt().coerceAtLeast(1)
        val beamBrush = Brush.horizontalGradient(
            0f to BeamStart, BeamMiddle to light.shine.copy(alpha = BeamMiddleAlpha), 1f to BeamEnd,
        )
        onDrawBehind {
            val millis = motion.millis.coerceAtLeast(0L)
            drawRect(ground)
            for (index in glows.indices) {
                drawGlow(journalGlowCenter(beam, index, millis), glows[index].radius, brushes[index])
            }
            if (lines != null) {
                lines.beamLines(size, millis)
                repeat(hairs) { hair -> translate(top = hair.toFloat()) { drawPath(lines, beamBrush, style = Hairline) } }
            }
        }
    }
}

private fun DrawScope.drawGlow(center: Offset, radius: Size, brush: Brush) {
    withTransform({
        translate(size.width * center.x, size.height * center.y)
        scale(size.width * radius.width, size.height * radius.height, pivot = Offset.Zero)
    }) {
        drawCircle(brush = brush, radius = 1f, center = Offset.Zero)
    }
}

/** Each line bends by the same amount, so compute the four displacements just once per frame. */
private fun Path.beamLines(size: Size, millis: Long) {
    rewind()
    val startShift = journalBeamShift(0, millis)
    val firstShift = journalBeamShift(1, millis)
    val secondShift = journalBeamShift(2, millis)
    val endShift = journalBeamShift(BeamTop.lastIndex, millis)
    for (line in BeamCurves) {
        moveTo(0f, (line.start.y + startShift.y) * size.height)
        cubicTo(
            (line.first.x + firstShift.x) * size.width, (line.first.y + firstShift.y) * size.height,
            (line.second.x + secondShift.x) * size.width, (line.second.y + secondShift.y) * size.height,
            size.width, (line.end.y + endShift.y) * size.height,
        )
    }
}
