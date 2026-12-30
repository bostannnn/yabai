package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.http.HttpMethod
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitStreamProgressTest {
    private val source = SourceType.BOOKORBIT
    private val issue = ReadableItem(
        "bookorbit:item:1", source, "a", remoteId = "1", remoteFileId = "2", remoteFileType = "CB7",
        title = "Sample", format = FormatType.CBZ,
    )
    private var latest: JSONObject? = null
    private var downloads = 0

    private val http = HttpClient(MockEngine { request ->
        when (request.url.encodedPath.removePrefix("/api/v1/")) {
            "cbz/files/2/pages" -> respond("""{"pageCount":8}""")
            "cbz/files/2/pages/0", "cbz/files/2/pages/3", "cbz/files/2/pages/7" -> respond(testPngBytes())
            "books/1" -> {
                val status = if (latest?.getDouble("percentage") == 100.0) "read" else "reading"
                respond("""{"id":1,"readStatus":{"status":"$status"}}""")
            }
            "reading-progress" -> if (request.method == HttpMethod.Put) {
                val body = JSONObject(request.body.toByteArray().decodeToString())
                val write = body.getJSONArray("writes").getJSONObject(0)
                latest = write.put("updatedAt", write.getString("editedAt"))
                respond("""{"results":[{"fileId":2,"status":"saved","progress":$latest}]}""")
            } else respond("""{"items":[$latest]}""")
            else -> {
                downloads++
                error("Unexpected request")
            }
        }
    })

    private class Device(http: HttpClient, scope: CoroutineScope) : AutoCloseable {
        private val source = SourceType.BOOKORBIT
        private val store = object : BookOrbitCredentialStore {
            override val sessionFlow = MutableStateFlow<BookOrbitStoredSession?>(BookOrbitStoredSession(
                source.name, source.profile.serverUrlExample, accessToken = UUID.randomUUID().toString(),
                librarySync = LibrarySyncState(setOf("a"), confirmed = true), serverVersion = "3.14.0",
            ))
            override suspend fun save(session: BookOrbitStoredSession) { sessionFlow.value = session }
            override suspend fun clear() { sessionFlow.value = null }
        }
        private val db = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        private val server = BookOrbitServer(http, store)
        private val queue = BookOrbitQueue(store, server)
        private val rows = BookOrbitJournalStore(db, RoomJournalRepository(db.journalDao(), db.remoteCatalogDao()))
        val pages = BookOrbitPageSource(store, server, RemoteSourceConnectivityPolicy(), scope)
        val reader = RoomReaderSessionStore(db.readingProgressDao(), db.readerSessionStateDao(), writeScope = scope)
        private val attempts = BookOrbitAttempts(rows, reader)
        val sync = BookOrbitProgressSyncService(
            queue, reader, BookOrbitProgressUploads(reader, rows, queue), attempts, rows,
            BookOrbitSourceJournalPusher(queue, rows, attempts), BookOrbitJournalPull(queue, rows), JournalUploadLocks(),
        )

        override fun close() = db.close()
    }

    @Test
    fun lastComicPageDoesNotOverrideBookOrbitStatus() {
        val place = com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot(
            issue.id, LocatorType.PAGE, page = 7, percent = 1.0, isFinished = false,
        )
        val summary = buildProgressSummaries(listOf(issue), mapOf(issue.id to place), emptyMap()) { 8 }
        assertEquals(LibraryReadingStatus.IN_PROGRESS, summary[issue.id].readingStatus())
        val percent = place.copy(locatorType = LocatorType.PERCENT, page = null)
        val fallback = buildProgressSummaries(listOf(issue), mapOf(issue.id to percent), emptyMap()) { 0 }
        assertEquals(LibraryReadingStatus.IN_PROGRESS, fallback[issue.id].readingStatus())
    }

    @Test
    fun streamOnlyPositionsRoundTripIntoAFreshShelfWithoutDownloading() = runTest {
        http.use { client ->
            Device(client, this).use { local ->
                local.reader.hydrate()
                val pages = local.pages.observePages(issue).first()
                assertEquals(8, pages.size)
                for ((index, status) in listOf(
                    0 to LibraryReadingStatus.NOT_STARTED, 3 to LibraryReadingStatus.IN_PROGRESS, 7 to LibraryReadingStatus.FINISHED,
                )) {
                    val image = local.pages.loadPageImage(issue, pages[index], ComicPageLoadPriority.Visible)
                    assertTrue(image is ComicPageLoadResult.Success)
                    val finished = index == pages.lastIndex
                    local.reader.saveProgress(
                        issue, ReaderLocator(LocatorType.PAGE, page = pages[index].pageIndex), isFinished = finished,
                        syncState = SyncState.DIRTY, pageCount = pages.size, updatedAtEpochMillis = 1_800_000_000_000L + index,
                    )
                    local.reader.flushPendingWrites()
                    assertTrue(local.sync.pushPendingProgress(listOf(issue)).isEmpty())
                    val write = checkNotNull(latest)
                    assertEquals(2, write.getInt("fileId"))
                    assertEquals(index + 1, write.getJSONObject("text").getInt("page"))
                    assertEquals((index + 1) * 12.5, write.getDouble("percentage"), 0.00001)
                    Device(client, this).use { remote ->
                        val reader = remote.reader
                        reader.hydrate()
                        assertNull(reader.getProgress(issue))
                        remote.sync.syncItem(issue)
                        reader.flushPendingWrites()
                        val restored = checkNotNull(reader.getProgress(issue))
                        assertEquals(index, restored.page)
                        assertEquals(finished, restored.isFinished)
                        fun shelf() = buildProgressSummaries(
                            listOf(issue), reader.progressByItemIdFlow.value, reader.sessionByItemIdFlow.value,
                        ) { 0 }[issue.id].readingStatus()
                        assertEquals(status, shelf())
                        reader.updateSession(issue.id, remote.pages.observePages(issue).first().size, emptyMap())
                        reader.flushPendingWrites()
                        assertEquals(status, shelf())
                    }
                }
            }
        }
        assertEquals(0, downloads)
    }
}
