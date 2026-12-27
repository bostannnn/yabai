package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryBookNoteV2Dto
import com.example.unifiedreader.data.grimmory.GrimmoryPersonalRatingResponseDto
import com.example.unifiedreader.data.grimmory.pushDirtyGrimmoryJournalEntries
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KavitaChapterInfoDto
import com.example.unifiedreader.data.kavita.pushDirtyKavitaJournalEntries
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import java.lang.reflect.Proxy
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class JournalUploadSettlementTest {
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var repository: RoomJournalRepository

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        repository = RoomJournalRepository(database.journalDao(), database.remoteCatalogDao(), ioDispatcher = Dispatchers.Unconfined)
    }

    @After
    fun tearDown() = database.close()

    @Test
    fun `grimmory note creation leaves a concurrent review edit dirty`() = runTest {
        val item = book(SourceType.GRIMMORY)
        repository.saveJournalEntry(item, 7, "First")
        val dao = database.journalDao()
        val uploaded = checkNotNull(dao.getJournalEntry(item.id))
        val edited = uploaded.copy(reviewText = "Second")
        val api = Proxy.newProxyInstance(GrimmoryApi::class.java.classLoader, arrayOf(GrimmoryApi::class.java)) { _, method, _ ->
            when (method.name) {
                "updatePersonalRating" -> GrimmoryPersonalRatingResponseDto()
                "getNotebookEntriesExport" -> emptyList<Any>()
                "createBookNoteV2" -> {
                    dao.insertJournalEntry(edited)
                    GrimmoryBookNoteV2Dto(id = 12L)
                }
                else -> error("Unexpected call ${method.name}")
            }
        } as GrimmoryApi

        assertTrue(pushDirtyGrimmoryJournalEntries(api, "test", listOf(item), repository).isEmpty())
        // The edit stays dirty, and it knows the note the upload created, so the next upload updates that note.
        val editedWithNote = edited.copy(remoteReviewNoteId = "12")
        assertEquals(editedWithNote, dao.getJournalEntry(item.id))
        dao.replaceCleanSourceJournalCache(item.sourceType.name, emptyList(), listOf(uploaded.copy(syncState = SyncState.CLEAN.name)))
        assertEquals(editedWithNote, dao.getJournalEntry(item.id))
    }

    @Test
    fun `grimmory review typed while the cleared one is deleted forgets the deleted note`() = runTest {
        val item = book(SourceType.GRIMMORY)
        repository.saveJournalEntry(item, 7, "")
        val dao = database.journalDao()
        val cleared = checkNotNull(dao.getJournalEntry(item.id)).copy(remoteReviewNoteId = "5")
        dao.insertJournalEntry(cleared)
        val edited = cleared.copy(reviewText = "Again")
        val api = Proxy.newProxyInstance(GrimmoryApi::class.java.classLoader, arrayOf(GrimmoryApi::class.java)) { _, method, _ ->
            when (method.name) {
                "updatePersonalRating" -> GrimmoryPersonalRatingResponseDto()
                "deleteBookNoteV2" -> {
                    dao.insertJournalEntry(edited)
                    Unit
                }
                else -> error("Unexpected call ${method.name}")
            }
        } as GrimmoryApi

        assertTrue(pushDirtyGrimmoryJournalEntries(api, "test", listOf(item), repository).isEmpty())
        assertEquals(edited.copy(remoteReviewNoteId = null), dao.getJournalEntry(item.id))
    }

    @Test
    fun `kavita upload only settles the rating it sent`() = runTest {
        val item = book(SourceType.KAVITA)
        repository.saveJournalEntry(item, 7, "")
        val dao = database.journalDao()
        val edited = checkNotNull(dao.getJournalEntry(item.id)).copy(rating = 9)
        val ratings = mutableListOf<Float>()
        val api = Proxy.newProxyInstance(KavitaApi::class.java.classLoader, arrayOf(KavitaApi::class.java)) { _, method, args ->
            when (method.name) {
                "getChapterInfo" -> KavitaChapterInfoDto(seriesId = 77)
                "updateChapterRating" -> {
                    ratings += args[3] as Float
                    if (ratings.size == 1) dao.insertJournalEntry(edited)
                    Unit
                }
                else -> error("Unexpected call ${method.name}")
            }
        } as KavitaApi

        assertTrue(pushDirtyKavitaJournalEntries(api, "test", listOf(item), repository, itemsAreWholeCatalog = true).isEmpty())
        assertEquals(edited, dao.getJournalEntry(item.id))
        assertTrue(pushDirtyKavitaJournalEntries(api, "test", listOf(item), repository, itemsAreWholeCatalog = true).isEmpty())
        assertEquals(listOf(3.5f, 4.5f), ratings)
        assertEquals(edited.copy(syncState = SyncState.CLEAN.name), dao.getJournalEntry(item.id))
    }

    private fun book(source: SourceType) = ReadableItem(
        id = "book", sourceType = source, libraryId = "library", remoteId = "42", title = "Book", format = FormatType.EPUB,
    )
}
