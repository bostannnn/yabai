package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import com.example.unifiedreader.journal.JournalReadingSessionInput
import io.ktor.http.HttpStatusCode
import java.time.Instant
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
class BookOrbitRecoveryTest {
    private val start = Instant.parse("2025-03-13T10:00:00Z").toEpochMilli()
    private val day = start.localDay()
    private val attempts = mutableMapOf<Int, String>()
    private val sessions = mutableMapOf<Int, String>()
    private var later = false
    private var truncate = false
    private var interrupt = false
    private var rating = "null"
    private var note = "null"
    private var position = ""
    private var status = """{"status":"reading"}"""

    private fun server(call: OrbitCall): String? = when (call.route) {
        "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
        "GET auth/me" -> fixture("auth-me")
        "GET libraries" -> fixture("libraries")
        "POST books/query" -> page(0, 1, card(42).dropLast(1) + ""","readingProgress":98,"readStatus":$status}""")
        "GET books/1", "GET books/2" -> throw OrbitHttpFailure(HttpStatusCode.NotFound,
            """{"errorCode":"BOOK_MERGED","errorMeta":{"targetBookId":42}}""")
        "GET books/42" -> """{"id":42,"readStatus":$status,"personalNote":$note,"ratingExact":$rating}"""
        "GET books/42/sessions" -> """{"total":${sessions.size},"items":[${sessions.values.joinToString()}]}"""
        else -> readingResponse(call)
    }

    private fun readingResponse(call: OrbitCall): String? = when (call.route) {
        "GET reading-progress" -> """{"items":[$position]}"""
        "GET reading-history" -> """{"items":[],"total":0}"""
        "GET reading-timeline/days" -> if (sessions.isEmpty()) """{"days":[]}""" else
            """{"days":[{"sittings":[{"bookId":42,"sessions":[${sessions.values.joinToString()}]}]}]}"""
        "GET books/42/reading-attempts" -> {
            if (truncate && attempts.isNotEmpty()) {
                truncate = false
                """{"total":1,"items":[]}"""
            } else """{"total":${attempts.size},"items":[${attempts.values.joinToString()}]}"""
        }
        "PUT reading-progress" -> {
            val write = call.json.getValue("writes").jsonArray.single().jsonObject
            assertEquals("3058", write["fileId"].toString())
            assertFalse("text" in write)
            assertEquals(98.0, write.getValue("percentage").toString().toDouble(), 0.00001)
            val date = if (later) day.plusDays(1) else day
            val time = Instant.ofEpochMilli(start + 86_400_000L)
            status = """{"status":"read","finishedAt":"$date","updatedAt":"$time"}"""
            attempts[10] = """{"id":10,"bookId":42,"outcome":"completed","startedOn":"$day","endedOn":"$date"}"""
            position = """{"fileId":3058,"percentage":98,"updatedAt":"$time"}"""
            """{"results":[{"fileId":3058,"status":"saved","progress":$position}]}"""
        }
        else -> change(call)
    }

    private fun change(call: OrbitCall): String? {
        when (call.route) {
            "POST books/42/reading-attempts/start-reread" -> status = """{"status":"rereading"}"""
            "PATCH books/42/personal-rating" -> rating = call.json["rating"].toString()
            "PATCH books/42/personal-note" -> note = call.json["note"].toString()
            "DELETE books/42/reading-attempts/10" -> attempts.remove(10)
            "POST books/42/reading-attempts" -> {
                if (interrupt) {
                    interrupt = false
                    throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
                }
                val id = 100 + attempts.size
                attempts[id] = call.body.dropLast(1) + ""","id":$id,"bookId":42}"""
            }
            "POST books/files/3058/sessions" -> {
                val id = 200 + sessions.size
                sessions[id] = kotlinx.serialization.json.JsonObject(call.json - "sessionId").toString().dropLast(1) +
                    ""","id":$id,"bookId":42,"bookFileId":3058}"""
            }
            else -> error(call.route)
        }
        return null
    }

    private suspend fun OrbitReadingDevice.read(id: Long, number: Int) {
        val item = orbitItem(id, if (id == 42L) 3058 else id)
        val time = start + number * 120_000L
        journal.recordReaderProgress(JournalProgressInput(item, null, 0.01, null, false, time))
        journal.recordReadingSession(JournalReadingSessionInput(item, time, time + 20_000, syncState = SyncState.DIRTY))
        journal.recordReaderProgress(JournalProgressInput(item, null, 0.98, null, true, time + 20_000))
        reader.put(ReaderProgressSnapshot(item.id, LocatorType.CFI, percent = 0.98, cfi = if (id == 42L) null else "epubcfi(/2)",
            syncState = SyncState.DIRTY, updatedAtEpochMillis = time + 20_000))
    }

    @Test
    fun automaticAttemptWithMatchingServerDateIsNotProofOfOwnership() = runTest {
        later = true
        OrbitReadingDevice(::server).use { device ->
            device.read(42, 0)
            val item = orbitItem(42, 3058)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            val finish = device.rows.snapshot().values.single().events.single { it.eventType == FINISHED }
            assertEquals(SyncState.CLEAN, finish.syncState)
            assertEquals("superseded", finish.remoteEventId)
            assertTrue(device.push(item).isEmpty())
            device.refresh()
            val pulled = device.rows.snapshot().getValue(item.id).events.single { it.eventType == FINISHED }
            assertEquals(day.plusDays(1), pulled.occurredAtEpochMillis.localDay())
            assertEquals("10", pulled.remoteEventId)
            assertTrue(device.calls.none { it.route.startsWith("DELETE") || it.route == "POST books/42/reading-attempts" })
        }
    }

    @Test
    fun legacyInferredRepairIdDoesNotAuthorizeDeleteOrReplacement() = runTest {
        val item = orbitItem(42, 3058)
        val laterDay = day.plusDays(1)
        attempts[10] = """{"id":10,"bookId":42,"outcome":"completed","endedOn":"$laterDay"}"""
        status = """{"status":"read","finishedAt":"$laterDay"}"""
        OrbitReadingDevice(::server).use { device ->
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, start))
            val finish = device.rows.snapshot().getValue(item.id).events.single { it.eventType == FINISHED }
            device.rows.mark(finish, "repair:10:")
            assertTrue(device.push(item).isEmpty())
            assertTrue(device.calls.all { it.route.startsWith("GET") })
            assertEquals(setOf(10), attempts.keys)
        }
    }

    @Test
    fun annotationOnlyMergePreservesMarkAndNoteWithoutUploads() = runTest {
        OrbitReadingDevice(::server).use { device ->
            val dao = device.db.annotationDao()
            val mark = AnnotationEntity(
                id = java.util.UUID.randomUUID().toString(), itemId = 1L.localKey(), sourceType = orbit.name,
                libraryId = "old", kind = "highlight", cfi = null, locatorJson = "{}", text = "sample", note = "memo",
                color = "blue", style = "highlight", chapterTitle = null, progression = 0.2, createdAtEpochMillis = 1,
                updatedAtEpochMillis = 1, remoteId = null, remoteUpdatedAtEpochMillis = null, syncState = null,
                deletedAtEpochMillis = null,
            )
            val existing = mark.copy(id = java.util.UUID.randomUUID().toString(), itemId = 42L.localKey())
            val kept = ReaderProgressSnapshot(mark.itemId, LocatorType.PERCENT, percent = 0.3, syncState = SyncState.LOCAL_ONLY)
            device.reader.put(kept)
            dao.upsert(mark)
            dao.upsert(existing)
            assertTrue(device.rows.snapshot().isEmpty())
            device.refresh()
            val target = device.item()
            val claimed = mark.copy(owner = device.session.listOwner, syncState = "DIRTY", libraryId = target.libraryId)
            assertEquals(claimed.copy(itemId = target.id), dao.findById(mark.id, device.session.listOwner))
            assertEquals(kept, device.reader.getProgress(orbitItem(1)))
            assertEquals(claimed.copy(id = existing.id, itemId = target.id), dao.findById(existing.id, device.session.listOwner))
            assertEquals(listOf(target.id), dao.forOwner(orbit.name, device.session.listOwner).map { it.itemId }.distinct())
            assertTrue(device.calls.none { !it.route.startsWith("GET") && it.route != "POST books/query" })
        }
    }

    @Test
    fun firstRefreshMergesTwoOldBooksBeforeAnyUpload() = runTest {
        OrbitReadingDevice(::server).use { device ->
            device.read(1, 0)
            device.markEnteredDate(1L.localKey())
            device.read(2, 1)
            device.journal.saveJournalEntry(orbitItem(1, 1), 7, "")
            device.journal.saveJournalEntry(orbitItem(2, 2), null, "memo")
            device.refresh()
            val routes = device.calls.map { it.route }
            assertTrue(listOf(1, 2).all { routes.indexOf("GET books/$it") in 0 until routes.indexOf("PUT reading-progress") })
            assertEquals(setOf(42L.localKey()), device.rows.snapshot().keys)
            assertEquals(setOf(42L.localKey()), device.reader.progressByItemIdFlow.value.keys)
            assertEquals("3.5", rating)
            assertEquals("memo", note.trim('"'))
            device.refresh()
            val result = device.rows.snapshot().values.single()
            assertFalse(result.pending)
            assertEquals(2, result.events.count { it.eventType == FINISHED })
            assertEquals(2, result.sessions.size)
            assertEquals(2, device.calls.count { it.route == "POST books/files/3058/sessions" })
            assertEquals(1, device.calls.count { it.route == "PUT reading-progress" })
        }
    }

    @Test
    fun interruptedUploadAndTwoSameDayRereadsRebuildExactlyOnce() = runTest {
        truncate = true
        interrupt = true
        OrbitReadingDevice(::server).use { device ->
            repeat(3) {
                device.read(42, it)
                if (it < 2) device.markEnteredDate(42L.localKey())
            }
            repeat(2) {
                assertTrue(runSuspendCatching { device.refresh() }.isFailure)
                assertTrue(device.rows.snapshot().values.single().events.any {
                    it.eventType == FINISHED && it.syncState == SyncState.DIRTY
                })
            }
            device.refresh()
            assertEquals(0, device.calls.count { it.route.startsWith("DELETE") })
            assertEquals(1, device.calls.count { it.route.startsWith("PUT") })
            assertEquals(3, attempts.size)
            val result = device.rows.snapshot().values.single()
            assertFalse(result.pending)
            OrbitReadingDevice(::server).use { other ->
                other.refresh()
                val restored = other.rows.snapshot().values.single()
                val finishes = restored.events.filter { it.eventType == FINISHED }
                assertEquals(3, finishes.size)
                assertEquals(3, finishes.map { it.remoteEventId }.distinct().size)
                assertTrue(finishes.all { it.occurredAtEpochMillis.localDay() == day })
                assertEquals(setOf("200", "201", "202"), restored.sessions.map { it.remoteSessionId }.toSet())
                assertEquals(result.sessions.map { it.remoteSessionId }, restored.sessions.map { it.remoteSessionId })
                other.refresh()
                assertEquals(restored, other.rows.snapshot().values.single())
            }
        }
    }

    @Test
    fun mergeNeverDeletesFailedPositionWhenTargetHoldsDifferentValue() = runTest {
        OrbitReadingDevice(::server).use { device ->
            val old = orbitItem(1)
            val target = orbitItem(42, 3058)
            val failed = ReaderProgressSnapshot(old.id, LocatorType.PERCENT, percent = 0.3,
                syncState = SyncState.FAILED, updatedAtEpochMillis = start)
            device.reader.put(failed)
            val other = orbitItem(2)
            val dirty = failed.copy(itemId = other.id, syncState = SyncState.DIRTY)
            device.reader.put(dirty)
            val kept = failed.copy(itemId = target.id, percent = 0.7, syncState = SyncState.LOCAL_ONLY)
            device.reader.put(kept)
            device.refresh()
            assertEquals(failed, device.reader.getProgress(old))
            assertEquals(dirty, device.reader.getProgress(other))
            assertEquals(kept, device.reader.getProgress(target))
            assertTrue(device.calls.none { it.route.startsWith("PUT") })
        }
    }
}
