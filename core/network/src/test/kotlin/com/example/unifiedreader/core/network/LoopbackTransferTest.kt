package com.example.unifiedreader.core.network

import io.ktor.client.request.prepareGet
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.IOException
import java.nio.file.Files

/** Uses the shared slow HTTP fixture in docs/design/loop-system/implementation/native/loop-fixes. */
class LoopbackTransferTest {
    @Test
    fun interruptedResponseFailsThenRetryOverwritesThePartialFile() {
        val port = System.getenv("YABAI_LOOPBACK_TEST_PORT")?.toIntOrNull()
        assumeTrue("Run transfer-fixture.py to enable the loopback test", port != null)
        val file = Files.createTempFile("yabai-loopback", ".part").toFile()
        val samples = mutableListOf<Pair<Long, Long?>>()
        val client = buildHttpClient()
        fun fetch(path: String) {
            samples.clear()
            runBlocking(BodyProgress { count, length -> samples.add(count to length) }) {
                client.prepareGet("http://127.0.0.1:$port/$path").downloadTo(file) { assertEquals(200, it.status.value) }
            }
        }
        try {
            val failure = runCatching { fetch("short") }.exceptionOrNull()
            assertTrue("Expected a truncated body, got $failure", failure is IOException)
            assertTrue(file.length() in 1L..32768L)
            assertTrue(samples.first().second == 65536L)
            fetch("known")
            assertEquals(65536L to 65536L, samples.last())
            assertTrue(samples.first().first < samples.last().first)
            val payload = ByteArray(65536) { (it / 8192).toByte() }
            assertTrue(payload.contentEquals(file.readBytes()))
            fetch("unknown")
            assertTrue(samples.isNotEmpty() && samples.all { it.second == null })
            assertTrue(payload.contentEquals(file.readBytes()))
        } finally {
            client.close()
            Files.deleteIfExists(file.toPath())
        }
    }

    @Test
    fun cancellationStopsTheActiveStreamAndRetryReplacesThePartialFile() {
        val port = System.getenv("YABAI_LOOPBACK_TEST_PORT")?.toIntOrNull()
        assumeTrue("Run transfer-fixture.py to enable the loopback test", port != null)
        val client = buildHttpClient()
        val file = Files.createTempFile("yabai-cancel", ".part").toFile()
        suspend fun fetch() {
            client.prepareGet("http://127.0.0.1:$port/known").downloadTo(file) { assertEquals(200, it.status.value) }
        }
        try {
            runBlocking {
                val transfer = launch {
                    val request = coroutineContext.job
                    withContext(BodyProgress { _, _ -> request.cancel() }) { fetch() }
                }
                transfer.join()
                assertTrue(transfer.isCancelled)
                assertTrue(file.length() in 1L until 65536L)
                fetch()
                assertTrue(ByteArray(65536) { (it / 8192).toByte() }.contentEquals(file.readBytes()))
            }
        } finally {
            client.close()
            Files.deleteIfExists(file.toPath())
        }
    }
}
