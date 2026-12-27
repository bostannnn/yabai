package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AppCoverFlightTest {
    private val pace = AppCoverPace.Folder
    private val covers = List(3) { index ->
        AppCoverFlight(
            index, shade = 0.28f,
            from = Rect(200f + index * 24f, 620f, 276f + index * 24f, 734f),
            to = Rect(20f + index * 125f, 420f, 135f + index * 125f, 592f),
        )
    }

    @Test
    fun `everything starts in the folder and ends on the page`() {
        covers.forEach { cover ->
            assertEquals(cover.from, flightCover(cover, 0f, 30f, pace))
            val landed = flightCover(cover, 1f, 30f, pace)
            assertEquals(cover.to.left, landed.left, 0.01f)
            assertEquals(cover.to.top, landed.top, 0.01f)
            assertEquals(cover.to.width, landed.width, 0.01f)
            assertEquals(0f, flightShade(cover, 1f, pace), 0f)
        }
        assertEquals(covers.first().from, between(covers.first().from, Rect(0f, 0f, 400f, 900f), 0f))
    }

    @Test
    fun coversLeaveInOrderAndRise() {
        val way = covers.map { cover ->
            (flightCover(cover, 0.3f, 0f, pace).top - cover.from.top) / (cover.to.top - cover.from.top)
        }
        assertTrue(way[0] > way[1] && way[1] > way[2])
        assertTrue(flightCover(covers[0], 0.45f, 30f, pace).top < flightCover(covers[0], 0.45f, 0f, pace).top)
    }

    @Test
    fun pileLeavesSoonerAndBringsItsShade() {
        val path = covers.last().copy(shade = flightPileShade(2))
        val pile = AppCoverPace.Pile
        assertEquals(0.52f, flightShade(path, 0f, pile), 0.0001f)
        assertEquals(0.3f, flightPileShade(1), 0f)
        assertEquals(0f, flightPileShade(0), 0f)
        assertEquals(0f, flightShade(path, 0.93f, pile), 0f)
        assertEquals(path.from, flightCover(path, 0.1f, 30f, pace))
        assertTrue(flightCover(path, 0.1f, 30f, pile).top < path.from.top)
        val middle = flightCover(path, 0.505f, 30f, pile)
        assertEquals(between(path.from, path.to, 0.5f).top - 18f, middle.top, 0.001f)
    }
}
