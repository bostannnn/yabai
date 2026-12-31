package com.example.unifiedreader.feature.journal

internal fun String.spokenJournalTime(): String = replace(ShortTimeLabel, ShortTimeSpoken)

internal fun spokenDuration(millis: Long): String {
    if (millis in 1L until JournalMinuteMillis) return ShortTimeSpoken
    val minutes = (millis / JournalMinuteMillis).coerceAtLeast(1L).toInt()
    val hours = minutes / MinutesPerHour
    val rest = minutes % MinutesPerHour
    return listOfNotNull(
        hours.takeIf { it > 0 }?.counted("hour"),
        rest.takeIf { it > 0 }?.counted("minute"),
    ).joinToString(" ")
}

private const val MinutesPerHour = 60
