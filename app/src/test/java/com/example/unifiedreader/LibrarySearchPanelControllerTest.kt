package com.example.unifiedreader

import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibrarySearchPanelControllerTest {
    private val fantasy = LibraryFilterState(genres = setOf("Fantasy"))
    private val cbz = LibraryFilterState(formats = setOf(FormatType.CBZ))
    private val none = LibraryFilterState()
    private val source = SourceType.LOCAL

    @Test
    fun `search finds the books the filters hide`() {
        val hidden = book("The Salt Orchard", FormatType.EPUB)
        val shown = book("Salt Harbour", FormatType.CBZ)
        val state = AppUiState(
            selectedSource = source,
            sourceItems = listOf(hidden, shown, book("Rain", FormatType.EPUB)),
            visibleItems = listOf(shown),
            libraryFiltersBySource = mapOf(source to cbz),
        )

        assertEquals(setOf(hidden.id, shown.id), state.searchWholeSource("salt").map(ReadableItem::id).toSet())
    }

    @Test
    fun `the panel stays where it opened`() {
        val controller = LibrarySearchPanelController()
        val field = Rect(10f, 0f, 20f, 10f)
        controller.anchor = field
        controller.open("")
        controller.anchor = Rect(200f, 0f, 220f, 10f)
        assertEquals(field, controller.openedFrom)
    }

    @Test
    fun `filters Show all turned off come back once its search is cleared`() {
        val controller = LibrarySearchPanelController()
        controller.setAside(source, fantasy)

        // The library may still be showing the filters, or the search, when this is first asked.
        assertNull(controller.filtersToRestore(source, "salt", fantasy))
        assertNull(controller.filtersToRestore(source, "salt", none))
        assertNull(controller.filtersToRestore(SourceType.KAVITA, "", none))

        assertEquals(fantasy, controller.filtersToRestore(source, "", none))
        assertNull(controller.filtersToRestore(source, "", none))
    }

    @Test
    fun `filters picked during the search win over the ones set aside`() {
        val controller = LibrarySearchPanelController()
        controller.setAside(source, fantasy)

        assertNull(controller.filtersToRestore(source, "salt", cbz))
        assertNull(controller.filtersToRestore(source, "", none))
    }

    private fun book(title: String, format: FormatType) =
        ReadableItem(id = title, sourceType = source, libraryId = "l", title = title, format = format)
}
