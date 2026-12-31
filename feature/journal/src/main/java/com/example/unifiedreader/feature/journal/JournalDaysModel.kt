package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.libraryDisplayLabel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.roundToInt

internal class JournalDatedMark(val at: Long, val row: JournalDaysRow.Mark)

internal fun JournalItemSummary.daysTitle(): String = catalogItem?.libraryDisplayLabel() ?: when (item.itemKind) {
    ReadableItemKind.BOOK -> item.displayTitle
    ReadableItemKind.COMIC -> listOfNotNull(item.displayTitle, item.displaySubtitle).joinToString(": ")
}

internal sealed interface JournalDaysRow {
    val key: String

    class Month(val label: String, year: Int, month: Int) : JournalDaysRow {
        override val key = "month:$year:$month"
    }

    class Day(val day: JournalActivityDay, val label: String, prefix: String = "") : JournalDaysRow {
        override val key = "${prefix}day:${day.localDayKey}"
        val duration = day.readingMillis.takeIf { it > 0L }?.let(::formatJournalMinutes)
    }

    class EarlierRead(val label: String, id: String) : JournalDaysRow {
        override val key = "earlier:$id"
    }

    class Trace(val summary: JournalItemSummary, event: JournalReadingEvent) : JournalDaysRow {
        override val key = "trace:${event.id}"
        val line = event.traceLine(summary.catalogItem?.pageCount)
    }

    class Sitting(
        val summary: JournalItemSummary,
        sitting: JournalSitting,
        clock: SimpleDateFormat,
    ) : JournalDaysRow {
        val time = clock.format(Date(sitting.startedAtEpochMillis))
        override val key = "sitting:${sitting.startedKey}"
        val title = summary.daysTitle()
        val line = sitting.supportingLine(summary.catalogItem?.pageCount)
        val duration = formatJournalMinutes(sitting.readingMillis)
        val description = listOfNotNull(time, title, line, spokenDuration(sitting.readingMillis))
            .joinToString(", ")
    }

    class Mark(
        val itemId: String,
        val label: String,
        val rating: Int?,
        val finished: Boolean,
        override val key: String,
    ) : JournalDaysRow {
        fun withoutSitting(books: Map<String, JournalItemSummary>): JournalDaysRow =
            if (finished) Finish(books.getValue(itemId), this) else this
    }

    class Finish(val summary: JournalItemSummary, val mark: Mark) : JournalDaysRow {
        override val key = mark.key
        val description = listOfNotNull(mark.label, mark.rating?.let(::journalRatingLabel)).joinToString(", ")
    }

    class Gap(days: Long, before: Long) : JournalDaysRow {
        override val key = "gap:$before"
        val label = "$days days without reading"
    }
}

/** Each heading counts all sittings, even those too short to list, including time after midnight. */
internal fun journalDays(
    overview: JournalPeriodOverview,
    snapshot: JournalSnapshot,
    now: Long,
    reading: JournalCountedReading = countedReading(snapshot.events, snapshot.sessions),
): List<JournalDaysRow> {
    if (snapshot.booksLoading) return emptyList()
    val clock = SimpleDateFormat("HH:mm", Locale.US)
    val today = localDate(now).toEpochDay()
    val year = overview.period == JournalPeriod.YEAR
    val books = snapshot.itemSummaries.associateBy { it.item.itemId }
    val byDay = reading.sittings.startingIn(overview).asReversed()
        .filter { it.readingMillis >= JournalMinuteMillis && it.item.itemId in books }
        .groupBy { localDateKey(it.startedAtEpochMillis) }
    val traces = untimedTraces(reading.sittings, reading.events)
    val marks = reading.daysMarks(overview, books).groupBy { localDateKey(it.at) }
    return buildList {
        var newer: JournalActivityDay? = null
        var newerRead: Long? = null
        for (day in overview.activityDays.sortedByDescending(JournalActivityDay::epochDay)) {
            val visits = byDay[day.localDayKey].orEmpty()
            val dayMarks = marks[day.localDayKey].orEmpty()
            val positions = traces[day.localDayKey].orEmpty().mapNotNull { event ->
                books[event.itemId]?.let { JournalDaysRow.Trace(it, event) }
            }
            if (visits.isEmpty() && dayMarks.isEmpty() && positions.isEmpty()) {
                // A short-only day still interrupts a run of days without reading.
                if (day.heatValue > 0) newerRead = null
                continue
            }
            if (day.heatValue > 0) {
                appendReadingGap(newerRead, day.epochDay)
                newerRead = day.epochDay
            }
            if (year && day.month != newer?.month) add(JournalDaysRow.Month(longMonthName(day.month), day.year, day.month))
            add(JournalDaysRow.Day(day, day.heading(today, year)))
            appendDay(visits, dayMarks, positions, books, clock)
            newer = day
        }
    }
}

private fun MutableList<JournalDaysRow>.appendReadingGap(newerRead: Long?, epochDay: Long) {
    val gap = newerRead?.let { it - epochDay - 1 } ?: 0L
    if (gap >= MinimumGapDays) add(JournalDaysRow.Gap(gap, epochDay))
}

private fun MutableList<JournalDaysRow>.appendDay(
    visits: List<JournalSitting>,
    marks: List<JournalDatedMark>,
    positions: List<JournalDaysRow.Trace>,
    books: Map<String, JournalItemSummary>,
    clock: SimpleDateFormat,
) {
    val grouped = marks.bySitting(visits)
    grouped[null].orEmpty().mapTo(this) { it.withoutSitting(books) }
    addAll(positions)
    for (visit in visits) {
        add(JournalDaysRow.Sitting(books.getValue(visit.item.itemId), visit, clock))
        addAll(grouped[visit.startedKey].orEmpty())
    }
}

private fun JournalActivityDay.heading(today: Long, year: Boolean): String {
    val prefix = when (epochDay) {
        today -> "Today, "
        today - 1 -> "Yesterday, "
        else -> ""
    }
    val date = longLabel()
    return prefix + if (year) date else date.substringBeforeLast(' ')
}

private fun JournalSitting.supportingLine(catalogCount: Int?): String? {
    val count = if (unresolvedFileLength) null else pageCount.orCatalog(catalogCount)
    val brief = "Opened briefly".takeIf { readingMillis < BriefReadMillis }
    if (item.itemKind == ReadableItemKind.COMIC) return comicLine(count, brief)
    val from = fromPercent ?: fromPage?.shareOf(count)
    val to = toPercent ?: toPage?.shareOf(count)
    return percentMovement(from, to, completedRead, brief)
}

private fun JournalSitting.comicLine(count: Int?, brief: String?): String? {
    val movement = comicMovement(fromPage, toPage, fromPercent, toPercent, count)
    val first = fromPage ?: fromPercent.pageAt(count)
    val last = toPage ?: toPercent.pageAt(count)
    val from = fromPercent
    val to = toPercent
    if (movement == null) {
        return when {
            from == null || to == null -> null
            brief != null || to <= from -> brief
            else -> percentRange(from, to, completedRead)
        }
    }
    return when {
        movement <= -WholePoint -> "Went back"
        movement < WholePoint -> brief
        first == last -> null
        else -> "Pages $first to $last"
    }
}

private fun percentMovement(from: Double?, to: Double?, finished: Boolean, brief: String?): String? {
    if (from == null || to == null) return null
    // Compare unrounded positions, allowing for binary representation of one percentage point.
    val points = (to - from) * PercentScale
    return when {
        points <= -WholePoint -> "Went back"
        points < WholePoint -> brief
        else -> percentRange(from, to, finished)
    }
}

internal fun journalPlacePercent(share: Double, finished: Boolean = false): Int =
    if (finished && share >= 1.0) PercentScale else (share * PercentScale).roundToInt().coerceAtMost(PercentScale - 1)

private fun percentRange(from: Double, to: Double, finished: Boolean): String? {
    val first = journalPlacePercent(from)
    val last = journalPlacePercent(to, finished)
    return if (first == last) null else "$first% to $last%"
}

internal const val ShortTimeSpoken = "less than a minute"
internal const val ShortTimeLabel = "<1 min"
internal const val JournalMinuteMillis = 60_000L
private const val BriefReadMillis = 2 * JournalMinuteMillis
private const val MinimumGapDays = 3
private const val PercentScale = 100
