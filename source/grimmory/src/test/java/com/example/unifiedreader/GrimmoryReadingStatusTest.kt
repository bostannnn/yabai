package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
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
    private var remote = "ABANDONED"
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
    fun eachSeriesActionUsesOneBatch() = runBlocking {
        val session = GrimmoryStoredSession("Books", book.sourceType.profile.serverUrlExample,
            username = "", accessToken = "test", refreshToken = "")
        val writer = GrimmoryReadingStatusWriter(GrimmoryApiFactory { api }, ProgressSyncTestGrimmoryCredentialStore(session))
        for (action in ReadingStatusAction.entries) writer.write(listOf(book, grimmoryItem("7")), action)
        assertEquals(listOf("PAUSED", "ABANDONED", "READING"), writes.map { it.second })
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
