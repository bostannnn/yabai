package com.example.unifiedreader.data.grimmory

import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.client.plugins.contentnegotiation.ContentNegotiation
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.serialization.kotlinx.json.json
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Test

class GrimmoryReadingStatusTest {
    @Test
    fun sendsOneStatusAndNumericBookIdsAndAcceptsNoContent() = runBlocking {
        val engine = MockEngine { request ->
            assertEquals(HttpMethod.Post, request.method)
            assertEquals("/api/v1/books/status", request.url.encodedPath)
            assertEquals(
                Json.parseToJsonElement("""{"bookIds":[12,40],"status":"PAUSED"}"""),
                Json.parseToJsonElement(request.body.toByteArray().decodeToString()),
            )
            respond("", HttpStatusCode.NoContent)
        }
        HttpClient(engine) { install(ContentNegotiation) { json() } }.use {
            KtorGrimmoryApi(it, "").updateBookStatus("", listOf(12L, 40L), "PAUSED")
        }
    }

    @Test(expected = GrimmoryUnauthorizedException::class)
    fun rejectionReachesTheSessionRunner() = runBlocking {
        val engine = MockEngine { respond("", HttpStatusCode.Unauthorized) }
        HttpClient(engine) { install(ContentNegotiation) { json() } }.use {
            KtorGrimmoryApi(it, "").updateBookStatus("", listOf(12L), "READING")
        }
    }
}
