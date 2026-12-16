package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SheetZoomTest {
    private val panel = Rect(0f, 0f, 600f, 1200f)
    private val jacket = Rect(30f, 120f, 230f, 420f)
    private val banner = Rect(390f, 80f, 570f, 350f)
    private val grid = Rect(20f, 550f, 280f, 940f)

    @Test
    fun hiddenPageLandsOnTheSelectedCopyOfTheBook() {
        for (start in listOf(banner, grid)) {
            val frame = sheetZoomFrame(start, jacket, panel, panel.height)
            val slide = Offset(0f, panel.height)
            assertEquals(start, frame.window)
            assertEquals(1f, frame.veil, 0f)
            assertClose(start.topLeft, (jacket.topLeft + slide) * frame.scale + frame.translation)
            assertClose(start.bottomRight, (jacket.bottomRight + slide) * frame.scale + frame.translation)
        }
    }

    @Test
    fun openPageKeepsItsNaturalLayout() {
        val frame = sheetZoomFrame(banner, jacket, panel, 0f)
        assertEquals(panel, frame.window)
        assertEquals(0f, frame.veil, 0f)
        assertEquals(Offset.Zero, frame.translation)
        assertEquals(1f, frame.scale, 0f)
    }

    @Test
    fun draggingBackKeepsTheJacketInsideTheShrinkingWindow() {
        for (start in listOf(banner, grid)) {
            var previous = panel
            for (shift in 0..1200 step 10) {
                val frame = sheetZoomFrame(start, jacket, panel, shift.toFloat())
                val position = (jacket.center + Offset(0f, shift.toFloat())) * frame.scale + frame.translation
                assertTrue(frame.window.contains(position))
                assertTrue(frame.window.width <= previous.width && frame.window.height <= previous.height)
                previous = frame.window
            }
        }
    }

    private fun assertClose(expected: Offset, actual: Offset) {
        assertEquals(expected.x, actual.x, 0.001f)
        assertEquals(expected.y, actual.y, 0.001f)
    }
}
