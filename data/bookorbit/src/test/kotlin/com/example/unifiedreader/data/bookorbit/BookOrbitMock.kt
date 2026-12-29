package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.network.LenientJson
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.client.plugins.contentnegotiation.ContentNegotiation
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.serialization.kotlinx.json.json
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse

internal const val ROOT = "https://books.example/shelf/api/v1"
internal const val TEST_KEY = "test-header-only"

internal fun fixture(name: String): String {
    val path = "bookorbit/v3.14.0/$name.json"
    return checkNotNull(BookOrbitApi::class.java.classLoader.getResourceAsStream(path)) { path }
        .bufferedReader().use { it.readText() }
}

internal data class Exchange(
    val route: String,
    val response: String = "",
    val status: HttpStatusCode = if (response.isEmpty()) HttpStatusCode.NoContent else HttpStatusCode.OK,
    val body: String? = null,
    val contentType: String = ContentType.Application.Json.toString(),
)

internal fun withApi(vararg expected: Exchange, test: suspend BookOrbitApi.() -> Unit) = runBlocking {
    var count = 0
    val engine = MockEngine { request ->
        val exchange = expected[count++]
        assertEquals(TEST_KEY, request.headers["X-Api-Key"])
        val url = request.url.toString()
        assertFalse(url.contains(TEST_KEY))
        assertEquals("${exchange.route.substringBefore(' ')} $ROOT/${exchange.route.substringAfter(' ')}", "${request.method.value} $url")
        val body = request.body.toByteArray().decodeToString()
        assertEquals(
            exchange.body?.let(LenientJson::parseToJsonElement),
            body.takeUnless { it.isEmpty() }?.let(LenientJson::parseToJsonElement),
        )
        respond(exchange.response, exchange.status, headersOf(HttpHeaders.ContentType, exchange.contentType))
    }
    HttpClient(engine) {
        expectSuccess = true
        install(ContentNegotiation) { json(LenientJson) }
    }.use { client ->
        createBookOrbitApi(client, "https://books.example/shelf/", TEST_KEY).test()
        assertEquals(expected.size, count)
    }
}
