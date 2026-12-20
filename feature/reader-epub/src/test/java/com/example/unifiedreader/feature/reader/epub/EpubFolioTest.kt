package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EpubFolioTest {
    @Test
    fun spreadCountsFromTheLeadingPosition() {
        assertEquals("5–6 / 10", buildEpubDockPositionLabel(5, 10, 6))
        assertEquals("5–6 / 10\u2003 · \u20035 left", epubFolioLabel(5, 10, 6))
        assertEquals("10 / 10\u2003 · \u20030 left", epubFolioLabel(10, 10, null))
    }

    @Test
    fun repeatedBlankOrOutOfRangeColumnsDoNotAddPages() {
        listOf(null, 4, 5, 11).forEach { second ->
            assertEquals("5 / 10\u2003 · \u20035 left", epubFolioLabel(5, 10, second))
        }
        assertNull(epubFolioLabel(0, 10, 1))
        assertNull(epubFolioLabel(1, 0, null))
        assertNull(epubFolioLabel(11, 10, null))
    }

    @Test
    fun rtlScrubbingAndDrawingAreInverseEvenAtTheEdges() {
        assertEquals(1f, epubSliderFraction(-0.2f, true))
        assertEquals(0f, epubSliderFraction(1.2f, true))
        assertEquals(0.75f, epubSliderFraction(0.25f, true))
        assertEquals(0.25f, epubSliderFraction(0.25f, false))
        assertEquals(0.25f, epubSliderFraction(epubSliderFraction(0.25f, true), true))
    }
}
