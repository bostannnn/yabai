package com.example.unifiedreader.feature.journal

import java.time.LocalDate

/** As in [computeActivityDays], each session day and each non-finish event gives positive [heatValue]. */
internal fun JournalSnapshot.readingEpochDays(): Set<Long> = buildSet {
    for (event in events) {
        if (event.eventType != JournalReadingEventType.FINISHED) add(localDate(event.occurredAtEpochMillis).toEpochDay())
    }
    for (session in sessions) {
        for (key in session.activeDayKeys(null, null)) {
            add(LocalDate.ofYearDay(key / DayKeyBase, key % DayKeyBase).toEpochDay())
        }
    }
}

private const val DayKeyBase = 1000

internal fun currentReadingRun(today: Long, daysRead: Set<Long>): Int? {
    val last = if (today in daysRead) today else today - 1
    if (last !in daysRead) return null
    var first = last
    while (first - 1 in daysRead) first--
    return (last - first + 1).toInt()
}

internal class JournalStreak(summary: JournalSummary) {
    private val best = summary.longestRun?.length ?: 0
    private val now = summary.currentRun ?: 0
    val label = if (summary.isCurrent) "In a row now" else "Longest run"
    val value = if (summary.isCurrent) "${now.counted("day")} · best $best" else best.counted("day")
}
