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
 * issue that is in progress; otherwise the first after the last finished, wrapping to fill a gap. An issue that was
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
    val next = when {
        // A finished predecessor must not put a set-aside series back as "next".
        lastFinished < 0 || issues.any { progressByItemId[it.id]?.setAside != null } -> null
        lastFinished < issues.lastIndex -> issues[lastFinished + 1]
        else -> issues.firstOrNull { progressByItemId[it.id]?.isComplete != true }
    }
    return next?.let { LibrarySeriesNext(it, inProgress = false) }
}

/** Untouched and fully read series show their first cover. Active series show the pile's issue. */
fun librarySeriesFront(issues: List<ReadableItem>, progressByItemId: Map<String, ItemProgressSummary>): ReadableItem =
    librarySeriesNextIssue(issues, progressByItemId)?.item
        ?: issues.firstOrNull { progressByItemId[it.id].readingStatus() == LibraryReadingStatus.NOT_STARTED }
        ?: issues.firstOrNull { progressByItemId[it.id]?.setAside != null }
        ?: issues.first()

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
