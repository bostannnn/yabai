package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitArchiveTest {
    private val source = SourceType.BOOKORBIT
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val store = object : BookOrbitCredentialStore {
        override val sessionFlow = MutableStateFlow<BookOrbitStoredSession?>(null)
        override suspend fun save(session: BookOrbitStoredSession) { sessionFlow.value = session }
        override suspend fun clear() { sessionFlow.value = null }
    }

    private fun item(id: Int, format: FormatType) = ReadableItem(
        source.remoteItemId(id.toString()), source, "a", remoteId = id.toString(), remoteFileId = id.toString(),
        title = "Sample", format = format,
    )

    private fun zip(name: String) = ByteArrayOutputStream().use { data ->
        ZipOutputStream(data).use {
            it.putNextEntry(ZipEntry(name))
            it.write(testPngBytes())
        }
        data.toByteArray()
    }

    private inner class ArchiveServer {
        var instance = "first"
        var user = 7
        var requests = 0
        val streamed = mutableListOf<String>()
        val client = HttpClient(MockEngine { request ->
            requests++
            when (request.url.encodedPath.removePrefix("/api/v1/")) {
                "app-info" -> respond("""{"version":"3.14.0","instanceId":"$instance"}""")
                "auth/me" -> respond("""{"id":$user,"authenticationMethod":"api_key","permissions":["library_download"]}""")
                "libraries" -> respond("""[{"id":1}]""")
                "books/files/1/download" -> respond(zip("$instance.png"))
                "books/files/2/download" -> respond(storedRarBytes("$instance.png" to testPngBytes()))
                "books/files/3/download" -> respond(instance)
                "cbz/files/1/pages/0" -> {
                    streamed += instance
                    respond(testPngBytes())
                }
                "cbz/files/1/pages" -> respond(if (instance == "first") """{"pageCount":1}""" else """{"pageCount":2}""")
                else -> error("Unexpected request")
            }
        })
    }

    private suspend fun connect(remote: AppBookOrbitRemoteSource) {
        val form = RemoteSourceConnectionUiState(source, baseUrl = source.profile.serverUrlExample,
            password = UUID.randomUUID().toString())
        val ready = remote.prepareConnect(form) as RemoteSourcePreparation.Ready
        assertTrue(ready.executeConnect() is SourceConnectExecutionResult.Success)
    }

    private suspend fun stream(pages: BookOrbitPageSource, zip: ReadableItem, expectedCount: Int) {
        val list = pages.observePages(zip).first()
        assertEquals(expectedCount, list.size)
        assertTrue(pages.loadPageImage(zip, list.first(), ComicPageLoadPriority.Visible) is ComicPageLoadResult.Success)
    }

    private suspend fun checkOffline(fixture: ArchiveServer, local: DownloadedRemoteComicPageSource, comics: List<ReadableItem>) {
        val before = fixture.requests
        for (comic in comics) {
            val page = local.observePages(comic).toList().last().single()
            assertEquals("first.png", page.id)
            assertTrue(local.loadPageImage(comic, page, ComicPageLoadPriority.Visible) is ComicPageLoadResult.Success)
        }
        assertEquals(before, fixture.requests)
    }

    @Test
    fun replacementClearsTemporaryAndPageCachesButBothArchivesOpenOfflineOnTheirOwnInstance() = runBlocking {
        val fixture = ArchiveServer()
        val client = fixture.client
        val db = androidx.room.Room.inMemoryDatabaseBuilder(
            context, com.example.unifiedreader.core.database.UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        val scope = CoroutineScope(Dispatchers.IO)
        try {
            val server = BookOrbitServer(client, store)
            val policy = RemoteSourceConnectivityPolicy()
            val dispatcher = DownloadedRemoteComicCacheInvalidationDispatcher()
            val downloads = BookOrbitContentRepository(context, store, server, dispatcher)
            val temporary = BookOrbitDocumentReadCache(context, store, policy, server)
            val pages = BookOrbitPageSource(store, server, policy, this)
            val entries = DownloadedRemoteComicArchiveEntryCache()
            val local = DownloadedRemoteComicPageSource(context, listOf(downloads), entries, dispatcher, applicationScope = this)
            val service = BookOrbitCatalogSyncService(
                server, store, RoomRemoteCatalogRepository(db.remoteCatalogDao(), scope = scope), null,
                caches = BookOrbitInstanceCaches(temporary, pages, dispatcher),
            )
            val remote = AppBookOrbitRemoteSource(AppBookOrbitCoordinator(service, store, policy), store)
            connect(remote)
            val zip = item(1, FormatType.CBZ)
            val rar = item(2, FormatType.CBR)
            val book = item(3, FormatType.EPUB)
            val all = listOf(zip, rar, book)
            val temp = File(checkNotNull(temporary.documentUriForReading(book)?.path))
            val saved = all.associateWith { checkNotNull(downloads.downloadToLocalStorage(it)) }
            checkOffline(fixture, local, listOf(zip, rar))
            fixture.user++
            connect(remote)
            assertEquals(all.map { it.id }.toSet(), downloads.storedDocumentItemIds(all))
            assertTrue(temporary.hasCachedDocument(book))
            stream(pages, zip, 1)
            fixture.instance = "second"
            connect(remote)
            assertFalse(temp.exists())
            assertTrue(pages.getPages(zip).isEmpty())
            assertTrue(entries.itemIds().isEmpty())
            assertTrue(downloads.storedDocumentItemIds(all).isEmpty())
            all.forEach { assertNull(downloads.storedDocumentUri(it)) }
            stream(pages, zip, 2)
            assertEquals(listOf("first", "second"), fixture.streamed)
            assertNotEquals(saved[book], checkNotNull(downloads.downloadToLocalStorage(book)))
            val secondTemp = File(checkNotNull(temporary.documentUriForReading(book)?.path))
            assertNotEquals(temp, secondTemp)
            assertEquals("second", secondTemp.readText())
            assertNotEquals(saved[zip], checkNotNull(downloads.downloadToLocalStorage(zip)))
            assertEquals("second.png", local.observePages(zip).toList().last().single().id)
            fixture.instance = "first"
            connect(remote)
            assertFalse(secondTemp.exists())
            all.forEach { assertEquals(saved[it], downloads.storedDocumentUri(it)) }
        } finally {
            scope.coroutineContext[Job]?.cancelAndJoin()
            client.close()
            db.close()
        }
    }
}
