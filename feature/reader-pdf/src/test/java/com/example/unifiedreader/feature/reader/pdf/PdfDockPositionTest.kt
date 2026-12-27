package com.example.unifiedreader.feature.reader.pdf

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PdfDockPositionTest {
    @Test
    fun `the first page counts towards progress but sits at the start of the track`() {
        val first = PdfDockPosition(0, 10)
        assertEquals(0f, first.fraction, 0f)
        assertEquals("10%", first.percentLabel)
        assertEquals("1 / 10", first.label)
        assertFalse(first.canFinish)
    }

    @Test
    fun `preview snaps the strip and both labels to the same page`() {
        val preview = PdfDockPosition(0, 10, preview = 0.24f)
        assertEquals(2, preview.index)
        assertEquals(2f / 9f, preview.fraction, 0f)
        assertEquals("3 / 10", preview.label)
        assertEquals("30%", preview.percentLabel)
        assertEquals("Page 3 of 10 · 30%", PdfDockPosition(2, 10).footer)
    }

    @Test
    fun `only the committed last page offers Finish even while scrubbing`() {
        val preview = PdfDockPosition(1, 10, preview = 1f)
        assertEquals("10 / 10", preview.label)
        assertEquals("100%", preview.percentLabel)
        assertFalse(preview.canFinish)
        assertTrue(PdfDockPosition(9, 10, preview = 0f).canFinish)
        assertTrue(PdfDockPosition(9, 10).canFinish)
    }

    @Test
    fun `the dock and picker reserve 100 percent for the last page`() {
        val before = PdfDockPosition(198, 200)
        assertEquals("99%", before.percentLabel)
        assertEquals("Page 199 of 200 · 99%", before.footer)
        assertFalse(before.canFinish)
        assertEquals("100%", PdfDockPosition(199, 200).percentLabel)
    }

    @Test
    fun `a single page can finish and an unopened book cannot`() {
        val only = PdfDockPosition(0, 1)
        assertTrue(only.canFinish)
        assertEquals("100%", only.percentLabel)
        assertEquals(0f, only.fraction, 0f)
        val empty = PdfDockPosition(0, 0)
        assertFalse(empty.canFinish)
        assertEquals("", empty.label)
        assertEquals("0%", empty.percentLabel)
    }
}
