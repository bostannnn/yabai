package com.example.unifiedreader.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class SeriesGroupingTest {
    @Test
    fun `kavita preserves group key fallbacks and container recognition`() {
        groupedSources.forEach { source ->
            val issue = seriesIssue(source)
            val key = "library::series-id"
            val container = buildSeriesContainer(source, key, listOf(issue))
            assertEquals(key, issue.seriesGroupKey())
            assertTrue(issue.belongsToSeries(key))
            assertFalse(issue.belongsToSeries("other::$key"))
            assertEquals(key, issue.comicSeriesPreferenceKey())
            assertFalse(issue.isSeriesContainer())
            assertEquals("${source.name.lowercase()}:series:$key", container.id)
            assertTrue(container.isSeriesContainer())
            assertTrue(container.copy(kind = ReadableItemKind.BOOK).isSeriesContainer())
            assertNull(container.seriesGroupKey())
            assertFalse(container.belongsToSeries(key))
            assertEquals(key, container.comicSeriesPreferenceKey())
            assertNull(container.copy(remoteId = " ").comicSeriesPreferenceKey())
            assertEquals("library::Series", issue.copy(remoteFileType = " ").seriesGroupKey())
            assertEquals("library::Issue", issue.copy(remoteFileType = null, comicMetadata = null).seriesGroupKey())
            assertNull(issue.copy(remoteFileType = null, comicMetadata = null, title = " ").seriesGroupKey())
            assertNull(issue.copy(kind = ReadableItemKind.BOOK).seriesGroupKey())
            assertNull(issue.copy(kind = ReadableItemKind.BOOK).comicSeriesPreferenceKey())
            assertFalse(container.copy(id = "other:series:$key").isSeriesContainer())
        }
    }

    @Test
    fun `kavita container keeps its exact field shape`() {
        val issues = seriesIssues(SourceType.KAVITA)
        val expected = expectedContainer(SourceType.KAVITA).copy(
            coverUrl = "https://example.test/api/Image/series-cover?seriesId=series-id&apiKey=test-key",
            comicMetadata = expectedMetadata.copy(locations = listOf("Tokyo", "Osaka")),
        )
        assertEquals(expected, buildSeriesContainer(SourceType.KAVITA, "library::series-id", issues))
    }

    @Test
    fun `kavita cover fallback and single issue wording are preserved`() {
        val kavita = seriesIssue(SourceType.KAVITA).copy(coverUrl = "https://example.test/fallback")
        assertEquals(kavita.coverUrl, buildSeriesContainer(SourceType.KAVITA, "key", listOf(kavita)).coverUrl)
        groupedSources.forEach { source ->
            val container = buildSeriesContainer(source, "key", listOf(seriesIssue(source)))
            assertEquals("1 issue", container.comicMetadata?.issueTitle)
            assertEquals(1, container.issueCount)
            assertEquals("1 issue", container.seriesCountLabel())
        }
    }

    @Test
    fun `a manga's container counts volumes`() {
        groupedSources.forEach { source ->
            val volumes = (1..4).map { number ->
                seriesIssue(source).let { it.copy(id = "v$number", comicMetadata = it.comicMetadata?.copy(issueNumber = "v$number")) }
            }
            assertEquals("4 volumes", buildSeriesContainer(source, "key", volumes).seriesCountLabel())
            assertEquals("1 volume", buildSeriesContainer(source, "key", volumes.take(1)).seriesCountLabel())
            assertNull(volumes.first().seriesCountLabel())
        }
    }

    @Test
    fun `grouping preserves direct roots issue order and existing containers`() {
        groupedSources.forEach { source ->
            val issues = seriesIssues(source)
            val book = issues.first().copy(id = "book", kind = ReadableItemKind.BOOK)
            val container = buildSeriesContainer(source, "library::series-id", issues)
            val items = listOf(issues[0], book, issues[1], container)
            val grouping = deriveSeriesGrouping(source, items)
            assertEquals(listOf(book, container, container), grouping.rootItems)
            assertEquals(mapOf("library::series-id" to issues), grouping.issuesBySeriesKey)
            assertEquals(
                listOf(LibraryGridRoot(book, listOf("book")), LibraryGridRoot(container, issues.map(ReadableItem::id))),
                deriveGridRootsWithMembers(source, listOf(book) + issues),
            )
        }
    }

    @Test
    fun `grimmory and local have no grouping even for comics or container shaped ids`() {
        listOf(SourceType.GRIMMORY, SourceType.BOOKORBIT, SourceType.LOCAL).forEach { source ->
            val item = seriesIssue(source).copy(id = "${source.name.lowercase()}:series:library::series-id")
            val items = listOf(item)
            assertNull(source.profile.seriesGrouping)
            assertNull(item.seriesGroupKey())
            assertNull(item.comicSeriesPreferenceKey())
            assertFalse(item.isSeriesContainer())
            assertFalse(item.belongsToSeries("library::series-id"))
            val grouping = deriveSeriesGrouping(source, items)
            assertSame(items, grouping.rootItems)
            assertTrue(grouping.issuesBySeriesKey.isEmpty())
            assertEquals(listOf(LibraryGridRoot(item, listOf(item.id))), deriveGridRootsWithMembers(source, items))
        }
    }

    @Test
    fun `same group key on different servers never mixes download members`() {
        val kavita = seriesIssue(SourceType.KAVITA)
        val grimmory = seriesIssue(SourceType.GRIMMORY)
        val items = listOf(kavita, grimmory)
        groupedSources.forEach { source ->
            val issue = items.first { it.sourceType == source }
            val container = buildSeriesContainer(source, "library::series-id", listOf(issue))
            assertEquals(listOf(issue), resolveRemoteDownloadActionItems(container, items))
            assertEquals(setOf(issue.id, container.id), trackedRemoteDownloadItemIds(issue, items))
            val grouping = deriveSeriesGrouping(source, items)
            assertEquals(listOf(issue), grouping.issuesBySeriesKey.getValue("library::series-id"))
        }
    }

    @Test
    fun `kavita catalog series key still accepts books`() {
        val book = seriesIssue(SourceType.KAVITA).copy(kind = ReadableItemKind.BOOK)
        assertNull(book.seriesGroupKey())
        assertEquals("library::series-id", book.kavitaCatalogSeriesKey())
        assertNull(book.copy(sourceType = SourceType.GRIMMORY).kavitaCatalogSeriesKey())
    }
}

private val groupedSources = listOf(SourceType.KAVITA)
private val expectedMetadata = ComicMetadata(
    series = "Series",
    issueTitle = "2 issues",
    publishers = listOf("Publisher", "Other"),
    genres = listOf("Adventure"),
    tags = listOf("Tag"),
    languages = listOf("en"),
)

private fun seriesIssue(source: SourceType): ReadableItem = ReadableItem(
    id = "${source.name.lowercase()}:item:1",
    sourceType = source,
    libraryId = "library",
    remoteId = "1",
    remoteFileId = "file-1",
    remoteFileType = "series-id",
    title = "Issue",
    format = FormatType.CBZ,
    kind = ReadableItemKind.COMIC,
    coverUrl = "https://example.test/api/Image/chapter-cover?chapterId=1&apiKey=test-key&extra=ignored",
    seriesCoverUrl = "https://example.test/series-cover",
    description = " ",
    addedAtEpochMillis = 10L,
    publishedYear = 2000,
    comicMetadata = ComicMetadata(
        series = "Series",
        publishers = listOf(" Publisher "),
        genres = listOf("Adventure"),
        tags = listOf("Tag"),
        languages = listOf("en"),
        locations = listOf("Tokyo"),
        writers = listOf("Writer"),
    ),
)

private fun seriesIssues(source: SourceType): List<ReadableItem> {
    val first = seriesIssue(source)
    return listOf(
        first,
        first.copy(
            id = "${source.name.lowercase()}:item:2",
            description = "Description",
            addedAtEpochMillis = 20L,
            publishedYear = 1999,
            comicMetadata = first.comicMetadata?.copy(publishers = listOf("publisher", "Other"), locations = listOf("Osaka")),
        ),
    )
}

private fun expectedContainer(source: SourceType): ReadableItem = ReadableItem(
    id = "${source.name.lowercase()}:series:library::series-id",
    sourceType = source,
    libraryId = "library",
    remoteId = "library::series-id",
    title = "Series",
    format = FormatType.CBZ,
    kind = ReadableItemKind.COMIC,
    description = "Description",
    addedAtEpochMillis = 20L,
    publishedYear = 1999,
    issueCount = 2,
    comicMetadata = expectedMetadata,
)
