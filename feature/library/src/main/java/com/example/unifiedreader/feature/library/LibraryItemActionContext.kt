package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection

data class LibraryItemActionContext(
    val progressByItemId: Map<String, ItemProgressSummary> = emptyMap(),
    val locallyAvailableItemIds: Set<String> = emptySet(),
    val downloadableItemIds: Set<String> = emptySet(),
    val deletableDownloadedItemIds: Set<String> = emptySet(),
    val downloadingItemIds: Set<String> = emptySet(),
    // The source's server can't be reached, so only what is on the device opens (isOutOfReach).
    val sourceUnreachable: Boolean = false,
    val seriesReadingDirectionFor: (ReadableItem) -> ComicReadingDirection? = { null },
    val onSeriesDirectionSelected: (ReadableItem, ComicReadingDirection) -> Unit = { _, _ -> },
    val seriesReaderModeFor: (ReadableItem) -> ComicReaderMode? = { null },
    val onSeriesReaderModeSelected: (ReadableItem, ComicReaderMode) -> Unit = { _, _ -> },
    val onDownloadItem: (ReadableItem) -> Unit = {},
    val onDeleteDownloadedItem: (ReadableItem) -> Unit = {},
    val onSetReadStatus: (ReadableItem, Boolean) -> Unit = { _, _ -> },
    // The "•••" under a cover and the reading card's Details open the item's book page.
    val onOpenItemPage: (ReadableItem) -> Unit = {},
    // The book page's Add to list; null where lists aren't offered.
    val onAddToList: ((ReadableItem) -> Unit)? = null,
    // The lists the item is in, for the book page's In your lists, and opening one of them.
    val listsContaining: (ReadableItem) -> List<LibraryItemListMembership> = { emptyList() },
    val onOpenList: (listId: String) -> Unit = {},
    // The book page can link only to filters currently enabled on its source.
    val bookFilterPanels: List<LibraryFilterPanel>? = null,
    val onOpenDownloads: (() -> Unit)? = null,
    // The issues on the page of a comic series, where its cover in the library hasn't already said.
    val seriesStackResolver: LibrarySeriesStackResolver? = null,
    // A book page and its related titles can be the first place a jacket appears.
    val onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
)

/**
 * The library home's card when it follows a reading order: the order's next book, "Next in The
 * Long Eclipse · 7 of 14", the two after it ("Then ..."), Read and Open list.
 */
data class LibraryReadingOrderCard(
    val item: ReadableItem,
    val progress: ItemProgressSummary?,
    val overline: String,
    val readLabel: String,
    val thenLine: String?,
    val onRead: () -> Unit,
    val onOpenList: () -> Unit,
)

/** A list a book is in, as its book page names it: "The Long Eclipse", "Number 6 of 14 · Read next follows this list". */
data class LibraryItemListMembership(
    val listId: String,
    val name: String,
    val line: String,
)

fun LibraryItemActionContext.isDownloaded(
    item: ReadableItem,
): Boolean = item.id in locallyAvailableItemIds

/** The server is away and the book isn't on the device: its cover fades. A series still opens to its issues. */
fun LibraryItemActionContext.isOutOfReach(item: ReadableItem): Boolean =
    sourceUnreachable && item.sourceType != SourceType.LOCAL && item.issueCount == null && !isDownloaded(item)
