package com.example.unifiedreader

import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.remoteItemId
import java.io.File
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class RemoteDocumentDownloadRepositoryTest {
    @Test
    fun `one folder listing checks only the matching files`() = runBlocking {
        val repository = TestRemoteDocumentDownloadRepository(DownloadedRemoteComicCacheInvalidationDispatcher())
        val books = List(100) { testRemoteComic("count-$it") }
        val directory = repository.downloadDirectory.apply { mkdirs() }
        File(directory, books.first().remoteDocumentCacheFileName("cbz")).writeText("downloaded")
        File(directory, "unrelated.cbz").writeText("other")

        assertEquals(setOf(books.first().id), repository.storedDocumentItemIds(books))
        assertEquals(1, repository.listings)
        assertEquals(1, repository.fileChecks)
    }

    @Test
    fun `folder matches the single document check for empty partial and legacy names`() = runBlocking {
        val repository = TestRemoteDocumentDownloadRepository(DownloadedRemoteComicCacheInvalidationDispatcher())
        val directory = repository.downloadDirectory.apply { mkdirs() }
        val good = testRemoteComic("good").copy(remoteFileId = "file:2")
        val empty = testRemoteComic("empty")
        val partial = testRemoteComic("partial")
        val legacy = testRemoteComic("old")
        val changed = legacy.copy(remoteFileId = "new")
        val folder = testRemoteComic("folder")
        val unsupported = testRemoteComic("unsupported").copy(format = FormatType.PDF)
        File(directory, good.remoteDocumentCacheFileName("cbz")).writeText("ok")
        File(directory, empty.remoteDocumentCacheFileName("cbz")).writeText("")
        File(directory, partial.remoteDocumentCacheFileName("cbz") + ".tmp").writeText("partial")
        File(directory, partial.remoteDocumentCacheFileName("cbz") + ".part").writeText("partial")
        File(directory, legacy.id.toSafeFileSegment() + ".cbz").writeText("old")
        File(directory, folder.remoteDocumentCacheFileName("cbz")).mkdirs()
        File(directory, unsupported.remoteDocumentCacheFileName("pdf")).writeText("pdf")

        for (book in listOf(legacy, changed)) {
            val books = listOf(good, empty, partial, folder, unsupported, book)
            val expected = books.filter { repository.storedDocumentUri(it) != null }.mapTo(mutableSetOf(), ReadableItem::id)
            assertEquals(if (book == legacy) setOf(good.id, legacy.id) else setOf(good.id), expected)
            assertEquals(expected, repository.storedDocumentItemIds(books))
        }
        assertEquals(2, repository.listings)
    }

    @Test
    fun `opening another book starts while the queue holds a file and a duplicate reuses the download`() = runBlocking {
        val first = testRemoteComic("held")
        val second = testRemoteComic("independent")
        val release = CompletableDeferred<Unit>()
        val calls = mutableListOf<String>()
        val repository = TestRemoteDocumentDownloadRepository(DownloadedRemoteComicCacheInvalidationDispatcher()) { item ->
            calls += item.id
            if (item.id == first.id) release.await()
        }

        val worker = async(start = CoroutineStart.UNDISPATCHED) { repository.downloadToLocalStorage(first) }
        val reader = async(start = CoroutineStart.UNDISPATCHED) { repository.prepareDocumentForReading(first) }
        val other = async(start = CoroutineStart.UNDISPATCHED) { repository.prepareDocumentForReading(second) }
        try {
            assertFalse(reader.isCompleted)
            assertEquals(listOf(first.id, second.id), calls)
        } finally {
            release.complete(Unit)
        }
        assertNotNull(other.await())
        val reused = checkNotNull(reader.await())
        assertEquals(worker.await(), reused.uri)
        assertFalse(reused.downloadedFromNetwork)
        assertEquals(listOf(first.id, second.id), calls)
    }

    @Test
    fun `the queue transfers one file at a time`() = runBlocking {
        val first = testRemoteComic("queued-first")
        val second = testRemoteComic("queued-second")
        val release = CompletableDeferred<Unit>()
        val calls = mutableListOf<String>()
        val repository = TestRemoteDocumentDownloadRepository(DownloadedRemoteComicCacheInvalidationDispatcher()) { item ->
            calls += item.id
            if (item.id == first.id) release.await()
        }

        val one = async(start = CoroutineStart.UNDISPATCHED) { repository.downloadToLocalStorage(first) }
        val two = async(start = CoroutineStart.UNDISPATCHED) { repository.downloadToLocalStorage(second) }
        try {
            assertEquals(listOf(first.id), calls)
            assertFalse(two.isCompleted)
        } finally {
            release.complete(Unit)
        }
        assertNotNull(one.await())
        assertNotNull(two.await())
        assertEquals(listOf(first.id, second.id), calls)
    }

    @Test
    fun `download invalidates stored document cache entry`() = runBlocking {
        val invalidatedItemIds = mutableListOf<String>()
        val cacheInvalidationDispatcher = DownloadedRemoteComicCacheInvalidationDispatcher().also { dispatcher ->
            dispatcher.register(invalidatedItemIds::add)
        }
        val repository = TestRemoteDocumentDownloadRepository(
            cacheInvalidationDispatcher = cacheInvalidationDispatcher,
        )
        val item = testRemoteComic(id = "download-cache-entry")

        val uri = repository.downloadToLocalStorage(item)

        assertNotNull(uri)
        assertEquals(listOf(item.id), invalidatedItemIds)
    }

    @Test
    fun `delete invalidates stored document cache entry`() = runBlocking {
        val invalidatedItemIds = mutableListOf<String>()
        val cacheInvalidationDispatcher = DownloadedRemoteComicCacheInvalidationDispatcher().also { dispatcher ->
            dispatcher.register(invalidatedItemIds::add)
        }
        val repository = TestRemoteDocumentDownloadRepository(
            cacheInvalidationDispatcher = cacheInvalidationDispatcher,
        )
        val item = testRemoteComic(id = "delete-cache-entry")
        repository.downloadToLocalStorage(item)
        invalidatedItemIds.clear()

        val deleted = repository.deleteStoredDocument(item)

        assertEquals(true, deleted)
        assertEquals(listOf(item.id), invalidatedItemIds)
        assertNull(repository.storedDocumentUri(item))
    }
}

private class TestRemoteDocumentDownloadRepository(
    private val cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher,
    private val onDownload: suspend (ReadableItem) -> Unit = {},
) : RemoteDocumentDownloadRepository<TestDownloadStoredSession>(
    context = ApplicationProvider.getApplicationContext(),
    sourceType = SourceType.KAVITA,
    storageDirectoryName = "test-remote-document-downloads",
    supportedFormats = setOf(FormatType.CBZ),
    sessionStore = TestDownloadSourceSessionStore(
        TestDownloadStoredSession(
            sourceType = SourceType.KAVITA,
            displayName = "Test Kavita",
            baseUrl = "https://example.test",
            username = "reader",
        ),
    ),
    missingSessionMessage = "Missing test session.",
) {
    var listings = 0
    var fileChecks = 0

    override val documentFiles = object : RemoteDocumentFiles() {
        override fun listDocumentNames(directory: File): Array<String>? {
            listings++
            return super.listDocumentNames(directory)
        }

        override fun isStoredDocument(file: File): Boolean {
            fileChecks++
            return super.isStoredDocument(file)
        }
    }

    override suspend fun download(
        session: TestDownloadStoredSession,
        item: ReadableItem,
        remoteItemId: String,
        destination: File,
    ) {
        onDownload(item)
        destination.parentFile?.mkdirs()
        destination.writeText("downloaded:$remoteItemId")
    }

    override fun onStoredDocumentChanged(
        item: ReadableItem,
    ) {
        cacheInvalidationDispatcher.invalidate(item.id)
    }
}

private data class TestDownloadStoredSession(
    override val sourceType: SourceType,
    override val displayName: String,
    override val baseUrl: String,
    override val backupBaseUrl: String? = null,
    override val activeBaseUrl: String? = null,
    override val username: String,
) : StoredSourceSession

private class TestDownloadSourceSessionStore(
    initialSession: TestDownloadStoredSession?,
) : SourceSessionStore<TestDownloadStoredSession> {
    private val state = MutableStateFlow(initialSession)

    override val sessionFlow: StateFlow<TestDownloadStoredSession?> = state

    override suspend fun save(
        session: TestDownloadStoredSession,
    ) {
        state.value = session
    }

    override suspend fun clear() {
        state.value = null
    }
}

private fun testRemoteComic(
    id: String,
): ReadableItem = ReadableItem(
    id = SourceType.KAVITA.remoteItemId(id),
    sourceType = SourceType.KAVITA,
    libraryId = SourceType.KAVITA.remoteLibraryId("test-library"),
    remoteId = id,
    title = "Test Comic",
    format = FormatType.CBZ,
)
