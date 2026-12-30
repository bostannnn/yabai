package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import java.time.Instant
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitReceiptTest {
    private val item = orbitItem()
    private val time = Instant.parse("2026-01-01T10:00:00Z")
    private val pending = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.4,
        syncState = SyncState.DIRTY, updatedAtEpochMillis = time.toEpochMilli())
    private val turn = pending.copy(percent = 0.45, updatedAtEpochMillis = time.plusMillis(1).toEpochMilli())
    private val remote = """{"fileId":2319,"percentage":70,"updatedAt":"${time.plusSeconds(30)}"}"""

    private fun answer(status: String, position: String) =
        """{"results":[{"fileId":2319,"status":"$status","progress":$position}]}"""

    @Test
    fun savedReadbackFromAnotherDeviceNeverAuthorizesRebase() = runTest {
        var puts = 0
        OrbitReadingDevice { call ->
            if (call.route == "PUT reading-progress") answer(if (++puts == 1) "saved" else "superseded", remote) else "{}"
        }.use { device ->
            device.reader.put(pending)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(pending, device.reader.getProgress(item))
            assertTrue(device.session.progressEchoes.isEmpty())
            device.reader.put(turn)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(2, puts)
            assertEquals(0.7, device.reader.getProgress(item)?.percent)
        }
    }

    @Test
    fun savedReadbackOutsideToleranceWinsNormally() = runTest {
        OrbitReadingDevice { call ->
            if (call.route == "PUT reading-progress") answer("saved", remote.replace("10:00", "10:05")) else "{}"
        }.use { device ->
            device.reader.put(pending)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(0.7, device.reader.getProgress(item)?.percent)
            assertTrue(device.session.progressEchoes.isEmpty())
        }
    }

    @Test
    fun incompleteOrOlderRejectionCannotReplacePending() = runTest {
        val invalid = listOf(
            remote.substringAfter(",").let { "{$it" }, remote.replace("2319", "2"),
            remote.replace("70", "150"), remote.replace("70", "-1"),
            remote.replace("updatedAt", "missing"), remote.replace("10:00:30", "10:00:00"),
        )
        for (position in invalid) OrbitReadingDevice { call ->
            if (call.route == "PUT reading-progress") answer("superseded", position) else "{}"
        }.use { device ->
            device.reader.put(pending)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isNotEmpty())
            assertEquals(pending, device.reader.getProgress(item))
        }
    }

    private suspend fun OrbitReadingDevice.finish() {
        journal.recordReaderProgress(JournalProgressInput(item, null, 1.0, null, true, time.toEpochMilli()))
        reader.put(pending.copy(percent = 1.0, isFinished = true))
    }

    private suspend fun OrbitReadingDevice.event() = rows.snapshot().getValue(item.id).events.single { it.eventType == FINISHED }

    @Test
    fun supersededFinishReleasesReceiptEvenAfterPageTurn() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                "PUT reading-progress" -> answer("superseded", remote)
                else -> """{"id":2351,"readStatus":{"status":"reading"}}"""
            }
        }.use { device ->
            device.finish()
            device.beforeResponse = { if (it.route.startsWith("PUT")) device.reader.put(turn) }
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(turn, device.reader.getProgress(item))
            assertEquals("superseded", device.event().remoteEventId)
            assertEquals(SyncState.CLEAN, device.event().syncState)
        }
    }

    @Test
    fun restartReconcilesOrphanPutWithoutCreatingHistory() = runTest {
        val name = java.util.UUID.randomUUID().toString()
        OrbitReadingDevice(name) { error(it.route) }.use { device ->
            device.finish()
            device.rows.mark(device.event(), "put:")
            device.reader.put(turn.copy(syncState = SyncState.CLEAN))
        }
        OrbitReadingDevice(name) { call ->
            when (call.route) {
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                "POST books/2351/reading-attempts" -> null
                else -> """{"id":2351,"readStatus":{"status":"reading"}}"""
            }
        }.use { device ->
            repeat(2) { assertTrue(device.push().isEmpty()) }
            assertEquals("superseded", device.event().remoteEventId)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
            assertEquals(0, device.calls.count { it.route == "POST books/2351/reading-attempts" })
        }
    }
}
