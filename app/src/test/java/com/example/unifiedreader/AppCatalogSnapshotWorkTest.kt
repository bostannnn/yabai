package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.settings.ThemeMode
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppCatalogSnapshotWorkTest {
    @Test
    fun `theme and readiness keep the same books without another catalog pass`() = runTest {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val dispatchers = AppDispatchers(io = dispatcher, default = dispatcher)
        val settings = FakeSettingsPreferencesStore()
        val readiness = FakeRemoteCatalogReadiness(initialHydrated = false)
        val books = CountingBooks(List(20) { sampleItem(id = "book-$it", format = FormatType.EPUB) })
        val repository = FakeReadableItemRepository(books)
        val libraries = FakeLibraryRepository()
        val documents = FakeLocalDocumentRepository()
        val progress = CountingProgress()
        val reader = FakeReaderSessionStore(initialProgress = progress)
        val downloads = CountingDownloads()
        val assembler = AppLibraryStateAssembler(documents, listOf(downloads))
        val coordinator = AppCatalogStateCoordinator(
            libraries, repository, documents, assembler,
            ObserveAppCatalogSnapshotsUseCase(
                settings, libraries, repository, readiness, documents, reader, assembler, dispatchers,
            ),
            reader,
            RemoteCoverController(
                coverDataSources = emptyMap(),
                coverAccess = emptyMap(),
                remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
                visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
                appDispatchers = dispatchers,
                applicationScope = backgroundScope,
            ),
            dispatchers,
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

        settings.setThemeMode(ThemeMode.Paper)
        runCurrent()
        assertEquals(ThemeMode.Paper, state.themeMode)
        assertSame(first.items, state.items)
        readiness.emit(true)
        runCurrent()
        assertTrue(SourceType.KAVITA in state.hydratedSources)
        assertSame(first.items, state.items)
        assertEquals(0, books.reads)
        assertEquals(0, progress.lookups)
        assertEquals(1, downloads.scans)

        repository.emitItems(listOf(books.first().copy(title = "Changed")))
        runCurrent()
        assertNotSame(first.items, state.items)
        assertEquals("Changed", state.items.single().title)
        assertEquals(2, downloads.scans)
    }
    @Test
    fun `a snapshot that only carries a setting tries a failed scan again`() = runTest {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val dispatchers = AppDispatchers(io = dispatcher, default = dispatcher)
        val settings = FakeSettingsPreferencesStore()
        val readiness = FakeRemoteCatalogReadiness(initialHydrated = false)
        val books = CountingBooks(List(20) { sampleItem(id = "book-$it", format = FormatType.EPUB) })
        val repository = FakeReadableItemRepository(books)
        val libraries = FakeLibraryRepository()
        val documents = FakeLocalDocumentRepository()
        val progress = CountingProgress()
        val reader = FakeReaderSessionStore(initialProgress = progress)
        val downloads = CountingDownloads()
        val assembler = AppLibraryStateAssembler(documents, listOf(downloads))
        val coordinator = AppCatalogStateCoordinator(
            libraries, repository, documents, assembler,
            ObserveAppCatalogSnapshotsUseCase(
                settings, libraries, repository, readiness, documents, reader, assembler, dispatchers,
            ),
            reader,
            RemoteCoverController(
                coverDataSources = emptyMap(),
                coverAccess = emptyMap(),
                remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
                visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
                appDispatchers = dispatchers,
                applicationScope = backgroundScope,
            ),
            dispatchers,
        )
        downloads.failNext = true
        var state = AppUiState()
        coordinator.observeCatalog(backgroundScope, { state }) { reducer -> state = reducer(state) }
        runCurrent()
        assertEquals(1, downloads.scans)
        assertTrue(!state.isRemoteItemLocalStateKnown && !state.isRemoteItemLocalStateRefreshing)

        settings.setThemeMode(ThemeMode.Paper)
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

private class CountingProgress : Map<String, ReaderProgressSnapshot> by emptyMap<String, ReaderProgressSnapshot>() {
    var lookups = 0
    override fun get(key: String): ReaderProgressSnapshot? {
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
