package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.reader.core.ReaderTapSide
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTarget
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EpubFacingPagesTest {
    @Test
    fun horizontalSlideTurnsTheStartingEdgeAndStopsOnSmallDrags() {
        assertEquals(ReaderTapSide.Right, epubPairedSwipeSide(dx = -90f, touchSlop = 10))
        assertEquals(ReaderTapSide.Left, epubPairedSwipeSide(dx = 90f, touchSlop = 10))
        assertNull(epubPairedSwipeSide(dx = 20f, touchSlop = 10))
        assertNull(epubPairedSwipeSide(dx = 0f, touchSlop = 10))
    }

    @Test
    fun pairedTurnsSkipOnlyTheVisibleResource() {
        assertEquals(6, emptySet<Int>().epubFacingDestination(4, 9, PageCurlTarget.Next, true, true))
        assertNull(emptySet<Int>().epubFacingDestination(4, 9, PageCurlTarget.Next, false, true))
        assertNull(emptySet<Int>().epubFacingDestination(8, 9, PageCurlTarget.Next, true, true))
    }

    @Test
    fun previousRespectsLongChaptersAndDirectNavigation() {
        assertEquals(4, setOf(4).epubFacingDestination(6, 9, PageCurlTarget.Previous, false, true))
        assertNull(setOf(4).epubFacingDestination(6, 9, PageCurlTarget.Previous, false, false))
        assertNull(emptySet<Int>().epubFacingDestination(6, 9, PageCurlTarget.Previous, true, true))
    }

    @Test
    fun rightToLeftChapterCountsBackFromFirstPage() {
        assertEquals(0, epubLogicalPageIndex(2, 3, rtl = true))
        assertEquals(2, epubLogicalPageIndex(0, 3, rtl = true))
        assertEquals(0, epubLogicalPageIndex(0, 3, rtl = false))
        assertEquals(0, epubLogicalPageIndex(0, 1, rtl = true))
    }
}
