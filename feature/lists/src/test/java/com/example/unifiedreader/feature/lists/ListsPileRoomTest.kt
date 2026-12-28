package com.example.unifiedreader.feature.lists

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Test

class ListsPileRoomTest {
    @Test
    fun `the last folder gets the room it needs to come to the front`() {
        // Under it: the viewport less the folder and the edges of the folders it covers, four at most.
        assertEquals(600.dp - 120.dp - 16.dp, listsPileRoom(600.dp, 120.dp, 8.dp, last = 2))
        assertEquals(600.dp - 120.dp - 32.dp, listsPileRoom(600.dp, 120.dp, 8.dp, last = 9))
    }

    @Test
    fun `a pile of one and a page that goes on after the folders keep the page as it is`() {
        assertEquals(0.dp, listsPileRoom(600.dp, 120.dp, 8.dp, last = 0))
        assertEquals(0.dp, listsPileRoom(600.dp, 120.dp, 8.dp, last = null))
    }
}
