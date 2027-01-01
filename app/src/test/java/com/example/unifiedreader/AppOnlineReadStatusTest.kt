package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryStatusScope
import com.example.unifiedreader.feature.reader.comics.ComicsResumeAnchorPageKey
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.ui.components.AppToastMessage
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppOnlineReadStatusTest {
    private val db = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().build()
    private val reader = FakeReaderSessionStore()
    private val book = sampleItem(id = "1", format = FormatType.EPUB).copy(
        sourceType = SourceType.BOOKORBIT,
    )
    private val held = LibraryReadingStatus.ON_HOLD
    private var journalUpdates = 0
    private val journal = object : JournalRepository by FakeJournalRepository() {
        override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) { journalUpdates++ }
        override suspend fun recordReaderProgress(input: JournalProgressInput) { journalUpdates++ }
    }

    private fun TestScope.controller(writer: ReadingStatusWriter) = AppLibraryReadStatusController(
        ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(reader), journal),
        catalog = RoomRemoteCatalogRepository(db.remoteCatalogDao(), Dispatchers.Unconfined, backgroundScope),
        online = SetReadingStatusUseCase(db, mapOf(SourceType.BOOKORBIT to writer, SourceType.GRIMMORY to writer)),
    )

    @After
    fun close() = db.close()

    @Test
    fun boundedRoomSeedPublishesBothOverridesBeforeEitherObserverRuns() = runTest {
        val other = book.copy(id = "2", remoteId = "2")
        val dao = db.remoteCatalogDao()
        dao.insertOrReplaceItems(listOf(book.toEntity(1), other.toEntity(1)))
        val dropped = LibraryReadingStatus.DROPPED
        db.readingStatusDao().setAside(listOf(book.id), held)
        db.readingStatusDao().setAside(listOf(other.id), dropped)
        val repository = RoomRemoteCatalogRepository(dao, Dispatchers.Unconfined, backgroundScope)
        repository.seedItemsByIds(book.sourceType, listOf(book.id, other.id))
        assertTrue(!repository.isHydratedFlow.value)
        val seed = repository.getCatalog()
        val progress = buildProgressSummaries(seed.items, emptyMap(), emptyMap(), seed.statuses) { 0 }
        assertEquals(held, progress.getValue(book.id).setAside)
        assertEquals(dropped, progress.getValue(other.id).setAside)
    }

    @Test
    fun acceptedStatusWaitsForAMatchOrExpiresOnConflict() = runTest {
        val harness = AppCatalogTestHarness(this, listOf(book))
        // Real Room IO must not let runTest advance the overlay's expiry clock.
        val expiry = TestScope()
        val overlay = AppReadingStatus { expiry.testScheduler.currentTime }
        var state = harness.recomputeCoordinator.initialize(AppUiState(selectedSource = book.sourceType, acceptedReadingStatuses = overlay))
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        harness.coordinator(emptyList()).observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        val accepted = acceptedStatuses(expiry.backgroundScope) { state }
        val controller = controller { _, _ -> assertTrue(state.acceptedReadingStatuses.isEmpty) }
        val dropped = LibraryReadingStatus.DROPPED
        fun shown() = state.acceptedReadingStatuses(book.id) ?: state.displayReadingStatusByItemId[book.id]
        for (settled in listOf(dropped, null, held)) {
            harness.repository.emitStatuses(mapOf(book.id to held))
            runCurrent()
            db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
            coroutineScope {
                val actions = controller.actions(this, null, { _, _ -> error("Unexpected mark") }, accepted) { error(it.text) }
                actions.change(LibraryStatusScope(listOf(book), state.displayProgressByItemId), dropped)
            }
            assertEquals(held, state.displayReadingStatusByItemId[book.id])
            assertEquals(dropped, shown())
            if (settled != dropped) db.readingStatusDao().setAside(listOf(book.id), settled)
            harness.repository.emitStatuses(db.readingStatusDao().current())
            runCurrent()
            if (settled != dropped) {
                assertEquals(dropped, shown())
                expiry.advanceTimeBy(30_000)
                expiry.runCurrent()
            }
            assertTrue(state.acceptedReadingStatuses.isEmpty)
            assertEquals(settled ?: LibraryReadingStatus.NOT_STARTED, shown())
        }
    }

    @Test
    fun olderChangedCatalogArrivingAfterAcceptanceDoesNotFlipTheLabelBack() = runTest {
        val other = book.copy(id = "2", remoteId = "2")
        val harness = AppCatalogTestHarness(this, listOf(book, other))
        harness.repository.emitStatuses(mapOf(book.id to held))
        var state = harness.recomputeCoordinator.initialize(AppUiState(selectedSource = book.sourceType))
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        harness.coordinator(emptyList()).observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        val dropped = LibraryReadingStatus.DROPPED
        val accept = acceptedStatuses(backgroundScope) { state }
        accept(listOf(book.id), dropped)
        fun shown() = state.acceptedReadingStatuses(book.id) ?: state.displayReadingStatusByItemId[book.id]
        assertEquals(dropped, shown())
        val renamed = other.copy(title = "Renamed")
        harness.repository.emitItems(listOf(book, renamed))
        runCurrent()
        assertTrue(renamed in state.items)
        assertEquals(held, state.displayReadingStatusByItemId[book.id])
        assertEquals(dropped, shown())
        harness.repository.emitStatuses(mapOf(book.id to dropped))
        runCurrent()
        assertTrue(state.acceptedReadingStatuses.isEmpty)
        assertEquals(dropped, shown())
    }

    @Test
    fun queuedMarksPublishOnlySuccessfulJournalWritesTogether() = runTest {
        val first = book
        val second = first.copy(id = "2")
        val failing = object : JournalRepository by FakeJournalRepository() {
            override suspend fun recordReaderProgress(input: JournalProgressInput) {
                if (input.item.id == first.id) throw IOException()
            }
        }
        val controller = AppLibraryReadStatusController(ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(reader), failing))
        val batches = mutableListOf<List<String>>()
        coroutineScope {
            val callbacks = ReadStatusCallbacks({ ids, status ->
                assertEquals(LibraryReadingStatus.FINISHED, status)
                batches += ids
            }) { assertTrue(it.isError) }
            controller.setReadStatus(listOf(first, second), true, JournalWriteQueue(this), this, callbacks)
        }
        assertEquals(listOf(listOf(second.id)), batches)
    }

    @Test
    fun successfulOrbitSelectionReportsAllAcknowledgedTitles() = runTest {
        val books = listOf(book, book.copy(id = "2", remoteId = "2"))
        db.remoteCatalogDao().insertOrReplaceItems(books.map { it.toEntity(1) })
        val messages = mutableListOf<AppToastMessage>()
        val controller = controller { items, _ -> check(items.size == 1) }
        val batches = mutableListOf<List<String>>()
        coroutineScope {
            val actions = controller.actions(this, null, { _, _ -> error("Unexpected mark") }, { ids, _ -> batches += ids }) {
                messages += it
            }
            actions.change(LibraryStatusScope(books, emptyMap()), LibraryReadingStatus.DROPPED)
        }
        assertEquals(listOf(books.map { it.id }), batches)
        assertEquals("Changed 2 titles", messages.single().text)
        assertTrue(!messages.single().isError)
    }

    @Test
    fun rejectedResetUsesRoomEvenWhenThePublishedBookIsOrdinary() = runTest {
        val item = book.copy(format = FormatType.CBZ, kind = ReadableItemKind.COMIC)
        val dao = db.remoteCatalogDao()
        dao.insertOrReplaceItems(listOf(item.toEntity(1)))
        val repository = RoomRemoteCatalogRepository(dao, Dispatchers.Unconfined, backgroundScope)
        repository.hydrate()
        // No suspension between publishing ordinary and starting Reset.
        db.readingStatusDao().applyChanges(CatalogStatuses(mapOf(item.id to held)))
        assertTrue(repository.getCatalog().statuses.isEmpty())
        val store = RoomReaderSessionStore(db.readingProgressDao(), db.readerSessionStateDao(), writeScope = this)
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 5))
        store.updateSession(item.id, 20, mapOf(ComicsResumeAnchorPageKey to "5"))
        val position = checkNotNull(store.getSession(item))
        val progress = checkNotNull(store.getProgress(item))
        val requests = mutableListOf<ReadingStatusAction>()
        val writer = ReadingStatusWriter { _, action ->
            requests += action
            throw IOException()
        }
        val controller = AppLibraryReadStatusController(
            ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(store), journal),
            online = SetReadingStatusUseCase(db, mapOf(item.sourceType to writer)),
            catalog = repository,
        )
        coroutineScope {
            controller.setReadStatus(listOf(item), false, JournalWriteQueue(this), this, ReadStatusCallbacks { assertTrue(it.isError) })
        }
        assertEquals(listOf(ReadingStatusAction.RESET), requests)
        assertEquals(position, store.getSession(item))
        assertEquals(progress, store.getProgress(item))
        assertEquals(0, journalUpdates)
    }

    @Test
    fun rolledBackReplacementDoesNotStrandTheNextStatus() = runBlocking {
        val dao = db.remoteCatalogDao()
        dao.insertOrReplaceItems(listOf(book.toEntity(1)))
        val scope = CoroutineScope(Dispatchers.IO)
        try {
            val repository = RoomRemoteCatalogRepository(dao, Dispatchers.IO, scope)
            // Wait for the structural observer itself so its first read cannot mask the rollback.
            withTimeout(5_000) { repository.observeCatalog().first { it.items.isNotEmpty() } }
            try {
                db.runInTransaction(Runnable {
                    dao.replaceSourceCatalog(book.sourceType.name, emptyList(), emptyList())
                    throw IOException("rollback")
                })
            } catch (expected: IOException) {
                assertEquals("rollback", expected.message)
            }
            db.readingStatusDao().setAside(listOf(book.id), held)
            val shown = withTimeout(5_000) { repository.observeCatalog().first { it.statuses[book.id] == held } }
            assertEquals(book.id, shown.items.single().id)
        } finally {
            scope.coroutineContext.job.cancelAndJoin()
        }
    }

    @Test
    fun restoredGrimmoryPositionCannotInheritALaterHold() = runTest {
        val item = book.copy(sourceType = SourceType.GRIMMORY)
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val dispatcher = StandardTestDispatcher(testScheduler)
        db.remoteCatalogDao().insertOrReplaceItems(listOf(item.toEntity(1)))
        val observers = TestScope()
        val repository = RoomRemoteCatalogRepository(db.remoteCatalogDao(), dispatcher, observers.backgroundScope)
        repository.hydrate()
        db.readingStatusDao().setAside(listOf(item.id), held)
        val store = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this, catalog = repository)
        store.hydrate()
        val locator = ReaderLocator(LocatorType.PERCENT, percent = 0.4)
        store.saveProgress(item, locator, syncState = SyncState.DIRTY)
        store.flushPendingWrites()
        assertTrue(repository.getCatalog().statuses.isEmpty())
        observers.backgroundScope.coroutineContext.job.cancel()
        val adapter = ReaderSessionProgressStoreAdapter(store)
        assertEquals(held, adapter.getProgress(item)?.setAsideAtSave)
        val reopened = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this)
        reopened.hydrate()
        assertNull(checkNotNull(reopened.getProgress(item)).setAsideAtSave)
        store.clearItem(item.id)
        db.readingStatusDao().setAside(listOf(item.id), null)
        store.saveProgress(item, locator, syncState = SyncState.DIRTY)
        store.flushPendingWrites()
        assertNull(store.getProgress(item))
    }

    @Test
    fun rejectedResetOrFinishKeepsSetAsidePlaceAndJournal() = runTest {
        val controller = controller { _, _ -> throw IOException() }
        val state = AppUiState(displayReadingStatusByItemId = mapOf(book.id to LibraryReadingStatus.ON_HOLD))
        val accepted = acceptedStatuses(backgroundScope) { state }
        for (source in listOf(SourceType.BOOKORBIT, SourceType.GRIMMORY)) {
            val item = book.copy(sourceType = source)
            db.remoteCatalogDao().insertOrReplaceItems(listOf(item.toEntity(1)))
            db.readingStatusDao().setAside(listOf(item.id), held)
            reader.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
            val saved = reader.getProgress(item)
            for (finish in listOf(false, true)) {
                val messages = mutableListOf<AppToastMessage>()
                coroutineScope {
                    val callbacks = ReadStatusCallbacks(accepted) { messages += it }
                    controller.setReadStatus(listOf(item), finish, JournalWriteQueue(this), this, callbacks)
                }
                assertTrue(state.acceptedReadingStatuses.isEmpty)
                assertEquals(held, state.acceptedReadingStatuses(item.id) ?: state.displayReadingStatusByItemId[item.id])
                assertEquals(saved, reader.getProgress(item))
                assertEquals(0, journalUpdates)
                assertEquals(held, db.readingStatusDao().current()[item.id])
                assertEquals("Couldn't change reading status. Server unavailable.", messages.single().text)
            }
        }
    }

    @Test
    fun leavingDroppedWaitsForAcceptanceBeforeChangingProgress() = runTest {
        val item = book
        val accepted = mutableListOf<ReadingStatusAction>()
        val controller = controller { _, action ->
            assertEquals(0.4, reader.getProgress(item)?.percent)
            accepted += action
        }
        for (finish in listOf(false, true)) {
            db.remoteCatalogDao().insertOrReplaceItems(listOf(item.toEntity(1)))
            db.readingStatusDao().setAside(listOf(item.id), LibraryReadingStatus.DROPPED)
            reader.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
            val messages = mutableListOf<AppToastMessage>()
            coroutineScope {
                controller.setReadStatus(listOf(item), finish, JournalWriteQueue(this), this, ReadStatusCallbacks { messages += it })
            }
            assertNull(db.readingStatusDao().current()[item.id])
            assertEquals(finish, reader.getProgress(item)?.isFinished)
            assertEquals(!finish, reader.getProgress(item)?.isExplicitUnreadReset)
            assertTrue(!messages.single().isError)
        }
        assertEquals(listOf(ReadingStatusAction.RESET, ReadingStatusAction.FINISH), accepted)
        assertEquals(2, journalUpdates)
    }

    @Test
    fun secondOrbitFailureReportsFirstChangeForSeriesAndSelection() = runTest {
        val books = listOf(book, book.copy(id = "2", remoteId = "2"))
        val progress = books.associate { it.id to ItemProgressSummary("", 0.4f, setAside = held) }
        val controller = controller { items, _ ->
            if (items.any { it.id == "2" }) {
                assertEquals(LibraryReadingStatus.DROPPED, db.readingStatusDao().current()[book.id])
                throw IOException()
            }
        }
        for (scope in listOf(LibraryStatusScope.series(books, progress), LibraryStatusScope(books, progress))) {
            db.remoteCatalogDao().insertOrReplaceItems(books.map { it.toEntity(1) })
            val messages = mutableListOf<AppToastMessage>()
            val batches = mutableListOf<List<String>>()
            coroutineScope {
                val actions = controller.actions(this, null, { _, _ -> error("Unexpected mark") }, { ids, _ -> batches += ids }) {
                    messages += it
                }
                actions.change(scope, LibraryReadingStatus.DROPPED)
            }
            assertEquals(listOf(listOf(book.id)), batches)
            assertEquals("Changed 1 title. Server unavailable.", messages.single().text)
            assertEquals(LibraryReadingStatus.DROPPED, db.readingStatusDao().current()[book.id])
        }
    }
}
