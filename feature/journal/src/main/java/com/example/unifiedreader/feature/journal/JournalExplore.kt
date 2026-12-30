package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.LoopViewTab

/**
 * Everything read in the period, behind What you read: the time in all, books and comics apart with their
 * share of it, and last the ones only opened for a moment. Reading done on another device counts its pages.
 */
internal fun LazyListScope.readingTimeRows(
    overview: JournalPeriodOverview,
    provider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    visible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    open: (String) -> Unit,
) {
    val reading = overview.whatYouRead()
    val all = reading.read + reading.opened
    val total = all.sumOf(JournalReadItem::readingMillis)
    if (total > 0L) {
        item { Text(journalOverviewDuration(total), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold) }
    }
    val rows = { titles: List<JournalReadItem> ->
        items(titles, key = { it.summary.item.itemId }) { title ->
            Column {
                JournalSheetBookRow(
                    title.summary, title.browserLine(withTime = false), false, provider, visible, duration = title.amount(),
                ) { open(title.summary.item.itemId) }
                AppDivider()
            }
        }
    }
    val kinds = reading.read.groupBy { it.summary.item.itemKind }.toSortedMap()
    kinds.forEach { (kind, titles) ->
        val subtotal = all.filter { it.summary.item.itemKind == kind }.sumOf(JournalReadItem::readingMillis)
        // One kind alone has nothing to be told apart from.
        if (kinds.size > 1) item { BrowserGroup(if (kind == ReadableItemKind.COMIC) "Comics" else "Books", subtotal, total) }
        rows(titles)
    }
    if (reading.opened.isNotEmpty()) {
        item { BrowserGroup("Opened for a minute or two", 0L, 0L) }
        rows(reading.opened)
    }
}

@Composable
private fun BrowserGroup(label: String, millis: Long, total: Long) {
    Column(Modifier.padding(vertical = AppLayout.gridGap), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(label, Modifier.weight(1f), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            if (millis > 0L) Text(journalOverviewDuration(millis), style = MaterialTheme.typography.titleMedium)
        }
        if (millis > 0L) AppProgressBar(fraction = millis.toFloat() / total, modifier = Modifier.fillMaxWidth())
    }
}

internal fun LazyListScope.ratingStacks(
    overview: JournalPeriodOverview,
    provider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    visible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    open: (String) -> Unit,
) {
    val groups = overview.browserTitles(null).groupBy { it.summary.entry?.rating }
    overview.ratings()?.takeIf { it.count > 0 }?.let { ratings ->
        item { Text("${formatJournalAverage(ratings.average)} ★ Average", style = MaterialTheme.typography.headlineLarge) }
    }
    groups.forEach { (rating, books) ->
        if (rating != null) item {
            Row(
                Modifier.padding(vertical = AppLayout.headingGap),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap), verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("${rating / 2.0} ★", style = MaterialTheme.typography.titleLarge)
                Row(Modifier.weight(1f).horizontalScroll(rememberScrollState())) {
                    books.forEach { title ->
                        val book = title.summary
                        Column(
                            Modifier.clickable { open(book.item.itemId) },
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            JournalCoverArt(
                                book.item, Modifier.size(44.dp, 66.dp).semantics { contentDescription = book.daysTitle() },
                                book.catalogItem, coverImageUrlProvider = provider, onCoverVisible = visible,
                            )
                            JournalSourceLine(book)
                        }
                    }
                }
                Text(books.size.toString(), style = MaterialTheme.typography.titleMedium)
            }
        }
    }
}

@Composable
internal fun JournalCategoryTabs(
    groups: List<JournalMostReadGroup>,
    current: JournalMostReadGroup,
    select: (JournalMostReadGroup) -> Unit,
) {
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        groups.forEach { group ->
            LoopViewTab(group.title, selected = group.title == current.title, onClick = { select(group) })
        }
    }
}
