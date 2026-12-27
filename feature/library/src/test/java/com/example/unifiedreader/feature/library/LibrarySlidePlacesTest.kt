package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySlidePlacesTest {
    /** A 1,280 dp window with its rail, as in Loop. */
    private val places = LibrarySlidePlaces(window = 1192.dp, pane = 400.dp, strip = 108.dp, rail = 88.dp)
    private val all = places.reach(bare = false)
    private val open = librarySlideColumns(count = 4, start = 24.dp, room = 744.dp, gap = 16.dp)
    private val strip = librarySlideColumns(count = 6, start = 24.dp, room = 1036.dp, gap = 16.dp)
    private val columns = mapOf(
        LibraryWidth.Pane to open,
        LibraryWidth.Strip to strip,
        LibraryWidth.Rail to librarySlideColumns(count = 7, start = 24.dp, room = 1144.dp, gap = 16.dp),
        LibraryWidth.Full to librarySlideColumns(count = 7, start = 24.dp, room = 1232.dp, gap = 16.dp),
    )
    private val beforeTurn = LibraryDeal(open, strip, isWide = false)
    private val afterTurn = LibraryDeal(open, strip, isWide = true)

    @Test
    fun `a bar over the list keeps to its middle while the list slides`() {
        val besidePane = places.window - places.shown(LibraryWidth.Pane) / 2
        fun middle(edge: Dp) = (besidePane - places.middleShift(edge)).value
        assertEquals(796f, middle(400.dp), 0.01f)
        assertEquals((254f + 1192f) / 2, middle(254.dp), 0.01f)
        assertEquals((108f + 1192f) / 2, middle(108.dp), 0.01f)
        assertEquals(596f, middle(0.dp), 0.01f)
        assertEquals(552f, middle((-88).dp), 0.01f)
    }

    @Test
    fun `the list has four places and the widest one is over the rail`() {
        assertEquals(listOf(-88f, 0f, 108f, 400f), LibraryWidth.entries.map { places.edge(it).value })
        assertEquals(listOf(1280f, 1192f, 1084f, 792f), LibraryWidth.entries.map { places.shown(it).value })
        assertEquals(places.widest, places.shown(LibraryWidth.Full))
        assertEquals(0f, places.overRail(0.dp), 0f)
        assertEquals(0.5f, places.overRail((-44).dp), 0.001f)
        assertEquals(1f, places.overRail((-88).dp), 0f)
    }

    @Test
    fun `books that go away leave the list beside the rail or where it was over it`() {
        assertEquals(200.dp, places.edge(400.dp, cover = 0.5f))
        assertEquals(0.dp, places.edge(108.dp, cover = 1f))
        assertEquals((-88).dp, places.edge((-88).dp, cover = 1f))
    }

    @Test
    fun `without books in progress the list has two places`() {
        assertEquals(LibraryWidth.entries, all)
        assertEquals(listOf(LibraryWidth.Full, LibraryWidth.Rail), places.reach(bare = true))
        // A window with no rail has nothing for the list to go over.
        assertEquals(listOf(LibraryWidth.Rail), places.copy(rail = 0.dp).reach(bare = true))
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
        val ways = LibraryWidth.entries.zipWithNext()
        (ways + ways.map { (wide, tight) -> tight to wide }).forEach { (from, to) ->
            (0..12).forEach { book ->
                assertStaysSmooth(book, from, to, travels = true)
                assertStaysSmooth(book, from, to, travels = false)
            }
        }
    }

    /**
     * The card as the window shows it, from its first frame to its last. The rows that don't go along are other rows
     * after the columns have changed: they are the same faint shapes then, and may be anywhere.
     */
    private fun assertStaysSmooth(book: Int, from: LibraryWidth, to: LibraryWidth, travels: Boolean) {
        var span = LibrarySpan(from, from)
        var last = drawn(book, span, places.edge(from), travels)
        for (step in 1..Steps) {
            val x = places.edge(from) + (places.edge(to) - places.edge(from)) * (step / Steps.toFloat())
            val next = span.at(places, x, all)
            val now = drawn(book, next, x, travels)
            val goesAlong = travels && book < minOf(columns.getValue(from).count, columns.getValue(to).count)
            val where = "book $book from $from to $to at $x, travels $travels"
            assertEquals(where, last.alpha, now.alpha, 0.03f)
            if (next.laid == span.laid || goesAlong) {
                // The list itself goes three dp between two of these frames at most.
                assertEquals(where, last.x, now.x, 8f)
                assertEquals(where, last.scale, now.scale, 2f)
            }
            last = now
            span = next
        }
        assertEquals(to, span.laid)
        val cell = columns.getValue(to)
        assertEquals(LibrarySlidCard(places.edge(to).value + cell.x(book), cell.cell), last)
    }

    /** Its start edge in the window, its width in dp, and how much of it is seen. */
    private fun drawn(book: Int, span: LibrarySpan, x: Dp, travels: Boolean): LibrarySlidCard {
        val deal = LibraryDeal(columns.getValue(span.tight), columns.getValue(span.wide), isWide = span.laid == span.wide)
        val card = deal.card(book, span.progress(places, x), travels)
        val laid = columns.getValue(span.laid)
        return LibrarySlidCard(x.value + laid.x(book) + card.x, laid.cell * card.scale, card.alpha)
    }

    @Test
    fun aFingerThatTremblesHalfWayDealsTheRowsOnce() {
        val pane = LibrarySpan(LibraryWidth.Pane, LibraryWidth.Pane)
        fun at(progress: Float) = 400.dp - 292.dp * progress
        val before = pane.at(places, at(0.54f), all)
        assertEquals(LibrarySpan(LibraryWidth.Pane, LibraryWidth.Strip), before)
        val turned = before.at(places, at(0.56f), all)
        assertEquals(LibrarySpan(LibraryWidth.Strip, LibraryWidth.Pane), turned)
        assertEquals(turned, turned.at(places, at(0.46f), all))
        assertEquals(before, turned.at(places, at(0.44f), all))
    }

    @Test
    fun `a finger that goes on past a place meets the next one`() {
        var span = LibrarySpan(LibraryWidth.Pane, LibraryWidth.Pane)
        val seen = mutableListOf(span.laid)
        for (x in 400 downTo -88 step 4) {
            span = span.at(places, x.dp, all)
            if (span.laid != seen.last()) seen += span.laid
        }
        assertEquals(listOf(LibraryWidth.Pane, LibraryWidth.Strip, LibraryWidth.Rail, LibraryWidth.Full), seen)
    }

    @Test
    fun aThrowDecidesTheWayAndASlowFingerThePlace() {
        fun settles(x: Int, velocity: Float) = librarySettles(places, x.dp, velocity, all)
        assertEquals(LibraryWidth.Strip, settles(370, velocity = -900f))
        assertEquals(LibraryWidth.Pane, settles(130, velocity = 900f))
        assertEquals(LibraryWidth.Strip, settles(240, velocity = -40f))
        assertEquals(LibraryWidth.Pane, settles(270, velocity = 40f))
        assertEquals(LibraryWidth.Rail, settles(-30, velocity = 0f))
        assertEquals(LibraryWidth.Full, settles(-50, velocity = 0f))
        assertEquals(LibraryWidth.Full, settles(-10, velocity = -900f))
        assertEquals(LibraryWidth.Rail, settles(-80, velocity = 900f))
        // Thrown past the last place it stays there.
        assertEquals(LibraryWidth.Rail, librarySettles(places, 0.dp, 900f, places.reach(bare = true)))
    }

    @Test
    fun theFirstVisibleBookStaysInTheFirstRow() {
        val anchor = LibrarySlideAnchor()
        // Book 40 of 4 columns is in the row that starts with 36 of 6.
        val there = anchor.turn(LibraryScrollPosition(41, 30), LibraryWidth.Pane, LibraryWidth.Strip, leading = 1, columns = 6)
        assertEquals(LibraryScrollPosition(37, 30), there)
        // Turned round: exactly where it was, also when the list ends there and could not go as far.
        val back = anchor.turn(LibraryScrollPosition(31, 5), LibraryWidth.Strip, LibraryWidth.Pane, leading = 1, columns = 4)
        assertEquals(LibraryScrollPosition(41, 30), back)
        assertEquals(there, anchor.turn(back, LibraryWidth.Pane, LibraryWidth.Strip, leading = 1, columns = 6))
    }

    @Test
    fun theFirstVisibleBookStaysThroughAllWidthsAndBack() {
        val anchor = LibrarySlideAnchor()
        val start = LibraryScrollPosition(41, 30)
        val out = listOf(LibraryWidth.Strip, LibraryWidth.Rail, LibraryWidth.Full)
        val ways = out + listOf(LibraryWidth.Rail, LibraryWidth.Strip, LibraryWidth.Pane)
        val counts = mapOf(LibraryWidth.Pane to 4, LibraryWidth.Strip to 6, LibraryWidth.Rail to 7, LibraryWidth.Full to 9)
        var at = LibraryWidth.Pane
        var now = start
        val seen = ways.map { to ->
            now = anchor.turn(now, at, to, leading = 1, columns = counts.getValue(to))
            at = to
            val row = now.index - 1
            assertTrue("book 40 in the first row of $to", 40 in row until row + counts.getValue(to))
            now
        }
        assertEquals(seen[0], seen[4])
        assertEquals(seen[1], seen[3])
        assertEquals(start, now)
    }

    @Test
    fun afterAScrollTheListStaysWhereItIsNow() {
        val anchor = LibrarySlideAnchor()
        anchor.turn(LibraryScrollPosition(41, 30), LibraryWidth.Pane, LibraryWidth.Strip, leading = 1, columns = 6)
        anchor.forget()
        val there = LibraryScrollPosition(97, 0)
        assertEquals(there, anchor.turn(there, LibraryWidth.Strip, LibraryWidth.Pane, leading = 1, columns = 4))
    }

    @Test
    fun theFirstRowGoesAlongOnlyWhileItIsAtTheTop() {
        assertTrue(libraryFirstRowShows(LibraryScrollPosition(0, 12), leading = 1, slack = 80))
        assertTrue(libraryFirstRowShows(LibraryScrollPosition(1, 80), leading = 1, slack = 80))
        assertFalse(libraryFirstRowShows(LibraryScrollPosition(1, 81), leading = 1, slack = 80))
        assertFalse(libraryFirstRowShows(LibraryScrollPosition(5, 0), leading = 1, slack = 80))
    }

    private companion object {
        const val Steps = 200
    }
}
