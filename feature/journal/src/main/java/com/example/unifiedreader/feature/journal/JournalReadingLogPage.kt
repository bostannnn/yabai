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
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppFactRow
import com.example.unifiedreader.ui.components.AppGroupLabel
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppStatusPill
import com.example.unifiedreader.ui.components.AppStatusTone
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTimelineGap
import com.example.unifiedreader.ui.components.AppTimelineMark
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

@Composable
internal fun JournalReadingLogRow(
    summary: JournalItemSummary,
    reads: List<JournalRead>,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val now = rememberJournalNowEpochMillis()
    val line = remember(summary, reads, now) { readingLogLine(summary, now, reads) } ?: return
    val row = modifier.semantics {
        if (ShortTimeLabel in line) contentDescription = "Reading log, ${line.spokenJournalTime()}"
    }
    AppSettingsRow("Reading log", row, supporting = line, horizontalInset = 0.dp, onClick = onClick)
}

/** Prepare the sections outside the sheet's lazy list so expansion never depends on which row is visible. */
@Composable
internal fun rememberReadingLogPage(
    page: JournalSheetPage.ReadingLog,
    model: JournalPage,
    onMissing: () -> Unit,
): LazyListScope.() -> Unit {
    val now = rememberJournalNowEpochMillis()
    val log = remember(model, page, now) {
        model.summaries[page.itemId]?.let { journalReadingLog(it, now, model.reads[page.itemId].orEmpty()) }
    }
    if (log == null) {
        if (!LocalAppScreenLeaving.current) {
            val close by rememberUpdatedState(onMissing)
            LaunchedEffect(page) { close() }
        }
        return {}
    }
    var expanded by rememberSaveable(page.itemId) { mutableStateOf(false) }
    return {
        item("book") { LogBook(log, model.covers) }
        if (log.facts.isNotEmpty()) item("facts") {
            val facts = Modifier.padding(top = AppLayout.gridGap)
            val spoken = if (log.facts.any { it.value == ShortTimeLabel }) {
                facts.journalTimeDescription(log.facts.joinToString(", ") { "${it.name} ${it.value}" })
            } else facts
            AppFactRow(log.facts, spoken)
        }
        log.chart?.let { chart -> item("chart") { JournalReadingLogChart(chart) } }
        item("sittings") {
            val heading = Modifier.padding(top = AppLayout.sectionGap, bottom = AppLayout.headingGap)
            AppSectionHeading(if (log.listCount == null) "Progress" else "Sittings", heading, count = log.listCount)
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
            is JournalDaysRow.Trace -> AppBookRowLine(row.line, maxLines = 2)
            is JournalDaysRow.EarlierRead -> AppGroupLabel(
                row.label, Modifier.padding(top = AppLayout.sectionGap).journalTimeDescription(row.label),
            )
            is JournalDaysRow.Mark -> LogFinish(row)
            is JournalDaysRow.Finish -> LogFinish(row.mark)
            is JournalDaysRow.Month -> Unit
        }
    }
}

@Composable
private fun LogFinish(row: JournalDaysRow.Mark) {
    AppTimelineMark(
        text = row.label,
        icon = AppIcons.Check,
        iconTint = LocalLoopColors.current.positive,
        modifier = Modifier.clearAndSetSemantics {
            contentDescription = listOfNotNull(row.label, row.rating?.let(::journalRatingLabel)).joinToString(", ")
        },
    ) {
        row.rating?.let { JournalStars(it) }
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
