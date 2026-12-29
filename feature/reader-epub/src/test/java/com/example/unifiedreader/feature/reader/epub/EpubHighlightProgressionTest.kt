package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EpubHighlightProgressionTest {
    private val book = EpubBookProgress(
        10, emptyList(), emptyList(),
        listOf(EpubResourcePositions(1, 2), EpubResourcePositions(3, 5), EpubResourcePositions(8, 3)),
    )

    @Test
    fun interpolatesWithinTheChapterAndEndsAtTheEndOfTheBook() {
        assertEquals(0.2, book.highlightProgression(1, 0.0, 0.4), 0.0)
        assertEquals(0.45, book.highlightProgression(1, 0.5, 0.4), 0.0)
        assertEquals(0.7, book.highlightProgression(1, 1.0, 0.4), 0.0)
        assertEquals(1.0, book.highlightProgression(2, 1.0, 0.9), 0.0)
        assertEquals(0.4, book.highlightProgression(1, null, 0.4), 0.0)
    }

    @Test
    fun missingPositionsStillOrderSelectionsOnTheSamePage() {
        val loading = book.copy(resourcePositions = emptyList())
        val later = loading.highlightProgression(1, 0.8, 0.4)
        val earlier = loading.highlightProgression(1, 0.2, 0.4)
        assertTrue(earlier > 0.4 && earlier < later && later < 0.40001)
    }
}
