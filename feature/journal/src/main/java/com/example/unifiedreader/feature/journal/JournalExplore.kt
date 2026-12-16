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
import androidx.compose.runtime.remember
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
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopViewTab

@Composable
internal fun JournalExploreActions(overview: JournalPeriodOverview, open: (JournalSheetPage) -> Unit) {
    val hasTime = remember(overview) {
        val reading = overview.whatYouRead()
        (reading.read + reading.opened).any { it.readingMillis > 0 }
    }
    Row(Modifier.horizontalScroll(rememberScrollState())) {
        if (hasTime) {
            AppTextButton(onClick = { open(JournalSheetPage.ReadingTime) }) { Text("Time by title") }
        }
        if (overview.allRatingsSummary() != null) {
            AppTextButton(onClick = { open(JournalSheetPage.Stacks) }) { Text("Stacks") }
        }
        if (overview.showsMostRead) {
            val groups = remember(overview) { journalMostReadGroups(overview.topFacets, overview.mediaByItemId()) }
            groups.firstOrNull()?.let { group ->
                AppTextButton(onClick = { open(JournalSheetPage.AllNames(group)) }) { Text("By category") }
            }
        }
    }
}

internal fun LazyListScope.readingTimeRows(
    overview: JournalPeriodOverview,
    provider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    visible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    open: (String) -> Unit,
) {
    val reading = overview.whatYouRead()
    val timed = (reading.read + reading.opened).filter { it.readingMillis > 0 }.sortedByDescending { it.readingMillis }
    val total = timed.sumOf { it.readingMillis }
    item { Text(journalOverviewDuration(total), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold) }
    timed.groupBy { it.summary.item.itemKind }.toSortedMap().forEach { (kind, titles) ->
        val label = if (kind == ReadableItemKind.COMIC) "Comics" else "Books"
        val subtotal = titles.sumOf { it.readingMillis }
        item {
            Column(Modifier.padding(vertical = AppLayout.gridGap), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(label, Modifier.weight(1f), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                    Text(journalOverviewDuration(subtotal), style = MaterialTheme.typography.titleMedium)
                }
                AppProgressBar(fraction = subtotal.toFloat() / total, modifier = Modifier.fillMaxWidth())
            }
        }
        items(titles, key = { it.summary.item.itemId }) { title ->
            Column {
                JournalSheetBookRow(
                    title.summary, title.summary.item.format.name, false, provider, visible,
                    duration = journalOverviewDuration(title.readingMillis),
                ) { open(title.summary.item.itemId) }
                AppDivider()
            }
        }
    }
}

internal fun LazyListScope.ratingStacks(
    overview: JournalPeriodOverview,
    provider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    visible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    open: (String) -> Unit,
) {
    val groups = overview.browserTitles(null).groupBy { it.summary.entry?.rating }
    overview.allRatingsSummary()?.let { summary ->
        item { Text("${formatJournalAverage(summary.average)} ★ Average", style = MaterialTheme.typography.headlineLarge) }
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
                        JournalCoverArt(
                            book.item,
                            Modifier.size(44.dp, 66.dp)
                                .semantics { contentDescription = book.item.displayTitle }
                                .clickable { open(book.item.itemId) },
                            book.catalogItem,
                            coverImageUrlProvider = provider,
                            onCoverVisible = visible,
                        )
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
