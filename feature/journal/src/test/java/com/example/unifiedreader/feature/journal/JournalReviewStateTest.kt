package com.example.unifiedreader.feature.journal

import androidx.compose.runtime.saveable.SaverScope
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalReviewStateTest {
    @Test
    fun `rating save echo cannot overwrite text typed since the tap`() {
        val state = JournalReviewState(4, "Earlier draft")
        state.selectedRating = 8
        state.reviewText = "Earlier draft with more text"
        state.applySnapshot(8, "Earlier draft")
        assertEquals(8, state.selectedRating)
        assertEquals("Earlier draft with more text", state.reviewText)
    }

    @Test
    fun `delayed journal snapshot populates each untouched field independently`() {
        val state = JournalReviewState(null, "")
        state.applySnapshot(6, "Previous review")
        assertEquals(6, state.selectedRating)
        assertEquals("Previous review", state.reviewText)
        state.reviewText = ""
        state.applySnapshot(7, "Previous review")
        assertEquals(7, state.selectedRating)
        assertEquals("", state.reviewText)

        val rated = JournalReviewState(null, "")
        rated.selectedRating = 9
        rated.applySnapshot(6, "Previous review")
        assertEquals(9, rated.selectedRating)
        assertEquals("Previous review", rated.reviewText)
    }

    @Test
    fun `restore keeps a cleared rating and edited review only for the same book`() {
        val state = JournalReviewState(8, "Saved")
        state.selectedRating = null
        state.reviewText = "Draft"
        val saver = JournalReviewState.saver("one", 8, "Saved")
        val saved = requireNotNull(with(saver) { SaverScope { true }.save(state) })
        val restored = requireNotNull(saver.restore(saved))
        restored.applySnapshot(8, "Saved")
        assertNull(restored.selectedRating)
        assertEquals("Draft", restored.reviewText)

        val other = requireNotNull(JournalReviewState.saver("two", 5, "Other").restore(saved))
        assertEquals(5, other.selectedRating)
        assertEquals("Other", other.reviewText)
    }

    @Test
    fun `only reviews that can sync show the service notice`() {
        assertNull(reviewSyncNotice(SourceType.LOCAL))
        assertEquals("Connected services can sync reviews.", reviewSyncNotice(SourceType.GRIMMORY))
        assertEquals("Connected services can sync reviews.", reviewSyncNotice(SourceType.KAVITA))
    }
}
