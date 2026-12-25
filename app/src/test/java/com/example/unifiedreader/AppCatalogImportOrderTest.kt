package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Runnable
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** An import or a removal publishes its own list at once and can overtake a catalog snapshot read before it. */
@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppCatalogImportOrderTest {
    private val remoteBook = sampleItem(id = "remote-book", title = "Remote Book", format = FormatType.EPUB)
    private val importedBook =
        sampleItem(id = "local-book", title = "Imported Book", format = FormatType.PDF, isLocalImport = true)

    @Test
    fun `an imported book stays when an older catalog read lands after it`() = runTest {
        val catalog = CatalogUnderTest(this, FakeLocalDocumentRepository(importResult = importedBook))
        catalog.readSnapshotAndHoldIt()

        catalog.documents.import(Uri.parse("content://books/imported.pdf"))
        catalog.publishImports(selectedItemId = importedBook.id, activeReader = FormatType.PDF)
        val statesAfterImport = catalog.statesAfter { catalog.releaseSnapshots() }

        assertTrue(statesAfterImport.isNotEmpty())
        statesAfterImport.forEach { state ->
            assertEquals(listOf(remoteBook, importedBook), state.items)
            assertEquals(importedBook, state.selectedItem)
            assertEquals(setOf(remoteBook.id, importedBook.id), state.progressByItemId.keys)
        }
    }

    @Test
    fun `a removed book stays away when an older catalog read lands after it`() = runTest {
        val catalog = CatalogUnderTest(this, FakeLocalDocumentRepository(importedItems = mutableListOf(importedBook)))
        catalog.readSnapshotAndHoldIt()

        catalog.documents.removeById(importedBook.id)
        catalog.publishImports(selectedItemId = null, activeReader = null)
        val statesAfterRemoval = catalog.statesAfter { catalog.releaseSnapshots() }

        assertTrue(statesAfterRemoval.isNotEmpty())
        statesAfterRemoval.forEach { state ->
            assertEquals(listOf(remoteBook), state.items)
            assertEquals(setOf(remoteBook.id), state.progressByItemId.keys)
        }
    }

    private inner class CatalogUnderTest(
        private val testScope: TestScope,
        val documents: FakeLocalDocumentRepository,
    ) {
        private val snapshotWorker = HeldDispatcher()
        private val serverBooks = FakeReadableItemRepository(items = emptyList())
        private val published = mutableListOf<AppUiState>()
        private var state = AppUiState()
        private val updateState: AppUiStateUpdater = { reducer ->
            state = reducer(state)
            published += state
        }
        private val coordinator = createCoordinator()

        /** The snapshot has taken its books, the server's among them, and waits on the worker to be built. */
        fun readSnapshotAndHoldIt() {
            serverBooks.emitItems(listOf(remoteBook))
            coordinator.observeCatalog(testScope.backgroundScope, { state }, updateState)
            testScope.runCurrent()
            assertEquals(1, snapshotWorker.heldCount)
            assertTrue(published.isEmpty())
        }

        fun publishImports(selectedItemId: String?, activeReader: FormatType?) {
            coordinator.updateLibraryState(
                currentState = state,
                updateState = updateState,
                selectedSource = SourceType.LOCAL,
                selectedItemId = selectedItemId,
                activeReader = activeReader,
            )
            assertEquals(documents.getImportedItems(), state.items)
        }

        fun releaseSnapshots() {
            while (snapshotWorker.heldCount > 0) {
                snapshotWorker.runHeld()
                testScope.runCurrent()
            }
        }

        fun statesAfter(change: () -> Unit): List<AppUiState> {
            val before = published.size
            change()
            return published.drop(before)
        }

        private fun createCoordinator(): AppCatalogStateCoordinator {
            val dispatcher = StandardTestDispatcher(testScope.testScheduler)
            val appDispatchers = AppDispatchers(io = dispatcher, default = dispatcher)
            val libraryRepository = FakeLibraryRepository(libraries = emptyList())
            val readerSessionStore = FakeReaderSessionStore(
                initialProgress = listOf(remoteBook, importedBook).associate { book ->
                    book.id to ReaderProgressSnapshot(book.id, locatorType = LocatorType.PERCENT, percent = 0.5)
                },
            )
            val assembler = AppLibraryStateAssembler(
                localDocumentRepository = documents,
                remoteDownloadDataSources = emptyList(),
            )
            return AppCatalogStateCoordinator(
                appDispatchers = appDispatchers,
                libraryRepository = libraryRepository,
                readableItemRepository = serverBooks,
                localDocumentRepository = documents,
                libraryStateAssembler = assembler,
                observeAppCatalogSnapshotsUseCase = ObserveAppCatalogSnapshotsUseCase(
                    settingsPreferencesStore = FakeSettingsPreferencesStore(),
                    libraryRepository = libraryRepository,
                    readableItemRepository = serverBooks,
                    remoteCatalogReadiness = FakeRemoteCatalogReadiness(),
                    localDocumentRepository = documents,
                    readerSessionStore = readerSessionStore,
                    libraryStateAssembler = assembler,
                    appDispatchers = AppDispatchers(io = dispatcher, default = snapshotWorker),
                ),
                readerSessionStore = readerSessionStore,
                remoteCoverController = RemoteCoverController(
                    coverDataSources = emptyMap(),
                    coverAccess = emptyMap(),
                    remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
                    visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
                    appDispatchers = appDispatchers,
                    applicationScope = testScope.backgroundScope,
                ),
            )
        }
    }
}

/** Keeps its work until the test runs it. */
private class HeldDispatcher : CoroutineDispatcher() {
    private val held = ArrayDeque<Runnable>()
    val heldCount: Int get() = held.size

    override fun dispatch(context: CoroutineContext, block: Runnable) {
        held.addLast(block)
    }

    fun runHeld() {
        repeat(held.size) { held.removeFirst().run() }
    }
}
