package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryBookCatalogEntry
import com.example.unifiedreader.data.grimmory.GrimmoryProgressUpdate
import com.example.unifiedreader.feature.reader.comics.ComicsResumeAnchorPageKey
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalWriteQueue
import java.lang.reflect.Proxy
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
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
class AppReadStatusOrderingTest {
    private val db = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().build()
    private val book = sampleItem(id = "42", format = FormatType.CBZ).copy(
        sourceType = SourceType.GRIMMORY, kind = ReadableItemKind.COMIC,
    )
    private val locator = ReaderLocator(LocatorType.PERCENT, percent = 0.4)

    @After
    fun close() = db.close()

    @Test
    fun resetWinsWhenItsLookupResultIsReadyBeforeFinish() = runTest {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val catalog = RoomRemoteCatalogRepository(db.remoteCatalogDao(), dispatcher, backgroundScope)
        val first = CompletableDeferred<Unit>()
        val second = CompletableDeferred<Unit>()
        var lookups = 0
        val lookup = object : ReadableItemLookup by catalog {
            override suspend fun statusesFor(items: List<ReadableItem>): Map<String, LibraryReadingStatus> {
                if (items.single().id == book.id) {
                    if (++lookups == 1) first.await() else second.await()
                }
                return emptyMap()
            }
        }
        val events = mutableListOf<String>()
        val journal = object : JournalRepository by FakeJournalRepository() {
            override suspend fun recordReaderProgress(input: JournalProgressInput) {
                if (input.item.id == book.id) events += "finish"
            }

            override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) {
                events += "reset"
            }
        }
        val store = RoomReaderSessionStore(db.readingProgressDao(), db.readerSessionStateDao(), dispatcher, writeScope = this)
        store.saveProgress(book, locator)
        store.updateSession(book.id, 20, mapOf(ComicsResumeAnchorPageKey to "5"))
        val controller = AppLibraryReadStatusController(
            ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(store), journal), catalog = lookup,
        )
        val writes = JournalWriteQueue(this)
        val callbacks = ReadStatusCallbacks { assertTrue(!it.isError) }
        val other = book.copy(id = "43", remoteId = "43")
        controller.setReadStatus(listOf(book), true, writes, this, callbacks)
        controller.setReadStatus(listOf(book), false, writes, this, callbacks)
        controller.setReadStatus(listOf(other), true, writes, this, callbacks)
        second.complete(Unit)
        runCurrent()
        assertTrue(checkNotNull(store.getProgress(other)).isFinished)
        val startedBeforeRelease = lookups
        first.complete(Unit)
        runCurrent()

        val progress = checkNotNull(store.getProgress(book))
        assertTrue(progress.isExplicitUnreadReset && !progress.isFinished)
        assertEquals(0.0, progress.percent)
        assertNull(store.getSession(book)?.preferences?.get(ComicsResumeAnchorPageKey))
        assertEquals(listOf("finish", "reset"), events)
        assertEquals(1, startedBeforeRelease)
        assertEquals(2, lookups)
        assertEquals(listOf("reset"), upload(store, "READING"))
        assertNull(store.getProgress(book))
    }

    @Test
    fun resetRechecksRoomAfterTheServerConfirmsFinish() = runTest {
        db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
        db.readingStatusDao().applyChanges(CatalogStatuses(mapOf(book.id to LibraryReadingStatus.DROPPED)))
        val catalog = RoomRemoteCatalogRepository(db.remoteCatalogDao(), StandardTestDispatcher(testScheduler), backgroundScope)
        val store = FakeReaderSessionStore()
        store.saveProgress(book, locator)
        val confirm = CompletableDeferred<Unit>()
        val requests = mutableListOf<ReadingStatusAction>()
        val writer = ReadingStatusWriter { _, action ->
            requests += action
            confirm.await()
        }
        val controller = AppLibraryReadStatusController(
            ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(store)),
            online = SetReadingStatusUseCase(db, mapOf(book.sourceType to writer)),
            catalog = catalog,
        )
        coroutineScope {
            val writes = JournalWriteQueue(this)
            val callbacks = ReadStatusCallbacks { assertTrue(!it.isError) }
            controller.setReadStatus(listOf(book), true, writes, this, callbacks)
            controller.setReadStatus(listOf(book), false, writes, this, callbacks)
            runCurrent()
            assertEquals(listOf(ReadingStatusAction.FINISH), requests)
            assertEquals(locator.percent, store.getProgress(book)?.percent)
            confirm.complete(Unit)
        }
        assertEquals(listOf(ReadingStatusAction.FINISH), requests)
        assertTrue(checkNotNull(store.getProgress(book)).isExplicitUnreadReset)
    }

    @Test
    fun holdAfterCloseCannotBeResumedByDelayedSave() = runTest {
        val dispatcher = StandardTestDispatcher(testScheduler)
        db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
        val catalog = RoomRemoteCatalogRepository(db.remoteCatalogDao(), dispatcher, backgroundScope)
        val store = RoomReaderSessionStore(
            db.readingProgressDao(), db.readerSessionStateDao(), dispatcher, writeScope = this, catalog = catalog,
        )
        store.saveProgress(book, locator, syncState = SyncState.DIRTY)
        // Commit and publish the hold before the queued save gets a turn.
        db.readingStatusDao().applyChanges(CatalogStatuses(mapOf(book.id to LibraryReadingStatus.ON_HOLD)))
        catalog.hydrate()
        assertEquals(LibraryReadingStatus.ON_HOLD, catalog.getCatalog().statuses[book.id])
        runCurrent()
        assertNull(checkNotNull(store.getProgress(book)).setAsideAtSave)
        assertEquals(listOf("position 0.4"), upload(store, "PAUSED"))
        assertEquals(SyncState.CLEAN, store.getProgress(book)?.syncState)
        assertEquals(LibraryReadingStatus.ON_HOLD, db.readingStatusDao().current()[book.id])
    }

    private suspend fun TestScope.upload(store: ReaderSessionStore, status: String): List<String> {
        val calls = mutableListOf<String>()
        val api = Proxy.newProxyInstance(GrimmoryApi::class.java.classLoader, arrayOf(GrimmoryApi::class.java)) { _, method, args ->
            when (method.name) {
                "getBookEntry" -> return@newProxyInstance GrimmoryBookCatalogEntry(book, null, readStatus = status)
                "resetBookProgress" -> calls += "reset"
                "updateProgress" -> calls += "position ${(args[1] as GrimmoryProgressUpdate).percent}"
                "updateBookStatus" -> calls += args[2] as String
                else -> error("Unexpected API call: ${method.name}")
            }
            Unit
        } as GrimmoryApi
        val reader = object : ReaderSessionStore by store {
            override suspend fun flushPendingWrites(): Unit = error("Upload must not wait for unrelated writes")
        }
        val sync = GrimmoryProgressSyncService(
            GrimmoryApiFactory { api }, RemoteSourceTestFixture(this).grimmoryCredentials, reader, statuses = db.readingStatusDao(),
        )
        assertTrue(sync.pushPendingProgress(listOf(book)).isEmpty())
        return calls
    }
}
