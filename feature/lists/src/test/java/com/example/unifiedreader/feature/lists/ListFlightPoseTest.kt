package com.example.unifiedreader.feature.lists

import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ListFlightPoseTest {
    private val folder = Rect(20f, 600f, 380f, 796f)
    private val covers = List(3) { index ->
        ListFlightCover(
            "book$index", index,
            from = Rect(200f + index * 24f, 620f, 276f + index * 24f, 734f),
            to = Rect(20f + index * 125f, 420f, 135f + index * 125f, 592f),
        )
    }

    @Test
    fun `everything starts in the folder and ends on the page`() {
        covers.forEach { cover ->
            assertEquals(cover.from, flightCover(cover, 0f, arc = 30f))
            val landed = flightCover(cover, 1f, arc = 30f)
            assertEquals(cover.to.left, landed.left, 0.01f)
            assertEquals(cover.to.top, landed.top, 0.01f)
            assertEquals(cover.to.width, landed.width, 0.01f)
            assertEquals(0f, flightShade(cover, 1f, shade = 0.28f), 0f)
        }
        assertEquals(folder, between(folder, Rect(0f, 0f, 400f, 900f), 0f))
        assertEquals(1f, sheetBelow(0f), 0f)
        assertEquals(0f, sheetBelow(1f), 0f)
        assertEquals(1f, flightName(1f), 0f)
        assertEquals(1f, restComes(1f), 0f)
    }

    @Test
    fun `the covers leave one after the other, and what the folder lacks comes last`() {
        val way = covers.map { cover -> (flightCover(cover, 0.3f, arc = 0f).top - cover.from.top) / (cover.to.top - cover.from.top) }

        assertTrue(way[0] > way[1] && way[1] > way[2])
        assertEquals(0f, restComes(0.4f), 0f)
        assertTrue(flightCover(covers[0], 0.45f, arc = 30f).top < flightCover(covers[0], 0.45f, arc = 0f).top)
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
