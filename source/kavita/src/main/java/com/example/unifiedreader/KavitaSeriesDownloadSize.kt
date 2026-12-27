package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import java.util.concurrent.ConcurrentHashMap
import javax.inject.Inject
import kotlin.math.roundToInt
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

class KavitaSeriesDownloadSize @Inject constructor(
    private val apiFactory: KavitaApiFactory,
    private val store: KavitaCredentialStore,
    private val dispatchers: AppDispatchers,
) {
    private val runner = KavitaStoredSessionRequestRunner(store)
    private val requests = Semaphore(MAX_REQUESTS)
    private val sizes = ConcurrentHashMap<SizeKey, Long>()

    suspend fun of(items: List<ReadableItem>): Long? = withContext(dispatchers.default) {
        runSuspendCatching { estimate(items) }.getOrNull()
    }

    private suspend fun estimate(items: List<ReadableItem>): Long? {
        val sample = sampleIssues(items)
        val session = sample.firstOrNull()?.let { store.activeSessionFor(it) } ?: return null
        // Chapter ids can repeat on another server. The backup address belongs to the same account.
        fun key(item: ReadableItem) = SizeKey(session.baseUrl, session.username, item.id)

        // Keep the replies that arrived before the deadline, even if a slow chapter held up the rest.
        withTimeoutOrNull(SIZE_TIMEOUT_MILLIS) {
            sample.filterNot { sizes.containsKey(key(it)) }.distinctBy { it.id }.map { item ->
                async { requests.withPermit { rememberSize(item, key(item)) } }
            }.awaitAll()
        }
        return scaledTotal(sample.mapNotNull { sizes[key(it)] }, sample.size, items.size)
    }

    private suspend fun rememberSize(item: ReadableItem, key: SizeKey) {
        val chapterId = item.remoteId?.takeIf(String::isNotBlank) ?: return
        val session = store.activeSessionFor(item)?.takeIf {
            it.baseUrl == key.server && it.username == key.username
        } ?: return
        val bytes = runSuspendCatching {
            runWithStoredSessionAddressFailover(store, session, apiFactory::create) { api, activeSession ->
                runner.run(api, activeSession) { accessToken, apiKey ->
                    api.chapterSize(accessToken, chapterId, apiKey)
                }
            }
        }.getOrNull()
        if (bytes != null && bytes > 0) sizes[key] = bytes
    }
}

private data class SizeKey(val server: String, val username: String, val itemId: String)

private fun scaledTotal(known: List<Long>, sampleSize: Int, issueCount: Int): Long? {
    if (known.isEmpty() || known.size * 2 < sampleSize) return null
    // Multiply before dividing so rounding the average doesn't skew a long series.
    val total = known.sumOf { it.toBigInteger() } * issueCount.toBigInteger() / known.size.toBigInteger()
    return total.takeIf { it <= Long.MAX_VALUE.toBigInteger() }?.toLong()
}

private fun sampleIssues(items: List<ReadableItem>): List<ReadableItem> {
    if (items.size <= FULL_SERIES_LIMIT) return items
    val step = items.lastIndex.toDouble() / (SAMPLE_SIZE - 1)
    return List(SAMPLE_SIZE) { index -> items[(index * step).roundToInt()] }
}

private const val MAX_REQUESTS = 4
private const val SIZE_TIMEOUT_MILLIS = 6_000L
private const val FULL_SERIES_LIMIT = 60
private const val SAMPLE_SIZE = 24
