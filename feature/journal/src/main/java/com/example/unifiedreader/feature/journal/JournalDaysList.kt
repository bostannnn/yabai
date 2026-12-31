package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppGroupLabel
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppTimelineGap
import com.example.unifiedreader.ui.components.AppTimelineMark
import com.example.unifiedreader.ui.components.AppTimelineTick
import com.example.unifiedreader.ui.components.AppTimelineTimeWidth
import com.example.unifiedreader.ui.components.LocalAppDockInset
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Keep just this period, and defer its rows until the first visit to Days. */
@Composable
internal fun rememberJournalDays(
    overview: JournalPeriodOverview,
    history: JournalHistory,
    now: Long,
    view: JournalView,
): List<JournalDaysRow>? {
    var rows by remember(overview, history, now) { mutableStateOf<List<JournalDaysRow>?>(null) }
    if (view != JournalView.DAYS) return emptyList()
    if (rows == null) {
        LaunchedEffect(overview, history, now) {
            rows = withContext(Dispatchers.Default) {
                val start = JournalPerfLog.start()
                journalDays(overview, history.snapshot, now, history.reading).also {
                    JournalPerfLog.line { "days rows=${it.size} ms=${JournalPerfLog.elapsed(start)}" }
                }
            }
        }
    }
    return rows
}

@Composable
internal fun JournalDaysList(
    page: JournalPage,
    rows: List<JournalDaysRow>,
    now: Long,
    state: LazyListState,
    modifier: Modifier = Modifier,
) {
    BoxWithConstraints(modifier) {
        val bottom = AppLayout.contentBottom + LocalAppDockInset.current
        if (rows.isEmpty()) {
            DaysCalendar(page, rows, now, state, Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = bottom))
            return@BoxWithConstraints
        }
        val wide = journalWide(maxWidth, currentAppWindowHeight(), LocalDensity.current.fontScale)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
            LazyColumn(
                state = state, modifier = Modifier.weight(1f).fillMaxHeight(),
                contentPadding = PaddingValues(bottom = bottom),
            ) {
                itemsIndexed(rows, key = { _, row -> row.key }, contentType = { _, row -> row::class }) { index, row ->
                    val before = rows.getOrNull(index - 1)
                    when (row) {
                        is JournalDaysRow.Month -> AppSectionHeading(
                            row.label, if (before == null) Modifier else Modifier.padding(top = AppLayout.sectionGap),
                        )
                        is JournalDaysRow.Day -> JournalDayHeading(row, before)
                        is JournalDaysRow.Sitting -> SittingRow(row, page)
                        is JournalDaysRow.Finish -> FinishRow(row, page)
                        is JournalDaysRow.Trace -> TraceRow(row, page)
                        is JournalDaysRow.EarlierRead -> AppGroupLabel(row.label)
                        is JournalDaysRow.Mark -> MarkRow(row, page)
                        is JournalDaysRow.Gap -> AppTimelineGap(row.label, Modifier.padding(top = AppLayout.gridGap))
                    }
                }
            }
            if (wide) {
                // In a short window the panel can be scrolled independently to reach its last week.
                DaysCalendar(page, rows, now, state, Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(bottom = bottom))
            }
        }
    }
}

@Composable
private fun DaysCalendar(
    page: JournalPage,
    rows: List<JournalDaysRow>,
    now: Long,
    state: LazyListState,
    modifier: Modifier = Modifier,
) {
    val overview = page.overview
    val summary = remember(overview, page.daysRead, now) { overview.summary(now, page.daysRead) }
    if (page.month) {
        val indices = remember(rows) { rows.dayIndices() }
        val scope = rememberCoroutineScope()
        JournalMonthReadingDaysPanel(
            overview, summary, now, modifier = modifier,
            onDaySelected = { day -> indices.selectDay(day, page.openDay) { index -> scope.launch { state.scrollToItem(index) } } },
        )
    } else {
        JournalYearReadingDaysPanel(overview, summary, onMonthSelected = page.openMonth, modifier = modifier)
    }
}

@Composable
internal fun JournalDayHeading(row: JournalDaysRow.Day, before: JournalDaysRow?, modifier: Modifier = Modifier) {
    val top = when (before) {
        null -> 0.dp
        is JournalDaysRow.Month -> AppLayout.headingGap
        else -> AppLayout.sectionGap
    }
    Row(
        modifier.fillMaxWidth().padding(top = top, bottom = AppLayout.headingGap)
            .semantics(mergeDescendants = true) { heading() },
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        AppGroupLabel(row.label, Modifier.weight(1f).alignByBaseline())
        row.duration?.let { Text(it, Modifier.alignByBaseline().journalTimeDescription(it), style = MaterialTheme.typography.labelMedium) }
    }
}

@Composable
private fun SittingRow(row: JournalDaysRow.Sitting, page: JournalPage) {
    val openLog = { page.open(JournalSheetPage.ReadingLog(row.summary.item.itemId)) }
    val source = LocalJournalSourceLabels.current.rows[row.summary.item.itemId]
    val largeText = LocalDensity.current.fontScale >= TrailingBelowScale
    val duration = @Composable {
        Text(row.duration, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
    }
    Column {
        AppDivider()
        AppBookRow(
            title = row.title, titleMaxLines = 2,
            modifier = Modifier.clearAndSetSemantics {
                contentDescription = listOfNotNull(row.description, source).joinToString(", ")
                onClick {
                    openLog()
                    true
                }
            },
            leading = {
                Text(
                    modifier = Modifier.widthIn(min = AppTimelineTimeWidth), textAlign = TextAlign.Center,
                    text = row.time, maxLines = 1, style = MaterialTheme.typography.labelMedium.copy(fontFeatureSettings = "tnum"),
                    color = LocalLoopColors.current.muted, fontWeight = FontWeight.Bold,
                )
            },
            cover = { page.covers.Cover(row.summary, Modifier.width(AppBookRowDefaults.coverWidth)) },
            supporting = {
                JournalSourceLine(row.summary)
                row.line?.let { AppBookRowLine(it, maxLines = 2) }
                if (largeText) duration()
            },
            trailing = { if (!largeText) duration() },
            onClick = openLog,
        )
    }
}

@Composable
private fun FinishRow(row: JournalDaysRow.Finish, page: JournalPage) {
    val openItem = { page.open(JournalSheetPage.Item(row.mark.itemId)) }
    val source = LocalJournalSourceLabels.current.rows[row.mark.itemId]
    val largeText = LocalDensity.current.fontScale >= TrailingBelowScale
    Column {
        AppDivider()
        AppBookRow(
            title = row.summary.daysTitle(), titleMaxLines = 2,
            modifier = Modifier.clearAndSetSemantics {
                role = Role.Button
                contentDescription = listOfNotNull(row.description, source).joinToString(", ")
                onClick {
                    openItem()
                    true
                }
            },
            leading = { AppTimelineTick() },
            cover = { page.covers.Cover(row.summary, Modifier.width(AppBookRowDefaults.coverWidth)) },
            supporting = {
                JournalSourceLine(row.summary)
                AppBookRowLine("Finished", maxLines = 2)
                if (largeText) row.mark.rating?.let { JournalStars(it) }
            },
            trailing = { if (!largeText) row.mark.rating?.let { JournalStars(it) } },
            onClick = openItem,
        )
    }
}

@Composable
private fun TraceRow(row: JournalDaysRow.Trace, page: JournalPage) {
    Column {
        AppDivider()
        AppBookRow(
            title = row.summary.daysTitle(), titleMaxLines = 2,
            leading = { Spacer(Modifier.width(MarkTimeInset)) },
            cover = { page.covers.Cover(row.summary, Modifier.width(AppBookRowDefaults.coverWidth)) },
            supporting = {
                JournalSourceLine(row.summary)
                AppBookRowLine(row.line, maxLines = 2)
            },
            onClick = { row.openLog(page.open) },
        )
    }
}

@Composable
private fun MarkRow(row: JournalDaysRow.Mark, page: JournalPage) {
    val colors = LocalLoopColors.current
    val label = listOfNotNull(row.label, LocalJournalSourceLabels.current.rows[row.itemId]).joinToString(" · ")
    Column {
        AppDivider()
        AppTimelineMark(
            text = label,
            icon = if (row.finished) AppIcons.Check else AppIcons.MenuBook,
            iconTint = if (row.finished) colors.positive else colors.muted,
            indent = MarkTimeInset + AppBookRowDefaults.coverGap,
            modifier = Modifier.semantics {
                row.rating?.let { contentDescription = "$label, ${journalRatingLabel(it)}" }
            },
            onClick = { page.open(JournalSheetPage.Item(row.itemId)) },
        ) {
            row.rating?.let { JournalStars(it) }
        }
    }
}

private const val TrailingBelowScale = 1.3f
private val MarkTimeInset = 44.dp
