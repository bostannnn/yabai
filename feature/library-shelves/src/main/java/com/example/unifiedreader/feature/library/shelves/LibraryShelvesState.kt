package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPileEntry

data class LibraryShelvesInput(
    val selectedSource: SourceType,
    val items: List<ReadableItem>,
    val progressByItemId: Map<String, ItemProgressSummary>,
)

data class ContinueReadingShelfItem(
    val item: ReadableItem,
    val progress: ItemProgressSummary,
)

data class NextInSeriesShelfItem(
    val item: ReadableItem,
    val currentItem: ReadableItem,
    val lastActivityAtEpochMillis: Long,
)

// An older activity can restore this enum from rememberSaveable.
enum class LibraryShelfBrowserKind {
    ContinueReading,
    NextInSeries,
    RecentlyFinished,
}

data class LibraryShelvesState(
    val continueReading: List<ContinueReadingShelfItem> = emptyList(),
    val nextInSeries: List<NextInSeriesShelfItem> = emptyList(),
    /** The books being read, one per series. */
    val pile: List<LibraryPileEntry> = emptyList(),
    val isLoading: Boolean = false,
) {
    val hasContent: Boolean
        get() = continueReading.isNotEmpty() || nextInSeries.isNotEmpty() || pile.isNotEmpty()

    /** The book page can open a book before the full catalog arrives. */
    fun allItems(): List<ReadableItem> = buildList {
        continueReading.forEach { entry -> add(entry.item) }
        nextInSeries.forEach { entry ->
            add(entry.item)
            add(entry.currentItem)
        }
        pile.forEach { add(it.item) }
    }.distinctBy(ReadableItem::id)

    fun asLoading(): LibraryShelvesState = if (isLoading) this else copy(isLoading = true)

    fun ready(): LibraryShelvesState = if (isLoading) copy(isLoading = false) else this

    companion object {
        fun placeholderLoading(): LibraryShelvesState = LibraryShelvesState(isLoading = true)
    }
}
