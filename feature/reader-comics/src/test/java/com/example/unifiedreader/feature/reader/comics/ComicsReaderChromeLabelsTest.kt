package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.feature.reader.core.readerSeekPage
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ComicsReaderChromeLabelsTest {
    @Test
    fun `the dock and the Pages panel say where you are`() {
        assertEquals("2–3 / 8", comicDockPositionLabel(setOf(2, 1), pageCount = 8))
        assertEquals("5 / 8", comicDockPositionLabel(setOf(4), pageCount = 8))
        assertEquals("Pages 2–3 of 8", comicPagesPositionLabel(setOf(1, 2), pageCount = 8))
        assertEquals("Page 5 of 8", comicPagesPositionLabel(setOf(4), pageCount = 8))
        assertEquals("38%", comicPercentLabel(0.375f))
    }

    @Test
    fun `both halves of a spread preview the same range in either direction`() {
        val pages = List(8) { ComicPageSpec("p$it", it, "Page ${it + 1}") }
        for (direction in ComicReadingDirection.entries) {
            val spreads = buildComicPageSpreads(pages, direction, true, emptyMap())
            val first = spreads.comicDockPosition(spreads.indexOfPage(readerSeekPage(1f / 7f, pages.size)), pages.size)
            val second = spreads.comicDockPosition(spreads.indexOfPage(readerSeekPage(2f / 7f, pages.size)), pages.size)

            assertEquals(first, second)
            assertEquals("2–3 / 8", first.positionLabel)
            assertEquals("38%", first.percentLabel)
            assertEquals(2f / 7f, first.position, 0f)
            assertFalse(first.atEnd)
        }
    }

    @Test
    fun `a last RTL pair reaches the end while its anchor stays on the earlier page`() {
        val pages = List(5) { ComicPageSpec("p$it", it, "Page ${it + 1}") }
        val spreads = buildComicPageSpreads(pages, ComicReadingDirection.RTL, true, emptyMap())
        val position = spreads.comicDockPosition(spreads.lastIndex, pages.size)

        assertEquals("4–5 / 5", position.positionLabel)
        assertEquals("100%", position.percentLabel)
        assertEquals(1f, position.position, 0f)
        assertTrue(position.atEnd)
        assertEquals(3, spreads.last().resumePageIndex)
    }
}
