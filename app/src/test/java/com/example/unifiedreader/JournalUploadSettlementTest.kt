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
    fun `missing books keep Room edits failed without server calls until return`() = runTest {
        val grimmory = book(SourceType.GRIMMORY).copy(id = "grimmory:item:42")
        val kavita = book(SourceType.KAVITA).copy(id = "kavita:item:42")
        repository.saveJournalEntry(grimmory, null, "Waiting review")
        repository.saveJournalEntry(kavita, 7, "")
        val dao = database.journalDao()
        val calls = mutableListOf<String>()
        fun offline(type: Class<*>) = Proxy.newProxyInstance(type.classLoader, arrayOf(type)) { _, method, _ ->
            calls.add(method.name)
            error("Unexpected upload")
        }
        val books = offline(GrimmoryApi::class.java) as GrimmoryApi
        val chapters = offline(KavitaApi::class.java) as KavitaApi
        val items = listOf(grimmory, kavita)
        val edits = items.map { checkNotNull(dao.getJournalEntry(it.id)).copy(syncState = SyncState.FAILED.name) }

        repeat(2) {
            items.forEach { dao.replaceCleanSourceJournalCache(it.sourceType.name, emptyList(), emptyList()) }
            assertTrue(pushDirtyGrimmoryJournalEntries(books, "", emptyList(), repository, itemsAreWholeCatalog = true).isEmpty())
            assertTrue(pushDirtyKavitaJournalEntries(chapters, "", emptyList(), repository, itemsAreWholeCatalog = true).isEmpty())
            assertEquals(edits, items.map { dao.getJournalEntry(it.id) })
            items.forEach { item ->
                assertEquals(item.id, repository.getDirtyJournalEntriesForSource(item.sourceType).single().itemId)
            }
        }
        assertTrue(calls.isEmpty())
        uploadReturnedBooks(grimmory, kavita)
        assertEquals(edits[0].copy(syncState = SyncState.CLEAN.name, remoteReviewNoteId = "12"), dao.getJournalEntry(grimmory.id))
        assertEquals(edits[1].copy(syncState = SyncState.CLEAN.name), dao.getJournalEntry(kavita.id))
    }

    private suspend fun uploadReturnedBooks(grimmory: ReadableItem, kavita: ReadableItem) {
        val reopened = RoomJournalRepository(database.journalDao(), database.remoteCatalogDao(), ioDispatcher = Dispatchers.Unconfined)
        val reviews = mutableListOf<String>()
        val ratings = mutableListOf<Float>()
        val books = Proxy.newProxyInstance(GrimmoryApi::class.java.classLoader, arrayOf(GrimmoryApi::class.java)) { _, method, args ->
            when (method.name) {
                "resetPersonalRating" -> null
                "getNotebookEntriesExport" -> emptyList<Any>()
                "createBookNoteV2" -> {
                    reviews += args[3] as String
                    GrimmoryBookNoteV2Dto(id = 12L)
                }
                else -> error("Unexpected call ${method.name}")
            }
        } as GrimmoryApi
        val chapters = Proxy.newProxyInstance(KavitaApi::class.java.classLoader, arrayOf(KavitaApi::class.java)) { _, method, args ->
            when (method.name) {
                "getChapterInfo" -> KavitaChapterInfoDto(seriesId = 77)
                "updateChapterRating" -> {
                    ratings += args[3] as Float
                    Unit
                }
                else -> error("Unexpected call ${method.name}")
            }
        } as KavitaApi
        assertTrue(pushDirtyGrimmoryJournalEntries(books, "", listOf(grimmory), reopened, itemsAreWholeCatalog = true).isEmpty())
        assertTrue(pushDirtyKavitaJournalEntries(chapters, "", listOf(kavita), reopened, itemsAreWholeCatalog = true).isEmpty())
        assertEquals(listOf("Waiting review"), reviews)
        assertEquals(listOf(3.5f), ratings)
    }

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
