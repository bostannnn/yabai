package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import java.time.Instant
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitStatusSyncTest {
    private val item = orbitItem()
    private val time = Instant.parse("2025-03-13T00:01:00Z").toEpochMilli()
    private val day = time.localDay()
    private val start = JournalProgressInput(item, null, 0.1, null, false, time)
    private val row = ReaderProgressSnapshot(
        item.id, LocatorType.PERCENT, percent = 0.0, syncState = SyncState.DIRTY, updatedAtEpochMillis = time + 1,
    )

    private fun server(status: String) = OrbitReadingDevice { call ->
        when (call.route) {
            "GET books/2351" -> """{"id":2351,"readStatus":$status}"""
            "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
            "GET reading-progress" -> """{"items":[]}"""
            "PUT reading-progress" -> """{"results":[{"fileId":2319,"status":"saved"}]}"""
            "POST books/2351/reading-attempts", "PATCH books/2351/status", "DELETE reading-progress/2319" -> null
            else -> error(call.route)
        }
    }

    @Test
    fun explicitFinishWhileOnHoldIsSentOnceAndWaitsForAnAttempt() = runTest {
        server("""{"status":"on_hold"}""").use { device ->
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, time))
            repeat(2) { assertTrue(device.push().isEmpty()) }
            val patch = device.calls.single { it.route.startsWith("PATCH") }
            assertEquals("read", patch.json.getValue("status").jsonPrimitive.content)
            assertTrue(device.rows.snapshot().values.single().pending)
        }
    }

    @Test
    fun offlineStartCannotUndoExplicitUnread() = runTest {
        server("""{"status":"reading"}""").use { device ->
            device.journal.recordReaderProgress(start)
            device.reader.put(row.copy(isExplicitUnreadReset = true))
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertNull(device.reader.getProgress(item))
            assertTrue(device.push().isEmpty())
            assertTrue(device.calls.none { it.route == "DELETE reading-progress/2319" })
            assertEquals("""{"status":"unread"}""", device.calls.single { it.route.startsWith("PATCH") }.body)
        }
    }

    @Test
    fun startUsesLocalDayAndAStaleStartCannotReopenAReadBook() = runTest {
        server("""{"status":"unread"}""").use { device ->
            device.journal.recordReaderProgress(start)
            assertTrue(device.push().isEmpty())
            val patch = device.calls.single { it.route.startsWith("PATCH") }
            assertEquals("reading", patch.json.getValue("status").jsonPrimitive.content)
            assertEquals(day.toString(), patch.json.getValue("startedAt").jsonPrimitive.content)
        }
        server("""{"status":"read","finishedAt":"${day.plusDays(1)}"}""").use { device ->
            device.journal.recordReaderProgress(start)
            assertTrue(device.push().isEmpty())
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun pastFinishPostsAnAttemptWithoutChangingALaterStart() = runTest {
        server("""{"status":"reading","startedAt":"${day.plusDays(2)}"}""").use { device ->
            device.journal.recordReaderProgress(start)
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, time + 1000))
            assertTrue(device.push().isEmpty())
            val post = device.calls.single { it.route == "POST books/2351/reading-attempts" }
            assertEquals("""{"startedOn":"$day","endedOn":"$day","outcome":"completed"}""", post.body)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun reopeningASingleDayReadFromHistoryStartsOneNewAttempt() = runTest {
        val prior = day.minusDays(1)
        var status = "read"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status","finishedAt":"$prior"}}"""
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history", "GET books/2351/sessions" -> """{"items":[],"total":0}"""
                "GET books/2351/reading-attempts" ->
                    """{"total":1,"items":[{"id":23,"bookId":2351,"startedOn":"$prior","endedOn":"$prior","outcome":"completed"}]}"""
                "POST books/2351/reading-attempts/start-reread" -> null.also { status = "rereading" }
                else -> error(call.route)
            }
        }.use { device ->
            device.pull()
            device.journal.recordReaderProgress(start.copy(percent = 0.02))
            assertTrue(device.push().isEmpty())
            assertTrue(device.push().isEmpty())
            assertEquals(1, device.calls.count { it.route.endsWith("start-reread") })
        }
    }

    @Test
    fun progressAcceptsTheServersStatusChangeWithoutRestoringIt() = runTest {
        for (status in listOf("on_hold", "skimmed", "abandoned", "want_to_read")) {
            var current = status
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$current"}}"""
                    "PUT reading-progress" -> {
                        current = "read"
                        """{"results":[{"fileId":2319,"status":"saved"}]}"""
                    }
                    else -> error(call.route)
                }
            }.use { device ->
                device.reader.put(row.copy(percent = 0.99))
                device.journal.recordReaderProgress(start)
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
                assertTrue(device.push().isEmpty())
                assertEquals(true, device.reader.getProgress(item)?.isFinished)
                assertTrue(device.calls.none { it.route.startsWith("PATCH") })
            }
        }
    }
}
