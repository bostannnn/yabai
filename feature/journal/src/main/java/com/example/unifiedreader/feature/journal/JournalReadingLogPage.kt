package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppFactRow
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppStatusPill
import com.example.unifiedreader.ui.components.AppStatusTone
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTimelineGap
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

@Composable
internal fun JournalReadingLogRow(summary: JournalItemSummary, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val now = rememberJournalNowEpochMillis()
    val line = remember(summary, now) { readingLogLine(summary, now) } ?: return
    AppSettingsRow("Reading log", modifier, supporting = line, horizontalInset = 0.dp, onClick = onClick)
}

/** Prepare the sections outside the sheet's lazy list so expansion never depends on which row is visible. */
@Composable
internal fun rememberReadingLogPage(
    page: JournalSheetPage.ReadingLog,
    summaries: List<JournalItemSummary>,
    covers: JournalCovers,
    onMissing: () -> Unit,
): LazyListScope.() -> Unit {
    val now = rememberJournalNowEpochMillis()
    val summary = remember(summaries, page) { summaries.firstOrNull { it.item.itemId == page.itemId } }
    val log = remember(summary, now) { summary?.let { journalReadingLog(it, now) } }
    if (log == null) {
        if (!LocalAppScreenLeaving.current) {
            val close by rememberUpdatedState(onMissing)
            LaunchedEffect(page) { close() }
        }
        return {}
    }
    var expanded by rememberSaveable(page.itemId) { mutableStateOf(false) }
    return {
        item("book") { LogBook(log, covers) }
        item("facts") { AppFactRow(log.facts, Modifier.padding(top = AppLayout.gridGap)) }
        log.chart?.let { chart -> item("chart") { JournalReadingLogChart(chart) } }
        // Reads will go between the chart and Sittings.
        item("sittings") {
            AppSectionHeading("Sittings", Modifier.padding(top = AppLayout.sectionGap, bottom = AppLayout.headingGap), count = log.count)
        }
        logSittings(if (expanded) log.rows else log.preview)
        if (!expanded) log.earlier?.let { label ->
            item("earlier") { AppTextButton(onClick = { expanded = true }) { Text(label) } }
        }
        // A future bottom action row follows the sittings and their expansion control.
    }
}

@Composable
private fun LogBook(log: JournalReadingLogModel, covers: JournalCovers) {
    AppBookRow(
        title = log.title,
        titleStyle = LoopType.title.copy(fontSize = 23.sp, lineHeight = 25.sp),
        titleMaxLines = 2,
        contentPadding = PaddingValues(top = AppLayout.headingGap),
        cover = { covers.Cover(log.summary, Modifier.width(LogCoverWidth)) },
        supporting = {
            JournalSourceLine(log.summary, header = true)
            log.author?.let { AppBookRowLine(it, maxLines = 2) }
            AppStatusPill(
                log.state, AppStatusTone.Good,
                modifier = Modifier.clearAndSetSemantics { contentDescription = log.state },
                ink = if (log.finished) null else LocalLoopColors.current.action,
            )
        },
    )
}

private fun LazyListScope.logSittings(rows: List<JournalDaysRow>) {
    itemsIndexed(rows, key = { _, row -> row.key }, contentType = { _, row -> row::class }) { index, row ->
        when (row) {
            is JournalDaysRow.Day -> JournalDayHeading(row, rows.getOrNull(index - 1))
            is JournalDaysRow.Gap -> AppTimelineGap(row.label, Modifier.padding(top = AppLayout.gridGap))
            is JournalDaysRow.Sitting -> LogSitting(row)
            is JournalDaysRow.Mark, is JournalDaysRow.Month -> Unit
        }
    }
}

@Composable
private fun LogSitting(row: JournalDaysRow.Sitting) {
    val style = MaterialTheme.typography.labelMedium.copy(fontFeatureSettings = "tnum")
    Column(Modifier.clearAndSetSemantics { contentDescription = row.description }) {
        AppDivider()
        Row(
            Modifier.fillMaxWidth().padding(vertical = AppLayout.headingGap),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(row.time, style = style)
            Text(
                row.line.orEmpty(), Modifier.weight(1f), style = style,
                textAlign = TextAlign.Center, color = LocalLoopColors.current.muted,
            )
            Text(row.duration, style = style, fontWeight = FontWeight.Bold)
        }
    }
}

private val LogCoverWidth = 58.dp
