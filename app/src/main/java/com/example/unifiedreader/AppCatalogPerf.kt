package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ReadableItemLibraryEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import java.lang.ref.WeakReference
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong

/** Follow the specific lists published by Room, combine and sample. Don't retain a catalogue or
 * attribute an older, still-running pass to the latest tap. Room invalidations can be coalesced.
 */
internal class AppCatalogPerf private constructor(
    operations: String = "",
    private val taps: List<Long> = emptyList(),
    private val observed: Long = LibraryPerfLog.startNanos(),
) {
    private val prefix = if (operations.isEmpty()) "catalogue pass=${counter.incrementAndGet()}" else "status op=$operations"
    private val scans = AtomicInteger()

    fun line(fields: String) = LibraryPerfLog.write("$prefix $fields")

    fun sinceTap(field: String, end: Long): String =
        if (taps.isEmpty()) "" else " $field=" + taps.joinToString(",") { LibraryPerfLog.elapsed(it, end).toString() }

    fun scan(start: Long, rows: Int) =
        line("availabilityMs=${LibraryPerfLog.elapsed(start)} scan=${scans.incrementAndGet()} rows=$rows")

    fun refreshed(items: List<ReadableItem>, progress: Map<*, *>) {
        follow(items, progress)
        line("progressMs=${LibraryPerfLog.elapsed(observed)} rows=${items.size}")
    }

    fun publish(start: Long, state: AppUiState) {
        val end = LibraryPerfLog.startNanos()
        line("publishMs=${LibraryPerfLog.elapsed(start, end)} pile=${state.libraryShelvesState.pile.size}" + sinceTap("publishedAtMs", end))
    }

    fun follow(items: List<ReadableItem>, progress: Map<*, *>? = null) {
        synchronized(passes) {
            if (passes.size == MaxSamples) passes.removeFirst()
            passes.addLast(Sample(WeakReference(items), progress?.let { WeakReference(it) }, this))
        }
    }

    private class Sample(
        val items: WeakReference<List<ReadableItem>>,
        val progress: WeakReference<Map<*, *>>?,
        val pass: AppCatalogPerf,
    )

    companion object {
        private const val MaxSamples = 24
        private const val WindowNanos = 30_000_000_000L
        private val counter = AtomicLong()
        private val passes = ArrayDeque<Sample>()

        fun of(items: List<ReadableItem>, progress: Map<*, *>? = null): AppCatalogPerf? {
            if (!LibraryPerfLog.active) return null
            return synchronized(passes) {
                val sample = passes.lastOrNull {
                    it.items.get() === items && (progress == null || it.progress == null || it.progress.get() === progress)
                }?.pass
                sample?.takeIf { LibraryPerfLog.startNanos() - it.observed <= WindowNanos }
            }
        }

        fun pass(items: List<ReadableItem>, progress: Map<*, *>? = null): AppCatalogPerf? =
            if (LibraryPerfLog.active) of(items, progress) ?: AppCatalogPerf() else null

        fun status(items: List<ReadableItem>): AppCatalogPerf? {
            if (!LibraryPerfLog.active) return null
            val writes = LibraryStatusPerf.writesAt(LibraryPerfLog.startNanos()).associateBy { it.operation }
            return if (writes.isEmpty()) pass(items)
            else AppCatalogPerf(writes.keys.joinToString(","), writes.values.map { it.tapped })
        }

        fun progress(): AppCatalogPerf? {
            if (!LibraryPerfLog.active) return null
            return LibraryStatusPerf.context[LibraryStatusPerf]?.let { AppCatalogPerf(it.number.toString(), listOf(it.tapped)) }
        }

        // Ready is the subscription or the end of the last collector body. Room may be reading
        // concurrently. Only the overlap with our own work can be separated from delivery here.
        fun map(items: List<ReadableItemLibraryEntity>, ready: Long = LibraryPerfLog.startNanos()): List<ReadableItem> {
            val arrival = LibraryPerfLog.startNanos()
            val writes = if (LibraryPerfLog.active) LibraryStatusPerf.writesAt(arrival) else emptyList()
            val start = LibraryPerfLog.startNanos()
            val mapped = items.mapNotNull(ReadableItemLibraryEntity::toDomainOrNull)
            if (!LibraryPerfLog.active) return mapped
            val ms = LibraryPerfLog.elapsed(start)
            val latest = writes.associateBy { it.operation }
            val pass = AppCatalogPerf(latest.keys.joinToString(","), latest.values.map { it.tapped }, arrival)
            fun delays(from: (Long) -> Long) = latest.values.joinToString(",") { write ->
                val commit = write.committed
                if (commit == null || commit > arrival) "-1" else LibraryPerfLog.elapsed(from(commit), arrival).toString()
            }
            val interval = if (latest.isEmpty()) "" else " commitToCatalogMs=${delays { it }} flowWaitMs=${delays { maxOf(ready, it) }}"
            pass.line(
                "catalogue rows=${items.size} mapMs=$ms$interval collectorReadyAtMs=${LibraryPerfLog.nowMillis(ready)} " +
                    "entitiesAtMs=${LibraryPerfLog.nowMillis(arrival)}",
            )
            pass.follow(mapped)
            return mapped
        }
    }
}

internal inline fun <T> timedLibraryStep(record: (Double) -> Unit, work: () -> T): T {
    if (!LibraryPerfLog.active) return work()
    val start = LibraryPerfLog.startNanos()
    return work().also { record(LibraryPerfLog.elapsed(start)) }
}
