package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import kotlin.math.PI
import kotlin.math.sin

/** Bars from a shared baseline; an empty slot keeps a stub so the scale reads. [hourly] bars glow from blue to ice. */
@Composable
internal fun JournalBarChart(
    values: List<Long>,
    maxValue: Long,
    highlighted: List<Boolean>,
    highlightColor: Color,
    height: Dp,
    gap: Dp,
    description: String,
    modifier: Modifier = Modifier,
    hourly: Boolean = false,
) {
    val colors = LocalLoopColors.current
    val motion = if (hourly && !colors.highContrast) rememberJournalMotion(values, highlighted) else null
    val stub = colors.onBackground.copy(alpha = StubAlpha)
    Row(
        modifier = modifier.fillMaxWidth().height(height)
            .then(motion?.visibility ?: Modifier)
            .clearAndSetSemantics { contentDescription = description },
        horizontalArrangement = Arrangement.spacedBy(gap),
        verticalAlignment = Alignment.Bottom,
    ) {
        values.forEachIndexed { index, value ->
            val fraction = (value.toFloat() / maxValue.toFloat()).coerceIn(0f, 1f)
            Box(
                modifier = Modifier
                    .weight(1f)
                    .then(if (value > 0L) Modifier.fillMaxHeight(fraction).heightIn(min = BarMinimum) else Modifier.height(2.dp))
                    .then(
                        when {
                            value <= 0L -> Modifier.clip(BarShape).background(stub)
                            motion != null -> Modifier.hourBar(
                                motion, index, if (highlighted[index]) highlightColor else null, colors.onBackground,
                            )
                            highlighted[index] -> Modifier.clip(BarShape).background(highlightColor)
                            else -> Modifier.clip(BarShape).background(colors.action)
                        },
                    ),
            )
        }
    }
}

private fun Modifier.hourBar(motion: JournalMotion, index: Int, selected: Color?, ink: Color): Modifier = drawWithCache {
    val minimum = BarMinimum.toPx()
    val full = maxOf(minimum, size.height)
    val top = Offset(0f, size.height - full)
    val baseline = Offset(0f, size.height)
    val gradient = Brush.verticalGradient(listOf(LoopLight.hourTop, LoopLight.hourBase), startY = top.y, endY = size.height)
    val radius = minOf(BarCorner.toPx(), size.width / 2)
    // Clip the lower two corners below the baseline. Keep the top ones round as the bar grows.
    val extended = Size(size.width, full * 2)
    onDrawBehind {
        val elapsed = motion.millis
        val factor = journalBarHeight(size.height, minimum, elapsed, index) / full
        val corner = CornerRadius(radius, radius / factor)
        clipRect(top = top.y) {
            scale(1f, factor, pivot = baseline) {
                if (selected != null) {
                    drawRoundRect(selected, top, extended, corner)
                } else {
                    drawRoundRect(gradient, top, extended, corner)
                    // A translucent wash mixes both opaque gradient stops with the same ink.
                    val light = journalBarShimmer(elapsed, index)
                    if (light > 0f) drawRoundRect(ink, top, extended, corner, alpha = light)
                }
            }
        }
    }
}

internal fun journalBarHeight(height: Float, minimum: Float, elapsed: Long, index: Int): Float =
    maxOf(minimum, height * journalBarRise(elapsed, index))

internal fun journalBarRise(elapsed: Long, index: Int): Float {
    if (elapsed == JournalStill) return 1f
    val fraction = ((elapsed - index * StaggerMillis) / RiseMillis.toFloat()).coerceIn(0f, 1f)
    val remaining = 1f - fraction
    val squared = remaining * remaining
    return 1f - (1f - InitialRise) * squared * squared
}

internal fun journalBarShimmer(elapsed: Long, index: Int): Float {
    val local = shimmerPhase(elapsed, index)
    if (elapsed == JournalStill || local <= 0L || local >= ShimmerWidthMillis) return 0f
    val wave = sin(PI * local / ShimmerWidthMillis)
    return (ShimmerPeak * wave * wave).toFloat()
}

private fun shimmerPhase(elapsed: Long, index: Int): Long =
    (elapsed + ShimmerLeadMillis - index * ShimmerStepMillis) % ShimmerPeriodMillis

/** Sleep through gaps, then sample the first grid tick after movement starts. [JournalStill] ends the clock. */
internal fun journalChartFrameDelay(
    uptime: Long,
    elapsed: Long,
    values: List<Long>,
    highlighted: List<Boolean>,
    tick: Long = JournalBarTickMillis,
): Long {
    if (elapsed == JournalStill) return JournalStill
    var filled = 0
    var riseWait = Long.MAX_VALUE
    var shimmerWait = Long.MAX_VALUE
    for (index in values.indices) {
        if (values[index] <= 0L) continue
        filled++
        val start = index * StaggerMillis
        if (elapsed < start + RiseMillis) {
            riseWait = minOf(riseWait, (start - elapsed).coerceAtLeast(0L))
        }
        if (!highlighted[index]) {
            val phase = shimmerPhase(elapsed, index)
            val wait = when {
                phase < 0L -> -phase
                phase < ShimmerWidthMillis -> 0L
                else -> ShimmerPeriodMillis - phase
            }
            shimmerWait = minOf(shimmerWait, wait)
        }
    }
    val wait = if (filled > 1) minOf(riseWait, shimmerWait) else riseWait
    return if (wait == Long.MAX_VALUE) JournalStill else wait + journalFrameDelay(uptime + wait, tick)
}

private const val InitialRise = 0.04f
private const val RiseMillis = 500L
private const val StaggerMillis = 18L
private const val ShimmerLeadMillis = 500L
private const val ShimmerStepMillis = 95L
private const val ShimmerPeriodMillis = 8_000L
private const val ShimmerWidthMillis = 1_280L
private const val ShimmerPeak = 0.30

private val BarCorner = 3.dp
private val BarMinimum = 3.dp
private val BarShape = RoundedCornerShape(topStart = BarCorner, topEnd = BarCorner)
private const val StubAlpha = 0.2f
