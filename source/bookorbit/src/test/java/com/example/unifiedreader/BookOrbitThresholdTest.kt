package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.comics.ComicReaderProgressStore
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.journal.JournalProgressInput
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitThresholdTest {
    private val item = orbitItem()

    @Test
    fun restoringAnUnchangedComicPageCannotPromoteItAfterThresholdDrops() = runTest {
        val comic = item.copy(format = FormatType.CBZ)
        val saved = mutableListOf<Boolean>()
        val delegate = object : ComicReaderProgressStore {
            override val isHydratedFlow = MutableStateFlow(true)
            override val savedPagesFlow = MutableStateFlow(mapOf(comic.id to 97))
            override fun loadPage(item: ReadableItem) = savedPagesFlow.value[item.id]
            override fun savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Boolean) {
                saved += isFinished
                savedPagesFlow.value = mapOf(item.id to pageIndex)
            }
        }
        OrbitReadingDevice { error(it.route) }.use { device ->
            device.credentials.save(device.session.copy(finishThresholds = mapOf(comic.libraryId to 98.0)))
            val reader = BookOrbitReaderPolicy(device.credentials).comics(delegate)
            reader.savePage(comic, 97, 100, false, 1L)
            reader.savePage(comic, 98, 100, false)
            delegate.savedPagesFlow.value = mapOf(comic.id to 99)
            reader.savePage(comic, 99, 100, reader.finishOnSave(comic, atEnd = true, explicit = false))
            reader.savePage(comic, 99, 100, reader.finishOnSave(comic, atEnd = true, explicit = true))
            assertEquals(listOf(false, true, false, true), saved)
        }
    }

    @Test
    fun predictionWithoutEventWaitsForSuccessfulStatusReadBack() = runTest {
        var sent = false
        var offline = true
        OrbitReadingDevice { call ->
            when {
                call.route == "PUT reading-progress" -> call.savedProgress().also { sent = true }
                sent && offline -> throw java.net.ConnectException()
                else -> """{"id":2351,"readStatus":{"status":"reading"}}"""
            }
        }.use { device ->
            val reader = BookOrbitReaderPolicy(device.credentials).positions(device.reader)
            reader.saveProgress(item, ReaderLocator(LocatorType.CFI, percent = 0.99), syncState = SyncState.DIRTY)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isNotEmpty())
            assertEquals(SyncState.DIRTY, reader.getProgress(item)?.syncState)
            offline = false
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(SyncState.CLEAN, reader.getProgress(item)?.syncState)
            assertEquals(false, reader.getProgress(item)?.isFinished)
        }
    }

    @Test
    fun samePositionAfterLostReceiptStillWaitsForStatus() = runTest {
        var sent = false
        OrbitReadingDevice { call ->
            when {
                call.route == "PUT reading-progress" -> {
                    sent = true
                    """{"results":[{"fileId":2319,"status":"superseded","progress":{
                        "fileId":2319,"percentage":99,"updatedAt":"2025-01-01T00:00:00Z"}}]}"""
                }
                sent -> throw java.net.ConnectException()
                else -> """{"id":2351,"readStatus":{"status":"reading"}}"""
            }
        }.use { device ->
            val reader = BookOrbitReaderPolicy(device.credentials).positions(device.reader)
            val locator = ReaderLocator(LocatorType.CFI, percent = 0.99)
            reader.saveProgress(item, locator, syncState = SyncState.DIRTY, updatedAtEpochMillis = 1L)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isNotEmpty())
            assertEquals(SyncState.DIRTY, reader.getProgress(item)?.syncState)
            assertTrue(sent)
        }
    }

    @Test
    fun confirmedEmptyStatusOverridesOfflinePrediction() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":null}"""
                "PUT reading-progress" -> call.savedProgress()
                else -> error(call.route)
            }
        }.use { device ->
            val reader = BookOrbitReaderPolicy(device.credentials).positions(device.reader)
            reader.saveProgress(item, ReaderLocator(LocatorType.CFI, percent = 0.99), syncState = SyncState.DIRTY)
            assertEquals(true, reader.getProgress(item)?.isFinished)
            assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
            assertEquals(false, reader.getProgress(item)?.isFinished)
        }
    }

    @Test
    fun journalFlushCannotPublishPredictedFinishBeforePosition() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"reading"}}"""
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                else -> error(call.route)
            }
        }.use { device ->
            val reader = BookOrbitReaderPolicy(device.credentials).positions(device.reader)
            reader.saveProgress(item, ReaderLocator(LocatorType.CFI, percent = 0.99), syncState = SyncState.DIRTY)
            val time = checkNotNull(reader.getProgress(item)).updatedAtEpochMillis
            device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.99, null, true, time))
            assertTrue(device.push().isEmpty())
            assertTrue(device.rows.snapshot().getValue(item.id).pending)
            assertTrue(device.calls.none { it.route.startsWith("PATCH") || it.route.startsWith("POST") })
        }
    }

    @Test
    fun offlinePredictionUsesOnlyThisLibraryAndServerRounding() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val reader = BookOrbitReaderPolicy(device.credentials).positions(device.reader)
            for ((threshold, expected) in listOf(100.0 to false, 90.0 to true, 98.000005 to true)) {
                device.credentials.save(device.session.copy(finishThresholds = mapOf(item.libraryId to threshold)))
                reader.saveProgress(item, ReaderLocator(LocatorType.CFI, percent = 0.98), syncState = SyncState.DIRTY)
                assertEquals(expected, reader.getProgress(item)?.isFinished)
            }
            assertTrue(device.session.copy(finishThresholds = emptyMap()).reachesFinish(item, 98.0))
        }
    }

    @Test
    fun ordinaryProgressNeverPatchesStatusEvenWhenServerKeepsReading() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"readStatus":{"status":"reading"}}"""
                "GET books/2351/reading-attempts" -> fixture("reading-attempts-empty")
                "PUT reading-progress" -> call.savedProgress()
                else -> error(call.route)
            }
        }.use { device ->
            for (threshold in listOf(100.0, 90.0)) {
                device.credentials.save(device.session.copy(finishThresholds = mapOf(item.libraryId to threshold)))
                val reader = BookOrbitReaderPolicy(device.credentials).positions(device.reader)
                reader.saveProgress(item, ReaderLocator(LocatorType.CFI, percent = 0.99), syncState = SyncState.DIRTY)
                val time = checkNotNull(reader.getProgress(item)).updatedAtEpochMillis
                device.journal.recordReaderProgress(JournalProgressInput(item, null, 0.99, null, true, time))
                assertTrue(device.sync.pushPendingProgress(listOf(item)).isEmpty())
                assertTrue(device.push().isEmpty())
                assertEquals(false, reader.getProgress(item)?.isFinished)
                assertEquals(SyncState.CLEAN, reader.getProgress(item)?.syncState)
            }
            assertEquals(2, device.calls.count { it.route == "PUT reading-progress" })
            assertTrue(device.calls.none { it.route.startsWith("PATCH") })
        }
    }
}
