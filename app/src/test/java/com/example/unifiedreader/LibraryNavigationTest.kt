package com.example.unifiedreader

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.ListsRouteState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryNavigationTest {
    @Test
    fun `toasts clear navigation once across rail, dock and selection layouts`() {
        val full = PaddingValues()
        val navigation = 60.dp
        val selection = 128.dp
        assertEquals(navigation, full.toastBottomInset(system = navigation, dock = 0.dp))
        assertEquals(112.dp, full.toastBottomInset(system = 24.dp, dock = 112.dp))
        assertEquals(0.dp, PaddingValues(bottom = navigation).toastBottomInset(system = navigation, dock = 0.dp))
        assertEquals(0.dp, PaddingValues(bottom = selection).toastBottomInset(system = navigation, dock = 0.dp))
    }

    @Test
    fun `dock search returns to the lists field without changing tab or query`() {
        val lists = ListsRouteState(openListId = "weekend", searchQuery = "Travel", filter = ListsFilter.Yours)
        TopLevelDestination.Lists.searchFromDock(
            onSelect = { error("Unexpected navigation to $it") },
            onSearch = { error("Unexpected library search") },
            onListsSearch = lists::requestSearch,
        )

        assertNull(lists.openListId)
        assertTrue(lists.shouldFocusSearch)
        assertEquals("Travel", lists.searchQuery)
        assertEquals(ListsFilter.Yours, lists.filter)
    }

    @Test
    fun `no selected id skips catalog lookup and an open reader prefers the catalog`() {
        val item = sampleItem(format = FormatType.CBZ)
        var reads = 0
        val catalog = object : AbstractList<ReadableItem>() {
            override val size = 1
            override fun get(index: Int): ReadableItem = item.also { reads++ }
        }
        val state = AppUiState(items = catalog, selectedReaderItem = item.copy(title = "Fallback"))
        assertNull(state.selectedItem)
        assertEquals(0, reads)

        val open = state.copy(selectedItemId = item.id, activeReader = item.format)
        assertSame(item, open.selectedItem)
        assertEquals(1, reads)
        assertSame(state.selectedReaderItem, open.copy(items = emptyList()).selectedItem)
    }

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
