package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.librarySearchTagSuggestions
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.job
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPanelSearchTest {
    @Test
    fun `only abc finishes when a and ab are replaced during their scans`() = runTest {
        val worker = ManualDispatcher()
        val search = LibraryPanelSearch(worker)
        val published = mutableListOf<String>()
        val rows = listOf(book("abc"), book("ab"), book("a"), book("other"))
        lateinit var requests: MutableStateFlow<LibrarySearchRequest>
        var finished = 0
        val catalog = object : AbstractList<ReadableItem>() {
            override val size = rows.size
            override fun get(index: Int): ReadableItem {
                // Run the input collector while the injected worker is in the middle of a book pass.
                if (index == 1 && requests.value.query != "abc") {
                    requests.value = requests.value.copy(query = if (requests.value.query == "a") "ab" else "abc")
                    testScheduler.runCurrent()
                }
                if (index == lastIndex) finished++
                return rows[index]
            }
        }
        // Series search has only the book pass, so every visit to the last row is a completed scan.
        requests = MutableStateFlow(request("a", catalog, inSeries = true))
        val collector = launch { search.collect(requests) { published += it.query } }
        testScheduler.runCurrent()
        assertTrue(published.isEmpty())
        repeat(3) {
            worker.runNext()
            testScheduler.runCurrent()
        }
        collector.cancelAndJoin()

        assertEquals(listOf(true, true, false), worker.jobs.map { it.isCancelled })
        assertEquals(1, finished)
        assertEquals(listOf("abc"), published)
    }

    @Test
    fun `book and tag scans reuse metadata until an equal list replaces the catalog`() = runTest {
        var reads = 0
        val tags = object : AbstractList<String>() {
            override val size = 1
            override fun get(index: Int): String {
                reads++
                return "Arcade"
            }
        }
        val search = LibraryPanelSearch(StandardTestDispatcher(testScheduler))
        val first = book("arc").copy(bookMetadata = BookMetadata(tags = tags))
        val second = first.copy()
        val items = listOf(first)
        val results = mutableListOf<LibrarySearchFindings>()
        val requests = MutableStateFlow(request("ar", items))
        val collector = launch { search.collect(requests) { results += it } }
        testScheduler.runCurrent()
        val initialReads = reads
        assertTrue(initialReads > 0)

        requests.value = request("arc", items)
        testScheduler.runCurrent()
        assertEquals(initialReads, reads)
        requests.value = request("arc", listOf(second))
        testScheduler.runCurrent()
        collector.cancelAndJoin()

        assertEquals(initialReads * 2, reads)
        assertEquals(listOf("ar", "arc", "arc"), results.map { it.query })
        assertTrue(results.all { it.suggestions.single().chip.value == "Arcade" })
        assertSame(first, results.first().items.single())
        assertSame(second, results.last().items.single())
    }

    @Test
    fun `books and tags keep the original ranking and issue ties`() = runTest {
        val books = listOf(
            book("Other").copy(bookMetadata = BookMetadata(tags = listOf("Café", "Japanese art", "Japan"))),
            book("Café Noir"),
            book("CAFÉ"),
            book("Night").copy(bookMetadata = BookMetadata(author = "Café", tags = listOf("Japan"))),
            book("Issue 10").copy(comicMetadata = ComicMetadata(series = "Road", issueNumber = "10")),
            book("Issue 2").copy(comicMetadata = ComicMetadata(series = "Road", issueNumber = "2")),
        )
        val search = LibraryPanelSearch(StandardTestDispatcher(testScheduler))
        for (inSeries in listOf(false, true)) {
            for (query in listOf("cafe\u0301", "CAFÉ", "cafe", "CaFÉ   no", "japan", "road", "absent")) {
                val expected = buildVisibleLibraryItems(
                    books, LibraryFilterState(), query, LibrarySortMode.TITLE, forceSeriesIssueOrder = inSeries,
                )
                val tags = if (inSeries) emptyList() else librarySearchTagSuggestions(books, query, LibraryTagSorting())
                val results = mutableListOf<LibrarySearchFindings>()
                search.collect(flowOf(request(query, books, inSeries))) { results += it }

                val found = results.single()
                assertEquals(query, found.query)
                assertEquals(query, expected, found.items)
                assertEquals(query, tags, found.suggestions)
            }
        }
    }

    @Test
    fun `recent six keep catalog ties with one progress lookup per source book`() {
        val times = listOf(2L, 7L, 5L, 7L, 5L, 5L, 0L, 5L, 8L, 9L, 5L, -1L)
        val items = times.indices.map { book("Book $it") } + book("Foreign").copy(sourceType = SourceType.KAVITA)
        val progress = items.mapIndexed { index, item ->
            item.id to ItemProgressSummary("", 0.1f, lastReadAtEpochMillis = times.getOrNull(index) ?: 99L)
        }.toMap()
        val source = SourceType.GRIMMORY
        val expected = items.filter { it.sourceType == source && progress.getValue(it.id).lastReadAtEpochMillis > 0L }
            .sortedByDescending { progress.getValue(it.id).lastReadAtEpochMillis }
            .take(6)
        var lookups = 0
        val counted = object : Map<String, ItemProgressSummary> by progress {
            override fun get(key: String): ItemProgressSummary? {
                lookups++
                return progress[key]
            }
        }

        assertEquals(expected, recentLibraryTitles(items, source, counted))
        assertEquals(times.size, lookups)
    }

    private fun request(query: String, items: List<ReadableItem>, inSeries: Boolean = false) =
        LibrarySearchRequest(query, LibrarySearchCatalog(items), inSeries, LibraryTagSorting(), null)

    private fun book(title: String) = ReadableItem(
        id = title, sourceType = SourceType.GRIMMORY, libraryId = "library", title = title, format = FormatType.EPUB,
    )

    private class ManualDispatcher : CoroutineDispatcher() {
        private val queued = ArrayDeque<Runnable>()
        val jobs = mutableListOf<Job>()

        override fun dispatch(context: CoroutineContext, block: Runnable) {
            jobs += context.job
            queued.addLast(block)
        }

        fun runNext() = queued.removeFirst().run()
    }
}
