package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.journal.classifyJournalMedia
import kotlin.math.ceil
import kotlin.math.roundToInt

/*
 * Pages read, from the positions the readers save. A position counts as reading only from a
 * start the journal knows: the first time a book is opened, its saved place (from another device,
 * or from before the journal) is not pages read that day. And where a book has reading sessions,
 * its pages are held to what that much time allows, so a jump through the contents or a position
 * synced from elsewhere doesn't count as hundreds of pages read in a minute.
 */

/** Pages one progress event moved on; none when where it started is unknown. */
internal fun JournalReadingEvent.positivePageDelta(): Int =
    knownPageDelta(fromPage, toPage, fromPercent, toPercent, pageCount).roundToInt()

/** Pages one reading session moved on, at most what its length allows. */
internal fun JournalReadingSession.positivePageDelta(): Int =
    knownPageDelta(fromPage, toPage, fromPercent, toPercent, pageCount).roundToInt()
        .coerceAtMost(journalPlausiblePages(mediaType, durationMillis))

/**
 * Pages read of one book in a stretch of time, from its events and sessions there. The two
 * describe the same reading, so the larger counts, not both; the events are held to the time
 * the sessions took, and count as they are only for reading done without a session (elsewhere).
 */
internal fun journalItemPages(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession>,
    sessionMillis: Long = sessions.sumOf { session -> session.durationMillis.coerceAtLeast(0L) },
): Int {
    val sessionPages = sessions.sumOf(JournalReadingSession::positivePageDelta)
    val eventPages = events.sumOf(JournalReadingEvent::positivePageDelta)
    val mediaType = sessions.firstOrNull()?.mediaType ?: events.firstOrNull()?.mediaType()
    val heldEventPages = if (sessions.isEmpty() || mediaType == null) {
        eventPages
    } else {
        eventPages.coerceAtMost(journalPlausiblePages(mediaType, sessionMillis))
    }
    return maxOf(heldEventPages, sessionPages)
}

/**
 * The most pages anyone reads in [millis]: a fast reader's pace (Readium positions, about 70
 * words each, for books; flipping for comics) plus a few pages for the turns at either end.
 */
internal fun journalPlausiblePages(
    mediaType: JournalMediaType,
    millis: Long,
): Int {
    val perMinute = when (mediaType) {
        JournalMediaType.BOOK -> MaxBookPagesPerMinute
        JournalMediaType.COMIC -> MaxComicPagesPerMinute
    }
    val minutes = millis.coerceAtLeast(0L) / MillisPerMinute
    return ceil(minutes * perMinute).toInt() + PageTurnSlack
}

internal fun JournalReadingEvent.mediaType(): JournalMediaType = classifyJournalMedia(
    sourceType = sourceType,
    itemKind = itemKind,
    format = format,
)

/** For pace, known pages must advance. Retain fractional EPUB pages until the whole pace is known. */
internal fun JournalSitting.forwardShare(count: Int?): Double {
    if (fromPage != null && toPage != null && toPage <= fromPage) return 0.0
    return if (count == null) {
        plausibleShare()
    } else {
        val useShare = item.format == FormatType.EPUB && fromPercent != null && toPercent != null
        val pages = knownPageDelta(if (useShare) null else fromPage, toPage, fromPercent, toPercent, count)
        pages.coerceAtMost(journalPlausiblePages(sessions.first().mediaType, readingMillis).toDouble()) / count
    }
}

/** As for page turns, allow a little slack at the endpoints. Exclude a jump and its time together. */
private fun JournalSitting.plausibleShare(): Double {
    if (fromPercent == null || toPercent == null) return 0.0
    val moved = toPercent - fromPercent
    val limit = ceil(readingMillis / MillisPerMinute * MaxPercentPointsPerMinute) + PercentPointSlack
    return if (moved > 0.0 && toPercent <= fromPercent + limit / PercentBase) moved else 0.0
}

private fun knownPageDelta(
    fromPage: Int?,
    toPage: Int?,
    fromPercent: Double?,
    toPercent: Double?,
    pageCount: Int?,
): Double = when {
    fromPage != null && toPage != null && toPage > fromPage -> (toPage - fromPage).toDouble()
    pageCount != null && fromPercent != null && toPercent != null -> (toPercent - fromPercent).coerceAtLeast(0.0) * pageCount
    else -> 0.0
}

private const val MillisPerMinute = 60_000.0
private const val MaxPercentPointsPerMinute = 2
private const val PercentPointSlack = 1
private const val PercentBase = 100.0
private const val MaxBookPagesPerMinute = 4
private const val MaxComicPagesPerMinute = 30
private const val PageTurnSlack = 3
