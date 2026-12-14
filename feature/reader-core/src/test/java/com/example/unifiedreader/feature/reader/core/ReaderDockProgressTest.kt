package com.example.unifiedreader.feature.reader.core

import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderDockProgressTest {
    @Test
    fun pageRangeMatchesTheSeekHandlerInsteadOfCountingTheCurrentPageTwice() {
        val second = readerSeekRange(0.5f, 4)
        assertEquals(2, second.steps)
        assertEquals(1f / 3, second.current)
        assertEquals(0f, readerSeekRange(0.25f, 4).current)
        assertEquals(1f, readerSeekRange(1f, 4).current)
        assertEquals(1f, readerSeekRange(1f, 1).current)
        assertEquals(0.42f, readerSeekRange(0.42f, null).current)
    }

    @Test
    fun `rtl progress is drawn from the right edge`() {
        assertEquals(
            ReaderProgressFillRange(
                startFraction = 0.75f,
                endFraction = 1f,
            ),
            resolveReaderProgressFillRange(
                progress = 0.25f,
                readingDirection = ComicReadingDirection.RTL,
            ),
        )
    }

    @Test
    fun `rtl progress selection maps right edge to start of book`() {
        assertEquals(
            0f,
            resolveReaderProgressSelection(
                horizontalFraction = 1f,
                readingDirection = ComicReadingDirection.RTL,
            ),
        )
    }

    @Test
    fun `ltr progress selection remains left to right`() {
        assertEquals(
            0.25f,
            resolveReaderProgressSelection(
                horizontalFraction = 0.25f,
                readingDirection = ComicReadingDirection.LTR,
            ),
        )
    }
}
