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
internal fun JournalReadingEvent.positivePageDelta(catalogCount: Int? = null): Int =
    knownPageDelta(fromPage, toPage, fromPercent, toPercent, pageCount.orCatalog(catalogCount)).roundToInt()

/** Pages one reading session moved on, at most what its length allows. */
internal fun JournalReadingSession.positivePageDelta(catalogCount: Int? = null): Int =
    knownPageDelta(fromPage, toPage, fromPercent, toPercent, pageCount.orCatalog(catalogCount)).roundToInt()
        .coerceAtMost(journalPlausiblePages(mediaType, durationMillis))

/**
 * Reconcile a single book on a single counted date. The two streams describe the same reading.
 * Where there is time, hold the events to a plausible pace for that time.
 */
internal fun journalItemPages(
    events: List<JournalReadingEvent>,
    visits: List<JournalSitting>,
    catalogCount: Int?,
): Int {
    val eventPages = events.sumOf { it.countedPages(catalogCount) }
    val media = visits.firstOrNull()?.sessions?.first()?.mediaType ?: return eventPages
    val limit = journalPlausiblePages(media, visits.sumOf { it.readingMillis })
    return maxOf(eventPages.coerceAtMost(limit), visits.sumOf { it.sessionPages(catalogCount) })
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
