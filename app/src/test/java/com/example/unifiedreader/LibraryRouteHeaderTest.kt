package com.example.unifiedreader

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryBrowsePreferences
import com.example.unifiedreader.feature.library.LibraryBrowseStateCoordinator
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibrarySeriesOrder
import java.io.File
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibraryRouteHeaderTest {
    @Test
    fun longTitleWalkthroughCannotScrollTheReadingStripInsteadOfTheGrid() {
        // androidTest is a separate source set. Keep this walk on the shared grid-only scroll helper.
        val walk = File("src/androidTest/java/com/example/unifiedreader/LoopInstalledCatalogWalkthrough.kt").readText()
        val showBook = walk.substringAfter("private fun showBook(").substringBefore("@Test")
        assertEquals(true, "compose.scrollToCard(card)" in showBook)
    }

    @Test
    fun aCrossLibraryDownloadWaitsForEveryLibrary() {
        val source = SourceType.BOOKORBIT
        val issues = books.mapIndexed { i, book -> book.copy(sourceType = source, libraryId = "library-$i") }
        val scopes = issues.map { it.remoteItemLocalStateSourceLibraryScopeId() }
        val state = AppUiState(
            selectedSource = source, sourceItems = issues, hydratedSources = setOf(source),
            remoteItemLocalStateKnownSourceLibraryScopeIds = setOf(scopes.first()),
        )
        assertEquals(false, state.seriesFilesKnown())
        assertEquals(true, state.copy(remoteItemLocalStateKnownSourceLibraryScopeIds = scopes.toSet()).seriesFilesKnown())
    }

    private val books = listOf(
        sampleItem(id = "book-1", title = "First", format = FormatType.EPUB),
        sampleItem(id = "book-2", title = "Second", format = FormatType.EPUB),
    )

    @Test
    fun `a source heads its grid by what the catalog holds`() {
        val state = AppUiState(selectedSource = SourceType.KAVITA, sourceItems = books)

        assertEquals(LibraryCatalogKind.Books, state.libraryCatalogKind())
    }

    @Test
    fun `a series search keeps the series heading instead of a catalog heading`() {
        val state = AppUiState(
            selectedSource = SourceType.KAVITA,
            sourceItems = books,
            selectedSeriesKeys = mapOf(SourceType.KAVITA to "series"),
            librarySearchQueriesBySource = mapOf(SourceType.KAVITA to "salt"),
        )

        assertNull(state.libraryCatalogKind())
        val first = books.first().copy(bookMetadata = BookMetadata(seriesName = "The coast"))
        assertEquals("The coast", state.copy(sourceItems = listOf(first)).selectedLibraryContextTitle)
    }

    @Test
    fun `the download waits for the files of this series library only`() {
        val state = AppUiState(
            selectedSource = SourceType.KAVITA,
            sourceItems = books,
            hydratedSources = setOf(SourceType.KAVITA),
        )
        assertEquals(false, state.seriesFilesKnown())
        val scope = books.first().remoteItemLocalStateSourceLibraryScopeId()
        val known = state.copy(remoteItemLocalStateKnownSourceLibraryScopeIds = setOf(scope))
        assertEquals(true, known.seriesFilesKnown())
        assertEquals(false, known.copy(hydratedSources = emptySet()).seriesFilesKnown())
        assertEquals(false, known.copy(selectedSource = SourceType.LOCAL, hydratedSources = setOf(SourceType.LOCAL)).seriesFilesKnown())
    }

    @Test
    fun `changing a series order leaves the source sort and direction alone`() = runBlocking {
        val store = FakeLibraryBrowsePreferencesStore(LibraryBrowsePreferences())
        val controller = AppLibraryBrowseController(LibraryBrowseStateCoordinator(store))
        val source = SourceType.KAVITA
        var state = AppUiState(
            selectedSource = source, selectedSeriesKeys = mapOf(source to "series"),
            librarySortsBySource = mapOf(source to LibrarySortMode.TITLE), libraryReversedSorts = setOf(source),
        )
        val update: AppUiStateUpdater = { transform -> state = transform(state) }
        controller.onLibrarySortModeChanged(state, update, this, LibrarySeriesOrder.Number.mode)
        assertEquals(false, state.librarySeriesUnreadFirst)
        assertEquals(LibrarySortMode.TITLE, state.selectedLibrarySortMode)
        assertEquals(true, state.selectedLibrarySortReversed)
        controller.onLibrarySortModeChanged(state, update, this, LibrarySeriesOrder.UnreadFirst.mode)
        assertEquals(true, state.librarySeriesUnreadFirst)
        assertEquals(LibrarySortMode.TITLE, state.selectedLibrarySortMode)
    }
}
