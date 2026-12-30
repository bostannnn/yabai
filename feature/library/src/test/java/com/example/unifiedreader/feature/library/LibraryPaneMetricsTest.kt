package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPaneMetricsTest {
    private fun pane(
        width: Dp = 408.dp,
        height: Dp = 770.dp,
        fontScale: Float = 1f,
        content: LibraryFoldContent = LibraryFoldContent.Books,
    ) = libraryPaneMetrics(width, height, fontScale, content)

    @Test
    fun `the position shares the chip row without taking room from the tablet cover`() {
        for (height in listOf(480.dp, 640.dp, 770.dp)) {
            for (scale in listOf(1f, 1.3f)) {
                val single = pane(height = height, fontScale = scale)
                val pile = pane(height = height, fontScale = scale, content = LibraryFoldContent.Pile)
                assertEquals(single, pile)
                assertTrue(pile.coverTop >= 78.dp)
                assertTrue(pile.wordsEnd <= height)
            }
        }
    }

    @Test
    fun aTabletOnItsSideHasLoopsCover() {
        val pane = pane()
        assertEquals(236f, pane.cover.width.value, 0.5f)
        assertEquals(354f, pane.cover.height.value, 0.5f)
        assertEquals(82f, pane.coverTop.value, 4f)
        assertEquals(24f, (pane.wordsTop - pane.coverTop - pane.cover.height).value, 0.01f)
    }

    @Test
    fun theCoverAndItsWordsFitEveryPane() {
        listOf(350.dp, 400.dp, 420.dp).forEach { width ->
            listOf(480.dp, 560.dp, 716.dp, 960.dp, 1100.dp).forEach { height ->
                listOf(1f, 1.15f, 1.3f).forEach { fontScale ->
                    val pane = pane(width, height, fontScale)
                    val at = "$width x $height at $fontScale"
                    assertTrue(at, pane.coverTop >= 78.dp)
                    assertTrue(at, pane.wordsEnd <= height)
                    assertTrue(at, pane.cover.width >= 64.dp && pane.cover.width < width * 0.6f)
                }
            }
        }
    }

    @Test
    fun `every book has the same room for its title and the line under it`() {
        val pane = pane()
        assertEquals(46f, pane.titleLine.value, 0.01f)
        assertEquals(23f, pane.lineRoom.value, 0.01f)
        assertEquals(46f * 1.3f, pane(fontScale = 1.3f).titleLine.value, 0.01f)
        assertEquals(23f * 1.3f, pane(fontScale = 1.3f).lineRoom.value, 0.01f)
    }

    @Test
    fun theFrontCoverEndsInTheMiddleOfTheStrip() {
        val pane = pane()
        val rest = pane.coverAt(0f)
        assertEquals(pane.width.value / 2, rest.centerX.value, 0.01f)
        assertEquals(pane.coverCenterY.value, rest.centerY.value, 0.01f)
        assertEquals(1f, rest.scale, 0f)
        val small = pane.coverAt(1f)
        assertEquals(LibraryStrip.value / 2, small.centerX.value, 0.01f)
        assertEquals((StripCoverTop + StripCover.height / 2).value, small.centerY.value, 0.01f)
        assertEquals(StripCover.width.value, pane.cover.width.value * small.scale, 0.01f)
    }

    @Test
    fun theFrontCoverNeverLeavesTheColourOnItsWay() {
        val pane = pane()
        (0..100).map { it / 100f }.forEach { progress ->
            val cover = pane.coverAt(progress)
            val half = pane.cover.width * cover.scale / 2
            assertTrue("at $progress", cover.centerX + half <= pane.width - (pane.width - LibraryStrip) * progress)
            assertTrue("at $progress", cover.centerX - half >= 0.dp)
        }
    }

    @Test
    fun theEmptyColourBelowTheWordsOpensNoBook() {
        val pane = pane(height = 1000.dp)
        assertEquals(0, pane.booksAside(0.dp, pane.wordsEnd - 10.dp))
        assertNull(pane.booksAside(0.dp, pane.wordsEnd + 10.dp))
        assertNull(pane.booksAside(0.dp, pane.coverTop - 10.dp))
        assertEquals(1, pane.booksAside(pane.cover.width * 0.8f, pane.coverCenterY))
        assertEquals(-1, pane.booksAside(-pane.cover.width * 0.8f, pane.coverCenterY))
    }

    @Test
    fun withoutBooksOnlyALineStandsThere() {
        val pane = pane(content = LibraryFoldContent.Line)
        assertEquals(DpSize.Zero, pane.cover)
        assertTrue(pane.wordsTop > 78.dp && pane.wordsTop < 385.dp)
    }
}
