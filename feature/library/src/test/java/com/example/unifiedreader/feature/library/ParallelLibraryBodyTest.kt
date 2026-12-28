package com.example.unifiedreader.feature.library

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import kotlinx.coroutines.test.TestScope
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ParallelLibraryBodyTest {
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
    fun onlyAWideWindowOnItsSideHasAPane() {
        assertNull(readingPaneWidth(390.dp, 844.dp, 1f))
        assertNull(readingPaneWidth(960.dp, 1280.dp, 1f))
        assertNull(readingPaneWidth(839.dp, 650.dp, 1f))
        assertNull(readingPaneWidth(1192.dp, 800.dp, 1.5f))
        assertEquals(350.dp, readingPaneWidth(840.dp, 650.dp, 1f))
        assertEquals(420.dp, readingPaneWidth(1500.dp, 800.dp, 1f))
    }

    @Test
    fun aLowWindowHasTheListOverTheBooksHoweverWideItIs() {
        assertTrue(libraryListSlidesUp(1192.dp, 479.dp, 1f))
        assertFalse(libraryListSlidesUp(1192.dp, 480.dp, 1f))
    }

    @Test
    fun aSystemBarBeyondTheRailTakesNothingOfTheListsWay() {
        val places = LibrarySlidePlaces(window = 1034.dp, pane = 350.dp, rail = 88.dp, inset = 48.dp)
        assertEquals((-88).dp, places.edge(LibraryWidth.Full))
        assertEquals(1122.dp, places.shown(LibraryWidth.Full))
    }

    @Test
    fun theGripAtTheRailReachesBothSidesOfTheEdge() {
        val edge = 0.dp
        assertTrue(LibraryWidth.Rail.canGrab(edge - SlideGripOutside, edge))
        assertFalse(LibraryWidth.Rail.canGrab(edge - SlideGripOutside - 1.dp, edge))
        assertTrue(LibraryWidth.Rail.canGrab(edge + AppLayout.inset, edge))
        assertFalse(LibraryWidth.Rail.canGrab(edge + AppLayout.inset + 1.dp, edge))
    }

    @Test
    fun aListWithoutRailRoomCanHideItsStripAndBringItBack() {
        val places = LibrarySlidePlaces(window = 1192.dp, pane = 400.dp, strip = 108.dp)
        val reach = places.reach(bare = false)
        assertEquals(listOf(LibraryWidth.Rail, LibraryWidth.Strip, LibraryWidth.Pane), reach)
        assertEquals(LibraryWidth.Rail, librarySettles(places, 20.dp, 0f, reach))
        assertEquals(LibraryWidth.Rail, librarySettles(places, 90.dp, -900f, reach))
        assertEquals(LibraryWidth.Rail, librarySettles(places, 0.dp, -900f, reach))
        assertEquals(LibraryWidth.Strip, librarySettles(places, 20.dp, 900f, reach))
    }

    @Test
    fun fullKeepsTheHandleBesideTheCutoutAndTakesThePaperPastIt() {
        val places = LibrarySlidePlaces(window = 1034.dp, pane = 350.dp, rail = 88.dp, inset = 48.dp)
        assertEquals(LibraryWidth.entries, places.reach(bare = false))
        val position = LibraryListPosition(LibraryWidth.Full, LibraryWidth.Rail, TestScope())
        val slide = LibrarySlide(places, position, LibrarySheetCover(covers = false))
        assertEquals(Offset(-164f, 0f), slide.sheetCorner(Density(1f)))
        assertTrue(slide.laid.canGrab(slide.edge, slide.edge))
        assertTrue(slide.laid.canGrab(slide.edge + HandleTouch, slide.edge))
        assertFalse(slide.laid.canGrab(slide.edge - 1.dp, slide.edge))
        assertFalse(slide.laid.canGrab(slide.edge + HandleTouch + 1.dp, slide.edge))
    }
}
