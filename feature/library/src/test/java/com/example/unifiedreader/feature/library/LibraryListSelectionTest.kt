package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryListSelectionTest {
    private fun book(id: String) = ReadableItem(
        id = id,
        sourceType = SourceType.GRIMMORY,
        libraryId = "g",
        title = id,
        format = FormatType.EPUB,
    )

    @Test
    fun `late pages use membership and dropped pages retain explicit edits by id`() {
        val selection = LibraryListSelection(setOf("A", "Z"))
        val first = listOf(book("A"), book("B"))
        val late = listOf(book("Y"), book("Z"))
        fun picked(page: List<ReadableItem>) = page.filter { selection.isSelected(it.id) }.map(ReadableItem::id)

        assertEquals(listOf("A"), picked(first))
        first.forEach(selection::toggle)
        assertEquals(listOf("Z"), picked(late))
        assertEquals(listOf("B"), picked(first.reversed()))
        assertEquals(2, selection.selectedCount)
        assertEquals(listOf(book("A")), selection.removed)
        assertEquals(listOf(book("B")), selection.added)

        first.forEach { selection.toggle(it.copy(title = "Refreshed")) }
        assertEquals(emptyList<ReadableItem>(), selection.removed)
        assertEquals(emptyList<ReadableItem>(), selection.added)
    }

    @Test
    fun `select all restores visible members without undoing hidden edits`() {
        val selection = LibraryListSelection(setOf("A", "Z"))
        selection.toggle(book("A"))
        selection.toggle(book("Z"))
        selection.toggle(book("Y"))
        selection.selectAll(listOf(book("A"), book("B")))
        assertEquals(listOf(book("Z")), selection.removed)
        assertEquals(listOf(book("Y"), book("B")), selection.added)
        assertEquals(3, selection.selectedCount)
    }
}
