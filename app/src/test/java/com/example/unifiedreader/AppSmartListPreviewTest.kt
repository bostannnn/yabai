package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.ListsRouteState
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AppSmartListPreviewTest {
    @Test
    fun `new and edited smart lists preview only the rule and leave the library search intact`() {
        val first = sampleItem("one", "Orchard", FormatType.EPUB)
        val second = sampleItem("two", "Harbour", FormatType.EPUB)
        val other = sampleItem("three", "Desert", FormatType.PDF)
        val viewModel = createViewModel(sampleItems = listOf(first, second, other))
        val source = SourceType.KAVITA
        val state = ListsRouteState()
        val rule = LibraryFilterState(formats = setOf(FormatType.EPUB))
        try {
            viewModel.openLibrarySource(source)
            viewModel.onLibrarySearchQueryChanged("Orchard")
            assertEquals(listOf(first), viewModel.uiState.visibleItems)
            val previous = viewModel.uiState.ownLibraryFilters(source)
            val modes = listOf(
                ListLibraryMode.NewSmart(source, previous),
                ListLibraryMode.ChangeFilters("id", "Books", source, previous),
            )
            modes.forEach { mode ->
                viewModel.onTopLevelSelected(TopLevelDestination.Lists)
                val creating = mode is ListLibraryMode.NewSmart
                startListLibraryMode(mode, if (creating) LibraryFilterState() else rule, state, viewModel)
                if (creating) viewModel.onLibraryFiltersChanged(rule, persist = false)

                assertEquals(setOf(first, second), viewModel.uiState.visibleItems.toSet())
                viewModel.onLibrarySearchQueryChanged("Harbour")
                assertEquals("", viewModel.uiState.selectedLibrarySearchQuery)
                endListLibraryMode(state, viewModel, openListId = null)
                assertEquals("Orchard", viewModel.uiState.selectedLibrarySearchQuery)
                assertEquals(previous, viewModel.uiState.selectedLibraryFilters)
                assertEquals(listOf(first), viewModel.uiState.visibleItems)
            }
        } finally {
            clearViewModel(viewModel)
        }
    }
}
