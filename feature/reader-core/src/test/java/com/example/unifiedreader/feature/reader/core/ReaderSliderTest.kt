package com.example.unifiedreader.feature.reader.core

import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderSliderTest {
    @Test
    fun pageOneStartsAtZeroButCountsTowardThePercentage() {
        assertEquals(0f, readerPagePosition(0, 4))
        assertEquals(0.25f, readerPagePercent(0, 4))
        assertEquals(1f / 3, readerPagePosition(1, 4))
        assertEquals(0.5f, readerPagePercent(1, 4))
        assertEquals(1f, readerPagePosition(3, 4))
        assertEquals(1f, readerPagePercent(3, 4))
    }

    @Test
    fun seekingToTheKnobReturnsTheSamePageInEitherDirection() {
        for (count in listOf(1, 2, 10, 513)) {
            for (index in 0 until count) {
                val position = readerPagePosition(index, count)
                assertEquals(index, readerSeekPage(position, count))
                val mirrored = readerSliderFraction(position, true)
                assertEquals(index, readerSeekPage(readerSliderFraction(mirrored, true), count))
            }
        }
    }

    @Test
    fun outOfBoundsSeeksClampAndTiesRoundUp() {
        assertEquals(0, readerSeekPage(-1f, 4))
        assertEquals(2, readerSeekPage(0.5f, 4))
        assertEquals(3, readerSeekPage(1.2f, 4))
        assertEquals(0f, readerPagePosition(-1, 4))
        assertEquals(1f, readerPagePosition(4, 4))
        assertEquals(0.25f, readerPagePercent(-1, 4))
        assertEquals(1f, readerPagePercent(9, 4))
    }

    @Test
    fun emptyAndSinglePageBooksHaveNoSeekDistance() {
        for (count in listOf(-1, 0, 1)) {
            assertEquals(0f, readerPagePosition(0, count))
            assertEquals(0, readerSeekPage(1f, count))
            assertEquals(0, readerSliderRange(0f, count).steps)
        }
        assertEquals(0f, readerPagePercent(0, 0))
        assertEquals(1f, readerPagePercent(0, 1))
    }

    @Test
    fun twoStopAccessibilityMovesInEitherDirectionWithoutChangingTouchRounding() {
        assertEquals(1, readerAccessiblePage(0.05f, 2, 0))
        assertEquals(0, readerAccessiblePage(0.95f, 2, 1))
        assertEquals(0, readerAccessiblePage(0f, 2, 0))
        assertEquals(1, readerAccessiblePage(1f, 2, 1))
        assertEquals(0, readerAccessiblePage(0.05f, 3, 0))
        assertEquals(0, readerSeekPage(0.05f, 2))
    }

    @Test
    fun accessibilityUsesTheKnobPositionDirectly() {
        val page = readerSliderRange(1f / 3, 4)
        assertEquals(1f / 3, page.current)
        assertEquals(2, page.steps)
        assertEquals(0, readerSliderRange(0.42f, null).steps)
        assertEquals(0.42f, readerSliderRange(0.42f, null).current)
    }
}
