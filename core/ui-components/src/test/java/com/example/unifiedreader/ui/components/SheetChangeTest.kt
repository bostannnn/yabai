package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Offset
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The sheet's edge goes from where it is seen to the edge of the page that came. */
class SheetChangeTest {
    private val change = SheetChange()
    private val library = AppSheetPlace().apply { edge = { Offset(300f, 0f) } }
    private val lists = AppSheetPlace()

    @Test
    fun `the lists sheet keeps its paper only when no pane covers it`() {
        val corner = Offset(88f, 24f)
        assertEquals(corner, lists.paperAt(corner))
        lists.edge = { Offset(300f, 0f) }
        assertNull(lists.paperAt(corner))
        lists.edge = { Offset(72f, 0f) }
        assertNull(lists.paperAt(corner))
        lists.edge = { Offset.Zero }
        assertEquals(corner, lists.paperAt(corner))
    }

    @Test
    fun `the first page is there at once`() {
        change.arrive(library, moves = true)
        assertFalse(change.isMoving)
        assertEquals(Offset(300f, 24f), change.now(24f))
    }

    @Test
    fun `the next page's edge starts where the last one was`() {
        change.arrive(library, moves = true)
        change.arrive(lists, moves = true)
        assertTrue(change.isMoving)
        assertEquals(Offset(300f, 0f), change.now(0f))
        // Back before it has gone anywhere.
        change.arrive(library, moves = true)
        assertEquals(Offset(300f, 0f), change.now(0f))
    }

    @Test
    fun `without motion the edge is at its new place at once`() {
        change.arrive(library, moves = true)
        change.arrive(lists, moves = false)
        assertFalse(change.isMoving)
        assertEquals(Offset.Zero, change.now(0f))
    }

    @Test
    fun `at rest the edge follows its page`() {
        var edge = Offset(300f, 0f)
        change.arrive(AppSheetPlace().apply { this.edge = { edge } }, moves = true)
        edge = Offset(72f, 0f)
        assertEquals(edge, change.now(0f))
    }
}
