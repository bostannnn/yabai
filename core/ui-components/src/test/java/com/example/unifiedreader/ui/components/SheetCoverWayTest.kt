package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SheetCoverWayTest {
    private val way = SheetCoverWay(home = Rect(100f, 300f, 300f, 600f), place = Rect(1500f, 200f, 1700f, 500f))

    @Test
    fun `the cover starts on the page and ends in the panel`() {
        assertEquals(way.home, way.at(0f, rise = 40f))
        assertEquals(way.place, way.at(1f, rise = 40f).rounded())
    }

    @Test
    fun `it is home before the panel counts as gone`() {
        assertEquals(way.home, way.at(SheetGone, rise = 40f))
    }

    @Test
    fun `it rises on its way and keeps its proportions`() {
        val half = way.at(0.51f, rise = 40f)
        assertTrue(half.top < 250f - 35f)
        assertEquals(1.5f, half.height / half.width, 0.001f)
    }

    private fun Rect.rounded() = Rect(
        kotlin.math.round(left), kotlin.math.round(top), kotlin.math.round(right), kotlin.math.round(bottom),
    )
}
