package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.buildSeriesContainer
import com.example.unifiedreader.core.model.seriesCountLabel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class LibrarySeriesStacksTest {
    private val issues = (1..5).map { number ->
        ReadableItem(
            id = "$number", sourceType = SourceType.KAVITA, libraryId = "library",
            title = "Story $number", format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Story", issueNumber = "$number"),
        )
    }
    private val finished = ItemProgressSummary("Finished", 1f, isFinished = true)
    private val reading = ItemProgressSummary("Resume", 0.4f, lastReadAtEpochMillis = 10)

    @Test
    fun `untouched series shows its first three issues`() {
        assertEquals(LibrarySeriesStack(issues[0], issues.slice(1..2)), librarySeriesStack(issues, emptyMap()))
    }

    @Test
    fun `most recent unfinished issue leads and the ones behind keep reading order even if finished`() {
        val progress = mapOf("1" to reading.copy(lastReadAtEpochMillis = 5), "2" to reading, "3" to finished)
        assertEquals(LibrarySeriesStack(issues[1], issues.slice(2..3)), librarySeriesStack(issues, progress))
    }

    @Test
    fun `next after the last read issue leads with just one behind it`() {
        val progress = mapOf("3" to finished)
        assertEquals(LibrarySeriesStack(issues[3], listOf(issues[4])), librarySeriesStack(issues, progress))
    }

    @Test
    fun `finished series returns to the first cover without a next reading card`() {
        val progress = issues.associate { it.id to finished }
        assertNull(librarySeriesNextIssue(issues, progress))
        assertEquals(LibrarySeriesStack(issues[0], issues.slice(1..2)), librarySeriesStack(issues, progress))
    }

    @Test
    fun `last issue never wraps around to the first`() {
        assertEquals(LibrarySeriesStack(issues.last(), emptyList()), librarySeriesStack(issues, mapOf("5" to reading)))
    }

    @Test
    fun `one issue or none has no pile`() {
        assertNull(librarySeriesStack(issues.take(1), emptyMap()))
        assertNull(librarySeriesStack(emptyList(), emptyMap()))
    }

    @Test
    fun `a generated count belongs only in the metadata even on the largest tiles`() {
        val series = root(1)
        assertNull(series.gridByline(LibraryCoverImageVariant.GridLarge, series.title))
        assertNull(root(3).gridByline(LibraryCoverImageVariant.GridExtraLarge, series.title))
        val labels = LibraryReadingStatus.NOT_STARTED.gridLabels(LibraryCoverSize.Large, null, null, series.seriesCountLabel(), null)
        assertEquals("1 issue", labels.metadata)
    }

    @Test
    fun `spoken next issue keeps availability and omits the long title`() {
        assertEquals("Not on this device, next: Issue 2", coverStateDescription(true, issues[1]))
        assertEquals("next: Issue 1", coverStateDescription(false, issues[0]))
        assertNull(coverStateDescription(false, null))
    }

    @Test
    fun `visible roots and one more screen use real slots after the header`() {
        val roots = (1..9).map(::root)
        assertEquals(roots.slice(2..5), librarySeriesStackTargets(listOf(5, 6), 3, roots, emptyMap()))
        assertEquals(emptyList<ReadableItem>(), librarySeriesStackTargets(listOf(0, 1, 2), 3, roots, emptyMap()))
        assertEquals(roots.takeLast(1), librarySeriesStackTargets(listOf(11, 12), 3, roots, emptyMap()))
    }

    @Test
    fun `a gap between moving cards never turns into a catalog scan`() {
        val roots = (1..500).map(::root)
        val targets = librarySeriesStackTargets(listOf(0, 490), 0, roots, emptyMap())
        assertEquals(listOf(roots[0], roots[490], roots[491], roots[492]), targets)
    }

    @Test
    fun `paging holes stay in place and books issues and known series cost no lookup`() {
        val known = root(2)
        val items = listOf(null, root(1), known, issues.first(), root(3).copy(format = FormatType.EPUB), null, root(4), root(5))
        val seen = mapOf(known.id to known)
        assertEquals(listOf(root(1)), librarySeriesStackTargets(listOf(0, 1, 2), 0, items, seen))
        assertEquals(listOf(root(4), root(5)), librarySeriesStackTargets(listOf(4, 5), 0, items, seen))
    }

    @Test
    fun `known roots are asked for again after progress or membership changes`() {
        val series = root(3)
        val items = listOf(series)
        val seen = mapOf(series.id to series)
        assertEquals(emptyList<ReadableItem>(), librarySeriesStackTargets(listOf(0), 0, items, seen))
        assertEquals(items, librarySeriesStackTargets(listOf(0), 0, items, emptyMap()))
        val changed = listOf(series.copy(issueCount = 4))
        assertEquals(changed, librarySeriesStackTargets(listOf(0), 0, changed, seen))
    }

    @Test
    fun `a tile keeps the series' own cover for its first issue and never an issue's cover for the next one`() {
        val jacket = LibraryJacketIdentity("series")
        assertEquals("series", jacket.of(null))
        assertEquals("series", jacket.of("1"))
        assertEquals("2", jacket.of("2"))
        assertEquals("3", jacket.of("3"))
        assertEquals("series", LibraryJacketIdentity("series").of("2"))
    }

    private fun root(number: Int) = buildSeriesContainer(SourceType.KAVITA, "series-$number", issues.take(number))
}
