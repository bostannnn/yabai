package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.AllLibraryFilterPanels
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.applyLibraryFilters
import com.example.unifiedreader.core.model.availableLibraryFilterPanels
import com.example.unifiedreader.core.model.buildContextualLibraryFilterFacets
import com.example.unifiedreader.core.model.buildLibraryTagFilterFacets
import com.example.unifiedreader.core.model.withTagFacets
import com.example.unifiedreader.feature.library.LibraryFilterSheet
import com.example.unifiedreader.feature.library.readingStatus

/** A book that shows, with its place in the whole list. */
internal class ShownListBook(val key: String, val position: Int, val book: UserListBook)

/** What Filters and Hide finished leave of a list's books. The picks live on the list's page only. */
@Stable
internal class ListNarrowing(
    private val list: UserList,
    val books: List<UserListBook>,
    private val onDeviceItemIds: Set<String>,
    picks: MutableState<LibraryFilterState>,
    open: MutableState<Boolean>,
) {
    var filters by picks
    var isOpen by open
    val panels: List<LibraryFilterPanel> = listFilterPanels(books)
    private val items = books.mapNotNull(UserListBook::item)
    private val progressById = books.associate { book -> (book.item?.id ?: book.entry.itemId) to book.progress }
    private val statusOf = { item: ReadableItem -> progressById[item.id].readingStatus() }

    /** A collection's rows are series, which Filters doesn't narrow. */
    val isOffered: Boolean get() = list.kind != UserListKind.ServerCollection && items.isNotEmpty()

    private val fittingIds: Set<String>? by derivedStateOf {
        if (filters.isEmpty) {
            null
        } else {
            applyLibraryFilters(
                items = items,
                filters = filters,
                downloadedRemoteItemIds = onDeviceItemIds,
                readingStatusProvider = statusOf,
            ).mapTo(HashSet(), ReadableItem::id)
        }
    }

    val narrows: Boolean get() = fittingIds != null

    /** Keyed by the book, not its place, so a reorder or a narrowing moves the covers instead of cutting. */
    val shown: List<ShownListBook> by derivedStateOf {
        val fitting = fittingIds
        // A book listed twice counts its copies.
        val seen = HashMap<String, Int>()
        books.withIndex()
            .filter { (_, book) -> (!list.hideFinished || !book.isFinished) && (fitting == null || book.item?.id in fitting) }
            .map { (position, book) ->
                val itemId = book.entry.itemId
                val copy = (seen[itemId] ?: 0) + 1
                seen[itemId] = copy
                ShownListBook(if (copy == 1) "book:$itemId" else "book:$itemId:$copy", position, book)
            }
    }

    val selectableIds: Set<String> by derivedStateOf { shown.mapTo(LinkedHashSet()) { it.book.entry.itemId } }

    fun facets(tagKindOf: (String) -> LibraryTagKind): LibraryFilterFacets = buildContextualLibraryFilterFacets(
        items = items,
        filters = filters,
        downloadedRemoteItemIds = onDeviceItemIds,
        readingStatusProvider = statusOf,
    ).withTagFacets(
        buildLibraryTagFilterFacets(
            items = items,
            filters = filters,
            tagKindOf = tagKindOf,
            downloadedRemoteItemIds = onDeviceItemIds,
            readingStatusProvider = statusOf,
        ),
    )
}

@Composable
internal fun rememberListNarrowing(list: UserList, books: List<UserListBook>, onDeviceItemIds: Set<String>): ListNarrowing {
    val picks = remember(list.id) { mutableStateOf(LibraryFilterState()) }
    val open = remember { mutableStateOf(false) }
    return remember(list, books, onDeviceItemIds, picks) { ListNarrowing(list, books, onDeviceItemIds, picks, open) }
}

/** The library's Filters, over this list's books. */
@Composable
internal fun ListNarrowingSheet(
    narrowing: ListNarrowing,
    libraryTitlesById: Map<String, String>,
    tagKindOf: (String) -> LibraryTagKind,
) {
    LibraryFilterSheet(
        filterPanels = narrowing.panels,
        filterState = narrowing.filters,
        filterFacets = remember(narrowing, narrowing.filters) { narrowing.facets(tagKindOf) },
        libraryTitlesById = libraryTitlesById,
        shownCount = narrowing.shown.size,
        totalCount = narrowing.books.size,
        initialPanel = null,
        onFilterStateChanged = { narrowing.filters = it },
        onClearFilters = { narrowing.filters = LibraryFilterState() },
        onDismiss = { narrowing.isOpen = false },
    )
}

/**
 * The Filters panels for a list's books: the library's panels for each source they come from, in
 * the complete library filter-panel order.
 */
internal fun listFilterPanels(books: List<UserListBook>): List<LibraryFilterPanel> {
    val offered = books.mapNotNull { book -> book.item?.sourceType }.distinct().flatMap(::availableLibraryFilterPanels).toSet()
    return AllLibraryFilterPanels.filter { panel -> panel in offered }
}

