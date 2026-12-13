package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.util.Url
import org.readium.r2.shared.util.mediatype.MediaType
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class EpubReadingPositionTest {
    private val progress = EpubReaderProgress()

    @Test
    fun `the last position can still have unread screens when leaving`() {
        val atEnd = isEpubBookEnd(true, false, pageIndex = 1, totalPages = 4, scrolledToResourceEnd = null)
        progress.record(location(2), 2, atEnd, readerTouched = true, visitingNote = false)
        val exit = requireNotNull(progress.forSave(pageCount = 2))
        assertFalse(exit.isFinished)
        assertEquals(2, exit.locator.page)
        assertEquals(0.5, exit.locator.percent)
    }

    @Test
    fun `background and exit keep completion when the final spread starts before the last position`() {
        val atEnd = isEpubBookEnd(true, false, pageIndex = 3, totalPages = 4, scrolledToResourceEnd = null)
        progress.record(location(8), 8, atEnd, readerTouched = true, visitingNote = false)
        val stop = requireNotNull(progress.forSave(pageCount = 10))
        assertTrue(stop.isFinished)
        assertEquals(10, stop.locator.page)
        assertEquals(1.0, stop.locator.percent)
        assertEquals(stop, progress.forSave(pageCount = 10))
        val reopened = ReaderProgressSnapshot(
            itemId = "epub",
            locatorType = stop.locator.locatorType,
            page = stop.locator.page,
            percent = stop.locator.percent,
            cfi = stop.locator.cfi,
            isFinished = stop.isFinished,
        ).toReadiumLocator()
        assertEquals(8, reopened?.locations?.position)
        assertEquals(0.5, reopened?.locations?.totalProgression)
    }

    @Test
    fun `returning to an earlier screen within the same position clears completion`() {
        progress.record(location(2), 2, true, readerTouched = true, visitingNote = false)
        assertTrue(requireNotNull(progress.forSave(2)).isFinished)
        progress.record(location(2), 2, false, readerTouched = true, visitingNote = false)
        assertFalse(requireNotNull(progress.forSave(2)).isFinished)
    }

    @Test
    fun `a visit to the last note keeps the original locator and completion through return`() {
        listOf(false, true).forEach { finished ->
            progress.record(location(8), 8, finished, readerTouched = true, visitingNote = false)
            val origin = requireNotNull(progress.forSave(10))
            assertFalse(progress.record(location(10), 10, true, readerTouched = true, visitingNote = true))
            assertEquals(origin, progress.forSave(10))
            progress.record(location(8), 8, finished, readerTouched = true, visitingNote = false)
            assertEquals(origin, progress.forSave(10))
        }
    }

    @Test
    fun `untouched restore at the end stays clean until explicit Next`() {
        repeat(2) {
            assertFalse(progress.record(location(8), 8, true, readerTouched = false, visitingNote = false))
        }
        assertNull(progress.forSave(10))
        assertTrue(progress.record(location(8), 8, true, readerTouched = true, visitingNote = false))
        assertTrue(requireNotNull(progress.forSave(10)).isFinished)
    }

    @Test
    fun `closing mid seek keeps the selected percentage without the old end flag or locator`() {
        progress.record(location(8), 8, true, readerTouched = true, visitingNote = false)
        progress.seek(0.25)
        val exit = requireNotNull(progress.forSave(10))
        assertFalse(exit.isFinished)
        assertNull(exit.locator.cfi)
        assertEquals(0.25, exit.locator.percent)
        progress.record(location(3), 3, false, readerTouched = true, visitingNote = false)
        assertEquals(3, progress.forSave(10)?.locator?.page)
    }

    private fun location(position: Int) = Locator(
        href = requireNotNull(Url.fromDecodedPath("/chapter-$position.xhtml")),
        mediaType = MediaType.XHTML,
        locations = Locator.Locations(position = position, totalProgression = 0.5),
    )
}
