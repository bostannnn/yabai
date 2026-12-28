package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.grimmory.GRIMMORY_UNIFIED_READER_REVIEW_TITLE
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryBookCatalogEntry
import com.example.unifiedreader.data.grimmory.GrimmoryNotebookEntryDto
import com.example.unifiedreader.data.grimmory.GrimmoryReadingSessionDto
import com.example.unifiedreader.data.grimmory.pullGrimmoryJournalCache
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KavitaChapterCatalogEntry
import com.example.unifiedreader.data.kavita.KavitaChapterDetailPlusDto
import com.example.unifiedreader.data.kavita.KavitaUserReviewDto
import com.example.unifiedreader.data.kavita.pullKavitaJournalCache
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import java.lang.reflect.Proxy
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class JournalPullTest {
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var repository: RoomJournalRepository
    private val snapshotReadsInTransaction = mutableListOf<Boolean>()

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().setQueryCallback(
            { sql, _ ->
                if (sql.startsWith("SELECT * FROM item_journal_entries WHERE sourceType") && "syncState" !in sql) {
                    snapshotReadsInTransaction += database.inTransaction()
                }
            },
            { command -> command.run() },
        ).build()
        repository = RoomJournalRepository(database.journalDao(), database.remoteCatalogDao(), ioDispatcher = Dispatchers.Unconfined)
    }

    @After
    fun tearDown() = database.close()

    @Test
    fun `kavita keeps local changes made after reviews loaded`() = runTest {
        checkPull(SourceType.KAVITA) { books, change ->
            val reviews = books.map { KavitaUserReviewDto(chapterId = it.remoteId?.toInt(), body = "Server") }
            val api = Proxy.newProxyInstance(KavitaApi::class.java.classLoader, arrayOf(KavitaApi::class.java)) { _, method, args ->
                when (method.name) {
                    "getCurrentUserId" -> 1
                    "getAllReviews" -> reviews
                    "getChapterDetailPlus" -> {
                        if (args[1] == 1) change()
                        KavitaChapterDetailPlusDto()
                    }
                    else -> error("Unexpected call ${method.name}")
                }
            } as KavitaApi
            pullKavitaJournalCache(api, "test", emptyList(), books.map { KavitaChapterCatalogEntry(it, null) }, repository)
        }
    }

    @Test
    fun `grimmory keeps local changes made after notebook export`() = runTest {
        checkPull(SourceType.GRIMMORY) { books, change ->
            val notes = books.map {
                GrimmoryNotebookEntryDto(
                    bookId = it.remoteId?.toLong(), type = "NOTE", text = GRIMMORY_UNIFIED_READER_REVIEW_TITLE, note = "Server",
                )
            }
            val api = Proxy.newProxyInstance(GrimmoryApi::class.java.classLoader, arrayOf(GrimmoryApi::class.java)) { _, method, args ->
                when (method.name) {
                    "getNotebookEntriesExport" -> notes
                    "getReadingSessionsForBook" -> listOf(
                        GrimmoryReadingSessionDto(
                            id = (args[1] as String).toLong(),
                            startTime = "2026-04-21T09:30:00Z",
                            endTime = "2026-04-21T10:00:00Z",
                        ),
                    )
                    else -> error("Unexpected call ${method.name}")
                }
            } as GrimmoryApi
            val entries = books.map { GrimmoryBookCatalogEntry(it, null, lastReadTime = "2026-04-21T10:00:00Z") }
            pullGrimmoryJournalCache(api, "test", entries, repository) { loaded, total ->
                if (loaded == total) change()
            }
        }
        val dao = database.journalDao()
        for (id in listOf("delete", "unsent")) {
            assertEquals(0, dao.getReadingEventsForItem(id).size)
            assertEquals(0, dao.getReadingSessionsForItem(id).size)
        }
        for (id in listOf("edit", "dirty", "unchanged", "new")) {
            assertEquals(1, dao.getReadingEventsForItem(id).size)
            assertEquals(1, dao.getReadingSessionsForItem(id).size)
        }
    }

    private suspend fun checkPull(
        source: SourceType,
        pull: suspend (List<ReadableItem>, () -> Unit) -> Unit,
    ) {
        val dao = database.journalDao()
        val ids = listOf("edit", "delete", "pending", "unsent", "dirty", "unchanged", "new")
        val books = ids.mapIndexed { index, id ->
            ReadableItem(
                id = id, sourceType = source, libraryId = "library", remoteId = (index + 1).toString(),
                title = id, format = FormatType.EPUB,
            )
        }
        repository.saveJournalEntry(books.first(), 7, "Old")
        val original = checkNotNull(dao.getJournalEntry("edit")).copy(syncState = "CLEAN")
        val pending = original.copy(itemId = "pending", reviewText = "Waiting", remoteReviewNoteId = "12", syncState = "DIRTY")
        dao.insertJournalEntries(
            listOf(
                original, original.copy(itemId = "delete"), pending,
                pending.copy(itemId = "unsent"), original.copy(itemId = "unchanged"),
            ),
        )
        // Even a same-millisecond edit must survive settlement and the older pull.
        val edited = original.copy(reviewText = "Edited", syncState = "DIRTY")
        val missing = edited.copy(itemId = "missing")
        pull(books) {
            dao.insertJournalEntries(listOf(edited, missing, edited.copy(itemId = "dirty")))
            dao.settleJournalEntryIfCurrent(edited, "CLEAN", null)
            dao.settleJournalEntryIfCurrent(missing, "CLEAN", null)
            dao.settleJournalEntryIfCurrent(pending, "CLEAN", pending.remoteReviewNoteId)
            dao.deleteItemJournal("delete")
            dao.deleteItemJournal("unsent")
        }
        assertEquals(edited.copy(syncState = "CLEAN"), dao.getJournalEntry("edit"))
        assertEquals(missing.copy(syncState = "CLEAN"), dao.getJournalEntry("missing"))
        assertEquals(pending.copy(syncState = "CLEAN"), dao.getJournalEntry("pending"))
        assertNull(dao.getJournalEntry("delete"))
        assertNull(dao.getJournalEntry("unsent"))
        assertEquals(edited.copy(itemId = "dirty"), dao.getJournalEntry("dirty"))
        assertEquals("Server", dao.getJournalEntry("unchanged")?.reviewText)
        assertEquals("Server", dao.getJournalEntry("new")?.reviewText)
        assertEquals(listOf(false, true), snapshotReadsInTransaction)
    }
}
