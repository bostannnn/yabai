package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.util.Locale

private const val LargeFontScale = 1.25f
private const val SecondMillis = 1_000L
private const val MinuteMillis = 60 * SecondMillis
private const val HourMillis = 60 * MinuteMillis

internal fun journalHourTicks(peak: Long): List<String> {
    if (peak < SecondMillis) return emptyList()
    val (unit, suffix) = when {
        peak >= HourMillis -> HourMillis to "h"
        peak >= MinuteMillis -> MinuteMillis to "m"
        else -> SecondMillis to "s"
    }
    val top = peak.toDouble() / unit
    fun label(value: Double) = "%.1f".format(Locale.ROOT, value).removeSuffix(".0") + suffix
    return listOf(label(top), label(top / 2), "0")
}

@Composable
internal fun JournalHourlyPlot(buckets: List<JournalTimeBucket>, peak: Long, selected: Int) {
    val colors = LocalLoopColors.current
    val height = 88.dp
    val ticks = journalHourTicks(peak)
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        if (ticks.isNotEmpty() && LocalDensity.current.fontScale <= LargeFontScale) {
            Column(
                Modifier.height(height).clearAndSetSemantics {},
                verticalArrangement = Arrangement.SpaceBetween,
                horizontalAlignment = Alignment.End,
            ) {
                ticks.forEach { Text(it, style = MaterialTheme.typography.labelSmall) }
            }
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            BarChart(
                values = buckets.map { it.totalMillis }, maxValue = peak,
                labels = emptyList(),
                highlighted = buckets.map { it.key == selected }, highlightColor = colors.journalPeak, hourly = true,
                height = height, gap = 4.dp, description = journalReadingHoursLabel(buckets),
                modifier = Modifier.drawBehind {
                    val dash = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 2.dp.toPx()))
                    for (y in listOf(0f, size.height / 2, size.height)) {
                        drawLine(colors.hair, Offset(0f, y), Offset(size.width, y), 1.dp.toPx(), pathEffect = dash)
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
            Text("${index.toString().padStart(2, '0')}:00", style = MaterialTheme.typography.labelSmall)
        }
    }
}

private const val HoursInDay = 24
