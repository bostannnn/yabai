package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryPileSeries
import com.example.unifiedreader.feature.library.libraryPileOrder
import com.example.unifiedreader.feature.library.librarySeriesNextIssue
import com.example.unifiedreader.feature.library.readingStatus

/**
 * What lies on the library's pile: every book in progress, and one issue for each series, the one being read or else
 * the next one. The book, or the series, read last comes first. [seriesByItemId] holds the whole series of an issue.
 */
internal fun libraryPileEntries(
    continueReading: List<ContinueReadingShelfItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    seriesByItemId: Map<String, List<ReadableItem>>,
): List<LibraryPileEntry> {
    val entries = continueReading.filterNot { it.item.id in seriesByItemId }.map { shelf ->
        LibraryPileEntry(shelf.item, shelf.progress, shelf.progress.lastReadAtEpochMillis)
    }
    // From the series themselves, not from the shelves: a next issue left on its first page is on neither of them.
    val series = seriesByItemId.values.distinctBy { it.first().id }.mapNotNull { issues ->
        val front = librarySeriesNextIssue(issues, progressByItemId)?.item ?: return@mapNotNull null
        val group = issues.around(front, progressByItemId)
        LibraryPileEntry(front, progressByItemId[front.id], group.savedAtEpochMillis.max(), group)
    }
    return (entries + series).sortedWith(libraryPileOrder).distinctBy { it.item.id }
}

private fun List<ReadableItem>.around(item: ReadableItem, progressByItemId: Map<String, ItemProgressSummary>) = LibraryPileSeries(
    read = map { issue ->
        val progress = progressByItemId[issue.id]
        if (progress?.readingStatus() == LibraryReadingStatus.FINISHED) 1f else progress?.fraction?.coerceIn(0f, 1f) ?: 0f
    },
    index = indexOfFirst { it.id == item.id },
    itemIds = map { it.id },
    savedAtEpochMillis = map { progressByItemId[it.id]?.lastReadAtEpochMillis ?: 0L },
    readingByLibrary = buildMap<String, Pair<ReadableItem, ItemProgressSummary>> {
        for (issue in this@around) {
            if (issue.libraryId == item.libraryId) continue
            val progress = progressByItemId[issue.id]
            if (progress != null && progress.readingStatus() == LibraryReadingStatus.IN_PROGRESS) {
                val previous = get(issue.libraryId)?.second
                if (previous == null || progress.lastReadAtEpochMillis > previous.lastReadAtEpochMillis) {
                    put(issue.libraryId, issue to progress)
                }
            }
        }
    },
)
