package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import io.ktor.http.HttpStatusCode
import java.time.Instant
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitFinishUploadTest {
    private val item = orbitItem(71, 72, FormatType.CBZ)
    private val put = "PUT reading-progress"
    private val patch = "PATCH books/71/status"
    private val attempts = "GET books/71/reading-attempts"
    private var status = """{"status":"unread"}"""
    private var position = ""
    private var attempt = ""
    private var failRead = false
    private var time = Instant.EPOCH
    private val day get() = time.toEpochMilli().localDay()

    private fun answer(call: OrbitCall): String? = when (call.route) {
        "GET books/71" -> """{"id":71,"readStatus":$status}"""
        "GET reading-progress" -> """{"items":[$position]}"""
        "GET reading-history" -> """{"items":[],"total":0}"""
        "GET reading-timeline/days" -> """{"days":[]}"""
        attempts -> """{"total":${if (attempt.isEmpty()) 0 else 1},"items":[$attempt]}"""
        put -> save(call)
        "DELETE reading-progress/72" -> null.also { position = "" }
        patch -> changeStatus(call)
        else -> error(call.route)
    }

    private fun save(call: OrbitCall): String {
        val write = call.json.getValue("writes").jsonArray.single().jsonObject
        assertEquals("100.0", write["percentage"].toString())
        val result = if (position.isEmpty()) "saved" else "superseded"
        position = """{"fileId":72,"percentage":100,"updatedAt":"${time.plusMillis(1)}"}"""
        if (attempt.isEmpty()) {
            status = read("auto")
            attempt = """{"id":28,"bookId":71,"startedOn":"$day","endedOn":"$day","outcome":"completed"}"""
        }
        return """{"results":[{"fileId":72,"status":"$result","progress":$position}]}"""
    }

    private fun read(source: String) =
        """{"status":"read","source":"$source","startedAt":"$day","finishedAt":"$day","updatedAt":"$time"}"""

    private fun changeStatus(call: OrbitCall): String {
        status = when (call.json.getValue("status").jsonPrimitive.content) {
            "unread" -> """{"status":"unread","source":"manual","updatedAt":"$time"}"""
            "read" -> {
                if (failRead) throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
                read("manual")
            }
            else -> error(call.route)
        }
        return status
    }

    private val OrbitReadingDevice.writes get() = calls.map { it.route }.filterNot { it.startsWith("GET ") }

    private suspend fun OrbitReadingDevice.mark(finished: Boolean) {
        calls.clear()
        val change = ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(reader), journal)
        assertTrue(change(item, markAsRead = finished).applied)
        time = Instant.ofEpochMilli(checkNotNull(reader.getProgress(item)).updatedAtEpochMillis)
    }

    private suspend fun OrbitReadingDevice.assertFinished() {
        val progress = checkNotNull(reader.getProgress(item))
        assertTrue(progress.isFinished)
        assertEquals(1.0, progress.percent)
        assertEquals(SyncState.CLEAN, progress.syncState)
        val event = rows.snapshot().getValue(item.id).events.single { it.eventType == FINISHED }
        assertEquals("28", event.remoteEventId)
        assertEquals(day, event.occurredAtEpochMillis.localDay())
        assertEquals(SyncState.CLEAN, event.syncState)
    }

    private suspend fun OrbitReadingDevice.finishThenReset() {
        mark(true)
        assertTrue(sync.pushPendingProgress(listOf(item)).isEmpty())
        assertEquals(listOf(put), writes)
        assertFinished()
        mark(false)
        assertTrue(sync.pushPendingProgress(listOf(item)).isEmpty())
        assertEquals(listOf("DELETE reading-progress/72", patch), writes)
        assertEquals("unread", calls.last().json.getValue("status").jsonPrimitive.content)
        assertNull(reader.getProgress(item))
    }

    @Test
    fun finishAfterUnreadReusesCompletedAttemptAndSurvivesPull() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.finishThenReset()
            device.mark(true)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(listOf(put, patch), device.writes)
            val receipt = device.calls.single { it.route == patch }.json
            assertEquals("read", receipt.getValue("status").jsonPrimitive.content)
            assertEquals(day.toString(), receipt.getValue("startedAt").jsonPrimitive.content)
            assertEquals(day.toString(), receipt.getValue("finishedAt").jsonPrimitive.content)
            val routes = device.calls.map { it.route }
            assertTrue("GET books/71" in routes.subList(routes.indexOf(put) + 1, routes.indexOf(patch)))
            assertTrue(routes.lastIndexOf(attempts) > routes.indexOf(patch))
            device.assertFinished()
            val progress = device.reader.getProgress(item)
            device.calls.clear()
            device.pull(item, timeline = true)
            assertTrue(device.calls.any { it.route == attempts })
            device.assertFinished()
            assertEquals(progress, device.reader.getProgress(item))
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertTrue(device.push(item).isEmpty())
            assertTrue(device.writes.isEmpty())
        }
    }

    @Test
    fun explicitFinishPatchesEveryNonReadStatusAndWaitsForRead() = runTest {
        for (state in listOf("on_hold", "abandoned", "skimmed", "rereading")) {
            position = ""
            status = """{"status":"$state"}"""
            var confirm = false
            OrbitReadingDevice { call ->
                when (call.route) {
                    put -> call.savedProgress()
                    patch -> if (confirm) changeStatus(call) else status
                    else -> answer(call)
                }
            }.use { device ->
                device.mark(true)
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isNotEmpty())
                assertEquals(SyncState.DIRTY, device.reader.getProgress(item)?.syncState)
                confirm = true
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
                assertEquals(listOf(put, patch, put, patch), device.writes)
                assertTrue(checkNotNull(device.reader.getProgress(item)).isFinished)
                assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            }
        }
    }

    @Test
    fun failedReadPatchKeepsFinishPendingUntilRetry() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.finishThenReset()
            device.mark(true)
            failRead = true
            assertEquals(1, device.sync.pushPendingProgress(listOf(item)).size)
            assertEquals(listOf(put, patch), device.writes)
            assertTrue(device.push(item).isEmpty())
            assertEquals(listOf(put, patch), device.writes)
            assertEquals(SyncState.DIRTY, device.reader.getProgress(item)?.syncState)
            val event = device.rows.snapshot().getValue(item.id).events.single { it.eventType == FINISHED }
            assertEquals(SyncState.DIRTY, event.syncState)
            failRead = false
            device.calls.clear()
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(1, device.writes.count { it == patch })
            device.assertFinished()
        }
    }
}
