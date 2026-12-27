package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryNavigationTest {
    @Test
    fun `returning to a series in another order uses a different scroll position but the root keeps its own`() {
        val root = AppUiState(selectedSource = SourceType.KAVITA, libraryBrowseContextKey = "root")
        val series = root.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to "A"), libraryBrowseContextKey = "series A")
        assertNotEquals(series.libraryScrollContextKey, series.copy(librarySeriesUnreadFirst = false).libraryScrollContextKey)
        assertEquals(root.libraryScrollContextKey, root.copy(librarySeriesUnreadFirst = false).libraryScrollContextKey)
    }

    @Test
    fun `a pile alone can be retained only while its issue is in the catalog`() {
        val issue = ReadableItem("2", SourceType.KAVITA, "library", title = "Issue 2", format = FormatType.CBZ)
        val shelves = LibraryShelvesState(pile = listOf(LibraryPileEntry(issue, null, 100L)))
        val state = AppUiState(selectedSource = SourceType.KAVITA, items = listOf(issue), libraryShelvesState = shelves)
        val retained = AppLibraryRetainedPresentations()
        retained.retain(state)
        assertEquals(shelves.asLoading(), retained.loadingRootShelvesFor(state))
        val removed = state.copy(items = emptyList())
        assertNull(retained.loadingRootShelvesFor(removed))
        assertNull(retained.presentationFor(removed))
    }

    @Test
    fun `only the active destination can put away the dock`() {
        assertTrue(TopLevelDestination.Journal.allowsDock(editingLibrary = true, editingLists = true))
        assertTrue(TopLevelDestination.Settings.allowsDock(editingLibrary = true, editingLists = true))
        assertTrue(TopLevelDestination.Library.allowsDock(editingLibrary = false, editingLists = true))
        assertTrue(TopLevelDestination.Lists.allowsDock(editingLibrary = true, editingLists = false))
        assertFalse(TopLevelDestination.Library.allowsDock(editingLibrary = true, editingLists = false))
        assertFalse(TopLevelDestination.Lists.allowsDock(editingLibrary = false, editingLists = true))
    }

    @Test
    fun `the folded name leaves no retry or source button over the reading title`() {
        val retry: () -> Unit = {}
        assertNull(visibleNameAction(true, retry))
        assertSame(retry, visibleNameAction(false, retry))
        assertNull(visibleNameAction(false, null))
    }
}
