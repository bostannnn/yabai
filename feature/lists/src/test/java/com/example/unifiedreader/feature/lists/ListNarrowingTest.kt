package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.mutableStateOf
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ListNarrowingTest {
    private val items = listOf("a", "b", "c").associateWith { id ->
        ReadableItem(
            id = id, sourceType = SourceType.LOCAL, libraryId = "test", title = id,
            format = if (id == "a") FormatType.PDF else FormatType.EPUB,
        )
    }
    private val list = UserList(
        id = "list", name = "Books", description = null, kind = UserListKind.User, order = UserListOrder.Custom,
        hideFinished = false, createdAtEpochMillis = 1, updatedAtEpochMillis = 1, lastOpenedAtEpochMillis = 0,
        entries = items.values.mapIndexed { index, item -> item.toUserListEntry(position = index, addedAtEpochMillis = 1) },
    )

    @Test
    fun `a filter drops hidden picks and Select all takes only the remaining books`() {
        val page = page()
        val state = ListsRouteState(openListId = list.id)
        state.bookSelection = setOf("a", "b")
        page.filters = LibraryFilterState(formats = setOf(FormatType.EPUB))
        state.updateSelectableBooks(list.id, page.selectableIds)

        assertEquals(setOf("b"), state.bookSelection)
        assertTrue(state.canSelectAllBooks)
        state.bookSelection = state.selectableBookIds
        assertEquals(setOf("b", "c"), state.bookSelection)
        assertFalse(state.canSelectAllBooks)
        assertEquals("2 of 3", page.count())

        page.filters = LibraryFilterState(formats = setOf(FormatType.CBZ))
        state.updateSelectableBooks(list.id, page.selectableIds)
        assertEquals(emptySet<String>(), state.bookSelection)
        assertFalse(state.canSelectAllBooks)
    }

    @Test
    fun `a closing page cannot replace the next list's selection`() {
        val state = ListsRouteState(openListId = list.id)
        state.bookSelection = setOf("a")
        state.updateSelectableBooks(list.id, page().selectableIds)
        state.openList("next")
        state.bookSelection = setOf("other")
        state.updateSelectableBooks("next", setOf("other"))
        state.updateSelectableBooks(list.id, page().selectableIds)

        assertEquals(setOf("other"), state.bookSelection)
        assertEquals(setOf("other"), state.selectableBookIds)
        assertFalse(state.canSelectAllBooks)
    }

    @Test
    fun `a list's sheet over the whole window puts paper behind the clock until the page leaves`() {
        val state = ListsRouteState(openListId = list.id)
        state.flight.settle(list)
        assertFalse(state.pageHasRow)
        state.flight.page.hasRow = true
        assertTrue(state.pageHasRow)
        assertTrue(state.flight.page.isReady)
        assertTrue(state.isClockOnColour)
        assertFalse(state.isClockOnPaper)

        state.flight.page.isOverClock = true
        assertTrue(state.isClockOnPaper)
        assertFalse(state.isClockOnColour)

        state.flight.page.clear()
        assertFalse(state.pageHasRow)
        assertFalse(state.flight.page.isReady)
        assertFalse(state.isClockOnPaper)
    }

    @Test
    fun `dragging a wide list onto paper and back changes the clock while the same page stays open`() {
        val state = ListsRouteState(openListId = list.id)
        state.flight.settle(list)
        val page = state.flight.page
        page.reportWidePage(whiteClock = true) { false }
        assertTrue(state.isClockOnColour)

        page.reportWidePage(whiteClock = false) { false }
        assertTrue(state.isClockOnPaper)
        assertFalse(state.isClockOnColour)

        page.reportWidePage(whiteClock = true) { false }
        assertFalse(state.isClockOnPaper)
        assertTrue(state.isClockOnColour)
    }

    @Test
    fun `picking books keeps the list's colour behind the clock and an empty list has none`() {
        val state = ListsRouteState(openListId = list.id)
        state.flight.settle(list)
        assertTrue(state.isClockOnColour)
        state.bookSelection = setOf("a")
        assertTrue(state.isBarRaised)
        assertFalse(state.isBarScrimmed)
        assertTrue(state.isClockOnColour)

        state.flight.settle(list.copy(entries = emptyList()))
        assertTrue(state.isBarScrimmed)
        assertFalse(state.isClockOnColour)
    }

    @Test
    fun `Hide finished excludes finished books from selection and keeps the total even when none remain`() {
        val narrowed = page("a", "b")
        assertEquals(setOf("c"), narrowed.selectableIds)
        assertEquals("1 of 3", narrowed.count())
        assertFalse(narrowed.narrows)
        assertEquals("0 of 3", page("a", "b", "c").count())
    }

    @Test
    fun `only an explicit filter shows the total when every book matches`() {
        val page = page()
        assertEquals("3", page.count())
        page.filters = LibraryFilterState(libraries = setOf("test"))
        assertEquals("3 of 3", page.count())
    }

    private fun page(vararg finished: String): ListNarrowing {
        val progress = finished.associateWith { ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true) }
        return ListNarrowing(
            list.copy(hideFinished = finished.isNotEmpty()), list.books(items, progress), emptySet(),
            mutableStateOf(LibraryFilterState()), mutableStateOf(false),
        )
    }
}
