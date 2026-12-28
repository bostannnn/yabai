package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import java.text.NumberFormat
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryHeaderTest {
    @Test
    fun `the whole series download is absent from search results`() {
        val series = LibrarySeriesPage("Series", LibrarySeriesKind.Issues, listOf(item("1", FormatType.CBZ)))
        assertTrue(showSeriesDownload(series, isSearching = false))
        assertFalse(showSeriesDownload(series, isSearching = true))
        assertFalse(showSeriesDownload(null, isSearching = false))
    }

    @Test
    fun `a series is named with its count, and its orders with its kind`() {
        val issue = item("1", FormatType.CBZ)
        val volume = issue.copy(comicMetadata = ComicMetadata(series = "Series", issueNumber = "v1"))
        val page = LibrarySeriesPage("Series", librarySeriesKind(listOf(issue)), listOf(issue))
        val manga = LibrarySeriesPage("Series", librarySeriesKind(listOf(volume)), listOf(volume), unreadFirst = false)

        assertEquals(LibraryGridHeading("Series", "1"), page.heading(counted = true))
        assertNull(page.heading(counted = false).count)
        assertEquals(listOf("Unread first", "Issue order"), page.sortOptions().map { it.label })
        assertEquals("Volume order", manga.sortOptions().single { it.selected }.label)
        assertEquals("Unread first", page.sortOptions().single { it.selected }.label)
        assertEquals(listOf(null, null), manga.sortOptions().map { it.order })
    }

    @Test
    fun `the wide title speaks only known counts and names the kind of item`() {
        val issue = item("1", FormatType.CBZ)
        val page = LibrarySeriesPage("Hack/Slash", LibrarySeriesKind.Issues, List(12) { issue })
        val volume = LibrarySeriesPage("Manga", LibrarySeriesKind.Volumes, listOf(issue))
        val loading = LibrarySeriesPage("Stories", LibrarySeriesKind.Books, emptyList(), loading = true)

        assertEquals("Hack/Slash, 12 issues", page.titleDescription(page.heading(counted = true)))
        assertEquals("Hack/Slash", page.titleDescription(page.heading(counted = false)))
        assertEquals("Manga, 1 volume", volume.titleDescription(volume.heading(counted = true)))
        assertEquals("Stories", loading.titleDescription(loading.heading(counted = true)))
    }

    @Test
    fun `series and progress counts use the same local thousands separator`() {
        val format = NumberFormat.getIntegerInstance()
        val issue = item("1", FormatType.CBZ)
        val page = LibrarySeriesPage("Series", LibrarySeriesKind.Issues, List(1474) { issue })
        val button = libraryInProgress(SourceType.KAVITA, LibraryFilterState(), mapOf(LibraryView.InProgress to 1001), 12) {}
        assertEquals(format.format(1474), page.heading(counted = true).count)
        assertEquals("Series, ${format.format(1474)} issues", page.titleDescription(page.heading(counted = true)))
        assertEquals(format.format(1001), button?.compact)
        assertEquals("${format.format(1001)} in progress", button?.label)
    }

    @Test
    fun `next issue is the one being read, the most recent if several`() {
        val issues = listOf(item("1", FormatType.CBZ), item("2", FormatType.CBZ), item("3", FormatType.CBZ))
        val progress = mapOf(
            "1" to started(fraction = 0.2f, lastRead = 5),
            "3" to started(fraction = 0.5f, lastRead = 9),
        )

        assertEquals(LibrarySeriesNext(issues[2], inProgress = true), librarySeriesNextIssue(issues, progress))
    }

    @Test
    fun `next issue follows the last finished one`() {
        val issues = listOf(item("1", FormatType.CBZ), item("2", FormatType.CBZ), item("3", FormatType.CBZ))

        assertEquals(
            LibrarySeriesNext(issues[2], inProgress = false),
            librarySeriesNextIssue(issues, mapOf("1" to finished(), "2" to finished())),
        )
        assertNull(librarySeriesNextIssue(issues, emptyMap()))
        assertNull(librarySeriesNextIssue(issues, mapOf("1" to started(0f, 10), "other" to finished())))
        assertNull(librarySeriesNextIssue(issues, issues.associate { it.id to finished() }))
    }

    private fun finished() = ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true, lastReadAtEpochMillis = 1)

    private fun started(fraction: Float, lastRead: Long) =
        ItemProgressSummary(label = "Resume", fraction = fraction, lastReadAtEpochMillis = lastRead)

    private fun item(id: String, format: FormatType, issueCount: Int? = null) = ReadableItem(
        id = id,
        sourceType = SourceType.KAVITA,
        libraryId = "library",
        title = "Item $id",
        format = format,
        issueCount = issueCount,
        comicMetadata = if (format == FormatType.CBZ) ComicMetadata(series = "Series", issueNumber = id) else null,
    )
}
