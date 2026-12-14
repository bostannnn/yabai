package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.sortedInCanonicalSeriesIssueOrder

/**
 * [this] with each Kavita series in it opened out into its issues from [catalog], in issue
 * order: a list holds books and issues, not whole series. Each book once.
 */
internal fun List<ReadableItem>.withSeriesIssues(catalog: List<ReadableItem>): List<ReadableItem> {
    val seriesIds = filter { item -> item.isSeriesContainer() }.mapTo(HashSet(), ReadableItem::id)
    if (seriesIds.isEmpty()) return this
    val issuesBySeries = catalog
        .filter { item -> item.seriesContainerId() in seriesIds }
        .groupBy { item -> item.seriesContainerId() }
    return flatMap { item ->
        if (item.id in seriesIds) issuesBySeries[item.id].orEmpty().sortedInCanonicalSeriesIssueOrder() else listOf(item)
    }.distinctBy(ReadableItem::id)
}

private fun ReadableItem.seriesContainerId(): String? = seriesGroupKey()?.let { key -> seriesContainerId(sourceType, key) }

/** Apply only explicit edits. Expanding a series never re-adds or duplicates an existing issue. */
fun ListLibraryMode.AddBooks.finishSelection(
    saveChanges: Boolean,
    catalog: List<ReadableItem>,
    setInList: (List<ReadableItem>, Boolean) -> Unit,
) {
    if (!saveChanges) return
    val added = selection.added.withSeriesIssues(catalog).filterNot { it.id in inList }
    val removed = selection.removed
    if (added.isNotEmpty()) setInList(added, true)
    if (removed.isNotEmpty()) setInList(removed, false)
}
