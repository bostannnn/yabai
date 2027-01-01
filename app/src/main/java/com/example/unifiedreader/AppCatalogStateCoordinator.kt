package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.repository.LibraryRepository
import com.example.unifiedreader.data.repository.ReadableItemRepository
import com.example.unifiedreader.feature.library.LibraryPerfLog
import dagger.hilt.android.scopes.ViewModelScoped
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@ViewModelScoped
class AppCatalogStateCoordinator @Inject constructor(
    libraryRepository: LibraryRepository,
    readableItemRepository: ReadableItemRepository,
    private val localDocumentRepository: LocalDocumentDataSource,
    private val libraryStateAssembler: AppLibraryStateAssembler,
    private val observeAppCatalogSnapshotsUseCase: ObserveAppCatalogSnapshotsUseCase,
    private val readerSessionStore: com.example.unifiedreader.feature.reader.core.ReaderSessionStore,
    private val remoteCoverController: RemoteCoverController,
    private val appDispatchers: AppDispatchers,
) {
    private var catalogLibraries = libraryRepository.getLibraries()
    private var catalogItems = readableItemRepository.getItems()
    private var remoteItemLocalStateRefreshRequestId = 0L
    private var remoteItemLocalStateRefreshJob: Job? = null
    private var pendingCompletions = emptySet<String>()
    // Keep an uncommitted batch across superseding scans, separate from arrivals during file checks.
    private var checkingCompletions = emptySet<String>()

    fun catalogItems(): List<ReadableItem> = catalogItems

    fun updateLibraryState(
        currentState: AppUiState,
        updateState: AppUiStateUpdater,
        selectedSource: SourceType = currentState.selectedSource,
        selectedItemId: String? = currentState.selectedItemId,
        activeReader: FormatType? = currentState.activeReader,
    ) {
        val items = catalogItems + localDocumentRepository.getImportedItems()
        updateState { state ->
            state.copy(
                topLevel = currentState.topLevel,
                selectedSource = selectedSource,
                libraries = catalogLibraries,
                items = items,
                selectedItemId = selectedItemId,
                activeReader = activeReader,
                selectedSeriesKeys = retainedSeriesKeys(
                    seriesKeys = currentState.selectedSeriesKeys,
                    selectedSource = selectedSource,
                    items = items,
                    hydratedSources = state.hydratedSources,
                ),
                progressByItemId = buildProgressSummaries(items),
                themeMode = currentState.themeMode,
            )
        }
    }

    fun observeCatalog(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
    ) {
        scope.launch {
            var previousItems: List<ReadableItem>? = null
            var previousImports: List<ReadableItem>? = null
            observeAppCatalogSnapshotsUseCase.observe().collect { readSnapshot ->
                val timing = readSnapshot.timing
                timing?.collecting()
                catalogLibraries = readSnapshot.libraries
                catalogItems = readSnapshot.catalogItems
                val imports = localDocumentRepository.importedItemsFlow.value
                if (previousItems === readSnapshot.items && previousImports === imports) {
                    applyCatalogMetadata(readSnapshot, scope, stateProvider, updateState)
                    timing?.complete()
                    return@collect
                }
                val snapshot = readSnapshot.withCurrentImports(imports)
                timing?.imports(snapshot)
                previousItems = snapshot.items
                previousImports = imports
                val remoteItemLocalStateItemIds = snapshot.scopes.itemIds
                val remoteItemLocalAvailabilityScopeIds = snapshot.scopes.availabilityIds
                val remoteItemLocalStateSourceLibraryScopeIds = snapshot.scopes.libraryIds
                val snapshotKnownSourceLibraryScopeIds = snapshot.remoteItemLocalStateKnownSourceLibraryScopeIds
                val snapshotKnownItemIds = snapshot.scopes.knownItemIds
                val snapshotKnownAvailabilityScopeIds = snapshot.scopes.knownAvailabilityIds
                val prune = LibraryPerfLog.startNanos()
                remoteCoverController.removeMissingItems(snapshot.scopes.activeIds)
                timing?.pruned(prune)
                updateState { state ->
                    timing?.transforming()
                    val hasCompatibleRemoteItemLocalStateScope =
                        state.remoteItemLocalStateItemIds == remoteItemLocalStateItemIds &&
                            state.remoteItemLocalAvailabilityScopeIds == remoteItemLocalAvailabilityScopeIds
                    val retainedDownloadedRemoteItemIds = if (hasCompatibleRemoteItemLocalStateScope) {
                        state.downloadedRemoteItemIds.filterTo(mutableSetOf()) { itemId ->
                            itemId in remoteItemLocalStateItemIds &&
                                (!snapshot.includesRemoteItemLocalState || itemId !in snapshotKnownItemIds)
                        }
                    } else {
                        mutableSetOf()
                    }
                    val downloadedRemoteItemIds = if (snapshot.includesRemoteItemLocalState) {
                        retainedDownloadedRemoteItemIds + snapshot.downloadedRemoteItemIds
                    } else {
                        retainedDownloadedRemoteItemIds
                    }
                    val retainedLocallyAvailableRemoteItemIds =
                        if (hasCompatibleRemoteItemLocalStateScope) {
                            state.locallyAvailableRemoteItemIds.filterTo(mutableSetOf()) { itemId ->
                                itemId in remoteItemLocalAvailabilityScopeIds &&
                                    (!snapshot.includesRemoteItemLocalState ||
                                        itemId !in snapshotKnownAvailabilityScopeIds)
                            }
                        } else {
                            mutableSetOf()
                        }
                    val locallyAvailableRemoteItemIds = if (snapshot.includesRemoteItemLocalState) {
                        retainedLocallyAvailableRemoteItemIds + snapshot.locallyAvailableRemoteItemIds
                    } else {
                        retainedLocallyAvailableRemoteItemIds
                    }
                    val retainedKnownSourceLibraryScopeIds = if (hasCompatibleRemoteItemLocalStateScope) {
                        state.remoteItemLocalStateKnownSourceLibraryScopeIds.ifEmpty {
                            if (state.isRemoteItemLocalStateKnown) {
                                remoteItemLocalStateSourceLibraryScopeIds
                            } else {
                                emptySet()
                            }
                        }
                    } else {
                        emptySet()
                    }
                    val remoteItemLocalStateKnownSourceLibraryScopeIds =
                        retainedKnownSourceLibraryScopeIds + snapshotKnownSourceLibraryScopeIds
                    val isRemoteItemLocalStateKnown =
                        remoteItemLocalStateKnownSourceLibraryScopeIds.containsAll(
                            remoteItemLocalStateSourceLibraryScopeIds,
                        )
                    val isRemoteItemLocalStateRefreshing = remoteItemLocalStateSourceLibraryScopeIds.isNotEmpty()
                    timing?.merged()
                    val next = state.copy(
                        libraries = snapshot.libraries,
                        items = snapshot.items,
                        progressByItemId = snapshot.progressByItemId,
                        downloadedRemoteItemIds = downloadedRemoteItemIds,
                        locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds,
                        remoteItemLocalStateItemIds = remoteItemLocalStateItemIds,
                        remoteItemLocalAvailabilityScopeIds = remoteItemLocalAvailabilityScopeIds,
                        remoteItemLocalStateKnownSourceLibraryScopeIds = remoteItemLocalStateKnownSourceLibraryScopeIds,
                        isRemoteItemLocalStateKnown = isRemoteItemLocalStateKnown,
                        isRemoteItemLocalStateRefreshing = isRemoteItemLocalStateRefreshing,
                        hydratedSources = snapshot.hydratedSources,
                        themeMode = snapshot.themeMode,
                        selectedSeriesKeys = retainedSeriesKeys(
                            seriesKeys = state.selectedSeriesKeys,
                            selectedSource = state.selectedSource,
                            items = snapshot.items,
                            hydratedSources = snapshot.hydratedSources,
                        ),
                    )
                    timing?.transformed()
                    next
                }
                refreshDownloadedRemoteItemIdsAsync(
                    scope = scope,
                    stateProvider = stateProvider,
                    updateState = updateState,
                    items = snapshot.items,
                )
                timing?.complete()
            }
        }
    }

    // Every snapshot used to start the scan again, which also repaired one that had failed.
    private fun applyCatalogMetadata(
        snapshot: AppCatalogSnapshot,
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
    ) {
        var scanIsOwed = false
        updateState { state ->
            snapshot.timing?.transforming()
            scanIsOwed = !state.isRemoteItemLocalStateKnown && !state.isRemoteItemLocalStateRefreshing &&
                state.remoteItemLocalStateItemIds.isNotEmpty()
            state.withCatalogMetadata(snapshot).also { snapshot.timing?.transformed() }
        }
        if (scanIsOwed) refreshDownloadedRemoteItemIdsAsync(scope, stateProvider, updateState, snapshot.items)
    }

    /**
     * An import or a removal publishes its own list at once ([updateLibraryState]), so a snapshot read before it can
     * arrive after it. Such a snapshot keeps its remote half and takes the books on the device as they are now.
     */
    private fun AppCatalogSnapshot.withCurrentImports(currentImports: List<ReadableItem>): AppCatalogSnapshot {
        val readImports = items.subList(catalogItems.size, items.size)
        if (readImports == currentImports) return this
        return copy(
            items = catalogItems + currentImports,
            progressByItemId = progressByItemId - readImports.mapTo(mutableSetOf(), ReadableItem::id) +
                buildProgressSummaries(currentImports),
        )
    }

    internal suspend fun refreshAfterDeletion(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
    ) {
        refreshDownloadedRemoteItemIdsAsync(scope, stateProvider, updateState, stateProvider().items)
        // Keep removal ahead of a replacement transfer, which can itself fail.
        remoteItemLocalStateRefreshJob?.join()
    }

    fun refreshDownloadedRemoteItemIdsAsync(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        items: List<ReadableItem>,
        completedItemIds: Set<String> = emptySet(),
    ) {
        if (completedItemIds.isNotEmpty()) {
            pendingCompletions += completedItemIds
            // A completion joins the current scan. Only another full refresh can supersede it.
            if (remoteItemLocalStateRefreshJob?.isActive == true) return
        }
        val requestId = ++remoteItemLocalStateRefreshRequestId
        val run = LocalStateRefreshRun(items, updateState)
        val initialAnchor = run.begin() ?: return
        remoteItemLocalStateRefreshJob?.cancel()
        remoteItemLocalStateRefreshJob = scope.launch {
            runLocalStateRefresh(requestId, run, initialAnchor, startWithFullScan = completedItemIds.isEmpty())
        }
    }

    private suspend fun runLocalStateRefresh(
        requestId: Long,
        run: LocalStateRefreshRun,
        initialAnchor: RemoteItemLocalStateRefreshAnchor,
        startWithFullScan: Boolean,
    ) {
        var anchor: RemoteItemLocalStateRefreshAnchor? = initialAnchor
        var fullScan = startWithFullScan
        var retrying = emptySet<String>()
        while (anchor != null) {
            val refresh = refreshLocalState(run.items, anchor, fullScan || !anchor.isKnown)
            val superseded = requestId != remoteItemLocalStateRefreshRequestId
            val published = !superseded && publishLocalState(anchor, refresh, run.updateState)
            if (published) {
                checkingCompletions = refresh.failed
                refresh.state?.let { accepted ->
                    runSuspendCatching {
                        withContext(appDispatchers.io) { libraryStateAssembler.storeLocalState(run.items, accepted) }
                    }
                }
            }
            // Retry failed files once. New completions can join during a check or cache write.
            val done = when {
                superseded -> true
                published -> pendingCompletions.isEmpty() && retrying.containsAll(refresh.failed)
                else -> checkingCompletions.isEmpty() && pendingCompletions.isEmpty()
            }
            if (published) retrying = refresh.failed
            anchor = if (done) null else run.begin()
            fullScan = false
        }
    }

    private suspend fun refreshLocalState(
        items: List<ReadableItem>,
        anchor: RemoteItemLocalStateRefreshAnchor,
        fullScan: Boolean,
    ): LocalStateRefresh {
        val scanned = if (fullScan) {
            runSuspendCatching {
                val start = LibraryPerfLog.startNanos()
                withContext(appDispatchers.default) { libraryStateAssembler.computeRemoteItemLocalState(items) }
                    .also { AppCatalogPerf.of(items)?.scan(start, items.size) }
            }.getOrNull()
        } else {
            null
        }
        currentCoroutineContext().ensureActive()
        val additions = checkingCompletions + pendingCompletions
        checkingCompletions = additions
        pendingCompletions = emptySet()
        if (additions.isEmpty() || (fullScan && scanned == null)) return LocalStateRefresh(scanned, additions)
        val previous = scanned?.downloadedItemIds ?: anchor.downloadedRemoteItemIds
        return runSuspendCatching {
            val checked = withContext(appDispatchers.io) {
                libraryStateAssembler.addCompletedDownloads(items, previous, additions)
            }
            LocalStateRefresh(checked.state, checked.failed)
        }.getOrElse { LocalStateRefresh(scanned, additions) }
    }

    private fun buildProgressSummaries(
        items: List<ReadableItem>,
    ) = libraryStateAssembler.buildProgressSummaries(
        items = items,
        progressByItemId = readerSessionStore.progressByItemIdFlow.value,
        sessionByItemId = readerSessionStore.sessionByItemIdFlow.value,
    )
}

/** The catalog a refresh scans: the screen's own, which can be newer than the one the caller passed. */
private class LocalStateRefreshRun(var items: List<ReadableItem>, val updateState: AppUiStateUpdater) {
    fun begin(): RemoteItemLocalStateRefreshAnchor? {
        var anchor: RemoteItemLocalStateRefreshAnchor? = null
        updateState { state ->
            if (items !== state.items) items = state.items
            val pending = state.withRemoteItemLocalStateRefreshPending()
            anchor = pending.remoteItemLocalStateRefreshAnchor()
            pending
        }
        return anchor
    }
}

private fun publishLocalState(
    anchor: RemoteItemLocalStateRefreshAnchor,
    refresh: LocalStateRefresh,
    updateState: AppUiStateUpdater,
): Boolean {
    val result = refresh.state
    var published = false
    updateState { state ->
        published = state.remoteItemLocalStateRefreshAnchor() == anchor
        if (!published) {
            state
        } else {
            state.withRemoteItemLocalState(
                downloadedRemoteItemIds = result?.downloadedItemIds ?: anchor.downloadedRemoteItemIds,
                locallyAvailableRemoteItemIds = result?.locallyAvailableItemIds ?: anchor.locallyAvailableRemoteItemIds,
                itemIds = anchor.itemIds,
                availabilityScopeIds = anchor.availabilityScopeIds,
                isKnown = result != null || anchor.isKnown,
                knownSourceLibraryScopeIds = result?.knownSourceLibraryScopeIds ?: anchor.knownSourceLibraryScopeIds,
                isRefreshing = false,
            )
        }
    }
    return published
}

private data class LocalStateRefresh(val state: RemoteItemLocalState?, val failed: Set<String>)

private data class RemoteItemLocalStateRefreshAnchor(
    val downloadedRemoteItemIds: Set<String>,
    val locallyAvailableRemoteItemIds: Set<String>,
    val itemIds: Set<String>,
    val availabilityScopeIds: Set<String>,
    val knownSourceLibraryScopeIds: Set<String>,
    val isKnown: Boolean,
    val isRefreshing: Boolean,
)

private fun AppUiState.remoteItemLocalStateRefreshAnchor(): RemoteItemLocalStateRefreshAnchor =
    RemoteItemLocalStateRefreshAnchor(
        downloadedRemoteItemIds = downloadedRemoteItemIds,
        locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds,
        itemIds = remoteItemLocalStateItemIds,
        availabilityScopeIds = remoteItemLocalAvailabilityScopeIds,
        knownSourceLibraryScopeIds = remoteItemLocalStateKnownSourceLibraryScopeIds,
        isKnown = isRemoteItemLocalStateKnown,
        isRefreshing = isRemoteItemLocalStateRefreshing,
    )
