package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.buildSeriesContainer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitPresentationTest {
    private val source = SourceType.BOOKORBIT
    private val root = "bookorbit:series:9"
    private val other = "bookorbit:series:10"

    private fun issue(id: Int, library: String, format: FormatType, key: Long = 9, grouped: Boolean = true) =
        ReadableItem(
            "bookorbit:item:$id", source, library, title = "Sample $id", format = format,
            comicMetadata = ComicMetadata(series = "Group", issueNumber = id.toString(), issueTitle = "Sample $id"),
            remoteSeries = RemoteSeries(key, id.toDouble(), grouped = grouped),
        )

    private val first = issue(1, "a", FormatType.CBZ)
    private val second = issue(2, "b", FormatType.CBR)
    private val seven = issue(3, "b", FormatType.CBZ).copy(remoteFileType = "CB7")
    private val sibling = issue(4, "a", FormatType.CBZ, 10)
    private val book = ReadableItem("bookorbit:item:5", source, "a", title = "Sample 5", format = FormatType.EPUB)

    @Test
    fun searchDetailsAndBadgesFollowTheSameGroupsAsTheMenu() {
        val computer = LibraryDerivedStateComputer()
        for (grouped in listOf(true, false, true)) {
            val members = listOf(second, seven).map { it.copy(remoteSeries = it.remoteSeries?.copy(grouped = grouped)) }
            val items = listOf(first, sibling, book) + members
            val input = LibraryDerivedStateInput(
                source, listOf(Library("a", source, "A"), Library("b", source, "B")), items,
                progressByItemId = mapOf(first.id to ItemProgressSummary("", 0.4f, currentPage = 4, pageCount = 10)),
                downloadedRemoteItemIds = setOf(second.id), locallyAvailableRemoteItemIds = setOf(second.id),
            )
            val state = computer.compute(input)
            val groupIds = if (grouped) setOf(root, other) else setOf(root, other, second.id, seven.id)
            assertEquals(groupIds + book.id, state.visibleItems.map { it.id }.toSet())
            val search = computer.compute(input.copy(selectedLibrarySearchQuery = "Group"))
            assertEquals(groupIds, search.visibleItems.map { it.id }.toSet())
            assertEquals(LibraryReadingStatus.IN_PROGRESS, state.readingStatusByItemId[root])
            assertEquals(if (grouped) 1 else 2, state.selectedLibraryFilterFacets.counts.views[LibraryView.Library("b")])
            assertEquals(grouped, root in state.remoteDownloadActionAvailability.deletableDownloadedItemIds)
            val series = computer.compute(input.copy(selectedSeriesKeys = mapOf(source to "9")))
            val expected = if (grouped) listOf(first.id, second.id, seven.id) else listOf(first.id)
            assertEquals(expected, series.sourceItems.map { it.id })
            val details = libraryBookPageRelated(first, items)
            assertEquals(expected.drop(1), details.moreInSeries.map { it.id })
            assertEquals(if (grouped) LibrarySeriesPosition(1, 3) else null, details.seriesPosition)
        }
    }

    @Test
    fun singleComicsUseTheirOwnTitleAndKavitaKeepsTheSeries() {
        for (item in listOf(first, second)) {
            val flat = item.copy(remoteSeries = item.remoteSeries?.copy(grouped = false))
            assertTrue(flat.gridTitle(false, false).contains(item.title))
            assertEquals(itemMixedIssueBrowsePrimaryText(flat), searchResultTitle(flat, false))
            val kavita = flat.copy(sourceType = SourceType.KAVITA, remoteSeries = null)
            assertEquals("Group", kavita.gridTitle(false, false))
            assertEquals("Group", searchResultTitle(kavita, false))
        }
    }

    @Test
    fun allMembersMustHaveLengthsAndStreamOnlyFilesNeverOfferADownload() {
        val input = LibraryDerivedStateInput(source, emptyList(), listOf(first, second.copy(pageCount = 12)))
        val computer = LibraryDerivedStateComputer()
        assertNull(computer.compute(input).pageCountByItemId[root])
        val opened = mapOf(first.id to ItemProgressSummary("", 0.4f, pageCount = 10))
        assertEquals(22, computer.compute(input.copy(progressByItemId = opened)).pageCountByItemId[root])
        assertNull(librarySeriesDownloadOffer(listOf(first, seven), emptyMap(), setOf(first.id), emptySet(), emptySet()))
        assertEquals(
            listOf(first) to false,
            librarySeriesDownloadOffer(listOf(first, seven), emptyMap(), emptySet(), emptySet(), emptySet()),
        )
    }

    @Test
    fun booksAndMixedCatalogsUseTheRightCountWords() {
        val books = listOf(1, 2).map {
            book.copy(id = "b$it", bookMetadata = BookMetadata(seriesName = "Group"),
                remoteSeries = RemoteSeries(9, it.toDouble(), grouped = true))
        }
        val series = buildSeriesContainer(source, "9", books)
        assertEquals("1 of 2 books on device", libraryBookPageRelated(series, books).partialDownloadLabel(setOf("b1")))
        fun label(kind: LibraryCatalogKind) =
            libraryGridHeading(kind, source, LibraryFilterState(), false, true, emptyMap(), emptyMap(), 1, 1).countSort
        assertEquals("Number of books", label(LibraryCatalogKind.Books))
        assertEquals("Series size", label(LibraryCatalogKind.Mixed))
        assertEquals("Number of issues", label(LibraryCatalogKind.Comics))
    }
}
