package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ShownPileTest {
    @Test
    fun aSelectedBookMovingToZeroSurvivesTheNextRefresh() {
        val original = books(*IntArray(33) { it + 1 })
        var index = 12
        val shown = ShownPile(original).apply { settled = { index } }
        val promoted = listOf(original[index]) + original.filterIndexed { i, _ -> i != index }
        index = requireNotNull(shown.replace(promoted, keepFront = true))
        assertEquals(0, index)
        assertEquals("13", shown.frontId())
        assertEquals(1, shown.replace(listOf(promoted[1], promoted[0]) + promoted.drop(2), keepFront = true))
    }

    @Test
    fun anUntouchedPileFollowsTheNewFirstBook() {
        val shown = ShownPile(books(1, 2, 3))
        assertEquals(0, shown.replace(books(2, 1, 3), keepFront = true))
        assertNull(shown.frontId())
    }

    @Test
    fun `a chosen cover past twelve stays in front when a refresh reorders the pile`() {
        val original = books(*IntArray(33) { it + 1 })
        val shown = ShownPile(original).apply { settled = { 12 } }
        assertEquals(20, shown.replace(original.reversed(), keepFront = true))
    }

    @Test
    fun `rotation restores the book once after loading then progress advances it`() {
        val original = ShownPile(books(1, 2, 3, 4)).apply { settled = { 2 } }
        val shown = ShownPile(emptyList(), original.frontId())
        assertNull(shown.replace(emptyList(), keepFront = false))
        assertEquals("3", shown.frontId())
        assertEquals(1, shown.replace(books(2, 3, 4, 1), keepFront = false))
        shown.settled = { 1 }
        assertEquals("3", shown.frontId())
        val advanced = books(4, 2, 3, 1)
        assertEquals(0, shown.replace(advanced, keepFront = false))
        assertEquals(0, ShownPile(emptyList(), "gone").replace(advanced, keepFront = false))
    }

    private fun books(vararg ids: Int) = ids.map { id ->
        val item = ReadableItem(
            id = id.toString(), sourceType = SourceType.KAVITA, libraryId = "library", title = "Book $id", format = FormatType.CBZ,
        )
        LibraryPileBook(entry = LibraryPileEntry(item, null, 0L))
    }
}
