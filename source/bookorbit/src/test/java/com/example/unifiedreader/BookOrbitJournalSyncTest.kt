package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSessionInput
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitJournalSyncTest {
    private val item = orbitItem()
    private val start = Instant.parse("2025-03-13T06:17:59Z").toEpochMilli()

    @Test
    fun setAsidePullWithoutStartDateKeepsAcknowledgedStart() = runTest {
        for (status in listOf("on_hold", "abandoned")) {
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status"}}"""
                    "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                    "GET books/2351/sessions", "GET reading-history" -> """{"total":0,"items":[]}"""
                    "GET user-statistics/session-timeline", "GET reading-progress" -> """{"items":[]}"""
                    else -> error(call.route)
                }
            }.use { device ->
                device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.4, null, false, start))
                val event = device.rows.snapshot().getValue(item.id).events.single()
                val saved = device.rows.mark(event, "status", clean = true)
                device.pull()
                assertEquals(listOf(saved), device.rows.snapshot()[item.id]?.events)
            }
        }
    }

    @Test
    fun shortSessionsAreAcknowledgedOnceAndOnlyCompleteListsRemoveThem() = runTest {
        var complete = false
        var listed = fixture("book-sessions")
        OrbitReadingDevice { call ->
            when (call.route) {
                "POST books/files/2319/sessions" -> null
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"total":0,"items":[]}"""
                "GET reading-progress" -> """{"items":[]}"""
                "GET books/2351/sessions" -> if (complete) listed else listed.replaceFirst("\"total\": 1", "\"total\": 2")
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"reading"}}"""
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                else -> error(call.route)
            }
        }.use { device ->
            device.journal.recordReadingSession(
                JournalReadingSessionInput(item, start, start + 11_000, syncState = SyncState.DIRTY),
            )
            device.journal.recordReadingSession(
                JournalReadingSessionInput(item, start + 12_000, start + 17_000, syncState = SyncState.DIRTY),
            )
            assertTrue(device.push().isEmpty())
            assertTrue(device.push().isEmpty())
            val writes = device.calls.filter { it.route.startsWith("POST") }
            assertEquals(2, writes.size)
            val sent = device.journal.getReadingSessionsForItem(item.id)
            assertEquals(1, sent.size)
            assertTrue(sent.all { it.syncState == SyncState.CLEAN && it.remoteSessionId == it.id })
            val first = writes.first().json
            assertEquals(sent.minBy { it.startedAtEpochMillis }.id, first.getValue("sessionId").jsonPrimitive.content)
            assertEquals("android", first.getValue("source").jsonPrimitive.content)
            assertEquals("11", first["durationSeconds"].toString())
            assertEquals("2025-03-13T06:17:59Z", first.getValue("startedAt").jsonPrimitive.content)
            assertEquals("2025-03-13T06:18:10Z", first.getValue("endedAt").jsonPrimitive.content)
            val long = sent.first().copy(id = "s".repeat(90))
            assertEquals(64, long.orbitWrite().sessionId.length)
            assertEquals("c345d593a98265706351c04b28068b2d71abbe11453996608334b4166db3e74e", long.orbitWrite().sessionId)
            val client = long.copy(remoteSessionId = long.orbitWrite().sessionId)
            val numeric = item.orbitSessions(listOf(com.example.unifiedreader.data.bookorbit.BookOrbitSession(
                id = 10, bookId = item.bookId, startedAt = long.orbitWrite().startedAt,
                endedAt = long.orbitWrite().endedAt, durationSeconds = 11,
            )), listOf(client)).single()
            assertEquals(client.id, numeric.id)
            assertEquals("10", numeric.remoteSessionId)
            assertTrue(runSuspendCatching { device.pull() }.isFailure)
            assertEquals(sent, device.journal.getReadingSessionsForItem(item.id))
            complete = true
            device.pull()
            val echo = device.journal.getReadingSessionsForItem(item.id).single()
            assertEquals("10", echo.remoteSessionId)
            assertEquals(10_000L, echo.durationMillis)
            listed = """{"total":0,"items":[]}"""
            device.pull()
            assertTrue(device.journal.getReadingSessionsForItem(item.id).isEmpty())
        }
    }

    @Test
    fun enteredDateIsSentOnceAndPageTurnDoesNotRequestReread() = runTest {
        val midnight = Instant.parse("2025-03-13T00:01:00Z").toEpochMilli()
        assertEquals(LocalDate.parse("2025-03-12"), midnight.localDay(ZoneId.of("America/New_York")))
        assertEquals(LocalDate.parse("2025-03-13"), midnight.localDay(ZoneId.of("Asia/Tokyo")))
        var status = "reading"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"$status"}}"""
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                "POST books/2351/reading-attempts" -> null.also { status = "read" }
                "POST books/2351/reading-attempts/start-reread" -> null.also { status = "rereading" }
                else -> error(call.route)
            }
        }.use { device ->
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, midnight))
            device.markEnteredDate(item.id)
            assertTrue(device.push().isEmpty())
            assertEquals(SyncState.DIRTY, device.rows.snapshot().getValue(item.id).events.single().syncState)
            val post = device.calls.single { it.route == "POST books/2351/reading-attempts" }
            assertEquals(midnight.localDay().toString(), post.json.getValue("endedOn").jsonPrimitive.content)
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.02, null, false, midnight + 1000))
            assertTrue(device.push().isEmpty())
            assertTrue(device.push().isEmpty())
            assertEquals(0, device.calls.count { it.route.endsWith("start-reread") })
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
            assertEquals(1, device.calls.count { it.route == "POST books/2351/reading-attempts" })
        }
    }

    @Test
    fun remoteHalfStarAndNoteAreIndependent() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"rating":4,"ratingExact":3.5,"personalNote":"memo"}"""
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"total":0,"items":[]}"""
                "PATCH books/2351/personal-note", "PATCH books/2351/personal-rating" -> null
                else -> error(call.route)
            }
        }.use { device ->
            device.pull()
            val row = checkNotNull(device.rows.snapshot()[item.id]?.entry)
            assertEquals(7, row.rating)
            assertEquals("memo", row.reviewText)
            device.journal.saveJournalEntry(item, row.rating, "edited")
            assertTrue(device.push().isEmpty())
            assertFalse(device.calls.any { it.route.endsWith("rating") })
            device.journal.saveJournalEntry(item, 9, "edited")
            assertTrue(device.push().isEmpty())
            assertEquals("""{"rating":4.5}""", device.calls.single { it.route.endsWith("rating") }.body)
            assertEquals(1, device.calls.count { it.route.endsWith("note") })
        }
    }

    @Test
    fun truncatedTimelineFallsBackToCompleteBookSessions() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"total":0,"items":[]}"""
                "GET reading-timeline/days" -> """{"days":[{"sittings":[],"more":{"count":1}}]}"""
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"reading"}}"""
                "GET reading-progress" -> """{"items":[]}"""
                "GET books/2351/sessions" -> fixture("book-sessions")
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                else -> error(call.route)
            }
        }.use { device ->
            device.pull(timeline = true)
            assertEquals("10", device.rows.snapshot().getValue(item.id).sessions.single().remoteSessionId)
            assertEquals(1, device.calls.count { it.route.endsWith("sessions") })
        }
    }

    @Test
    fun recordedTimelineAndAttemptsRebuildWithoutPerBookSessions() = runTest {
        val book = orbitItem(3090, 3058)
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> if ("offset=0" in call.query) fixture("reading-history")
                else """{"offset":3,"total":8,"items":[{"id":4,"bookId":1},{"id":5,"bookId":1},{"id":6,"bookId":1},""" +
                    """{"id":7,"bookId":1},{"id":8,"bookId":1}]}"""
                "GET reading-timeline/days" -> if ("cursor=" in call.query) """{"days":[]}""" else fixture("reading-timeline-days")
                "GET books/3090" -> """{"id":3090}"""
                "GET books/3090/reading-attempts" -> fixture("reading-attempts").replace("5069", "3090")
                else -> error(call.route)
            }
        }.use { device ->
            device.pull(book, timeline = true)
            val snapshot = device.rows.snapshot().getValue(book.id)
            assertEquals("127", snapshot.sessions.single().remoteSessionId)
            val finished = snapshot.events.filter { it.eventType == JournalReadingEventType.FINISHED }
            assertEquals(setOf("23", "25"), finished.map { it.remoteEventId }.toSet())
            assertEquals(2, device.calls.count { it.route.endsWith("days") })
            assertEquals(2, device.calls.count { it.route.endsWith("history") && "limit=200" in it.query })
            assertFalse(device.calls.any { it.route.endsWith("sessions") })
        }
    }
}
