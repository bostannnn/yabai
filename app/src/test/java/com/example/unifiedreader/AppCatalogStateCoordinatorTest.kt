package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AppCatalogStateCoordinatorTest {
    private val localFilters = mapOf(
        SourceType.KAVITA to LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
    )

    @Test
    fun `local filter is pending only while remote local availability is unknown`() {
        val state = AppUiState(
            selectedSource = SourceType.KAVITA,
            libraryFiltersBySource = localFilters,
        )

        assertTrue(state.isSelectedLibraryLocalAvailabilityPending)
        assertFalse(state.copy(isRemoteItemLocalStateKnown = true).isSelectedLibraryLocalAvailabilityPending)
        assertFalse(
            state.copy(
                isRemoteItemLocalStateKnown = true,
                isRemoteItemLocalStateRefreshing = true,
            ).isSelectedLibraryLocalAvailabilityPending,
        )
        assertFalse(state.copy(selectedSource = SourceType.LOCAL).isSelectedLibraryLocalAvailabilityPending)
    }

    @Test
    fun `catalog snapshot preserves known series container local availability`() = runTest {
        val issue = seriesIssue("series-7")
        val seriesContainerId = seriesContainerId(SourceType.KAVITA, requireNotNull(issue.seriesGroupKey()))
        val libraries = catalogLibraries(LibraryContentType.COMICS)
        val harness = AppCatalogTestHarness(this, listOf(issue), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, emptySet())
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = AppUiState(
            items = listOf(issue),
            downloadedRemoteItemIds = emptySet(),
            locallyAvailableRemoteItemIds = setOf(seriesContainerId),
            remoteItemLocalStateItemIds = setOf(issue.id),
            remoteItemLocalAvailabilityScopeIds = setOf(issue.id, seriesContainerId),
            isRemoteItemLocalStateKnown = true,
        )
        val publishedStates = mutableListOf<AppUiState>()
        val pendingAvailabilityRefresh = downloadDataSource.pauseNextStoredDocumentItemIds()
        val updateState: AppUiStateUpdater = { reducer ->
            state = reducer(state)
            publishedStates += state
        }

        catalogStateCoordinator.observeCatalog(
            scope = backgroundScope,
            stateProvider = { state },
            updateState = updateState,
        )
        runCurrent()

        val quickSnapshotState = publishedStates.first()
        assertEquals(emptySet<String>(), quickSnapshotState.downloadedRemoteItemIds)
        assertEquals(setOf(seriesContainerId), quickSnapshotState.locallyAvailableRemoteItemIds)
        assertTrue(quickSnapshotState.isRemoteItemLocalStateKnown)
        assertTrue(quickSnapshotState.isRemoteItemLocalStateRefreshing)

        pendingAvailabilityRefresh.complete(Unit)
        runCurrent()
        advanceUntilIdle()
    }

    @Test
    fun `catalog scope change without local state marks local filter availability pending`() = runTest {
        val oldItem = sampleItem(
            id = "old-book",
            title = "Old Book",
            format = FormatType.EPUB,
        )
        val newItem = sampleItem(
            id = "new-book",
            title = "New Book",
            format = FormatType.EPUB,
        )
        val libraries = catalogLibraries(LibraryContentType.BOOKS)
        val harness = AppCatalogTestHarness(this, listOf(newItem), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, emptySet())
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                libraries = libraries,
                items = listOf(oldItem),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                remoteItemLocalStateItemIds = setOf(oldItem.id),
                remoteItemLocalAvailabilityScopeIds = setOf(oldItem.id),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val publishedStates = mutableListOf<AppUiState>()
        val pendingAvailabilityRefresh = downloadDataSource.pauseNextStoredDocumentItemIds()
        val updateState = harness.recomputingUpdater(backgroundScope, { state }) { nextState ->
            state = nextState
            publishedStates += nextState
        }

        catalogStateCoordinator.observeCatalog(
            scope = backgroundScope,
            stateProvider = { state },
            updateState = updateState,
        )
        runCurrent()

        val quickSnapshotState = publishedStates.first()
        assertEquals(setOf(newItem.id), quickSnapshotState.remoteItemLocalStateItemIds)
        assertFalse(quickSnapshotState.isRemoteItemLocalStateKnown)
        assertTrue(quickSnapshotState.isRemoteItemLocalStateRefreshing)
        assertTrue(quickSnapshotState.isSelectedLibraryLocalAvailabilityPending)
        assertTrue(quickSnapshotState.visibleItems.isEmpty())

        pendingAvailabilityRefresh.complete(Unit)
        advanceUntilIdle()
    }

    @Test
    fun `catalog snapshot preserves known local filter results until availability refresh completes`() = runTest {
        val item = sampleItem(id = "book-1", title = "Remote Book", format = FormatType.EPUB)
        val libraries = catalogLibraries(LibraryContentType.BOOKS)
        val harness = AppCatalogTestHarness(this, listOf(item), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(item.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                libraries = libraries,
                items = listOf(item),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                downloadedRemoteItemIds = setOf(item.id),
                locallyAvailableRemoteItemIds = setOf(item.id),
                remoteItemLocalStateItemIds = setOf(item.id),
                remoteItemLocalAvailabilityScopeIds = setOf(item.id),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val publishedStates = mutableListOf<AppUiState>()
        val pendingAvailabilityRefresh = downloadDataSource.pauseNextStoredDocumentItemIds()
        val updateState = harness.recomputingUpdater(backgroundScope, { state }) { nextState ->
            state = nextState
            publishedStates += nextState
        }

        catalogStateCoordinator.observeCatalog(
            scope = backgroundScope,
            stateProvider = { state },
            updateState = updateState,
        )
        runCurrent()

        val quickSnapshotState = publishedStates.first()
        assertEquals(setOf(item.id), quickSnapshotState.downloadedRemoteItemIds)
        assertEquals(setOf(item.id), quickSnapshotState.locallyAvailableRemoteItemIds)
        assertEquals(listOf(item.id), quickSnapshotState.visibleItems.map(ReadableItem::id))

        pendingAvailabilityRefresh.complete(Unit)
        advanceUntilIdle()
        assertEquals(setOf(item.id), state.downloadedRemoteItemIds)
        assertEquals(setOf(item.id), state.locallyAvailableRemoteItemIds)

        downloadDataSource.replaceStoredItemIds(emptySet())
        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { state },
            updateState = updateState,
            items = state.items,
        )
        advanceUntilIdle()
        assertEquals(emptySet<String>(), state.downloadedRemoteItemIds)
        assertEquals(emptySet<String>(), state.locallyAvailableRemoteItemIds)
        assertTrue(state.isRemoteItemLocalStateKnown)
        assertFalse(state.isRemoteItemLocalStateRefreshing)
        assertTrue(state.visibleItems.isEmpty())
    }

    @Test
    fun `known empty local filter renders while availability refresh discovers downloads`() = runTest {
        val item = sampleItem(id = "book-1", title = "Remote Book", format = FormatType.EPUB)
        val harness = AppCatalogTestHarness(this, listOf(item))
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, emptySet())
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                items = listOf(item),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                remoteItemLocalStateItemIds = setOf(item.id),
                remoteItemLocalAvailabilityScopeIds = setOf(item.id),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val updateState = harness.recomputingUpdater(this, { state }) { state = it }
        val pendingAvailabilityRefresh = downloadDataSource.pauseNextStoredDocumentItemIds(
            result = setOf(item.id),
        )

        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { state },
            updateState = updateState,
            items = state.items,
        )
        runCurrent()

        assertTrue(state.isRemoteItemLocalStateKnown)
        assertTrue(state.isRemoteItemLocalStateRefreshing)
        assertFalse(state.isSelectedLibraryLocalAvailabilityPending)
        assertTrue(state.visibleItems.isEmpty())

        pendingAvailabilityRefresh.complete(Unit)
        advanceUntilIdle()

        assertEquals(setOf(item.id), state.downloadedRemoteItemIds)
        assertEquals(setOf(item.id), state.locallyAvailableRemoteItemIds)
        assertTrue(state.isRemoteItemLocalStateKnown)
        assertFalse(state.isRemoteItemLocalStateRefreshing)
        assertEquals(listOf(item.id), state.visibleItems.map(ReadableItem::id))
    }

    @Test
    fun `catalog snapshot starts same scope availability refresh atomically`() = runTest {
        val item = sampleItem(id = "book-1", title = "Remote Book", format = FormatType.EPUB)
        val libraries = catalogLibraries(LibraryContentType.BOOKS)
        val harness = AppCatalogTestHarness(this, listOf(item), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, emptySet())
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                libraries = libraries,
                items = listOf(item),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                remoteItemLocalStateItemIds = setOf(item.id),
                remoteItemLocalAvailabilityScopeIds = setOf(item.id),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val publishedStates = mutableListOf<AppUiState>()
        val pendingAvailabilityRefresh = downloadDataSource.pauseNextStoredDocumentItemIds()
        val updateState = harness.recomputingUpdater(backgroundScope, { state }) { nextState ->
            state = nextState
            publishedStates += nextState
        }

        catalogStateCoordinator.observeCatalog(
            scope = backgroundScope,
            stateProvider = { state },
            updateState = updateState,
        )
        runCurrent()

        val quickSnapshotState = publishedStates.first()
        assertTrue(quickSnapshotState.isRemoteItemLocalStateKnown)
        assertTrue(quickSnapshotState.isRemoteItemLocalStateRefreshing)
        assertFalse(quickSnapshotState.isSelectedLibraryLocalAvailabilityPending)
        assertTrue(quickSnapshotState.visibleItems.isEmpty())

        pendingAvailabilityRefresh.complete(Unit)
        advanceUntilIdle()
    }

    @Test
    fun `series container scope change marks local availability pending`() = runTest {
        val oldIssue = seriesIssue("series-old")
        val newIssue = oldIssue.copy(remoteFileType = "series-new")
        val oldSeriesContainerId = seriesContainerId(SourceType.KAVITA, requireNotNull(oldIssue.seriesGroupKey()))
        val newSeriesContainerId = seriesContainerId(SourceType.KAVITA, requireNotNull(newIssue.seriesGroupKey()))
        val libraries = catalogLibraries(LibraryContentType.COMICS)
        val harness = AppCatalogTestHarness(this, listOf(newIssue), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(newIssue.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                libraries = libraries,
                items = listOf(oldIssue),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                downloadedRemoteItemIds = setOf(oldIssue.id),
                locallyAvailableRemoteItemIds = setOf(oldIssue.id, oldSeriesContainerId),
                remoteItemLocalStateItemIds = setOf(oldIssue.id),
                remoteItemLocalAvailabilityScopeIds = setOf(oldIssue.id, oldSeriesContainerId),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val publishedStates = mutableListOf<AppUiState>()
        val pendingAvailabilityRefresh = downloadDataSource.pauseNextStoredDocumentItemIds()
        val updateState = harness.recomputingUpdater(backgroundScope, { state }) { nextState ->
            state = nextState
            publishedStates += nextState
        }

        catalogStateCoordinator.observeCatalog(
            scope = backgroundScope,
            stateProvider = { state },
            updateState = updateState,
        )
        runCurrent()

        val quickSnapshotState = publishedStates.first()
        assertFalse(oldSeriesContainerId in quickSnapshotState.locallyAvailableRemoteItemIds)
        assertFalse(newSeriesContainerId in quickSnapshotState.locallyAvailableRemoteItemIds)
        assertFalse(quickSnapshotState.isRemoteItemLocalStateKnown)
        assertTrue(quickSnapshotState.isRemoteItemLocalStateRefreshing)
        assertTrue(quickSnapshotState.isSelectedLibraryLocalAvailabilityPending)
        assertTrue(quickSnapshotState.visibleItems.isEmpty())

        pendingAvailabilityRefresh.complete(Unit)
    }

    @Test
    fun `availability refresh derives series container local availability`() = runTest {
        val issue = seriesIssue("series-new")
        val seriesContainerId = seriesContainerId(SourceType.KAVITA, requireNotNull(issue.seriesGroupKey()))
        val libraries = catalogLibraries(LibraryContentType.COMICS)
        val harness = AppCatalogTestHarness(this, listOf(issue), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(issue.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                libraries = libraries,
                items = listOf(issue),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                remoteItemLocalStateItemIds = setOf(issue.id),
                remoteItemLocalAvailabilityScopeIds = setOf(issue.id, seriesContainerId),
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val updateState = harness.recomputingUpdater(this, { state }) { state = it }

        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { state },
            updateState = updateState,
            items = state.items,
        )
        advanceUntilIdle()

        assertEquals(setOf(issue.id), state.downloadedRemoteItemIds)
        assertEquals(setOf(issue.id, seriesContainerId), state.locallyAvailableRemoteItemIds)
        assertTrue(state.isRemoteItemLocalStateKnown)
        assertFalse(state.isRemoteItemLocalStateRefreshing)
        assertEquals(listOf(seriesContainerId), state.visibleItems.map(ReadableItem::id))
    }

    @Test
    fun `availability refresh lands while a library recompute holds the screen back`() = runTest {
        val issue = sampleItem(id = "issue-1", title = "Akira 1", format = FormatType.CBZ)
        val libraries = catalogLibraries(LibraryContentType.COMICS)
        val harness = AppCatalogTestHarness(this, listOf(issue), libraries)
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(issue.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var latestState = AppUiState(
            libraries = libraries,
            items = listOf(issue),
            selectedSource = SourceType.KAVITA,
            hydratedSources = setOf(SourceType.KAVITA),
        )
        // A Kavita recompute is pending: updates go into its latest state, and the screen keeps the
        // state it showed before them until the recompute lands.
        val shownState = latestState
        val updateState: AppUiStateUpdater = { reducer -> latestState = reducer(latestState) }

        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { shownState },
            updateState = updateState,
            items = latestState.items,
        )
        assertTrue(latestState.isRemoteItemLocalStateRefreshing)
        advanceUntilIdle()

        assertEquals(setOf(issue.id), latestState.downloadedRemoteItemIds)
        assertTrue(latestState.isRemoteItemLocalStateKnown)
        assertFalse(latestState.isRemoteItemLocalStateRefreshing)
    }

    @Test
    fun `availability refresh failure settles pending state with preserved known ids`() = runTest {
        val item = sampleItem(id = "book-1", title = "Remote Book", format = FormatType.EPUB)
        val harness = AppCatalogTestHarness(this, listOf(item))
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(item.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                items = listOf(item),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                downloadedRemoteItemIds = setOf(item.id),
                locallyAvailableRemoteItemIds = setOf(item.id),
                remoteItemLocalStateItemIds = setOf(item.id),
                remoteItemLocalAvailabilityScopeIds = setOf(item.id),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val updateState = harness.recomputingUpdater(this, { state }) { state = it }
        downloadDataSource.failNextStoredDocumentItemIds()

        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { state },
            updateState = updateState,
            items = state.items,
        )
        advanceUntilIdle()

        assertEquals(setOf(item.id), state.downloadedRemoteItemIds)
        assertEquals(setOf(item.id), state.locallyAvailableRemoteItemIds)
        assertTrue(state.isRemoteItemLocalStateKnown)
        assertFalse(state.isRemoteItemLocalStateRefreshing)
        assertEquals(listOf(item.id), state.visibleItems.map(ReadableItem::id))
    }

    @Test
    fun `availability refresh failure keeps unknown availability pending`() = runTest {
        val item = sampleItem(id = "book-1", title = "Remote Book", format = FormatType.EPUB)
        val harness = AppCatalogTestHarness(this, listOf(item))
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(item.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = AppUiState(
            items = listOf(item),
            selectedSource = SourceType.KAVITA,
            libraryFiltersBySource = localFilters,
            remoteItemLocalStateItemIds = setOf(item.id),
            remoteItemLocalAvailabilityScopeIds = setOf(item.id),
            hydratedSources = setOf(SourceType.KAVITA),
        )
        val updateState: AppUiStateUpdater = { reducer ->
            state = reducer(state)
        }
        downloadDataSource.failNextStoredDocumentItemIds()

        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { state },
            updateState = updateState,
            items = state.items,
        )
        advanceUntilIdle()

        assertFalse(state.isRemoteItemLocalStateKnown)
        assertFalse(state.isRemoteItemLocalStateRefreshing)
        assertTrue(state.isSelectedLibraryLocalAvailabilityPending)
    }

    @Test
    fun `stale availability refresh does not overwrite newer local state`() = runTest {
        val item = sampleItem(id = "book-1", title = "Remote Book", format = FormatType.EPUB)
        val harness = AppCatalogTestHarness(this, listOf(item))
        val downloadDataSource = ControlledRemoteDownloadDataSource(SourceType.KAVITA, setOf(item.id))
        val catalogStateCoordinator = harness.coordinator(listOf(downloadDataSource))
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(
                items = listOf(item),
                selectedSource = SourceType.KAVITA,
                libraryFiltersBySource = localFilters,
                downloadedRemoteItemIds = setOf(item.id),
                locallyAvailableRemoteItemIds = setOf(item.id),
                remoteItemLocalStateItemIds = setOf(item.id),
                remoteItemLocalAvailabilityScopeIds = setOf(item.id),
                isRemoteItemLocalStateKnown = true,
                hydratedSources = setOf(SourceType.KAVITA),
            ),
        )
        val updateState = harness.recomputingUpdater(this, { state }) { state = it }
        val staleScan = downloadDataSource.pauseNextStoredDocumentItemIds(
            result = setOf(item.id),
        )

        catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
            scope = this,
            stateProvider = { state },
            updateState = updateState,
            items = state.items,
        )
        runCurrent()
        updateState { currentState ->
            currentState.withRemoteItemLocalState(
                downloadedRemoteItemIds = emptySet(),
                locallyAvailableRemoteItemIds = emptySet(),
                isKnown = true,
            )
        }
        staleScan.complete(Unit)
        advanceUntilIdle()

        assertEquals(emptySet<String>(), state.downloadedRemoteItemIds)
        assertEquals(emptySet<String>(), state.locallyAvailableRemoteItemIds)
        assertTrue(state.visibleItems.isEmpty())
    }

    private fun catalogLibraries(contentType: LibraryContentType) = listOf(
        Library(
            id = SourceType.KAVITA.remoteLibraryId("k-comics"),
            sourceType = SourceType.KAVITA,
            title = "Comics",
            remoteId = "k-comics",
            contentType = contentType,
        ),
    )

    private fun seriesIssue(remoteFileType: String) =
        sampleItem(id = "issue-1", title = "Akira 1", format = FormatType.CBZ).copy(
            remoteFileType = remoteFileType,
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
}

private class ControlledRemoteDownloadDataSource(
    override val sourceType: SourceType,
    initialStoredItemIds: Set<String>,
) : RemoteItemDownloadDataSource {
    private val storedItemIds = initialStoredItemIds.toMutableSet()
    private var nextStoredDocumentItemIdsGate: CompletableDeferred<Unit>? = null

    private var nextStoredDocumentItemIdsResult: Set<String>? = null
    private var nextStoredDocumentItemIdsError: Throwable? = null

    fun pauseNextStoredDocumentItemIds(
        result: Set<String>? = null,
    ): CompletableDeferred<Unit> =
        CompletableDeferred<Unit>().also { gate ->
            nextStoredDocumentItemIdsGate = gate
            nextStoredDocumentItemIdsResult = result
        }

    fun replaceStoredItemIds(
        itemIds: Set<String>,
    ) {
        storedItemIds.clear()
        storedItemIds += itemIds
    }

    fun failNextStoredDocumentItemIds(
        error: Throwable = IllegalStateException("Unable to scan local availability."),
    ) {
        nextStoredDocumentItemIdsError = error
    }

    override fun storedDocumentUri(
        item: ReadableItem,
    ): Uri? = if (item.id in storedItemIds) {
        Uri.parse("file:///downloads/${item.id}.${item.format.name.lowercase()}")
    } else {
        null
    }

    override suspend fun downloadToLocalStorage(
        item: ReadableItem,
    ): Uri? = null

    override suspend fun storedDocumentItemIds(
        items: List<ReadableItem>,
    ): Set<String> {
        nextStoredDocumentItemIdsError?.let { error ->
            nextStoredDocumentItemIdsError = null
            throw error
        }
        val result = nextStoredDocumentItemIdsResult
        nextStoredDocumentItemIdsGate?.let { gate ->
            nextStoredDocumentItemIdsGate = null
            nextStoredDocumentItemIdsResult = null
            gate.await()
        }
        result?.let { return it }
        return items
            .filter { item -> item.id in storedItemIds }
            .mapTo(mutableSetOf(), ReadableItem::id)
    }

    override suspend fun deleteStoredDocument(
        item: ReadableItem,
    ): Boolean = false
}
