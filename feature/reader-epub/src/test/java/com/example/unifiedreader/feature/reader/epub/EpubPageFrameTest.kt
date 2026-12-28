package com.example.unifiedreader.feature.reader.epub

import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Test

class EpubPageFrameTest {
    @Test
    fun `a paired spread counts only files beyond the visible pair in the first chapter`() {
        val files = (1..3).map { EpubResourcePositions(it, 1) }
        val page = EpubResourcePage(0, 1, nextResource = 1)
        val spread = EpubFrameLocation("one.xhtml", 0.0, 1, 3, 2, page)

        val left = spread.chapterPagesLeft(files, chapterEndPosition = 3)
        assertEquals("1–2 / 3\u2003 · \u2003End of chapter", epubFolioLabel(1, 3, 2, left))
        assertEquals(0, spread.chapterPagesLeft(files, chapterEndPosition = 2))
        assertEquals(1, spread.chapterPagesLeft(files, chapterEndPosition = 4))
        val single = spread.copy(secondSpreadPage = null, resourcePage = page.copy(nextResource = null))
        assertEquals(1, single.chapterPagesLeft(files, chapterEndPosition = 3))
    }

    @Test
    fun `strips are 56 dp on a tablet and 40 on a phone`() {
        assertEquals(56.dp, epubViewportSpacing(isLandscape = false, isCompact = false).containerInset)
        assertEquals(56.dp, epubViewportSpacing(isLandscape = true, isCompact = false).containerInset)
        assertEquals(40.dp, epubViewportSpacing(isLandscape = false, isCompact = true).containerInset)
    }

    @Test
    fun `a page is headed by its chapter, a spread by the book and the chapter`() {
        assertEquals(listOf("Chapter 1"), buildEpubPageHeads("The Lantern Keepers", " Chapter 1 ", isSpread = false, isChapterStart = false))
        assertEquals(
            listOf("The Lantern Keepers", "Chapter 1"),
            buildEpubPageHeads("The Lantern Keepers", "Chapter 1", isSpread = true, isChapterStart = false),
        )
    }

    @Test
    fun `no heads on a chapter's first page or without a chapter`() {
        assertEquals(emptyList<String>(), buildEpubPageHeads("The Lantern Keepers", "Chapter 1", isSpread = false, isChapterStart = true))
        assertEquals(emptyList<String>(), buildEpubPageHeads("The Lantern Keepers", null, isSpread = true, isChapterStart = false))
        assertEquals(emptyList<String>(), buildEpubPageHeads("The Lantern Keepers", "  ", isSpread = false, isChapterStart = false))
    }
}
