package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import java.time.Instant
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitMovedFinishTest {
    private val item = orbitItem(71, 72, FormatType.CBZ)
    private val put = "PUT reading-progress"
    private val patch = "PATCH books/71/status"
    private var status = """{"status":"on_hold"}"""
    private var competing: Instant? = null

    private fun answer(call: OrbitCall) = when (call.route) {
        "GET books/71" -> """{"id":71,"readStatus":$status}"""
        "GET books/71/reading-attempts" -> """{"items":[],"total":0}"""
        put -> {
            competing?.let { status = """{"status":"abandoned","source":"manual","updatedAt":"$it"}""" }
            call.savedProgress()
        }
        patch -> """{"status":"read"}"""
        else -> error(call.route)
    }

    private suspend fun OrbitReadingDevice.mark() {
        val change = ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(reader), journal)
        assertTrue(change(item, markAsRead = true).applied)
    }

    private suspend fun OrbitReadingDevice.replaceFile(count: Int?) = item.copy(remoteFileId = "73", pageCount = count).also {
        val card = BookOrbitCatalogEntry(it, null, null, null, null)
        val plan = OrbitPlan(setOf(item.id), emptySet(), emptySet(), emptyMap())
        reader.reconcileFiles(listOf(card), mapOf(item.id to item), session, plan, rows)
    }

    @Test
    fun markSurvivesReplacementWithKnownLength() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.mark()
            val replacement = device.replaceFile(8)
            val moved = checkNotNull(device.reader.getProgress(replacement))
            assertEquals(7, moved.page)
            val write = device.rows.positionWrite(replacement, moved, cachedLength = 100)
            assertEquals(100.0, write.percentage, 0.0)
            assertEquals(8, write.page)
            assertTrue(device.sync.pushPendingProgress(listOf(replacement)).isEmpty())
            assertEquals(1, device.calls.count { it.route == patch })
            assertEquals(SyncState.CLEAN, device.reader.getProgress(replacement)?.syncState)
        }
    }

    @Test
    fun lastPageMovedToBarePercentageDoesNotBecomeAMark() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.reader.put(ReaderProgressSnapshot(
                item.id, LocatorType.PAGE, page = 7, percent = 1.0, isFinished = true, syncState = SyncState.DIRTY,
            ))
            val replacement = device.replaceFile(null)
            assertEquals(LocatorType.PERCENT, device.reader.getProgress(replacement)?.locatorType)
            assertTrue(device.sync.pushPendingProgress(listOf(replacement)).isEmpty())
            assertEquals(0, device.calls.count { it.route == patch })
        }
    }

    @Test
    fun newerManualStatusWinsEvenDuringThePositionWrite() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.mark()
            competing = Instant.ofEpochMilli(checkNotNull(device.reader.getProgress(item)).updatedAtEpochMillis).plusSeconds(5)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(1, device.calls.count { it.route == put })
            assertEquals(0, device.calls.count { it.route == patch })
            assertEquals(false, device.reader.getProgress(item)?.isFinished)
        }
    }
}
