package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingSessionInput
import com.example.unifiedreader.journal.toItemRef
import io.ktor.http.HttpStatusCode
import java.time.Instant
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitConflictTest {
    private val item = orbitItem()
    private val time = Instant.parse("2025-03-13T10:00:00Z").toEpochMilli()
    private val local = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.4,
        syncState = SyncState.DIRTY, updatedAtEpochMillis = time)

    @Test
    fun pageTurnSurvivesFirstPutThenExplicitRejectionWinsWithinThirtySeconds() = runTest {
        lateinit var device: OrbitReadingDevice
        var puts = 0
        var reset = false
        var edited = false
        val later = Instant.ofEpochMilli(time + 10_000)
        val echo = """{"fileId":2319,"percentage":40,"updatedAt":"$later"}"""
        device = OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> when {
                    reset -> """{"id":2351,"readStatus":{"status":"unread","updatedAt":"${later.plusSeconds(60)}"}}"""
                    edited -> """{"id":2351,"ratingExact":null,"personalNote":null,"personalNoteUpdatedAt":"2099-01-01T00:00:00Z"}"""
                    else -> """{"id":2351,"ratingExact":3.5,"personalNote":"old"}"""
                }
                "GET reading-history" -> """{"items":[],"total":0}"""
                "GET reading-timeline/days" -> """{"days":[]}"""
                "GET reading-progress" -> """{"items":[$echo]}"""
                "PUT reading-progress" -> {
                    if (++puts == 1) {
                        device.reader.put(local.copy(percent = 0.45, updatedAtEpochMillis = time + 1))
                        """{"results":[{"fileId":2319,"status":"saved","progress":$echo}]}"""
                    } else {
                        val stamp = Instant.ofEpochMilli(time + 30_000)
                        val winner = """{"fileId":2319,"percentage":40,"updatedAt":"$stamp"}"""
                        """{"results":[{"fileId":2319,"status":"superseded","progress":$winner}]}"""
                    }
                }
                else -> error(call.route)
            }
        }
        device.use {
            device.pull(timeline = true)
            device.journal.saveJournalEntry(item, 9, "draft")
            device.reader.put(local)
            device.sync.pushPendingProgress(listOf(item))
            device.sync.syncItem(item)
            assertEquals(2, puts)
            assertEquals(0.4, device.reader.getProgress(item)?.percent)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            edited = true
            assertTrue(device.push().isEmpty())
            val entry = checkNotNull(device.rows.snapshot().values.single().entry)
            assertNull(entry.rating)
            assertEquals("", entry.reviewText)
            assertEquals(SyncState.CLEAN, entry.syncState)
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.45, null, false, time))
            reset = true
            device.sync.syncItem(item)
            device.push()
            assertNull(device.reader.getProgress(item))
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
        }
    }

    @Test
    fun ownEchoRetryIsAcceptedUnlessAnotherDeviceIntervenes() = runTest {
        val later = Instant.ofEpochMilli(time + 600_000)
        val echo = """{"fileId":2319,"percentage":40,"updatedAt":"$later"}"""
        var puts = 0
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351}"""
                "GET reading-progress" -> """{"items":[$echo]}"""
                "PUT reading-progress" -> {
                    val result = if (++puts == 2) "superseded" else "saved"
                    val stored = if (puts == 3) {
                        assertTrue(call.body.contains(later.plusMillis(1).toString()))
                        """{"fileId":2319,"percentage":45,"updatedAt":"${later.plusMillis(2)}"}"""
                    } else echo
                    """{"results":[{"fileId":2319,"status":"$result","progress":$stored}]}"""
                }
                else -> error(call.route)
            }
        }.use { device ->
            device.reader.put(local)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            val turn = local.copy(percent = 0.45, updatedAtEpochMillis = time + 1)
            device.reader.put(turn)
            device.sync.syncItem(item)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            assertEquals(0.45, device.reader.getProgress(item)?.percent)
            assertEquals(3, puts)
        }
    }

    @Test
    fun newerFinishWinsAgainstResetAndResetRetryDoesNotDeleteTwice() = runTest {
        var newer = true
        var deleted = false
        var patches = 0
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> if (newer) """{"id":2351,"readStatus":{"status":"read","updatedAt":"2025-03-14T00:00:00Z"}}"""
                    else """{"id":2351,"readStatus":{"status":"reading"}}"""
                "GET reading-progress" -> if (deleted || newer) """{"items":[]}"""
                    else """{"items":[{"fileId":2319,"percentage":20,"updatedAt":"2025-03-12T00:00:00Z"}]}"""
                "DELETE reading-progress/2319" -> null.also { deleted = true }
                "PATCH books/2351/status" -> {
                    if (++patches == 1) throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
                    null
                }
                else -> error(call.route)
            }
        }.use { device ->
            val reset = local.copy(isExplicitUnreadReset = true)
            device.reader.put(reset)
            device.sync.pushPendingProgress(listOf(item))
            assertEquals(true, device.reader.getProgress(item)?.isFinished)
            newer = false
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, time - 172_800_000))
            device.reader.put(reset)
            assertEquals(1, device.sync.pushPendingProgress(listOf(item)).size)
            assertEquals(reset, device.reader.getProgress(item))
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            device.push()
            assertEquals(1, device.calls.count { it.route.startsWith("DELETE") })
            assertEquals(2, patches)
            assertNull(device.reader.getProgress(item))
        }
    }

    @Test
    fun undatedLocatorAndNewerStatusCannotReplacePreciseProgress() {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val precise = local.copy(syncState = SyncState.CLEAN, locatorType = LocatorType.CFI, cfi = "epubcfi(/2)", percent = 0.6)
            device.reader.put(precise)
            device.reader.progressStoreForPull().use {
                it.acceptOrbitPosition(item, BookOrbitReadStatus("reading", updatedAt = "2026-01-01T00:00:00Z"),
                    BookOrbitReadingProgress(2319, 20.0), 0.2)
            }
            assertEquals(precise, device.reader.getProgress(item))
        }
    }

    @Test
    fun trimmedNoteAndStaleUneditedRatingAreNotSent() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"ratingExact":0,"personalNote":"  old  "}"""
                "GET reading-history" -> """{"items":[],"total":0}"""
                "GET reading-timeline/days" -> """{"days":[]}"""
                "PATCH books/2351/personal-note" -> null
                else -> error(call.route)
            }
        }.use { device ->
            device.pull(timeline = true)
            val row = checkNotNull(device.rows.snapshot().values.single().entry)
            assertNull(row.rating)
            device.journal.saveJournalEntry(item, null, " old ")
            assertTrue(device.push().isEmpty())
            device.journal.saveJournalEntry(row.toItemRef().copy(editRating = false), 7, "edited")
            assertTrue(device.push().isEmpty())
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
            assertNull(device.rows.snapshot().values.single().entry?.rating)
        }
    }

    @Test
    fun newOwnerCannotMigrateCleanUnlinkedRows() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            device.credentials.save(device.session.copy(userId = 1))
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.4, null, false, time))
            device.journal.recordReadingSession(JournalReadingSessionInput(item, time, time + 20_000, syncState = SyncState.CLEAN))
            device.journal.saveJournalEntry(item, 7, "draft")
            device.rows.write {
                insertReadingEvent(getReadingEventsForItem(item.id).single().copy(syncState = SyncState.CLEAN.name))
                insertJournalEntry(checkNotNull(getJournalEntry(item.id)).copy(
                    syncState = SyncState.CLEAN.name, remoteEntryId = null, remoteReviewNoteId = null,
                ))
            }
            val next = device.session.copy(userId = 2)
            device.catalog.publish(next, { true }) {
                val rows = device.rows.snapshot().getValue(item.id)
                assertEquals(SyncState.LOCAL_ONLY, rows.entry?.syncState)
                assertEquals(SyncState.LOCAL_ONLY, rows.sessions.single().syncState)
                assertEquals(SyncState.LOCAL_ONLY, rows.events.single().syncState)
                device.credentials.save(next)
            }
            assertTrue(device.reader.pendingIds(device.rows).isEmpty())
            assertTrue(device.push().isEmpty())
            assertTrue(device.calls.isEmpty())
        }
    }

    @Test
    fun newOwnerKeepsAllQueuesLocalButRotatingKeyDoesNot() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val current = device.session.copy(userId = 1)
            device.credentials.save(current)
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.4, null, false, time))
            device.journal.recordReadingSession(JournalReadingSessionInput(item, time, time + 20_000, syncState = SyncState.DIRTY))
            device.journal.saveJournalEntry(item, 7, "draft")
            device.reader.put(local)
            val rotated = current.copy(accessToken = java.util.UUID.randomUUID().toString())
            device.catalog.publish(rotated, { true }) { device.credentials.save(rotated) }
            assertTrue(device.rows.snapshot().values.single().pending)
            val next = rotated.copy(userId = 2)
            device.catalog.publish(next, { true }) {
                assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
                val journal = device.rows.snapshot().values.single()
                assertEquals(SyncState.LOCAL_ONLY, journal.entry?.syncState)
                assertEquals(SyncState.LOCAL_ONLY, journal.events.single().syncState)
                assertEquals(SyncState.LOCAL_ONLY, journal.sessions.single().syncState)
                device.credentials.save(next)
            }
            assertTrue(device.push().isEmpty())
            assertTrue(device.calls.isEmpty())
        }
    }
}
