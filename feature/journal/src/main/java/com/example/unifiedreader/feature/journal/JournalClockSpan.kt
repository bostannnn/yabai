package com.example.unifiedreader.feature.journal

import kotlin.math.roundToLong

internal class JournalClockSpan(val start: Long, val end: Long, val active: Long) {
    val length get() = end - start

    fun through(at: Long): Long =
        (active.toDouble() * (at - start).coerceIn(0L, length) / length).roundToLong()
}

/** At a session boundary, the rates change. The two running totals allow a range query by subtraction. */
private class Boundary {
    var fullChange = 0
    var rateChange = 0.0
    var extraChange = 0.0
    var occupied = 0.0
    var spareThrough = 0.0
    var displacedThrough = 0.0

    fun change(rate: Double, direction: Int) {
        if (rate >= 1.0) fullChange += direction else rateChange += rate * direction
    }
}

private val JournalReadingSession.rate get() = durationMillis.toDouble() / (endedAtEpochMillis - startedAtEpochMillis)

/**
 * Keep each session's activity at its own times. Fully active sessions occupy their intervals first.
 * Only where demand exceeds clock time can a partial session need to use spare time elsewhere
 * inside that same session. Two sweeps avoid scanning the list of open sessions at every boundary.
 */
internal fun List<JournalReadingSession>.clockSpans(): List<JournalClockSpan> {
    if (size == 1) {
        val session = first()
        val length = session.endedAtEpochMillis - session.startedAtEpochMillis
        return listOf(JournalClockSpan(session.startedAtEpochMillis, session.endedAtEpochMillis, minOf(length, session.durationMillis)))
    }
    val boundaries = sortedMapOf<Long, Boundary>()
    for (session in this) {
        boundaries.getOrPut(session.startedAtEpochMillis) { Boundary() }.change(session.rate, 1)
        boundaries.getOrPut(session.endedAtEpochMillis) { Boundary() }.change(session.rate, -1)
    }
    val intervals = boundaries.keys.zipWithNext()
    boundaries.measure(intervals)
    for (session in this) {
        val start = boundaries.getValue(session.startedAtEpochMillis)
        val end = boundaries.getValue(session.endedAtEpochMillis)
        val room = end.spareThrough - start.spareThrough
        if (room > 0 && session.rate < 1.0) {
            val extra = session.rate * (end.displacedThrough - start.displacedThrough) / room
            start.extraChange += extra
            end.extraChange -= extra
        }
    }
    var extra = 0.0
    var active = 0.0
    return intervals.mapNotNull { (start, end) ->
        val boundary = boundaries.getValue(start)
        extra += boundary.extraChange
        val rate = boundary.occupied + extra.coerceIn(0.0, 1.0) * (1.0 - boundary.occupied)
        val before = active.roundToLong()
        active += rate * (end - start)
        val millis = active.roundToLong() - before
        if (millis == 0L) null else JournalClockSpan(start, end, millis)
    }
}

/** Integrate spare milliseconds and the time displaced per unit of partial activity. */
private fun Map<Long, Boundary>.measure(intervals: List<Pair<Long, Long>>) {
    var full = 0
    var partial = 0.0
    for ((start, end) in intervals) {
        val here = getValue(start)
        val next = getValue(end)
        full += here.fullChange
        partial += here.rateChange
        here.occupied = if (full > 0) 1.0 else partial.coerceIn(0.0, 1.0)
        val displaced = when {
            full > 0 -> 1.0
            partial > 1.0 -> 1.0 - 1.0 / partial
            else -> 0.0
        }
        next.displacedThrough = here.displacedThrough + displaced * (end - start)
        next.spareThrough = here.spareThrough + (1.0 - here.occupied) * (end - start)
    }
}
