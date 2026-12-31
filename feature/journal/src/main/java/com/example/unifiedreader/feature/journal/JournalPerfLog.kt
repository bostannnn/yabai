package com.example.unifiedreader.feature.journal

import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.onCompletion
import kotlinx.coroutines.flow.onStart

/** One line per completed pass. Never pass records, keys or source labels to the logger. */
internal object JournalPerfLog {
    const val ENABLED = true
    private const val Tag = "JournalPerf"
    private const val NanosPerMillis = 1_000_000.0
    private val observers = AtomicInteger()
    val screens = AtomicInteger()

    fun start(): Long = if (ENABLED) System.nanoTime() else 0L

    fun millis(nanos: Long): Double = nanos / NanosPerMillis

    fun elapsed(start: Long): Double = millis(System.nanoTime() - start)

    inline fun line(message: () -> String) {
        if (ENABLED) write(message())
    }

    fun write(message: String) {
        // android.util.Log is a stub in local unit tests.
        runCatching { android.util.Log.d(Tag, message) }
    }

    inline fun <T> measure(step: String, count: Int, block: () -> T): T {
        if (!ENABLED) return block()
        val start = start()
        return block().also { line { "$step count=$count ms=${elapsed(start)}" } }
    }

    inline fun <T> map(table: String, rows: Int, block: () -> T): T {
        if (!ENABLED) return block()
        val start = start()
        return block().also { line { "raw table=$table rows=$rows mapMs=${elapsed(start)} collectors=${observers.get()}" } }
    }

    fun <T> collectors(records: Flow<T>): Flow<T> = if (!ENABLED) records else records
        .onStart { observers.incrementAndGet() }
        .onCompletion { observers.decrementAndGet() }

    fun sorted(start: Long, events: Int, sessions: Int, entries: Int) = line {
        "raw events=$events sessions=$sessions entries=$entries sortMs=${elapsed(start)} collectors=${observers.get()}"
    }
}
