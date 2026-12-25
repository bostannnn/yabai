package com.example.unifiedreader.feature.journal

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalPanelsTest {
    @Test
    fun `the curve stands each value over its label and stops at today`() {
        val points = journalCurvePoints(listOf(0L, 50L, 100L, 0L, 0L), last = 2, width = 100f, top = 10f, bottom = 110f)

        assertEquals(listOf(10f, 30f, 50f), points.map { it.x })
        assertEquals(listOf(110f, 60f, 10f), points.map { it.y })
    }

    @Test
    fun `a curve with nothing in it lies on the ground`() {
        val points = journalCurvePoints(List(3) { 0L }, last = 5, width = 90f, top = 0f, bottom = 40f)

        assertEquals(3, points.size)
        assertTrue(points.all { it.y == 40f })
        assertEquals(emptyList<Any>(), journalCurvePoints(emptyList(), last = 3, width = 90f, top = 0f, bottom = 40f))
    }

    @Test
    fun `covers never get smaller than a phone's`() {
        assertEquals(2, journalCoverColumns(180.dp))
        assertEquals(3, journalCoverColumns(400.dp))
        assertEquals(12, journalCoverColumns(4000.dp))
    }
}
