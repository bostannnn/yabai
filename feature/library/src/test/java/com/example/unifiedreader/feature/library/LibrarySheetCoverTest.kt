package com.example.unifiedreader.feature.library

import androidx.compose.runtime.MonotonicFrameClock
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.withView
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlinx.coroutines.yield
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LibrarySheetCoverTest {
    private val whole = LibraryFilterState()

    @Test
    fun returnCueStaysInsideTheSheetBeyondTheGripAndClearOfTheResults() {
        for (edge in listOf(320.dp, 390.dp, 770.dp)) {
            val room = libraryCueRoom(edge)
            assertTrue(room > 0.dp)
            assertTrue(HandleTouch / 2 + room <= edge / 2 - LibraryListRadius)
        }
        val cover = LibrarySheetCover(covers = true)
        for (distance in 0..420) {
            cover.pull(distance.toFloat(), 420f)
            if (cover.ready) assertEquals(1f, cover.cueSpace, 0f)
        }
        cover.pull(0f, 420f)
        assertEquals(0f, cover.cueSpace, 0f)
    }

    @Test
    fun `the folded grid stops at the selection bar with and without the handle`() {
        val viewport = 700f
        val rise = 47
        assertEquals(viewport, libraryFoldContentBottom(viewport + rise, rise, lift = 0f), 0f)
        assertEquals(viewport + rise, libraryFoldContentBottom(viewport + rise, rise, lift = -rise.toFloat()), 0f)
        val moving = libraryFoldContentBottom(viewport + 300, hangs = 300, lift = -120f)
        assertEquals(viewport, moving - 120f, 0f)
    }

    @Test
    fun `the books lie only at the whole library and at one of the server's libraries`() {
        fun shows(filters: LibraryFilterState, searching: Boolean = false, forList: Boolean = false) =
            libraryShowsPile(SourceType.KAVITA, filters, searching, forList)
        assertTrue(shows(whole))
        assertTrue(shows(whole.withView(LibraryView.Library("7"), SourceType.KAVITA)))
        for (view in listOf(LibraryView.InProgress, LibraryView.NotStarted, LibraryView.OnThisDevice)) {
            assertFalse("$view", shows(whole.withView(view, SourceType.KAVITA)))
        }
        assertFalse(shows(whole.copy(series = setOf("Neon Ronin"))))
        assertFalse(shows(whole.withView(LibraryView.Library("7"), SourceType.KAVITA).copy(series = setOf("Neon Ronin"))))
        assertFalse(shows(whole, searching = true))
        assertFalse(shows(whole, forList = true))
    }

    @Test
    fun `the sheet goes all the way over the books and back`() = runTest {
        withContext(Frames()) {
            val cover = LibrarySheetCover(covers = false)
            val sheet = LibraryListSheet(cover, top = 12.dp) { Offset(400f, 100f) }
            val density = Density(1f)
            assertTrue(cover.isAway)
            assertEquals(Offset(400f, 100f), sheet.at(density))
            assertEquals(Offset(-400f, -88f), sheet.left(density))
            sheet.row = 48
            assertEquals("the row that grows above the covers", Offset(-400f, -40f), sheet.left(density))
            cover.go(over = true, phone = false)
            assertTrue(cover.isThere)
            assertEquals(Offset(0f, 12f), sheet.at(density))
            assertEquals(Offset.Zero, sheet.left(density))
            cover.go(over = false, phone = true)
            assertTrue(cover.isAway)
        }
    }

    @Test
    fun `a page that leaves lies where the next one's sheet is and goes its own way on when it stays`() {
        val first = LibrarySheetCover(covers = false, share = 0.2f)
        val next = LibrarySheetCover(covers = true, share = 0.7f)
        first.follow(next)
        assertEquals(0.7f, first.share, 0f)
        first.follow(first)
        assertEquals(0.7f, first.share, 0f)
        first.follow(null)
        next.follow(first)
        assertEquals(0.7f, first.share, 0f)
        assertEquals(0.7f, next.share, 0f)
    }

    @Test
    fun `a page that has no books lies over them wherever they are`() {
        val alone = LibraryListSheet(LibrarySheetCover(covers = true, share = 0.5f), top = 10.dp, place = null)
        assertEquals(Offset(0f, 10f), alone.at(Density(1f)))
        alone.atBooks = { Offset(400f, 0f) }
        assertEquals(Offset(200f, 5f), alone.at(Density(1f)))
    }

    @Test
    fun undoCanTurnTheSheetBackBeforeTheClearedGridArrives() {
        val cover = LibrarySheetCover(covers = true)
        cover.pull(300f, 400f)
        assertTrue(cover.release(cancelled = false))
        cover.undoPull()
        assertTrue(cover.returning)
        assertFalse(cover.ready)
    }

    @Test
    fun cancelledPullSpringsBackWithoutChangingTheUnderlyingWidth() = runTest {
        withContext(Frames()) {
            val cover = LibrarySheetCover(covers = true)
            cover.pull(300f, 400f)
            assertFalse(cover.release(cancelled = true))
            cover.go(over = true, phone = false)
            assertTrue(cover.isThere)
            assertFalse(cover.preview)
            assertTrue(cover.covers)
        }
    }

    private class Frames : MonotonicFrameClock {
        private var now = 0L
        override suspend fun <R> withFrameNanos(onFrame: (Long) -> R): R {
            yield()
            now += 16_000_000L
            return onFrame(now)
        }
    }
}
