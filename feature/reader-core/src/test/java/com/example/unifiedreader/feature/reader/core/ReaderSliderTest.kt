package com.example.unifiedreader.feature.reader.core

import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderSliderTest {
    @Test
    fun chapterTicksMirrorOnlyTheInteriorMarks() {
        val marks = listOf(0f, 0.125f, 0.25f, 0.25f, 0.75f, 1f)
        assertEquals(listOf(8f, 16f, 48f), tickPositions(marks))
        assertEquals(listOf(56f, 48f, 16f), tickPositions(marks, isRightToLeft = true))
        assertEquals(emptyList<Float>(), tickPositions(emptyList()))
        assertEquals(listOf(32f), tickPositions(listOf(0.05f, 0.5f, 0.95f)))
    }

    @Test
    fun denseChaptersKeepTheFirstTickAndMeasureFromTheLastVisibleOne() {
        val marks = (128..1023).map { it / 1024f }
        // 62 would stand 2 from the end: none closer to an end than to each other.
        val expected = listOf(8f, 14f, 20f, 26f, 32f, 38f, 44f, 50f, 56f)
        assertEquals(expected, tickPositions(marks))
        assertEquals(expected.map { 64f - it }, tickPositions(marks, isRightToLeft = true))
    }

    private fun tickPositions(marks: List<Float>, isRightToLeft: Boolean = false): List<Float> = buildList {
        forEachChapterTick(marks, width = 64f, minSpacing = 6f, isRightToLeft = isRightToLeft) { _, x -> add(x) }
    }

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
