package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryStatusScope
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.ui.components.AppToastMessage
import java.io.IOException
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AppOnlineReadStatusTest {
    private val db = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().build()
    private val reader = FakeReaderSessionStore()
    private val book = sampleItem(id = "1", format = FormatType.EPUB).copy(
        sourceType = SourceType.BOOKORBIT, setAside = LibraryReadingStatus.ON_HOLD,
    )
    private var journalUpdates = 0
    private val journal = object : JournalRepository by FakeJournalRepository() {
        override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) { journalUpdates++ }
        override suspend fun recordReaderProgress(input: JournalProgressInput) { journalUpdates++ }
    }

    private fun controller(writer: ReadingStatusWriter) = AppLibraryReadStatusController(
        ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(reader), journal),
        online = SetReadingStatusUseCase(db, mapOf(SourceType.BOOKORBIT to writer, SourceType.GRIMMORY to writer)),
    )

    @After
    fun close() = db.close()

    @Test
    fun successfulOrbitSelectionReportsAllAcknowledgedTitles() = runTest {
        val books = listOf(book, book.copy(id = "2", remoteId = "2"))
        db.remoteCatalogDao().insertOrReplaceItems(books.map { it.toEntity(1) })
        val messages = mutableListOf<AppToastMessage>()
        val controller = controller { items, _ -> check(items.size == 1) }
        coroutineScope {
            val actions = controller.actions(this, null, { _, _ -> error("Unexpected mark") }) { messages += it }
            actions.change(LibraryStatusScope(books, emptyMap()), LibraryReadingStatus.DROPPED)
        }
        assertEquals("Changed 2 titles", messages.single().text)
        assertTrue(!messages.single().isError)
    }

    @Test
    fun restoredGrimmoryPositionCannotInheritALaterHold() = runTest {
        val item = book.copy(sourceType = SourceType.GRIMMORY)
        val progress = FakeReadingProgressDaoForStore()
        val sessions = RecordingReaderSessionStateDao()
        val dispatcher = StandardTestDispatcher(testScheduler)
        val store = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this)
        store.hydrate()
        store.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4), syncState = SyncState.DIRTY)
        val adapter = ReaderSessionProgressStoreAdapter(store)
        assertEquals(item.setAside, adapter.getProgress(item.copy(setAside = null))?.setAsideAtSave)
        store.flushPendingWrites()
        val reopened = RoomReaderSessionStore(progress, sessions, dispatcher, writeScope = this)
        reopened.hydrate()
        assertNull(checkNotNull(reopened.getProgress(item)).setAsideAtSave)
    }

    @Test
    fun rejectedResetOrFinishKeepsSetAsidePlaceAndJournal() = runTest {
        val controller = controller { _, _ -> throw IOException() }
        for (source in listOf(SourceType.BOOKORBIT, SourceType.GRIMMORY)) {
            val item = book.copy(sourceType = source)
            db.remoteCatalogDao().insertOrReplaceItems(listOf(item.toEntity(1)))
            reader.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
            val saved = reader.getProgress(item)
            for (finish in listOf(false, true)) {
                val messages = mutableListOf<AppToastMessage>()
                coroutineScope {
                    controller.setReadStatus(listOf(item), finish, JournalWriteQueue(this), this) { messages += it }
                }
                assertEquals(saved, reader.getProgress(item))
                assertEquals(0, journalUpdates)
                assertEquals(item.setAside, db.remoteCatalogDao().getLibraryItemById(item.id)?.toDomainOrNull()?.setAside)
                assertEquals("Couldn't change reading status. Server unavailable.", messages.single().text)
            }
        }
    }

    @Test
    fun leavingDroppedWaitsForAcceptanceBeforeChangingProgress() = runTest {
        val item = book.copy(setAside = LibraryReadingStatus.DROPPED)
        val accepted = mutableListOf<ReadingStatusAction>()
        val controller = controller { _, action ->
            assertEquals(0.4, reader.getProgress(item)?.percent)
            accepted += action
        }
        for (finish in listOf(false, true)) {
            db.remoteCatalogDao().insertOrReplaceItems(listOf(item.toEntity(1)))
            reader.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
            val messages = mutableListOf<AppToastMessage>()
            coroutineScope {
                controller.setReadStatus(listOf(item), finish, JournalWriteQueue(this), this) { messages += it }
            }
            assertNull(db.remoteCatalogDao().getLibraryItemById(item.id)?.toDomainOrNull()?.setAside)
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
        val progress = books.associate { it.id to ItemProgressSummary("", 0.4f, setAside = it.setAside) }
        val controller = controller { items, _ ->
            if (items.any { it.id == "2" }) {
                val first = db.remoteCatalogDao().getLibraryItemById(book.id)?.toDomainOrNull()
                assertEquals(LibraryReadingStatus.DROPPED, first?.setAside)
                throw IOException()
            }
        }
        for (scope in listOf(LibraryStatusScope.series(books, progress), LibraryStatusScope(books, progress))) {
            db.remoteCatalogDao().insertOrReplaceItems(books.map { it.toEntity(1) })
            val messages = mutableListOf<AppToastMessage>()
            coroutineScope {
                val actions = controller.actions(this, null, { _, _ -> error("Unexpected mark") }) { messages += it }
                actions.change(scope, LibraryReadingStatus.DROPPED)
            }
            assertEquals("Changed 1 title. Server unavailable.", messages.single().text)
            assertEquals(LibraryReadingStatus.DROPPED, db.remoteCatalogDao().getLibraryItemById(book.id)?.toDomainOrNull()?.setAside)
        }
    }
}
