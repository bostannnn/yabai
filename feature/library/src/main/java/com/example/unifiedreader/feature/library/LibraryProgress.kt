package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus

internal val ItemProgressSummary.isComplete: Boolean
    get() = isFinished || (inferFinishFromFraction && fraction >= 0.999f)

internal val ItemProgressSummary.hasStarted: Boolean
    get() = fraction > 0f || (pageWithoutCount && !isJustStarted)

/**
 * The one answer for the reading shelf, the library's heading and
 * Filters, a list's Filters, smart lists and the list Finished. A book that was only opened
 * ([ItemProgressSummary.isJustStarted]) is not started yet.
 */
fun ItemProgressSummary?.readingStatus(): LibraryReadingStatus = this?.setAside ?: progressStatus()

/** Series actions apply only to started, unfinished places, including those currently set aside. */
fun ItemProgressSummary?.progressStatus(): LibraryReadingStatus = when {
    this == null || isJustStarted -> LibraryReadingStatus.NOT_STARTED
    isComplete -> LibraryReadingStatus.FINISHED
    else -> LibraryReadingStatus.IN_PROGRESS
}

/** A live issue keeps the series active. Otherwise a hold or drop takes precedence over unopened successors. */
fun seriesReadingStatus(issues: List<ItemProgressSummary?>): LibraryReadingStatus {
    val statuses = issues.map { progress -> progress.readingStatus() }
    return when {
        LibraryReadingStatus.IN_PROGRESS in statuses -> LibraryReadingStatus.IN_PROGRESS
        LibraryReadingStatus.ON_HOLD in statuses -> LibraryReadingStatus.ON_HOLD
        LibraryReadingStatus.DROPPED in statuses -> LibraryReadingStatus.DROPPED
        statuses.all { status -> status == LibraryReadingStatus.FINISHED } -> LibraryReadingStatus.FINISHED
        statuses.all { status -> status == LibraryReadingStatus.NOT_STARTED } -> LibraryReadingStatus.NOT_STARTED
        else -> LibraryReadingStatus.IN_PROGRESS
    }
}
