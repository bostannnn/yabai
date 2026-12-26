package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.AllLibraryFilterPanels
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryPageRange
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import java.io.File
import org.junit.Assume.assumeTrue
import org.junit.Test

/**
 * What Filters and Search show, written down for the iPhone's tests (`LibraryFilterOverview.json`). Every output comes
 * from the app's own code. Set YABAI_IOS_FIXTURES_DIR to write it, as for `IosFixtureWriterTest` in core:model.
 */
class IosFilterFixtureTest {
    private val functions = linkedMapOf<String, MutableList<Map<String, Any?>>>()

    @Test
    fun libraryFilterOverview() {
        val path = System.getenv("YABAI_IOS_FIXTURES_DIR")
        assumeTrue("Set YABAI_IOS_FIXTURES_DIR to emit iOS oracle fixtures", !path.isNullOrBlank())
        orders()
        options()
        picks()
        lines()
        covers()
        val directory = File(requireNotNull(path)).apply { mkdirs() }
        File(directory, "LibraryFilterOverview.json").writeText(json(mapOf("functions" to functions)) + "\n")
    }

    private fun case(function: String, input: Map<String, Any?>, output: Any?) {
        functions.getOrPut(function) { mutableListOf() } += mapOf("input" to input, "output" to output)
    }

    private fun orders() {
        val all = AllLibraryFilterPanels
        val cases = listOf(all, emptyList(), all.reversed(), listOf(LibraryFilterPanel.Author, LibraryFilterPanel.Genre)) +
            all.map { left -> all - left } + all.map { listOf(it) } + all.zipWithNext { a, b -> listOf(b, a) } +
            all.zipWithNext { a, b -> listOf(a, b) }
        cases.forEach { panels -> case("overviewOrder", mapOf("panels" to panels.names()), libraryFilterOverviewOrder(panels).names()) }
        all.forEach { panel ->
            case("panel", mapOf("panel" to panel.name), mapOf("opensInPlace" to panel.opensInPlace, "label" to panel.sectionLabel))
        }
    }

    private fun options() {
        val states = listOf(
            LibraryFilterState(),
            LibraryFilterState(genres = setOf("Zen"), libraries = setOf("8"), formats = setOf(FormatType.PDF)),
            LibraryFilterState(
                genres = setOf("Fantasy", "Art"), readingStatuses = setOf(LibraryReadingStatus.FINISHED),
                fileLocations = setOf(LibraryFileLocation.LOCAL),
            ),
        )
        val panels = AllLibraryFilterPanels.filter { it.opensInPlace }
        for (state in states) for (facets in listOf(counted, uncounted)) panels.forEach { options(it, state, facets) }
    }

    private fun options(panel: LibraryFilterPanel, state: LibraryFilterState, facets: LibraryFilterFacets) {
        listOf(2, OpenValueLimit).forEach { limit ->
            case(
                "sectionOptions",
                mapOf("panel" to panel.name, "state" to state.wire(), "counted" to !facets.counts.isEmpty, "limit" to limit),
                libraryFilterSectionOptions(panel, state, facets, titles, limit).map {
                    mapOf("label" to it.label, "count" to it.count, "selected" to it.selected)
                },
            )
        }
    }

    private fun picks() {
        val states = listOf(
            LibraryFilterState(),
            LibraryFilterState(
                genres = setOf("War"), libraries = setOf("8", "1"), formats = setOf(FormatType.PDF, FormatType.EPUB),
                authors = setOf("Zadie", "alma", "Bo", "Cy"), pages = LibraryPageRange(min = 150, max = 299), languages = setOf("English"),
                places = setOf("Japan"), times = setOf("1940s", "Cold War"), moods = setOf("Dark", "Funny", "Tense"),
                series = setOf("Star Courier"), publishers = setOf("Tor"), tags = setOf("Short"),
                readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS), fileLocations = setOf(LibraryFileLocation.LOCAL),
            ),
            LibraryFilterState(pages = LibraryPageRange(min = 500)), LibraryFilterState(pages = LibraryPageRange(max = 10)),
            LibraryFilterState(pages = LibraryPageRange(min = 100, max = 1000, includeUnknown = true)),
        )
        states.forEach { state ->
            AllLibraryFilterPanels.forEach { panel ->
                case("rowPicks", mapOf("panel" to panel.name, "state" to state.wire()), libraryFilterRowPicks(panel, state, titles))
            }
        }
    }

    private fun lines() {
        listOf(null, 0, 1, 2, 9, 41, 1_234).forEach { total ->
            listOf(0, 1, 9, 1_100, 1_234).forEach { read ->
                case("seriesLine", mapOf("total" to total, "read" to read), libraryFilterSeriesLine(total, read))
            }
        }
        listOf(0f, 0.002f, 0.006f, 0.01f, 0.12f, 0.996f, 1f).forEach { fraction ->
            listOf(false, true).forEach { finished ->
                case(
                    "readState", mapOf("fraction" to fraction, "isFinished" to finished),
                    librarySearchReadState(ItemProgressSummary(label = "", fraction = fraction, isFinished = finished)),
                )
            }
        }
        case("readState", mapOf("fraction" to null, "isFinished" to false), librarySearchReadState(null))
    }

    private fun covers() {
        val index = LibraryCoverIndex.of(books)
        val values = mapOf(
            LibraryFilterPanel.Genre to listOf("Fantasy", "HUMOUR", "War", "Poetry"),
            LibraryFilterPanel.Library to listOf("1", "2", "3"),
            LibraryFilterPanel.Tag to listOf("Short", "japan", "1940s"),
            LibraryFilterPanel.SetIn to listOf("Japan", "Tokyo", "France", "Paris"),
            LibraryFilterPanel.When to listOf("1940s", "1800s", "World War II", "19th century"),
            LibraryFilterPanel.Mood to listOf("Dark", "Funny"),
            LibraryFilterPanel.Author to listOf("Oona Fitch", "Ito", "Nobody"),
            LibraryFilterPanel.Publisher to listOf("Tor", "ace"),
            LibraryFilterPanel.Language to listOf("English", "Russian", "en"),
            LibraryFilterPanel.Series to listOf("Star Courier", "Lanterns"),
            LibraryFilterPanel.Format to listOf("EPUB"), LibraryFilterPanel.ReadingStatus to listOf("Finished"),
        )
        functions["books"] = books.map { it.wire() }.toMutableList()
        values.forEach { (panel, names) ->
            names.forEach { value ->
                case("coverBooks", mapOf("panel" to panel.name, "value" to value), index.books(panel, value).map { it.id })
            }
        }
    }

    private val titles = mapOf("1" to "Fiction", "2" to "Comics", "8" to "Essays")
    private val genres = listOf("Art", "Comics", "Fantasy", "History", "Humour", "Poetry", "War", "Western")
    private val uncounted = LibraryFilterFacets(
        formats = listOf(FormatType.CBZ, FormatType.PDF, FormatType.EPUB), libraries = listOf("8", "1", "2"),
        fileLocations = LibraryFileLocation.entries, genres = genres,
    )
    private val counted = uncounted.copy(
        counts = LibraryFilterFacetCounts(
            formats = mapOf(FormatType.EPUB to 28, FormatType.PDF to 4), libraries = mapOf("1" to 17, "2" to 4, "8" to 15),
            fileLocations = mapOf(LibraryFileLocation.LOCAL to 3),
            readingStatuses = mapOf(LibraryReadingStatus.FINISHED to 12, LibraryReadingStatus.NOT_STARTED to 16),
            genres = genres.associate { it.lowercase() to it.length },
        ),
    )

    private val books = listOf(
        book("mixed", "1", 1999, about(listOf("Fantasy", "Humour", "War"), listOf("Short", "Tokyo", "World War II"), "Oona Fitch")),
        book("a", "1", 2004, about(listOf("Fantasy"), listOf("Japan", "1940s"), "Ito", "Star Courier")),
        book("b", "2", 2001, about(listOf("Fantasy"), listOf("Japan", "19th century"), "Ito", "Star Courier")),
        book("c", "2", null, about(listOf("fantasy", "Humour"), listOf("Paris"), "Oona Fitch", "Star Courier")),
        book("d", "2", 2001, about(emptyList(), listOf("France", "short", "Short"), null, "star courier")),
        book("e", "1", 1950, about(listOf("War", "War"), listOf("Kyoto", "1943"), "Oona Fitch", "Lanterns")),
        book("f", "1", 1998, about(listOf("War", "Humour"), listOf("1880s", "Dark"), "Mae", "Star Courier")),
    )

    private fun about(genres: List<String>, tags: List<String>, author: String?, series: String? = null) = BookMetadata(
        genres = genres, tags = tags, authors = listOfNotNull(author), seriesName = series,
        moods = listOf(if (genres.size > 1) "Dark" else "Funny"),
    )

    private fun book(id: String, library: String, year: Int?, about: BookMetadata) = ReadableItem(
        id = id, sourceType = SourceType.GRIMMORY, libraryId = library, title = "Book $id", format = FormatType.EPUB, publishedYear = year,
        bookMetadata = about.copy(
            publishers = listOf(if (library == "1") "Tor" else "Ace"), languages = listOf(if (id < "d") "en" else "ru"),
        ),
    )

    private fun ReadableItem.wire(): Map<String, Any?> = mapOf(
        "id" to id, "library" to libraryId, "title" to title, "year" to publishedYear, "genres" to bookMetadata?.genres,
        "tags" to bookMetadata?.tags, "authors" to bookMetadata?.authors, "series" to bookMetadata?.seriesName,
        "moods" to bookMetadata?.moods, "publishers" to bookMetadata?.publishers, "languages" to bookMetadata?.languages,
    )

    private fun List<LibraryFilterPanel>.names() = map { it.name }

    private fun LibraryFilterState.wire(): Map<String, Any?> = mapOf(
        "formats" to formats.map { it.name }, "libraries" to libraries, "fileLocations" to fileLocations.map { it.name },
        "readingStatuses" to readingStatuses.map { it.name }, "authors" to authors, "series" to series, "publishers" to publishers,
        "genres" to genres, "tags" to tags, "languages" to languages, "places" to places, "times" to times, "moods" to moods,
        "pages" to pages?.let { mapOf("min" to it.min, "max" to it.max, "includeUnknown" to it.includeUnknown) },
    )

    private fun json(value: Any?): String = when (value) {
        null -> "null"
        is String -> "\"" + value.replace("\\", "\\\\").replace("\"", "\\\"") + "\""
        is Map<*, *> -> value.entries.joinToString(", ", "{", "}") { json(it.key) + ": " + json(it.value) }
        is Iterable<*> -> value.joinToString(if (value.any { it is Map<*, *> }) ",\n" else ", ", "[", "]") { json(it) }
        else -> value.toString()
    }
}
