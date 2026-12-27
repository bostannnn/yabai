package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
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
}
