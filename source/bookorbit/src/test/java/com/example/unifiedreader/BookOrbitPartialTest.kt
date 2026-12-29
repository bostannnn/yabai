package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalReadingSessionInput
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitPartialTest {
    private val first = orbitItem(1, 11)
    private val second = orbitItem(2, 22)
    private val row = ReaderProgressSnapshot(first.id, LocatorType.CFI, cfi = "epubcfi(/2)", percent = 0.3,
        syncState = SyncState.DIRTY)
    private var cards = listOf(card(1).replace("3058", "11"), card(2).replace("3058", "22"))
    private var reject = false
    private var session = ""

    private fun answer(call: OrbitCall): String? = when (call.route) {
        "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
        "GET auth/me" -> fixture("auth-me")
        "GET libraries" -> fixture("libraries")
        "POST books/query" -> page(0, cards.size, cards.joinToString())
        "GET books/1" -> if (cards.size == 1) throw OrbitHttpFailure(HttpStatusCode.ServiceUnavailable)
            else """{"id":1,"personalNote":"remote"}"""
        "GET books/2" -> """{"id":2}"""
        else -> readingResponse(call)
    }

    private fun readingResponse(call: OrbitCall): String? = when (call.route) {
        "GET reading-history", "GET reading-progress", "GET books/1/reading-attempts" -> """{"items":[],"total":0}"""
        "GET reading-timeline/days" -> """{"days":[]}"""
        "GET books/1/sessions" -> """{"items":[$session],"total":1}"""
        "POST books/files/33/sessions" -> null.also {
            session = kotlinx.serialization.json.JsonObject(call.json - "sessionId").toString().dropLast(1) + ""","id":9}"""
        }
        "PUT reading-progress" -> {
            val writes = call.json.getValue("writes").jsonArray
            if (reject && writes.any { it.jsonObject["fileId"].toString() == "11" }) throw OrbitHttpFailure(HttpStatusCode.BadRequest)
            val file = writes.single().jsonObject["fileId"]
            """{"results":[{"fileId":$file,"status":"saved"}]}"""
        }
        else -> error(call.route)
    }

    @Test
    fun oneBadFileKeepsItsPositionButOtherBooksAndThePullProceed() = runTest {
        reject = true
        OrbitReadingDevice(::answer).use { device ->
            device.reader.put(row)
            device.reader.put(row.copy(itemId = second.id))
            assertTrue(runSuspendCatching { device.refresh() }.isFailure)
            assertEquals(row, device.reader.getProgress(first))
            assertEquals(SyncState.CLEAN, device.reader.getProgress(second)?.syncState)
            assertEquals("remote", device.rows.snapshot()[first.id]?.entry?.reviewText)
        }
    }

    @Test
    fun rejectedSittingStaysPendingEvenWithAnOverlappingRemoteRow() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "POST books/files/11/sessions" -> throw OrbitHttpFailure(HttpStatusCode.NotFound)
                "GET reading-timeline/days" -> """{"days":[{"sittings":[{"bookId":1,"sessions":[
                    {"id":5,"startedAt":"1970-01-01T00:00:20Z","endedAt":"1970-01-01T00:00:50Z","durationSeconds":30}
                ]}]}]}"""
                else -> answer(call)
            }
        }.use { device ->
            device.journal.recordReadingSession(JournalReadingSessionInput(first, 1_000, 30_000, syncState = SyncState.DIRTY))
            val saved = device.rows.snapshot().getValue(first.id).sessions.single()
            assertTrue(runSuspendCatching { device.refresh() }.isFailure)
            val after = device.rows.snapshot().getValue(first.id)
            assertEquals(saved, after.sessions.single())
            assertEquals("remote", after.entry?.reviewText)
        }
    }

    @Test
    fun hiddenLibraryUploadsPercentageAndSittingToReplacementFile() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.refresh()
            device.reader.put(row)
            device.journal.recordReadingSession(JournalReadingSessionInput(first, 1_000, 30_000, syncState = SyncState.DIRTY))
            cards = listOf(card(1, format = "pdf").replace("3058", "33"), card(2, library = 3))
            val current = device.session
            device.credentials.save(current.copy(librarySync = current.librarySync.copy(ids = setOf(orbit.remoteLibraryId("3")))))
            device.refresh()
            assertEquals(second.id, device.item().id)
            val write = device.calls.single { it.route.startsWith("PUT") }.json.getValue("writes").jsonArray.single().jsonObject
            assertFalse("text" in write)
            assertEquals("33", write["fileId"].toString())
            assertEquals("30.0", write["percentage"].toString())
            assertEquals("9", device.rows.snapshot()[first.id]?.sessions?.single()?.remoteSessionId)
        }
    }

    @Test
    fun uncertainAbsenceKeepsCatalogueAndPendingRows() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.refresh()
            device.reader.put(row)
            device.journal.saveJournalEntry(first, 8, "draft")
            cards = cards.drop(1)
            assertTrue(runSuspendCatching { device.refresh() }.isFailure)
            assertEquals(row, device.reader.getProgress(first))
            assertTrue(device.rows.snapshot().getValue(first.id).pending)
            assertTrue(device.writer.rows.items.any { it.id == first.id })
            assertTrue(device.calls.none { it.route.startsWith("PUT") || it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun partialDuplicateAndForeignAttemptsNeverProveRemoval() = runTest {
        fun attempt(id: Long, book: Long = 1) =
            """{"id":$id,"bookId":$book,"outcome":"completed","endedOn":"2025-01-02"}"""
        var listed = listOf(attempt(1))
        var total: Int? = 1
        var history = listOf(attempt(9))
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET reading-history" -> """{"items":[${history.joinToString()}],"total":${history.size}}"""
                "GET reading-timeline/days" -> """{"days":[]}"""
                "GET books/1" -> """{"id":1}"""
                "GET books/1/reading-attempts" -> """{"items":[${listed.joinToString()}],"total":$total}"""
                else -> error(call.route)
            }
        }.use { device ->
            suspend fun events() = device.rows.snapshot().getValue(first.id).events.map { it.remoteEventId }.toSet()
            device.pull(first, timeline = true)
            assertEquals(setOf("1"), events())
            listed = listOf(attempt(2))
            total = 2
            device.pull(first, timeline = true)
            assertEquals(setOf("1", "2"), events())
            listed = listOf(attempt(5))
            total = null
            device.pull(first, timeline = true)
            assertEquals(setOf("1", "2", "5"), events())
            listed = listOf(attempt(3), attempt(3), attempt(4, 2))
            total = 3
            device.pull(first, timeline = true)
            assertEquals(setOf("1", "2", "5"), events())
            history = listOf(attempt(9), attempt(9, 2))
            assertTrue(runSuspendCatching { device.pull(first, timeline = true) }.isFailure)
            assertEquals(setOf("1", "2", "5"), events())
        }
    }
}
