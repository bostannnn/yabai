package com.example.unifiedreader

import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryPanelSearch
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibrarySearchPanelControllerTest {
    private val fantasy = LibraryFilterState(genres = setOf("Fantasy"))
    private val cbz = LibraryFilterState(formats = setOf(FormatType.CBZ))
    private val none = LibraryFilterState()
    private val source = SourceType.LOCAL
    private val library = LibraryScreenKey(source, null)

    @Test
    fun `search finds the books the filters hide`() = runTest {
        val hidden = book("The Salt Orchard", FormatType.EPUB)
        val shown = book("Salt Harbour", FormatType.CBZ)
        val state = AppUiState(
            selectedSource = source,
            sourceItems = listOf(hidden, shown, book("Rain", FormatType.EPUB)),
            visibleItems = listOf(shown),
            libraryFiltersBySource = mapOf(source to cbz),
        )

        val search = LibraryPanelSearch(StandardTestDispatcher(testScheduler))
        val request = state.searchWholeSource("salt", LibraryTagSorting())
        val matches = mutableListOf<ReadableItem>()
        search.collect(flowOf(request)) { matches.addAll(it.items) }

        assertEquals(setOf(hidden.id, shown.id), matches.map(ReadableItem::id).toSet())
    }

    @Test
    fun `cancel discards prefilled edits without consuming filters or reusing the draft`() {
        val controller = LibrarySearchPanelController()
        controller.setAside(library, fantasy)
        controller.open("moon")
        assertEquals(true, controller.isOpen)
        assertEquals("moon", controller.query)
        controller.query = "draft"
        controller.close()
        assertEquals(false, controller.isOpen)
        assertEquals("", controller.query)
        assertNull(controller.openedFrom)
        assertNull(controller.filtersToRestore(library, "moon", none))
        controller.open("moon")
        assertEquals("moon", controller.query)
        controller.close()
        assertEquals(fantasy, controller.filtersToRestore(library, "", none))
    }

    @Test
    fun `the page keeps its opening button bounds`() {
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
        controller.setAside(library, fantasy)

        // The library may still be showing the filters, or the search, when this is first asked.
        assertNull(controller.filtersToRestore(library, "salt", fantasy))
        assertNull(controller.filtersToRestore(library, "salt", none))
        assertNull(controller.filtersToRestore(LibraryScreenKey(SourceType.KAVITA, null), "", none))

        assertEquals(fantasy, controller.filtersToRestore(library, "", none))
        assertNull(controller.filtersToRestore(library, "", none))
    }

    @Test
    fun `a committed pull consumes only this library's parked filters and Undo parks them again`() {
        val controller = LibrarySearchPanelController()
        val other = LibraryScreenKey(SourceType.KAVITA, null)
        controller.setAside(library, fantasy)
        controller.setAside(other, cbz)
        var remembered = none
        var shown = cbz

        val undo = checkNotNull(controller.takeForReturn(source, { remembered = it }, { shown = it }))
        assertNull(controller.filtersToRestore(library, "", none))
        assertEquals(cbz, controller.filtersToRestore(other, "", none))

        undo()
        assertEquals(fantasy, remembered)
        assertEquals(none, shown)
        assertNull(controller.filtersToRestore(library, "salt", shown))
        assertEquals(fantasy, controller.filtersToRestore(library, "", shown))
        assertNull(controller.filtersToRestore(library, "", shown))
    }

    @Test
    fun `filters picked during the search win over the ones set aside`() {
        val controller = LibrarySearchPanelController()
        controller.setAside(library, fantasy)

        assertNull(controller.filtersToRestore(library, "salt", cbz))
        assertNull(controller.filtersToRestore(library, "", none))
    }

    @Test
    fun `a series opened from the search never gets the library's filters, nor the ones of an earlier visit`() {
        val controller = LibrarySearchPanelController()
        val series = LibraryScreenKey(source, "series-7")
        controller.setAside(library, fantasy)
        assertNull(controller.filtersToRestore(series, "", none))

        // Its own search sets its own picks aside, for as long as the series is open.
        controller.setAside(series, cbz)
        assertNull(controller.filtersToRestore(library, "salt", none))
        assertNull(controller.filtersToRestore(series, "", none))
        assertEquals(fantasy, controller.filtersToRestore(library, "", none))
    }

    private fun book(title: String, format: FormatType) =
        ReadableItem(id = title, sourceType = source, libraryId = "l", title = title, format = format)
}
