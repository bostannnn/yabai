package com.example.unifiedreader.feature.journal

import java.time.DayOfWeek
import java.time.ZoneId
import java.time.format.TextStyle
import java.util.Locale

/** Monday first, midnight first. Only the headline borrows the next day's early hours. */
internal class JournalRhythm(val rows: List<List<Long>>, val readingDays: Int, val timedDays: Int) {
    val totalMillis = rows.sumOf { it.sum() }
    val peakMillis = rows.maxOf { it.max() }
    val headline = rhythmHeadline(rows)
    val conclusion = rhythmConclusion(this)
}

internal fun JournalPeriodOverview.rhythm(sessions: List<JournalReadingSession>): JournalRhythm? =
    rhythmFrom(journalSittings(sessions))

internal fun JournalPeriodOverview.rhythmFrom(sittings: List<JournalSitting>): JournalRhythm? {
    val days = activityDays.count { it.heatValue > 0 }
    if (days < RhythmDays || stats.readingTimeMillis < RhythmTime) return null
    val rows = sittings.startingIn(this).toRhythmGrid(ZoneId.systemDefault())
    return JournalRhythm(rows, days, activityDays.count { it.readingMillis > 0L }).takeIf { it.peakMillis > 0 }
}

internal fun rhythmGrid(
    sessions: List<JournalReadingSession>,
    start: Long,
    end: Long,
    zone: ZoneId = ZoneId.systemDefault(),
): List<List<Long>> = journalSittings(sessions).startingIn(start until end).toRhythmGrid(zone)

private fun List<JournalSitting>.toRhythmGrid(zone: ZoneId): List<List<Long>> {
    val rows = List(Weekdays.size) { LongArray(HoursPerDay) }
    forEachReadingHour(zone) { day, hour, millis ->
        rows[day.ordinal][hour] += millis
    }
    return rows.map { it.toList() }
}

internal fun rhythmHeadline(rows: List<List<Long>>): String {
    val parts = Weekdays.flatMap { day ->
        val hours = rows[day.ordinal]
        val tomorrow = rows[day.plus(1).ordinal]
        listOf(
            "${day.journalName()} mornings" to MorningHours.sumOf { hours[it] },
            "${day.journalName()} afternoons" to AfternoonHours.sumOf { hours[it] },
            "${day.journalName()} evenings" to EveningHours.sumOf { hours[it] },
            "${day.journalName()} nights" to LateHours.sumOf { hours[it] } + EarlyHours.sumOf { tomorrow[it] },
        )
    }
    return parts.maxBy { it.second }.first
}

internal fun DayOfWeek.journalName(): String = getDisplayName(TextStyle.FULL, Locale.US)

internal val Weekdays = DayOfWeek.values().toList()
internal val MorningHours = 5 until 12
internal val LateHours = 22 until HoursPerDay
internal const val RhythmDays = 5
internal const val RhythmTime = 2 * FullHour
private val AfternoonHours = 12 until 17
private val EveningHours = 17 until 22
private val EarlyHours = 0 until MorningHours.first
