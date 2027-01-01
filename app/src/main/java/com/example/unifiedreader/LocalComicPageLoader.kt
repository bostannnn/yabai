package com.example.unifiedreader

import com.example.unifiedreader.core.model.runSuspendCatching
import android.content.Context
import android.net.Uri
import android.os.SystemClock
import android.util.Log
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.reader.comics.ComicPageMetadata
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewOptions
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewResult
import com.example.unifiedreader.feature.reader.comics.ComicPagePrefetchWindow
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.comics.candidateIndexes
import com.example.unifiedreader.feature.reader.comics.ComicPageImageSource
import com.example.unifiedreader.feature.reader.comics.decodeComicPageMetadata
import com.example.unifiedreader.feature.reader.comics.decodeComicPagePreview
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext
import kotlinx.coroutines.flow.Flow
import java.io.File

internal class LocalComicPageLoader(
    private val context: Context,
    private val comicArchiveCodecs: List<ComicArchiveCodec>,
    private val scope: CoroutineScope,
    private val previewStore: PersistentComicPagePreviewStore? = null,
    private val readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(),
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
) {
    private val memory = ComicPageMemoryCaches()
    private val cacheGenerationByItemId = mutableMapOf<String, Int>()
    private var baseCacheGeneration = 0
    private val inFlightByteRequests = mutableMapOf<LocalPageByteRequestKey, LocalInFlightByteRequest>()
    private val inFlightPreviewByteRequests = mutableMapOf<LocalPageByteRequestKey, LocalInFlightByteRequest>()
    private val byteRequestLock = Any()
    private val prefetchJobs = ComicPagePrefetchJobs(scope)
    private val previewJobs = ComicPreviewJobs(scope, LOG_TAG)

    suspend fun loadPageMetadata(
        item: ReadableItem,
        record: LocalDocumentRecord,
        entryName: String,
    ): ComicPageMetadata? {
        val codec = comicArchiveCodecs.firstOrNull { it.format == record.format } ?: return null
        val cacheKey = pageCacheKey(item.id, record, entryName)
        val requestGeneration = generationFor(item.id)
        memory.pageMetadataCache[cacheKey]?.let { return it }
        readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
        return withContext(ioDispatcher) {
            memory.metadataLoadSemaphore.withPermit {
                readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
                memory.pageMetadataCache[cacheKey]?.let { return@withPermit it }
                val metadata = try {
                    readPage(
                        LocalPageRequest(item.id, cacheKey, requestGeneration, record, codec, entryName),
                        priority = ComicPageLoadPriority.Prefetch,
                    ) { it.metadata }
                } catch (cancellation: CancellationException) {
                    currentCoroutineContext().ensureActive()
                    null
                }
                if (metadata != null && generationFor(item.id) == requestGeneration) {
                    memory.pageMetadataCache.put(cacheKey, metadata)
                }
                metadata
            }
        }
    }

    suspend fun loadPageImage(
        item: ReadableItem,
        record: LocalDocumentRecord,
        entryName: String,
        priority: ComicPageLoadPriority,
    ): ComicPageLoadResult {
        val codec = comicArchiveCodecs.firstOrNull { it.format == record.format }
            ?: return ComicPageLoadResult.Failure("Unsupported archive format.")
        val cacheKey = pageCacheKey(item.id, record, entryName)
        val requestGeneration = generationFor(item.id)
        memory.pageBitmapCache[cacheKey]?.let { return it }
        if (priority == ComicPageLoadPriority.Visible) {
            cancelBestEffortWorkForVisibleLoad(itemId = item.id)
        }
        val startedAt = if (priority == ComicPageLoadPriority.Visible) {
            SystemClock.elapsedRealtime().also {
                Log.d(LOG_TAG, "Visible page load start item=${item.id} entry=$entryName.")
            }
        } else {
            0L
        }
        var loadedResult: ComicPageLoadResult? = null
        try {
            val result = when (priority) {
                ComicPageLoadPriority.Visible -> readerWorkCoordinator.runVisiblePageLoad(item.id) {
                    try {
                        loadPageImageWithPriority(
                            itemId = item.id,
                            record = record,
                            codec = codec,
                            entryName = entryName,
                            cacheKey = cacheKey,
                            requestGeneration = requestGeneration,
                            priority = priority,
                        )
                    } catch (cancellation: CancellationException) {
                        currentCoroutineContext().ensureActive()
                        ComicPageLoadResult.Failure("Page load was interrupted.")
                    }
                }
                ComicPageLoadPriority.Prefetch -> {
                    readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
                    try {
                        loadPageImageWithPriority(
                            itemId = item.id,
                            record = record,
                            codec = codec,
                            entryName = entryName,
                            cacheKey = cacheKey,
                            requestGeneration = requestGeneration,
                            priority = priority,
                        )
                    } catch (cancellation: CancellationException) {
                        currentCoroutineContext().ensureActive()
                        ComicPageLoadResult.Failure("Page prefetch was interrupted.")
                    }
                }
            }
            loadedResult = result
            if (result is ComicPageLoadResult.Success && generationFor(item.id) == requestGeneration) {
                memory.pageBitmapCache.put(cacheKey, result)
            }
            return result
        } finally {
            if (priority == ComicPageLoadPriority.Visible) {
                Log.d(
                    LOG_TAG,
                    "Visible page load finish item=${item.id} entry=$entryName result=${loadedResult?.traceLabel() ?: "cancelled"} duration=${SystemClock.elapsedRealtime() - startedAt}ms.",
                )
            }
        }
    }

    suspend fun loadPagePreview(
        item: ReadableItem,
        record: LocalDocumentRecord,
        entryName: String,
        options: ComicPagePreviewOptions,
    ): ComicPagePreviewResult {
        val codec = comicArchiveCodecs.firstOrNull { it.format == record.format }
            ?: return ComicPagePreviewResult.Unavailable
        val cacheKey = pageCacheKey(item.id, record, entryName)
        val previewCacheKey = pagePreviewCacheKey(cacheKey, options)
        val requestGeneration = generationFor(item.id)
        memory.pagePreviewCache[previewCacheKey]?.let { return it }
        readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
        val loadedResult = withContext(ioDispatcher) {
            memory.previewLoadSemaphore.withPermit {
                readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
                memory.pagePreviewCache[previewCacheKey]?.let { return@withPermit it }
                var previewBytesCancelled = false
                val previewBytes = try {
                    loadPreviewBytes(
                        itemId = item.id,
                        cacheKey = cacheKey,
                        previewCacheKey = previewCacheKey,
                        requestGeneration = requestGeneration,
                        record = record,
                        codec = codec,
                        entryName = entryName,
                        options = options,
                        priority = ComicPageLoadPriority.Prefetch,
                    )
                } catch (cancellation: CancellationException) {
                    currentCoroutineContext().ensureActive()
                    previewBytesCancelled = true
                    null
                }
                if (previewBytesCancelled) {
                    return@withPermit ComicPagePreviewResult.Unavailable
                }
                decodePreviewResult(
                    itemId = item.id,
                    cacheKey = cacheKey,
                    requestGeneration = requestGeneration,
                    bytes = previewBytes,
                    options = options,
                ) ?: try {
                    readPage(
                        LocalPageRequest(item.id, cacheKey, requestGeneration, record, codec, entryName),
                        priority = ComicPageLoadPriority.Prefetch,
                    ) { source -> source.preview(options) }
                } catch (cancellation: CancellationException) {
                    currentCoroutineContext().ensureActive()
                    null
                } ?: ComicPagePreviewResult.Unavailable
            }
        }
        return if (loadedResult is ComicPagePreviewResult.Success && generationFor(item.id) == requestGeneration) {
            memory.pagePreviewCache.put(previewCacheKey, loadedResult)
            loadedResult
        } else ComicPagePreviewResult.Unavailable
    }

    private fun decodePreviewResult(
        itemId: String,
        cacheKey: String,
        requestGeneration: Int,
        bytes: ByteArray?,
        options: ComicPagePreviewOptions,
    ): ComicPagePreviewResult.Success? {
        if (bytes == null) return null
        decodeComicPageMetadata(bytes)?.let { metadata ->
            if (generationFor(itemId) == requestGeneration) {
                memory.pageMetadataCache.put(cacheKey, metadata)
            }
        }
        return decodeComicPagePreview(bytes, options)
    }

    fun cachedPageMetadata(
        item: ReadableItem,
        record: LocalDocumentRecord,
        entryName: String,
    ): ComicPageMetadata? = memory.pageMetadataCache[pageCacheKey(item.id, record, entryName)]

    fun observePagePreviewVersion(
        previewCacheKeys: Set<String>,
    ): Flow<Long> = previewJobs.observeVersion(previewCacheKeys)

    fun pagePreviewCacheKeys(
        item: ReadableItem,
        record: LocalDocumentRecord,
        entryNames: List<String>,
        options: ComicPagePreviewOptions,
    ): Set<String> = entryNames
        .map { entryName ->
            pagePreviewCacheKey(
                pageCacheKey = pageCacheKey(item.id, record, entryName),
                options = options,
            )
        }
        .toSet()

    fun prefetchPagePreviews(
        item: ReadableItem,
        record: LocalDocumentRecord,
        entryNames: List<String>,
        options: ComicPagePreviewOptions,
        priorityPageIndex: Int?,
    ) {
        val codec = comicArchiveCodecs.firstOrNull { it.format == record.format } ?: return
        if (entryNames.isEmpty()) return
        val prefetchKeyPrefix = "${item.id}::preview-prefetch:${options.targetLongEdge}:${options.maxPixelCount}"
        val prefetchKey = "$prefetchKeyPrefix:${entryNames.previewWindowKey()}"
        previewJobs.retargetEntries(
            window = ComicPreviewJobs.Window(
                itemId = item.id,
                key = prefetchKey,
                priorityPageIndex = priorityPageIndex,
                replaceWindowPrefix = prefetchKeyPrefix,
            ),
            entryNames = entryNames,
        ) { entryName ->
            val cacheKey = pageCacheKey(item.id, record, entryName)
            val previewCacheKey = pagePreviewCacheKey(cacheKey, options)
            memory.warmPreviewIfMissing(previewCacheKey, readerWorkCoordinator) {
                loadPreviewBytes(
                    itemId = item.id,
                    cacheKey = cacheKey,
                    previewCacheKey = previewCacheKey,
                    requestGeneration = generationFor(item.id),
                    record = record,
                    codec = codec,
                    entryName = entryName,
                    options = options,
                    priority = ComicPageLoadPriority.Prefetch,
                )
            }
        }
    }

    fun prefetchAround(
        item: ReadableItem,
        record: LocalDocumentRecord,
        settledPageIndex: Int,
        pageCount: Int,
    ) {
        prefetchAround(
            item = item,
            record = record,
            settledPageIndex = settledPageIndex,
            pageCount = pageCount,
            window = ComicPagePrefetchWindow(),
        )
    }

    fun prefetchAround(
        item: ReadableItem,
        record: LocalDocumentRecord,
        settledPageIndex: Int,
        pageCount: Int,
        window: ComicPagePrefetchWindow,
    ) {
        if (pageCount <= 1) return
        val candidateIndexes = window.candidateIndexes(
            settledPageIndex = settledPageIndex,
            pageCount = minOf(pageCount, record.pageEntryNames.size),
        )
        prefetchJobs.retarget(
            targets = candidateIndexes.map { pageIndex ->
                val entryName = record.pageEntryNames[pageIndex]
                pageCacheKey(item.id, record, entryName) to suspend {
                    loadPageImage(
                        item = item,
                        record = record,
                        entryName = entryName,
                        priority = ComicPageLoadPriority.Prefetch,
                    )
                }
            },
            isCached = { cacheKey -> memory.pageBitmapCache.get(cacheKey) != null },
        )
    }

    private suspend fun loadPageImageWithPriority(
        itemId: String,
        record: LocalDocumentRecord,
        codec: ComicArchiveCodec,
        entryName: String,
        cacheKey: String,
        requestGeneration: Int,
        priority: ComicPageLoadPriority,
    ): ComicPageLoadResult = withContext(ioDispatcher) {
        memory.semaphoreFor(priority).withPermit {
            if (priority == ComicPageLoadPriority.Prefetch) {
                readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
            }
            memory.pageBitmapCache[cacheKey]?.let { return@withPermit it }
            decodePageImage(
                itemId = itemId,
                record = record,
                codec = codec,
                entryName = entryName,
                cacheKey = cacheKey,
                requestGeneration = requestGeneration,
                priority = priority,
            )
        }
    }

    private fun cancelBestEffortWorkForVisibleLoad(
        itemId: String,
    ) {
        val byteRequestsToCancel = mutableListOf<Deferred<ByteArray?>>()
        synchronized(byteRequestLock) {
            collectComicRequestsToCancel(
                pages = inFlightByteRequests,
                previews = inFlightPreviewByteRequests,
                into = byteRequestsToCancel,
                deferred = LocalInFlightByteRequest::deferred,
            ) { key, request ->
                key.cacheKey.startsWith("$itemId::") && request.priority == ComicPageLoadPriority.Prefetch
            }
        }
        byteRequestsToCancel.forEach { request -> request.cancel() }
        cancelPrefetchesFor(itemId)
    }

    private fun cancelPrefetchesFor(itemId: String) {
        prefetchJobs.cancelWhere { cacheKey -> cacheKey.startsWith("$itemId::") }
        previewJobs.cancelWhere { cacheKey -> cacheKey.startsWith("$itemId::") }
    }

    private fun cancelAllPrefetches() {
        prefetchJobs.cancelAll()
        previewJobs.cancelAll()
    }

    fun clear(itemId: String) {
        val byteRequestsToCancel = mutableListOf<Deferred<ByteArray?>>()
        synchronized(byteRequestLock) {
            cacheGenerationByItemId[itemId] = generationFor(itemId) + 1
            collectComicRequestsToCancel(
                pages = inFlightByteRequests,
                previews = inFlightPreviewByteRequests,
                into = byteRequestsToCancel,
                deferred = LocalInFlightByteRequest::deferred,
            ) { key, _ ->
                key.cacheKey.startsWith("$itemId::")
            }
        }
        byteRequestsToCancel.forEach { request -> request.cancel() }
        memory.evictKeys { cacheKey -> cacheKey.startsWith("$itemId::") }
        cancelPrefetchesFor(itemId)
    }

    fun clearAll() {
        val byteRequestsToCancel = mutableListOf<Deferred<ByteArray?>>()
        synchronized(byteRequestLock) {
            advanceAllCacheGenerationsLocked()
            byteRequestsToCancel += inFlightByteRequests.values.map(LocalInFlightByteRequest::deferred)
            byteRequestsToCancel += inFlightPreviewByteRequests.values.map(LocalInFlightByteRequest::deferred)
            inFlightByteRequests.clear()
            inFlightPreviewByteRequests.clear()
        }
        byteRequestsToCancel.forEach { request -> request.cancel() }
        memory.evictAll()
        cancelAllPrefetches()
    }

    fun trimMemoryCaches(
        request: ReaderMemoryTrimRequest,
    ) {
        if (request.mode == ReaderMemoryTrimMode.ClearAll) {
            clearAll()
            return
        }
        synchronized(byteRequestLock) {
            advanceAllCacheGenerationsLocked()
        }
        cancelBestEffortWorkForMemoryTrim()
        val retention = request.retention
        memory.trimForMemory(
            retainPage = retention?.let { { cacheKey -> it.shouldRetainLocalPageCacheKey(cacheKey) } },
        )
    }

    private fun cancelBestEffortWorkForMemoryTrim() {
        val byteRequestsToCancel = mutableListOf<Deferred<ByteArray?>>()
        synchronized(byteRequestLock) {
            collectComicRequestsToCancel(
                pages = inFlightByteRequests,
                previews = inFlightPreviewByteRequests,
                into = byteRequestsToCancel,
                deferred = LocalInFlightByteRequest::deferred,
            ) { _, request ->
                request.priority == ComicPageLoadPriority.Prefetch
            }
        }
        byteRequestsToCancel.forEach { request -> request.cancel() }
        cancelAllPrefetches()
    }

    private fun ReaderPageCacheRetention.shouldRetainLocalPageCacheKey(
        cacheKey: String,
    ): Boolean = pageIds.isNotEmpty() &&
        cacheKey.startsWith("$itemId::") &&
        pageIds.any { pageId -> cacheKey.endsWith("::$pageId") }

    private suspend fun decodePageImage(
        itemId: String,
        record: LocalDocumentRecord,
        codec: ComicArchiveCodec,
        entryName: String,
        cacheKey: String,
        requestGeneration: Int,
        priority: ComicPageLoadPriority,
    ): ComicPageLoadResult {
        return runSuspendCatching {
            readPage(
                LocalPageRequest(itemId, cacheKey, requestGeneration, record, codec, entryName),
                priority = priority,
            ) { source ->
                source.metadata?.let { metadata ->
                    if (generationFor(itemId) == requestGeneration) memory.pageMetadataCache.put(cacheKey, metadata)
                }
                source.image()
            } ?: ComicPageLoadResult.Failure("Unable to decode this page.")
        }.getOrElse { throwable ->
            if (throwable is CancellationException) throw throwable
            Log.w(LOG_TAG, "Failed to decode page $entryName for ${record.displayName}", throwable)
            ComicPageLoadResult.Failure("Unable to decode this page.")
        }
    }

    private suspend fun <T> readPage(
        page: LocalPageRequest,
        priority: ComicPageLoadPriority,
        decode: (ComicPageImageSource) -> T?,
    ): T? {
        // Only small encoded bytes can be shared across different requests (bounds, preview,
        // full page). Decode a large file within its owner's lifetime, before cleanup.
        var fromFile: T? = null
        val bytes = loadEntryBytes(page, priority) {
            fromFile = decode(ComicPageImageSource(it))
        }
        currentCoroutineContext().ensureActive()
        return if (bytes != null) decode(ComicPageImageSource(bytes)) else fromFile
    }

    private suspend fun loadEntryBytes(
        page: LocalPageRequest,
        priority: ComicPageLoadPriority,
        consumeFile: (File) -> Unit,
    ): ByteArray? {
        memory.pageBytesCache[page.cacheKey]?.let { return it }
        val requestKey = LocalPageByteRequestKey(page.cacheKey, page.requestGeneration)
        val read = suspend { readAndCacheEntryBytes(page, consumeFile) }
        return if (priority == ComicPageLoadPriority.Visible) {
            loadVisibleBytes(requestKey, read)
        } else {
            loadBackgroundBytes(requestKey, priority, read)
        }
    }

    private suspend fun readAndCacheEntryBytes(
        page: LocalPageRequest,
        consumeFile: (File) -> Unit,
    ): ByteArray? {
        val bytes = page.codec.readEntry(
            context = context,
            uri = Uri.parse(page.record.uri),
            entryName = page.entryName,
            reader = ComicEntryReader<ByteArray>(bytes = { it }, file = { consumeFile(it); null }),
        )
        currentCoroutineContext().ensureActive()
        if (bytes != null && generationFor(page.itemId) == page.requestGeneration) {
            synchronized(byteRequestLock) {
                if (generationFor(page.itemId) == page.requestGeneration) {
                    memory.pageBytesCache.put(page.cacheKey, bytes)
                }
            }
        }
        return bytes
    }

    private suspend fun loadVisibleBytes(
        requestKey: LocalPageByteRequestKey,
        read: suspend () -> ByteArray?,
    ): ByteArray? {
        var cancelledBestEffortRequest: Deferred<ByteArray?>? = null
        var requestToAwait: Deferred<ByteArray?>? = null
        synchronized(byteRequestLock) {
            memory.pageBytesCache[requestKey.cacheKey]?.let { cachedBytes ->
                return cachedBytes
            }
            val existingRequest = inFlightByteRequests[requestKey]
            if (existingRequest != null) {
                if (existingRequest.priority == ComicPageLoadPriority.Prefetch) {
                    inFlightByteRequests.remove(requestKey)
                    cancelledBestEffortRequest = existingRequest.deferred
                } else {
                    requestToAwait = existingRequest.deferred
                }
            }
        }
        cancelledBestEffortRequest?.cancel()
        return requestToAwait?.await() ?: read()
    }

    private suspend fun loadBackgroundBytes(
        requestKey: LocalPageByteRequestKey,
        priority: ComicPageLoadPriority,
        read: suspend () -> ByteArray?,
    ): ByteArray? {
        var joined = false
        val request = synchronized(byteRequestLock) {
            memory.pageBytesCache[requestKey.cacheKey]?.let { cachedBytes ->
                return cachedBytes
            }
            val existingRequest = inFlightByteRequests[requestKey]
            if (existingRequest != null) {
                joined = true
                return@synchronized existingRequest.deferred
            }
            scope.async(ioDispatcher) {
                read()
            }.also { deferred ->
                inFlightByteRequests[requestKey] = LocalInFlightByteRequest(
                    priority = priority,
                    deferred = deferred,
                )
                deferred.invokeOnCompletion {
                    synchronized(byteRequestLock) {
                        if (inFlightByteRequests[requestKey]?.deferred === deferred) {
                            inFlightByteRequests.remove(requestKey)
                        }
                    }
                }
            }
        }
        val bytes = request.await()
        // A joined request decoded its own file. Its file cannot escape or be shared.
        return if (joined && bytes == null) read() else bytes
    }

    private suspend fun loadPreviewBytes(
        itemId: String,
        cacheKey: String,
        previewCacheKey: String,
        requestGeneration: Int,
        record: LocalDocumentRecord,
        codec: ComicArchiveCodec,
        entryName: String,
        options: ComicPagePreviewOptions,
        priority: ComicPageLoadPriority,
    ): ByteArray? {
        memory.previewBytesCache[previewCacheKey]?.let { return it }
        previewStore?.readBytes(previewCacheKey)
            ?.takeIf { cachedBytes ->
                cachedBytes.hasJpegSignature() && decodeComicPageMetadata(cachedBytes) != null
            }
            ?.let { cachedBytes ->
                cachePreviewBytesIfCurrent(itemId, requestGeneration, previewCacheKey, cachedBytes)
                return cachedBytes
            }
        val requestKey = LocalPageByteRequestKey(
            cacheKey = previewCacheKey,
            generation = requestGeneration,
        )
        var cancelledBestEffortRequest: Deferred<ByteArray?>? = null
        val request = synchronized(byteRequestLock) {
            memory.previewBytesCache[previewCacheKey]?.let { cachedBytes ->
                return cachedBytes
            }
            val existingRequest = inFlightPreviewByteRequests[requestKey]
            if (existingRequest != null) {
                if (priority == ComicPageLoadPriority.Visible &&
                    existingRequest.priority == ComicPageLoadPriority.Prefetch
                ) {
                    inFlightPreviewByteRequests.remove(requestKey)
                    cancelledBestEffortRequest = existingRequest.deferred
                } else {
                    return@synchronized existingRequest.deferred
                }
            }
            scope.async(ioDispatcher) {
                val bytes = readPage(
                    LocalPageRequest(itemId, cacheKey, requestGeneration, record, codec, entryName),
                    priority = priority,
                ) { it.previewBytes(options) }
                currentCoroutineContext().ensureActive()
                if (bytes != null && generationFor(itemId) == requestGeneration) {
                    publishPreviewBytes(itemId, requestKey, bytes)
                }
                bytes
            }.also { deferred ->
                inFlightPreviewByteRequests[requestKey] = LocalInFlightByteRequest(
                    priority = priority,
                    deferred = deferred,
                )
                deferred.invokeOnCompletion {
                    synchronized(byteRequestLock) {
                        if (inFlightPreviewByteRequests[requestKey]?.deferred === deferred) {
                            inFlightPreviewByteRequests.remove(requestKey)
                        }
                    }
                }
            }
        }
        cancelledBestEffortRequest?.cancel()
        return request.await()
    }

    private fun cachePreviewBytesIfCurrent(
        itemId: String,
        requestGeneration: Int,
        key: String,
        bytes: ByteArray,
    ): Boolean = synchronized(byteRequestLock) {
        if (generationForLocked(itemId) != requestGeneration) return@synchronized false
        memory.previewBytesCache.put(key, bytes)
        true
    }

    private suspend inline fun publishPreviewBytes(
        itemId: String,
        request: LocalPageByteRequestKey,
        bytes: ByteArray,
    ) {
        if (!cachePreviewBytesIfCurrent(itemId, request.generation, request.cacheKey, bytes)) return
        if (previewStore != null) {
            previewStore.writeBytes(request.cacheKey, bytes)
            if (generationFor(itemId) != request.generation) return
        }
        previewJobs.incrementVersion(request.cacheKey)
    }

    private fun pageCacheKey(
        itemId: String,
        record: LocalDocumentRecord,
        entryName: String,
    ): String = "$itemId::${record.cacheIdentity(context)}::$entryName"

    private fun pagePreviewCacheKey(
        pageCacheKey: String,
        options: ComicPagePreviewOptions,
    ): String = "$pageCacheKey::preview:${options.targetLongEdge}:${options.maxPixelCount}"

    private fun generationFor(itemId: String): Int = synchronized(byteRequestLock) { generationForLocked(itemId) }

    private fun generationForLocked(itemId: String): Int = cacheGenerationByItemId[itemId] ?: baseCacheGeneration

    private fun advanceAllCacheGenerationsLocked() {
        baseCacheGeneration = maxOf(
            baseCacheGeneration,
            cacheGenerationByItemId.values.maxOrNull() ?: baseCacheGeneration,
        ) + 1
        cacheGenerationByItemId.clear()
    }

    private companion object {
        const val LOG_TAG = "ImportedComicArchive"
    }
}

private fun List<String>.previewWindowKey(): String = joinToString(separator = "|").hashCode().toUInt().toString(16)

private fun LocalDocumentRecord.cacheIdentity(
    context: Context,
): String {
    val uri = Uri.parse(uri)
    if (uri.scheme == "file") {
        val file = uri.path?.let(::File)
        if (file != null && file.isFile) {
            return "${uri}::${file.length()}::${file.lastModified()}"
        }
    }
    return "${uri}::${context.contentResolver.queryArchiveSignature(uri)}::${pageCount}::${pageEntryNames.size}"
}

private fun ByteArray.hasJpegSignature(): Boolean {
    return size >= 3 &&
        this[0] == 0xFF.toByte() &&
        this[1] == 0xD8.toByte() &&
        this[2] == 0xFF.toByte()
}

private class LocalPageRequest(
    val itemId: String,
    val cacheKey: String,
    val requestGeneration: Int,
    val record: LocalDocumentRecord,
    val codec: ComicArchiveCodec,
    val entryName: String,
)

private data class LocalPageByteRequestKey(
    val cacheKey: String,
    val generation: Int,
)

private data class LocalInFlightByteRequest(
    val priority: ComicPageLoadPriority,
    val deferred: Deferred<ByteArray?>,
)
