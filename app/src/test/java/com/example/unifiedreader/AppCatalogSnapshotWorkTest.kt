package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryDerivedState
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.settings.ThemeMode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.shadows.ShadowLog

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppCatalogSnapshotWorkTest {
    private val book = sampleItem(format = FormatType.EPUB)

    @Test
    fun coldBooksHaveTheirStatusesAndFurtherChangesReuseTheCatalogAndFiles() = runTest {
        val one = book.copy(sourceType = SourceType.BOOKORBIT)
        val two = one.copy(id = "two", remoteId = "two")
        val downloads = CountingDownloads()
        val harness = AppCatalogTestHarness(this, listOf(one, two), initialHydrated = false)
        val held = LibraryReadingStatus.ON_HOLD
        val dropped = LibraryReadingStatus.DROPPED
        harness.repository.emitStatuses(mapOf(one.id to held, two.id to dropped))
        var state = harness.recomputeCoordinator.initialize(AppUiState(selectedSource = one.sourceType))
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        harness.coordinator(listOf(downloads)).observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        assertFalse(state.isSelectedSourceHydrated)
        assertEquals(held, state.displayReadingStatusByItemId[one.id])
        assertEquals(dropped, state.displayReadingStatusByItemId[two.id])
        val items = state.items
        val scans = downloads.scans
        assertEquals(1, scans)
        for (next in listOf(dropped, held, null)) {
            harness.repository.emitStatuses(if (next == null) emptyMap() else mapOf(one.id to next))
            runCurrent()
            assertSame(items, state.items)
            assertEquals(scans, downloads.scans)
            assertEquals(next ?: LibraryReadingStatus.NOT_STARTED, state.displayReadingStatusByItemId[one.id])
        }
    }

    @Test
    fun finishAndResetDoNotListFiles() = runTest {
        withDownloads { model, downloads ->
            val initial = downloads.scans
            model.onSetReadStatus(book, markAsRead = true)
            runCurrent()
            assertTrue(model.uiState.progressByItemId.getValue(book.id).isFinished)
            assertEquals(initial, downloads.scans)
            model.onSetReadStatus(book, markAsRead = false)
            runCurrent()
            assertNull(model.uiState.progressByItemId[book.id])
            assertEquals(initial, downloads.scans)
        }
    }

    @Test
    fun readerPreparationChecksTheDownloadedBookWithoutListingFiles() = runTest {
        withDownloads { model, downloads ->
            val initial = downloads.scans
            model.onItemSelected(book)
            runCurrent()
            assertEquals(setOf(book.id), model.uiState.downloadedRemoteItemIds)
            assertEquals(initial, downloads.scans)
        }
    }

    @Test
    fun accountAndServerChangesScanEvenWithTheSameBooks() = runTest {
        val credentials = RemoteSourceTestFixture(this).kavitaCredentials
        val session = checkNotNull(credentials.sessionFlow.value)
        withDownloads(credentials) { _, downloads ->
            val initial = downloads.scans
            credentials.save(session.copy(displayName = "Renamed"))
            runCurrent()
            assertEquals(initial, downloads.scans)
            val other = session.copy(username = "other")
            credentials.save(other)
            runCurrent()
            assertEquals(initial + 1, downloads.scans)
            credentials.save(other.copy(baseUrl = "https://other.example"))
            runCurrent()
            assertEquals(initial + 2, downloads.scans)
        }
    }

    private suspend fun TestScope.withDownloads(
        credentials: KavitaCredentialStore = FakeKavitaCredentialStore(),
        check: suspend (AppViewModel, CountingDownloads) -> Unit,
    ) {
        val downloads = CountingDownloads()
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        var model: AppViewModel? = null
        try {
            model = createViewModel(
                sampleItems = listOf(book), remoteDownloadDataSources = listOf(downloads), kavitaCredentialStore = credentials,
            )
            runCurrent()
            assertTrue(downloads.scans > 0)
            assertTrue(model.uiState.isRemoteItemLocalStateKnown)
            check(model, downloads)
        } finally {
            model?.let(::clearViewModel)
            runCurrent()
            Dispatchers.resetMain()
        }
    }

    @Test
    fun progressRetriesFailedScansWithAndWithoutKnownFiles() = runTest {
        val downloads = CountingDownloads().apply { failNext = true }
        val harness = AppCatalogTestHarness(this, listOf(book))
        val reader = FakeReaderSessionStore()
        val documents = FakeLocalDocumentRepository()
        val catalog = harness.coordinator(listOf(downloads), documents, reader)
        val assembler = AppLibraryStateAssembler(documents, listOf(downloads))
        val refresh = AppLibraryProgressRefreshCoordinator(assembler, reader, harness.dispatchers)
        var state = AppUiState()
        val update: AppUiStateUpdater = { state = it(state) }
        catalog.observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        assertEquals(1, downloads.scans)
        assertFalse(state.isRemoteItemLocalStateKnown)
        fun refreshProgress() {
            refresh.refresh(backgroundScope, { state }, update) { items ->
                catalog.refreshDownloadedRemoteItemIdsAsync(backgroundScope, { state }, update, items)
            }
            runCurrent()
            assertTrue(state.isRemoteItemLocalStateKnown)
        }
        refreshProgress()
        assertEquals(2, downloads.scans)
        downloads.failNext = true
        harness.repository.emitItems(listOf(book.copy(remoteFileId = "changed")))
        runCurrent()
        assertTrue(state.isRemoteItemLocalStateKnown)
        assertEquals(3, downloads.scans)
        refreshProgress()
        assertEquals(4, downloads.scans)
        refreshProgress()
        assertEquals(4, downloads.scans)

        state = state.withRemoteItemLocalState(emptySet(), emptySet(), isKnown = false)
        refreshProgress()
        assertEquals(5, downloads.scans)
    }

    @Test
    fun additionsRemovalsFileChangesAndImportsEachScan() = runTest {
        val added = sampleItem(id = "added", format = FormatType.PDF)
        val local = sampleItem(format = FormatType.PDF, id = "local", isLocalImport = true)
        val documents = FakeLocalDocumentRepository(importResult = local)
        val downloads = CountingDownloads()
        val harness = AppCatalogTestHarness(this, listOf(book))
        var state = AppUiState()
        harness.coordinator(listOf(downloads), documents).observeCatalog(backgroundScope, { state }) { state = it(state) }
        runCurrent()
        assertEquals(1, downloads.scans)
        harness.repository.emitItems(listOf(book, added))
        runCurrent()
        assertEquals(2, downloads.scans)
        harness.repository.emitItems(listOf(book))
        runCurrent()
        assertEquals(3, downloads.scans)
        harness.repository.emitItems(listOf(book.copy(remoteFileId = "replacement")))
        runCurrent()
        assertEquals(4, downloads.scans)
        documents.import(Uri.parse("content://books/local.pdf"))
        runCurrent()
        assertEquals(5, downloads.scans)
    }

    @Test
    fun `BookOrbit restores series then expands the grid when only readiness changes`() = runTest {
        val source = SourceType.BOOKORBIT
        fun book(id: String, series: Long?) = sampleItem(source.remoteItemId(id), id, FormatType.EPUB).copy(
            sourceType = source, libraryId = source.remoteLibraryId("books"), remoteId = id,
            remoteFileType = "EPUB", remoteSeries = series?.let { RemoteSeries(it, number = null, grouped = true) },
        )
        val books = listOf(book("1", 1L), book("2", 1L), book("3", 2L), book("4", null))
        val larger = seriesContainerId(source, "1")
        val smaller = seriesContainerId(source, "2")
        val saved = listOf(smaller, larger)
        val harness = AppCatalogTestHarness(this, emptyList(), initialHydrated = false, withRemoteCovers = false)
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                selectedSource = source, librarySortsBySource = mapOf(source to LibrarySortMode.ISSUE_COUNT),
                coldStartOrderedItemIdsBySource = mapOf(source to saved),
            ),
        )
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        assertFalse(LibraryPagingFeature.isPageable(state))
        harness.coordinator(emptyList()).observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        assertTrue(state.visibleItems.isEmpty())
        harness.repository.emitItems(books)
        runCurrent()
        assertEquals(books, state.items)
        assertFalse(state.isSelectedSourceHydrated)
        assertEquals(saved, state.visibleItems.map(ReadableItem::id))
        val catalog = state.items
        harness.readiness.emit(true)
        runCurrent()
        assertSame(catalog, state.items)
        assertTrue(state.isSelectedSourceHydrated)
        assertEquals(listOf(larger, smaller, books.last().id), state.visibleItems.map(ReadableItem::id))
        assertEquals(state.visibleItems.map(ReadableItem::id).toSet(), state.displayReadingStatusByItemId.keys)
    }

    @Test
    fun publishingAcceptedStatusDoesNoCatalogOrProgressWork() = runTest {
        val books = CountingBooks(List(20) { sampleItem(id = "book-$it", format = FormatType.EPUB) })
        val harness = AppCatalogTestHarness(this, books)
        val progress = CountingProgress<ReaderProgressSnapshot>()
        val coordinator = harness.coordinator(emptyList(), reader = FakeReaderSessionStore(initialProgress = progress))
        var state = harness.recomputeCoordinator.initialize(AppUiState())
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        coordinator.observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        fun computes() = ShadowLog.getLogsForTag("LibraryPerf").count { it.msg.orEmpty().startsWith("derived.compute ") }
        val before = computes()
        assertTrue(before > 0)
        assertTrue(progress.lookups > 0)
        val summaries = CountingProgress<ItemProgressSummary>()
        val held = state.copy(
            items = books, sourceItems = books, visibleItems = books,
            progressByItemId = summaries, displayProgressByItemId = summaries,
        )
        books.reads = 0
        progress.lookups = 0
        val publish = acceptedStatuses(backgroundScope) { held }
        LibraryStatusPerf.tap(1) {
            launch(LibraryStatusPerf.context) { publish(listOf("book-1"), LibraryReadingStatus.FINISHED) }
        }
        runCurrent()
        val line = ShadowLog.getLogsForTag("LibraryPerf").map { it.msg.orEmpty() }.single { "overlayMs=" in it }
        assertTrue(line.startsWith("status op=") && line.endsWith("rows=1"))
        assertEquals(LibraryReadingStatus.FINISHED, state.acceptedReadingStatuses("book-1"))
        assertEquals(0, books.reads)
        assertEquals(0, summaries.lookups)
        assertEquals(0, progress.lookups)
        assertEquals(before, computes())
    }

    @Test
    fun sameCatalogNeedsAMatchAndExpiryCannotEraseALaterChange() = runTest {
        val state = AppUiState(acceptedReadingStatuses = AppReadingStatus { testScheduler.currentTime })
        val publish = acceptedStatuses(backgroundScope) { state }
        val ids = listOf("one", "two")
        val finished = LibraryReadingStatus.FINISHED
        val derived = LibraryDerivedState(readingStatusByItemId = mapOf("one" to finished, "two" to LibraryReadingStatus.NOT_STARTED))
        publish(ids, finished)
        state.withLibraryDerivedState(derived) // A speculative preparation has not been published.
        assertEquals(finished, state.acceptedReadingStatuses("one"))
        val shown = state.withPublishedLibraryDerivedState(derived)
        assertNull(shown.acceptedReadingStatuses("one"))
        assertEquals(finished, shown.acceptedReadingStatuses("two"))
        advanceTimeBy(1_000)
        publish(listOf("two"), LibraryReadingStatus.DROPPED)
        advanceTimeBy(29_000)
        runCurrent()
        assertEquals(LibraryReadingStatus.DROPPED, shown.acceptedReadingStatuses("two"))
        advanceTimeBy(1_000)
        runCurrent()
        assertTrue(shown.acceptedReadingStatuses.isEmpty)
    }

    @Test
    fun onlyPendingAcceptancesShareOneExpiryJobWithIndependentDeadlines() = runTest {
        val finished = LibraryReadingStatus.FINISHED
        val state = AppUiState(
            displayReadingStatusByItemId = mapOf("done" to finished),
            acceptedReadingStatuses = AppReadingStatus { testScheduler.currentTime },
        )
        val publish = acceptedStatuses(backgroundScope) { state }
        fun jobs() = checkNotNull(backgroundScope.coroutineContext[Job]).children.toList()
        publish(listOf("done"), finished)
        assertTrue(jobs().isEmpty())
        publish(listOf("first"), finished)
        val expiry = jobs().single()
        advanceTimeBy(1_000)
        publish(listOf("done"), finished)
        assertSame(expiry, jobs().single())
        publish(listOf("second"), finished)
        assertSame(expiry, jobs().single())
        advanceTimeBy(29_000)
        runCurrent()
        assertNull(state.acceptedReadingStatuses("first"))
        assertEquals(finished, state.acceptedReadingStatuses("second"))
        advanceTimeBy(1_000)
        runCurrent()
        assertTrue(jobs().isEmpty())
    }

    @Test
    fun `theme and readiness keep the same books without another catalog pass`() = runTest {
        val books = CountingBooks(List(20) { sampleItem(id = "book-$it", format = FormatType.EPUB) })
        val harness = AppCatalogTestHarness(this, books, initialHydrated = false, withRemoteCovers = false)
        val progress = CountingProgress<ReaderProgressSnapshot>()
        val downloads = CountingDownloads()
        val coordinator = harness.coordinator(
            downloads = listOf(downloads),
            reader = FakeReaderSessionStore(initialProgress = progress),
        )
        var state = AppUiState()
        coordinator.observeCatalog(backgroundScope, { state }) { reducer -> state = reducer(state) }
        runCurrent()
        val first = state
        assertTrue(books.reads > 0)
        assertEquals(books.size, progress.lookups)
        assertEquals(1, downloads.scans)
        assertSame(first.items.remoteItemLocalStateCacheScopes(), first.items.remoteItemLocalStateCacheScopes())
        books.reads = 0
        progress.lookups = 0

        harness.settings.setThemeMode(ThemeMode.Paper)
        runCurrent()
        assertEquals(ThemeMode.Paper, state.themeMode)
        assertSame(first.items, state.items)
        harness.readiness.emit(true)
        runCurrent()
        assertTrue(SourceType.KAVITA in state.hydratedSources)
        assertSame(first.items, state.items)
        assertEquals(0, books.reads)
        assertEquals(0, progress.lookups)
        assertEquals(1, downloads.scans)

        harness.repository.emitItems(listOf(books.first().copy(title = "Changed")))
        runCurrent()
        assertNotSame(first.items, state.items)
        assertEquals("Changed", state.items.single().title)
        assertEquals(2, downloads.scans)
    }
    @Test
    fun `a snapshot that only carries a setting tries a failed scan again`() = runTest {
        val books = CountingBooks(List(20) { sampleItem(id = "book-$it", format = FormatType.EPUB) })
        val harness = AppCatalogTestHarness(this, books, initialHydrated = false, withRemoteCovers = false)
        val progress = CountingProgress<ReaderProgressSnapshot>()
        val downloads = CountingDownloads()
        val coordinator = harness.coordinator(
            downloads = listOf(downloads),
            reader = FakeReaderSessionStore(initialProgress = progress),
        )
        downloads.failNext = true
        var state = AppUiState()
        coordinator.observeCatalog(backgroundScope, { state }) { reducer -> state = reducer(state) }
        runCurrent()
        assertEquals(1, downloads.scans)
        assertTrue(!state.isRemoteItemLocalStateKnown && !state.isRemoteItemLocalStateRefreshing)

        harness.settings.setThemeMode(ThemeMode.Paper)
        runCurrent()
        assertEquals(2, downloads.scans)
        assertTrue(state.isRemoteItemLocalStateKnown)
    }
}

private class CountingBooks(private val books: List<ReadableItem>) : AbstractList<ReadableItem>() {
    var reads = 0
    override val size get() = books.size
    override fun get(index: Int): ReadableItem {
        reads++
        return books[index]
    }
}

private class CountingProgress<T> : Map<String, T> by emptyMap<String, T>() {
    var lookups = 0
    override fun get(key: String): T? {
        lookups++
        return null
    }
}

private class CountingDownloads : RemoteItemDownloadDataSource by FakeRemoteDownloadDataSource(SourceType.KAVITA) {
    var scans = 0
    var failNext = false
    override suspend fun storedDocumentItemIds(items: List<ReadableItem>): Set<String> {
        scans++
        if (failNext) {
            failNext = false
            throw java.io.IOException("The folder could not be read")
        }
        return emptySet()
    }
}
