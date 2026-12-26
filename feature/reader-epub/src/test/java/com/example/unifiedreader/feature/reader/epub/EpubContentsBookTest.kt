package com.example.unifiedreader.feature.reader.epub

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.readerPanelHeight
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EpubContentsBookTest {
    @Test
    fun landscapePanelsDoNotReserveHiddenBars() {
        for (preferences in listOf(false, true)) {
            assertEquals(288.dp, readerPanelHeight(320.dp, phone = false, preferences))
            assertEquals(328.dp, readerPanelHeight(360.dp, phone = false, preferences))
            assertEquals(602.dp, readerPanelHeight(800.dp, phone = false, preferences))
        }
        assertFalse(showContentsBook(readerPanelHeight(320.dp, false, false), "Book", 1f))
    }

    @Test
    fun settingsOccupyAStableSlotWhileContentsCanExpand() {
        assertEquals(488.dp, readerPanelHeight(800.dp, phone = true, preferences = true))
        assertEquals(584.dp, readerPanelHeight(800.dp, phone = true, preferences = false))
    }

    @Test
    fun keepsRoomForChaptersAtLargeTypeOrInLandscape() {
        assertTrue(showContentsBook(530.dp, "Harbour Lights", 1f))
        assertTrue(showContentsBook(Dp.Unspecified, "Harbour Lights", 1.6f))
        assertFalse(showContentsBook(530.dp, "Harbour Lights", 1.6f))
        assertFalse(showContentsBook(250.dp, "Harbour Lights", 1f))
        assertFalse(showContentsBook(530.dp, " ", 1f))
    }
}
