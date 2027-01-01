package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.database.entity.RemoteCatalogSyncGroupEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncSnapshot
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext

data class RemoteCatalogFetch<Entry>(
    val libraries: List<Library>,
    val entries: List<Entry>,
    val statuses: CatalogStatuses = CatalogStatuses(),
) {
    // A per-sync policy is not part of the catalog's value.
    internal var progressRemovals: (Set<String>) -> Set<String> = { it }
        private set

    fun withProgressRemovals(policy: (Set<String>) -> Set<String>) = copy().also { it.progressRemovals = policy }
}

data class RemoteCatalogSyncOutcome<Session>(
    val libraryCount: Int,
    val itemCount: Int,
    val supportedFormatCounts: Map<FormatType, Int>,
    val session: Session?,
    val progressPushFailures: List<Throwable>,
    // A status-only commit leaves the structural catalog and cover state intact.
    val hasCatalogChanges: Boolean = true,
)

data class RemoteCatalogProgressPushResult<Session>(
    val session: Session?,
    val failures: List<Throwable>,
)

suspend fun <Entry, Session> finalizeRemoteCatalogSync(
    sourceType: SourceType,
    fetch: RemoteCatalogFetch<Entry>,
    remoteCatalogWriter: RemoteCatalogWriter,
    progressSyncStore: ProgressSyncStore?,
    nowEpochMillis: Long,
    onProgress: (message: String, fraction: Float) -> Unit,
    savingMessage: String,
    applyingProgressMessage: String,
    itemOf: (Entry) -> ReadableItem,
    progressOf: (Entry) -> ReadingProgress?,
    missingRemoteClearsLocal: (Entry) -> Boolean = { false },
    remoteClearOverridesLocal: (Entry) -> Boolean = { false },
    localRefinesRemote: (local: ProgressSyncSnapshot, remote: ReadingProgress?) -> Boolean = { _, _ -> false },
    syncGroups: List<RemoteCatalogSyncGroupEntity> = emptyList(),
    // A library refresh: write only the books that changed (planRemoteCatalogRefresh), not the
    // whole catalog. Needs a writer that gives its stored rows; the others replace the catalog.
    writeOnlyChanges: Boolean = false,
    pushDirtyProgress: suspend (items: List<ReadableItem>) -> RemoteCatalogProgressPushResult<Session>,
): RemoteCatalogSyncOutcome<Session> {
    val libraries = fetch.libraries
    val entries = fetch.entries
    val items = entries.map(itemOf)
    val stored = if (writeOnlyChanges) remoteCatalogWriter.getStoredSourceCatalog(sourceType) else null
    val hasCatalogChanges = if (stored != null) {
        onProgress(savingMessage, 0.92f)
        val delta = planRemoteCatalogRefresh(
            sourceType = sourceType,
            libraries = libraries.map { library -> library.toEntity() },
            items = items.map { it.toCatalogRow(nowEpochMillis) },
            stored = stored,
            statuses = fetch.statuses,
        )
        val removed = fetch.progressRemovals(delta?.removeItemIds.orEmpty())
        if (delta != null || removed.isNotEmpty()) {
            commitThenClearProgress(removed, progressSyncStore) {
                if (delta != null) remoteCatalogWriter.applySourceCatalogDelta(delta)
            }
        }
        delta?.hasCatalogChanges == true
    } else {
        // The old rows identify removals, but their positions still belong to them until the write succeeds.
        val staleItemIds = staleRemoteItemIds(sourceType, items, remoteCatalogWriter, progressSyncStore)
        onProgress(savingMessage, 0.92f)
        commitThenClearProgress(fetch.progressRemovals(staleItemIds), progressSyncStore) {
            remoteCatalogWriter.replaceSourceCatalog(
                sourceType = sourceType,
                libraries = libraries.map { library -> library.toEntity() },
                items = items.map { it.toCatalogRow(nowEpochMillis) },
                syncGroups = syncGroups,
                statuses = fetch.statuses,
            )
        }
        true
    }
    onProgress(applyingProgressMessage, 0.97f)
    applyRemoteCatalogProgress(
        entries = entries,
        progressSyncStore = progressSyncStore,
        nowEpochMillis = nowEpochMillis,
        itemOf = itemOf,
        progressOf = progressOf,
        missingRemoteClearsLocal = missingRemoteClearsLocal,
        remoteClearOverridesLocal = remoteClearOverridesLocal,
        localRefinesRemote = localRefinesRemote,
    )
    val progressPushResult = pushDirtyProgress(items)
    return RemoteCatalogSyncOutcome(
        libraryCount = libraries.size,
        itemCount = items.size,
        supportedFormatCounts = items.groupingBy(ReadableItem::format).eachCount(),
        session = progressPushResult.session,
        progressPushFailures = progressPushResult.failures,
        hasCatalogChanges = hasCatalogChanges,
    )
}

suspend fun <Series, Entry> fetchSeriesEntriesWithProgress(
    sourceLabel: String,
    series: List<Series>,
    onProgress: (message: String, fraction: Float) -> Unit,
    detailRequestConcurrency: Int = DEFAULT_REMOTE_SERIES_DETAIL_REQUEST_CONCURRENCY,
    progressSteps: Int = DEFAULT_REMOTE_PROGRESS_REPORT_STEPS,
    fetchEntries: suspend (series: Series) -> List<Entry>,
): List<Entry> = coroutineScope {
    if (series.isEmpty()) {
        onProgress("No $sourceLabel series to import.", 0.85f)
        return@coroutineScope emptyList()
    }
    val detailRequestLimiter = Semaphore(detailRequestConcurrency)
    val completedSeriesCount = AtomicInteger(0)
    val reportedSeriesCount = AtomicInteger(0)
    onProgress("Loading $sourceLabel series 0/${series.size}...", 0.2f)
    series.map { seriesEntry ->
        async {
            detailRequestLimiter.withPermit {
                fetchEntries(seriesEntry).also {
                    val completed = completedSeriesCount.incrementAndGet()
                    if (shouldReportSeriesProgress(completed, series.size, reportedSeriesCount, progressSteps)) {
                        val detailFraction = 0.2f + (0.65f * completed.toFloat() / series.size.toFloat())
                        onProgress(
                            "Loading $sourceLabel series $completed/${series.size}...",
                            detailFraction.coerceIn(0f, 0.85f),
                        )
                    }
                }
            }
        }
    }.awaitAll().flatten()
}

fun shouldReportSeriesProgress(
    completed: Int,
    total: Int,
    reportedSeriesCount: AtomicInteger,
    progressSteps: Int = DEFAULT_REMOTE_PROGRESS_REPORT_STEPS,
): Boolean {
    if (completed <= 0 || total <= 0) return false
    if (completed >= total) {
        reportedSeriesCount.set(completed)
        return true
    }
    val minReportStep = (total / progressSteps).coerceAtLeast(1)
    val lastReported = reportedSeriesCount.get()
    val shouldReport = completed == 1 || completed - lastReported >= minReportStep
    if (shouldReport) {
        reportedSeriesCount.set(completed)
    }
    return shouldReport
}

fun <Entry> applyRemoteCatalogProgress(
    entries: List<Entry>,
    progressSyncStore: ProgressSyncStore?,
    nowEpochMillis: Long,
    itemOf: (Entry) -> ReadableItem,
    progressOf: (Entry) -> ReadingProgress?,
    missingRemoteClearsLocal: (Entry) -> Boolean,
    remoteClearOverridesLocal: (Entry) -> Boolean,
    localRefinesRemote: (local: ProgressSyncSnapshot, remote: ReadingProgress?) -> Boolean = { _, _ -> false },
) {
    val store = progressSyncStore ?: return
    entries.forEach { entry ->
        val item = itemOf(entry)
        store.restoreItem(item.id)
        applyRemoteProgressSyncDecision(
            store = store,
            item = item,
            pageCount = item.pageCount,
            decision = decideRemoteProgressSync(
                local = store.getProgress(item),
                remote = progressOf(entry),
                nowEpochMillis = nowEpochMillis,
                missingRemoteClearsLocal = missingRemoteClearsLocal(entry),
                remoteClearOverridesLocal = remoteClearOverridesLocal(entry),
                localRefinesRemote = localRefinesRemote,
            ),
        )
    }
}

/** A failed catalog write changes no positions. Finish cleanup even if the caller leaves after commit. */
suspend fun commitThenClearProgress(
    removedItemIds: Set<String>,
    progressSyncStore: ProgressSyncStore?,
    commit: suspend () -> Unit,
) {
    currentCoroutineContext().ensureActive()
    withContext(NonCancellable) {
        commit()
        clearRemoteCatalogProgressItems(itemIds = removedItemIds, progressSyncStore = progressSyncStore)
    }
}

/** Stores with reader state must check the position and remove both under the same writer lock. */
interface CatalogProgressStore : ProgressSyncStore {
    fun clearRemovedItem(itemId: String)
}

suspend fun clearRemoteCatalogProgressItems(
    itemIds: Set<String>,
    progressSyncStore: ProgressSyncStore?,
) {
    val store = progressSyncStore ?: return
    if (itemIds.isEmpty()) return
    store.isHydratedFlow.first { it }
    if (store is CatalogProgressStore) {
        itemIds.forEach(store::clearRemovedItem)
    } else {
        // A position-only store has no session to clear. Compare again at the actual write.
        val positions = store.currentProgressByItemId()
        for (id in itemIds) {
            val position = positions[id] ?: continue
            if (position.syncState == SyncState.CLEAN) store.replaceProgressIfCurrent(position, null)
        }
    }
}

private suspend fun staleRemoteItemIds(
    sourceType: SourceType,
    items: List<ReadableItem>,
    remoteCatalogWriter: RemoteCatalogWriter,
    progressSyncStore: ProgressSyncStore?,
): Set<String> {
    if (progressSyncStore == null) return emptySet()
    val incomingItemIds = items.mapTo(mutableSetOf(), ReadableItem::id)
    return remoteCatalogWriter.getItemsForSourceType(sourceType)
        .asSequence()
        .map(ReadableItem::id)
        .filterNotTo(mutableSetOf(), incomingItemIds::contains)
}

private const val DEFAULT_REMOTE_SERIES_DETAIL_REQUEST_CONCURRENCY = 6
private const val DEFAULT_REMOTE_PROGRESS_REPORT_STEPS = 24
