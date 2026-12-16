package com.example.unifiedreader.core.network

import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext

/** Scoped to one streaming call. Parallel downloads and reader fetches do not share callbacks. */
class BodyProgress(val report: (Long, Long?) -> Unit) : AbstractCoroutineContextElement(Key) {
    companion object Key : CoroutineContext.Key<BodyProgress>
}

private const val REPORT_INTERVAL_NS = 200_000_000L

internal class StreamCounter(private val progress: BodyProgress, private val total: Long?) {
    private var received = 0L
    private var lastReport: Long? = null

    fun advance(bytes: Int) {
        received += bytes
        val now = System.nanoTime()
        val previous = lastReport
        if (previous == null || now - previous >= REPORT_INTERVAL_NS || received == total) {
            progress.report(received, total)
            lastReport = now
        }
    }
}
