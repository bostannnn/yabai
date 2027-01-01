package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.downloads.DownloadEntriesSnapshot
import com.example.unifiedreader.feature.downloads.downloadDataSourceFor
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.settings.ThemeMode
import javax.inject.Inject
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

data class RemoteItemLocalState(
    val downloadedItemIds: Set<String>,
    val locallyAvailableItemIds: Set<String>,
    val knownSourceLibraryScopeIds: Set<String> = emptySet(),
)

internal data class CheckedDownloads(val state: RemoteItemLocalState, val failed: Set<String>)

class AppLibraryStateAssembler @Inject constructor(
    private val localDocumentRepository: LocalDocumentDataSource,
    private val remoteDownloadDataSources: List<@JvmSuppressWildcards RemoteItemDownloadDataSource>,
    private val remoteItemLocalStateCache: RemoteItemLocalStateCache = EmptyRemoteItemLocalStateCache,
) {
    private val cacheWrites = Mutex()

    fun buildProgressSummaries(
        items: List<ReadableItem>,
        progressByItemId: Map<String, ReaderProgressSnapshot>,
        sessionByItemId: Map<String, ReaderSessionSnapshot>,
    ): Map<String, ItemProgressSummary> = buildProgressSummaries(
        items = items,
        progressByItemId = progressByItemId,
        sessionByItemId = sessionByItemId,
        localPageCountProvider = localDocumentRepository::getPageCount,
    )

    suspend fun loadRemoteItemLocalState(
        items: List<ReadableItem>,
    ): RemoteItemLocalState {
        val state = computeRemoteItemLocalState(items)
        storeLocalState(items, state)
        return state
    }

    /** Recheck just the finished files against the current catalog's names, including on a re-download. */
    internal suspend fun addCompletedDownloads(
        items: List<ReadableItem>,
        previous: Set<String>,
        completed: Set<String>,
    ): CheckedDownloads {
        val downloaded = previous.toMutableSet()
        val failed = mutableSetOf<String>()
        for (item in items) {
            if (item.id !in completed) continue
            // A failed lookup says nothing about this file. Keep its previous mark until a retry.
            runSuspendCatching {
                remoteDownloadDataSources.downloadDataSourceFor(item)?.storedDocumentUri(item) != null
            }.onSuccess { present ->
                if (present) downloaded.add(item.id) else downloaded.remove(item.id)
            }.onFailure { failed.add(item.id) }
        }
        return CheckedDownloads(localState(items, downloaded), failed)
    }

    // A cancelled scan may still finish a blocking listing or cache write. Keep writes in order
    // without holding the lock during the file checks.
    internal suspend fun storeLocalState(items: List<ReadableItem>, state: RemoteItemLocalState) {
        cacheWrites.withLock {
            currentCoroutineContext().ensureActive()
            remoteItemLocalStateCache.store(items, state)
        }
    }

    /**
     * Computes the downloaded / locally-available sets for [items] without touching the persisted
     * cache. Callers that scan a bounded *subset* of the catalog (e.g. the paged-window badge resolver)
     * must use this instead of [loadRemoteItemLocalState]: the cache is keyed per source-library scope,
     * so storing a subset's state would overwrite that scope's full entry with a partial one and make
     * the initial-snapshot restore under-report downloads for the whole library.
     */
    suspend fun computeRemoteItemLocalState(
        items: List<ReadableItem>,
    ): RemoteItemLocalState {
        val downloadedItemIds = buildSet {
            remoteDownloadDataSources.forEach { dataSource ->
                addAll(dataSource.storedDocumentItemIds(items))
            }
        }
        return localState(items, downloadedItemIds)
    }

    private fun localState(items: List<ReadableItem>, downloadedItemIds: Set<String>): RemoteItemLocalState {
        val downloadedSeriesContainerIds = buildSet {
            items.forEach { item ->
                if (item.id !in downloadedItemIds) return@forEach
                if (remoteDownloadDataSources.downloadDataSourceFor(item) == null) return@forEach
                item.seriesGroupKey()?.let { key -> seriesContainerId(item.sourceType, key) }?.let(::add)
            }
        }
        return RemoteItemLocalState(
            downloadedItemIds = downloadedItemIds,
            locallyAvailableItemIds = downloadedItemIds + downloadedSeriesContainerIds,
            knownSourceLibraryScopeIds = items.remoteItemLocalStateSourceLibraryScopeIds(),
        )
    }

    fun loadCachedRemoteItemLocalState(
        items: List<ReadableItem>,
    ): RemoteItemLocalState? {
        return remoteItemLocalStateCache.load(items)
    }

    /**
     * Synchronous, main-thread-safe snapshot for the first frame / recreation. It reads only the
     * already-in-memory catalog plus the synchronous local-state cache (no fresh download scan, no
     * catalog disk read), so it is safe to call from ViewModel construction without blocking.
     */
    internal fun buildInitialSnapshot(
        libraries: List<Library>,
        catalogItems: List<ReadableItem>,
        importedItems: List<ReadableItem>,
        progressByItemId: Map<String, ReaderProgressSnapshot>,
        sessionByItemId: Map<String, ReaderSessionSnapshot>,
        isRemoteCatalogHydrated: Boolean,
        isLocalCatalogHydrated: Boolean,
        themeMode: ThemeMode,
    ): AppCatalogSnapshot {
        val start = LibraryPerfLog.startNanos()
        val items = catalogItems + importedItems
        val concatenated = LibraryPerfLog.startNanos()
        val cachedRemoteItemLocalState = loadCachedRemoteItemLocalState(items)
        val loaded = LibraryPerfLog.startNanos()
        return assembleSnapshot(
            libraries = libraries,
            catalogItems = catalogItems,
            items = items,
            remoteItemLocalState = cachedRemoteItemLocalState ?: RemoteItemLocalState(
                downloadedItemIds = emptySet(),
                locallyAvailableItemIds = emptySet(),
                knownSourceLibraryScopeIds = emptySet(),
            ),
            remoteItemLocalStateKnownSourceLibraryScopeIds =
                cachedRemoteItemLocalState?.knownSourceLibraryScopeIds ?: emptySet(),
            progressByItemId = progressByItemId,
            sessionByItemId = sessionByItemId,
            isRemoteCatalogHydrated = isRemoteCatalogHydrated,
            isLocalCatalogHydrated = isLocalCatalogHydrated,
            themeMode = themeMode,
        ).also { snapshot ->
            snapshot.timing?.concatMs = LibraryPerfLog.elapsed(start, concatenated)
            snapshot.timing?.cacheLoadMs = LibraryPerfLog.elapsed(concatenated, loaded)
        }
    }

    internal suspend fun buildSnapshot(
        libraries: List<Library>,
        catalogItems: List<ReadableItem>,
        importedItems: List<ReadableItem>,
        progressByItemId: Map<String, ReaderProgressSnapshot>,
        sessionByItemId: Map<String, ReaderSessionSnapshot>,
        isRemoteCatalogHydrated: Boolean,
        isLocalCatalogHydrated: Boolean,
        themeMode: ThemeMode,
        includeRemoteItemLocalState: Boolean = false,
    ): AppCatalogSnapshot {
        if (!includeRemoteItemLocalState) {
            return buildInitialSnapshot(
                libraries = libraries,
                catalogItems = catalogItems,
                importedItems = importedItems,
                progressByItemId = progressByItemId,
                sessionByItemId = sessionByItemId,
                isRemoteCatalogHydrated = isRemoteCatalogHydrated,
                isLocalCatalogHydrated = isLocalCatalogHydrated,
                themeMode = themeMode,
            )
        }
        val items = catalogItems + importedItems
        return assembleSnapshot(
            libraries = libraries,
            catalogItems = catalogItems,
            items = items,
            remoteItemLocalState = loadRemoteItemLocalState(items),
            remoteItemLocalStateKnownSourceLibraryScopeIds = items.remoteItemLocalStateSourceLibraryScopeIds(),
            progressByItemId = progressByItemId,
            sessionByItemId = sessionByItemId,
            isRemoteCatalogHydrated = isRemoteCatalogHydrated,
            isLocalCatalogHydrated = isLocalCatalogHydrated,
            themeMode = themeMode,
        )
    }

    private fun assembleSnapshot(
        libraries: List<Library>,
        catalogItems: List<ReadableItem>,
        items: List<ReadableItem>,
        remoteItemLocalState: RemoteItemLocalState,
        remoteItemLocalStateKnownSourceLibraryScopeIds: Set<String>,
        progressByItemId: Map<String, ReaderProgressSnapshot>,
        sessionByItemId: Map<String, ReaderSessionSnapshot>,
        isRemoteCatalogHydrated: Boolean,
        isLocalCatalogHydrated: Boolean,
        themeMode: ThemeMode,
    ): AppCatalogSnapshot {
        var summariesMs = 0.0
        return AppCatalogSnapshot(
            libraries = libraries,
            catalogItems = catalogItems,
            items = items,
            downloadedRemoteItemIds = remoteItemLocalState.downloadedItemIds,
            locallyAvailableRemoteItemIds = remoteItemLocalState.locallyAvailableItemIds,
            includesRemoteItemLocalState = remoteItemLocalStateKnownSourceLibraryScopeIds.isNotEmpty(),
            remoteItemLocalStateKnownSourceLibraryScopeIds = remoteItemLocalStateKnownSourceLibraryScopeIds,
            progressByItemId = timedLibraryStep({ summariesMs = it }) {
                buildProgressSummaries(items, progressByItemId, sessionByItemId)
            },
            hydratedSources = hydratedCatalogSources(isRemoteCatalogHydrated, isLocalCatalogHydrated),
            themeMode = themeMode,
        ).also { it.timing?.summariesMs = summariesMs }
    }
}

internal fun hydratedCatalogSources(remote: Boolean, local: Boolean): Set<SourceType> = buildSet {
    if (remote) addAll(SourceType.entries.filterNot { it == SourceType.LOCAL })
    if (local) add(SourceType.LOCAL)
}

/** Prepared on the snapshot worker, except when an import overtakes the read on the main thread. */
internal class CatalogSnapshotScopes(items: List<ReadableItem>, knownLibraries: Set<String>) {
    private val ids = RemoteItemScopeIds.of(items)
    val itemIds = ids.itemIds
    val availabilityIds = ids.availabilityScopeIds
    val libraryIds = ids.sourceLibraryScopeIds
    val activeIds = if (itemIds.size == items.size) itemIds else items.mapTo(mutableSetOf(), ReadableItem::id)
    private val allKnown = knownLibraries.containsAll(libraryIds)
    private val known = if (allKnown || knownLibraries.isEmpty()) emptyList() else {
        ids.cacheScopes.filter { it.sourceLibraryScopeId in knownLibraries }
    }
    val knownItemIds = if (allKnown) itemIds else known.flatMapTo(linkedSetOf()) { it.itemIds }
    val knownAvailabilityIds = if (allKnown) availabilityIds else known.flatMapTo(linkedSetOf()) { it.availabilityScopeIds }
}

/** A metadata change must not replay old cached downloads or restart an in-flight refresh. */
internal fun AppUiState.withCatalogMetadata(snapshot: AppCatalogSnapshot): AppUiState = copy(
    libraries = snapshot.libraries,
    progressByItemId = snapshot.progressByItemId,
    hydratedSources = snapshot.hydratedSources,
    themeMode = snapshot.themeMode,
    selectedSeriesKeys = if (selectedSource !in hydratedSources && selectedSource in snapshot.hydratedSources) {
        retainedSeriesKeys(selectedSeriesKeys, selectedSource, items, snapshot.hydratedSources)
    } else {
        selectedSeriesKeys
    },
)

// A first observation or a removal needs a full refresh. Item ids themselves can contain colons.
internal fun DownloadEntriesSnapshot.newlyCompletedItemIds(previous: Set<String>?, signature: Set<String>): Set<String> {
    if (previous == null || !signature.containsAll(previous)) return emptySet()
    return buildSet {
        for (entry in entries) {
            for (id in entry.completedItemIds) {
                if ("${entry.id}:$id" !in previous) add(id)
            }
        }
    }
}
