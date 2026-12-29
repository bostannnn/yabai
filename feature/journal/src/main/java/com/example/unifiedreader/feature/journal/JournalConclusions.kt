package com.example.unifiedreader.feature.journal

import java.time.DayOfWeek

internal fun readingTimeConclusion(hours: List<JournalTimeBucket>, readingDays: Int): String? {
    val total = hours.sumOf(JournalTimeBucket::totalMillis)
    if (readingDays < TimeDays || total < FullHour || hours.size != HoursPerDay) return null
    val late = LateHours.sumOf { hours[it].totalMillis }
    val early = BeforeNine.sumOf { hours[it].totalMillis }
    return when {
        late > total / 2 -> "More than half of your reading was after ten in the evening."
        early > total / 2 -> "More than half of your reading was before nine in the morning."
        else -> peakConclusion(hours)
    }
}

private fun peakConclusion(hours: List<JournalTimeBucket>): String? {
    val (start, length) = journalReadingHours(hours) ?: return null
    val end = (start + length) % HoursPerDay
    return "Most of your reading was between ${hourLabel(start)} and ${hourLabel(end)}."
}

internal fun rhythmConclusion(rhythm: JournalRhythm): String? {
    val total = rhythm.totalMillis
    if (rhythm.readingDays < RhythmDays || total < RhythmTime) return null
    val workdays = rhythm.rows.take(DayOfWeek.FRIDAY.value)
    val mornings = workdays.sumOf { row -> MorningHours.sumOf { row[it] } }
    val weekend = total - workdays.sumOf { it.sum() }
    return when {
        rhythm.timedDays >= QuietDays && mornings < total * QuietShare -> "Almost none of your reading is on weekday mornings."
        weekend * 2 >= total -> "Weekends take ${Percent * weekend / total}% of your reading."
        else -> null
    }
}

internal fun sittingsConclusion(sittings: List<JournalSitting>, typicalMillis: Long, shortCount: Int): String? {
    if (sittings.size < MinimumSittings) return null
    val longest = sittings.maxBy(JournalSitting::readingMillis)
    val time = longest.readingMillis
    val unique = sittings.count { it.readingMillis == time } == 1
    val count = sittings.size.counted("sitting")
    return when {
        unique && (time >= FullHour || time >= typicalMillis * 2) -> {
            val date = journalLongDate(longest.startedAtEpochMillis)
            "Of $count, the longest was ${journalOverviewDuration(time)} on $date."
        }
        shortCount > sittings.size / 2 -> "$shortCount of your $count were under 15 minutes."
        else -> null
    }
}

private const val TimeDays = 3
private val BeforeNine = 0 until 9
private const val QuietDays = 10
private const val QuietShare = 0.03
private const val Percent = 100L
