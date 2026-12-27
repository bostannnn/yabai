package com.example.unifiedreader.core.model

import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryContextualFacetsTest {
    private val first = ReadableItem(
        id = "first",
        sourceType = SourceType.GRIMMORY,
        libraryId = "Books",
        title = "First",
        format = FormatType.EPUB,
        bookMetadata = BookMetadata(
            authors = listOf("Jo van Berg", "JO VAN BERG", "May Aster"),
            seriesName = "Cycle",
            publishers = listOf("Ink"),
            genres = listOf("Mystery"),
            tags = listOf("London", "England", "1850s", "19th century", "Spy"),
            languages = listOf("en"),
            moods = listOf("Dark"),
        ),
    )
    private val items = listOf(
        first,
        first.copy(id = "second", format = FormatType.PDF, bookMetadata = first.bookMetadata?.copy(genres = listOf("mystery"))),
        first.copy(
            id = "third", libraryId = "Comics", format = FormatType.CBZ, bookMetadata = null,
            comicMetadata = ComicMetadata(
                series = "Other", publishers = listOf("INK"), genres = listOf("Art"),
                languages = listOf("de"), tags = listOf("World War II", "Music"), locations = listOf("Berlin"),
            ),
        ),
        first.copy(id = "local", isLocalImport = true, bookMetadata = null),
        first.copy(id = "first", title = "Repeated id", bookMetadata = BookMetadata(author = "may aster", moods = listOf("Funny"))),
    )
    private val downloads = setOf("first")
    private val statuses = mapOf(
        "first" to LibraryReadingStatus.IN_PROGRESS,
        "second" to LibraryReadingStatus.FINISHED,
        "third" to LibraryReadingStatus.NOT_STARTED,
    )
    private val pages = mapOf("first" to 100, "third" to 1200, "local" to 9)
    private val tagKind: (String) -> LibraryTagKind = { tag -> libraryTagGuess(tag)?.kind ?: LibraryTagKind.THEME }

    @Test
    fun `one catalog pass matches the old per-panel results including counts and pages`() {
        val all = LibraryFilterState(
            formats = setOf(FormatType.EPUB), libraries = setOf("Books"), fileLocations = setOf(LibraryFileLocation.LOCAL),
            readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS), pages = LibraryPageRange(min = 100),
            authors = setOf("may aster"), series = setOf("Cycle"), publishers = setOf("INK"), genres = setOf("mystery"),
            tags = setOf("Spy"), languages = setOf("en"), places = setOf("England"), times = setOf("1800s"), moods = setOf("Dark"),
        )
        val filters = listOf(
            LibraryFilterState(), all, LibraryFilterState(formats = setOf(FormatType.CBR)),
            LibraryFilterState(pages = LibraryPageRange(max = 10, includeUnknown = true), places = setOf("England", "Germany")),
            LibraryFilterState(formats = setOf(FormatType.EPUB, FormatType.PDF), moods = setOf("Dark")),
        ) + LibraryFilterPanel.entries.map { all.visibleInPanels(listOf(it)) }
        for (filter in filters) {
            var reads = 0
            val counted = object : AbstractList<ReadableItem>() {
                override val size: Int get() = items.size
                override fun get(index: Int): ReadableItem {
                    reads++
                    return items[index]
                }
            }
            val actual = buildContextualLibraryFilterFacets(counted, filter, downloads, { statuses[it.id] }, { pages[it.id] }, tagKind)
            assertEquals(filter.toString(), perPanelFacets(filter), actual)
            assertEquals(filter.toString(), items.size, reads)
        }
    }

    // Before the single pass each dimension filtered the catalog with only its own picks cleared.
    private fun perPanelFacets(filters: LibraryFilterState): LibraryFilterFacets {
        fun without(panel: LibraryFilterPanel) = applyLibraryFilters(
            items, filters.visibleInPanels(LibraryFilterPanel.entries - panel), downloads, { statuses[it.id] }, { pages[it.id] },
        )
        val formatItems = without(LibraryFilterPanel.Format)
        val locationItems = without(LibraryFilterPanel.Location)
        val libraries = without(LibraryFilterPanel.Library)
        val authors = without(LibraryFilterPanel.Author)
        val series = without(LibraryFilterPanel.Series)
        val publishers = without(LibraryFilterPanel.Publisher)
        val genres = without(LibraryFilterPanel.Genre)
        val languages = without(LibraryFilterPanel.Language)
        val tags = buildLibraryTagFilterFacets(items, filters, tagKind, downloads, { statuses[it.id] }, { pages[it.id] })
        return LibraryFilterFacets(
            formats = buildLibraryFilterFacets(formatItems).formats,
            fileLocations = buildLibraryFilterFacets(locationItems, downloads).fileLocations,
            libraries = buildLibraryFilterFacets(libraries).libraries,
            authors = buildLibraryFilterFacets(authors).authors,
            series = buildLibraryFilterFacets(series).series,
            publishers = buildLibraryFilterFacets(publishers).publishers,
            genres = buildLibraryFilterFacets(genres).genres,
            languages = buildLibraryFilterFacets(languages).languages,
            counts = LibraryFilterFacetCounts(
                formats = tallyEnumFacet(formatItems, items.map(ReadableItem::format), ReadableItem::format),
                fileLocations = tallyEnumFacet(locationItems, items.map { it.fileLocation(downloads) }) { it.fileLocation(downloads) },
                readingStatuses = tallyEnumFacet(without(LibraryFilterPanel.ReadingStatus), LibraryReadingStatus.entries) {
                    statuses[it.id]
                },
                libraries = tallyTextFacet(libraries) { listOf(it.libraryId) }.counts,
                authors = tallyTextFacet(authors) { it.facetMetadata().authors }.counts,
                series = tallyTextFacet(series) { it.facetMetadata().series }.counts,
                publishers = tallyTextFacet(publishers) { it.facetMetadata().publishers }.counts,
                genres = tallyTextFacet(genres) { it.facetMetadata().genres }.counts,
                languages = tallyTextFacet(languages) { it.facetMetadata().languages }.counts,
                views = countLibraryViews(items, downloads) { statuses[it.id] },
            ),
            pages = buildLibraryPageHistogram(without(LibraryFilterPanel.Pages)) { pages[it.id] },
        ).withTagFacets(tags)
    }
}
