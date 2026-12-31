package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ReadableItemLibraryEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import java.lang.ref.WeakReference
import java.util.concurrent.atomic.AtomicInteger

/** Follow the specific lists published by Room, combine and sample. Don't retain a catalogue or
 * attribute an older, still-running pass to the latest tap. Room invalidations can be coalesced.
 */
internal class AppCatalogPerf private constructor(private val operations: String, private val observed: Long) {
    private val scans = AtomicInteger()

    fun line(fields: String) = LibraryPerfLog.write("status op=$operations $fields")

    fun scan(start: Long, rows: Int) =
        line("availabilityMs=${LibraryPerfLog.elapsed(start)} scan=${scans.incrementAndGet()} rows=$rows")

    fun publish(start: Long, state: AppUiState) =
        line("publishMs=${LibraryPerfLog.elapsed(start)} pile=${state.libraryShelvesState.pile.size}")

    fun follow(items: List<ReadableItem>) {
        synchronized(passes) {
            if (passes.size == MaxSamples) passes.removeFirst()
            passes.addLast(WeakReference(items) to this)
        }
    }

    companion object {
        private const val MaxSamples = 24
        private const val WindowNanos = 30_000_000_000L
        private val passes = ArrayDeque<Pair<WeakReference<List<ReadableItem>>, AppCatalogPerf>>()

        fun of(items: List<ReadableItem>): AppCatalogPerf? {
            if (!LibraryPerfLog.ENABLED) return null
            return synchronized(passes) {
                val sample = passes.lastOrNull { it.first.get() === items }?.second
                sample?.takeIf { LibraryPerfLog.startNanos() - it.observed <= WindowNanos }
            }
        }

        fun map(items: List<ReadableItemLibraryEntity>): List<ReadableItem> {
            val arrival = LibraryPerfLog.startNanos()
            val writes = if (LibraryPerfLog.ENABLED) LibraryStatusPerf.writesAt(arrival) else emptyList()
            val start = LibraryPerfLog.startNanos()
            val mapped = items.mapNotNull(ReadableItemLibraryEntity::toDomainOrNull)
            if (writes.isNotEmpty()) {
                val ms = LibraryPerfLog.elapsed(start)
                val latest = writes.associateBy { it.operation }
                val pass = AppCatalogPerf(latest.keys.joinToString(","), arrival)
                val lag = latest.values.joinToString(",") { write ->
                    val committed = write.committed
                    if (committed == null || committed > arrival) "-1" else LibraryPerfLog.elapsed(committed, arrival).toString()
                }
                pass.line("catalogue rows=${items.size} mapMs=$ms commitToCatalogMs=$lag")
                pass.follow(mapped)
            }
            return mapped
        }
    }
}
