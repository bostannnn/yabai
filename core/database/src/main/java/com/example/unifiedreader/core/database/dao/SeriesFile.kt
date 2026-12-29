package com.example.unifiedreader.core.database.dao

import com.example.unifiedreader.core.database.entity.storedSeries

/** Only identifiers and the descriptor, never every book's metadata or description. */
data class SeriesFile(val id: String, val libraryId: String, val remoteFileType: String?)

data class SeriesUpdate(val id: String, val remoteFileType: String)

internal fun List<SeriesFile>.linkedLibraries(changed: Set<String>): Set<String> {
    val bySeries = mutableMapOf<Long, MutableSet<String>>()
    for (row in this) {
        val series = row.remoteFileType.storedSeries()?.takeIf { it.grouped } ?: continue
        bySeries.getOrPut(series.id) { mutableSetOf() }.add(row.libraryId)
    }
    val shared = bySeries.values.filter { it.size > 1 }
    if (shared.isEmpty()) return changed
    val linked = changed.toMutableSet()
    do {
        val previous = linked.size
        for (members in shared) if (members.any(linked::contains)) linked.addAll(members)
    } while (linked.size > previous)
    return linked
}
