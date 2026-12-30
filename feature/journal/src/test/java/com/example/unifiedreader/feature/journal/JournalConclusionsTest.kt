package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalConclusionsTest {
    @Test
    fun `a strict majority after ten or before nine wins over the peak`() {
        assertEquals(
            "More than half of your reading was after ten in the evening.",
            readingTimeConclusion(hours(22 to 24, 23 to 7, 9 to 29), 3),
        )
        assertEquals(
            "More than half of your reading was before nine in the morning.",
            readingTimeConclusion(hours(8 to 31, 9 to 29), 3),
        )
        assertEquals(
            "Most of your reading was between 21:00 and 23:00.",
            readingTimeConclusion(hours(21 to 30, 22 to 30), 3),
        )
    }

    @Test
    fun `a peak can cross midnight but thin and evenly spread hours say nothing`() {
        assertEquals(
            "Most of your reading was between 23:00 and 01:00.",
            readingTimeConclusion(hours(23 to 30, 0 to 30), 3),
        )
        assertNull(readingTimeConclusion(hours(22 to 60), 2))
        assertNull(readingTimeConclusion(hours(8 to 59), 5))
        assertNull(readingTimeConclusion(hours(0 to 20, 8 to 10, 12 to 20, 18 to 10), 4))
        assertNull(readingTimeConclusion(hours(), 0))
    }

    @Test
    fun `quiet weekday mornings need ten days and strictly less than three percent`() {
        assertEquals("Almost none of your reading is on weekday mornings.", rhythm(10, morning = 5, weekend = 120).conclusion)
        assertEquals("Weekends take 60% of your reading.", rhythm(10, morning = 6, weekend = 120).conclusion)
        assertEquals("Weekends take 60% of your reading.", rhythm(9, morning = 5, weekend = 120).conclusion)
        assertNull(rhythm(9, morning = 5, weekend = 90).conclusion)
        assertNull(rhythm(4, morning = 10, weekend = 150).conclusion)
    }

    @Test
    fun `a progress only day does not make ten days with recorded time`() {
        val sessions = (10..18).map { figureSession(journalDate("2026-12-$it", 18), 20) }
        val progress = figureEvent(journalDate("2026-12-19", 18), JournalReadingEventType.CONTINUED)
        val snapshot = JournalSnapshot(events = listOf(progress), sessions = sessions)
        val month = computePeriodOverview(snapshot, JournalPeriod.MONTH, progress.occurredAtEpochMillis)
        val rhythm = month.rhythm(sessions)!!
        assertEquals(10, rhythm.readingDays)
        assertEquals(9, rhythm.timedDays)
        assertNull(rhythm.conclusion)
    }

    @Test
    fun `only all weekend reading reaches one hundred percent`() {
        assertEquals("Weekends take 99% of your reading.", rhythm(5, morning = 0, weekend = 199).conclusion)
        assertEquals("Weekends take 100% of your reading.", rhythm(5, morning = 0, weekend = 200).conclusion)
    }

    @Test
    fun `a unique long sitting gets its start date before any short majority`() {
        val figures = sittingFigures(figureSittings(160, 10, 10))!!
        assertEquals("Of 3 sittings, the longest was 2 h 40 min on Sunday 27 December.", figures.conclusion)
        val twice = sittingFigures(figureSittings(40, 20, 20))!!
        assertEquals("Of 3 sittings, the longest was 40 min on Sunday 27 December.", twice.conclusion)
    }

    @Test
    fun `a short majority comes second and an ordinary or tied longest gets no claim`() {
        assertEquals("3 of your 4 sittings were under 15 minutes.", sittingFigures(figureSittings(5, 8, 9, 15))!!.conclusion)
        assertNull(sittingFigures(figureSittings(15, 20, 21))!!.conclusion)
        assertNull(sittingFigures(figureSittings(15, 60, 60))!!.conclusion)
        assertNull(sittingsConclusion(figureSittings(100, 1), 100 * TestMinute, 1))
    }

    private fun hours(vararg minutes: Pair<Int, Int>): List<JournalTimeBucket> {
        val byHour = minutes.toMap()
        return List(24) { hour ->
            JournalTimeBucket(hour, hour.toString(), (byHour[hour] ?: 0) * TestMinute, 0L)
        }
    }

    private fun rhythm(days: Int, morning: Int, weekend: Int): JournalRhythm {
        val rows = List(7) { MutableList(24) { 0L } }
        rows[0][5] = morning * TestMinute
        rows[4][12] = (200 - morning - weekend) * TestMinute
        rows[5][19] = weekend * TestMinute
        return JournalRhythm(rows, days, timedDays = days)
    }
}
