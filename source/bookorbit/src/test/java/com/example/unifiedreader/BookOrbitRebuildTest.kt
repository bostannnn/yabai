package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingSessionInput
import java.time.Instant
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitRebuildTest {
    private val start = Instant.parse("2025-03-13T06:17:59Z").toEpochMilli()
    private val day = start.localDay()
    private val time = Instant.ofEpochMilli(start + 11_000)
    private val upload = time.plusSeconds(3600)
    private var percentage = "0"
    private var status = """{"status":"unread"}"""
    private var position = ""
    private var rating = "null"
    private var note = "null"
    private var sitting = ""
    private var attempt = ""

    private fun server(call: OrbitCall): String? = when (call.route) {
        "GET app-info" -> """{"version":"3.14.0"}"""
        "GET auth/me" -> fixture("auth-me")
        "GET libraries" -> fixture("libraries")
        "POST books/query" -> {
            val card = card(2351).dropLast(1) + ""","readingProgress":$percentage,"readStatus":$status,"ratingExact":$rating}"""
            page(0, 1, card)
        }
        "GET books/2351" -> """{"id":2351,"readStatus":$status,"ratingExact":$rating,"personalNote":$note}"""
        "PUT reading-progress" -> {
            val write = call.json.getValue("writes").jsonArray.single().jsonObject
            percentage = write.getValue("percentage").jsonPrimitive.content
            position = """{"fileId":3058,"percentage":$percentage,"updatedAt":"$upload"}"""
            if (percentage.toDouble() >= 98) {
                status = """{"status":"read","startedAt":"$day","finishedAt":"$day","updatedAt":"$upload"}"""
                attempt = """{"id":23,"bookId":2351,"startedOn":"$day","endedOn":"$day","outcome":"completed"}"""
            }
            """{"results":[{"fileId":3058,"status":"saved","progress":$position}]}"""
        }
        else -> journal(call)
    }

    private fun journal(call: OrbitCall): String? = when (call.route) {
        "GET user-statistics/session-timeline" -> """{"items":[]}"""
        "GET reading-progress" -> """{"items":[$position]}"""
        "PATCH books/2351/personal-rating" -> null.also { rating = call.json["rating"].toString() }
        "PATCH books/2351/personal-note" -> null.also { note = call.json["note"].toString() }
        "POST books/files/3058/sessions" -> null.also {
            sitting = JsonObject(call.json - "sessionId").toString().dropLast(1) + ""","id":10,"bookFileId":3058}"""
        }
        "GET books/2351/sessions" -> """{"total":${sitting.countRows()},"items":[$sitting]}"""
        "GET reading-history", "GET books/2351/reading-attempts" -> """{"total":${attempt.countRows()},"items":[$attempt]}"""
        else -> error(call.route)
    }

    private fun String.countRows() = if (isEmpty()) 0 else 1

    @Test
    fun clearingARatingSurvivesThePreUploadCatalogCard() = runTest {
        rating = "3.5"
        OrbitReadingDevice(::server).use { device ->
            device.refresh()
            val item = device.item()
            assertEquals(7, device.rows.snapshot().getValue(item.id).entry?.rating)
            device.journal.saveJournalEntry(item, null, "")
            device.refresh()
            assertEquals("null", rating)
            assertTrue(device.rows.snapshot()[item.id]?.entry == null)
            assertTrue(device.calls.none { it.route.endsWith("personal-note") })
        }
    }

    @Test
    fun finishedDeviceRebuildsFromServerAloneAndSecondPullIsIdentical() = runTest {
        OrbitReadingDevice(::server).use { a ->
            a.refresh()
            val item = a.item()
            a.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.99, syncState = SyncState.DIRTY,
                updatedAtEpochMillis = time.toEpochMilli()))
            a.journal.recordReaderProgress(JournalProgressInput(item, null, 0.99, null, true, time.toEpochMilli()))
            a.journal.recordReadingSession(
                JournalReadingSessionInput(item, start, time.toEpochMilli(), toPercent = 0.99, syncState = SyncState.DIRTY),
            )
            a.journal.saveJournalEntry(item, 7, "memo")
            a.refresh()
            assertTrue(a.calls.none { it.route.endsWith("/status") })
            val written = a.rows.snapshot().getValue(item.id)
            assertEquals("23", written.events.single { it.remoteEventId?.toLongOrNull() != null }.remoteEventId)
            assertEquals(time.toEpochMilli(), written.events.maxOf { it.occurredAtEpochMillis })
            assertEquals("10", written.sessions.single().remoteSessionId)
            assertEquals(7, written.entry?.rating)
            assertEquals("memo", written.entry?.reviewText)
            OrbitReadingDevice(::server).use { b ->
                assertTrue(b.rows.snapshot().isEmpty())
                b.refresh()
                val restored = b.rows.snapshot().getValue(item.id)
                val session = restored.sessions.single()
                assertEquals(written.copy(sessions = written.sessions.map { it.copy(id = session.id) }), restored)
                assertEquals(a.reader.getProgress(item), b.reader.getProgress(item))
                assertTrue(checkNotNull(b.reader.getProgress(item)).isFinished)
                b.refresh()
                assertEquals(restored, b.rows.snapshot().getValue(item.id))
                assertTrue(b.calls.none { !it.route.startsWith("GET") && it.route != "POST books/query" })
            }
        }
    }
}
