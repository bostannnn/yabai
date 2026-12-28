package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.reader.core.readerSliderFraction
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EpubFolioTest {
    @Test
    fun chapterTurnsReplaceOnlyTheRemainingBookCount() {
        assertEquals("225 / 684\u2003 · \u20036 left in chapter", epubFolioLabel(225, 684, null, chapterPagesLeft = 6))
        assertEquals("225 / 684\u2003 · \u2003459 left", epubFolioLabel(225, 684, null, chapterPagesLeft = null))
        assertEquals("225 / 684", buildEpubDockPositionLabel(225, 684))
        assertNull(epubFolioLabel(0, 684, null, chapterPagesLeft = 6))
    }

    @Test
    fun spreadKeepsBothPageNumbersAtTheEndOfAChapter() {
        assertEquals("3–4 / 11\u2003 · \u20031 left in chapter", epubFolioLabel(3, 11, 4, chapterPagesLeft = 1))
        assertEquals("5–6 / 11\u2003 · \u2003End of chapter", epubFolioLabel(5, 11, 6, chapterPagesLeft = 0))
    }

    @Test
    fun spreadCountsWhatIsLeftFromTheRightPage() {
        assertEquals("5–6 / 10", buildEpubDockPositionLabel(5, 10, 6))
        assertEquals("5–6 / 10\u2003 · \u20034 left", epubFolioLabel(5, 10, 6))
        assertEquals("1–2 / 2\u2003 · \u20030 left", epubFolioLabel(1, 2, 2))
        assertEquals("10 / 10\u2003 · \u20030 left", epubFolioLabel(10, 10, null))
    }

    @Test
    fun repeatedBlankOrOutOfRangeColumnsDoNotAddPages() {
        listOf(null, 4, 5, 11).forEach { second ->
            assertEquals("5 / 10\u2003 · \u20035 left", epubFolioLabel(5, 10, second))
            assertEquals(5, epubLastVisiblePage(5, 10, second))
        }
        assertNull(epubFolioLabel(0, 10, 1))
        assertNull(epubFolioLabel(1, 0, null))
        assertNull(epubFolioLabel(11, 10, null))
    }

    @Test
    fun theLastSpreadIsTheEndOfTheBookInTheDockToo() {
        assertEquals(1.0, epubDockProgress(0.9, epubLastVisiblePage(9, 10, 10), 10), 0.0)
        assertEquals(0.7, epubDockProgress(0.7, epubLastVisiblePage(7, 10, 8), 10), 0.0)
        // The place isn't known yet: a second page alone moves nothing.
        assertEquals(0, epubLastVisiblePage(0, 10, 1))
    }

    @Test
    fun rtlScrubbingAndDrawingAreInverseEvenAtTheEdges() {
        assertEquals(1f, readerSliderFraction(-0.2f, true))
        assertEquals(0f, readerSliderFraction(1.2f, true))
        assertEquals(0.75f, readerSliderFraction(0.25f, true))
        assertEquals(0.25f, readerSliderFraction(0.25f, false))
        assertEquals(0.25f, readerSliderFraction(readerSliderFraction(0.25f, true), true))
    }
}
