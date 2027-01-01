package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

data class LibraryOrderedItemScope(
    val key: String,
    val itemIds: List<String>,
) {
    internal val isColdStart: Boolean get() = key.startsWith(COLD_START_PREFIX)

    companion object {
        private const val COLD_START_PREFIX = "coldstart:"

        fun coldStart(source: SourceType, itemIds: List<String>) =
            LibraryOrderedItemScope(COLD_START_PREFIX + source.name, itemIds)
    }
}

class LibraryOrderedItemContinuationResolver @javax.inject.Inject constructor() {
    fun nextUnreadAfter(
        currentItem: ReadableItem,
        orderedItems: List<ReadableItem>,
        progressByItemId: Map<String, ItemProgressSummary>,
    ): ReadableItem? {
        val currentIndex = orderedItems.indexOfFirst { item -> item.id == currentItem.id }
        if (currentIndex < 0) return null
        return orderedItems
            .asSequence()
            .drop(currentIndex + 1)
            .firstOrNull { item -> progressByItemId[item.id]?.isComplete != true }
    }
}
