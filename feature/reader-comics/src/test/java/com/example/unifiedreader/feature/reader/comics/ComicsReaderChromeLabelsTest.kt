package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.feature.reader.core.readerPagePosition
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
    }

    @Test
    fun `the dock and picker reserve 100 percent for the final spread`() {
        val before = ComicDockPosition(99, setOf(197, 198), 200)
        assertEquals("99%", before.percentLabel)
        assertFalse(before.atEnd)
        assertEquals("100%", ComicDockPosition(100, setOf(199), 200).percentLabel)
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
    fun `TalkBack steps through spreads in reading order including a solo wide page`() {
        val pages = List(8) { ComicPageSpec("p$it", it, "Page $it") }
        for (direction in ComicReadingDirection.entries) {
            val spreads = buildComicPageSpreads(pages, direction, true, mapOf("p3" to ComicPageMetadata(200, 100)))
            val step = 1f / spreads.lastIndex
            for (index in 1..spreads.lastIndex) {
                val current = readerPagePosition(index, spreads.size)
                assertEquals(spreads[index - 1].resumePageIndex, spreads.accessiblePage(current - step, index))
                assertEquals(spreads[index].resumePageIndex, spreads.accessiblePage(current, index - 1))
            }
            assertEquals(0, spreads.accessiblePage(0f, 1))
            val two = spreads.take(2)
            assertEquals(0, two.accessiblePage(0.95f, 1))
            assertEquals(1, two.accessiblePage(0.05f, 0))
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
