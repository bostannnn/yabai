package com.example.unifiedreader.core.database.dao

import com.example.unifiedreader.core.database.entity.storedSeries
import com.example.unifiedreader.core.model.SourceType

/** Only identifiers and the descriptor, never every book's metadata or description. */
data class SeriesFile(val id: String, val libraryId: String, val remoteFileType: String?)

data class SeriesUpdate(val id: String, val remoteFileType: String)

internal data class RegroupPlan(val updates: List<SeriesUpdate>, val libraries: Set<String>)

/** Connect the union of old and new memberships. Each file is decoded only once. */
internal fun List<SeriesFile>.regroupPlan(library: String, grouped: Boolean): RegroupPlan {
    val updates = mutableListOf<SeriesUpdate>()
    val links = LibraryLinks()
    for (row in this) {
        val series = row.remoteFileType.storedSeries(SourceType.BOOKORBIT) ?: continue
        val changing = row.libraryId == library && series.grouped != grouped
        if (changing) updates += SeriesUpdate(row.id, checkNotNull(row.remoteFileType).substringBeforeLast('|') + "|" + grouped)
        if (changing || series.grouped) links.add(series.id, row.libraryId)
    }
    return RegroupPlan(updates, links.connected(setOf(library)))
}

internal fun List<SeriesFile>.linkedLibraries(changed: Set<String>): Set<String> {
    val links = LibraryLinks()
    for (row in this) {
        val series = row.remoteFileType.storedSeries(SourceType.BOOKORBIT) ?: continue
        if (series.grouped) links.add(series.id, row.libraryId)
    }
    return links.connected(changed)
}

private class LibraryLinks {
    private val bySeries = mutableMapOf<Long, MutableSet<String>>()
    private val byLibrary = mutableMapOf<String, MutableSet<Long>>()

    fun add(series: Long, library: String) {
        bySeries.getOrPut(series) { mutableSetOf() }.add(library)
        byLibrary.getOrPut(library) { mutableSetOf() }.add(series)
    }

    fun connected(changed: Set<String>): Set<String> {
        val result = changed.toMutableSet()
        val pending = ArrayDeque(changed)
        while (pending.isNotEmpty()) {
            for (series in byLibrary[pending.removeFirst()].orEmpty()) {
                for (library in bySeries.remove(series).orEmpty()) {
                    if (result.add(library)) pending.addLast(library)
                }
            }
        }
        return result
    }
}
