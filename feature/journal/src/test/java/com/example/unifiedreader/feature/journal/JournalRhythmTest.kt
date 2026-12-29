package com.example.unifiedreader.feature.journal

import java.time.DayOfWeek
import java.time.Instant
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class JournalRhythmTest {
    @Test
    fun `the Chatham rollback advances through the second occurrence of the hour`() {
        val start = Instant.parse("2026-04-04T14:00:00Z").toEpochMilli()
        val session = figureSession(start, 30)
        val pieces = mutableListOf<Pair<Int, Long>>()
        session.forEachReadingHour(start, session.endedAtEpochMillis, ZoneId.of("Pacific/Chatham")) { _, hour, millis ->
            check(millis > 0L)
            pieces.add(hour to millis)
        }
        assertEquals(listOf(2 to 15 * TestMinute, 3 to 15 * TestMinute), pieces)
    }

    @Test
    fun `a two hour wall span shares its active hour across three columns and midnight`() {
        val start = journalDate("2026-12-26", 22, 30)
        val sessions = listOf(figureSession(start, 120).copy(durationMillis = FullHour))
        val overview = computePeriodOverview(JournalSnapshot(sessions = sessions), JournalPeriod.MONTH, start)
        val rows = rhythmGrid(sessions, overview.periodStartEpochMillis, overview.periodEndEpochMillis)
        assertEquals(7, rows.size)
        assertEquals(24, rows.first().size)
        assertEquals(15 * TestMinute, rows[5][22])
        assertEquals(30 * TestMinute, rows[5][23])
        assertEquals(15 * TestMinute, rows[6][0])
        assertEquals("Saturday nights", rhythmHeadline(rows))
        val totals = (0..23).map { hour -> rows.sumOf { it[hour] } }
        assertEquals(overview.hourlyReading(sessions).map { it.totalMillis }, totals)
    }

    @Test
    fun `Monday is first and its early hours join Sunday only for the headline`() {
        val monday = journalDate("2026-12-28")
        val sessions = listOf(
            figureSession(monday - 30 * TestMinute, 30),
            figureSession(monday, 40),
            figureSession(monday + 5 * FullHour, 50),
        )
        val rows = rhythmGrid(sessions, monday - FullHour, monday + 6 * FullHour)
        assertEquals(40 * TestMinute, rows.first()[0])
        assertEquals(30 * TestMinute, rows.last()[23])
        assertEquals("Sunday nights", rhythmHeadline(rows))
        val clipped = rhythmGrid(sessions, monday, monday + 6 * FullHour)
        assertEquals(0L, clipped.last().sum())
        assertEquals("Monday mornings", rhythmHeadline(clipped))
    }

    @Test
    fun `each boundary belongs to the part beginning there`() {
        val monday = journalDate("2026-12-28")
        val names = mapOf(5 to "mornings", 12 to "afternoons", 17 to "evenings", 22 to "nights")
        for ((hour, part) in names) {
            val session = figureSession(monday + hour * FullHour, 10)
            assertEquals("Monday $part", rhythmHeadline(rhythmGrid(listOf(session), monday, monday + 24 * FullHour)))
        }
    }

    @Test
    fun `ties use Monday first and morning before afternoon`() {
        val rows = List(7) { MutableList(24) { 0L } }
        rows[0][5] = FullHour
        rows[0][12] = FullHour
        rows[6][21] = FullHour
        assertEquals("Monday mornings", rhythmHeadline(rows))
    }

    @Test
    fun `the repeated local hour keeps both passes and period clipping keeps only the second`() {
        val start = Instant.parse("2026-11-01T05:00:00Z").toEpochMilli()
        val sessions = listOf(figureSession(start, 120))
        val zone = ZoneId.of("America/New_York")
        val rows = rhythmGrid(sessions, start, start + 2 * FullHour, zone)
        assertEquals(2 * FullHour, rows[DayOfWeek.SUNDAY.ordinal][1])
        val clipped = rhythmGrid(sessions, start + FullHour, start + 2 * FullHour, zone)
        assertEquals(FullHour, clipped.last()[1])
    }

    @Test
    fun `both thresholds are inclusive and a finish alone adds no reading day`() {
        val sessions = (1..5).map { figureSession(journalDate("2026-12-0$it", 12), 24) }
        val snapshot = JournalSnapshot(sessions = sessions)
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, sessions.first().startedAtEpochMillis)
        val rhythm = month.rhythm(sessions)
        assertNotNull(rhythm)
        assertEquals(2 * FullHour, rhythm!!.totalMillis)
        val rows = rhythm.heatRows()
        assertEquals("Monday, no reading time", rows.first().description)
        assertEquals("Tuesday, 12:00, 24 min", rows[1].description)
        assertEquals(1f, rows[1].weights[12], 0f)
        val short = month.copy(stats = month.stats.copy(readingTimeMillis = 2 * FullHour - 1))
        assertNull(short.rhythm(sessions))
        val marked = month.activityDays.last().copy(readingMillis = 0L, finishedBooks = 1)
        assertNull(month.copy(activityDays = month.activityDays.dropLast(1) + marked).rhythm(sessions))
    }
}
