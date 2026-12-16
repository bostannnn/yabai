package com.example.unifiedreader.feature.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CoverPreloadUiStateTest {
    @Test
    fun `cancellation replaces the running count until the job stops`() {
        val active = CoverPreloadUiState(isRunning = true, progressLabel = "1 of 5", message = "Preloading covers.")
        assertEquals("1 of 5", active.runningLabel)
        val message = "Cancelling cover preload at 1 of 5 covers."
        val cancelling = active.copy(progressLabel = null, message = message)
        assertEquals(message, cancelling.runningLabel)
        assertNull(cancelling.copy(isRunning = false).runningLabel)
        assertEquals("Preloading covers", CoverPreloadUiState(isRunning = true).runningLabel)
    }

    @Test
    fun `a limited failure preview does not cap the affected title count`() {
        val state = CoverPreloadUiState(
            failedItems = List(8) { CoverPreloadFailureUiItem("Title $it", "Grid", "Offline") },
            result = CoverPreloadSummary(12, 60, 10),
        )
        assertEquals(10, state.failedTitleCount)
        assertEquals("Title 0, Title 1 and 8 more", failedCoversLine(state.failedItems.map { it.title }, state.failedTitleCount))
        assertEquals(0.2f, state.result?.fraction)
        assertEquals(0f, CoverPreloadSummary(0, 0, 0).fraction)
    }
}
