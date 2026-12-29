package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.network.RemoteAuthorizationFailure
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import java.io.IOException
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.SerializationException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitContractTest {
    private val newer = BookOrbitServerInfo("v3.14.1")

    @Test
    fun versionsCompareNumerically() {
        val tested = requireNotNull(BookOrbitVersion.parse(BookOrbitContract.TESTED_VERSION))
        assertEquals(BookOrbitVersion(3, 14, 0), BookOrbitVersion.parse("v3.14.0"))
        assertTrue(requireNotNull(BookOrbitVersion.parse("3.9.0")) < tested)
        assertTrue(requireNotNull(newer.parsedVersion) > tested)
        assertNull(BookOrbitVersion.parse("garbage"))
        assertNull(BookOrbitVersion.parse("3.14"))
        assertNull(BookOrbitVersion.parse("999999999999.0.0"))
    }

    private suspend fun BookOrbitApi.failure(): BookOrbitApiException =
        runSuspendCatching { catalog.getBook(1) }.exceptionOrNull() as BookOrbitApiException

    @Test
    fun recordedErrorsAndQueuePolicy() = withApi(
        Exchange("GET books/1", fixture("error-400"), HttpStatusCode.BadRequest),
        Exchange("GET books/1", fixture("error-403"), HttpStatusCode.Forbidden),
        Exchange("GET books/1", fixture("error-404"), HttpStatusCode.NotFound),
    ) {
        val invalid = failure()
        val forbidden = failure()
        val missing = failure()
        assertEquals(listOf(400, 403, 404), listOf(invalid.statusCode, forbidden.statusCode, missing.statusCode))
        assertEquals("Sample message 1", invalid.message)
        assertEquals("Sample message 1", forbidden.message)
        assertTrue(forbidden.missingPermission)
        assertFalse(forbidden is RemoteAuthorizationFailure)
        assertNull(missing.targetBookId)
        assertTrue(BookOrbitContract.shouldHoldQueue(invalid, newer))
        assertTrue(BookOrbitContract.shouldHoldQueue(missing, newer))
        assertFalse(BookOrbitContract.shouldHoldQueue(forbidden, newer))
        assertFalse(BookOrbitContract.shouldHoldQueue(invalid, BookOrbitServerInfo("3.14.0")))
        assertFalse(BookOrbitContract.shouldHoldQueue(missing, BookOrbitServerInfo("unknown")))
    }

    @Test
    fun authAndMergeDetails() = withApi(
        Exchange("GET books/1", """{"message":"$TEST_KEY","errorCode":"API_KEY_READ_ONLY"}""", HttpStatusCode.Forbidden),
        Exchange("GET books/1", """{"errorCode":"API_KEY_ROUTE_FORBIDDEN"}""", HttpStatusCode.Forbidden),
        Exchange("GET books/1", """{"errorCode":"API_KEYS_DISABLED"}""", HttpStatusCode.Unauthorized),
        Exchange("GET books/1", """{"errorCode":"BOOK_MERGED","errorMeta":{"targetBookId":29}}""", HttpStatusCode.NotFound),
        Exchange("GET books/1", "not JSON", HttpStatusCode.Unauthorized),
    ) {
        val readOnly = failure()
        assertEquals("API_KEY_READ_ONLY", readOnly.errorCode)
        assertFalse(readOnly.missingPermission)
        assertFalse(readOnly.message.orEmpty().contains(TEST_KEY))
        assertEquals("API_KEY_ROUTE_FORBIDDEN", failure().errorCode)
        val disabled = failure()
        assertTrue(disabled is RemoteAuthorizationFailure)
        assertEquals("API_KEYS_DISABLED", disabled.errorCode)
        assertEquals(29L, failure().targetBookId)
        assertTrue(failure() is RemoteAuthorizationFailure)
    }

    @Test
    fun decodeFailureOnlyHoldsOnANewerServer() = withApi(Exchange("GET books/1", """{"files":"different"}""")) {
        val error = checkNotNull(runSuspendCatching { catalog.getBook(1) }.exceptionOrNull())
        assertTrue(error is SerializationException)
        assertTrue(BookOrbitContract.shouldHoldQueue(error, newer))
        assertFalse(BookOrbitContract.shouldHoldQueue(error, BookOrbitServerInfo("3.9.0")))
        assertFalse(BookOrbitContract.shouldHoldQueue(IOException(), newer))
    }

    @Test
    fun invalidHeaderValuesAreRejectedWithoutEchoingTheKey() {
        HttpClient(MockEngine { error("Unexpected request") }).use { client ->
            for (suffix in listOf("\n", "\r", "\t", "\u0000", "\u007f", "é")) {
                val failure = assertThrows(IllegalArgumentException::class.java) {
                    createBookOrbitApi(client, "https://books.example", TEST_KEY + suffix)
                }
                assertFalse(failure.stackTraceToString().contains(TEST_KEY))
            }
        }
    }

    @Test
    fun decoderNeverExposesPayloadsOnReadsOrWrites() = withApi(
        Exchange("GET books/1", """{"files":"different","debug":"$TEST_KEY"}"""),
        Exchange("PATCH books/1/status", """{"status":[],"debug":"$TEST_KEY"}""", body = """{"status":"read"}"""),
        Exchange("GET books/1", """{"readStatus":{"startedAt":"$TEST_KEY"}}"""),
    ) {
        val failures = listOf(
            runSuspendCatching { catalog.getBook(1) },
            runSuspendCatching { reading.updateStatus(1, BookOrbitStatus.READ) },
            runSuspendCatching { catalog.getBook(1) },
        )
        for (result in failures) {
            val error = checkNotNull(result.exceptionOrNull())
            assertTrue(error is SerializationException)
            assertFalse(error.stackTraceToString().contains(TEST_KEY))
            assertNull(error.cause)
            assertTrue(BookOrbitContract.shouldHoldQueue(error, newer))
        }
    }

    @Test
    fun errorFallbackDiscardsTheReasonPhrase() = withApi(
        Exchange("GET books/1", status = HttpStatusCode(403, TEST_KEY)),
    ) {
        val error = failure()
        assertTrue(error.missingPermission)
        assertFalse(error.stackTraceToString().contains(TEST_KEY))
    }

    @Test
    fun unreadableUnauthorizedBodyStillSignalsAuthenticationFailure() = withApi(
        Exchange("GET books/1", "{}", HttpStatusCode.Unauthorized, contentType = "invalid"),
    ) {
        val error = failure()
        assertTrue(error is BookOrbitUnauthorizedException)
        assertTrue(error is RemoteAuthorizationFailure)
        assertEquals(401, error.statusCode)
    }

    @Test
    fun serverKeysStaySeparateOnASharedClient() = runBlocking {
        val keys = mapOf("first.example" to "first-test-key", "second.example" to "second-test-key")
        HttpClient(MockEngine { request ->
            val key = keys.getValue(request.url.host)
            assertEquals(listOf(key), request.headers.getAll("X-Api-Key"))
            assertFalse(request.url.toString().contains(key))
            respond("""{"permissions":null}""")
        }).use { client ->
            val first = createBookOrbitApi(client, "https://first.example", keys.getValue("first.example"))
            val second = createBookOrbitApi(client, "https://second.example", keys.getValue("second.example"))
            assertFalse(first.catalog.getMe().canDownload)
            assertFalse(second.catalog.getMe().canDownload)
            assertFalse(first.catalog.getMe().canDownload)
        }
    }

    @Test
    fun redirectsCannotForwardCustomHeaders() = runBlocking {
        var requests = 0
        HttpClient(MockEngine {
            requests++
            assertEquals("books.example", it.url.host)
            respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://other.example/"))
        }).use { client ->
            val api = createBookOrbitApi(client, "https://books.example", TEST_KEY)
            assertEquals(HttpStatusCode.Found.value, api.failure().statusCode)
            assertEquals(1, requests)
        }
    }
}
