package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem

/** The grid alone changes order. The reader and the selection keep [visible] in reading order. */
fun librarySeriesGrid(
    visible: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    unreadFirst: Boolean,
    searching: Boolean,
): List<ReadableItem> = if (searching || !unreadFirst) visible else {
    unreadFirstIndices(visible, progressByItemId).map(visible::get)
}

/** Start at the current issue, wrap to fill any gaps, then walk back through the finished ones. */
private fun unreadFirstIndices(
    issues: List<ReadableItem>,
    progress: Map<String, ItemProgressSummary>,
): List<Int> {
    val next = librarySeriesNextIssue(issues, progress)?.item
    val start = if (next == null) 0 else issues.indexOfFirst { it.id == next.id }.coerceAtLeast(0)
    val (read, unread) = issues.indices.partition { progress[issues[it].id]?.isComplete == true }
    val split = unread.indexOfFirst { it >= start }.coerceAtLeast(0)
    return unread.drop(split) + unread.take(split) + read.asReversed()
}

/** [issues] is the complete series in canonical order. Only the covers on the pile need book details. */
fun librarySeriesPile(
    issues: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    isLoading: Boolean = false,
    pageCountByItemId: Map<String, Int> = emptyMap(),
    readingTimeLeftMillis: (ReadableItem, ItemProgressSummary) -> Long? = { _, _ -> null },
): LibraryPile {
    val read = issues.map { item ->
        val progress = progressByItemId[item.id]
        if (progress?.isComplete == true) 1f else progress?.fraction?.coerceIn(0f, 1f) ?: 0f
    }
    // A reread starts at the beginning even though the grid shows the last finished issue first.
    val order = if (read.isNotEmpty() && read.all { it == 1f }) {
        listOf(0) + issues.lastIndex.downTo(1)
    } else unreadFirstIndices(issues, progressByItemId)
    val total = read.sum()
    val books = order.take(LibraryPileMost).map { index ->
        val item = issues[index]
        val progress = progressByItemId[item.id]
        LibraryPileBook(
            entry = LibraryPileEntry(item, progress, progress?.lastReadAtEpochMillis ?: 0L, LibraryPileSeries(read, index, total)),
            pageCount = pageCountByItemId[item.id] ?: item.pageCount,
            timeLeftMillis = progress?.takeUnless { it.isComplete }?.let { readingTimeLeftMillis(item, it) },
        )
    }
    return LibraryPile(books, isLoading = isLoading, keepFront = false, description = librarySeriesKind(issues).plural)
}
