package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryPileMost
import com.example.unifiedreader.feature.library.LibraryPileSeries
import com.example.unifiedreader.feature.library.librarySeriesFront
import com.example.unifiedreader.feature.library.readingStatus
import kotlin.math.max

/**
 * What lies on the library's pile: every book in progress, and one issue for each series, the one being read or else
 * the next one. The book, or the series, read last comes first. [seriesByItemId] holds the whole series of an issue.
 */
internal fun libraryPileEntries(
    continueReading: List<ContinueReadingShelfItem>,
    nextInSeries: List<NextInSeriesShelfItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    seriesByItemId: Map<String, List<ReadableItem>>,
): List<LibraryPileEntry> {
    val keyOf = { item: ReadableItem -> seriesByItemId[item.id]?.first()?.id ?: item.id }
    val entries = LinkedHashMap<String, LibraryPileEntry>()
    // Read last first, so the first issue of a series is the one to keep.
    continueReading.forEach { shelf ->
        entries.getOrPut(keyOf(shelf.item)) { LibraryPileEntry(shelf.item, shelf.progress, shelf.progress.lastReadAtEpochMillis) }
    }
    nextInSeries.forEach { shelf ->
        val key = keyOf(shelf.item)
        val reading = entries[key]
        entries[key] = reading?.copy(lastReadAtEpochMillis = max(reading.lastReadAtEpochMillis, shelf.lastActivityAtEpochMillis))
            ?: LibraryPileEntry(shelf.item, progressByItemId[shelf.item.id], shelf.lastActivityAtEpochMillis)
    }
    return entries.values
        .sortedByDescending(LibraryPileEntry::lastReadAtEpochMillis)
        .asSequence()
        .mapNotNull { entry ->
            val issues = seriesByItemId[entry.item.id]
            if (issues == null) entry else entry.ofSeries(issues, progressByItemId)
        }
        .take(LibraryPileMost)
        .toList()
}

/** The issue the series' stack and its page show in front. A series that was only opened doesn't lie on the pile. */
private fun LibraryPileEntry.ofSeries(issues: List<ReadableItem>, progress: Map<String, ItemProgressSummary>): LibraryPileEntry? {
    if (issues.all { progress[it.id].readingStatus() == LibraryReadingStatus.NOT_STARTED }) return null
    val front = librarySeriesFront(issues, progress)
    return copy(item = front, progress = progress[front.id], series = issues.around(front, progress))
}

private fun List<ReadableItem>.around(item: ReadableItem, progressByItemId: Map<String, ItemProgressSummary>) = LibraryPileSeries(
    read = map { issue ->
        val progress = progressByItemId[issue.id]
        if (progress?.readingStatus() == LibraryReadingStatus.FINISHED) 1f else progress?.fraction?.coerceIn(0f, 1f) ?: 0f
    },
    index = indexOfFirst { it.id == item.id },
)
