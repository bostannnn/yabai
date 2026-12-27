package com.example.unifiedreader

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterPanel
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

/** An open series shows every issue, however it was opened; its library keeps what it showed. */
@RunWith(RobolectricTestRunner::class)
class AppSeriesFiltersTest {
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
    fun `one opened from the library shows every issue too, and Back is the library as it was`() {
        val inSeriesOnly = LibraryFilterState(series = setOf("Star Courier"), formats = setOf(FormatType.CBZ))
        viewModel.onLibraryFiltersChanged(inSeriesOnly)
        val place = viewModel.uiState.libraryBrowseContextKey

        viewModel.onItemSelected(series)
        assertEquals(issues, viewModel.uiState.visibleItems)
        assertTrue(viewModel.uiState.selectedLibraryFilters.isEmpty)

        viewModel.onBackPressed()
        assertEquals(inSeriesOnly, viewModel.uiState.selectedLibraryFilters)
        assertEquals(listOf(series.id), viewModel.uiState.visibleItems.map(ReadableItem::id))
        // The key its place in the grid is kept under.
        assertEquals(place, viewModel.uiState.libraryBrowseContextKey)
    }

    @Test
    fun `filters picked inside the series count its issues, are never saved and go with the visit`() {
        val comics = LibraryFilterState(formats = setOf(FormatType.CBZ))
        val none = LibraryFilterState(formats = setOf(FormatType.EPUB))
        listOf<() -> Unit>({ openFromFinished() }, { viewModel.onItemSelected(series) }).forEach { open ->
            open()
            viewModel.onLibraryFiltersChanged(comics)
            assertEquals(issues, viewModel.uiState.visibleItems)
            assertEquals(mapOf(FormatType.CBZ to issues.size), viewModel.uiState.selectedLibraryFilterFacets.counts.formats)
            viewModel.onLibraryFiltersChanged(none)
            assertEquals(emptyList<ReadableItem>(), viewModel.uiState.visibleItems)
            viewModel.clearLibraryFilters()
            assertEquals(issues, viewModel.uiState.visibleItems)
            viewModel.onLibraryFiltersChanged(comics)
            assertEquals(onlyBooks, saved())

            viewModel.onBackPressed()
            assertEquals(onlyBooks, viewModel.uiState.selectedLibraryFilters)
            assertEquals(onlyBooks, saved())

            viewModel.onItemSelected(series)
            assertTrue(viewModel.uiState.selectedLibraryFilters.isEmpty)
            viewModel.onBackPressed()
        }
    }

    @Test
    fun `picks in a library without filters go with the visit too`() {
        viewModel.clearLibraryFilters()
        viewModel.onItemSelected(series)
        viewModel.onLibraryFiltersChanged(onlyBooks)
        viewModel.onBackPressed()
        assertTrue(viewModel.uiState.libraryFiltersBySource.isEmpty())
        assertNull(saved())
    }

    @Test
    fun `a search finds the series, and its issues are all there`() {
        viewModel.clearLibraryFilters()
        viewModel.onLibrarySearchQueryChanged("Courier 2")
        viewModel.onItemSelected(series)
        assertEquals("", viewModel.uiState.selectedLibrarySearchQuery)
        assertEquals(issues, viewModel.uiState.visibleItems)

        viewModel.onLibrarySearchQueryChanged("Courier 3")
        assertEquals(listOf(issues[2]), viewModel.uiState.visibleItems)

        viewModel.onBackPressed()
        assertEquals("Courier 2", viewModel.uiState.selectedLibrarySearchQuery)
    }

    @Test
    fun `a list's own filters and the sections of Filters reach the library, not the open series`() {
        viewModel.onItemSelected(series)
        val ofList = LibraryFilterState(genres = setOf("Noir"))
        viewModel.onLibraryFiltersChanged(ofList, SourceType.KAVITA, persist = false)
        assertEquals(issues, viewModel.uiState.visibleItems)
        assertEquals(ofList, viewModel.uiState.ownLibraryFilters(SourceType.KAVITA))
        viewModel.onLibraryFiltersChanged(onlyBooks, SourceType.KAVITA)

        viewModel.onLibraryFiltersChanged(LibraryFilterState(formats = setOf(FormatType.CBZ)))
        viewModel.onLibraryFilterPanelsChanged(SourceType.KAVITA, listOf(LibraryFilterPanel.Format))
        assertEquals(onlyBooks, saved())
        viewModel.onBackPressed()
        assertEquals(onlyBooks, viewModel.uiState.selectedLibraryFilters)
    }

    @Test
    fun `a series that is open when Android ends the app comes back whole`() {
        val route = FakeAppActiveRouteStore()
        val items = issues + book
        createViewModel(sampleItems = items, libraryBrowsePreferencesStore = preferences, activeRouteStore = route).onItemSelected(series)

        val again = createViewModel(sampleItems = items, libraryBrowsePreferencesStore = preferences, activeRouteStore = route)
        assertEquals(issues, again.uiState.visibleItems)
        again.onBackPressed()
        assertEquals(onlyBooks, again.uiState.selectedLibraryFilters)
        assertEquals(listOf(book), again.uiState.visibleItems)
    }

    private fun saved() = preferences.preferencesFlow.value.filtersBySource[SourceType.KAVITA]
}
