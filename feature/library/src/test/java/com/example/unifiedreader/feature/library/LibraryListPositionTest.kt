package com.example.unifiedreader.feature.library

import androidx.compose.runtime.MonotonicFrameClock
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlinx.coroutines.yield
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlinx.coroutines.test.TestScope

class LibraryListPositionTest {
    private val places = LibrarySlidePlaces(window = 1192.dp, pane = 400.dp, strip = 108.dp, rail = 88.dp)

    private fun position(width: LibraryWidth, beside: LibraryWidth = width, bare: Boolean = false) =
        LibraryListPosition(width, beside, TestScope()).apply {
            page = LibraryListPlace(places, bare, places.reach(bare))
        }

    @Test
    fun `the rail comes back with the width the list had beside it`() {
        val position = position(LibraryWidth.Strip)
        position.choose(LibraryWidth.Full)
        assertEquals(LibraryWidth.Strip, position.beside)
        position.showRail()
        assertEquals(LibraryWidth.Strip, position.width)
    }

    @Test
    fun `a finger takes the list through its places and no further`() {
        val position = position(LibraryWidth.Pane)
        position.grab()
        position.drag((-300).dp)
        assertEquals(100.dp, position.x(places))
        assertEquals(LibraryWidth.Strip, position.letGo(0f))
        position.drag((-400).dp)
        assertEquals((-88).dp, position.x(places))
        assertEquals(LibraryWidth.Full, position.letGo(0f))
        position.drag(900.dp)
        assertEquals(400.dp, position.x(places))
    }

    @Test
    fun `a page without books takes the list from the rail`() {
        val position = position(LibraryWidth.Pane, bare = true)
        position.grab()
        assertEquals(0.dp, position.x(places))
        position.drag(200.dp)
        assertEquals(0.dp, position.x(places))
        position.drag((-60).dp)
        assertEquals(LibraryWidth.Full, position.letGo(0f))
    }

    @Test
    fun `a bare handle covers the rail and brings it back without losing the strip`() = runTest {
        val frames = Frames()
        withContext(frames) {
            val position = LibraryListPosition(LibraryWidth.Strip, LibraryWidth.Strip, this)
            position.page = LibraryListPlace(places, true, places.reach(bare = true))
            val slide = LibrarySlide(places, position, LibrarySheetCover(covers = true))
            assertEquals(LibraryWidth.Rail, slide.laid)
            checkNotNull(slide.handleTap()).chosenOn(position, bare = true)
            position.go(position.width)
            assertTrue(frames.now > 0)
            assertEquals(LibraryWidth.Full, slide.laid)
            assertEquals(LibraryWidth.Strip, position.beside)
            checkNotNull(slide.handleTap()).chosenOn(position, bare = true)
            position.go(position.width)
            assertEquals(LibraryWidth.Rail, slide.laid)
            assertEquals(LibraryWidth.Strip, position.width)
        }
    }

    @Test
    fun `a tap at the rail needs a bare page and room over the rail`() {
        val position = position(LibraryWidth.Rail)
        assertNull(LibrarySlide(places, position, LibrarySheetCover(covers = false)).handleTap())
        assertNull(LibrarySlide(places.copy(rail = 0.dp), position, LibrarySheetCover(covers = true)).handleTap())
    }

    @Test
    fun `a list opened from Lists can only drag between the rail and the whole window`() = runTest {
        val frames = Frames()
        withContext(frames) {
            val position = LibraryListPosition(LibraryWidth.Rail, LibraryWidth.Rail, this)
            val reach = places.reach(bare = true)
            assertEquals(listOf(LibraryWidth.Full, LibraryWidth.Rail), reach)
            position.page = LibraryListPlace(places, true, reach)
            val slide = LibrarySlide(places, position, LibrarySheetCover(covers = true))
            assertEquals(LibraryWidth.Full, slide.handleTap())
            position.grab()
            position.drag((-20).dp)
            position.letGo(-900f).chosenOn(position, bare = true)
            position.go(position.width)
            assertTrue(frames.now > 0)
            assertEquals(LibraryWidth.Full, slide.laid)
            assertEquals((-88).dp, slide.edge)
            assertEquals(1f, slide.clockBand, 0f)
            assertEquals(LibraryWidth.Rail, slide.handleTap())
            position.grab()
            position.drag(900.dp)
            assertEquals(0.dp, slide.edge)
            position.letGo(900f).chosenOn(position, bare = true)
            position.go(position.width)
            assertEquals(LibraryWidth.Rail, slide.laid)
            assertEquals(0f, slide.clockBand, 0f)
        }
    }

    @Test
    fun `tapping the handle or pressing Back restores the rail before leaving Lists`() = runTest {
        withContext(Frames()) {
            val position = LibraryListPosition(LibraryWidth.Rail, LibraryWidth.Rail, this)
            position.page = LibraryListPlace(places, true, places.reach(bare = true))
            val slide = LibrarySlide(places, position, LibrarySheetCover(covers = true))
            for (back in listOf(false, true)) {
                assertNull(position.backFromFull)
                checkNotNull(slide.handleTap()).chosenOn(position, bare = true)
                position.go(position.width)
                assertEquals(LibraryWidth.Full, slide.laid)
                if (back) checkNotNull(position.backFromFull).invoke()
                else checkNotNull(slide.handleTap()).chosenOn(position, bare = true)
                position.go(position.width)
                assertEquals(LibraryWidth.Rail, slide.laid)
                assertNull(position.backFromFull)
            }
        }
    }

    private class Frames : MonotonicFrameClock {
        var now = 0L
            private set
        override suspend fun <R> withFrameNanos(onFrame: (Long) -> R): R {
            yield()
            now += 16_000_000L
            return onFrame(now)
        }
    }
}
