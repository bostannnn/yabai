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
