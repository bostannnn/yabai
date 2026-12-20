package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ParallelLibraryBodyTest {
    @Test
    fun readingJacketReservesRoomForTheSummaryAndCapsItsWidth() {
        assertEquals(124.dp, readingJacketWidth(350.dp, pane = false))
        assertEquals(133.dp, readingJacketWidth(324.dp, pane = true))
        assertEquals(108f, readingJacketWidth(300.dp, pane = false).value, 0.001f)
        assertEquals(124.dp, readingJacketWidth(760.dp, pane = false))
        assertEquals(124.dp, readingJacketWidth(300.dp, pane = true))
    }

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
    fun landscapeTabletFitsFourLargeCoversWithoutChangingTheSavedSize() {
        val content = 1192.dp // 1280 dp display minus the navigation rail.
        val pane = requireNotNull(readingPaneWidth(content, 716.dp, 1f))
        // 24 dp leading gutter and 16 dp against the divider leave a 360 dp reading card.
        assertEquals(360f, pane.value - 40f, 0.6f)
        fun besidePane(size: LibraryCoverSize) = libraryGridPresentation(
            content - pane, 24.dp, 24.dp, size.cellSizeDp, undockedMaxWidth = content,
        )
        val grid = besidePane(LibraryCoverSize.Large)
        assertEquals(LibraryGridSizeOption(176, 4), grid.selectedGridSize)
        assertTrue(grid.fixedColumns)
        assertEquals(LibraryGridSizeOption(96, 7), besidePane(LibraryCoverSize.Small).selectedGridSize)
        val largeArt = besidePane(LibraryCoverSize.Huge)
        assertEquals(LibraryGridSizeOption(240, 3), largeArt.selectedGridSize)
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
