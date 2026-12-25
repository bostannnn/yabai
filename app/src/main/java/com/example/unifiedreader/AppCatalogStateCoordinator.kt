package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.repository.LibraryRepository
import com.example.unifiedreader.data.repository.ReadableItemRepository
import javax.inject.Inject
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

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
            observeAppCatalogSnapshotsUseCase.observe().collect { readSnapshot ->
                val snapshot = readSnapshot.withCurrentImports()
                catalogLibraries = snapshot.libraries
                catalogItems = snapshot.catalogItems
                val remoteItemLocalStateItemIds = snapshot.items.remoteItemLocalStateScopeItemIds()
                val remoteItemLocalAvailabilityScopeIds = snapshot.items.remoteItemLocalAvailabilityScopeIds()
                val remoteItemLocalStateSourceLibraryScopeIds =
                    snapshot.items.remoteItemLocalStateSourceLibraryScopeIds()
                val snapshotKnownSourceLibraryScopeIds = snapshot.remoteItemLocalStateKnownSourceLibraryScopeIds
                val snapshotKnownScopes = snapshot.items.remoteItemLocalStateCacheScopes()
                    .filter { scope -> scope.sourceLibraryScopeId in snapshotKnownSourceLibraryScopeIds }
                val snapshotKnownItemIds = snapshotKnownScopes
                    .flatMapTo(linkedSetOf()) { scope -> scope.itemIds }
                val snapshotKnownAvailabilityScopeIds = snapshotKnownScopes
                    .flatMapTo(linkedSetOf()) { scope -> scope.availabilityScopeIds }
                val activeItemIds = snapshot.items.mapTo(mutableSetOf(), ReadableItem::id)
                remoteCoverController.removeMissingItems(activeItemIds)
                updateState { state ->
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
                    state.copy(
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
                }
                refreshDownloadedRemoteItemIdsAsync(
                    scope = scope,
                    stateProvider = stateProvider,
                    updateState = updateState,
                    items = snapshot.items,
                )
            }
        }
    }

    /**
     * An import or a removal publishes its own list at once ([updateLibraryState]), so a snapshot read before it can
     * arrive after it. Such a snapshot keeps its remote half and takes the books on the device as they are now.
     */
    private fun AppCatalogSnapshot.withCurrentImports(): AppCatalogSnapshot {
        val currentImports = localDocumentRepository.importedItemsFlow.value
        val readImports = items.subList(catalogItems.size, items.size)
        if (readImports == currentImports) return this
        return copy(
            items = catalogItems + currentImports,
            progressByItemId = progressByItemId - readImports.mapTo(mutableSetOf(), ReadableItem::id) +
                buildProgressSummaries(currentImports),
        )
    }

    fun refreshDownloadedRemoteItemIdsAsync(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        items: List<ReadableItem>,
    ) {
        val requestedItemIds = items.remoteItemLocalStateScopeItemIds()
        val requestedAvailabilityScopeIds = items.remoteItemLocalAvailabilityScopeIds()
        val requestId = ++remoteItemLocalStateRefreshRequestId
        // Taken from the state the update produces, not the state on screen: while a library recompute
        // is pending the two differ, and an anchor from the screen never matched again, so the refresh
        // was always dropped.
        var refreshAnchor: RemoteItemLocalStateRefreshAnchor? = null
        updateState { state ->
            state.withRemoteItemLocalStateRefreshPending(
                itemIds = requestedItemIds,
                availabilityScopeIds = requestedAvailabilityScopeIds,
            ).also { pendingState -> refreshAnchor = pendingState.remoteItemLocalStateRefreshAnchor() }
        }
        val anchor = refreshAnchor ?: return
        // A newer refresh replaces this one: its scan of every downloaded file and its cache write
        // would only be thrown away.
        remoteItemLocalStateRefreshJob?.cancel()
        remoteItemLocalStateRefreshJob = scope.launch {
            val remoteItemLocalState = try {
                // Off the main thread: besides the file checks it walks the catalog and writes the cache.
                withContext(appDispatchers.default) { libraryStateAssembler.loadRemoteItemLocalState(items) }
            } catch (error: Throwable) {
                if (error is CancellationException) throw error
                settleFailedRemoteItemLocalStateRefresh(
                    requestId = requestId,
                    refreshAnchor = anchor,
                    requestedItemIds = requestedItemIds,
                    requestedAvailabilityScopeIds = requestedAvailabilityScopeIds,
                    updateState = updateState,
                )
                return@launch
            }
            if (requestId != remoteItemLocalStateRefreshRequestId) return@launch
            // The anchor holds the requested scope: a catalog change since then moved it, and the
            // catalog's own refresh follows.
            updateState { state ->
                if (state.remoteItemLocalStateRefreshAnchor() != anchor) {
                    state
                } else {
                    state.withRemoteItemLocalState(
                        downloadedRemoteItemIds = remoteItemLocalState.downloadedItemIds,
                        locallyAvailableRemoteItemIds = remoteItemLocalState.locallyAvailableItemIds,
                        itemIds = requestedItemIds,
                        availabilityScopeIds = requestedAvailabilityScopeIds,
                        isKnown = true,
                        knownSourceLibraryScopeIds = remoteItemLocalState.knownSourceLibraryScopeIds,
                        isRefreshing = false,
                    )
                }
            }
        }
    }

    private fun settleFailedRemoteItemLocalStateRefresh(
        requestId: Long,
        refreshAnchor: RemoteItemLocalStateRefreshAnchor,
        requestedItemIds: Set<String>,
        requestedAvailabilityScopeIds: Set<String>,
        updateState: AppUiStateUpdater,
    ) {
        if (requestId != remoteItemLocalStateRefreshRequestId) return
        updateState { state ->
            if (state.remoteItemLocalStateRefreshAnchor() != refreshAnchor) {
                state
            } else {
                state.withRemoteItemLocalState(
                    downloadedRemoteItemIds = state.downloadedRemoteItemIds,
                    locallyAvailableRemoteItemIds = state.locallyAvailableRemoteItemIds,
                    itemIds = requestedItemIds,
                    availabilityScopeIds = requestedAvailabilityScopeIds,
                    isKnown = state.isRemoteItemLocalStateKnown,
                    knownSourceLibraryScopeIds = state.remoteItemLocalStateKnownSourceLibraryScopeIds,
                    isRefreshing = false,
                )
            }
        }
    }

    private fun buildProgressSummaries(
        items: List<ReadableItem>,
    ) = libraryStateAssembler.buildProgressSummaries(
        items = items,
        progressByItemId = readerSessionStore.progressByItemIdFlow.value,
        sessionByItemId = readerSessionStore.sessionByItemIdFlow.value,
    )
}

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
