package com.example.unifiedreader.feature.library

import androidx.annotation.VisibleForTesting

/**
 * Opt-in, near-zero-overhead timing for the library recompute so back-nav / progress-update cost can
 * be measured on device without a profiler:
 *
 *   adb logcat -s LibraryPerf
 *
 * It reports whether each `compute` was a cache HIT (cheap) or MISS, and for a MISS breaks the work
 * down by pass (source index, facets, download availability, visible-items sort, shelves) so we can
 * see exactly where the time goes instead of guessing. Flip [ENABLED] to false to strip all logging.
 *
 * Uses monotonic `System.nanoTime` and tolerates `android.util.Log` being unavailable (plain JVM unit
 * tests), so it never affects test behaviour.
 */
object LibraryPerfLog {
    const val ENABLED = true
    @set:VisibleForTesting
    var recording = true
    val active: Boolean get() = ENABLED && recording
    private const val TAG = "LibraryPerf"
    private const val NanosPerMillis = 1_000_000.0

    inline fun <T> section(label: String, block: () -> T): T {
        if (!active) return block()
        val startNanos = System.nanoTime()
        val result = block()
        logSince(label, startNanos)
        return result
    }

    fun startNanos(): Long = if (active) System.nanoTime() else 0L

    fun elapsed(start: Long, end: Long = System.nanoTime()): Double = (end - start) / NanosPerMillis

    fun nowMillis(nanos: Long = System.nanoTime()): Double = nanos / NanosPerMillis

    inline fun status(operation: Long, fields: () -> String) {
        if (active) write("status op=$operation ${fields()}")
    }

    fun write(message: String) {
        if (!active) return
        runCatching { android.util.Log.d(TAG, message) }
    }

    fun logSince(label: String, startNanos: Long) {
        if (!active) return
        val ms = elapsed(startNanos)
        runCatching { android.util.Log.d(TAG, "%s: %.2f ms".format(label, ms)) }
    }
}
