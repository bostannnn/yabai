package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibrarySearchReadStateTest {

    @Test
    fun seriesStatusRemainsVisibleWhenTheCoverSlotIsOccupied() {
        val labels = LibraryReadingStatus.DROPPED.gridLabels(LibraryCoverSize.Large, null, null, "4 issues", null)
        assertEquals("4 issues · Dropped", labels.metadata)
    }

    @Test
    fun settingAsideKeepsTheSavedPercentageInRowsAndLargeCaptions() {
        val held = ItemProgressSummary("", 0.42f, setAside = LibraryReadingStatus.ON_HOLD)
        assertEquals("On hold · 42%", librarySearchReadState(held))
        assertEquals("On hold · 42%", held.readingStatus().gridLabels(LibraryCoverSize.Large, held, null, null, null).metadata)
        assertEquals("On hold", held.readingStatus().gridLabels(LibraryCoverSize.Small, held, null, null, null).metadata)
        assertEquals("Dropped", librarySearchReadState(held.copy(fraction = 0f, setAside = LibraryReadingStatus.DROPPED)))
    }

    @Test
    fun `a search result says where its reading stands`() {
        assertNull(librarySearchReadState(null))
        assertNull(librarySearchReadState(ItemProgressSummary(label = "", fraction = 0.002f)))
        assertEquals("12% read", librarySearchReadState(ItemProgressSummary(label = "", fraction = 0.12f)))
        assertEquals("Finished", librarySearchReadState(ItemProgressSummary(label = "", fraction = 1f, isFinished = true)))
    }
}
