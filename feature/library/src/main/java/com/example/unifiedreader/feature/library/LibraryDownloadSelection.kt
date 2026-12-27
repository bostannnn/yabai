package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

/** Local imports also support list membership and reading status, without a download action. */
fun ReadableItem.canSelectInLibrary(source: SourceType, downloadable: Set<String>, downloading: Set<String>): Boolean =
    if (source == SourceType.LOCAL) isLocalImport else id in downloadable && id !in downloading

/** Outside selection the options menu only needs to know whether one book can start it. */
class LibrarySelectionRoots(val items: List<ReadableItem>, val canStart: Boolean)

fun librarySelectionRoots(
    items: List<ReadableItem>,
    source: SourceType,
    availability: RemoteDownloadActionAvailability,
    selecting: Boolean,
    selectAnyItem: Boolean,
): LibrarySelectionRoots {
    fun eligible(item: ReadableItem) =
        item.canSelectInLibrary(source, availability.downloadableItemIds, availability.activeDownloadingItemIds)

    return when {
        !selecting -> {
            val possible = source == SourceType.LOCAL || availability.downloadableItemIds.isNotEmpty()
            LibrarySelectionRoots(emptyList(), possible && items.any(::eligible))
        }
        selectAnyItem -> LibrarySelectionRoots(items, items.isNotEmpty())
        else -> items.filter(::eligible).let { LibrarySelectionRoots(it, it.isNotEmpty()) }
    }
}

// A paged grid renders only its loaded window (about 180 roots), while a pick stays a pick after its
// page is dropped (a rail jump, a deep scroll). An in-memory grid renders the whole view, so there a
// pick it no longer renders is gone.

/** The picks kept when the grid's selectable roots change: a rendered root that isn't selectable drops out. */
internal fun sanitizeLibraryDownloadSelection(
    selectedIds: List<String>,
    renderedIds: Set<String>,
    selectableIds: Set<String>,
    isPaged: Boolean,
): List<String> = selectedIds.filter { itemId ->
    itemId in selectableIds || (isPaged && itemId !in renderedIds)
}

/** The picks in grid order: rendered roots first, then, for a paged grid, the picks outside the window. */
internal fun orderLibraryDownloadSelection(
    selectedIds: Set<String>,
    renderedIds: List<String>,
    isPaged: Boolean,
): List<String> {
    val rendered = renderedIds.filter { itemId -> itemId in selectedIds }
    if (!isPaged) return rendered
    val renderedIdSet = renderedIds.toSet()
    return rendered + selectedIds.filter { itemId -> itemId !in renderedIdSet }
}

/**
 * The roots "Select all" and "Download selected" work over. The screen reports its rendered selectable
 * roots, which for a paged grid is only the loaded window; [viewDownloadableItems] (the recompute's
 * visible items, same membership as the paged view once it has landed) fills in the rest. Before the
 * screen reports, only [viewDownloadableItems] is known.
 */
fun libraryDownloadSelectableItems(
    screenSelectableItems: List<ReadableItem>?,
    viewDownloadableItems: List<ReadableItem>,
    isPaged: Boolean,
): List<ReadableItem> = when {
    screenSelectableItems == null -> viewDownloadableItems
    isPaged -> (screenSelectableItems + viewDownloadableItems).distinctBy(ReadableItem::id)
    else -> screenSelectableItems
}
