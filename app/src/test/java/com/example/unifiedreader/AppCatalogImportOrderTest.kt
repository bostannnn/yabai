package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.settings.ThemeMode
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Runnable
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.plus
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

    @Test
    fun lateCatalogAfterSyncKeepsTheNewStatusAndRefreshedProgressWhileProjectionIsPending() = runTest {
        val book = remoteBook.copy(sourceType = SourceType.BOOKORBIT)
        val held = LibraryReadingStatus.ON_HOLD
        val reader = FakeReaderSessionStore()
        reader.saveProgress(book, ReaderLocator(LocatorType.PERCENT, percent = 0.25))
        val harness = AppCatalogTestHarness(this, listOf(book), withRemoteCovers = false)
        harness.repository.emitStatuses(mapOf(book.id to held))
        val documents = FakeLocalDocumentRepository()
        val catalog = harness.coordinator(emptyList(), documents, reader)
        val assembler = AppLibraryStateAssembler(documents, emptyList())
        val refresh = AppLibraryProgressRefreshCoordinator(assembler, reader, harness.dispatchers)
        val initial = AppUiState(
            items = listOf(book), selectedSource = book.sourceType,
            progressByItemId = assembler.buildProgressSummaries(listOf(book), reader.progressByItemIdFlow.value, emptyMap()),
        )
        var published = harness.recomputeCoordinator.initialize(initial)
        var latest = published
        val projection = HeldDispatcher()
        val reduce = harness.recomputingUpdater(backgroundScope + projection, { published }) { published = it }
        val update: AppUiStateUpdater = { transform -> reduce { transform(it).also { next -> latest = next } } }
        val syncing = published.connection(book.sourceType).copy(isConnecting = true)
        val states = MutableStateFlow(published.withConnection(book.sourceType, syncing))
        backgroundScope.launch {
            refreshAfterSyncs(states) { refresh.refresh(backgroundScope, { published }, update) {} }
        }
        val delivery = HeldDispatcher()
        catalog.observeCatalog(backgroundScope + delivery, { published }, update)
        while (delivery.heldCount > 0) delivery.runHeld()
        runCurrent() // Sample P0 on Default. The return to the collector is still queued.
        assertTrue(delivery.heldCount > 0)
        assertEquals(0.25f, latest.progressByItemId.getValue(book.id).fraction)

        reader.saveProgress(book, ReaderLocator(LocatorType.PERCENT, percent = 0.75))
        states.value = published
        runCurrent()
        assertEquals(0.75f, latest.progressByItemId.getValue(book.id).fraction)
        assertTrue(projection.heldCount > 0)

        delivery.runHeld()
        assertEquals(0.75f, latest.progressByItemId.getValue(book.id).fraction)
        runCurrent() // Allow a stale sample to be renewed on the snapshot worker.
        delivery.runHeld()
        assertEquals(book, latest.items.single())
        val summary = latest.progressByItemId.getValue(book.id)
        assertEquals(held, summary.setAside)
        assertEquals(0.75f, summary.fraction)
    }

    @Test
    fun queuedStatusCannotUndoANewerValueWhileAProjectionIsWaiting() = runTest {
        val book = remoteBook.copy(sourceType = SourceType.BOOKORBIT)
        val harness = AppCatalogTestHarness(this, listOf(book))
        val delivery = HeldDispatcher()
        val updates = mutableListOf<LibraryReadingStatus?>()
        var state = AppUiState()
        harness.repository.emitStatuses(mapOf(book.id to LibraryReadingStatus.ON_HOLD))
        harness.coordinator(emptyList()).observeCatalog(backgroundScope + delivery, { state }) {
            state = it(state)
            updates += state.progressByItemId[book.id]?.setAside
        }
        while (delivery.heldCount > 0) delivery.runHeld()
        runCurrent()
        assertTrue(delivery.heldCount > 0)
        harness.repository.emitStatuses(mapOf(book.id to LibraryReadingStatus.DROPPED))
        while (delivery.heldCount > 0) {
            delivery.runHeld()
            runCurrent()
        }
        assertTrue(updates.isNotEmpty())
        assertTrue(updates.all { it == LibraryReadingStatus.DROPPED })
    }

    @Test
    fun lateProgressRefreshCannotUndoANewerCatalogSnapshot() = runTest {
        val reader = FakeReaderSessionStore()
        reader.saveProgress(remoteBook, ReaderLocator(LocatorType.PERCENT, percent = 0.25))
        val harness = AppCatalogTestHarness(this, listOf(remoteBook), withRemoteCovers = false)
        val documents = FakeLocalDocumentRepository()
        val assembler = AppLibraryStateAssembler(documents, emptyList())
        val refresh = AppLibraryProgressRefreshCoordinator(assembler, reader, harness.dispatchers)
        var state = AppUiState()
        val update: AppUiStateUpdater = { state = it(state) }
        harness.coordinator(emptyList(), documents, reader).observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        assertEquals(0.25f, state.progressByItemId.getValue(remoteBook.id).fraction)
        val delivery = HeldDispatcher()
        var publications = 0
        refresh.refresh(backgroundScope + delivery, { state }, { transform ->
            publications++
            update(transform)
        }) {}
        delivery.runHeld()
        runCurrent() // Hold the return from the worker after sampling P0.
        assertEquals(1, delivery.heldCount)

        reader.saveProgress(remoteBook, ReaderLocator(LocatorType.PERCENT, percent = 0.75))
        harness.settings.setThemeMode(ThemeMode.Paper)
        runCurrent()
        assertEquals(0.75f, state.progressByItemId.getValue(remoteBook.id).fraction)
        delivery.runHeld()
        assertEquals(0.75f, state.progressByItemId.getValue(remoteBook.id).fraction)
        assertEquals(0, publications)

        runCurrent()
        assertEquals(1, delivery.heldCount)
        delivery.runHeld()
        assertEquals(1, publications)
        assertEquals(0.75f, state.progressByItemId.getValue(remoteBook.id).fraction)
    }

    @Test
    fun sessionChangesCanInvalidateBothAttemptsWithoutStartingAThird() = runTest {
        val reader = FakeReaderSessionStore()
        reader.saveProgress(remoteBook, ReaderLocator(LocatorType.PAGE, page = 2), pageCount = 10)
        val harness = AppCatalogTestHarness(this, listOf(remoteBook), withRemoteCovers = false)
        val assembler = AppLibraryStateAssembler(FakeLocalDocumentRepository(), emptyList())
        val refresh = AppLibraryProgressRefreshCoordinator(assembler, reader, harness.dispatchers)
        val delivery = HeldDispatcher()
        val state = AppUiState(items = listOf(remoteBook))
        refresh.refresh(backgroundScope + delivery, { state }, { error("Stale session published") }) {}
        delivery.runHeld()
        for (pageCount in listOf(20, 30)) {
            runCurrent()
            assertEquals(1, delivery.heldCount)
            reader.updateSession(remoteBook, pageCount = pageCount)
            delivery.runHeld()
        }
        runCurrent()
        assertEquals(0, delivery.heldCount)
    }

    @Test
    fun lateMetadataUsesCurrentSessionAndCannotRestoreClearedProgress() = runTest {
        val reader = FakeReaderSessionStore()
        reader.saveProgress(remoteBook, ReaderLocator(LocatorType.PAGE, page = 2), pageCount = 10)
        val harness = AppCatalogTestHarness(this, listOf(remoteBook), withRemoteCovers = false)
        val delivery = HeldDispatcher()
        var state = AppUiState()
        harness.coordinator(emptyList(), reader = reader).observeCatalog(backgroundScope + delivery, { state }) { state = it(state) }
        fun sampleAndHold() {
            while (delivery.heldCount > 0) delivery.runHeld()
            runCurrent()
            assertTrue(delivery.heldCount > 0)
        }
        fun deliver() {
            while (delivery.heldCount > 0) {
                delivery.runHeld()
                runCurrent()
            }
        }
        sampleAndHold()
        deliver()
        assertEquals(10, state.progressByItemId.getValue(remoteBook.id).pageCount)
        harness.settings.setThemeMode(ThemeMode.Paper)
        sampleAndHold()
        reader.updateSession(remoteBook, pageCount = 20)
        deliver()
        assertEquals(ThemeMode.Paper, state.themeMode)
        assertEquals(20, state.progressByItemId.getValue(remoteBook.id).pageCount)
        harness.settings.setThemeMode(ThemeMode.FollowDevice)
        sampleAndHold()
        reader.clearProgress(remoteBook.id)
        deliver()
        assertEquals(ThemeMode.FollowDevice, state.themeMode)
        assertTrue(state.progressByItemId.isEmpty())
    }

    private inner class CatalogUnderTest(
        private val testScope: TestScope,
        val documents: FakeLocalDocumentRepository,
    ) {
        private val snapshotWorker = HeldDispatcher()
        private val harness = AppCatalogTestHarness(testScope, items = emptyList(), withRemoteCovers = false)
        private val published = mutableListOf<AppUiState>()
        private var state = AppUiState()
        private val updateState: AppUiStateUpdater = { reducer ->
            state = reducer(state)
            published += state
        }
        private val coordinator = createCoordinator()

        /** The snapshot has taken its books, the server's among them, and waits on the worker to be built. */
        fun readSnapshotAndHoldIt() {
            harness.repository.emitItems(listOf(remoteBook))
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
            val readerSessionStore = FakeReaderSessionStore(
                initialProgress = listOf(remoteBook, importedBook).associate { book ->
                    book.id to ReaderProgressSnapshot(book.id, locatorType = LocatorType.PERCENT, percent = 0.5)
                },
            )
            return harness.coordinator(
                downloads = emptyList(),
                documents = documents,
                reader = readerSessionStore,
                snapshotDispatchers = harness.dispatchers.copy(default = snapshotWorker),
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
