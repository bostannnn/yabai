package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ParallelLibraryBodyTest {
    @Test
    fun jacketMovesOnlyWithinTheReservedGap() {
        assertEquals(0f, jacketDrift(-1, 14f), 0f)
        assertEquals(0f, jacketDrift(0, 14f), 0f)
        assertEquals(7.5f, jacketDrift(100, 14f), 0.001f)
        assertEquals(14f, jacketDrift(500, 14f), 0f)
    }

    @Test
    fun largeTypeStillFitsBesideTheJacketOnWideCards() {
        assertTrue(stackReadingJacket(245.dp, 1f))
        assertFalse(stackReadingJacket(360.dp, 1f))
        assertTrue(stackReadingJacket(360.dp, 1.6f))
        assertTrue(stackReadingJacket(510.dp, 2f))
        assertFalse(stackReadingJacket(650.dp, 2f))
        assertFalse(stackReadingJacket(1024.dp, 1.6f))
    }

    @Test
    fun dockReservesSpaceForTheGridBeforePlacingShelvesBesideIt() {
        assertEquals(350.dp, readingPaneWidth(1192.dp, 800.dp, 1f, 424.dp))
        assertNull(readingPaneWidth(1080.dp, 800.dp, 1f, 424.dp))
        assertNull(readingPaneWidth(1192.dp, 800.dp, 1.5f, 424.dp))
        assertNull(readingPaneWidth(1192.dp, 1280.dp, 1f, 424.dp))
    }

    @Test
    fun onlyWideLandscapePutsShelvesBesideTheGrid() {
        assertNull(readingPaneWidth(390.dp, 844.dp, 1f))
        assertNull(readingPaneWidth(960.dp, 1280.dp, 1f))
        assertNull(readingPaneWidth(839.dp, 650.dp, 1f))
        assertNull(readingPaneWidth(1192.dp, 800.dp, 1.5f))
        assertEquals(350.dp, readingPaneWidth(840.dp, 650.dp, 1f))
        assertEquals(420.dp, readingPaneWidth(1500.dp, 800.dp, 1f))
    }
}
