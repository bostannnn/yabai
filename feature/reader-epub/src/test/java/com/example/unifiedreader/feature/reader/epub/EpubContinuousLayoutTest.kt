package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EpubContinuousLayoutTest {
    private val book = EpubContinuousLayout(mapOf(0 to 1800, 1 to 400, 2 to 800, 3 to 300), last = 3, viewport = 800)

    @Test
    fun shortChaptersShareTheViewportAndCrossInBothDirections() {
        val origin = EpubScrollAnchor(0, 1600)
        assertEquals(
            listOf(
                EpubScrollSlice(0, -600, 800, 1000),
                EpubScrollSlice(1, 200, 400, 0),
                EpubScrollSlice(2, 600, 800, 0),
            ),
            book.slices(origin),
        )
        val advanced = book.move(origin, 672)
        assertEquals(EpubScrollAnchor(2, 72), advanced)
        assertEquals(origin, book.move(advanced, -672))
        assertEquals(EpubScrollAnchor(0, 0), book.move(origin, -4000))
    }

    @Test
    fun chapterClearanceScrollsWithTheLines() {
        val top = EpubScrollSlice(0, 0, 800, 0)
        assertEquals(75, top.placeText(75, 1200, 800).y)
        val middle = top.copy(scroll = 200).placeText(75, 1200, 800)
        assertEquals(0, middle.y)
        assertEquals(125, middle.scroll)
        val tail = top.copy(y = -46, scroll = 521).placeText(75, 1200, 800)
        assertEquals(-92, tail.y)
        assertEquals(400, tail.scroll)
    }

    @Test
    fun longDocumentScrollsInsideOneScreenOfWebView() {
        assertEquals(listOf(EpubScrollSlice(0, 0, 800, 565)), book.slices(EpubScrollAnchor(0, 565)))
        assertEquals(EpubScrollAnchor(1, 0), book.move(EpubScrollAnchor(0, 1500), 300))
    }

    @Test
    fun lastShortDocumentSharesScreenWithPrecedingText() {
        val near = EpubScrollAnchor(2, 299)
        val end = book.move(near, 200)
        assertEquals(EpubScrollAnchor(2, 300), end)
        assertTrue(book.atEnd(end))
        assertFalse(book.atEnd(near))
        assertEquals(end, book.move(end, 800))
        assertEquals(near, book.move(end, -1))
    }

    @Test
    fun unavailableNeighboursDoNotAdvanceOrFinishTheBook() {
        val incomplete = EpubContinuousLayout(mapOf(1 to 820), last = 2, viewport = 800)
        val here = EpubScrollAnchor(1, 400)
        assertEquals(EpubScrollAnchor(1, 0), incomplete.move(here, -420))
        assertFalse(incomplete.atEnd(here))
        assertEquals(1, incomplete.move(here, 640).resource)
    }

    @Test
    fun oneShortChapterNeverProducesANegativeOffset() {
        val single = EpubContinuousLayout(mapOf(0 to 350), last = 0, viewport = 800)
        val start = EpubScrollAnchor(0, 0)
        assertEquals(start, single.move(start, 900))
        assertTrue(single.atEnd(start))
    }
}
