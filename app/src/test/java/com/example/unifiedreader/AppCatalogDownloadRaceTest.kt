package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.downloads.RemoteDownloadQueueController
import com.example.unifiedreader.feature.downloads.RemoteDownloadWorkerRunner
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.ui.components.AppToastMessage
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppCatalogDownloadRaceTest {
    private val book = sampleItem(id = "finished", format = FormatType.EPUB)
    private val added = sampleItem(id = "added", format = FormatType.EPUB)

    @Test
    fun `completion from the old screen joins the new catalog scan`() = runTest {
        val catalog = Catalog(this, listOf(book))
        catalog.stored += added.id
        val scan = catalog.startHeldScan(listOf(book, added))
        runCurrent()

        catalog.complete(book)
        runCurrent()
        scan.complete(Unit)
        assertEquals(1, catalog.scans)
        assertTrue(catalog.state.isRemoteItemLocalStateRefreshing)
        runCurrent()

        catalog.assertDownloaded(setOf(book.id, added.id))
        assertEquals(setOf(book.id, added.id), catalog.state.remoteItemLocalStateItemIds)
    }

    @Test
    fun `a completion after the scan uses the catalog still waiting for presentation`() = runTest {
        val catalog = Catalog(this, listOf(book))
        catalog.stored += added.id
        catalog.startHeldScan(listOf(book, added)).complete(Unit)
        runCurrent()
        catalog.assertDownloaded(setOf(added.id))

        catalog.complete(book)
        runCurrent()

        catalog.assertDownloaded(setOf(book.id, added.id))
        assertEquals(1, catalog.scans)
    }

    @Test
    fun `a superseded scan returning last cannot replace the winning scan and its completion`() = runTest {
        val books = listOf(book, added)
        val catalog = Catalog(this, books)
        val old = catalog.startHeldScan(books)
        runCurrent()
        catalog.stored += added.id
        val newer = catalog.startHeldScan(listOf(book.copy(title = "Updated"), added))
        runCurrent()
        catalog.complete(book)
        newer.complete(Unit)
        runCurrent()
        old.complete(Unit)
        runCurrent()

        catalog.assertDownloaded(setOf(book.id, added.id))
        assertEquals(2, catalog.scans)
    }

    @Test
    fun `completion joining a scan after deletion uses the newer device marks`() = runTest {
        val books = listOf(book, added)
        val catalog = Catalog(this, books)
        catalog.stored += added.id
        val scan = catalog.startHeldScan(books)
        runCurrent()

        catalog.stored -= added.id
        catalog.state = catalog.state.withRemoteItemLocalState(emptySet(), emptySet())
        catalog.complete(book)
        scan.complete(Unit)
        runCurrent()

        catalog.assertDownloaded(setOf(book.id))
        assertEquals(1, catalog.scans)
    }

    @Test
    fun `failed completion check publishes the successful scan and retries only the completion`() = runTest {
        val books = listOf(book, added)
        val catalog = Catalog(this, books)
        catalog.state = catalog.state.withRemoteItemLocalState(emptySet(), emptySet())
        catalog.stored += added.id
        val scan = catalog.startHeldScan(books)
        runCurrent()
        catalog.failedChecks = 1
        catalog.complete(book)
        scan.complete(Unit)
        runCurrent()

        assertEquals(listOf(emptySet<String>(), setOf(added.id)), catalog.marksAtCheck)
        catalog.assertDownloaded(setOf(book.id, added.id))
        assertEquals(1, catalog.scans)
    }

    @Test
    fun `a second failed completion check leaves the scan settled without another retry`() = runTest {
        val books = listOf(book, added)
        val catalog = Catalog(this, books)
        catalog.stored += added.id
        val scan = catalog.startHeldScan(books)
        runCurrent()
        catalog.failedChecks = 2
        catalog.complete(book)
        scan.complete(Unit)
        runCurrent()

        assertEquals(2, catalog.marksAtCheck.size)
        catalog.assertDownloaded(setOf(added.id))
        assertEquals(1, catalog.scans)
    }

    @Test
    fun `deletion scan finishing after sync cannot erase a newer completion`() = runTest {
        val removed = sampleItem(id = "removed", format = FormatType.EPUB)
        val catalog = Catalog(this, listOf(removed, book))
        catalog.stored += removed.id
        val deletion = catalog.delete(removed)
        runCurrent()
        assertFalse(removed.id in catalog.stored)
        assertEquals(1, catalog.scans)

        catalog.stored += added.id
        val sync = catalog.startHeldScan(listOf(book, added))
        runCurrent()
        catalog.complete(book)
        sync.complete(Unit)
        runCurrent()
        catalog.assertDownloaded(setOf(book.id, added.id))

        deletion.complete(Unit)
        runCurrent()
        catalog.assertDownloaded(setOf(book.id, added.id))
    }

    @Test
    fun `a persistently failing Kavita file does not block a Grimmory completion`() = runTest {
        val other = added.copy(sourceType = SourceType.GRIMMORY, libraryId = SourceType.GRIMMORY.remoteLibraryId("books"))
        val files = FakeRemoteDownloadDataSource(SourceType.GRIMMORY, mutableSetOf(other.id))
        var healthyChecks = 0
        val grimmory = object : RemoteItemDownloadDataSource by files {
            override fun storedDocumentUri(item: ReadableItem): Uri? {
                healthyChecks++
                return files.storedDocumentUri(item)
            }
        }
        val catalog = Catalog(this, listOf(book, other), grimmory)
        catalog.state = catalog.state.withRemoteItemLocalState(emptySet(), emptySet())
        catalog.failedChecks = Int.MAX_VALUE
        catalog.complete(book)
        runCurrent()
        assertEquals(2, catalog.marksAtCheck.size)

        catalog.complete(other)
        runCurrent()

        catalog.assertDownloaded(setOf(other.id))
        assertEquals(1, healthyChecks)
        assertEquals(setOf(other.id), catalog.marksAtCheck.last())
        assertEquals(0, catalog.scans)
    }

    @Test
    fun `a scan rejected after deletion cannot restore the file in cache`() = runTest {
        val books = listOf(book)
        val catalog = Catalog(this, books)
        catalog.startHeldScan(books).complete(Unit)
        runCurrent()
        catalog.assertDownloaded(emptySet())

        catalog.stored += book.id
        val scan = catalog.startHeldScan(books)
        runCurrent()
        catalog.stored -= book.id
        catalog.state = catalog.state.withRemoteItemLocalState(emptySet(), emptySet())
        scan.complete(Unit)
        runCurrent()

        catalog.assertDownloaded(emptySet())
    }

    @Test
    fun `removal during a scan deletes now and one Undo downloads only the previously stored issues`() = runTest {
        val first = sampleItem(id = "first", format = FormatType.CBZ).copy(remoteFileType = "series")
        val second = first.copy(id = "second", remoteId = "second")
        val key = checkNotNull(first.seriesGroupKey())
        val series = first.copy(id = seriesContainerId(first.sourceType, key), remoteId = key)
        val books = listOf(first, second, first.copy(id = "missing", remoteId = "missing"))
        val catalog = Catalog(this, books)
        catalog.policy.markReachable(first.sourceType)
        catalog.stored += listOf(first.id, second.id)
        catalog.startHeldScan(books).complete(Unit)
        runCurrent()

        val scan = catalog.startHeldScan(books)
        runCurrent()
        catalog.removeWithUndo(series)
        runCurrent()
        assertTrue(catalog.stored.isEmpty())
        assertTrue(catalog.queue.entries.isEmpty())
        scan.complete(Unit)
        runCurrent()
        catalog.assertDownloaded(emptySet())

        val toast = catalog.toasts.single()
        assertEquals("Undo", toast.actionLabel)
        requireNotNull(toast.onAction).invoke()
        runCurrent()
        assertEquals(listOf(first.id, second.id), catalog.queue.entries.single().actionItemIds)
        assertEquals(setOf(first.id, second.id), catalog.stored)
    }

    @Test
    fun `offline Undo reports the server without a queued job or restored device marks`() = runTest {
        for (deviceOffline in listOf(false, true)) {
            val catalog = Catalog(this, listOf(book))
            catalog.policy.markReachable(book.sourceType)
            catalog.stored += book.id
            catalog.startHeldScan(listOf(book)).complete(Unit)
            runCurrent()
            catalog.removeWithUndo(book)
            runCurrent()
            if (deviceOffline) catalog.network.setNetworkAvailable(false) else catalog.policy.markUnavailable(book.sourceType)
            requireNotNull(catalog.toasts.single().onAction).invoke()
            runCurrent()

            assertEquals("Can't reach Kavita", catalog.toasts.last().text)
            assertTrue(catalog.toasts.last().isError)
            assertTrue(catalog.queue.entries.isEmpty())
            assertTrue(catalog.stored.isEmpty())
            catalog.assertDownloaded(emptySet())
        }
    }

    // The reducer already has the new catalog while the screen still shows the previous one.
    private class Catalog(
        private val scope: TestScope,
        shownItems: List<ReadableItem>,
        otherSource: RemoteItemDownloadDataSource? = null,
    ) {
        private val shown = AppUiState(items = shownItems)
        var state = shown
        val stored = mutableSetOf<String>()
        var scans = 0
        var failedChecks = 0
        val marksAtCheck = mutableListOf<Set<String>>()
        private var gate = CompletableDeferred<Unit>()
        private val cache = InMemoryRemoteItemLocalStateCache()
        private val files = FakeRemoteDownloadDataSource(SourceType.KAVITA, stored)
        private val downloads = object : RemoteItemDownloadDataSource by files {
            override fun storedDocumentUri(item: ReadableItem): Uri? {
                marksAtCheck += state.downloadedRemoteItemIds
                if (marksAtCheck.size <= failedChecks) throw java.io.IOException("File check failed")
                return files.storedDocumentUri(item)
            }

            override suspend fun storedDocumentItemIds(items: List<ReadableItem>): Set<String> {
                scans++
                val found = files.storedDocumentItemIds(items)
                // A directory listing already in progress can finish even after cancellation.
                withContext(NonCancellable) { gate.await() }
                return found
            }
        }
        private val sources = listOfNotNull(downloads, otherSource)
        private val dispatcher = StandardTestDispatcher(scope.testScheduler)
        private val dispatchers = AppDispatchers(io = dispatcher, default = dispatcher)
        private val documents = FakeLocalDocumentRepository()
        private val reader = FakeReaderSessionStore()
        val policy = RemoteSourceConnectivityPolicy()
        val network = FakeAppNetworkConnectivityMonitor(initialAvailable = true)
        private val connections = AppNetworkChangeCoordinator(network, StoredSessionServerAddressPreference(emptyMap()))
        val queue = TestDownloadQueueStore()
        val toasts = mutableListOf<AppToastMessage>()
        private val covers = RemoteCoverController(
            coverDataSources = emptyMap(),
            coverAccess = emptyMap(),
            remoteSourceConnectivityPolicy = policy,
            visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
            appDispatchers = dispatchers,
            applicationScope = scope.backgroundScope,
        )
        private val coordinator = createCoordinator()

        private val controller by lazy {
            AppRemoteDownloadController(
                libraryActionsCoordinator = AppLibraryActionsCoordinator(
                    ImportDocumentUseCase(documents),
                    DeleteImportedItemUseCase(DefaultImportedItemDeletionService(documents, reader)),
                    DeleteRemoteLocalFileUseCase(sources, dispatchers),
                    covers,
                ),
                catalogStateCoordinator = coordinator,
                remoteDownloadQueueController = RemoteDownloadQueueController(
                    queue,
                    ImmediateDownloadWorkScheduler(scope).apply {
                        runner = RemoteDownloadWorkerRunner(queue, sources, emptyList())
                    },
                    sources,
                    ioDispatcher = dispatcher,
                ),
                readableItemLookup = object : ReadableItemLookup {
                    override suspend fun getItemById(itemId: String): ReadableItem? = null
                    override suspend fun getItemsByIds(itemIds: List<String>) = emptyList<ReadableItem>()
                    override suspend fun getSeriesMemberItems(item: ReadableItem) = emptyList<ReadableItem>()
                    override suspend fun getMemberItemsForRoots(source: SourceType, rootIds: List<String>) = emptyList<ReadableItem>()
                },
                remoteSourceConnectivityPolicy = policy,
                remoteSourceConnectivityStartupCoordinator = RemoteSourceConnectivityStartupCoordinator(emptyList(), policy),
            )
        }

        fun delete(item: ReadableItem): CompletableDeferred<Unit> {
            state = state.withRemoteItemLocalState(setOf(item.id), setOf(item.id))
            removeWithUndo(item)
            return gate
        }

        fun removeWithUndo(item: ReadableItem) {
            controller.onDeleteRemoteLocalFile(
                { state }, { reducer -> state = reducer(state) }, scope, item,
                AppRemoteDownloadController.RemovalCallbacks(connections::isNetworkAvailable) { toast -> toasts += toast },
            )
        }

        fun startHeldScan(items: List<ReadableItem>): CompletableDeferred<Unit> {
            state = state.copy(items = items)
            gate = CompletableDeferred()
            refresh(items, emptySet())
            return gate
        }

        fun complete(item: ReadableItem) {
            stored += item.id
            refresh(shown.items, setOf(item.id))
        }

        private fun refresh(items: List<ReadableItem>, completed: Set<String>) {
            coordinator.refreshDownloadedRemoteItemIdsAsync(
                scope, { shown }, { reducer -> state = reducer(state) }, items, completed,
            )
        }

        fun assertDownloaded(ids: Set<String>) {
            assertEquals(ids, state.downloadedRemoteItemIds)
            assertEquals(ids, state.locallyAvailableRemoteItemIds)
            assertTrue(state.isRemoteItemLocalStateKnown)
            assertFalse(state.isRemoteItemLocalStateRefreshing)
            assertEquals(ids, cache.load(state.items)?.downloadedItemIds)
        }

        private fun createCoordinator(): AppCatalogStateCoordinator {
            val libraries = FakeLibraryRepository()
            val repository = FakeReadableItemRepository(items = shown.items)
            val assembler = AppLibraryStateAssembler(documents, sources, cache)
            return AppCatalogStateCoordinator(
                libraries, repository, documents, assembler,
                ObserveAppCatalogSnapshotsUseCase(
                    FakeSettingsPreferencesStore(), libraries, repository, FakeRemoteCatalogReadiness(),
                    documents, reader, assembler, dispatchers,
                ),
                reader,
                covers,
                dispatchers,
            )
        }
    }
}
