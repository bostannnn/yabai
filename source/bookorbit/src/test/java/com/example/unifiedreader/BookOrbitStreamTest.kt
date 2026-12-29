package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableKind
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import java.util.UUID
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitStreamTest {
    private val item = orbitItem(1, 2, FormatType.CBZ)
    private fun session() = BookOrbitStoredSession(
        orbit.name, orbit.profile.serverUrlExample, accessToken = UUID.randomUUID().toString(), instanceId = "one",
    )

    @Test
    fun fallbackUsesOnlyTheNormalizedPrimary() {
        val first = session().copy(instanceId = null)
        val other = SourceType.KAVITA.profile.serverUrlExample
        assertEquals(first.pageCacheIdentity, first.copy(baseUrl = first.baseUrl + "/", userId = 3,
            activeBaseUrl = other, backupBaseUrl = other, accessToken = UUID.randomUUID().toString()).pageCacheIdentity)
        assertNotEquals(first.pageCacheIdentity, first.copy(baseUrl = other).pageCacheIdentity)
    }

    @Test
    fun clearCredentialRotationAndInstanceChangeRestartAnOutstandingLookup() = runBlocking {
        val store = OrbitStore()
        store.save(session())
        val starts = Channel<Int>(Channel.UNLIMITED)
        val cancelled = Channel<Int>(Channel.UNLIMITED)
        val requests = AtomicInteger()
        val client = HttpClient(MockEngine { request ->
            check(request.url.encodedPath.endsWith("/files/2/pages"))
            val n = requests.incrementAndGet()
            starts.send(n)
            if (n <= 3) try {
                awaitCancellation()
            } finally {
                cancelled.trySend(n)
            }
            respond("""{"pageCount":8}""")
        })
        try {
            val pages = BookOrbitPageSource(store, BookOrbitServer(client, store), RemoteSourceConnectivityPolicy(), this)
            withTimeout(10_000) {
                val opening = async { pages.observePages(item).first() }
                assertEquals(1, starts.receive())
                pages.clear()
                assertEquals(2, starts.receive())
                store.save(session())
                assertEquals(3, starts.receive())
                store.save(session().copy(instanceId = "two"))
                assertEquals(4, starts.receive())
                assertEquals((0..7).toList(), opening.await().map { it.pageIndex })
                assertEquals(setOf(1, 2, 3), List(3) { cancelled.receive() }.toSet())
            }
            assertEquals(4, requests.get())
        } finally {
            client.close()
        }
    }

    @Test
    fun aCompletedEmptyOrInvalidLookupIsTerminal() = runBlocking {
        val store = OrbitStore()
        store.save(session())
        var count = -2
        HttpClient(MockEngine { respond("""{"pageCount":$count}""") }).use { client ->
            val pages = BookOrbitPageSource(store, BookOrbitServer(client, store), RemoteSourceConnectivityPolicy(), this)
            assertTrue(pages.observePages(item).first().isEmpty())
            assertEquals(ComicPagesUnavailableKind.Unavailable, pages.pagesUnavailableDiagnostic(item).kind)
            count = 0
            pages.clear()
            assertTrue(pages.observePages(item).first().isEmpty())
            assertEquals(ComicPagesUnavailableKind.NoPages, pages.pagesUnavailableDiagnostic(item).kind)
            store.clear()
            assertTrue(pages.observePages(item).first().isEmpty())
            assertEquals(ComicPagesUnavailableKind.NotConnected, pages.pagesUnavailableDiagnostic(item).kind)
        }
    }
}
