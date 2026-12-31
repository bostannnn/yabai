package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.clockLabel
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit

internal const val FullHour = 3_600_000L
internal const val HoursPerDay = 24

/** The chart ends at 24:00, distinct from its first tick at midnight. */
internal fun hourLabel(hour: Int): String =
    if (hour == HoursPerDay) "24:00" else clockLabel(LocalTime.of(hour, 0))

internal fun List<JournalSitting>.forEachReadingHour(
    zone: ZoneId = ZoneId.systemDefault(),
    consume: (DayOfWeek, Int, Long) -> Unit,
) {
    for (visit in this) {
        for (span in visit.spans) span.splitHours(zone, consume)
    }
}

/** Round cumulative shares so the last bucket closes the total to the millisecond. */
private fun JournalClockSpan.splitHours(zone: ZoneId, consume: (DayOfWeek, Int, Long) -> Unit) {
    var cursor = start
    var counted = 0L
    while (cursor < end) {
        val local = Instant.ofEpochMilli(cursor).atZone(zone)
        // Advance the clock label first. Both occurrences of a repeated hour belong to the same cell.
        val nextHour = local.toLocalDateTime().truncatedTo(ChronoUnit.HOURS).plusHours(1)
        // A partial-hour overlap can resolve the next label to an instant behind us.
        val boundary = nextHour.atZone(zone).toInstant().toEpochMilli()
        val next = minOf(end, if (boundary > cursor) boundary else nextHour.toInstant(local.offset).toEpochMilli())
        val through = through(next)
        consume(local.dayOfWeek, local.hour, through - counted)
        counted = through
        cursor = next
    }
}
