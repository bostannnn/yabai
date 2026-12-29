package com.example.unifiedreader.ui.components

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Test

class AppFactRowTest {
    @Test
    fun `four equal columns fit at the sheet inset and fall back to pairs below it`() {
        val width = AppLayout.sheetWidth - AppLayout.inset * 2
        assertEquals(4, factColumns(4, width, 1f))
        assertEquals(2, factColumns(4, width - 1.dp, 1f))
        assertEquals(2, factColumns(4, width, 1.1f))
        assertEquals(2, factColumns(4, 600.dp, 1.3f))
    }

    @Test
    fun `only the available facts need space`() {
        assertEquals(3, factColumns(3, 280.dp, 1f))
        assertEquals(2, factColumns(3, 260.dp, 1f))
        assertEquals(1, factColumns(1, 200.dp, 2f))
        assertEquals(0, factColumns(0, 200.dp, 1f))
    }
}
