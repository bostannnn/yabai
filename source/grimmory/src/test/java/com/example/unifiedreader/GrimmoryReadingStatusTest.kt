package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryBookCatalogEntry
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import java.io.IOException
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class GrimmoryReadingStatusTest {
    private val db = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().build()
    private val book = grimmoryItem("42").copy(setAside = LibraryReadingStatus.DROPPED)
    private val reader = ProgressSyncTestReaderSessionStore()
    private val writes = mutableListOf<Pair<List<Long>, String>>()
    private var reject = false
    private var remote: String? = "ABANDONED"
    private val api = object : GrimmoryApi by RecordingGrimmoryApi() {
        override suspend fun getBookEntry(accessToken: String, bookId: String) =
            GrimmoryBookCatalogEntry(book, null, readStatus = remote)

        override suspend fun updateBookStatus(accessToken: String, bookIds: List<Long>, status: String) {
            writes += bookIds to status
            if (reject) throw IOException()
            remote = status
        }
    }

    @After
    fun close() = db.close()

    @Test
    fun syncAndRefreshClearMissingStatusAndWriteOnlyStatusChanges() = runBlocking {
        val library = grimmoryLibrary("books")
        val writer = RecordingRemoteCatalogWriter(StoredRemoteCatalog(listOf(library.toEntity()), listOf(book.toEntity(1))))
        val request = GrimmoryCatalogSyncRequest("Books", book.sourceType.profile.serverUrlExample, username = "", accessToken = "")
        fun service(status: String?, held: LibraryReadingStatus?) = GrimmoryCatalogSyncService(
            GrimmoryApiFactory {
                FakeGrimmoryApi(listOf(library), listOf(GrimmoryBookCatalogEntry(book.copy(setAside = held), null, readStatus = status)))
            },
            writer,
        )

        // Both an omitted field and JSON null decode to null. Each call starts from the same dropped book.
        service(null, null).sync(request)
        assertEquals(mapOf(book.id to null), writer.deltas.single().statuses.updates)
        service(null, null).refresh(request)
        assertEquals(2, writer.deltas.size)
        assertEquals(mapOf(book.id to null), writer.deltas.last().statuses.updates)
        service("READING", null).sync(request)
        assertEquals(mapOf(book.id to null), writer.deltas.last().statuses.updates)
        service("PAUSED", LibraryReadingStatus.ON_HOLD).refresh(request)
        assertEquals(4, writer.deltas.size)
        assertEquals(mapOf(book.id to LibraryReadingStatus.ON_HOLD), writer.deltas.last().statuses.updates)
        assertTrue(writer.deltas.all { it.upsertItems.isEmpty() })
    }

    @Test
    fun detailPauseCannotEraseCleanSavedPosition() = runBlocking {
        val active = book.copy(setAside = null)
        reader.saveProgress(active, ReaderLocator(LocatorType.PERCENT, percent = 0.4))
        val saved = reader.getProgress(active)
        val card = GrimmoryBookCatalogEntry(active, null, isExplicitUnreadReset = true, personalRating = 8)
        val detail = active.copy(setAside = LibraryReadingStatus.ON_HOLD, bookMetadata = BookMetadata(genres = listOf("Fiction")))
        val server = FakeGrimmoryApi(
            listOf(grimmoryLibrary("books")), listOf(card),
            mapOf("42" to GrimmoryBookCatalogEntry(detail, null, readStatus = "PAUSED")),
        )
        val writer = RecordingRemoteCatalogWriter()
        val service = GrimmoryCatalogSyncService(GrimmoryApiFactory { server }, writer, reader)
        service.sync(GrimmoryCatalogSyncRequest("Books", book.sourceType.profile.serverUrlExample, username = "", accessToken = ""))
        assertEquals(detail.setAside, writer.items.single().toDomainOrNull()?.setAside)
        assertEquals(saved, reader.getProgress(active))
    }

    @Test
    fun laterServerHoldCannotBeResumedByAnEarlierActiveSave() = runBlocking {
        val active = book.copy(setAside = null)
        db.remoteCatalogDao().insertOrReplaceItems(listOf(active.toEntity(1)))
        val locator = ReaderLocator(LocatorType.PERCENT, percent = 0.4)
        for (atSave in listOf(active, book)) {
            reader.saveProgress(atSave, locator, syncState = SyncState.DIRTY)
            remote = "PAUSED"
            // The catalogue supplied to the upload may already show the new hold.
            val refreshed = active.copy(setAside = LibraryReadingStatus.ON_HOLD)
            val result = pushDirtyGrimmoryProgress(
                api, GrimmorySyncTokens("", null, null), listOf(refreshed), reader, db.readingStatusDao(),
            )
            assertTrue(result.value.isEmpty())
            assertTrue(writes.isEmpty())
            assertEquals(refreshed.setAside, db.remoteCatalogDao().getLibraryItemById(book.id)?.toDomainOrNull()?.setAside)
            assertEquals(SyncState.CLEAN, reader.getProgress(book)?.syncState)
        }
    }

    @Test
    fun missingServerStatusCannotConfirmResume() = runBlocking {
        remote = null
        db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
        reader.saveProgress(book, ReaderLocator(LocatorType.PERCENT, percent = 0.3), syncState = SyncState.DIRTY)
        pushDirtyGrimmoryProgress(api, GrimmorySyncTokens("", null, null), listOf(book), reader, db.readingStatusDao())
        assertTrue(writes.isEmpty())
        assertEquals(book.setAside, db.remoteCatalogDao().getLibraryItemById(book.id)?.toDomainOrNull()?.setAside)
    }

    @Test
    fun eachSeriesActionUsesOneBatch() = runBlocking {
        val session = GrimmoryStoredSession("Books", book.sourceType.profile.serverUrlExample,
            username = "", accessToken = "test", refreshToken = "")
        val writer = GrimmoryReadingStatusWriter(GrimmoryApiFactory { api }, ProgressSyncTestGrimmoryCredentialStore(session))
        for (action in ReadingStatusAction.entries) writer.write(listOf(book, grimmoryItem("7")), action)
        assertEquals(listOf("PAUSED", "ABANDONED", "READING", "UNREAD", "READ"), writes.map { it.second })
        assertTrue(writes.all { it.first == listOf(42L, 7L) })
    }

    @Test
    fun failedResumeKeepsThePlaceAndRetriesOnlyOnTheNextSave() = runBlocking {
        db.remoteCatalogDao().insertOrReplaceItems(listOf(book.toEntity(1)))
        fun status() = db.remoteCatalogDao().getLibraryItemById(book.id)?.toDomainOrNull()?.setAside
        suspend fun push() {
            val result = pushDirtyGrimmoryProgress(
                api, GrimmorySyncTokens("test", null, null), listOf(book), reader, db.readingStatusDao(),
            )
            assertTrue(result.value.isEmpty())
        }
        suspend fun save(percent: Double) {
            reader.saveProgress(book, ReaderLocator(LocatorType.PERCENT, percent = percent), syncState = SyncState.DIRTY)
            push()
            assertEquals(percent, reader.getProgress(book)?.percent)
            assertEquals(SyncState.CLEAN, reader.getProgress(book)?.syncState)
        }
        reject = true
        save(0.3)
        assertEquals(book.setAside, status())
        reject = false
        push()
        assertEquals(1, writes.size)
        save(0.4)
        assertNull(status())
        save(0.5)
        assertEquals(listOf("READING", "READING"), writes.map { it.second })
        remote = "WONT_READ"
        save(0.6)
        assertEquals(2, writes.size)
    }
}
