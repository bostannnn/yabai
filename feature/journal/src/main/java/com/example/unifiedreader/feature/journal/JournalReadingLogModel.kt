package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.primaryAuthor
import com.example.unifiedreader.ui.components.AppFact
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/** The entry row needs only the sittings, without building the chart and the history list. */
internal fun readingLogLine(summary: JournalItemSummary, now: Long, reads: List<JournalRead> = summary.reads()): String? {
    val latest = reads.firstOrNull()?.takeIf { it.visits.isNotEmpty() }
    val last = latest?.lastReadAt ?: return null
    val visits = latest.visits
    val date = when (localDate(now).toEpochDay() - localDate(last).toEpochDay()) {
        0L -> "today"
        1L -> "yesterday"
        else -> formatShortDate(last)
    }
    val total = journalOverviewDuration(visits.sumOf(JournalSitting::readingMillis))
    return "${visits.size.counted("sitting")} · $total · last read $date"
}

/** Only the list reaches back beyond the latest read. */
internal class JournalReadingLogModel(
    val summary: JournalItemSummary,
    reads: List<JournalRead>,
    now: Long,
) {
    private val latest = reads.first()
    private val visits = latest.visits
    private val finish = latest.finishAt
    private val pages = latest.logPageCount(summary.catalogItem?.pageCount)
    private val positions = latest.positions(pages)
    private val totalCount = reads.sumOf { it.visits.size }

    val title = summary.daysTitle()
    val author = when (summary.item.itemKind) {
        ReadableItemKind.BOOK -> summary.catalogItem?.bookMetadata?.primaryAuthor() ?: summary.item.displaySubtitle
        ReadableItemKind.COMIC -> summary.catalogItem?.comicMetadata?.writers?.firstOrNull { it.isNotBlank() }
    }
    val finished = finish != null
    val state = finish?.let { "Finished ${formatShortDate(it)}" } ?: "Reading"
    val count = formatJournalCount(visits.size)
    val listCount = formatJournalCount(totalCount).takeIf { totalCount > 0 }
    val facts = buildList<AppFact> {
        if (visits.isEmpty()) return@buildList
        add(AppFact(journalOverviewDuration(latest.millis), if (finished) "total" else "so far"))
        add(AppFact(count, if (visits.size == 1) "sitting" else "sittings"))
        val pace = readingPace(visits, pages)
        if (pace != null) add(AppFact(pace.label, "pace"))
        if (finished) {
            latest.days?.let { add(AppFact(it, "to finish")) }
        } else {
            pace?.timeLeft(positions.lastOrNull()?.share)?.let { add(AppFact(it, "left")) }
        }
    }
    val chart = latest.chart(positions, now)
    val rows = logRows(summary, reads, localDate(now))
    val earlier = (totalCount - InitialSittings).takeIf { it > 0 }?.let { "Show earlier · ${formatJournalCount(it)}" }
    val preview = if (earlier == null) rows else {
        val eighth = rows.asSequence().filterIsInstance<JournalDaysRow.Sitting>().elementAt(InitialSittings - 1)
        val end = rows.indexOf(eighth) + 1
        rows.subList(0, if (rows.getOrNull(end) is JournalDaysRow.Mark) end + 1 else end)
    }
}

internal fun journalReadingLog(
    summary: JournalItemSummary,
    now: Long,
    reads: List<JournalRead> = summary.reads(),
): JournalReadingLogModel? {
    if (reads.none { it.visits.isNotEmpty() || it.traces.isNotEmpty() }) return null
    return JournalReadingLogModel(summary, reads, now)
}

private fun JournalRead.logPageCount(catalogCount: Int?): Int? {
    if (visits.any { it.unresolvedFileLength }) return null
    val recorded = visits.asReversed().firstNotNullOfOrNull { it.pageCount }
    val latest = visits.lastOrNull()?.ending
    val inferred = latest != null && latest.fromPage == null && latest.toPage == null
    val percent = latest?.fromPercent != null && latest.toPercent != null
    val preferFile = inferred && percent && latest?.format != FormatType.EPUB
    val count = if (preferFile) recorded.orCatalog(catalogCount) else catalogCount.orCatalog(recorded)
    return count ?: eventPageCount
}

private class ReadingPace(private val sharePerHour: Double, pages: Int?) {
    private val rate = (sharePerHour * (pages ?: PercentBase)).roundToInt().takeIf { it > 0 }?.toString() ?: "<1"
    val label = if (pages == null) "$rate% an hour" else "$rate p/h"

    fun timeLeft(place: Double?): String? {
        if (place == null || place >= 1.0) return null
        val millis = ((1.0 - place) * FullHour / sharePerHour).roundToLong()
        return millis.takeIf { it > 0L }?.let(::journalOverviewDuration)
    }
}

private fun readingPace(visits: List<JournalSitting>, pages: Int?): ReadingPace? {
    var share = 0.0
    var duration = 0L
    for (visit in visits) {
        val moved = visit.forwardShare(pages)
        if (moved > 0.0) {
            share += moved
            duration += visit.readingMillis
        }
    }
    return if (duration < FullHour / 2) null else ReadingPace(share * FullHour / duration, pages)
}

internal fun JournalSitting.place(pages: Int?): Double? {
    val pageShare = if (pages != null && toPage != null) toPage.toDouble() / pages else null
    return (toPercent?.takeIf(Double::isFinite) ?: pageShare)?.coerceIn(0.0, 1.0)
}

internal class JournalLogGap(val start: Long, val end: Long, val emptyDays: Long, val countedFrom: Long)

private const val InitialSittings = 8
private const val PercentBase = 100
private const val MinimumShareWindow = 0.05
private const val ChartPadding = 0.05

internal data class JournalLogPoint(val at: Long, val share: Double, val countedAt: Long = at)

internal class JournalLogChart(
    val start: Long,
    val end: Long,
    val points: List<JournalLogPoint>,
    pauses: List<JournalLogGap>,
    finish: Long?,
    latestKnown: Boolean,
) {
    private val low = points.minOf { it.share }
    private val high = points.maxOf { it.share }
    private val window = (high - low).coerceAtLeast(MinimumShareWindow)
    private val bottom = (low + high - window) / 2
    val gaps = pauses.filter { it.start >= points.first().at && it.end <= points.last().at }
    val firstLabel = formatShortDate(points.first().countedAt)
    private val lastPercent = journalPlacePercent(points.last().share, finish != null)
    private val lastDate = if (latestKnown) "today" else formatShortDate(points.last().countedAt)
    val endLabel = finish?.let(::formatShortDate) ?: "$lastDate · $lastPercent%"
    val longest = gaps.maxByOrNull { it.end - it.start }
    val description = buildString {
        val firstPercent = journalPlacePercent(points.first().share)
        append("Reading progress from $firstLabel, $firstPercent% to $lastPercent%")
        when {
            finish != null -> append(" at the finish on $endLabel.")
            latestKnown -> append(" today.")
            else -> append(" on $lastDate.")
        }
        longest?.let {
            append(" ${gaps.size.counted("break")}. The longest was ${it.emptyDays} days without reading")
            append(" between ${formatShortDate(it.countedFrom)} and ${formatShortDate(it.end)}.")
        }
    }

    fun level(share: Double): Float = (ChartPadding + (share - bottom) / window * (1 - 2 * ChartPadding)).toFloat()

    fun fraction(at: Long): Float = (at - start).toFloat() / (end - start)
}

/** Keep a missing timed endpoint as a break in knowledge. An untimed update can supply a newer place. */
private fun JournalRead.positions(pages: Int?): List<JournalLogPoint?> {
    val timeline = sortedMapOf<Long, JournalLogPoint?>()
    for (visit in visits) {
        val at = visit.endedAtEpochMillis
        timeline[at] = visit.place(pages)?.let { JournalLogPoint(at, it, visit.startedAtEpochMillis) }
    }
    for (event in observations) {
        val at = event.occurredAtEpochMillis
        val share = event.toPercent ?: event.toPage?.shareOf(event.pageCount.orCatalog(pages))
        if (share != null && share.isFinite()) {
            val countedAt = visits.visitAt(at)?.startedAtEpochMillis ?: at
            timeline[at] = JournalLogPoint(at, share.coerceIn(0.0, 1.0), countedAt)
        }
    }
    finishAt?.let { at ->
        timeline.tailMap(at).clear()
        timeline[at] = JournalLogPoint(at, 1.0)
    }
    return timeline.values.toList()
}

private fun JournalRead.chart(positions: List<JournalLogPoint?>, now: Long): JournalLogChart? {
    val points = positions.filterNotNull()
    if (points.size < 2) return null
    val latestKnown = positions.last() != null
    val first = visits.firstOrNull()
    val start = if (first != null && points.first().at == first.endedAtEpochMillis) first.startedAtEpochMillis else points.first().at
    val end = finishAt ?: if (latestKnown) maxOf(now, points.last().at) else points.last().at
    return JournalLogChart(start, end, points, gaps, finishAt, latestKnown)
}
