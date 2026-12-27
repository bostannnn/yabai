package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KavitaUnauthorizedException
import java.io.IOException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class KavitaSeriesDownloadSizeTest {
    @Test
    fun `the sum uses remote chapter ids and remembers only successful replies by item id`() = runTest {
        val calls = mutableListOf<String>()
        val sizes = estimator { id ->
            calls += id
            if (calls.size == 2) null else id.toLong()
        }
        assertEquals(2L, sizes.of(issues(2)))
        assertEquals(3L, sizes.of(issues(2)))
        assertEquals(2L, sizes.of(issues(2).drop(1)))
        assertEquals(listOf("1", "2", "2"), calls)
    }

    @Test
    fun `at least half the issues must have sizes`() = runTest {
        val sizes = estimator { id ->
            when (id) {
                "1" -> 11L
                "2" -> 20L
                else -> null
            }
        }
        assertEquals(62L, sizes.of(issues(4)))
        assertNull(sizes.of(issues(5)))
        assertNull(sizes.of(emptyList()))
        assertNull(sizes.of(listOf(issues(1).single().copy(id = "unknown", remoteId = null))))
    }

    @Test
    fun `sixty issues use all chapters with at most four requests in flight`() = runTest {
        var active = 0
        var peak = 0
        var calls = 0
        val sizes = estimator {
            calls++
            peak = maxOf(peak, ++active)
            delay(10)
            active--
            100L
        }
        assertEquals(6_000L, sizes.of(issues(60)))
        assertEquals(60, calls)
        assertEquals(4, peak)
    }

    @Test
    fun `a long series samples both ends and scales from half of the sample`() = runTest {
        val calls = mutableListOf<Int>()
        val sizes = estimator { id ->
            calls += id.toInt()
            if (calls.size <= 12) 50L else null
        }
        assertEquals(11_550L, sizes.of(issues(231)))
        assertEquals((1..231 step 10).toList(), calls.sorted())
    }

    @Test
    fun `server errors leave the estimate unknown and can be retried`() = runTest {
        var online = false
        val sizes = estimator {
            if (!online) throw IOException("offline")
            40L
        }
        assertNull(sizes.of(issues(3)))
        online = true
        assertEquals(120L, sizes.of(issues(3)))
    }

    @Test
    fun `one deadline covers the queue and keeps replies that came in time`() = runTest {
        var stopped = 0
        val sizes = estimator { id ->
            if (id.toInt() <= 4) {
                delay(4_000)
                100L
            } else {
                try {
                    awaitCancellation()
                } finally {
                    stopped++
                }
            }
        }
        assertEquals(800L, sizes.of(issues(8)))
        assertEquals(6_000L, testScheduler.currentTime)
        assertEquals(4, stopped)
    }

    @Test
    fun `closing the dialog stops active requests and drops queued ones`() = runTest {
        var started = 0
        var stopped = 0
        val sizes = estimator {
            started++
            try {
                awaitCancellation()
            } finally {
                stopped++
            }
        }
        val result = async { sizes.of(issues(20)) }
        runCurrent()
        result.cancelAndJoin()
        assertTrue(result.isCancelled)
        assertEquals(4, started)
        assertEquals(started, stopped)
        assertEquals(0L, testScheduler.currentTime)
    }

    @Test
    fun `the backup address and renewed credentials work as for a download`() = runTest {
        val store = FakeKavitaCredentialStore(session)
        val calls = mutableListOf<Triple<String, String, String?>>()
        val factory = KavitaApiFactory { address ->
            object : KavitaApi by FakeKavitaApi(emptyList(), emptyList()) {
                override suspend fun chapterSize(accessToken: String, chapterId: String, apiKey: String?): Long {
                    calls += Triple(address, accessToken, apiKey)
                    if (address == session.baseUrl) throw IOException("unreachable")
                    if (accessToken == session.accessToken) throw KavitaUnauthorizedException()
                    return 47L
                }
            }
        }
        val sizes = KavitaSeriesDownloadSize(factory, store, testDispatchers())
        assertEquals(47L, sizes.of(issues(1)))
        assertEquals(
            listOf(
                Triple(session.baseUrl, session.accessToken, session.apiKey),
                Triple(session.backupBaseUrl, session.accessToken, session.apiKey),
                Triple(session.backupBaseUrl, "refreshed-access-token", "refreshed-api-key"),
            ),
            calls,
        )
        assertEquals(session.backupBaseUrl, store.sessionFlow.value?.activeBaseUrl)
        assertEquals("refreshed-access-token", store.sessionFlow.value?.accessToken)
    }

    @Test
    fun `the same item id on another server gets its own size`() = runTest {
        val store = FakeKavitaCredentialStore(session)
        var calls = 0
        val sizes = estimator(store) { (++calls).toLong() }
        assertEquals(1L, sizes.of(issues(1)))
        store.save(session.copy(baseUrl = "https://other.example"))
        assertEquals(2L, sizes.of(issues(1)))
        store.save(session)
        assertEquals(1L, sizes.of(issues(1)))
        assertEquals(2, calls)
    }

    @Test
    fun `a request cancellation is rethrown even when the caller is still active`() = runTest {
        val sizes = estimator { throw CancellationException("dismissed") }
        val result = async { sizes.of(issues(1)) }
        result.join()
        assertTrue(result.isCancelled)
    }

    @Test
    fun `a size that would overflow the total is unknown`() = runTest {
        val sizes = estimator { Long.MAX_VALUE }
        assertEquals(Long.MAX_VALUE, sizes.of(issues(1)))
        assertNull(sizes.of(issues(2)))
    }

    private fun TestScope.estimator(
        store: KavitaCredentialStore = FakeKavitaCredentialStore(session),
        request: suspend (String) -> Long?,
    ): KavitaSeriesDownloadSize {
        val api = object : KavitaApi by FakeKavitaApi(emptyList(), emptyList()) {
            override suspend fun chapterSize(accessToken: String, chapterId: String, apiKey: String?) = request(chapterId)
        }
        return KavitaSeriesDownloadSize(KavitaApiFactory { api }, store, testDispatchers())
    }

    private fun TestScope.testDispatchers() = AppDispatchers(default = StandardTestDispatcher(testScheduler))

    private fun issues(count: Int) = (1..count).map { id ->
        sampleItem(id = "item-$id", format = FormatType.CBZ).copy(remoteId = id.toString())
    }

    private val session = KavitaStoredSession(
        displayName = "Kavita",
        baseUrl = "https://main.example",
        backupBaseUrl = "https://backup.example",
        username = "reader",
        accessToken = "access",
        refreshToken = "refresh",
        apiKey = "key",
    )
}
