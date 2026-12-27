package com.example.unifiedreader.data.kavita

import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class KavitaChapterSizeTest {
    @Test
    fun `size uses the chapter download credentials and reads a long`() = runBlocking {
        val engine = MockEngine { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/books/api/Download/chapter-size", request.url.encodedPath)
            assertEquals("42", request.url.parameters["chapterId"])
            assertEquals("Bearer reader", request.headers[HttpHeaders.Authorization])
            assertEquals("key", request.headers["x-api-key"])
            assertEquals("key", request.url.parameters["apiKey"])
            respond(" 3000000000\n")
        }
        HttpClient(engine).use { client ->
            val api = KtorKavitaApi(client, "https://kavita.example/books/")
            assertEquals(3_000_000_000L, api.chapterSize("reader", "42", "key"))
        }
    }

    @Test
    fun `only positive byte counts are known and a blank key is omitted`() = runBlocking {
        val replies = listOf("0", "-1", "unknown", "\"42\"", "null", "{}", "", "9223372036854775808")
        val engine = MockEngine { request ->
            assertNull(request.headers["x-api-key"])
            assertNull(request.url.parameters["apiKey"])
            respond(replies[requireNotNull(request.url.parameters["chapterId"]).toInt()])
        }
        HttpClient(engine).use { client ->
            val api = KtorKavitaApi(client, "https://kavita.example")
            replies.indices.forEach { index ->
                assertNull(api.chapterSize("reader", index.toString(), " "))
            }
        }
    }

    @Test(expected = KavitaUnauthorizedException::class)
    fun `rejection reaches the session renewal runner`() {
        runBlocking {
            HttpClient(MockEngine { respond("expired", HttpStatusCode.Unauthorized) }).use { client ->
                KtorKavitaApi(client, "https://kavita.example").chapterSize("reader", "42", null)
            }
        }
    }
}
