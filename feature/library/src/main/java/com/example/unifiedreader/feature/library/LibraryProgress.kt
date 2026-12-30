package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus

internal val ItemProgressSummary.isComplete: Boolean
    get() = isFinished || (inferFinishFromFraction && fraction >= 0.999f)

internal val ItemProgressSummary.hasStarted: Boolean
    get() = fraction > 0f || (pageWithoutCount && !isJustStarted)

/**
 * Not started, in progress or finished: the one answer for the reading shelf, the library's heading and
 * Filters, a list's Filters, smart lists and the list Finished. A book that was only opened
 * ([ItemProgressSummary.isJustStarted]) is not started yet.
 */
fun ItemProgressSummary?.readingStatus(): LibraryReadingStatus = when {
    this == null || isJustStarted -> LibraryReadingStatus.NOT_STARTED
    isComplete -> LibraryReadingStatus.FINISHED
    else -> LibraryReadingStatus.IN_PROGRESS
}

/** The same for a series shown as one title, from its [issues]: in progress once one of them is begun or read. */
fun seriesReadingStatus(issues: List<ItemProgressSummary?>): LibraryReadingStatus {
    val statuses = issues.map { progress -> progress.readingStatus() }
    return when {
        statuses.all { status -> status == LibraryReadingStatus.FINISHED } -> LibraryReadingStatus.FINISHED
        statuses.all { status -> status == LibraryReadingStatus.NOT_STARTED } -> LibraryReadingStatus.NOT_STARTED
        else -> LibraryReadingStatus.IN_PROGRESS
    }
}
