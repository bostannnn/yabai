package com.example.unifiedreader

import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.runSuspendCatching
import android.util.Log
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import java.net.URI
import java.util.concurrent.ConcurrentHashMap
import dagger.hilt.android.scopes.ViewModelScoped
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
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
        if (item.isListSnapshot()) return null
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
        val coverIdentity = item.displayCoverIdentity() ?: NO_COVER_IDENTITY_PREFETCH_SEGMENT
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
        val canFetchRemoteCover = remoteSourceConnectivityPolicy.canFetchCover(item.sourceType)
        scheduleCacheWarmup(item.sourceType)
        val dataSource = coverDataSources[item.sourceType] ?: return
        if (item.sourceType in sourcesBeingReset) return
        val requestKey = RemoteCoverRequestKey(
            itemId = item.id,
            variant = variant,
            coverIdentity = coverIdentity,
        )
        val snapshot = item.isListSnapshot()
        val cachedCover = if (snapshot) null else dataSource.cachedCover(item, variant)
        cachedCover?.uri?.toString()
            ?.takeIf(String::isNotBlank)
            ?.let { cachedUri ->
                visibleLibraryCoverRegistry.promoteResolvedUriWhenViewportIdle(item.id, coverVariant, cachedUri, coverIdentity)
                lastErrorMessageBySource.remove(item.sourceType)
                if (cachedCover.isPersistent && cachedCover.matchesRequestedVariant) {
                    return
                }
            }
        if (!canFetchRemoteCover && !snapshot) {
            waitForConnection(item.sourceType)
            return
        }
        if (requestKey in pendingCoverKeys) return
        pendingCoverKeys += requestKey
        val requestNonce = nextRequestNonce++
        val requestSourceResetVersion = sourceResetVersion(item.sourceType)
        activeRequestNonceByKey[requestKey] = requestNonce
        val job = scope.launch {
            try {
                val (resolved, cached) = withContext(appDispatchers.io) {
                    coverRequestSemaphore.withPermit {
                        val row = resolveCatalogItem(item)
                        row to dataSource.cachedCover(row, variant)
                    }
                }
                if (!isActiveRequest(item, variant, requestNonce, requestSourceResetVersion)) return@launch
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
                if (!cachedUri.isNullOrBlank() && isActiveRequest(item, variant, requestNonce, requestSourceResetVersion)) {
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
                if (isActiveRequest(item, variant, requestNonce, requestSourceResetVersion)) {
                    Log.w(LOG_TAG, "Unable to cache ${item.sourceType} ${variant.name.lowercase()} cover for ${item.id}.", throwable)
                    val message = "Unable to load ${item.sourceType.name.lowercase().replaceFirstChar(Char::titlecase)} covers: ${throwable.userFacingMessage()}"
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

    // A saved list entry lacks the source's file key. Keep it separate until the catalog
    // arrives so a late snapshot lookup cannot mask the complete item's request.
    private fun ReadableItem.isListSnapshot() = remoteId == null && readableItemLookup != null

    private fun ReadableItem.displayCoverIdentity(): String? {
        val identity = coverIdentityFileSegment()
        return if (isListSnapshot()) "snapshot:${identity.orEmpty()}" else identity
    }

    private suspend fun resolveCatalogItem(item: ReadableItem): ReadableItem {
        if (!item.isListSnapshot()) return item
        return readableItemLookup?.getItemById(item.id)
            ?.takeIf { it.id == item.id && it.sourceType == item.sourceType } ?: item
    }

    /** Retry visible misses after the startup probe, without invalidating files or in-flight requests. */
    fun onConnectivityChanged() {
        val ready = waitingForConnection.filter(remoteSourceConnectivityPolicy::canFetchCover)
        waitingForConnection.removeAll(ready.toSet())
        ready.forEach(::retryVisibleCovers)
    }

    fun prepareSource(
        sourceType: SourceType,
    ) {
        scheduleCacheWarmup(sourceType)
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
        cancelRequestsForSource(sourceType)
        clearCachedUrisForSource(sourceType)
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
        val missingItemIds = sourceTypeByItemId.keys
            .toList()
            .filterNot(activeItemIds::contains)
        missingItemIds.forEach(sourceTypeByItemId::remove)
        missingItemIds.forEach(visibleLibraryCoverRegistry::remove)
        missingItemIds.forEach { itemId ->
            activeRequestNonceByKey.keys.removeAll { key -> key.itemId == itemId }
            coverRequestJobsByKey.entries
                .filter { (key, _) -> key.itemId == itemId }
                .forEach { (key, job) ->
                    job.cancel()
                    coverRequestJobsByKey.remove(key)
                }
        }
        pendingCoverKeys.removeAll { key -> key.itemId !in activeItemIds }
    }

    fun clearSource(
        sourceType: SourceType,
    ) {
        val itemIdsForSource = sourceTypeByItemId.entries
            .filter { (_, itemSourceType) -> itemSourceType == sourceType }
            .mapTo(mutableSetOf()) { (itemId, _) -> itemId }
        coverRequestJobsByKey.entries
            .filter { (key, _) -> key.itemId in itemIdsForSource }
            .forEach { (key, job) ->
                job.cancel()
                coverRequestJobsByKey.remove(key)
            }
        itemIdsForSource.forEach(visibleLibraryCoverRegistry::remove)
        itemIdsForSource.forEach(sourceTypeByItemId::remove)
        activeRequestNonceByKey.keys.removeAll { key -> key.itemId in itemIdsForSource }
        pendingCoverKeys.removeAll { key -> key.itemId in itemIdsForSource }
        lastErrorMessageBySource.remove(sourceType)
    }

    private fun scheduleCacheWarmup(
        sourceType: SourceType,
    ) {
        if (sourceType == SourceType.LOCAL || sourceType in sourcesBeingReset) return
        val dataSource = coverDataSources[sourceType] ?: return
        // Warmup only reads local storage. Keep the successful job until reset, and let
        // failures retry. Completion runs on IO and can race reset or a new request.
        val job = sourceWarmupJobs.computeIfAbsent(sourceType) {
            backgroundScope.launch(start = CoroutineStart.LAZY) {
                runSuspendCatching { dataSource.warmCacheIndexes() }
                    .onFailure { throwable ->
                        sourceWarmupJobs.remove(sourceType, requireNotNull(coroutineContext[Job]))
                        Log.w(LOG_TAG, "Unable to warm ${sourceType.name.lowercase()} cover cache indexes.", throwable)
                    }
            }
        }
        job.start()
    }

    private fun isActiveRequest(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
        requestNonce: Long,
        requestSourceResetVersion: Long,
    ): Boolean = activeRequestNonceByKey[RemoteCoverRequestKey(item.id, variant, item.displayCoverIdentity())] == requestNonce &&
        sourceResetVersion(item.sourceType) == requestSourceResetVersion &&
        sourceTypeByItemId[item.id] == item.sourceType

    private fun sourceResetVersion(
        sourceType: SourceType,
    ): Long = sourceResetVersionBySource[sourceType] ?: 0L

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

    private fun cancelRequestsForSource(
        sourceType: SourceType,
    ) {
        sourceTypeByItemId.entries
            .asSequence()
            .filter { (_, itemSourceType) -> itemSourceType == sourceType }
            .map { (itemId, _) -> itemId }
            .toList()
            .forEach { itemId ->
                coverRequestJobsByKey.entries
                    .filter { (key, _) -> key.itemId == itemId }
                    .forEach { (key, job) ->
                        job.cancel()
                        coverRequestJobsByKey.remove(key)
                    }
            }
    }

    private fun clearCachedUrisForSource(
        sourceType: SourceType,
    ) {
        sourceTypeByItemId.entries
            .asSequence()
            .filter { (_, itemSourceType) -> itemSourceType == sourceType }
            .map { (itemId, _) -> itemId }
            .toList()
            .forEach(visibleLibraryCoverRegistry::remove)
    }

    private fun cachedCoverUri(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): String? = coverDataSources[item.sourceType]
        ?.cachedCover(item, variant)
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
    val variant: LibraryCoverImageVariant,
    val coverIdentity: String?,
)

private const val LOG_TAG = "UnifiedReaderRemoteCover"
private const val REMOTE_COVER_CACHE_CONCURRENCY = 4
private const val NO_COVER_IDENTITY_PREFETCH_SEGMENT = "no-cover-identity"

private fun defaultOnlineCoverConnectivityPolicy(): RemoteSourceConnectivityPolicy =
    RemoteSourceConnectivityPolicy().apply {
        SourceType.entries.filterNot { it == SourceType.LOCAL }.forEach(::markReachable)
    }
