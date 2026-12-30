package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import java.time.Instant
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
    fun pendingReaderPageCannotUploadAgainstAnotherPrimaryFile() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val replacement = item.copy(remoteFileId = "73", pageCount = 200)
            val row = ReaderProgressSnapshot(
                item.id, LocatorType.PAGE, page = 49, syncState = SyncState.DIRTY, updatedAtEpochMillis = 1234L,
            )
            device.reader.put(row)
            val saved = ReaderSessionSnapshot(item.id, 100, mapOf("bookorbit.positionFile" to "1234:72"))
            device.reader.replaceSession(item.id, saved)
            device.credentials.save(device.session.copy(serverVersion = "3.15.0"))
            assertTrue(device.sync.pushPendingProgress(listOf(replacement)).isNotEmpty())
            assertFalse(device.session.queueHeld)
            assertTrue(device.calls.none { it.route == put })
            val plan = OrbitPlan(setOf(item.id), emptySet(), emptySet(), emptyMap())
            val card = BookOrbitCatalogEntry(replacement, null, null, null, null)
            device.reader.reconcileFiles(listOf(card), mapOf(item.id to replacement), device.session, plan, device.rows)
            assertEquals(99, device.reader.getProgress(replacement)?.page)
            assertTrue(device.sync.pushPendingProgress(listOf(replacement)).isEmpty())
            assertEquals(1, device.calls.count { it.route == put })
        }
    }

    @Test
    fun replacementPdfNeverUsesTheOldLengthToTurnHalfwayIntoFinished() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val old = item.copy(format = FormatType.PDF, pageCount = 100)
            val replacement = old.copy(remoteFileId = "73", pageCount = 200)
            val card = BookOrbitCatalogEntry(replacement, null, null, null, null)
            val plan = OrbitPlan(setOf(old.id), emptySet(), emptySet(), emptyMap())
            val session = ReaderSessionSnapshot(old.id, 100, mapOf("zoom" to "fit"))
            device.reader.sessionByItemIdFlow.value = mapOf(old.id to session)
            device.reader.put(ReaderProgressSnapshot(old.id, LocatorType.PAGE, page = 49, syncState = SyncState.DIRTY))
            device.reader.reconcileFiles(listOf(card), mapOf(old.id to old), device.session, plan, device.rows)
            val moved = checkNotNull(device.reader.getProgress(replacement))
            val current = device.reader.sessionByItemIdFlow.value[old.id]
            val write = device.rows.positionWrite(replacement, moved, current?.pageCount)
            assertEquals(100, write.page)
            assertEquals(50.0, write.percentage, 0.0)
            assertEquals(null, current?.pageCount)
            assertEquals("fit", current?.preferences?.get("zoom"))
        }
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
