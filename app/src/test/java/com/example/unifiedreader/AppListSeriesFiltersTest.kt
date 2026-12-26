package com.example.unifiedreader

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.feature.library.LibraryBrowsePreferences
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** A series opened from a list (Finished, a collection) shows every issue; its library keeps what it showed. */
@RunWith(RobolectricTestRunner::class)
class AppListSeriesFiltersTest {
    private val issues = (1..4).map { number ->
        sampleItem(id = "issue-$number", title = "Star Courier $number", format = FormatType.CBZ).copy(
            remoteId = "issue-$number", remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Star Courier", issueNumber = "$number"),
        )
    }
    private val book = sampleItem(id = "book", title = "A book", format = FormatType.EPUB)
    // Hides every issue of the series, as In progress hides one that is read to the end.
    private val onlyBooks = LibraryFilterState(formats = setOf(FormatType.EPUB))
    private val preferences =
        FakeLibraryBrowsePreferencesStore(LibraryBrowsePreferences(filtersBySource = mapOf(SourceType.KAVITA to onlyBooks)))
    private val viewModel = createViewModel(sampleItems = issues + book, libraryBrowsePreferencesStore = preferences)
    private val series = viewModel.uiState.let { state ->
        createViewModel(sampleItems = state.items).uiState.visibleItems.single(ReadableItem::isSeriesContainer)
    }

    private fun openFromFinished() {
        viewModel.onTopLevelSelected(TopLevelDestination.Lists)
        viewModel.openListSeries(series)
    }

    @Test
    fun `it opens with every issue, and Back brings the library's own view back`() {
        assertEquals(listOf(book), viewModel.uiState.visibleItems)

        openFromFinished()

        assertEquals(TopLevelDestination.Library, viewModel.uiState.topLevel)
        assertEquals(issues, viewModel.uiState.visibleItems)
        assertTrue(viewModel.uiState.selectedLibraryFilters.isEmpty)
        // Nothing of this is saved, and what a new list has to put back afterwards is known.
        assertEquals(onlyBooks, preferences.preferencesFlow.value.filtersBySource[SourceType.KAVITA])
        assertEquals(onlyBooks, viewModel.uiState.ownLibraryFilters(SourceType.KAVITA))

        viewModel.onBackPressed()

        assertEquals(listOf(book), viewModel.uiState.visibleItems)
        assertEquals(onlyBooks, viewModel.uiState.selectedLibraryFilters)
        assertNull(viewModel.uiState.libraryFiltersAside)
    }

    @Test
    fun `every other way out of the series brings the view back too`() {
        val waysOut = listOf<Pair<String, () -> Unit>>(
            "another server" to { viewModel.onSourceSelected(SourceType.LOCAL) },
            "the library's root" to { viewModel.openLibrarySource(SourceType.KAVITA) },
        )
        waysOut.forEach { (name, leave) ->
            openFromFinished()
            // Another tab doesn't leave it: the series is still there when the Library comes back.
            viewModel.onTopLevelSelected(TopLevelDestination.Journal)
            assertTrue(name, viewModel.uiState.libraryFiltersBySource.isEmpty())
            leave()
            assertEquals(name, onlyBooks, viewModel.uiState.libraryFiltersBySource[SourceType.KAVITA])
        }
    }

    @Test
    fun `filters picked inside the series stay, and one opened from the library keeps the library's filters`() {
        openFromFinished()
        val comics = LibraryFilterState(formats = setOf(FormatType.CBZ))
        viewModel.onLibraryFiltersChanged(comics)
        viewModel.onBackPressed()
        assertEquals(comics, viewModel.uiState.selectedLibraryFilters)

        viewModel.onItemSelected(series)
        assertEquals(comics, viewModel.uiState.selectedLibraryFilters)
        assertEquals(issues, viewModel.uiState.visibleItems)
    }
}
