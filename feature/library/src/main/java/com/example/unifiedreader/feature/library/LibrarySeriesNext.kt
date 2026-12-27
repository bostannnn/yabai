package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem

/** The issue a series' reading card offers: the one being read, or the next one to start. */
data class LibrarySeriesNext(
    val item: ReadableItem,
    val inProgress: Boolean,
)

/**
 * The issue to read next in a series whose [issues] are in reading order: the most recently read
 * issue that is in progress; otherwise the first one after the last finished. An issue that was
 * only opened is not started. None for an untouched or fully finished series.
 */
fun librarySeriesNextIssue(
    issues: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
): LibrarySeriesNext? {
    issues
        .filter { issue -> progressByItemId[issue.id].readingStatus() == LibraryReadingStatus.IN_PROGRESS }
        .maxByOrNull { issue -> progressByItemId.getValue(issue.id).lastReadAtEpochMillis }
        ?.let { reading -> return LibrarySeriesNext(reading, inProgress = true) }
    val lastFinished = issues.indexOfLast { issue -> progressByItemId[issue.id]?.isComplete == true }
    return if (lastFinished < 0) null else issues
        .drop(lastFinished + 1)
        .firstOrNull { issue -> progressByItemId[issue.id]?.isComplete != true }
        ?.let { next -> LibrarySeriesNext(next, inProgress = false) }
}

/** The issue a series shows first, on its stack and on every pile: the next one, else a gap, and the first once all are read. */
fun librarySeriesFront(issues: List<ReadableItem>, progressByItemId: Map<String, ItemProgressSummary>): ReadableItem =
    librarySeriesNextIssue(issues, progressByItemId)?.item
        ?: issues.firstOrNull { progressByItemId[it.id]?.isComplete != true }
        ?: issues.first()

/** Only the jackets the tile needs, so it never holds on to a whole series. */
data class LibrarySeriesStack(val front: ReadableItem, val behind: List<ReadableItem>)

/** [issues] are in reading order. */
fun librarySeriesStack(
    issues: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
): LibrarySeriesStack? {
    if (issues.size < 2) return null
    val front = librarySeriesFront(issues, progressByItemId)
    val next = issues.indexOf(front) + 1
    return LibrarySeriesStack(front, listOfNotNull(issues.getOrNull(next), issues.getOrNull(next + 1)))
}
