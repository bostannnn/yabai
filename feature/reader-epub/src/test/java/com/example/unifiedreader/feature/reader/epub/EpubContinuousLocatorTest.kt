package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.util.Url
import org.readium.r2.shared.util.mediatype.MediaType
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class EpubContinuousLocatorTest {
    private val book = EpubBookProgress(
        pageCount = 10,
        chapterMarks = emptyList(),
        tocEntries = emptyList(),
        resourcePositions = listOf(EpubResourcePositions(1, 3), EpubResourcePositions(4, 6), EpubResourcePositions(10, 1)),
    )
    private val chapter = Locator(
        href = requireNotNull(Url.fromDecodedPath("OEBPS/part2.xhtml")),
        mediaType = MediaType.XHTML,
        title = "The eastern bank",
    )

    @Test
    fun weightedChapterUsesReadiumPageRoundingAndContinuousTotal() {
        val here = chapter.withContinuousProgression(0.25, 1, book, 3)
        assertEquals(6, here.locations.position)
        assertEquals(0.45, here.locations.totalProgression)
        assertEquals(0.25, here.locations.progression)
        assertEquals(chapter.href, here.href)
        assertEquals(chapter.title, here.title)
    }

    @Test
    fun adjacentResourcesMeetAtTheSameTotalAndSinglePositionCanStillAdvance() {
        val start = chapter.withContinuousProgression(0.0, 1, book, 3)
        val end = chapter.withContinuousProgression(1.0, 1, book, 3)
        val last = chapter.copy(href = requireNotNull(Url.fromDecodedPath("OEBPS/part3.xhtml")))
        assertEquals(4, start.locations.position)
        assertEquals(0.3, start.locations.totalProgression)
        assertEquals(9, end.locations.position)
        assertEquals(end.locations.totalProgression, last.withContinuousProgression(0.0, 2, book, 3).locations.totalProgression)
        val middle = last.withContinuousProgression(0.5, 2, book, 3)
        assertEquals(10, middle.locations.position)
        assertEquals(0.95, middle.locations.totalProgression)
        assertEquals(1.0, last.withContinuousProgression(1.1, 2, book, 3).locations.totalProgression)
    }

    @Test
    fun saveAndReopenKeepsSpineIndexAndExactLocalProgressionWithoutOldAnchor() {
        val original = chapter.copy(
            locations = Locator.Locations(fragments = listOf("earlier"), progression = 0.0),
            text = Locator.Text(highlight = "Earlier passage"),
        )
        val saved = buildReaderLocator(original.withContinuousProgression(0.37, 1, book, 3).withReadingOrderIndex(1))
        val restored = requireNotNull(
            ReaderProgressSnapshot(
                itemId = "epub",
                locatorType = saved.locatorType,
                page = saved.page,
                percent = saved.percent,
                cfi = saved.cfi,
                isFinished = false,
            ).toReadiumLocator(),
        )
        assertEquals(1, epubReadingOrderIndexOf(saved.cfi))
        assertEquals(chapter.href, restored.href)
        assertTrue(restored.locations.fragments.isEmpty())
        assertEquals(Locator.Text(), restored.text)
        assertEquals(0.37, restored.continuousProgression(1, book, 3), 0.0)
    }

    @Test
    fun restoreAcceptsLocalTotalAndPositionInThatOrder() {
        val original = Locator.Locations(progression = 0.8, totalProgression = 0.6, position = 4)
        assertEquals(0.8, chapter.copy(locations = original).continuousProgression(1, book, 3), 0.0)
        val totalOnly = original.copy(progression = null)
        assertEquals(0.5, chapter.copy(locations = totalOnly).continuousProgression(1, book, 3), 0.0)
        val pageOnly = Locator.Locations(position = 7)
        assertEquals(0.5, chapter.copy(locations = pageOnly).continuousProgression(1, book, 3), 0.0)
        assertEquals(0.0, chapter.continuousProgression(1, book, 3), 0.0)
    }

    @Test
    fun missingOrInvalidPositionsUseBoundedSpineFractions() {
        val empty = book.copy(pageCount = 0, resourcePositions = emptyList())
        val broken = book.copy(resourcePositions = listOf(EpubResourcePositions(1, 2), EpubResourcePositions(4, Int.MAX_VALUE)))
        for (metadata in listOf(empty, broken)) {
            val result = chapter.withContinuousProgression(0.5, 1, metadata, 3)
            assertEquals(2, result.locations.position)
            assertEquals(0.5, result.locations.totalProgression)
            assertEquals(0.0, chapter.withContinuousProgression(-1.0, 1, metadata, 3).locations.progression)
        }
        assertEquals(chapter, chapter.withContinuousProgression(Double.NaN, 1, book, 3))
        assertEquals(chapter, chapter.withContinuousProgression(0.5, 0, empty, 0))
    }
}
