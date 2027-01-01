package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ProgressSnapshotConversionTest {
    private val item = sampleItem(format = FormatType.EPUB)
    private val savedStatuses = listOf(LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED, null)
    private val saved = ReaderProgressSnapshot(
        itemId = item.id,
        locatorType = LocatorType.CFI,
        page = 7,
        cfi = "epubcfi(/6/4!/4/2:8)",
        percent = 0.375,
        syncState = SyncState.DIRTY,
        updatedAtEpochMillis = 1234L,
        setAsideAtSave = LibraryReadingStatus.ON_HOLD,
    )
    private val expected = ProgressSyncSnapshot(
        itemId = item.id,
        locatorType = LocatorType.CFI,
        page = 7,
        cfi = "epubcfi(/6/4!/4/2:8)",
        percent = 0.375,
        syncState = SyncState.DIRTY,
        updatedAtEpochMillis = 1234L,
        setAsideAtSave = LibraryReadingStatus.ON_HOLD,
    )
    private val newer = ReadingProgress(
        itemId = item.id,
        locatorType = LocatorType.PAGE,
        page = 20,
        isFinished = true,
        updatedAtEpochMillis = saved.updatedAtEpochMillis + PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS + 1L,
    )

    @Test
    fun adapterKeepsTheSavedStatusOnEveryReadAndConditionalReplacement() = runTest {
        val reader = FakeReaderSessionStore()
        val adapter = ReaderSessionProgressStoreAdapter(reader)
        for (status in savedStatuses) {
            val position = saved.copy(setAsideAtSave = status)
            val snapshot = expected.copy(setAsideAtSave = status)
            reader.seedProgress(position)
            assertEquals(snapshot, adapter.getProgress(item))
            assertEquals(mapOf(item.id to snapshot), adapter.currentProgressByItemId())
            assertEquals(mapOf(item.id to snapshot), adapter.progressByItemIdFlow.first())
            assertTrue(adapter.replaceProgressIfCurrent(snapshot, snapshot.copy(syncState = SyncState.CLEAN)))
            assertEquals(position.copy(syncState = SyncState.CLEAN), reader.getProgress(item))
        }
    }

    @Test
    fun pendingComparisonOmitsOnlyTheSavedStatusAndHonoursLocalRefinement() {
        for (status in savedStatuses) {
            assertPendingComparison(saved.copy(setAsideAtSave = status), expected)
        }
    }

    @Test
    fun finishedAndUnreadFlagsStayDistinctInBothConversions() {
        val reader = FakeReaderSessionStore()
        val adapter = ReaderSessionProgressStoreAdapter(reader)
        for (finished in listOf(false, true)) {
            val position = saved.copy(isFinished = finished, isExplicitUnreadReset = !finished, syncState = SyncState.FAILED)
            val snapshot = expected.copy(isFinished = finished, isExplicitUnreadReset = !finished, syncState = SyncState.FAILED)
            reader.seedProgress(position)
            assertEquals(snapshot, adapter.getProgress(item))
            assertPendingComparison(position, snapshot)
        }
    }

    private fun assertPendingComparison(position: ReaderProgressSnapshot, snapshot: ProgressSyncSnapshot) {
        var compared: ProgressSyncSnapshot? = null
        val result = position.newerServerCopy(newer) { local, remote ->
            assertEquals(newer, remote)
            compared = local
            true
        }
        assertEquals(snapshot.copy(setAsideAtSave = null), compared)
        assertNull(result)
    }

    @Test
    fun newerServerCopyIsCleanAndInheritsNeitherResetNorSavedStatus() {
        val reset = saved.copy(isExplicitUnreadReset = true)
        assertNull(reset.newerServerCopy(null))
        assertNull(reset.newerServerCopy(newer.copy(updatedAtEpochMillis = null)))
        assertEquals(
            ReaderProgressSnapshot(
                itemId = item.id,
                locatorType = LocatorType.PAGE,
                page = 20,
                isFinished = true,
                updatedAtEpochMillis = checkNotNull(newer.updatedAtEpochMillis),
            ),
            reset.newerServerCopy(newer),
        )
    }
}
