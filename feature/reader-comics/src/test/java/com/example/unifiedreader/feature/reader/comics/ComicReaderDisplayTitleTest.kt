package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test

class ComicReaderDisplayTitleTest {
    @Test
    fun `the file title follows a repeated issue title`() {
        val item = displayTitleItem(
            title = "Neon-Ronin-002",
            comicMetadata = ComicMetadata(series = "Neon Ronin", issueTitle = "Neon Ronin #2", issueNumber = "2"),
        )

        assertEquals(ComicReaderTitles("Neon Ronin #2", "Neon-Ronin-002"), comicReaderTitles(item))
    }

    @Test
    fun `the first two writers come before the file name and after the volume`() {
        val metadata = ComicMetadata(
            series = "Star Courier",
            issueNumber = "2",
            writers = listOf(" Alex Kim ", "", "Robin Lee", "Sam Lin"),
        )
        val item = displayTitleItem("Star Courier 002", metadata)

        assertEquals(ComicReaderTitles("Star Courier #2", "Alex Kim, Robin Lee"), comicReaderTitles(item))
        assertEquals("Volume 3", comicReaderTitles(item.copy(comicMetadata = metadata.copy(volume = "3"))).subtitle)
    }

    @Test
    fun `a repeated file title leaves the subtitle empty`() {
        val item = displayTitleItem("STAR COURIER #2", ComicMetadata(series = "Star Courier", issueNumber = "2"))

        assertEquals(ComicReaderTitles("Star Courier #2", null), comicReaderTitles(item))
    }

    @Test
    fun `an issue with a title of its own shows it under the number`() {
        val item = displayTitleItem(
            title = "Swamp Thing (1986)",
            comicMetadata = ComicMetadata(
                series = "Swamp Thing (1986)",
                issueTitle = "Issue #52 - Natural Consequences",
                issueNumber = "52",
            ),
        )

        assertEquals(
            ComicReaderTitles("Swamp Thing (1986) #52", "Issue #52 - Natural Consequences"),
            comicReaderTitles(item),
        )
    }

    @Test
    fun `a volume that is the series' year reads as the year`() {
        val item = displayTitleItem(
            title = "Conan - The Legend 001",
            comicMetadata = ComicMetadata(series = "Conan: The Legend", issueNumber = "1", volume = "2003"),
        )

        assertEquals(ComicReaderTitles("Conan: The Legend #1", "2003"), comicReaderTitles(item))
    }

    @Test
    fun `a Kavita volume reads as the series over Volume 1`() {
        val item = displayTitleItem(
            title = "Chapter v1",
            comicMetadata = ComicMetadata(series = "Goodbye, Eri", issueTitle = "Chapter v1", issueNumber = "v1"),
        )

        assertEquals(ComicReaderTitles("Goodbye, Eri", "Volume 1"), comicReaderTitles(item))
    }

    @Test
    fun `the series over the file title, or the title alone without a series`() {
        assertEquals(
            ComicReaderTitles("One Piece", "Romance Dawn"),
            comicReaderTitles(displayTitleItem(title = "Romance Dawn", comicMetadata = ComicMetadata(series = "One Piece"))),
        )
        assertEquals(
            ComicReaderTitles("An Extraordinarily Long Comic Title", null),
            comicReaderTitles(displayTitleItem(title = "An Extraordinarily Long Comic Title", comicMetadata = null)),
        )
        assertEquals(
            ComicReaderTitles("One Piece", null),
            comicReaderTitles(displayTitleItem(title = "One Piece", comicMetadata = ComicMetadata(series = "One Piece"))),
        )
    }

    @Test
    fun `generated names and impossible numbers are left out`() {
        val volume = displayTitleItem(
            title = "Chapter -100000",
            comicMetadata = ComicMetadata(series = "One Piece", volume = "2"),
        )
        val badNumber = displayTitleItem(
            title = "Volume 2.cbz",
            comicMetadata = ComicMetadata(series = "One Piece", issueNumber = "-10000"),
        )

        assertEquals(ComicReaderTitles("One Piece", "Volume 2"), comicReaderTitles(volume))
        assertEquals(ComicReaderTitles("One Piece", "Volume 2.cbz"), comicReaderTitles(badNumber))
    }
}

private fun displayTitleItem(
    title: String,
    comicMetadata: ComicMetadata?,
): ReadableItem = ReadableItem(
    id = "local:item:comic",
    sourceType = SourceType.LOCAL,
    libraryId = "local:library",
    title = title,
    format = FormatType.CBZ,
    comicMetadata = comicMetadata,
)
