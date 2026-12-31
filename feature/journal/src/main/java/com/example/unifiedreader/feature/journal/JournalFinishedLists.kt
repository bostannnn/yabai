package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.bookCountLabel
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import com.example.unifiedreader.ui.theme.LoopType
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListCover
import com.example.unifiedreader.ui.components.AppTextButton
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit

/** A list read to the end, as the journal keeps it; the list itself may be gone. [books] are the ones still in the library, in its order. */
data class JournalFinishedList(
    val id: String,
    val name: String,
    val startedAtEpochMillis: Long,
    val finishedAtEpochMillis: Long,
    val bookCount: Int,
    val seriesCount: Int,
    val readMillis: Long,
    val books: List<ReadableItem>,
    val itemIds: List<String> = books.map(ReadableItem::id),
)

/** Draws a book's cover filling the modifier it is given. */
typealias JournalListCover = @Composable (item: ReadableItem, modifier: Modifier) -> Unit

/** The period's finished lists: a row each, its mosaic, its name and what it took. */
@Composable
internal fun JournalFinishedListsPanel(
    lists: List<JournalFinishedList>,
    periodName: String,
    cover: JournalListCover,
    modifier: Modifier = Modifier,
) {
    if (lists.isEmpty()) return
    var selectedId by remember { mutableStateOf<String?>(null) }
    // A journal record outlives its list. Reopening its summary never mutates the source.
    lists.firstOrNull { it.id == selectedId }?.let { selected ->
        JournalListFinishedDialog(selected, cover, onDeleteList = null, onDone = { selectedId = null })
    }
    JournalPanel(light = LoopLight.finished, modifier = modifier) {
        JournalPanelTitle("Lists finished", line = "${lists.size} in $periodName")
        Column(
            modifier = Modifier.padding(top = AppLayout.gridGap),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            lists.forEach { list ->
                Row(
                    modifier = Modifier.clickable { selectedId = list.id },
                    horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(modifier = Modifier.width(56.dp)) {
                        AppListCover(count = list.books.size.coerceAtMost(4)) { index, cellModifier -> cover(list.books[index], cellModifier) }
                    }
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = list.name,
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        val figures = list.figuresLine()
                        Text(
                            text = figures, modifier = Modifier.journalTimeDescription(figures),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        Text(
                            text = list.datesLine(System.currentTimeMillis()),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }
    }
}

/**
 * The card over Finished when a list is read to the end: its mosaic and name, when it was started
 * and finished, four figures and where the journal keeps it. [onDeleteList] is null
 * once the list is gone.
 */
@Composable
fun JournalListFinishedDialog(
    list: JournalFinishedList,
    cover: JournalListCover,
    onDeleteList: (() -> Unit)?,
    onDone: () -> Unit,
) {
    val colors = LocalLoopColors.current
    LoopDetailSheet(onDismissRequest = onDone) {
        AppPanelHeader("List finished", prominent = true, onClose = { dismiss() })
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false)
                .verticalScroll(rememberScrollState()).padding(horizontal = AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            if (list.books.isNotEmpty()) {
                Box(Modifier.width(116.dp).align(Alignment.CenterHorizontally)) {
                    AppListCover(count = list.books.size.coerceAtMost(4)) { index, cell -> cover(list.books[index], cell) }
                }
            }
            Text(list.name, style = LoopType.title)
            Text(list.datesLine(System.currentTimeMillis()), color = colors.muted)
            list.figures().forEach { (value, label) ->
                AppDivider(color = colors.hair)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(if (label == "read") "Reading time" else label.replaceFirstChar(Char::uppercase), Modifier.weight(1f))
                    Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                }
            }
            Text(
                text = "Saved in your journal for ${monthName(list.finishedAtEpochMillis)}.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            if (onDeleteList != null) {
                AppTextButton(onClick = onDeleteList, contentPadding = AppButtonDefaults.flushTextPadding) {
                    Text("Delete the list", color = colors.danger)
                }
            }
        }
        LoopPrimaryAction("Done", AppIcons.Check, { dismiss() }, Modifier.padding(AppLayout.inset))
    }
}

/** "14 books · 4 series · 9 h 20 min read". */
internal fun JournalFinishedList.figuresLine(): String = listOfNotNull(
    bookCountLabel(bookCount),
    seriesCount.takeIf { it > 0 }?.let { if (it == 1) "1 series" else "$it series" },
    readMillis.takeIf { it > 0 }?.let { "${formatJournalReadingTime(it)} read" },
).joinToString(" · ")

/** The card's four figures: books, series, time read and days, value over label. */
internal fun JournalFinishedList.figures(): List<Pair<String, String>> = listOf(
    bookCount.toString() to bookCountLabel(bookCount, formatNumber = null),
    seriesCount.toString() to "series",
    (if (readMillis < 60_000L) "–" else formatJournalReadingTime(readMillis)) to "read",
    days().toString() to if (days() == 1L) "day" else "days",
)

/** "Started 19 Oct · finished today". */
internal fun JournalFinishedList.datesLine(nowEpochMillis: Long, zone: ZoneId = ZoneId.systemDefault()): String {
    val started = Instant.ofEpochMilli(startedAtEpochMillis).atZone(zone).toLocalDate()
    val finished = Instant.ofEpochMilli(finishedAtEpochMillis).atZone(zone).toLocalDate()
    val today = Instant.ofEpochMilli(nowEpochMillis).atZone(zone).toLocalDate()
    val day = DateTimeFormatter.ofPattern("d MMM")
    val finishedText = when (finished) {
        today -> "finished today"
        today.minusDays(1) -> "finished yesterday"
        else -> "finished ${finished.format(day)}"
    }
    return if (started == finished) finishedText.replaceFirstChar(Char::uppercase) else "Started ${started.format(day)} · $finishedText"
}

/** Days from the first day read to the last, both counted. */
internal fun JournalFinishedList.days(zone: ZoneId = ZoneId.systemDefault()): Long {
    val started = Instant.ofEpochMilli(startedAtEpochMillis).atZone(zone).toLocalDate()
    val finished = Instant.ofEpochMilli(finishedAtEpochMillis).atZone(zone).toLocalDate()
    return ChronoUnit.DAYS.between(started, finished).coerceAtLeast(0) + 1
}

private fun monthName(epochMillis: Long): String =
    Instant.ofEpochMilli(epochMillis).atZone(ZoneId.systemDefault()).format(DateTimeFormatter.ofPattern("MMMM"))
