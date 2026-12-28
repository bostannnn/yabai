package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

private const val SecondMillis = 1_000L
private const val MinuteMillis = 60 * SecondMillis
private const val HourMillis = 60 * MinuteMillis

/** The hours chart's scale: its [top], and what its three lines say. */
internal data class JournalHourScale(val top: Long, val ticks: List<String>)

/** The first round scale that holds [peak], so the lines read "4h, 2h, 0" and not "3.7h, 1.8h, 0". */
internal fun journalHourScale(peak: Long): JournalHourScale {
    if (peak < SecondMillis) return JournalHourScale(peak.coerceAtLeast(1L), emptyList())
    val step = RoundSteps.firstOrNull { it * 2 >= peak } ?: ((peak / 2 + HundredHours - 1) / HundredHours * HundredHours)
    return JournalHourScale(step * 2, listOf(shortSpan(step * 2), shortSpan(step), "0"))
}

private const val HundredHours = 100 * HourMillis
private val RoundSteps = listOf(5, 10, 15, 30).map { it * SecondMillis } +
    listOf(1, 2, 5, 10, 15, 30).map { it * MinuteMillis } +
    listOf(1, 2, 3, 5, 10, 15, 20, 30, 50).map { it * HourMillis }

private fun shortSpan(millis: Long): String = when {
    millis % HourMillis == 0L -> "${millis / HourMillis}h"
    millis % MinuteMillis == 0L -> "${millis / MinuteMillis}m"
    else -> "${millis / SecondMillis}s"
}

/** The hour under a finger at [x] on a chart [width] wide; null where there is no chart. */
internal fun journalHourIndex(x: Float, width: Int, count: Int): Int? {
    if (width <= 0 || count <= 0 || x.isNaN()) return null
    return (x / width * count).toInt().coerceIn(0, count - 1)
}

@Composable
internal fun JournalHourlyPlot(buckets: List<JournalTimeBucket>, peak: Long, selected: Int, onHour: (Int) -> Unit) {
    val colors = LocalLoopColors.current
    val height = 96.dp
    val scale = journalHourScale(peak)
    val pick by rememberUpdatedState { x: Float, width: Int ->
        journalHourIndex(x, width, buckets.size)?.let { onHour(buckets[it].key) }
    }
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        if (scale.ticks.isNotEmpty() && LocalDensity.current.fontScale <= LargeFontScale) {
            Column(
                Modifier.height(height).clearAndSetSemantics {},
                verticalArrangement = Arrangement.SpaceBetween,
                horizontalAlignment = Alignment.End,
            ) {
                scale.ticks.forEach { Text(it, style = MaterialTheme.typography.labelSmall, color = colors.muted) }
            }
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            JournalBarChart(
                values = buckets.map { it.totalMillis }, maxValue = scale.top,
                highlighted = buckets.map { it.key == selected }, highlightColor = colors.highlight, hourly = true,
                height = height, gap = 4.dp, description = journalReadingHoursLabel(buckets),
                modifier = Modifier
                    .pointerInput(Unit) { detectTapGestures { pick(it.x, size.width) } }
                    .pointerInput(Unit) { detectHorizontalDragGestures { change, _ -> pick(change.position.x, size.width) } }
                    .drawWithCache {
                        val dash = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 2.dp.toPx()))
                        val levels = floatArrayOf(0f, size.height / 2, size.height)
                        val stroke = 1.dp.toPx()
                        onDrawBehind {
                            for (y in levels) {
                                drawLine(colors.hair, Offset(0f, y), Offset(size.width, y), stroke, pathEffect = dash)
                            }
                        }
                    },
            )
            JournalHourAxis()
        }
    }
}

@Composable
private fun JournalHourAxis() {
    val stride = if (LocalDensity.current.fontScale > LargeFontScale) 12 else 6
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        for (index in 0..HoursInDay step stride) {
            Text(
                "${index.toString().padStart(2, '0')}:00",
                style = MaterialTheme.typography.labelSmall, color = LocalLoopColors.current.muted,
            )
        }
    }
}

private const val HoursInDay = 24
