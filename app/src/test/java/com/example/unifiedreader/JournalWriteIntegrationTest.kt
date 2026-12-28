package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingSessionInput
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class JournalWriteIntegrationTest {
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var repository: RoomJournalRepository
    private val readsInTransaction = mutableListOf<Boolean>()
    private val book = sampleItem(format = FormatType.PDF, isLocalImport = true)
    private val finish = JournalProgressInput(
        item = book, page = 100, percent = 1.0, pageCount = 100, isFinished = true,
        occurredAtEpochMillis = 300L, visitStartedAtEpochMillis = 100L,
    )

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().setQueryCallback(
            { sql, _ ->
                if (sql.startsWith("SELECT * FROM journal_reading_events WHERE itemId") ||
                    sql.startsWith("SELECT * FROM item_journal_entries WHERE itemId")
                ) {
                    readsInTransaction += database.inTransaction()
                }
            },
            // Inspect the transaction on the thread issuing the query.
            { command -> command.run() },
        ).build()
        repository = RoomJournalRepository(database.journalDao(), database.remoteCatalogDao(), ioDispatcher = Dispatchers.Unconfined)
    }

    @After
    fun tearDown() = database.close()

    @Test
    fun `progress checks for a finish inside the write transaction`() = runTest {
        repository.recordReaderProgress(finish)
        assertEquals(listOf(true), readsInTransaction)
        assertEquals("FINISHED", database.journalDao().getReadingEventsForItem(book.id).single().eventType)
    }

    @Test
    fun `both entry saves read the settled note id inside the write transaction`() = runTest {
        val dao = database.journalDao()
        val ref = JournalItemRef(
            itemId = book.id, sourceType = book.sourceType, libraryId = book.libraryId, itemTitle = book.title,
            coverUrl = book.coverUrl, itemKind = book.kind, format = book.format,
        )
        repository.saveJournalEntry(book, 7, "First")
        val uploaded = checkNotNull(dao.getJournalEntry(book.id))
        dao.settleJournalEntryIfCurrent(uploaded, "CLEAN", "12")
        readsInTransaction.clear()

        repository.saveJournalEntry(ref, 8, "Edited")
        repository.saveJournalEntry(book, 9, "Final")
        assertEquals(listOf(true, true), readsInTransaction)
        val saved = checkNotNull(dao.getJournalEntry(book.id))
        assertEquals("12", saved.remoteReviewNoteId)
        assertEquals("Final", saved.reviewText)
    }

    @Test
    fun `a failed session delete rolls back the entire book journal`() = runTest {
        val dao = database.journalDao()
        repository.recordReaderProgress(finish)
        repository.recordReadingSession(JournalReadingSessionInput(book, 100L, 300L))
        repository.saveJournalEntry(book, 8, "Keep this")
        val sql = database.openHelper.writableDatabase
        sql.execSQL(
            "CREATE TRIGGER fail_delete BEFORE DELETE ON journal_reading_sessions " +
                "BEGIN SELECT RAISE(ABORT, 'session delete failed'); END",
        )

        val result = runSuspendCatching { repository.deleteItemJournal(book.id) }

        assertTrue(result.isFailure)
        assertEquals(1, dao.getReadingEventsForItem(book.id).size)
        assertEquals(1, dao.getReadingSessionsForItem(book.id).size)
        assertEquals("Keep this", dao.getJournalEntry(book.id)?.reviewText)
        sql.execSQL("DROP TRIGGER fail_delete")
        repository.deleteItemJournal(book.id)
        assertTrue(dao.getReadingEventsForItem(book.id).isEmpty())
        assertTrue(dao.getReadingSessionsForItem(book.id).isEmpty())
        assertNull(dao.getJournalEntry(book.id))
    }

    @Test
    fun `an older page neither undoes a finish nor starts a reread`() = runTest {
        val dao = database.journalDao()
        repository.recordReaderProgress(finish)
        val saved = dao.getReadingEventsForItem(book.id).single()
        val page = finish.copy(page = 2, percent = 0.02, isFinished = false, occurredAtEpochMillis = 200L)

        repository.recordReaderProgress(page)
        repository.recordReaderProgress(page.copy(visitStartedAtEpochMillis = null))
        assertEquals(listOf(saved), dao.getReadingEventsForItem(book.id))

        val tied = page.copy(occurredAtEpochMillis = finish.occurredAtEpochMillis)
        repository.recordReaderProgress(tied)
        repository.recordReaderProgress(tied.copy(visitStartedAtEpochMillis = null))
        assertEquals(listOf(saved), dao.getReadingEventsForItem(book.id))

        repository.recordReaderProgress(page.copy(occurredAtEpochMillis = 400L))
        assertEquals("STARTED", dao.getReadingEventsForItem(book.id).single().eventType)
    }
}
