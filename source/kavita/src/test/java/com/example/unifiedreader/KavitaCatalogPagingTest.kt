package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KtorKavitaApi
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.contentnegotiation.ContentNegotiation
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.serialization.kotlinx.json.json
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class KavitaCatalogPagingTest {
    private val request = savedSessionRequest()
    private val item = kavitaCatalogItem()
    private val writer = RecordingKavitaRemoteCatalogWriter().apply {
        lastItems = listOf(item.toEntity(updatedAtEpochMillis = 100L))
    }
    private val store = TestKavitaReaderSessionStore().apply {
        saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 7))
    }
    private val pages = mutableListOf<String>()

    @Test
    fun `series joins capped pages before filtering unsupported formats`() = runBlocking {
        val api = api { call ->
            assertEquals("/api/Series/all-v2", call.url.encodedPath)
            assertEquals("1", call.url.parameters["context"])
            if (pages.size == 1) {
                respondJson("""[{"id":11,"libraryId":5,"format":1},{"id":13,"libraryId":5,"format":99}]""", 0, 3)
            } else {
                respondJson("""[{"id":12,"libraryId":5,"format":1}]""", 1, 3)
            }
        }

        assertEquals(listOf("11", "12"), api.getSeries("token").map { it.id })
        assertEquals(listOf("0", "1"), pages)
    }

    @Test
    fun `full sync keeps the book and its position when page two fails`() = runBlocking {
        val api = api {
            if (pages.size == 1) {
                respondJson("""[{"id":11,"libraryId":5,"format":1}]""", 1)
            } else {
                respond("", HttpStatusCode.ServiceUnavailable)
            }
        }

        val failure = runSuspendCatching { service(api).sync(request) }.exceptionOrNull()

        assertEquals(listOf("0", "2"), pages)
        assertTrue(failure?.message.orEmpty().contains("503"))
        assertBookKept()

        pages.clear()
        val repeated = this@KavitaCatalogPagingTest.api {
            respondJson("""[{"id":11,"libraryId":5,"format":1}]""", pages.size - 1)
        }
        val overlap = runSuspendCatching { service(repeated).sync(request) }.exceptionOrNull()

        assertEquals(listOf("0", "1"), pages)
        assertTrue(overlap is IllegalStateException)
        assertTrue(overlap?.message.orEmpty().contains("incomplete list"))
        assertBookKept()
    }

    @Test
    fun `cancelling the second page leaves the saved catalog untouched`() = runBlocking {
        val api = api {
            if (pages.size > 1) throw CancellationException("Stopped")
            respondJson("""[{"id":11,"libraryId":5,"format":1}]""", 0)
        }

        try {
            service(api).sync(request)
            fail("Expected sync cancellation")
        } catch (cancelled: CancellationException) {
            assertEquals("Stopped", cancelled.message)
        }
        assertEquals(listOf("0", "1"), pages)
        assertBookKept()
    }

    @Test
    fun `fast sync keeps the book and its position on a full page without a header`() = runBlocking {
        val fullPage = (1..10_000).joinToString(prefix = "[", postfix = "]") { """{"id":$it,"libraryId":5,"format":99}""" }
        val api = api { call ->
            if (call.url.encodedPath == "/api/Series/all-v2") respondJson(fullPage) else respondJson("[]")
        }

        val failure = runSuspendCatching { service(api).fastSync(request) }.exceptionOrNull()

        assertTrue(failure is IllegalStateException)
        assertEquals(listOf("0"), pages)
        assertBookKept()
    }

    @Test
    fun `fast sync keeps the book when recent updates end short of the advertised count`() = runBlocking {
        val api = api { call ->
            when (call.url.encodedPath) {
                "/api/Series/all-v2" -> respondJson("[]")
                "/api/Series/recently-updated-series" -> {
                    val page = pages.last().toInt()
                    respondJson("""[{"seriesId":$page}]""", page, 3)
                }
                else -> error("Unexpected request")
            }
        }

        val failure = runSuspendCatching { service(api).fastSync(request) }.exceptionOrNull()

        assertEquals(listOf("0", "0", "1"), pages)
        assertTrue(failure?.cause is IllegalStateException)
        assertBookKept()
    }

    @Test
    fun `a small headerless catalog still removes the missing book and its position`() = runBlocking {
        val api = api { respondJson("""[{"id":11,"libraryId":5,"format":1}]""") }

        service(api).sync(request)

        assertEquals(listOf("0"), pages)
        assertEquals("43", writer.lastItems.single().remoteId)
        assertNull(store.getProgress(item))
    }

    @Test
    fun `history keeps the library filter on both pages`() = runBlocking {
        val api = api { call ->
            assertEquals("/api/Stats/reading-history", call.url.encodedPath)
            assertEquals("5", call.url.parameters["Libraries"])
            val page = pages.size - 1
            respondJson("""[{"sessionId":$page}]""", page)
        }

        assertEquals(listOf(0, 1), api.getReadingHistory("token", 5).map { it.sessionId })
        assertEquals(listOf("0", "1"), pages)
    }

    private fun assertBookKept() {
        assertEquals(item.id, writer.lastItems.single().id)
        assertEquals(7, store.getProgress(item)?.page)
    }

    private fun service(api: KavitaApi) = KavitaCatalogSyncService(
        kavitaApiFactory = KavitaApiFactory { api },
        remoteCatalogWriter = writer,
        readerSessionStore = store,
    )

    private fun api(handler: MockRequestHandleScope.(HttpRequestData) -> HttpResponseData): KavitaApi {
        val client = HttpClient(
            MockEngine { call ->
                when (call.url.encodedPath) {
                    "/api/Library/libraries" -> respondJson("""[{"id":5,"name":"Comics"}]""")
                    "/api/Series/metadata" -> respondJson("{}")
                    "/api/Series/series-detail" -> respondJson(
                        """{"chapters":[{"id":43,"title":"New issue","pages":22,"files":[{"filePath":"43.cbz","format":1}]}]}""",
                    )
                    else -> {
                        assertEquals("10000", call.url.parameters["PageSize"])
                        pages += checkNotNull(call.url.parameters["PageNumber"])
                        handler(call)
                    }
                }
            },
        ) {
            install(ContentNegotiation) { json() }
        }
        return KtorKavitaApi(client, request.baseUrl)
    }

    private fun MockRequestHandleScope.respondJson(content: String, page: Int? = null, totalItems: Int = 2): HttpResponseData {
        val headers = if (page == null) {
            headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())
        } else {
            val paging = """{"currentPage":$page,"totalPages":2,"totalItems":$totalItems}"""
            headersOf(HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()), "Pagination" to listOf(paging))
        }
        return respond(content, headers = headers)
    }
}
