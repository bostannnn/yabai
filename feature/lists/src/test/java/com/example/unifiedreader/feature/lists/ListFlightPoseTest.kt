package com.example.unifiedreader.feature.lists

import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ListFlightPoseTest {
    private val folder = Rect(20f, 600f, 380f, 796f)

    @Test
    fun sheetAndNameArriveWithTheRestOfThePage() {
        assertEquals(0f, restComes(0.4f), 0f)
        assertEquals(1f, sheetBelow(0f), 0f)
        assertEquals(0f, sheetBelow(1f), 0f)
        assertEquals(1f, flightName(1f), 0f)
        assertEquals(1f, restComes(1f), 0f)
    }

    @Test
    fun `the window stays the size of the folder until the page has taken over from it`() {
        val page = Rect(0f, 0f, 400f, 900f)

        assertEquals(folder, flightWindow(folder, page, 0f))
        assertEquals(folder, flightWindow(folder, page, FolderHandsOver))
        assertTrue(flightWindow(folder, page, 0.5f).height > folder.height)
        assertEquals(page, flightWindow(folder, page, 1f))
    }
}
