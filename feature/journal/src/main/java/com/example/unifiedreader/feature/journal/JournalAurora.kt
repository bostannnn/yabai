package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun JournalWhenYouReadPanel(buckets: List<JournalTimeBucket>, pace: String?, modifier: Modifier = Modifier) {
    val peak = buckets.maxByOrNull { it.totalMillis }?.takeIf { it.totalMillis > 0 } ?: return
    val colors = LocalLoopColors.current
    val light = Brush.linearGradient(listOf(colors.action.copy(alpha = 0.16f), colors.wash, colors.positive.copy(alpha = 0.12f)))
    var details by remember(buckets) { mutableStateOf(false) }
    val total = formatJournalReadingTime(buckets.sumOf { it.totalMillis })
    AppPanel(modifier = modifier.fillMaxWidth(), color = colors.raised, contentColor = colors.onBackground) {
        Column(
            Modifier.fillMaxWidth().then(if (colors.highContrast) Modifier else Modifier.background(light))
                .padding(AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Text("Reading time", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            Text(total, style = MaterialTheme.typography.headlineLarge, color = colors.action, fontWeight = FontWeight.Bold)
            if (!pace.isNullOrBlank()) Text(pace, style = MaterialTheme.typography.bodyMedium)
            JournalSectionHeader("By hour", null) {
                AppTextButton(onClick = { details = true }) { Text("Details") }
            }
            BarChart(
                values = buckets.map { it.totalMillis }, maxValue = peak.totalMillis,
                labels = buckets.map { bucket -> bucket.label.takeIf { bucket.key % 6 == 0 } },
                highlighted = buckets.map { it.key == peak.key }, highlightColor = colors.highlight,
                height = 88.dp, gap = 4.dp, description = journalReadingHoursLabel(buckets),
            )
            JournalValueRow("Peak · ${peak.hourRange()}", formatJournalReadingTime(peak.totalMillis))
        }
    }
    if (details) {
        JournalValuesSheet("By hour", total, buckets.map { it.hourRange() to exactJournalTime(it.totalMillis) }) {
            details = false
        }
    }
}

private const val HoursInDay = 24
private const val ClockBase = 60

private fun JournalTimeBucket.hourRange(): String = "$label:00–${((key + 1) % HoursInDay).toString().padStart(2, '0')}:00"

internal fun exactJournalTime(millis: Long): String {
    val duration = java.time.Duration.ofMillis(millis)
    return "%d:%02d:%02d".format(java.util.Locale.ROOT,
        duration.toHours(), duration.toMinutes() % ClockBase, duration.seconds % ClockBase,
    )
}

@Composable
internal fun JournalChartHeader(title: String, summary: String, rows: () -> List<Pair<String, String>>) {
    var details by remember(title, summary) { mutableStateOf(false) }
    JournalSectionHeader(title, summary) {
        AppTextButton(onClick = { details = true }) { Text("Details") }
    }
    if (details) JournalValuesSheet(title, summary, rows()) { details = false }
}

@Composable
internal fun JournalValuesSheet(title: String, subtitle: String, rows: List<Pair<String, String>>, onClose: () -> Unit) {
    LoopDetailSheet(onDismissRequest = onClose) {
        AppPanelHeader(title, subtitle = subtitle, onClose = { dismiss() })
        LazyColumn(Modifier.weight(1f).padding(horizontal = AppLayout.inset)) {
            itemsIndexed(rows) { _, row -> JournalValueRow(row.first, row.second) }
        }
    }
}

@Composable
private fun JournalValueRow(label: String, value: String) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
        Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
    }
}
