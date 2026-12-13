package com.example.unifiedreader.feature.reader.pdf

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PdfReaderProgressTest {
    @Test
    fun `Next on the last page survives immediate close and disposal and reopens at the beginning`() {
        val finished = PdfReaderPosition().moveTo(3, 4).next(4)
        val close = requireNotNull(finished.forSave(4, true))
        val dispose = requireNotNull(finished.forSave(4, true))
        assertTrue(close.isFinished)
        assertEquals(close, dispose)
        assertEquals(0, reopen(dispose))
    }

    @Test
    fun `single page finish survives the first autosave and backgrounding`() {
        val finished = PdfReaderPosition().next(1)
        assertTrue(requireNotNull(finished.forSave(1, true)).isFinished)
        assertTrue(requireNotNull(finished.moveTo(1, 1).forSave(1, true)).isFinished)
    }

    @Test
    fun `moving back clears completion and returning to the final page alone does not finish`() {
        val previous = PdfReaderPosition(3).next(4).moveTo(2, 4)
        assertFalse(requireNotNull(previous.forSave(4, true)).isFinished)
        val last = requireNotNull(previous.next(4).forSave(4, true))
        assertFalse(last.isFinished)
        assertEquals(3, reopen(last))
    }

    @Test
    fun `restoring without navigation and waiting for hydration do not rewrite progress`() {
        assertNull(PdfReaderPosition(3).forSave(4, true))
        assertNull(PdfReaderPosition().moveTo(1, 4).forSave(4, false))
    }

    private fun reopen(position: PdfReaderPosition): Int = initialPdfPageIndex(
        ReaderProgressSnapshot("pdf", LocatorType.PAGE, page = position.pageIndex, isFinished = position.isFinished),
        pageCount = 4,
        openMode = ReaderOpenMode.Default,
    )
}
