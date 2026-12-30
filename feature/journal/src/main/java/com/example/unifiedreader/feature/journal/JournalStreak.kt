package com.example.unifiedreader.feature.journal

internal fun JournalSnapshot.readingEpochDays(): Set<Long> = countedReading(events, sessions).readingDays()

/** Visit each run once, starting at its first day. Ignore future-dated imports. */
internal fun bestReadingRun(today: Long, daysRead: Set<Long>): Int {
    var best = 0
    for (first in daysRead) {
        if (first > today || first - 1 in daysRead) continue
        var last = first
        while (last < today && last + 1 in daysRead) last++
        best = maxOf(best, (last - first + 1).toInt())
    }
    return best
}

internal fun currentReadingRun(today: Long, daysRead: Set<Long>): Int? {
    val last = if (today in daysRead) today else today - 1
    if (last !in daysRead) return null
    var first = last
    while (first - 1 in daysRead) first--
    return (last - first + 1).toInt()
}

internal class JournalStreak(summary: JournalSummary) {
    private val best = summary.bestThroughToday ?: summary.longestRun?.length ?: 0
    private val now = summary.currentRun ?: 0
    val label = if (summary.isCurrent) "In a row now" else "Longest run"
    val value = if (summary.isCurrent) "${now.counted("day")} · best $best" else best.counted("day")
}
