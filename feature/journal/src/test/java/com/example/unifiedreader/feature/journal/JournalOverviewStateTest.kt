package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.lazy.LazyListState
import com.example.unifiedreader.ui.components.AppCardPileAnchor
import com.example.unifiedreader.ui.components.AppCardPilePlace
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalOverviewStateTest {
    @Test
    fun `each new list starts at its own saved offset before measurement`() {
        val places = JournalColumnPlaces()
        places.anchors[0].place = AppCardPilePlace(JournalSlot.Rhythm, offset = 315)
        places.anchors[1].place = AppCardPilePlace(JournalSlot.Sittings, offset = 640)
        val (left, right) = places.createLists()
        assertNotSame(left, right)
        assertEquals(315, left.firstVisibleItemScrollOffset)
        assertEquals(640, right.firstVisibleItemScrollOffset)
    }

    @Test
    fun `glass follows either visible column and ignores the hidden phone during loading`() {
        val state = JournalOverviewState(LazyListState(0, 40), AppCardPileAnchor(), JournalOverviewPlaces())
        assertFalse(state.scrolled)
        state.visible = listOf(state.single)
        assertTrue(state.scrolled)
        state.visible = JournalColumnPlaces().createLists()
        assertFalse(state.scrolled)
        for (index in 0..1) {
            val places = JournalColumnPlaces()
            places.anchors[index].place = AppCardPilePlace(JournalSlot.Pages, offset = 100)
            state.visible = places.createLists()
            assertTrue(state.scrolled)
            state.visible = emptyList()
            assertFalse(state.scrolled)
        }
    }
}
