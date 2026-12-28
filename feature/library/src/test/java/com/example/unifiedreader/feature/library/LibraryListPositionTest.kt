package com.example.unifiedreader.feature.library

import androidx.compose.runtime.MonotonicFrameClock
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlinx.coroutines.yield
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
            checkNotNull(slide.handleTap()).chosenOn(position, host = null, bare = true)
            position.go(position.width)
            assertTrue(frames.now > 0)
            assertEquals(LibraryWidth.Full, slide.laid)
            assertEquals(LibraryWidth.Strip, position.beside)
            checkNotNull(slide.handleTap()).chosenOn(position, host = null, bare = true)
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
    fun `a hosted list slides past the rail and its handle brings the rail back`() = runTest {
        val frames = Frames()
        withContext(frames) {
            val host = LibraryPaneHost(hidden = true, onHiddenChange = { error("Lost the strip") })
            val position = LibraryListPosition(LibraryWidth.Rail, LibraryWidth.Rail, this)
            position.page = LibraryListPlace(places, false, places.reach(bare = false))
            val slide = LibrarySlide(places, position, LibrarySheetCover(covers = false))
            assertNull(slide.handleTap())
            position.grab()
            position.drag((-20).dp)
            position.letGo(-900f).chosenOn(position, host, bare = false)
            position.go(position.width)
            assertTrue(frames.now > 0)
            assertEquals(LibraryWidth.Full, slide.laid)
            assertEquals((-88).dp, slide.edge)
            assertEquals(1f, slide.clockBand, 0f)
            checkNotNull(slide.handleTap()).chosenOn(position, host, bare = false)
            position.go(position.width)
            assertEquals(LibraryWidth.Rail, slide.laid)
            assertEquals(0f, slide.clockBand, 0f)
            host.paneAction(position).toggle()
            assertEquals(LibraryWidth.Strip, position.width)
        }
    }

    @Test
    fun `only Full takes Back before the hosted page closes`() {
        for (width in listOf(LibraryWidth.Pane, LibraryWidth.Strip, LibraryWidth.Rail)) {
            val host = LibraryPaneHost(width == LibraryWidth.Strip, { error("Changed the pane preference") })
            val position = position(width)
            assertNull(position.backFromFull)
            host.choose(position, LibraryWidth.Full)
            host.sync(position)
            checkNotNull(position.backFromFull).invoke()
            host.sync(position)
            assertEquals(width, position.width)
            assertNull(position.backFromFull)
        }
    }

    @Test
    fun `a wider list keeps its pane preference and the button restores it`() {
        for (hidden in listOf(false, true)) {
            val saved = if (hidden) LibraryWidth.Strip else LibraryWidth.Pane
            val host = LibraryPaneHost(hidden, { error("A temporary width changed the saved choice") })
            val position = position(host.savedWidth)
            assertEquals(saved, position.width)
            for (width in listOf(LibraryWidth.Rail, LibraryWidth.Full)) {
                width.chosenOn(position, host, bare = false)
                host.sync(position)
                assertEquals(width, position.width)
                val action = host.paneAction(position)
                assertTrue(action.hidden)
                assertEquals(if (hidden) "Show the strip" else "Show reading pane", action.label)
                action.toggle()
                assertEquals(saved, position.width)
                assertEquals(if (hidden) "Show reading pane" else "Hide reading pane", host.paneAction(position).label)
            }
        }
    }

    @Test
    fun `the hosted pane and strip still update the saved choice`() {
        val changes = mutableListOf<Boolean>()
        val host = LibraryPaneHost(hidden = false, onHiddenChange = { changes += it })
        val position = position(LibraryWidth.Pane)
        val action = host.paneAction(position)
        assertFalse(action.hidden)
        action.toggle()
        assertEquals(LibraryWidth.Strip, position.width)
        val strip = LibraryPaneHost(hidden = true, onHiddenChange = { changes += it })
        strip.sync(position)
        strip.choose(position, LibraryWidth.Rail)
        strip.choose(position, LibraryWidth.Pane)
        assertEquals(LibraryWidth.Pane, position.width)
        assertEquals(listOf(true, false), changes)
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
