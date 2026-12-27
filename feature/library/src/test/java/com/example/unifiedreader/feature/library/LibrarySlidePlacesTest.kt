package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.dp
import kotlin.math.abs
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySlidePlacesTest {
    /** A 1,280 dp window beside its rail, as in Loop. */
    private val places = LibrarySlidePlaces(window = 1192.dp, pane = 400.dp)
    private val open = librarySlideColumns(count = 4, start = 24.dp, room = 744.dp, gap = 16.dp)
    private val strip = librarySlideColumns(count = 6, start = 24.dp, room = 1036.dp, gap = 16.dp)
    private val beforeTurn = LibraryDeal(open, strip, narrow = false)
    private val afterTurn = LibraryDeal(open, strip, narrow = true)

    @Test
    fun `a bar over the list keeps to its middle while the list slides`() {
        val places = LibrarySlidePlaces(window = 1192.dp, pane = 400.dp, strip = 108.dp)
        val besidePane = places.window - places.shown(narrow = false) / 2
        fun middle(progress: Float) = besidePane - places.middleShift(places.edge(progress))
        assertEquals(796f, middle(0f).value, 0.01f)
        assertEquals((254f + 1192f) / 2, middle(0.5f).value, 0.01f)
        assertEquals((108f + 1192f) / 2, middle(1f).value, 0.01f)
        assertEquals(596f, (besidePane - places.middleShift(places.edge(0f, cover = 1f))).value, 0.01f)
    }

    @Test
    fun `the list is pushed from the pane to the strip and from both over the whole window`() {
        assertEquals(400.dp, places.edge(0f))
        assertEquals(108.dp, places.edge(1f))
        assertEquals(200.dp, places.edge(0f, cover = 0.5f))
        for (progress in listOf(0f, 0.5f, 1f)) assertEquals(0.dp, places.edge(progress, cover = 1f))
        assertEquals(792.dp, places.shown(narrow = false))
        assertEquals(1084.dp, places.shown(narrow = true))
        for (narrow in listOf(false, true)) assertEquals(1192.dp, places.shown(narrow, covers = true))
    }

    @Test
    fun aListAtRestIsDrawnWhereTheGridPutIt() {
        (0..20).forEach { book ->
            assertEquals(LibrarySlidCard(), beforeTurn.card(book, 0f, travels = true))
            assertEquals(LibrarySlidCard(), afterTurn.card(book, 1f, travels = false))
        }
    }

    @Test
    fun theFirstRowGoesFromOneSetOfColumnsToTheOtherWithoutAJump() {
        listOf(0.45f, 0.5f, 0.55f).forEach { progress ->
            (0 until open.count).forEach { book ->
                val before = beforeTurn.card(book, progress, travels = true)
                val after = afterTurn.card(book, progress, travels = true)
                assertEquals(open.x(book) + before.x, strip.x(book) + after.x, 0.01f)
                assertEquals(open.cell * before.scale, strip.cell * after.scale, 0.01f)
                assertEquals(1f, after.alpha, 0f)
            }
        }
        // And it arrives where the other columns are.
        assertEquals(strip.x(3), open.x(3) + beforeTurn.card(3, 0.999f, travels = true).x, 0.5f)
        assertEquals(0f, afterTurn.card(3, 0.999f, travels = true).x, 0.5f)
    }

    @Test
    fun allOtherRowsAreFaintWhileTheColumnsChange() {
        var progress = 0.45f
        while (progress <= 0.55f) {
            listOf(beforeTurn, afterTurn).forEach { deal ->
                (4..30).forEach { book -> assertEquals(0.1f, deal.card(book, progress, travels = true).alpha, 0.001f) }
                // Far down no row is the first: none of them goes along.
                assertEquals(0.1f, deal.card(0, progress, travels = false).alpha, 0.001f)
            }
            progress += 0.01f
        }
        assertEquals(1f, beforeTurn.card(9, 0.05f, travels = true).alpha, 0f)
        assertEquals(1f, afterTurn.card(9, 0.99f, travels = true).alpha, 0f)
    }

    @Test
    fun noCardJumpsBetweenTwoFrames() {
        (0..12).forEach { book ->
            assertStaysSmooth(book, travels = true)
            assertStaysSmooth(book, travels = false)
        }
    }

    private fun assertStaysSmooth(book: Int, travels: Boolean) {
        var narrow = false
        var last: Float? = null
        for (step in 0..200) {
            val progress = step / 200f
            val turned = librarySlideNarrow(narrow, progress)
            val alpha = LibraryDeal(open, strip, turned).card(book, progress, travels).alpha
            val same = turned == narrow || travels && book < open.count
            val change = last?.takeIf { same }?.let { abs(it - alpha) } ?: 0f
            assertTrue("book $book at $progress", change < 0.03f)
            last = alpha
            narrow = turned
        }
    }

    @Test
    fun aFingerThatTremblesHalfWayDealsTheRowsOnce() {
        assertFalse(librarySlideNarrow(narrow = false, progress = 0.54f))
        assertTrue(librarySlideNarrow(narrow = false, progress = 0.56f))
        assertTrue(librarySlideNarrow(narrow = true, progress = 0.46f))
        assertFalse(librarySlideNarrow(narrow = true, progress = 0.44f))
    }

    @Test
    fun aThrowDecidesTheWayAndASlowFingerThePlace() {
        assertTrue(librarySlidesToStrip(progress = 0.1f, velocity = -900f))
        assertFalse(librarySlidesToStrip(progress = 0.9f, velocity = 900f))
        assertTrue(librarySlidesToStrip(progress = 0.6f, velocity = 40f))
        assertFalse(librarySlidesToStrip(progress = 0.4f, velocity = -40f))
    }

    @Test
    fun theFirstVisibleBookStaysInTheFirstRow() {
        val anchor = LibrarySlideAnchor()
        // Book 40 of 4 columns is in the row that starts with 36 of 6.
        val there = anchor.turn(LibraryScrollPosition(41, 30), leading = 1, columns = 6)
        assertEquals(LibraryScrollPosition(37, 30), there)
        // Turned round: exactly where it was, also when the list ends there and could not go as far.
        val back = anchor.turn(LibraryScrollPosition(31, 5), leading = 1, columns = 4)
        assertEquals(LibraryScrollPosition(41, 30), back)
        assertEquals(LibraryScrollPosition(31, 5), anchor.turn(back, leading = 1, columns = 6))
    }

    @Test
    fun afterAScrollTheListStaysWhereItIsNow() {
        val anchor = LibrarySlideAnchor()
        anchor.turn(LibraryScrollPosition(41, 30), leading = 1, columns = 6)
        anchor.forget()
        assertEquals(LibraryScrollPosition(97, 0), anchor.turn(LibraryScrollPosition(97, 0), leading = 1, columns = 4))
    }

    @Test
    fun theFirstRowGoesAlongOnlyWhileItIsAtTheTop() {
        assertTrue(libraryFirstRowShows(LibraryScrollPosition(0, 12), leading = 1, slack = 80))
        assertTrue(libraryFirstRowShows(LibraryScrollPosition(1, 80), leading = 1, slack = 80))
        assertFalse(libraryFirstRowShows(LibraryScrollPosition(1, 81), leading = 1, slack = 80))
        assertFalse(libraryFirstRowShows(LibraryScrollPosition(5, 0), leading = 1, slack = 80))
    }
}
