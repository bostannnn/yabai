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

    class Day(val day: JournalActivityDay, val label: String) : JournalDaysRow {
        override val key = "day:${day.localDayKey}"
        val duration = day.readingMillis.takeIf { it > 0L }?.let(::formatJournalMinutes)
    }

    class Sitting(
        val summary: JournalItemSummary,
        sitting: JournalSitting,
        clock: SimpleDateFormat,
        finished: Boolean,
    ) : JournalDaysRow {
        val time = clock.format(Date(sitting.startedAtEpochMillis))
        override val key = "sitting:${sitting.startedKey}"
        val title = summary.daysTitle()
        val line = sitting.supportingLine(finished)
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
    ) : JournalDaysRow

    class Gap(days: Long, before: Long) : JournalDaysRow {
        override val key = "gap:$before"
        val label = "$days days without reading"
    }
}

/** Each heading counts the full sittings listed under it, including time after midnight. */
internal fun journalDays(
    overview: JournalPeriodOverview,
    snapshot: JournalSnapshot,
    now: Long,
    sittings: List<JournalSitting> = journalSittings(snapshot.sessions),
): List<JournalDaysRow> {
    if (snapshot.booksLoading) return emptyList()
    val clock = SimpleDateFormat("HH:mm", Locale.US)
    val today = localDate(now).toEpochDay()
    val year = overview.period == JournalPeriod.YEAR
    val books = snapshot.itemSummaries.associateBy { it.item.itemId }
    val byDay = sittings.startingIn(overview).asReversed().filter { it.item.itemId in books }
        .groupBy { localDateKey(it.startedAtEpochMillis) }
    val marks = snapshot.daysMarks(overview, books).groupBy { localDateKey(it.at) }
    return buildList {
        var newer: JournalActivityDay? = null
        for (day in overview.activityDays.sortedByDescending(JournalActivityDay::epochDay)) {
            val visits = byDay[day.localDayKey].orEmpty()
            val dayMarks = marks[day.localDayKey].orEmpty()
            if (visits.isEmpty() && dayMarks.isEmpty()) continue
            val lastRead = visits.maxOfOrNull { it.endedAtEpochMillis }?.let { localDate(it).toEpochDay() } ?: day.epochDay
            val gap = newer?.let { it.epochDay - lastRead - 1 } ?: 0L
            if (gap >= MinimumGapDays) add(JournalDaysRow.Gap(gap, day.epochDay))
            if (year && day.month != newer?.month) add(JournalDaysRow.Month(longMonthName(day.month), day.year, day.month))
            val listed = day.copy(readingMillis = visits.sumOf(JournalSitting::readingMillis))
            add(JournalDaysRow.Day(listed, day.heading(today, year)))
            val grouped = dayMarks.bySitting(visits)
            addAll(grouped[null].orEmpty())
            for (visit in visits) {
                val summary = books.getValue(visit.item.itemId)
                val visitMarks = grouped[visit.startedKey].orEmpty()
                add(JournalDaysRow.Sitting(summary, visit, clock, visitMarks.any { it.finished }))
                addAll(visitMarks)
            }
            newer = day
        }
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

private fun JournalSitting.supportingLine(finished: Boolean): String? {
    val comic = item.itemKind == ReadableItemKind.COMIC
    val hasPercent = fromPercent != null && toPercent != null
    val pages = fromPage != null && toPage != null && (comic || !hasPercent)
    val from = if (pages) fromPage?.toDouble() else fromPercent
    val to = if (pages) toPage?.toDouble() else toPercent
    return when {
        from == null || to == null -> null
        to < from -> "Went back"
        to == from -> "Opened briefly".takeIf { readingMillis < BriefReadMillis }
        pages -> "Pages $fromPage to $toPage".takeIf { comic }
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

private fun spokenDuration(millis: Long): String {
    val minutes = (millis / MinuteMillis).coerceAtLeast(1L).toInt()
    val hours = minutes / MinutesPerHour
    val rest = minutes % MinutesPerHour
    return listOfNotNull(
        hours.takeIf { it > 0 }?.counted("hour"),
        rest.takeIf { it > 0 }?.counted("minute"),
    ).joinToString(" ")
}

private const val MinuteMillis = 60_000L
private const val MinutesPerHour = 60
private const val BriefReadMillis = 2 * MinuteMillis
private const val MinimumGapDays = 3
private const val PercentScale = 100
