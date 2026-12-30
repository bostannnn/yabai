package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.libraryPrimaryText

/** Use actual reading across devices when available. Reviews and sync times say nothing about reading. */
internal fun List<LibraryPileEntry>.inPileOrder(lastRead: Map<String, Long>): List<LibraryPileEntry> {
    if (isEmpty()) return this
    val entries = if (lastRead.isEmpty()) this else map { entry ->
        val at = entry.series?.latestRead(lastRead) ?: lastRead[entry.item.id] ?: 0L
        if (at <= 0L || at == entry.lastReadAtEpochMillis) entry else entry.copy(lastReadAtEpochMillis = at)
    }
    return entries.sortedWith(libraryPileOrder).distinctBy { it.item.id }
}

private fun LibraryPileSeries.latestRead(lastRead: Map<String, Long>): Long? = itemIds.indices.maxOfOrNull { index ->
    lastRead[itemIds[index]]?.takeIf { it > 0L } ?: savedAtEpochMillis.getOrNull(index) ?: 0L
}

val libraryPileOrder = compareByDescending<LibraryPileEntry> { it.lastReadAtEpochMillis }
    .thenBy(String.CASE_INSENSITIVE_ORDER) { it.item.libraryPrimaryText() }
    .thenBy { it.item.id }
