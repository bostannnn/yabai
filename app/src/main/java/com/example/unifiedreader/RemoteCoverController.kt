package com.example.unifiedreader

import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.runSuspendCatching
import android.util.Log
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.hasCoverFileIdentity
import com.example.unifiedreader.feature.library.covers.LibraryCoverVariant
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import java.net.URI
import java.util.concurrent.ConcurrentHashMap
import dagger.hilt.android.scopes.ViewModelScoped
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.plus
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext

@ViewModelScoped
class RemoteCoverController @Inject constructor(
    private val coverDataSources: Map<SourceType, @JvmSuppressWildcards RemoteCoverDataSource>,
    private val coverAccess: Map<SourceType, @JvmSuppressWildcards SourceCoverAccess>,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy = defaultOnlineCoverConnectivityPolicy(),
    private val visibleLibraryCoverRegistry: VisibleLibraryCoverRegistry,
    private val appDispatchers: AppDispatchers = AppDispatchers(),
    @ApplicationScope applicationScope: CoroutineScope,
    private val readableItemLookup: ReadableItemLookup? = null,
    private val connectivity: RemoteSourceConnectivityStartupCoordinator? = null,
) {
    private val sourceTypeByItemId = mutableMapOf<String, SourceType>()
    private val pendingCoverKeys = mutableSetOf<RemoteCoverRequestKey>()
    private val activeRequestNonceByKey = mutableMapOf<RemoteCoverRequestKey, Long>()
    private val coverRequestJobsByKey = mutableMapOf<RemoteCoverRequestKey, Job>()
    private val waitingForConnection = mutableSetOf<SourceType>()
    private val prefetchVersion = mutableMapOf<SourceType, Long>()
    private val sourceResetVersionBySource = mutableMapOf<SourceType, Long>()
    private val _coverResetGeneration = MutableStateFlow(0L)

    /**
     * Ask for visible covers again after a reset, a catalog refresh or a deferred request
     * becoming eligible to fetch. Connectivity changes leave existing files and requests intact.
     */
    val coverResetGeneration: StateFlow<Long> = _coverResetGeneration.asStateFlow()
    private val sourcesBeingReset = mutableSetOf<SourceType>()
    private val sourceWarmupJobs = ConcurrentHashMap<SourceType, Job>()
    private var lastErrorMessageBySource = mutableMapOf<SourceType, String>()
    private var nextRequestNonce: Long = 0L
    private val backgroundScope = applicationScope + appDispatchers.io
    private val coverRequestSemaphore = Semaphore(REMOTE_COVER_CACHE_CONCURRENCY)

    fun coverImageUrlFor(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): String? {
        // A local import's cover is the file LocalCoverCache wrote into imported-cover-cache;
        // there is no remote source to fetch from or cache for, so hand it back as is.
        if (item.sourceType == SourceType.LOCAL) {
            return item.coverUrl?.takeIf(String::isNotBlank)
        }
        val coverVariant = variant.toCoverAssetVariant()

        val coverIdentity = item.displayCoverIdentity()
        sourceTypeByItemId[item.id] = item.sourceType
        val canFetchRemoteCover = remoteSourceConnectivityPolicy.canFetchCover(item.sourceType)
        scheduleCacheWarmup(item.sourceType)
        val presentedUri = if (canFetchRemoteCover) {
            visibleLibraryCoverRegistry.presentedUriFor(item.id, coverVariant, coverIdentity)
        } else {
            visibleLibraryCoverRegistry.resolvedUriFor(item.id, coverVariant, coverIdentity)
        }
        presentedUri?.let { return it }
        if (item.needsCatalogLookup()) return null
        if (item.sourceType !in sourcesBeingReset) {
            cachedCoverUri(item, variant)?.let { cachedUri ->
                visibleLibraryCoverRegistry.promoteResolvedUriImmediately(item.id, coverVariant, cachedUri, coverIdentity)
                return visibleLibraryCoverRegistry.presentedUriFor(item.id, coverVariant, coverIdentity)
            }
        }
        if (coverDataSources[item.sourceType]?.usesRemoteDisplayFallback == false) {
            return null
        }
        if (!canFetchRemoteCover) {
            return null
        }
        return remoteFallbackCoverUrlFor(item)?.also { fallbackUri ->
            visibleLibraryCoverRegistry.rememberDisplayedFallbackUri(
                itemId = item.id,
                variant = coverVariant,
                uri = fallbackUri,
                coverIdentity = coverIdentity,
            )
        }
    }

    fun coverPrefetchKeyFor(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): String? {
        if (item.sourceType == SourceType.LOCAL) return null
        val coverIdentity = item.coverRevision() ?: NO_COVER_IDENTITY_PREFETCH_SEGMENT
        return "remote-cover:${item.sourceType.name.lowercase()}:${item.id}:${variant.name.lowercase()}" +
            ":cover=$coverIdentity:coverv=${prefetchVersion[item.sourceType] ?: 0L}"
    }

    fun ensureCoverCached(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
        scope: CoroutineScope,
        onError: (String) -> Unit,
    ) {
        val coverVariant = variant.toCoverAssetVariant()
        val coverIdentity = item.displayCoverIdentity()
        sourceTypeByItemId[item.id] = item.sourceType
        scheduleCacheWarmup(item.sourceType)
        val dataSource = coverDataSources[item.sourceType] ?: return
        if (item.sourceType in sourcesBeingReset) return
        val requestKey = RemoteCoverRequestKey(
            itemId = item.id,
            variant = coverVariant,
            coverIdentity = coverIdentity,
        )
        val snapshot = item.needsCatalogLookup()
        val cachedCover = if (snapshot) null else dataSource.indexedCover(item, variant)
        cachedCover?.uri?.toString()
            ?.takeIf(String::isNotBlank)
            ?.let { cachedUri ->
                visibleLibraryCoverRegistry.promoteResolvedUriWhenViewportIdle(item.id, coverVariant, cachedUri, coverIdentity)
                lastErrorMessageBySource.remove(item.sourceType)
                if (cachedCover.isPersistent && cachedCover.matchesRequestedVariant) {
                    return
                }
            }
        // Even offline, a cold index miss can be a disk hit. Check connectivity after the IO lookup.
        if (requestKey in pendingCoverKeys) return
        pendingCoverKeys += requestKey
        val requestNonce = nextRequestNonce++
        val requestSourceResetVersion = sourceResetVersion(item.sourceType)
        activeRequestNonceByKey[requestKey] = requestNonce
        val job = scope.launch {
            try {
                val (resolved, cached) = withContext(appDispatchers.io) {
                    coverRequestSemaphore.withPermit {
                        val row = if (snapshot) resolveCatalogItem(item) else item
                        dataSource.cachedCoverForReference(row, item, variant)
                    }
                }
                if (!isActiveRequest(item, requestKey, requestNonce, requestSourceResetVersion)) return@launch
                if (cached != null) {
                    visibleLibraryCoverRegistry.promoteResolvedUriWhenViewportIdle(
                        item.id, coverVariant, cached.uri.toString(), coverIdentity,
                    )
                    lastErrorMessageBySource.remove(item.sourceType)
                    if (cached.isPersistent && cached.matchesRequestedVariant) return@launch
                }
                if (snapshot && resolved.remoteId == null) return@launch
                if (!remoteSourceConnectivityPolicy.canFetchCover(item.sourceType)) {
                    waitForConnection(item.sourceType)
                    return@launch
                }
                val cachedUri = withContext(appDispatchers.io) {
                    coverRequestSemaphore.withPermit { dataSource.getCoverUri(resolved, variant)?.toString() }
                }
                if (!cachedUri.isNullOrBlank() && isActiveRequest(item, requestKey, requestNonce, requestSourceResetVersion)) {
                    val currentUri = visibleLibraryCoverRegistry.presentedUriFor(item.id, coverVariant, coverIdentity)
                    if (currentUri != cachedUri) {
                        Log.d(LOG_TAG, "Cached ${item.sourceType} ${variant.name.lowercase()} cover for ${item.id}: $cachedUri")
                        visibleLibraryCoverRegistry.promoteResolvedUriWhenViewportIdle(item.id, coverVariant, cachedUri, coverIdentity)
                    }
                    lastErrorMessageBySource.remove(item.sourceType)
                } else if (cachedUri.isNullOrBlank()) {
                    Log.w(LOG_TAG, "${item.sourceType} ${variant.name.lowercase()} cover cache returned no URI for ${item.id}.")
                }
            } catch (cancellation: CancellationException) {
                throw cancellation
            } catch (throwable: Throwable) {
                if (isActiveRequest(item, requestKey, requestNonce, requestSourceResetVersion)) {
                    Log.w(LOG_TAG, "Unable to cache ${item.sourceType} ${variant.name.lowercase()} cover for ${item.id}.", throwable)
                    val message = "Unable to load ${item.sourceType.displayName()} covers: ${throwable.userFacingMessage()}"
                    if (lastErrorMessageBySource[item.sourceType] != message) {
                        lastErrorMessageBySource[item.sourceType] = message
                        onError(message)
                    }
                }
            } finally {
                if (activeRequestNonceByKey[requestKey] == requestNonce) {
                    activeRequestNonceByKey.remove(requestKey)
                    pendingCoverKeys -= requestKey
                }
            }
        }
        coverRequestJobsByKey[requestKey] = job
        job.invokeOnCompletion {
            if (coverRequestJobsByKey[requestKey] === job) {
                coverRequestJobsByKey.remove(requestKey)
            }
        }
    }

    /** [onConnectivityChanged] asks again for the covers that wait here. */
    private fun waitForConnection(sourceType: SourceType) {
        waitingForConnection += sourceType
        backgroundScope.launch { connectivity?.checkForScreen(sourceType) }
    }

    // List, Journal and upload references can lack the file key even when they know the server ID.
    private fun ReadableItem.needsCatalogLookup() = readableItemLookup != null && !hasCoverFileIdentity()

    private fun ReadableItem.displayCoverIdentity(): String {
        // The same server ID and artwork revision can point to a different edition after a reimport.
        return "${remoteFileId.orEmpty()}:${remoteFileType.orEmpty()}:${coverRevision().orEmpty()}"
    }

    private fun ReadableItem.coverRevision(): String? {
        val identity = coverIdentityFileSegment()
        return if (needsCatalogLookup()) "snapshot:${identity.orEmpty()}" else identity
    }

    private suspend fun resolveCatalogItem(item: ReadableItem): ReadableItem {
        return readableItemLookup?.getItemById(item.id)
            ?.takeIf { it.id == item.id && it.sourceType == item.sourceType } ?: item
    }

    /** Retry visible misses after the startup probe, without invalidating files or in-flight requests. */
    fun onConnectivityChanged() {
        val ready = waitingForConnection.filter(remoteSourceConnectivityPolicy::canFetchCover)
        waitingForConnection.removeAll(ready.toSet())
        ready.forEach(::retryVisibleCovers)
    }

    fun cachedCoverFileCount(sourceType: SourceType) = flow<Int> {
        val source = coverDataSources[sourceType] ?: return@flow
        prepareSource(sourceType)?.join()
        emitAll(source.cachedCoverFileCount)
    }

    fun prepareSource(sourceType: SourceType): Job? {
        val indexed = CompletableDeferred<Unit>()
        val warmup = scheduleCacheWarmup(sourceType) { indexed.complete(Unit) } ?: return null
        // Also release on failure, cancellation or joining a scan already started by a card.
        warmup.invokeOnCompletion { indexed.complete(Unit) }
        return indexed
    }

    fun onLibraryViewportScrollingChanged(
        isScrolling: Boolean,
    ) {
        visibleLibraryCoverRegistry.onViewportScrollingChanged(isScrolling)
    }

    suspend fun resetSource(
        sourceType: SourceType,
    ) {
        val dataSource = coverDataSources[sourceType] ?: return
        sourcesBeingReset += sourceType
        waitingForConnection -= sourceType
        sourceWarmupJobs.remove(sourceType)?.cancel()
        bumpSourceResetVersion(sourceType)
        val itemIds = itemIdsForSource(sourceType)
        cancelRequestsForItems(itemIds)
        visibleLibraryCoverRegistry.removeAll(itemIds)
        try {
            dataSource.clearCachedCovers()
        } finally {
            clearSource(sourceType)
            bumpSourceResetVersion(sourceType)
            sourcesBeingReset -= sourceType
        }
    }

    fun refreshSourceAfterCatalogSync(
        sourceType: SourceType,
    ) {
        bumpSourceResetVersion(sourceType)
        clearSource(sourceType)
    }

    fun removeMissingItems(
        activeItemIds: Set<String>,
    ) {
        val missingItemIds = sourceTypeByItemId.keys.filterNotTo(mutableSetOf(), activeItemIds::contains)
        missingItemIds.forEach(sourceTypeByItemId::remove)
        visibleLibraryCoverRegistry.removeAll(missingItemIds)
        activeRequestNonceByKey.keys.removeAll { key -> key.itemId in missingItemIds }
        cancelRequestsForItems(missingItemIds)
        pendingCoverKeys.removeAll { key -> key.itemId !in activeItemIds }
    }

    fun clearSource(
        sourceType: SourceType,
    ) {
        val itemIds = itemIdsForSource(sourceType)
        cancelRequestsForItems(itemIds)
        visibleLibraryCoverRegistry.removeAll(itemIds)
        itemIds.forEach(sourceTypeByItemId::remove)
        activeRequestNonceByKey.keys.removeAll { key -> key.itemId in itemIds }
        pendingCoverKeys.removeAll { key -> key.itemId in itemIds }
        lastErrorMessageBySource.remove(sourceType)
    }

    private fun scheduleCacheWarmup(sourceType: SourceType, onIndexed: () -> Unit = {}): Job? {
        val dataSource = coverDataSources[sourceType]
        if (sourceType == SourceType.LOCAL || sourceType in sourcesBeingReset || dataSource == null) return null
        // Warmup only uses local storage. Keep the successful job until reset, and let
        // failures retry. Completion runs on IO and can race reset or a new request.
        val job = sourceWarmupJobs.computeIfAbsent(sourceType) {
            backgroundScope.launch(start = CoroutineStart.LAZY) {
                runSuspendCatching { dataSource.warmCacheIndexes(onIndexed) }
                    .onFailure { throwable ->
                        sourceWarmupJobs.remove(sourceType, requireNotNull(coroutineContext[Job]))
                        Log.w(LOG_TAG, "Unable to warm ${sourceType.name.lowercase()} cover cache indexes.", throwable)
                    }
            }
        }
        job.start()
        return job
    }

    private fun isActiveRequest(
        item: ReadableItem,
        key: RemoteCoverRequestKey,
        requestNonce: Long,
        requestSourceResetVersion: Long,
    ): Boolean {
        return activeRequestNonceByKey[key] == requestNonce &&
            sourceResetVersion(item.sourceType) == requestSourceResetVersion &&
            sourceTypeByItemId[item.id] == item.sourceType
    }

    private fun sourceResetVersion(sourceType: SourceType): Long = sourceResetVersionBySource[sourceType] ?: 0L

    private fun bumpSourceResetVersion(
        sourceType: SourceType,
    ) {
        sourceResetVersionBySource[sourceType] = sourceResetVersion(sourceType) + 1L
        retryVisibleCovers(sourceType)
    }

    private fun retryVisibleCovers(sourceType: SourceType) {
        prefetchVersion[sourceType] = (prefetchVersion[sourceType] ?: 0L) + 1L
        _coverResetGeneration.update { generation -> generation + 1L }
    }

    private fun itemIdsForSource(sourceType: SourceType): Set<String> =
        sourceTypeByItemId.entries
            .asSequence()
            .filter { (_, itemSourceType) -> itemSourceType == sourceType }
            .mapTo(mutableSetOf()) { (itemId, _) -> itemId }

    private fun cancelRequestsForItems(itemIds: Set<String>) {
        coverRequestJobsByKey.entries
            .filter { (key, _) -> key.itemId in itemIds }
            .forEach { (key, job) ->
                job.cancel()
                coverRequestJobsByKey.remove(key)
            }
    }

    private fun cachedCoverUri(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): String? = coverDataSources[item.sourceType]
        ?.indexedCover(item, variant)
        ?.uri
        ?.toString()
        ?.takeIf(String::isNotBlank)

    private fun versionRemoteCoverUrl(
        sourceType: SourceType,
        url: String?,
    ): String? {
        if (url.isNullOrBlank()) return url
        val resetVersion = sourceResetVersion(sourceType)
        if (resetVersion <= 0L) return url
        return runCatching {
            val uri = URI(url)
            val scheme = uri.scheme?.lowercase()
            if (scheme != "http" && scheme != "https") {
                return url
            }
            val versionFragment = "coverv=$resetVersion"
            URI(
                uri.scheme,
                uri.userInfo,
                uri.host,
                uri.port,
                uri.path,
                uri.query,
                listOfNotNull(uri.fragment?.takeIf(String::isNotBlank), versionFragment).joinToString("&"),
            ).toString()
        }.getOrDefault(url)
    }

    private fun remoteFallbackCoverUrlFor(
        item: ReadableItem,
    ): String? = versionRemoteCoverUrl(
        sourceType = item.sourceType,
        url = coverAccess[item.sourceType]?.remoteCoverUrl(item),
    )
}

private data class RemoteCoverRequestKey(
    val itemId: String,
    val variant: LibraryCoverVariant,
    val coverIdentity: String?,
)

private const val LOG_TAG = "UnifiedReaderRemoteCover"
private const val REMOTE_COVER_CACHE_CONCURRENCY = 4
private const val NO_COVER_IDENTITY_PREFETCH_SEGMENT = "no-cover-identity"

private fun defaultOnlineCoverConnectivityPolicy(): RemoteSourceConnectivityPolicy =
    RemoteSourceConnectivityPolicy().apply {
        SourceType.entries.filterNot { it == SourceType.LOCAL }.forEach(::markReachable)
    }
