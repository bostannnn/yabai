package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.primaryAuthor
import com.example.unifiedreader.ui.components.AppFact
import java.text.SimpleDateFormat
import java.time.LocalDate
import java.util.Locale
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/** The entry row needs only the sittings, without building the chart and the history list. */
internal fun readingLogLine(summary: JournalItemSummary, now: Long): String? {
    val visits = journalSittings(summary.sessions)
    val last = visits.lastOrNull()?.endedAtEpochMillis ?: return null
    val date = when (localDate(now).toEpochDay() - localDate(last).toEpochDay()) {
        0L -> "today"
        1L -> "yesterday"
        else -> formatShortDate(last)
    }
    val total = journalOverviewDuration(visits.sumOf(JournalSitting::readingMillis))
    return "${visits.size.counted("sitting")} · $total · last read $date"
}

/** All visits to this title, irrespective of the selected period or earlier finishes. */
internal class JournalReadingLogModel(
    val summary: JournalItemSummary,
    visits: List<JournalSitting>,
    now: Long,
) {
    private val first = visits.first().startedAtEpochMillis
    private val finish = summary.finishedAtEpochMillis?.takeIf { it >= visits.last().startedAtEpochMillis }
    private val pages = summary.logPageCount()
    private val gaps = visits.zipWithNext(::readingGap).filterNotNull()

    val title = summary.daysTitle()
    val author = when (summary.item.itemKind) {
        ReadableItemKind.BOOK -> summary.catalogItem?.bookMetadata?.primaryAuthor() ?: summary.item.displaySubtitle
        ReadableItemKind.COMIC -> summary.catalogItem?.comicMetadata?.writers?.firstOrNull { it.isNotBlank() }
    }
    val finished = finish != null
    val state = finish?.let { "Finished ${formatShortDate(it)}" } ?: "Reading"
    val count = formatJournalCount(visits.size)
    val facts = buildList<AppFact> {
        val total = journalOverviewDuration(visits.sumOf(JournalSitting::readingMillis))
        add(AppFact(total, if (finished) "total" else "so far"))
        add(AppFact(count, if (visits.size == 1) "sitting" else "sittings"))
        val pace = readingPace(visits, pages)
        if (pace != null) add(AppFact(pace.label, "pace"))
        if (finish != null) {
            val days = localDate(finish).toEpochDay() - localDate(first).toEpochDay() + 1
            add(AppFact(days.toInt().counted("day"), "to finish"))
        } else {
            pace?.timeLeft(visits.last().place(pages))?.let { add(AppFact(it, "left")) }
        }
    }
    val chart = readingLogChart(visits, pages, gaps, finish, now)
    val rows = logRows(summary, visits, gaps, localDate(now), finished)
    val earlier = (visits.size - InitialSittings).takeIf { it > 0 }?.let { "Show earlier · ${formatJournalCount(it)}" }
    val preview = if (earlier == null) rows else {
        val eighth = rows.asSequence().filterIsInstance<JournalDaysRow.Sitting>().elementAt(InitialSittings - 1)
        rows.subList(0, rows.indexOf(eighth) + 1)
    }
}

internal fun journalReadingLog(summary: JournalItemSummary, now: Long): JournalReadingLogModel? {
    val visits = journalSittings(summary.sessions)
    return if (visits.isEmpty()) null else JournalReadingLogModel(summary, visits, now)
}

private fun JournalItemSummary.logPageCount(): Int? =
    catalogItem?.pageCount?.takeIf { it > 0 }
        ?: sessions.filter { (it.pageCount ?: 0) > 0 }.maxByOrNull { it.endedAtEpochMillis }?.pageCount
        ?: events.filter { (it.pageCount ?: 0) > 0 }.maxByOrNull { it.occurredAtEpochMillis }?.pageCount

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

internal class JournalLogGap(val start: Long, val end: Long, val emptyDays: Long)

private fun readingGap(older: JournalSitting, newer: JournalSitting): JournalLogGap? {
    val days = localDate(newer.startedAtEpochMillis).toEpochDay() - localDate(older.endedAtEpochMillis).toEpochDay()
    return if (days < GapDistance) null else JournalLogGap(older.endedAtEpochMillis, newer.startedAtEpochMillis, days - 1)
}

private fun logRows(
    summary: JournalItemSummary,
    visits: List<JournalSitting>,
    gaps: List<JournalLogGap>,
    today: LocalDate,
    finished: Boolean,
): List<JournalDaysRow> = buildList {
    val clock = SimpleDateFormat("HH:mm", Locale.US)
    val pauses = gaps.associateBy(JournalLogGap::start)
    for ((date, day) in visits.asReversed().groupBy { localDate(it.startedAtEpochMillis) }) {
        pauses[day.first().endedAtEpochMillis]?.let { add(JournalDaysRow.Gap(it.emptyDays, date.toEpochDay())) }
        val start = day.last().startedAtEpochMillis
        val label = when (date) {
            today -> "Today"
            today.minusDays(1) -> "Yesterday"
            else -> journalLongDate(start)
        }
        val activity = JournalActivityDay(
            localDayKey = localDateKey(start), year = date.year, month = date.monthValue - 1, dayOfMonth = date.dayOfMonth,
            pagesRead = 0, eventCount = 0, finishedBooks = 0, finishedComics = 0, readingMillis = day.sumOf(JournalSitting::readingMillis),
        )
        add(JournalDaysRow.Day(activity, label))
        day.forEach { add(JournalDaysRow.Sitting(summary, it, clock, finished && it === visits.last())) }
    }
}

private const val InitialSittings = 8
private const val GapDistance = 5
private const val PercentBase = 100
private const val MinimumShareWindow = 0.05
private const val ChartPadding = 0.05

internal data class JournalLogPoint(val at: Long, val share: Double)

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
    val firstLabel = formatShortDate(points.first().at)
    private val lastPercent = journalPlacePercent(points.last().share, finish != null)
    private val lastDate = if (latestKnown) "today" else formatShortDate(points.last().at)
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
            append(" between ${formatShortDate(it.start)} and ${formatShortDate(it.end)}.")
        }
    }

    fun level(share: Double): Float = (ChartPadding + (share - bottom) / window * (1 - 2 * ChartPadding)).toFloat()

    fun fraction(at: Long): Float = (at - start).toFloat() / (end - start)
}

private fun readingLogChart(
    visits: List<JournalSitting>,
    pages: Int?,
    gaps: List<JournalLogGap>,
    finish: Long?,
    now: Long,
): JournalLogChart? {
    val points = buildList {
        for (visit in visits) {
            val at = visit.endedAtEpochMillis
            if (finish == null || at < finish) visit.place(pages)?.let { add(JournalLogPoint(at, it)) }
        }
        // Completion is a known place even when the reader saves it before closing the sitting.
        if (finish != null) add(JournalLogPoint(finish, 1.0))
    }
    if (points.size < 2) return null
    val latestKnown = points.last().at == visits.last().endedAtEpochMillis
    val start = if (points.first().at == visits.first().endedAtEpochMillis) visits.first().startedAtEpochMillis else points.first().at
    val end = finish ?: if (latestKnown) maxOf(now, points.last().at) else points.last().at
    return JournalLogChart(start, end, points, gaps, finish, latestKnown)
}
