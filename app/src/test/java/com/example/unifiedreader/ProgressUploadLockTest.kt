package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class ProgressUploadLockTest {
    @Test
    fun batchPlansOnlyDirtyAndFailedPositionsOldestFirst() = runTest {
        val positions = SyncState.entries.associate { state ->
            val id = "kavita:item:${state.name}"
            id to ReaderProgressSnapshot(id, LocatorType.PAGE, syncState = state, updatedAtEpochMillis = -state.ordinal.toLong())
        }
        val store = FakeReaderSessionStore(initialProgress = positions)
        val planned = mutableListOf<SyncState>()
        pushDirtyProgress(store) {
            planned += it.syncState
            ProgressPushPlan.Leave
        }
        assertEquals(listOf(SyncState.FAILED, SyncState.DIRTY), planned)
        assertEquals(positions, store.progressByItemIdFlow.value)
    }
}
