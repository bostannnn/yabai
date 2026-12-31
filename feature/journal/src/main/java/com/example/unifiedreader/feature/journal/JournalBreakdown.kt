package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal data class JournalValue(val label: String, val amount: Long, val open: (() -> Unit)? = null)

/** The values behind a panel's chart: all of them in the sheet's own chart, the ones with something in them as rows. */
internal class JournalBreakdown(val rows: List<JournalValue>, val pages: Boolean = false, val period: String? = null) {
    val peak = rows.maxOfOrNull { it.amount } ?: 0L
    val total = format(rows.sumOf { it.amount })

    val listed = rows.filter { it.amount > 0L }

    fun format(value: Long) = if (pages) value.toInt().counted("page") else journalTotalDuration(value)

    fun fraction(row: JournalValue) = if (peak == 0L) 0f else row.amount.toFloat() / peak
}

@Composable
internal fun JournalValuesSheet(title: String, data: JournalBreakdown, onClose: () -> Unit) {
    LoopDetailSheet(onDismissRequest = onClose) {
        AppPanelHeader(title, onClose = { dismiss() }, prominent = true)
        LazyColumn(Modifier.weight(1f).padding(horizontal = AppLayout.inset)) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                    data.period?.let {
                        Text(it, style = MaterialTheme.typography.titleMedium, color = LocalLoopColors.current.action)
                    }
                    Text(
                        data.total, Modifier.journalTimeDescription(data.total),
                        style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold,
                    )
                    JournalBarChart(
                        values = data.rows.map { it.amount }, maxValue = data.peak.coerceAtLeast(1L),
                        highlighted = data.rows.map { it.amount == data.peak },
                        highlightColor = LocalLoopColors.current.highlight, height = 72.dp, gap = 4.dp,
                        description = title,
                    )
                }
            }
            items(data.listed) { row ->
                val colors = LocalLoopColors.current
                val isPeak = row.amount == data.peak
                val action = row.open
                val click = if (action == null) Modifier else Modifier.clickable(role = Role.Button) {
                    onClose()
                    action()
                }
                Column(
                    Modifier.fillMaxWidth().then(click).semantics(mergeDescendants = true) {}
                        .padding(vertical = AppLayout.headingGap),
                    verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            if (isPeak) "Peak · ${row.label}" else row.label,
                            Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium,
                        )
                        val amount = data.format(row.amount)
                        Text(
                            amount, Modifier.journalTimeDescription(amount), style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.Bold, color = if (isPeak) colors.highlight else colors.onBackground,
                        )
                        if (action != null) Icon(AppIcons.KeyboardArrowRight, contentDescription = null, tint = colors.muted)
                    }
                    AppProgressBar(
                        fraction = data.fraction(row), modifier = Modifier.fillMaxWidth(),
                        progressColor = if (isPeak) colors.highlight else colors.action, trackColor = colors.hair,
                    )
                }
            }
        }
    }
}

internal fun JournalPeriodOverview.pagesBreakdown(
    bars: List<JournalPagesBar>,
    openDay: (JournalActivityDay) -> Unit,
    openMonth: (Int) -> Unit,
): JournalBreakdown {
    val days = if (period == JournalPeriod.MONTH) activityDays.associateBy { it.dayOfMonth } else emptyMap()
    return JournalBreakdown(bars.mapIndexed { index, bar ->
        val action: (() -> Unit)? = when {
            bar.pages == 0 -> null
            period == JournalPeriod.MONTH -> days[index + 1]?.let { day -> { openDay(day) } }
            else -> ({ openMonth(index) })
        }
        JournalValue(bar.name, bar.pages.toLong(), action)
    }, pages = true, period = if (period == JournalPeriod.MONTH) monthLabel() else yearLabel())
}

internal fun timeBreakdown(buckets: List<JournalTimeBucket>, year: String, openMonth: (Int) -> Unit): JournalBreakdown =
    JournalBreakdown(buckets.map { bucket ->
        val action: (() -> Unit)? = if (bucket.totalMillis > 0) ({ openMonth(bucket.key) }) else null
        JournalValue(longMonthName(bucket.key), bucket.totalMillis, action)
    }, period = year)
