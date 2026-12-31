package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryPageRange
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.core.model.libraryPageBarIndex
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteLibraryId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryDerivedStateComputerTest {
    private val computer = LibraryDerivedStateComputer()

    @Test
    fun `switching back to same source reuses cached derived state`() {
        val libraries = listOf(
            Library(
                id = SourceType.KAVITA.remoteLibraryId("k-comics"),
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
            Library(
                id = SourceType.GRIMMORY.remoteLibraryId("s-comics"),
                sourceType = SourceType.GRIMMORY,
                title = "Grimmory Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val items = listOf(
            issue(
                id = "k-1",
                sourceType = SourceType.KAVITA,
                libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
                seriesKey = "akira",
                title = "Akira 1",
            ),
            issue(
                id = "s-1",
                sourceType = SourceType.GRIMMORY,
                libraryId = SourceType.GRIMMORY.remoteLibraryId("s-comics"),
                seriesKey = "berserk",
                title = "Berserk 1",
            ),
        )
        val baseInput = LibraryDerivedStateInput(
            selectedSource = SourceType.KAVITA,
            libraries = libraries,
            items = items,
            selectedLibraryFilters = LibraryFilterState(),
            selectedLibrarySearchQuery = "",
            selectedLibrarySortMode = LibrarySortMode.LAST_READ,
        )

        val first = computer.compute(baseInput)
        computer.compute(baseInput.copy(selectedSource = SourceType.GRIMMORY))
        val second = computer.compute(baseInput)

        assertSame(first, second)
    }

    @Test
    fun `progress-only change reuses cached filter facets`() {
        val libraries = listOf(
            Library(
                id = SourceType.KAVITA.remoteLibraryId("k-comics"),
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val items = listOf(
            issue(
                id = "k-1",
                sourceType = SourceType.KAVITA,
                libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
                seriesKey = "akira",
                title = "Akira 1",
            ),
            issue(
                id = "k-2",
                sourceType = SourceType.KAVITA,
                libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
                seriesKey = "berserk",
                title = "Berserk 1",
            ),
        )
        val baseInput = LibraryDerivedStateInput(
            selectedSource = SourceType.KAVITA,
            libraries = libraries,
            items = items,
            selectedLibrarySortMode = LibrarySortMode.LAST_READ,
            progressByItemId = mapOf(
                "k-1" to ItemProgressSummary(label = "Page 1", fraction = 0.1f, isFinished = false),
            ),
        )

        val facetsBefore = computer.compute(baseInput).selectedLibraryFilterFacets
        val facetsAfter = computer.compute(
            baseInput.copy(
                progressByItemId = mapOf(
                    "k-1" to ItemProgressSummary(label = "Page 2", fraction = 0.2f, isFinished = false),
                ),
            ),
        ).selectedLibraryFilterFacets

        // Reading progress advanced but read status is unchanged, so the expensive facets are reused.
        assertSame(facetsBefore, facetsAfter)
    }

    @Test
    fun `equal rating maps reuse cached derived state`() {
        val libraries = listOf(
            Library(
                id = SourceType.KAVITA.remoteLibraryId("k-comics"),
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val item = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
            seriesKey = "akira",
            title = "Akira 1",
        )
        val baseInput = LibraryDerivedStateInput(
            selectedSource = SourceType.KAVITA,
            libraries = libraries,
            items = listOf(item),
            selectedSeriesKeys = mapOf(SourceType.KAVITA to item.libraryId + "::akira"),
            progressByItemId = mapOf(
                item.id to ItemProgressSummary(
                    label = "Finished",
                    fraction = 1f,
                    isFinished = true,
                ),
            ),
            ratingByItemId = mapOf(item.id to 9),
        )

        val first = computer.compute(baseInput)
        val second = computer.compute(
            baseInput.copy(
                ratingByItemId = buildMap {
                    put(item.id, 9)
                },
            ),
        )

        assertSame(first, second)
    }

    @Test
    fun `ordered item scope flattens Kavita issues and preserves scope order`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val first = issue(
            id = "1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        )
        val second = issue(
            id = "2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 2",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = emptyList(),
                items = listOf(first, second),
                selectedLibrarySortMode = LibrarySortMode.TITLE,
                orderedItemScope = LibraryOrderedItemScope(
                    key = "reading-list",
                    itemIds = listOf(second.id, first.id),
                ),
            ),
        )

        assertEquals(listOf(second.id, first.id), derivedState.visibleItems.map(ReadableItem::id))
    }

    @Test
    fun `ordered item scope applies reading status filters without changing list order`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val first = issue(
            id = "1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        )
        val second = issue(
            id = "2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 2",
        )
        val finished = issue(
            id = "3",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 3",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = emptyList(),
                items = listOf(first, second, finished),
                selectedLibraryFilters = LibraryFilterState(
                    readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED),
                ),
                progressByItemId = mapOf(
                    finished.id to ItemProgressSummary(
                        label = "Finished",
                        fraction = 1f,
                        isFinished = true,
                    ),
                ),
                orderedItemScope = LibraryOrderedItemScope(
                    key = "reading-list",
                    itemIds = listOf(second.id, finished.id, first.id),
                ),
            ),
        )

        assertEquals(listOf(second.id, first.id), derivedState.visibleItems.map(ReadableItem::id))
    }

    @Test
    fun `quick local filter uses known locally available remote ids`() {
        val libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books")
        val item = ReadableItem(
            id = SourceType.GRIMMORY.remoteItemId("book-1"),
            sourceType = SourceType.GRIMMORY,
            libraryId = libraryId,
            remoteId = "book-1",
            title = "Remote Book",
            format = FormatType.EPUB,
        )

        val derivedState = computer.computeQuick(
            LibraryDerivedStateInput(
                selectedSource = SourceType.GRIMMORY,
                libraries = listOf(
                    Library(
                        id = libraryId,
                        sourceType = SourceType.GRIMMORY,
                        title = "Grimmory Books",
                        contentType = LibraryContentType.BOOKS,
                    ),
                ),
                items = listOf(item),
                selectedLibraryFilters = LibraryFilterState(
                    fileLocations = setOf(LibraryFileLocation.LOCAL),
                ),
                locallyAvailableRemoteItemIds = setOf(item.id),
            ),
        )

        assertEquals(listOf(item.id), derivedState.visibleItems.map(ReadableItem::id))
        assertEquals(listOf(LibraryFileLocation.LOCAL), derivedState.selectedLibraryFilterFacets.fileLocations)
    }

    @Test
    fun `reading status filter treats partially read root series as in progress`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val issueOne = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        )
        val issueTwo = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 2",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = listOf(
                    Library(
                        id = libraryId,
                        sourceType = SourceType.KAVITA,
                        title = "Kavita Comics",
                        contentType = LibraryContentType.COMICS,
                    ),
                ),
                items = listOf(issueOne, issueTwo),
                selectedLibraryFilters = LibraryFilterState(
                    readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS),
                ),
                progressByItemId = mapOf(
                    issueOne.id to ItemProgressSummary(
                        label = "50%",
                        fraction = 0.5f,
                        lastReadAtEpochMillis = 1_000L,
                    ),
                ),
            ),
        )

        assertEquals(listOf("Akira"), derivedState.visibleItems.map(ReadableItem::title))
    }

    @Test
    fun `a series counts once in the heading's menu, as the grid and Filters show it`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        fun volume(id: String, series: String) =
            issue(id = id, sourceType = SourceType.KAVITA, libraryId = libraryId, seriesKey = series, title = "$series $id")
        val items = listOf(
            volume("1", "read"), volume("2", "read"), volume("3", "begun"), volume("4", "begun"), volume("5", "opened"), volume("6", "new"),
        )
        val read = ItemProgressSummary(label = "", fraction = 1f, isFinished = true)
        val opened = ItemProgressSummary(label = "", fraction = 0.004f)
        val progress = mapOf(items[0].id to read, items[1].id to read, items[2].id to read, items[4].id to opened)
        fun compute(filters: LibraryFilterState) = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = listOf(
                    Library(id = libraryId, sourceType = SourceType.KAVITA, title = "Kavita Comics", contentType = LibraryContentType.COMICS),
                ),
                items = items,
                selectedLibraryFilters = filters,
                progressByItemId = progress,
            ),
        )
        val views = compute(LibraryFilterState()).selectedLibraryFilterFacets.counts.views

        assertEquals(4, views[LibraryView.All])
        assertEquals(1, views[LibraryView.InProgress])
        // A series whose one opened issue is still on its first page is not started either.
        assertEquals(2, views[LibraryView.NotStarted])
        listOf(LibraryView.InProgress, LibraryView.NotStarted, LibraryView.Library(libraryId)).forEach { view ->
            val shown = compute(LibraryFilterState().withView(view, SourceType.KAVITA))
            assertEquals("$view", views[view], shown.visibleItems.size)
            // Filters' tag sections count from this map, which knows a series by its issues.
            assertEquals(
                setOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.IN_PROGRESS, LibraryReadingStatus.FINISHED),
                shown.readingStatusByItemId.values.toSet(),
            )
        }
    }

    @Test
    fun `a root series is as long as all its issues for the pages filter, sort and counts`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val single = issue(id = "k-1", sourceType = SourceType.KAVITA, libraryId = libraryId, seriesKey = "akira", title = "Akira 1")
            .copy(pageCount = 24)
        val omnibus = issue(id = "k-2", sourceType = SourceType.KAVITA, libraryId = libraryId, seriesKey = "akira", title = "Akira 2")
            .copy(pageCount = 220)
        val unknown = issue(id = "k-3", sourceType = SourceType.KAVITA, libraryId = libraryId, seriesKey = "blame", title = "Blame 1")
        fun compute(range: LibraryPageRange) = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = listOf(
                    Library(id = libraryId, sourceType = SourceType.KAVITA, title = "Kavita Comics", contentType = LibraryContentType.COMICS),
                ),
                items = listOf(single, omnibus, unknown),
                selectedLibraryFilters = LibraryFilterState(pages = range),
            ),
        )

        // Akira is 24 + 220 = 244 pages: neither issue alone is in 240-300, the series is.
        val total = compute(LibraryPageRange(min = 240, max = 300))
        val longer = compute(LibraryPageRange(min = 300, includeUnknown = true))

        assertEquals(listOf("Akira"), total.visibleItems.map(ReadableItem::title))
        assertEquals(listOf("Blame"), longer.visibleItems.map(ReadableItem::title))
        val akiraId = total.visibleItems.single().id
        assertEquals(mapOf(akiraId to 244), total.pageCountByItemId)
        val histogram = total.selectedLibraryFilterFacets.pages
        assertEquals(1, histogram.bars[libraryPageBarIndex(244)])
        assertEquals(1, histogram.bars.sum())
        assertEquals(1, histogram.unknown)
    }

    @Test
    fun `download availability resolves series containers and raw shelf items`() {
        val libraries = listOf(
            Library(
                id = SourceType.KAVITA.remoteLibraryId("k-comics"),
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val issueOne = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
            seriesKey = "akira",
            title = "Akira 1",
        )
        val issueTwo = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
            seriesKey = "akira",
            title = "Akira 2",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = libraries,
                items = listOf(issueOne, issueTwo),
                selectedLibrarySortMode = LibrarySortMode.TITLE,
                downloadedRemoteItemIds = setOf(issueOne.id),
            ),
        )

        assertEquals(
            setOf("kavita:series:${issueOne.libraryId}::akira", issueTwo.id),
            derivedState.remoteDownloadActionAvailability.downloadableItemIds,
        )
        assertEquals(
            setOf("kavita:series:${issueOne.libraryId}::akira", issueOne.id),
            derivedState.remoteDownloadActionAvailability.deletableDownloadedItemIds,
        )
    }

    @Test
    fun `root browse does not synthesize aggregate series progress`() {
        val libraries = listOf(
            Library(
                id = SourceType.KAVITA.remoteLibraryId("k-comics"),
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val issueOne = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
            seriesKey = "akira",
            title = "Akira 1",
        )
        val issueTwo = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
            seriesKey = "akira",
            title = "Akira 2",
        )
        val progressByItemId = mapOf(
            issueOne.id to ItemProgressSummary(
                label = "Continue",
                fraction = 0.4f,
                lastReadAtEpochMillis = 42L,
            ),
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = libraries,
                items = listOf(issueOne, issueTwo),
                selectedLibrarySortMode = LibrarySortMode.TITLE,
                progressByItemId = progressByItemId,
            ),
        )

        assertEquals(progressByItemId, derivedState.displayProgressByItemId)
        assertEquals(1, derivedState.visibleItems.size)
        assertNull(derivedState.displayProgressByItemId[derivedState.visibleItems.single().id])
    }

    @Test
    fun `root series containers expose read progress when every issue is finished`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val libraries = listOf(
            Library(
                id = libraryId,
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val issueOne = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        )
        val issueTwo = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 2",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = libraries,
                items = listOf(issueOne, issueTwo),
                selectedLibrarySortMode = LibrarySortMode.TITLE,
                progressByItemId = mapOf(
                    issueOne.id to ItemProgressSummary(
                        label = "Finished",
                        fraction = 1f,
                        lastReadAtEpochMillis = 10L,
                        isFinished = true,
                    ),
                    issueTwo.id to ItemProgressSummary(
                        label = "Finished",
                        fraction = 1f,
                        lastReadAtEpochMillis = 20L,
                        isFinished = true,
                    ),
                ),
            ),
        )

        val seriesProgress = derivedState.displayProgressByItemId["kavita:series:${libraryId}::akira"]
        assertTrue(seriesProgress?.isComplete == true)
        assertEquals(20L, seriesProgress?.lastReadAtEpochMillis)
    }

    @Test
    fun `root last read sort still follows issue activity for series containers`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val libraries = listOf(
            Library(
                id = libraryId,
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val akiraIssue = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        )
        val blameIssue = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "blame",
            title = "Blame 1",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = libraries,
                items = listOf(akiraIssue, blameIssue),
                selectedLibrarySortMode = LibrarySortMode.LAST_READ,
                progressByItemId = mapOf(
                    akiraIssue.id to ItemProgressSummary(
                        label = "Continue",
                        fraction = 0.1f,
                        lastReadAtEpochMillis = 10L,
                    ),
                    blameIssue.id to ItemProgressSummary(
                        label = "Continue",
                        fraction = 0.2f,
                        lastReadAtEpochMillis = 20L,
                    ),
                ),
            ),
        )

        assertEquals(
            listOf("kavita:series:${libraryId}::blame", "kavita:series:${libraryId}::akira"),
            derivedState.visibleItems.map(ReadableItem::id),
        )
    }

    @Test
    fun `paged grid leaves visibleItems as the unsorted source set and skips the last-read sort`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val libraries = listOf(
            Library(
                id = libraryId,
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val akiraIssue = issue(id = "k-1", sourceType = SourceType.KAVITA, libraryId = libraryId, seriesKey = "akira", title = "Akira 1")
        val blameIssue = issue(id = "k-2", sourceType = SourceType.KAVITA, libraryId = libraryId, seriesKey = "blame", title = "Blame 1")
        val input = LibraryDerivedStateInput(
            selectedSource = SourceType.KAVITA,
            libraries = libraries,
            items = listOf(akiraIssue, blameIssue),
            selectedLibrarySortMode = LibrarySortMode.LAST_READ,
            progressByItemId = mapOf(
                akiraIssue.id to ItemProgressSummary(label = "Continue", fraction = 0.1f, lastReadAtEpochMillis = 10L),
                blameIssue.id to ItemProgressSummary(label = "Continue", fraction = 0.2f, lastReadAtEpochMillis = 20L),
            ),
        )

        val paged = computer.compute(input.copy(pagedGridActive = true))
        val inMemory = computer.compute(input.copy(pagedGridActive = false))

        // Same membership as the in-memory (sorted) view: the paged view drops nothing.
        assertEquals(
            inMemory.visibleItems.map(ReadableItem::id).toSet(),
            paged.visibleItems.map(ReadableItem::id).toSet(),
        )
        // The paged view leaves visibleItems as the raw source set (Room paging sorts the grid).
        assertEquals(paged.sourceItems, paged.visibleItems)
        // The in-memory view is last-read desc (blame @20 before akira @10); the paged view skips that
        // sort, so their orders differ — proving the per-progress-update re-sort no longer runs.
        assertEquals(
            listOf("kavita:series:${libraryId}::blame", "kavita:series:${libraryId}::akira"),
            inMemory.visibleItems.map(ReadableItem::id),
        )
        assertNotEquals(
            inMemory.visibleItems.map(ReadableItem::id),
            paged.visibleItems.map(ReadableItem::id),
        )
    }

    @Test
    fun `root date added sort puts newest series containers first`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val libraries = listOf(
            Library(
                id = libraryId,
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val olderIssue = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        ).copy(addedAtEpochMillis = 100L)
        val newerIssue = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "blame",
            title = "Blame 1",
        ).copy(addedAtEpochMillis = 300L)

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = libraries,
                items = listOf(olderIssue, newerIssue),
                selectedLibrarySortMode = LibrarySortMode.DATE_ADDED,
            ),
        )

        assertEquals(
            listOf("kavita:series:${libraryId}::blame", "kavita:series:${libraryId}::akira"),
            derivedState.visibleItems.map(ReadableItem::id),
        )
    }

    @Test
    fun `read rated items expose rating badge state`() {
        val item = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
            seriesKey = "akira",
            title = "Akira 1",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = emptyList(),
                items = listOf(item),
                selectedSeriesKeys = mapOf(SourceType.KAVITA to item.libraryId + "::akira"),
                progressByItemId = mapOf(
                    item.id to ItemProgressSummary(
                        label = "Finished",
                        fraction = 1f,
                        isFinished = true,
                    ),
                ),
                ratingByItemId = mapOf(item.id to 9),
            ),
        )

        assertEquals("4.5", derivedState.displayRatingByItemId[item.id]?.label)
    }

    @Test
    fun `root series containers expose average rating from rated issues`() {
        val libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
        val libraries = listOf(
            Library(
                id = libraryId,
                sourceType = SourceType.KAVITA,
                title = "Kavita Comics",
                contentType = LibraryContentType.COMICS,
            ),
        )
        val issueOne = issue(
            id = "k-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 1",
        )
        val issueTwo = issue(
            id = "k-2",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            seriesKey = "akira",
            title = "Akira 2",
        )

        val derivedState = computer.compute(
            LibraryDerivedStateInput(
                selectedSource = SourceType.KAVITA,
                libraries = libraries,
                items = listOf(issueOne, issueTwo),
                ratingByItemId = mapOf(
                    issueOne.id to 8,
                    issueTwo.id to 10,
                ),
            ),
        )

        assertEquals(
            "Avg 4.5",
            derivedState.displayRatingByItemId["kavita:series:${libraryId}::akira"]?.label,
        )
    }
}

internal fun issue(
    id: String,
    sourceType: SourceType,
    libraryId: String,
    seriesKey: String,
    title: String,
): ReadableItem = ReadableItem(
    id = "${sourceType.name.lowercase()}:item:$id",
    sourceType = sourceType,
    libraryId = libraryId,
    remoteId = id,
    remoteFileType = seriesKey,
    title = title,
    format = FormatType.CBZ,
    comicMetadata = ComicMetadata(
        series = seriesKey.replaceFirstChar(Char::titlecase),
        issueTitle = title,
    ),
)
