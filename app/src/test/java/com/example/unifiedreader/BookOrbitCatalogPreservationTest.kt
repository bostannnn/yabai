package com.example.unifiedreader

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.ItemJournalEntryEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.feature.downloads.DownloadEntry
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus
import com.example.unifiedreader.feature.downloads.QueuedDownloadItem
import com.example.unifiedreader.feature.downloads.RoomDownloadQueueStore
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import java.util.UUID
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitCatalogPreservationTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val source = SourceType.BOOKORBIT
    private val session = BookOrbitStoredSession(
        source.name, source.profile.serverUrlExample, readOnlyKey = true, accessToken = UUID.randomUUID().toString(), canDownload = true,
    )
    private val store = object : BookOrbitCredentialStore {
        override val sessionFlow = MutableStateFlow<BookOrbitStoredSession?>(session)
        override suspend fun save(session: BookOrbitStoredSession) { sessionFlow.value = session }
        override suspend fun clear() { sessionFlow.value = null }
    }

    private val first = book(1)
    private val second = book(2)
    private var books = listOf(first, second)
    private var offline = false
    private fun book(id: Int) =
        """{"id":$id,"libraryId":$id,"hasCover":false,"files":[{"id":$id,"format":"epub","role":"primary"}]}"""

    private fun client() = HttpClient(MockEngine { request ->
        if (offline) throw java.io.IOException()
        val route = request.url.encodedPath.removePrefix("/api/v1/")
        when (route) {
            "app-info" -> respond("""{"version":"3.14.0"}""")
            "auth/me" -> respond("""{"id":7,"authenticationMethod":"api_key","permissions":["library_download"]}""")
            "libraries" -> respond("""[{"id":1},{"id":2}]""")
            "reading-history", "user-statistics/session-timeline", "reading-progress" -> respond("""{"items":[],"total":0}""")
            "books/1", "books/2" -> {
                val id = route.last()
                if (books.none { it == book(id.digitToInt()) }) respond("", io.ktor.http.HttpStatusCode.NotFound)
                else respond("""{"id":$id,"ratingExact":2}""")
            }
            "books/query" -> respond("""{"items":[${books.joinToString()}],"total":${books.size}}""")
            "books/files/1/download", "books/files/2/download" -> respond("document")
            else -> error("Unexpected request")
        }
    })

    @Test
    fun onlyACompleteCatalogCanRemoveReaderState() = runTest {
        val db = Room.inMemoryDatabaseBuilder(context, UnifiedReaderDatabase::class.java)
            .allowMainThreadQueries().build()
        try {
            client().use { http ->
                val reader = RoomReaderSessionStore(db.readingProgressDao(), db.readerSessionStateDao(), writeScope = this)
                reader.hydrate()
                val fixture = Catalog(this, http, db, reader)
                fixture.exercise()
            }
        } finally {
            db.close()
        }
    }

    private inner class Catalog(
        private val scope: TestScope,
        http: HttpClient,
        private val db: UnifiedReaderDatabase,
        private val reader: RoomReaderSessionStore,
    ) {
        private val writer = RoomRemoteCatalogRepository(db.remoteCatalogDao(), scope = scope.backgroundScope)
        private val server = BookOrbitServer(http, store)
        private val downloads = BookOrbitContentRepository(context, store, server)
        private val rows = BookOrbitJournalStore(db, RoomJournalRepository(db.journalDao(), db.remoteCatalogDao()))
        private val attempts = BookOrbitAttempts(rows)
        private val queueOwner = BookOrbitQueue(store, server)
        private val reading = BookOrbitProgressSyncService(
            queueOwner, reader, BookOrbitProgressUploads(reader, rows, queueOwner), attempts, rows,
            BookOrbitSourceJournalPusher(queueOwner, rows, attempts), BookOrbitJournalPull(queueOwner, rows), JournalUploadLocks(),
        )
        private val service = BookOrbitCatalogSyncService(server, store, writer, reader, reading)
        private val coordinator = AppBookOrbitCoordinator(service, store, RemoteSourceConnectivityPolicy())
        private val remote = AppBookOrbitRemoteSource(coordinator, store)

        private suspend fun sync(onProgress: (SourceSyncProgress) -> Unit = {}): SourceSyncExecutionResult {
            val ready = remote.prepareRefresh(RemoteSourceConnectionUiState(source)) as RemoteSourcePreparation.Ready
            return ready.executeSync(ServerConnectionAction.Sync, {}, onProgress)
        }

        private suspend fun select(vararg ids: Int) {
            remote.libraryManagement.select(ids.map { source.remoteLibraryId(it.toString()) }.toSet())
        }

        suspend fun exercise() {
            select(1, 2)
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            val items = writer.getItemsForSourceType(source).sortedBy { it.id }
            assertEquals(2, items.size)
            val (a, b) = items
            items.forEach { item ->
                reader.saveProgress(item, ReaderLocator(LocatorType.PERCENT, percent = 0.4), syncState = SyncState.DIRTY)
                reader.replaceSession(item.id, ReaderSessionSnapshot(item.id, pageCount = 50))
                checkNotNull(downloads.downloadToLocalStorage(item))
                db.seedHistory(item)
            }
            reader.flushPendingWrites()
            val positions = db.readingProgressDao().getAll().associateBy { it.itemId }
            val sessions = db.readerSessionStateDao().getAll().associateBy { it.itemId }
            val queue = db.downloadQueueDao().getAll().toSet()
            val journal = db.journalDao().getJournalEntriesForSource(source.name).toSet()
            val both = setOf(a.id, b.id)
            assertEquals(both, queue.map { it.selectedItemId }.toSet())
            assertEquals(both, journal.map { it.itemId }.toSet())
            assertEquals(both, positions.keys)
            assertEquals(both, sessions.keys)
            suspend fun verify(visible: Set<String>, retained: Set<String>) {
                reader.flushPendingWrites()
                assertEquals(visible, writer.getItemsForSourceType(source).map { it.id }.toSet())
                assertEquals(retained, reader.progressByItemIdFlow.value.keys)
                assertEquals(retained, reader.sessionByItemIdFlow.value.keys)
                assertEquals(positions.filterKeys { it in retained }, db.readingProgressDao().getAll().associateBy { it.itemId })
                assertEquals(sessions.filterKeys { it in retained }, db.readerSessionStateDao().getAll().associateBy { it.itemId })
                assertEquals(queue, db.downloadQueueDao().getAll().toSet())
                assertEquals(
                    journal.filter { it.itemId in retained }.toSet(),
                    db.journalDao().getJournalEntriesForSource(source.name).toSet(),
                )
                assertEquals(both, downloads.storedDocumentItemIds(items))
            }

            checkChanges(a, b, ::verify)
        }

        private fun incompleteBooks() = listOf(
            """{"id":2,"libraryId":2}""",
            """{"id":2,"libraryId":2,"files":[]}""",
            second.replace("primary", "extra"),
            second.replace("\"epub\"", "null"),
        )

        private suspend fun checkChanges(
            a: ReadableItem,
            b: ReadableItem,
            verifyState: suspend (Set<String>, Set<String>) -> Unit,
        ) {
            val both = setOf(a.id, b.id)
            suspend fun verify(visible: Set<String>, retained: Set<String> = both) = verifyState(visible, retained)
            select(1)
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            verify(setOf(a.id))
            select(1, 2)
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            verify(both)

            val applied = checkNotNull(store.sessionFlow.value).librarySync
            select(2)
            offline = true
            assertTrue(sync() is SourceSyncExecutionResult.Failure)
            assertEquals(applied, store.sessionFlow.value?.librarySync)
            verify(both)
            offline = false
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            verify(both)

            select(99)
            val failure = sync() as SourceSyncExecutionResult.Failure
            assertEquals(setOf(a.libraryId, b.libraryId), applied.ids)
            assertEquals(applied.ids, failure.connection.librarySync?.ids)
            assertEquals(applied.ids, store.sessionFlow.value?.librarySync?.ids)
            remote.libraryManagement.showSeries(a.libraryId, true)
            remote.libraryManagement.showSeries(a.libraryId, false)
            assertTrue(failure.message.isNotBlank())
            verify(both)
            select(1, 2)
            books = listOf(first, first)
            assertTrue(sync() is SourceSyncExecutionResult.Failure)
            verify(both)

            books = listOf(first)
            val cancelled = scope.launch {
                var steps = 0
                sync { if (++steps == 2) cancel() }
            }
            cancelled.join()
            assertTrue(cancelled.isCancelled)
            verify(both)

            val stored = db.remoteCatalogDao().getItemsForSourceType(source.name).single { it.id == b.id }
            for (incomplete in incompleteBooks()) {
                books = listOf(first, incomplete, """{"id":3,"libraryId":2}""")
                assertTrue(sync() is SourceSyncExecutionResult.Success)
                verify(both)
                assertEquals(stored, db.remoteCatalogDao().getItemsForSourceType(source.name).single { it.id == b.id })
            }
            books = listOf(first, second.replace("epub", "unsupported"))
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            verify(setOf(a.id))
            books = listOf(first)
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            verify(setOf(a.id), setOf(a.id))
            books = emptyList()
            assertTrue(sync() is SourceSyncExecutionResult.Success)
            verify(emptySet(), emptySet())
        }
    }

    private suspend fun UnifiedReaderDatabase.seedHistory(item: ReadableItem) {
        journalDao().insertJournalEntry(
            ItemJournalEntryEntity(
                item.id, source.name, item.libraryId, item.title, null, item.kind.name, item.format.name,
                rating = 4, reviewText = "", reviewedAtEpochMillis = null, updatedAtEpochMillis = 0,
                remoteEntryId = item.remoteId, remoteReviewNoteId = item.remoteId,
            ),
        )
        val file = QueuedDownloadItem(
            item.id, source, item.libraryId, item.remoteId, item.remoteFileId, item.remoteFileType,
            item.title, item.format.name, item.pageCount, item.coverUrl,
        )
        RoomDownloadQueueStore(downloadQueueDao()).putEntry(
            DownloadEntry(
                item.id, item.id, item.title, source, listOf(file), setOf(item.id), setOf(item.id),
                DownloadEntryStatus.Completed, createdAtEpochMillis = 1, updatedAtEpochMillis = 1, completedAtEpochMillis = 1,
            ),
        )
    }
}
