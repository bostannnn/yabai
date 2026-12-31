package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.clockLabel
import java.text.SimpleDateFormat
import java.time.ZoneId
import java.util.Calendar
import java.util.Date
import java.util.Locale

internal val JournalReadingEventType.label: String
    get() = when (this) {
        JournalReadingEventType.STARTED -> "Started"
        JournalReadingEventType.CONTINUED -> "Continued"
        JournalReadingEventType.FINISHED -> "Finished"
    }

internal fun JournalReadingEvent.progressLabel(): String {
    val pagePart = if (toPage != null && pageCount != null) {
        fromPage?.let { "$it -> $toPage / $pageCount" } ?: "$toPage / $pageCount"
    } else {
        null
    }
    val percentPart = toPercent?.let { percent ->
        val to = (percent * 100).toInt()
        fromPercent?.let { from -> "${(from * 100).toInt()}% -> $to%" } ?: "$to%"
    }
    return listOfNotNull(pagePart, percentPart).firstOrNull() ?: formatDateTime(occurredAtEpochMillis)
}

internal fun Int.stars(): String = buildString {
    repeat(this@stars.coerceIn(1, 10)) { append("*") }
    repeat(10 - this@stars.coerceIn(1, 10)) { append("·") }
}

internal fun SourceType.displayName(): String = name.displayName()

internal fun String.displayName(): String = lowercase().replaceFirstChar(Char::uppercase)

internal fun formatShortDate(
    epochMillis: Long,
): String = SimpleDateFormat("d MMM", Locale.US).format(Date(epochMillis))

internal fun formatDateTime(epochMillis: Long): String {
    val date = SimpleDateFormat("MMM d", Locale.US).format(Date(epochMillis))
    return "$date, ${clockLabel(epochMillis, ZoneId.systemDefault(), withAmPm = true)}"
}

internal fun localDateKey(
    epochMillis: Long,
): Int {
    val calendar = Calendar.getInstance(Locale.US).apply {
        timeInMillis = epochMillis
    }
    return calendar.get(Calendar.YEAR) * 1000 + calendar.get(Calendar.DAY_OF_YEAR)
}

internal fun journalLongDate(epochMillis: Long): String =
    SimpleDateFormat("EEEE d MMMM", Locale.US).format(Date(epochMillis))

/** Keep second precision for individual lengths and estimates. Totals share the Days labels. */
internal fun journalTotalDuration(millis: Long): String =
    if (millis in 1L until JournalMinuteMillis) ShortTimeLabel else journalOverviewDuration(millis)

internal fun journalOverviewDuration(millis: Long): String {
    val seconds = java.time.Duration.ofMillis(millis).seconds
    return when {
        millis <= 0L -> "0 sec"
        seconds == 0L -> "<1 sec"
        seconds < ClockBase -> "$seconds sec"
        else -> formatJournalMinutes(millis).removeSuffix(" 0 min")
    }
}

private const val ClockBase = 60
