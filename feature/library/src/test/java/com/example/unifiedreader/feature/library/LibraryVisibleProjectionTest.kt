package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryPageRange
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesContainerId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryVisibleProjectionTest {
    private val computer = LibraryDerivedStateComputer()
    private val source = SourceType.KAVITA
    private val library = Library(source.remoteLibraryId("comics"), source, "Comics")
    private val first = issue("1", source, library.id, "akira", "Akira 1").copy(pageCount = 20)
    private val second = issue("2", source, library.id, "akira", "Akira 2").copy(pageCount = 30)
    private val other = issue("3", source, library.id, "blame", "Blame 1")
    private val book = ReadableItem(
        id = source.remoteItemId("book"), sourceType = source, libraryId = library.id,
        title = "Dune", format = FormatType.PDF, pageCount = 100,
    )
    private val books = Library(SourceType.GRIMMORY.remoteLibraryId("books"), SourceType.GRIMMORY, "Books")
    private val foreign = book.copy(id = books.sourceType.remoteItemId("book"), sourceType = books.sourceType, libraryId = books.id)
    private val akiraKey = "${library.id}::akira"
    private val akira = seriesContainerId(source, akiraKey)
    private val blame = seriesContainerId(source, "${library.id}::blame")
    private val root = LibraryDerivedStateInput(
        selectedSource = source,
        libraries = listOf(library, books),
        items = listOf(second, foreign, other, book, first),
        selectedLibrarySortMode = LibrarySortMode.LAST_READ,
        progressByItemId = mapOf(
            first.id to ItemProgressSummary("Finished", 1f, lastReadAtEpochMillis = 10L, isFinished = true),
            other.id to ItemProgressSummary("Reading", 0.5f, lastReadAtEpochMillis = 20L),
        ),
        ratingByItemId = mapOf(first.id to 8),
        locallyAvailableRemoteItemIds = setOf(book.id),
        downloadedRemoteItemIds = setOf(first.id),
        downloadingRemoteItemIds = setOf(second.id, "missing"),
    )

    @Test
    fun `quick and full agree on root membership and order across sorts search and filters`() {
        assertPasses(root, blame, akira, book.id)
        assertPasses(root.copy(pagedGridActive = true), book.id, akira, blame)
        val reversed = root.copy(selectedLibrarySortMode = LibrarySortMode.TITLE, selectedLibrarySortReversed = true)
        assertPasses(reversed, book.id, blame, akira)
        assertPasses(root.copy(selectedLibrarySortMode = LibrarySortMode.PAGES), akira, book.id, blame)
        assertPasses(root.copy(selectedLibrarySearchQuery = "Akira"), akira)
        assertPasses(root.copy(selectedSource = SourceType.GRIMMORY), foreign.id)
        val local = LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL))
        assertPasses(root.copy(selectedLibraryFilters = local), book.id)
        val reading = LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))
        assertPasses(root.copy(selectedLibraryFilters = reading), blame, akira)
        val pages = LibraryFilterState(pages = LibraryPageRange(min = 45, max = 60))
        assertPasses(root.copy(selectedLibraryFilters = pages), akira)
    }

    @Test
    fun `cold start resolves series roots in saved order before normal sorting resumes`() {
        val saved = LibraryOrderedItemScope.coldStart(source, listOf(blame, akira))
        val input = root.copy(selectedLibrarySortMode = LibrarySortMode.ISSUE_COUNT)
        assertPasses(input.copy(orderedItemScope = saved), blame, akira)
        assertPasses(input, akira, blame, book.id)
    }

    @Test
    fun `paged Kavita keeps its landing key through cold start and hydration`() {
        val landing = root.copy(pagedGridActive = true)
        val saved = LibraryOrderedItemScope.coldStart(source, listOf(blame, akira))
        val restoring = landing.copy(orderedItemScope = saved)
        val key = computer.compute(landing).libraryBrowseContextKey
        assertEquals(key, computer.computeQuick(restoring).libraryBrowseContextKey)
        assertEquals(key, computer.compute(restoring).libraryBrowseContextKey)
        assertEquals(key, computer.compute(landing).libraryBrowseContextKey)
        val list = landing.copy(orderedItemScope = LibraryOrderedItemScope("list", saved.itemIds))
        assertNotEquals(key, computer.compute(list).libraryBrowseContextKey)
    }

    @Test
    fun `only a stale cold start order falls back to sorted roots`() {
        val stale = listOf("missing", foreign.id)
        assertPasses(root.copy(orderedItemScope = LibraryOrderedItemScope.coldStart(source, stale)), blame, akira, book.id)
        assertPasses(root.copy(orderedItemScope = LibraryOrderedItemScope("list", stale)))
        val flat = root.copy(selectedSource = books.sourceType)
        assertPasses(flat.copy(orderedItemScope = LibraryOrderedItemScope.coldStart(books.sourceType, listOf("missing"))), foreign.id)
    }

    @Test
    fun `quick and full keep canonical issue order and explicit list order distinct`() {
        val series = root.copy(selectedSeriesKeys = mapOf(source to akiraKey))
        assertPasses(series, first.id, second.id)
        assertPasses(series.copy(selectedLibrarySearchQuery = "Akira"), first.id, second.id)
        val scope = LibraryOrderedItemScope("list", listOf(second.id, foreign.id, "missing", book.id, first.id, second.id))
        val ordered = root.copy(orderedItemScope = scope)
        assertPasses(ordered, second.id, book.id, first.id)
        assertPasses(ordered.copy(selectedLibrarySearchQuery = "Akira"), second.id, first.id)
    }

    private fun assertPasses(input: LibraryDerivedStateInput, vararg expected: String) {
        val quick = computer.computeQuick(input)
        val full = computer.compute(input)
        assertEquals(expected.toList(), quick.visibleItems.map(ReadableItem::id))
        assertEquals(quick.visibleItems, full.visibleItems)
        assertTrue(full.hasAllBadges)
        assertEquals(full.copy(hasAllBadges = false, remoteDownloadActionAvailability = RemoteDownloadActionAvailability()), quick)
        assertSame(quick.selectedLibraryFilterFacets, full.selectedLibraryFilterFacets)
        if (input.pagedGridActive) assertSame(quick.sourceItems, quick.visibleItems)
    }

    @Test
    fun `both lookups expand an active issue to its series and retain unknown ids`() {
        val full = computer.compute(root)
        val expected = setOf(second.id, "missing", akira)
        assertEquals(expected, full.remoteDownloadActionAvailability.activeDownloadingItemIds)
        assertEquals(expected, windowDownloads(full.sourceItems, root.downloadingRemoteItemIds))
    }

    @Test
    fun `only the window lookup contains the synthetic root for a series download`() {
        val ids = setOf(akira)
        val full = computer.compute(root.copy(downloadingRemoteItemIds = ids))
        assertEquals(ids, full.remoteDownloadActionAvailability.activeDownloadingItemIds)
        assertEquals(setOf(akira, first.id, second.id), windowDownloads(full.sourceItems, ids))
    }

    private fun windowDownloads(roots: List<ReadableItem>, ids: Set<String>) = buildRemoteDownloadActionAvailability(
        sourceItems = roots,
        allItems = listOf(first, second, other),
        downloadedItemIds = root.downloadedRemoteItemIds,
        downloadingItemIds = ids,
    ).activeDownloadingItemIds
}
