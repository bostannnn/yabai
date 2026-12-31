package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.belongsToSeries
import com.example.unifiedreader.core.model.facetMetadata
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.seriesGroupKey

/** The book page's three rows of other books, each in its own order. */
internal data class LibraryBookPageRelated(
    val seriesName: String? = null,
    val seriesPosition: LibrarySeriesPosition? = null,
    val moreInSeries: List<ReadableItem> = emptyList(),
    val authorName: String? = null,
    val moreByAuthor: List<ReadableItem> = emptyList(),
    val similar: List<ReadableItem> = emptyList(),
    val issueIds: Set<String> = emptySet(),
    val kind: LibrarySeriesKind = LibrarySeriesKind.Issues,
) {
    fun partialDownloadLabel(available: Set<String>): String? {
        val count = issueIds.count(available::contains)
        return if (count in 1 until issueIds.size) "$count of ${issueIds.size} ${kind.countNoun(issueIds.size)} on device" else null
    }
}

// Build the member set alongside the related rows, off the UI thread.
// A filtered pool cannot establish how many issues are held in total.
internal fun seriesMemberIds(item: ReadableItem, pool: List<ReadableItem>): Set<String> {
    val key = item.remoteId?.takeIf { item.isSeriesContainer } ?: return emptySet()
    val members = pool.asSequence()
        .filter { it.sourceType == item.sourceType && it.belongsToSeries(key) }
        .map(ReadableItem::id)
        .toSet()
    return if (members.size == item.issueCount) members else emptySet()
}

internal fun ReadableItem.relatedSeriesMembers(candidates: List<ReadableItem>, name: String?): List<ReadableItem> {
    val key = seriesGroupKey()?.takeIf { sourceType.profile.seriesGrouping?.globalSeriesIds == true }
    if (key == null && name == null) return emptyList()
    return (candidates + this).filter { other ->
        if (key != null) other.belongsToSeries(key)
        else other.facetMetadata().series.any { it.equals(name, ignoreCase = true) }
    }.distinctBy(ReadableItem::id).sortedInCanonicalSeriesIssueOrder()
}
