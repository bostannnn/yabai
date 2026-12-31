package com.example.unifiedreader.feature.reader.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReaderEndSwipeTest {
    @Test
    fun distanceMustExceedTheMinimumInPixels() {
        assertEquals(48, ReaderEndSwipe.MinDistanceDp)
        assertFalse(ReaderEndSwipe.Left.goesOn(dx = -48f, dy = 0f, minDistancePx = 48f))
        assertTrue(ReaderEndSwipe.Left.goesOn(dx = -49f, dy = 0f, minDistancePx = 48f))
        assertFalse(ReaderEndSwipe.Right.goesOn(dx = 72f, dy = 0f, minDistancePx = 72f))
    }

    @Test
    fun diagonalEqualityCountsForEitherSignOfTheCrossAxis() {
        for (across in listOf(-60f, 60f)) {
            assertTrue(ReaderEndSwipe.Left.goesOn(dx = -72f, dy = across, minDistancePx = 48f))
            assertFalse(ReaderEndSwipe.Left.goesOn(dx = -71f, dy = across, minDistancePx = 48f))
            assertTrue(ReaderEndSwipe.Right.goesOn(dx = 72f, dy = across, minDistancePx = 48f))
            assertFalse(ReaderEndSwipe.Right.goesOn(dx = 71f, dy = across, minDistancePx = 48f))
            assertTrue(ReaderEndSwipe.Up.goesOn(dx = across, dy = -72f, minDistancePx = 48f))
            assertFalse(ReaderEndSwipe.Up.goesOn(dx = across, dy = -71f, minDistancePx = 48f))
        }
    }
}
