package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.deriveSeriesGrouping
import com.example.unifiedreader.core.model.isStreamOnly
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.core.model.resolveRemoteDownloadActionItems
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.core.model.volumeNumber
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitComicsTest {
    private fun cards(id: Long, fixtureName: String) = Exchange(
        "POST libraries/$id/books", fixture(fixtureName),
        body = """{"sort":[{"field":"addedAt","dir":"asc"}],"pagination":{"page":0,"size":3}}""",
    )

    @Test
    fun cardsAndDetailKeepBookFileAndSeriesDistinct() = withApi(
        cards(3, "library-books-comics"), cards(4, "library-books-manga"),
        Exchange("GET books/5069", fixture("book-detail-cbz")),
    ) {
        val comics = catalog.getBooksPage(BookOrbitQuery(3), size = 3).items.map {
            checkNotNull(it.toCatalogEntry(media::thumbnailUrl)).item
        }
        val issue = comics.first()
        assertEquals(ReadableItemKind.COMIC, issue.kind)
        assertEquals(FormatType.CBZ, issue.format)
        assertEquals("bookorbit:item:4395", issue.id)
        assertEquals("4363", issue.remoteFileId)
        assertEquals("4671", issue.seriesGroupKey())
        assertEquals("Sample seriesName 2", issue.comicMetadata?.series)
        assertEquals("Sample title 1", issue.comicMetadata?.issueTitle)
        assertEquals("1", issue.comicMetadata?.issueNumber)
        assertNull(issue.comicMetadata?.volumeNumber())
        val roots = deriveSeriesGrouping(SourceType.BOOKORBIT, comics.reversed()).rootItems
        assertEquals(comics[1].coverUrl, roots.single { it.id == "bookorbit:series:4661" }.coverUrl)

        val manga = catalog.getBooksPage(BookOrbitQuery(4), size = 3).items.last()
        val volume = checkNotNull(manga.toCatalogEntry(media::thumbnailUrl)).item
        assertEquals("4728", volume.remoteId)
        assertEquals("4696", volume.remoteFileId)
        assertEquals("5341", volume.seriesGroupKey())
        assertEquals("3", volume.comicMetadata?.volumeNumber())
        assertEquals(manga.title, volume.librarySecondaryText())

        val detail = catalog.getBook(5069)
        val item = checkNotNull(detail.toCatalogEntry(media::thumbnailUrl)).item
        assertEquals("6001", item.seriesGroupKey())
        assertEquals("5037", item.remoteFileId)
        assertEquals(detail.title, item.comicMetadata?.issueTitle)
        assertEquals("1", item.comicMetadata?.issueNumber)
    }

    @Test
    fun unfiledComicsStaySingleAndSevenZipNeverDownloads() {
        fun map(type: String) = checkNotNull(BookOrbitBook(
            id = 1, libraryId = 2, files = listOf(BookOrbitBookFile(3, type, "primary")),
        ).toCatalogEntry { "" }).item
        val rar = map("cbr")
        assertNull(rar.seriesGroupKey())
        assertEquals(FormatType.CBR, rar.format)
        assertFalse(rar.isStreamOnly())
        val seven = map("cb7")
        assertEquals("CB7", seven.remoteFileType)
        assertEquals(ReadableItemKind.COMIC, seven.kind)
        assertTrue(seven.isStreamOnly())
        assertTrue(resolveRemoteDownloadActionItems(seven, listOf(seven)).isEmpty())
    }

    @Test
    fun pageZeroUsesTheAuthenticatedMediaPath() = withApi(
        Exchange("GET cbz/files/5037/pages", fixture("cbz-pages")),
        Exchange("GET cbz/files/5037/pages/0", "image", contentType = "image/jpeg"),
    ) {
        assertEquals(30, media.getPageCount(5037))
        assertEquals("$ROOT/cbz/files/5037/pages/0", media.pageUrl(5037, 0))
        assertEquals("image", media.downloadPage(5037, 0).decodeToString())
    }
}
