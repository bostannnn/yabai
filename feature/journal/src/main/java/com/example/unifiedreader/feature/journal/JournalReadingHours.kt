package com.example.unifiedreader.feature.journal

import java.time.DayOfWeek
import java.time.Instant
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.util.Locale

internal const val FullHour = 3_600_000L
internal const val HoursPerDay = 24

internal fun hourLabel(hour: Int): String = String.format(Locale.US, "%02d:00", hour)

/** Reading time and Your rhythm split at the same local boundaries and round the same share of active time. */
internal fun JournalReadingSession.forEachReadingHour(
    start: Long,
    end: Long,
    zone: ZoneId = ZoneId.systemDefault(),
    consume: (DayOfWeek, Int, Long) -> Unit,
) {
    var cursor = maxOf(start, startedAtEpochMillis)
    val stop = minOf(end, endedAtEpochMillis)
    while (cursor < stop) {
        val local = Instant.ofEpochMilli(cursor).atZone(zone)
        // Advance the clock label first. Both occurrences of a repeated hour belong to the same cell.
        val nextHour = local.toLocalDateTime().truncatedTo(ChronoUnit.HOURS).plusHours(1)
        // A partial-hour overlap can resolve the next label to an instant behind us.
        val boundary = nextHour.atZone(zone).toInstant().toEpochMilli()
        val next = minOf(stop, if (boundary > cursor) boundary else nextHour.toInstant(local.offset).toEpochMilli())
        consume(local.dayOfWeek, local.hour, activeDurationWithin(cursor, next))
        cursor = next
    }
}
