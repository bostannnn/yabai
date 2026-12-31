package com.example.unifiedreader.feature.journal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalSittingsTest {
    @Test
    fun `two short sessions join before the Days cutoff and overlap counts only once`() {
        val start = journalDate("2026-12-29", 9)
        fun short(at: Long) = figureSession(at, 1).copy(endedAtEpochMillis = at + 35_000L, durationMillis = 35_000L)
        val first = short(start)
        fun rows(second: JournalReadingSession): List<JournalDaysRow.Sitting> {
            val snapshot = JournalStateComputer { start }.snapshot(emptyList(), listOf(first, second), emptyList())
            return journalDays(computePeriodOverview(snapshot, JournalPeriod.MONTH, start), snapshot, start)
                .filterIsInstance<JournalDaysRow.Sitting>()
        }
        val later = short(start + 2 * TestMinute)
        assertEquals(70_000L, journalSittings(listOf(first, later)).single().readingMillis)
        assertEquals("1 min", rows(later).single().duration)
        assertEquals(0, rows(short(start + 10_000L)).size)
    }

    @Test
    fun `nested sessions keep the furthest end and its position without double counting`() {
        val outer = figureSession(0, 60).copy(toPage = 90, toPercent = 0.9)
        val inner = figureSession(5 * TestMinute, 5)
        val later = figureSession(25 * TestMinute, 10).copy(toPage = 40, toPercent = 0.4)
        val visit = journalSittings(listOf(later, outer, inner)).single()
        assertEquals(listOf(outer, inner, later), visit.sessions)
        assertEquals(60 * TestMinute, visit.readingMillis)
        assertEquals(outer.endedAtEpochMillis, visit.endedAtEpochMillis)
        assertEquals(outer.toPage, visit.toPage)
        assertEquals(outer.toPercent, visit.toPercent)
    }

    @Test
    fun `nonpositive durations and empty or reversed intervals cannot bridge two visits`() {
        val first = figureSession(0, 5)
        val bridge = figureSession(10 * TestMinute, 5)
        val last = figureSession(19 * TestMinute, 5)
        val invalid = listOf(
            bridge.copy(durationMillis = 0),
            bridge.copy(durationMillis = -TestMinute),
            bridge.copy(endedAtEpochMillis = bridge.startedAtEpochMillis),
            bridge.copy(endedAtEpochMillis = bridge.startedAtEpochMillis - 1),
        )
        for (session in invalid) {
            val visits = journalSittings(listOf(first, session, last))
            assertEquals(listOf(listOf(first), listOf(last)), visits.map { it.sessions })
        }
    }

    @Test
    fun `nine minutes fifty nine joins and exactly ten minutes starts another sitting`() {
        val first = figureSession(0L, 3).copy(fromPage = 7, fromPercent = 0.1)
        val second = figureSession(first.endedAtEpochMillis + 599_000L, 4).copy(toPage = 20, toPercent = 0.4)
        val third = figureSession(second.endedAtEpochMillis + 600_000L, 2)
        val visits = journalSittings(listOf(third, first, second))
        assertEquals(2, visits.size)
        val visit = visits.first()
        assertEquals(listOf(first, second), visit.sessions)
        assertEquals(0L, visit.startedAtEpochMillis)
        assertEquals(second.endedAtEpochMillis, visit.endedAtEpochMillis)
        assertEquals(7 * TestMinute, visit.readingMillis)
        assertEquals(7, visit.fromPage)
        assertEquals(20, visit.toPage)
        assertEquals(0.1, visit.fromPercent)
        assertEquals(0.4, visit.toPercent)
        assertEquals(listOf(third), visits.last().sessions)
    }

    @Test
    fun `interleaved books keep separate visits ordered by start even when the first ends last`() {
        val first = figureSession(0, 5, "a")
        val other = figureSession(6 * TestMinute, 2, "b")
        val back = figureSession(9 * TestMinute, 20, "a").copy(durationMillis = TestMinute)
        val visits = journalSittings(listOf(back, other, first))
        assertEquals(listOf("a", "b"), visits.map { it.item.itemId })
        assertEquals(listOf(first, back), visits.first().sessions)
        assertEquals(6 * TestMinute, visits.first().readingMillis)
        assertEquals(emptyList<JournalSitting>(), journalSittings(emptyList()))
    }

    @Test
    fun `the whole visit belongs to its start month across midnight including a later session`() {
        val midnight = journalDate("2027-01-01")
        val sessions = listOf(
            figureSession(midnight - 10 * TestMinute, 15),
            figureSession(midnight + 7 * TestMinute, 5),
            figureSession(midnight, 1, "other"),
        )
        val snapshot = JournalSnapshot(sessions = sessions)
        val december = computePeriodOverview(snapshot, JournalPeriod.MONTH, midnight - 1)
        val january = computePeriodOverview(snapshot, JournalPeriod.MONTH, midnight)
        val visits = journalSittings(sessions)
        assertEquals(20 * TestMinute, visits.startingIn(december).single().readingMillis)
        assertEquals(midnight + 12 * TestMinute, visits.first().endedAtEpochMillis)
        assertEquals("other", visits.startingIn(january).single().item.itemId)
    }

    @Test
    fun `typical takes the lower median by count`() {
        assertEquals(5 * TestMinute, sittingFigures(figureSittings(5, 5, 5, 50))!!.typicalMillis)
        assertEquals(20 * TestMinute, sittingFigures(figureSittings(30, 20, 10))!!.typicalMillis)
        assertNull(sittingFigures(figureSittings(1, 2)))
    }

    @Test
    fun `fifteen and thirty open groups and an hour still belongs to the third`() {
        val visits = figureSittings(14, 15, 29, 30, 59, 60, 61)
        val figures = sittingFigures(visits)!!
        assertEquals(listOf(1, 2, 3, 1), figures.groups.map { it.count })
        assertEquals(3, figures.largest)
        assertEquals(listOf(3, 0, 0, 0), sittingFigures(figureSittings(1, 2, 3))!!.groups.map { it.count })
    }
}
