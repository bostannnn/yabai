package com.example.unifiedreader

import android.os.SystemClock
import android.util.Log
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.reader.comics.ComicPageLoaderCacheSizing
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.withPermit

/** One job per preview window, with a separate set of jobs and version counters for each loader. */
class ComicPreviewJobs(
    private val scope: CoroutineScope,
    private val logTag: String,
) {
    class Window(
        val itemId: String,
        val key: String,
        val priorityPageIndex: Int?,
        // Archives key individual windows. Server keys already cover the whole item and preview size.
        val replaceWindowPrefix: String? = null,
    )

    private class Running(val priorityPageIndex: Int, val job: Job)

    private val jobs = mutableMapOf<String, Running>()
    private val lock = Any()
    private val versions = MutableStateFlow<Map<String, Long>>(emptyMap())

    fun observeVersion(previewCacheKeys: Set<String>): Flow<Long> = versions
        .map { counts -> previewCacheKeys.sumOf { key -> counts[key] ?: 0L } }
        .distinctUntilChanged()

    fun incrementVersion(key: String) {
        versions.update { counts -> counts + (key to ((counts[key] ?: 0L) + 1L)) }
    }

    /** The archive source supplies the priority relative to the entry list. */
    fun retargetEntries(
        window: Window,
        entryNames: List<String>,
        warm: suspend (String) -> Unit,
    ) = retarget(window, entryNames) {
        val indices = entryNames.indices
        val pending = window.priorityPageIndex?.let { priority ->
            indices.sortedWith(distanceOrder<Int>(priority) { it })
        } ?: indices.toList()
        launchWorkers(pending) { index -> warm(entryNames[index]) }
    }

    internal fun retargetPages(
        window: Window,
        pages: List<ComicPageSpec>,
        warm: suspend (ComicPageSpec) -> Unit,
    ) = retarget(window, pages) {
        val pending = window.priorityPageIndex?.let { priority ->
            pages.sortedWith(distanceOrder(priority, ComicPageSpec::pageIndex))
        } ?: pages
        launchWorkers(pending, warm)
    }

    private fun retarget(
        window: Window,
        pages: List<*>,
        work: suspend CoroutineScope.() -> Unit,
    ) {
        val priorityKey = window.priorityPageIndex ?: -1
        synchronized(lock) {
            jobs.entries
                .filter { (_, running) -> running.job.isCancelled || running.job.isCompleted }
                .map(Map.Entry<String, Running>::key)
                .forEach(jobs::remove)
            window.replaceWindowPrefix?.let { prefix ->
                cancelWhereLocked { key -> key.startsWith(prefix) && key != window.key }
            }
            jobs[window.key]?.let { existing ->
                if (existing.priorityPageIndex == priorityKey) return
                existing.job.cancel()
                jobs.remove(window.key)
            }
            val job = scope.launch {
                val startedAt = SystemClock.elapsedRealtime()
                Log.d(
                    logTag,
                    "Preview prefetch start item=${window.itemId} pages=${pages.size} priorityPage=${window.priorityPageIndex}.",
                )
                try {
                    coroutineScope(work)
                } catch (_: CancellationException) {
                    // Preview warming is best effort.
                } finally {
                    Log.d(
                        logTag,
                        "Preview prefetch finish item=${window.itemId} duration=${SystemClock.elapsedRealtime() - startedAt}ms.",
                    )
                    synchronized(lock) {
                        if (jobs[window.key]?.job === coroutineContext[Job]) jobs.remove(window.key)
                    }
                }
            }
            jobs[window.key] = Running(priorityKey, job)
        }
    }

    private fun <T> CoroutineScope.launchWorkers(pending: List<T>, warm: suspend (T) -> Unit) {
        val nextPageIndex = AtomicInteger(0)
        repeat(minOf(ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY, pending.size)) {
            launch {
                while (true) {
                    val index = nextPageIndex.getAndIncrement()
                    if (index >= pending.size) return@launch
                    warm(pending[index])
                }
            }
        }
    }

    fun cancelWhere(predicate: (String) -> Boolean) {
        synchronized(lock) { cancelWhereLocked(predicate) }
    }

    private fun cancelWhereLocked(predicate: (String) -> Boolean) {
        jobs.entries
            .filter { (key, _) -> predicate(key) }
            .toList()
            .forEach { (key, running) ->
                running.job.cancel()
                jobs.remove(key)
            }
    }

    fun cancelAll() {
        synchronized(lock) {
            jobs.values.forEach { it.job.cancel() }
            jobs.clear()
        }
    }
}

private fun <T> distanceOrder(priority: Int, pageIndex: (T) -> Int): Comparator<T> =
    compareBy<T> { page -> abs(pageIndex(page) - priority) }.thenBy { page -> pageIndex(page) }

/** The loader reads its current generation inside [warm], after both gates. */
suspend inline fun ComicPageMemoryCaches.warmPreviewIfMissing(
    previewCacheKey: String,
    coordinator: ReaderWorkCoordinator,
    warm: () -> Unit,
) {
    if (previewBytesCache[previewCacheKey] == null) {
        previewPrefetchSemaphore.withPermit {
            coordinator.awaitReaderBestEffortWorkAllowed()
            warm()
        }
    }
}

/** Collect under the loader's byte request lock. The loader cancels the deferreds after releasing it. */
fun <K, V> collectComicRequestsToCancel(
    pages: MutableMap<K, V>,
    previews: MutableMap<K, V>,
    into: MutableList<Deferred<ByteArray?>>,
    deferred: (V) -> Deferred<ByteArray?>,
    matches: (K, V) -> Boolean,
) {
    fun collect(requests: MutableMap<K, V>) {
        requests.entries
            .filter { (key, request) -> matches(key, request) }
            .toList()
            .forEach { (key, request) ->
                requests.remove(key)
                into += deferred(request)
            }
    }
    collect(pages)
    collect(previews)
}

fun ComicPageLoadResult.traceLabel(): String = when (this) {
    is ComicPageLoadResult.Success -> "success"
    is ComicPageLoadResult.Failure -> "failure"
}
