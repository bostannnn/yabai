package com.example.unifiedreader.feature.journal

import java.text.SimpleDateFormat
import java.time.LocalDate
import java.util.Date
import java.util.Locale

/** Finish events have already been normalized by withFinishesOncePerRead in the scoped snapshot. */
internal class JournalRead(
    val finish: JournalReadingEvent?,
    sessions: List<JournalReadingSession>,
    val observations: List<JournalReadingEvent>,
) {
    val visits = journalSittings(sessions, finish)
    val closing = visits.lastOrNull()?.takeIf { it.finish != null }
    val eventPageCount = finish?.pageCount.orCatalog(
        observations.asReversed().firstNotNullOfOrNull { it.pageCount?.takeIf { count -> count > 0 } },
    )
    // Resolve read boundaries and preserve every observation before collapsing the displayed dates.
    val countedTraces = observations.map { event ->
        val visit = visits.visitAt(event.occurredAtEpochMillis)
        if (visit == null) event else event.countedWith(visit)
    }
    val traces by lazy { untimedTraces(visits, countedTraces).values.flatten() }
    val lastReadAt = listOfNotNull(visits.lastOrNull()?.startedAtEpochMillis, countedTraces.lastOrNull()?.occurredAtEpochMillis).maxOrNull()
    val millis get() = visits.sumOf { it.readingMillis }
    val finishAt get() = finish?.occurredAtEpochMillis
    val gaps by lazy { readingGaps() }
    val days: String?
        get() {
            val first = visits.firstOrNull()?.startedAtEpochMillis ?: return null
            val last = finishAt ?: return null
            return (localDate(last).toEpochDay() - localDate(first).toEpochDay() + 1).toInt().counted("day")
        }

    fun earlierHeading(): JournalDaysRow.EarlierRead {
        val event = checkNotNull(finish)
        val date = SimpleDateFormat("d MMMM yyyy", Locale.US).format(Date(event.occurredAtEpochMillis))
        val time = millis.takeIf { it > 0 }?.let(::journalOverviewDuration)
        val text = listOfNotNull("Earlier read", "finished $date", days, time).joinToString(" · ")
        return JournalDaysRow.EarlierRead(text, event.id)
    }
}

/** Sessions belong to the first finish at or after their start, including a session still open at the finish. */
internal fun bookReads(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession>,
): List<JournalRead> = buildList {
    val ordered = sessions.sortedBy { it.startedAtEpochMillis }
    var start = 0
    var traces = mutableListOf<JournalReadingEvent>()
    for (event in events.sortedWith(JournalEventOrder)) {
        if (event.isReadingTrace) {
            traces.add(event)
        } else {
            var end = start
            while (end < ordered.size && ordered[end].startedAtEpochMillis <= event.occurredAtEpochMillis) end++
            add(JournalRead(event, ordered.subList(start, end), traces))
            start = end
            traces = mutableListOf()
        }
    }
    val current = JournalRead(null, ordered.subList(start, ordered.size), traces)
    if (current.visits.isNotEmpty() || traces.isNotEmpty()) add(current)
}.asReversed()

internal fun JournalItemSummary.reads(): List<JournalRead> = bookReads(events, sessions)

private fun JournalRead.readingGaps(): List<JournalLogGap> {
    val intervals = visits.map { it.startedAtEpochMillis to it.endedAtEpochMillis } +
        traces.map { it.occurredAtEpochMillis to it.occurredAtEpochMillis }
    return intervals.sortedBy { it.first }.zipWithNext { older, newer ->
        val distance = localDate(newer.first).toEpochDay() - localDate(older.first).toEpochDay()
        if (distance < GapDistance) null else JournalLogGap(older.second, newer.first, distance - 1, older.first)
    }.filterNotNull()
}

internal fun logRows(
    summary: JournalItemSummary,
    reads: List<JournalRead>,
    today: LocalDate,
): List<JournalDaysRow> = buildList {
    val clock = SimpleDateFormat("HH:mm", Locale.US)
    for ((index, read) in reads.withIndex()) {
        if (index > 0) add(read.earlierHeading())
        val mark = read.finish?.logMark(summary.entry?.rating?.takeIf { index == 0 })
        addAll(read.datedRows(summary, clock, today, index, mark))
    }
}

private fun JournalRead.datedRows(
    summary: JournalItemSummary,
    clock: SimpleDateFormat,
    today: LocalDate,
    index: Int,
    mark: JournalDaysRow.Mark?,
): List<JournalDaysRow> = buildList {
    val pauses = gaps.associateBy { localDate(it.countedFrom) }
    val timed = visits.asReversed().groupBy { localDate(it.startedAtEpochMillis) }
    val untimed = traces.associateBy { localDate(it.occurredAtEpochMillis) }
    if (timed.isEmpty() && mark != null) add(mark)
    val dates = timed.keys + untimed.keys
    for (date in dates.sortedDescending()) {
        val day = timed[date].orEmpty()
        val trace = untimed[date]
        val start = day.lastOrNull()?.startedAtEpochMillis ?: checkNotNull(trace).occurredAtEpochMillis
        val pause = pauses[date]
        if (pause != null) add(JournalDaysRow.Gap(pause.emptyDays, date.toEpochDay()))
        add(logDay(start, today, day.sumOf { it.readingMillis }, index))
        if (trace != null) add(JournalDaysRow.Trace(summary, trace))
        for (visit in day) {
            val last = mark != null && visit === visits.last()
            add(JournalDaysRow.Sitting(summary, visit, clock))
            if (last) add(checkNotNull(mark))
        }
    }
}

private fun JournalReadingEvent.logMark(rating: Int?) =
    JournalDaysRow.Mark(itemId, "Finished ${formatShortDate(occurredAtEpochMillis)}", rating, true, "finish:$id")

private fun logDay(start: Long, today: LocalDate, time: Long, index: Int): JournalDaysRow.Day {
    val date = localDate(start)
    val label = when (date) {
        today -> "Today"
        today.minusDays(1) -> "Yesterday"
        else -> journalLongDate(start)
    }
    val activity = JournalActivityDay(
        localDayKey = localDateKey(start), year = date.year, month = date.monthValue - 1, dayOfMonth = date.dayOfMonth,
        pagesRead = 0, eventCount = 0, finishedBooks = 0, finishedComics = 0, readingMillis = time,
    )
    return JournalDaysRow.Day(activity, label, prefix = "$index:")
}

private const val GapDistance = 5
