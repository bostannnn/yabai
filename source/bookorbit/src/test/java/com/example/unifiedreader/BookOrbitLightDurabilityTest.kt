package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitLightDurabilityTest {
    @Test
    fun fullBaselineAlsoWaitsForReaderWrites() = runTest {
        val sample = OrbitLightSample(1)
        OrbitReadingDevice(sample::answer).use { device ->
            val delayed = DelayedReader(device.reader)
            val service = OrbitLists(device).catalog(delayed)
            val refresh = async { service.sync(device.session) {} }
            delayed.started.await()
            assertFalse(refresh.isCompleted)
            assertEquals(null, device.session.changeMarks)
            delayed.release.complete(Unit)
            refresh.await()
            assertEquals(0.75, device.reader.getProgress(orbitItem(1, 1))?.percent)
        }
    }

    @Test
    fun fullBaselineDoesNotFingerprintADroppedWrite() = runTest {
        val sample = OrbitLightSample(1)
        OrbitReadingDevice(sample::answer).use { device ->
            val delayed = DelayedReader(device.reader).apply { drop = true }
            val service = OrbitLists(device).catalog(delayed)
            service.sync(device.session) {}
            val index = checkNotNull(device.credentials.index.read(device.session))
            assertFalse(1L in index.fingerprints)
            device.light()
            assertEquals(listOf(1), device.details())
        }
    }

    @Test
    fun marksWaitForTheActualReaderWrite() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val before = device.session.changeMarks
            val index = device.credentials.index.read(device.session)
            val delayed = DelayedReader(device.reader)
            sample.further = true
            sample.updates = listOf(2)
            val refresh = async { device.light(OrbitLists(device).catalog(delayed)) }
            delayed.started.await()
            assertFalse(refresh.isCompleted)
            assertEquals(before, device.session.changeMarks)
            assertEquals(index, device.credentials.index.read(device.session))
            delayed.release.complete(Unit)
            refresh.await()
            assertEquals(0.85, device.reader.getProgress(orbitItem(2, 2))?.percent)
            assertTrue(before != device.session.changeMarks)
        }
    }

    @Test
    fun droppedRoomWriteCannotPublishMarksOrSkipTheRetry() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val before = device.session.changeMarks
            val delayed = DelayedReader(device.reader).apply { drop = true }
            sample.further = true
            sample.updates = listOf(2)
            assertTrue(runSuspendCatching { device.light(OrbitLists(device).catalog(delayed)) }.isFailure)
            assertEquals(before, device.session.changeMarks)
            device.light()
            assertEquals(listOf(2), device.details())
        }
    }

    @Test
    fun concurrentJournalEditDefersEvenAnOrderOnlyChange() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.light()
            sample.newReading = listOf(2)
            val item = orbitItem(2, 2)
            device.beforeResponse = { if (it.route == "GET books/2") device.journal.saveJournalEntry(item, 7, "Sample edit") }
            device.light()
            assertEquals("Sample edit", device.rows.entry(item.id)?.reviewText)
            device.beforeResponse = {}
            device.rows.write { deleteJournalEntry(item.id) }
            device.light()
            assertEquals(listOf(2), device.details())
        }
    }

    private class DelayedReader(private val reader: OrbitReader) : ReaderSessionStore by reader {
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        var drop = false
        private var pending: (() -> Unit)? = null

        override fun saveProgress(
            item: ReadableItem, locator: ReaderLocator, isFinished: Boolean, isExplicitUnreadReset: Boolean,
            syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Long,
        ) {
            check(locator.locatorType == LocatorType.PERCENT)
            pending = { reader.saveProgress(item, locator, isFinished, isExplicitUnreadReset, syncState, pageCount, updatedAtEpochMillis) }
            started.complete(Unit)
        }

        override suspend fun flushPendingWrites() {
            if (pending == null || drop) return
            release.await()
            pending?.invoke()
            pending = null
        }
    }
}
