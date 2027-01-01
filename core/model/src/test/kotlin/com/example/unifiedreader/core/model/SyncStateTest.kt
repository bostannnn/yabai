package com.example.unifiedreader.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class SyncStateTest {
    @Test
    fun waitingForUploadByStateAndStoredName() {
        for (state in SyncState.entries) {
            val expected = when (state) {
                SyncState.CLEAN, SyncState.SYNCING, SyncState.LOCAL_ONLY -> false
                SyncState.DIRTY, SyncState.FAILED -> true
            }
            assertEquals(state.name, expected, state.isPendingUpload)
            assertEquals(state.name, expected, state.name.isPendingUploadState)
        }
        for (name in listOf("", "dirty", "FAILED ", "FUTURE")) {
            assertFalse(name, name.isPendingUploadState)
        }
    }
}
