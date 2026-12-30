package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import io.ktor.http.HttpStatusCode
import java.time.Instant
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitProgressEchoTest {
    private val item = orbitItem()
    private val edited = Instant.parse("2025-11-12T04:50:49.709Z")
    private val echo = edited.plusMillis(39)
    private val local = ReaderProgressSnapshot(
        item.id, LocatorType.CFI, page = 2, cfi = """{"href":"a.xhtml","locations":{"position":2}}""",
        percent = 0.008888888888, syncState = SyncState.DIRTY, updatedAtEpochMillis = edited.toEpochMilli(),
    )
    private val clean = local.copy(syncState = SyncState.CLEAN, updatedAtEpochMillis = echo.toEpochMilli())
    private val turn = local.copy(percent = 0.02, page = 3, updatedAtEpochMillis = edited.plusMillis(1).toEpochMilli())

    private fun result(
        status: String, percentage: Double = 0.8888889, time: Instant = echo, text: String = """{"cfi":null}""",
    ): String {
        val progress = """{"fileId":2319,"percentage":$percentage,"updatedAt":"$time","text":$text}"""
        return """{"results":[{"fileId":2319,"status":"$status","progress":$progress}]}"""
    }

    private suspend fun OrbitReadingDevice.upload(book: ReadableItem = item) {
        assertTrue(sync.pushPendingProgress(listOf(book)).isEmpty())
    }

    private val OrbitReadingDevice.writes
        get() = calls.filter { it.route == "PUT reading-progress" }.map { it.json.getValue("writes").jsonArray.single().jsonObject }

    @Test
    fun replayedEpubSaveSettlesRoundedEchoWithoutAThirdPut() = runTest {
        var saved = false
        OrbitReadingDevice { call ->
            if (call.route != "PUT reading-progress") "{}"
            else result(if (saved) "superseded" else "saved").also { saved = true }
        }.use { device ->
            device.reader.put(local)
            device.upload()
            assertEquals(clean, device.reader.getProgress(item))
            assertEquals(echo.toEpochMilli(), device.session.progressEchoes[item.fileId])
            device.reader.put(local)
            device.upload()
            assertEquals(clean, device.reader.getProgress(item))
            device.upload()
            assertEquals(2, device.writes.size)
            assertFalse("text" in device.writes.first())
            assertEquals(device.writes.first(), device.writes.last())
        }
    }

    @Test
    fun savedPositionSurvivesFailedStatusRefresh() = runTest {
        var saved = false
        OrbitReadingDevice { call ->
            when {
                call.route == "PUT reading-progress" -> result("saved").also { saved = true }
                saved -> throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
                else -> "{}"
            }
        }.use { device ->
            device.reader.put(local)
            assertEquals(1, device.sync.pushPendingProgress(listOf(item)).size)
            assertEquals(clean, device.reader.getProgress(item))
            assertEquals(echo.toEpochMilli(), device.session.progressEchoes[item.fileId])
            device.upload()
            assertEquals(1, device.writes.size)
        }
    }

    @Test
    fun pageTurnBehindOwnStampRetriesOneMillisecondAfterEcho() = runTest {
        var puts = 0
        val accepted = echo.plusMillis(10)
        OrbitReadingDevice { call ->
            if (call.route != "PUT reading-progress") "{}" else when (++puts) {
                1 -> result("saved")
                2 -> result("superseded")
                else -> result("saved", 2.0, accepted)
            }
        }.use { device ->
            device.reader.put(local)
            device.upload()
            device.reader.put(turn)
            device.upload()
            assertEquals(turn.copy(syncState = SyncState.CLEAN, updatedAtEpochMillis = accepted.toEpochMilli()),
                device.reader.getProgress(item))
            device.upload()
            assertEquals(3, device.writes.size)
            val retry = device.writes.last()
            assertEquals(echo.plusMillis(1).toString(), retry.getValue("editedAt").jsonPrimitive.content)
            assertEquals(device.writes[1] - "editedAt", retry - "editedAt")
            assertEquals("2.0", retry["percentage"].toString())
            assertEquals(accepted.toEpochMilli(), device.session.progressEchoes[item.fileId])
        }
    }

    @Test
    fun turnsDuringSaveAndRetryStayDirtyAndBothReceiptsAreKept() = runTest {
        lateinit var device: OrbitReadingDevice
        val next = turn.copy(percent = 0.03)
        val accepted = echo.plusMillis(10)
        var puts = 0
        device = OrbitReadingDevice { call ->
            if (call.route != "PUT reading-progress") "{}" else when (++puts) {
                1 -> result("saved").also { device.reader.put(turn) }
                2 -> result("superseded")
                else -> result("saved", 2.0, accepted).also { device.reader.put(next) }
            }
        }
        device.use {
            device.reader.put(local)
            device.upload()
            assertEquals(turn, device.reader.getProgress(item))
            assertEquals(echo.toEpochMilli(), device.session.progressEchoes[item.fileId])
            device.upload()
            assertEquals(3, puts)
            assertEquals(next, device.reader.getProgress(item))
            assertEquals(accepted.toEpochMilli(), device.session.progressEchoes[item.fileId])
        }
    }

    @Test
    fun pageTurnBeforeEchoReplyPreventsStaleRetry() = runTest {
        lateinit var device: OrbitReadingDevice
        val next = turn.copy(percent = 0.03)
        var puts = 0
        device = OrbitReadingDevice { call ->
            when {
                call.route != "PUT reading-progress" -> "{}"
                ++puts == 1 -> result("saved")
                else -> result("superseded").also { device.reader.put(next) }
            }
        }
        device.use {
            device.reader.put(local)
            device.upload()
            device.reader.put(turn)
            device.upload()
            assertEquals(2, puts)
            assertEquals(next, device.reader.getProgress(item))
            assertEquals(echo.toEpochMilli(), device.session.progressEchoes[item.fileId])
        }
    }

    @Test
    fun supersededAcceptsServerCfiAndPreservesMatchingLocalLocator() = runTest {
        var text = """{"cfi":"epubcfi(/2)"}"""
        OrbitReadingDevice { call ->
            if (call.route == "PUT reading-progress") result("superseded", text = text) else "{}"
        }.use { device ->
            device.reader.put(local)
            device.upload()
            assertEquals("epubcfi(/2)", device.reader.getProgress(item)?.cfi)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            text = """{"cfi":null}"""
            val precise = local.copy(cfi = "epubcfi(/4)")
            device.reader.put(precise)
            device.upload()
            assertNull(device.reader.getProgress(item)?.cfi)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            device.reader.put(local)
            device.upload()
            assertEquals(clean, device.reader.getProgress(item))
            assertTrue(device.session.progressEchoes.isEmpty())
            assertEquals(3, device.writes.size)
        }
    }

    @Test
    fun differentDeviceWinsWhenItSupersedesRetry() = runTest {
        var puts = 0
        val later = echo.plusSeconds(180)
        OrbitReadingDevice { call ->
            if (call.route != "PUT reading-progress") "{}" else when (++puts) {
                1 -> result("saved")
                2 -> result("superseded")
                else -> result("superseded", 75.0, later)
            }
        }.use { device ->
            device.reader.put(local)
            device.upload()
            device.reader.put(turn)
            device.upload()
            val remote = checkNotNull(device.reader.getProgress(item))
            assertEquals(0.75, remote.percent)
            assertEquals(SyncState.CLEAN, remote.syncState)
            assertEquals(later.toEpochMilli(), remote.updatedAtEpochMillis)
            assertEquals(echo.plusMillis(1).toString(), device.writes.last().getValue("editedAt").jsonPrimitive.content)
            assertEquals(3, puts)
        }
    }

    @Test
    fun supersededUsesServerPageAndKeepsMatchingPage() = runTest {
        val issue = orbitItem(format = FormatType.CBZ).copy(pageCount = 10)
        val page = local.copy(locatorType = LocatorType.PAGE, page = 0, cfi = null, percent = null)
        var index = 2
        OrbitReadingDevice { call ->
            if (call.route == "PUT reading-progress") result("superseded", 10.0, text = """{"page":$index}""") else "{}"
        }.use { device ->
            device.reader.put(page)
            device.upload(issue)
            assertEquals(1, device.reader.getProgress(issue)?.page)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(issue)?.syncState)
            index = 1
            device.reader.put(page)
            device.upload(issue)
            val expected = page.copy(syncState = SyncState.CLEAN, updatedAtEpochMillis = echo.toEpochMilli())
            assertEquals(expected, device.reader.getProgress(issue))
            assertEquals(2, device.writes.size)
        }
    }
}
