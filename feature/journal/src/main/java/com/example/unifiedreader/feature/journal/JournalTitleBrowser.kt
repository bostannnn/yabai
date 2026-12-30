package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopViewTab

/** Share the period computation with What you read, including opened and externally finished titles. */
internal fun JournalPeriodOverview.browserTitles(
    waitingOnly: Boolean?,
    reading: JournalWhatYouRead = whatYouRead(),
): List<JournalReadItem> {
    val all = reading.read + reading.opened
    if (waitingOnly == null) {
        return all.filter { it.summary.entry?.rating != null }.sortedByDescending { it.summary.entry?.rating }
    }
    val byId = all.associateBy { it.summary.item.itemId }
    val items = if (waitingOnly) finishedItemsNeedingRating(this) else finishedItems
    return items.mapNotNull { byId[it.item.itemId] }
}

/** "3 h 50 min · 5 days · Finished 7 Dec", without the time where it stands at the row's end. */
internal fun JournalReadItem.browserLine(withTime: Boolean = true): String = listOfNotNull(
    readingMillis.takeIf { it > 0 && withTime }?.let(::formatJournalMinutes),
    readingDays.takeIf { it > 0 }?.counted("day"),
    finishedAtEpochMillis?.let { "Finished ${formatShortDate(it)}" },
).joinToString(" · ")

internal data class JournalTitleBrowser(val waitingOnly: Boolean?, val titles: List<JournalReadItem>)

internal fun JournalPage.titleBrowser(page: JournalSheetPage): JournalTitleBrowser {
    val waiting = (page as? JournalSheetPage.Finished)?.waitingOnly
    val titles = when {
        waiting == true -> waitingTitles
        waiting == false -> finishedTitles
        page == JournalSheetPage.Ratings -> ratedTitles
        else -> emptyList()
    }
    return JournalTitleBrowser(waiting, titles)
}

internal fun LazyListScope.journalTitleBrowser(
    browser: JournalTitleBrowser,
    onTab: (Boolean) -> Unit,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onOpenItem: (String) -> Unit,
) {
    val (waitingOnly, titles) = browser
    if (waitingOnly != null) {
        item {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                LoopViewTab("Finished", selected = !waitingOnly, onClick = { onTab(false) })
                LoopViewTab("Waiting for a rating", selected = waitingOnly, onClick = { onTab(true) })
            }
        }
    }
    if (titles.isEmpty()) {
        item {
            Text(
                if (waitingOnly == true) "All caught up" else "No titles in this period",
                style = MaterialTheme.typography.titleMedium,
            )
        }
    }
    items(titles, key = { it.summary.item.itemId }) { item ->
        JournalSheetBookRow(
            summary = item.summary, line = item.browserLine(), showRate = true,
            coverImageUrlProvider = coverImageUrlProvider, onCoverVisible = onCoverVisible,
            onClick = { onOpenItem(item.summary.item.itemId) },
        )
    }
}

internal fun finishedItemsNeedingRating(
    overview: JournalPeriodOverview,
): List<JournalItemSummary> = overview.finishedItems.filter { summary -> summary.entry?.rating == null }
