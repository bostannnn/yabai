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
            "PUT reading-progress" -> call.savedProgress()
            "POST books/2351/reading-attempts", "PATCH books/2351/status", "DELETE reading-progress/2319" -> null
            else -> error(call.route)
        }
    }

    @Test
    fun explicitReadAgainSurvivesRestartWithoutResettingAnyFile() = runTest {
        val name = java.util.UUID.randomUUID().toString()
        val comic = orbitItem(format = com.example.unifiedreader.core.model.FormatType.CBZ).copy(pageCount = 8)
        OrbitReadingDevice(name) { throw java.net.ConnectException() }.use { device ->
            device.credentials.save(device.session.copy(userId = 7))
            assertEquals(false, device.sync.requestReread(comic))
        }
        var state = "read"
        OrbitReadingDevice(name) { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$state"}}"""
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                "POST books/2351/reading-attempts/start-reread" -> null.also { state = "rereading" }
                "PUT reading-progress" -> call.savedProgress()
                else -> error(call.route)
            }
        }.use { device ->
            device.credentials.save(device.session.copy(userId = 7))
            device.reader.put(row.copy(locatorType = LocatorType.PAGE, page = 0, percent = 0.125))
            repeat(2) { assertTrue(device.sync.pushPendingProgress(listOf(comic)).isEmpty()) }
            assertEquals("""{"resetProgress":false}""", device.calls.single { it.route.endsWith("start-reread") }.body)
            assertEquals(0, device.reader.getProgress(comic)?.page)
        }
    }

    @Test
    fun queuedReadAgainFollowsAMergedBook() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val target = orbitItem(42, 43)
            device.rows.requestAgain(device.session, item)
            val card = com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry(target, null, null, null, null)
            val plan = OrbitPlan(setOf(target.id), emptySet(), emptySet(), mapOf(item.id to target))
            device.reader.reconcileFiles(listOf(card), mapOf(item.id to item), device.session, plan, device.rows)
            assertEquals(setOf(target.id), device.rows.rereads().keys)
        }
    }

    @Test
    fun detachedPredictionWithoutReceiptCannotCreateHistory() = runTest {
        server("""{"status":"on_hold"}""").use { device ->
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.98, null, true, time))
            assertTrue(device.push().isEmpty())
            assertTrue(device.calls.all { it.route.startsWith("GET") })
        }
    }

    @Test
    fun detachedFinishPreservesHistoryWithoutPatchingHold() = runTest {
        server("""{"status":"on_hold"}""").use { device ->
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, time))
            device.markEnteredDate(item.id)
            repeat(2) { assertTrue(device.push().isEmpty()) }
            val post = device.calls.single { it.route == "POST books/2351/reading-attempts" }
            assertEquals("completed", post.json.getValue("outcome").jsonPrimitive.content)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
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
    fun startWaitsForServerAndCannotReopenAReadBook() = runTest {
        server("""{"status":"unread"}""").use { device ->
            device.journal.recordReaderProgress(start)
            assertTrue(device.push().isEmpty())
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
            assertTrue(device.rows.snapshot().getValue(item.id).pending)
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
            device.markEnteredDate(item.id)
            assertTrue(device.push().isEmpty())
            val post = device.calls.single { it.route == "POST books/2351/reading-attempts" }
            assertEquals("""{"startedOn":"$day","endedOn":"$day","outcome":"completed"}""", post.body)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun lowPositionAfterAFinishNeverRequestsReread() = runTest {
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
            assertEquals(0, device.calls.count { it.route.endsWith("start-reread") })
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
                        call.savedProgress()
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

internal suspend fun OrbitReadingDevice.markEnteredDate(id: String) {
    val event = rows.snapshot().getValue(id).events.filter {
        it.eventType == com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
    }.maxBy { it.occurredAtEpochMillis }
    rows.mark(event, ENTERED_FINISH_DATE)
}
