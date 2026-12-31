package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem

/** Check the actual issue offered, even when its series has members in several libraries. */
internal fun LibraryView.Library?.includes(item: ReadableItem): Boolean = this == null || item.libraryId == id

internal fun LibraryPileEntry.inScope(scope: LibraryView.Library?): LibraryPileEntry? =
    if (scope == null || scope.includes(item)) {
        this
    } else {
        series?.readingByLibrary?.get(scope.id)?.let { (front, summary) -> withFront(front, summary) }
    }

internal fun LibraryPileEntry.withFront(front: ReadableItem, summary: ItemProgressSummary?): LibraryPileEntry {
    if (item.id == front.id) return this
    val issues = requireNotNull(series)
    return copy(item = front, progress = summary, series = issues.copy(index = issues.itemIds.indexOf(front.id)))
}
