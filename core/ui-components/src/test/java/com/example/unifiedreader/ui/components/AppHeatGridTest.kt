package com.example.unifiedreader.ui.components

import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AppHeatGridTest {
    @Test
    fun `the gaps are between cells`() {
        assertEquals(10f, heatCellSide(286f, 24, 2f), 0f)
        assertEquals(16f, heatCellSide(16f, 1, 2f), 0f)
        assertEquals(0f, heatCellSide(40f, 24, 2f), 0f)
    }

    @Test
    fun `unequal hour labels sit at the grid edges and the gaps at six twelve and eighteen`() {
        val widths = intArrayOf(16, 20, 12, 18, 14)
        val positions = IntArray(widths.size)
        with(HeatGridAxis(24)) {
            val density = Density(1f)
            // 24 cells of 10 px with 2 px gaps. Interior marks centre on 71, 143 and 215.
            density.arrange(286, widths, LayoutDirection.Ltr, positions)
            assertEquals(listOf(0, 61, 137, 206, 272), positions.toList())
            density.arrange(286, widths, LayoutDirection.Rtl, positions)
            assertEquals(listOf(270, 205, 137, 62, 0), positions.toList())
        }
    }

    @Test
    fun `even the faintest reading clears the empty cell in both modes`() {
        for (contrast in listOf(false, true)) {
            assertEquals(0.06f, heatCellAlpha(0f, contrast), 0f)
            val floor = if (contrast) 0.6f else 0.36f
            assertEquals(floor, heatCellAlpha(Float.MIN_VALUE, contrast), 0f)
            assertTrue(heatCellAlpha(0.5f, contrast) > floor)
            assertEquals(1f, heatCellAlpha(1f, contrast), 0f)
        }
    }

    @Test
    fun `out of range weights stay within the scale`() {
        assertEquals(0.06f, heatCellAlpha(-1f, false), 0f)
        assertEquals(1f, heatCellAlpha(2f, true), 0f)
        assertEquals(0.68f, heatCellAlpha(0.5f, false), 0.0001f)
        assertEquals(0.8f, heatCellAlpha(0.5f, true), 0.0001f)
    }
}
