package com.example.unifiedreader.data.grimmory

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class GrimmoryCatalogMetadataEnrichmentTest {
    @Test
    fun detailHoldOrPositionCancelsFalseCatalogReset() = runTest {
        val item = readableItem("7")
        val card = GrimmoryBookCatalogEntry(item, null, isExplicitUnreadReset = true, personalRating = 8)
        val detail = item.copy(bookMetadata = BookMetadata(genres = listOf("Fantasy")))
        val place = ReadingProgress(item.id, LocatorType.PERCENT, percent = 0.4)
        for (position in listOf(null, place)) {
            val api = object : GrimmoryApi by RecordingGrimmoryApi() {
                override suspend fun getBookEntry(accessToken: String, bookId: String) =
                    GrimmoryBookCatalogEntry(detail, position, readStatus = "PAUSED")
            }
            val merged = enrichGrimmoryJournalCatalogMetadata(api, "", listOf(card)).single()
            assertEquals(LibraryReadingStatus.ON_HOLD, merged.item.setAside)
            assertEquals(false, merged.isExplicitUnreadReset)
            assertEquals(position, merged.progress)
        }
    }

    @Test
    fun metadataOnlyDetailsPreserveTheCatalogHold() = runTest {
        val item = readableItem("7").copy(setAside = LibraryReadingStatus.ON_HOLD)
        val card = GrimmoryBookCatalogEntry(item, null, personalRating = 8, readStatus = "PAUSED")
        val detail = item.copy(setAside = null, bookMetadata = BookMetadata(genres = listOf("Fantasy")))
        val api = object : GrimmoryApi by RecordingGrimmoryApi() {
            override suspend fun getBookEntry(accessToken: String, bookId: String) = GrimmoryBookCatalogEntry(detail, null)
        }
        val enriched = enrichGrimmoryJournalCatalogMetadata(api, "", listOf(card)).single()
        assertEquals(detail.bookMetadata, enriched.item.bookMetadata)
        assertEquals(item.setAside, enriched.item.setAside)
    }

    @Test
    fun `journal metadata enrichment limits detail request attempts`() = runTest {
        val entries = (0 until 300).map { index ->
            GrimmoryBookCatalogEntry(
                item = readableItem(remoteId = "book-$index"),
                progress = null,
                personalRating = 8,
            )
        }
        val api = RecordingGrimmoryApi()

        val enrichedEntries = enrichGrimmoryJournalCatalogMetadata(
            api = api,
            accessToken = "token",
            entries = entries,
        )

        assertEquals(entries, enrichedEntries)
        assertEquals((0 until 256).map { index -> "book-$index" }, api.detailBookRequests)
    }
}

private class RecordingGrimmoryApi : GrimmoryApi {
    val detailBookRequests = mutableListOf<String>()

    override suspend fun login(
        username: String,
        password: String,
    ): GrimmorySession = error("Unused")

    override suspend fun getLibraries(
        accessToken: String,
    ): List<Library> = error("Unused")

    override suspend fun getBooks(
        accessToken: String,
        libraryId: String,
    ): List<ReadableItem> = error("Unused")

    override suspend fun getBookEntry(
        accessToken: String,
        bookId: String,
    ): GrimmoryBookCatalogEntry? {
        detailBookRequests += bookId
        return null
    }

    override fun bookContentUrl(
        bookId: String,
        bookType: String?,
    ): String = error("Unused")

    override fun bookCoverUrl(
        bookId: String,
    ): String = error("Unused")
}

private fun readableItem(
    remoteId: String,
): ReadableItem = ReadableItem(
    id = "grimmory:item:$remoteId",
    sourceType = SourceType.GRIMMORY,
    libraryId = "grimmory:library:1",
    remoteId = remoteId,
    title = "Book $remoteId",
    format = FormatType.EPUB,
    kind = ReadableItemKind.BOOK,
)
