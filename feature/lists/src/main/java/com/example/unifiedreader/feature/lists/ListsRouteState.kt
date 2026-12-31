package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.bookCountLabel as modelBookCountLabel
import com.example.unifiedreader.feature.library.LibraryListSelection

/** Navigation, editing, search and selection shared by Lists and its bar. */
@Stable
class ListsRouteState(
    openListId: String? = null,
    searchQuery: String = "",
    filter: ListsFilter = ListsFilter.All,
) {
    var openListId: String? by mutableStateOf(openListId)
    var searchQuery: String by mutableStateOf(searchQuery)
    var filter: ListsFilter by mutableStateOf(filter)
    var isSearching by mutableStateOf(searchQuery.isNotEmpty())
        internal set
    val isSearchHeader: Boolean
        get() = isSearching && openListId == null && selection == null && !isEditing && !saving

    fun endSearch() {
        searchQuery = ""
        isSearching = false
        isSearchRequested = false
    }

    var isSearchRequested by mutableStateOf(false)
    val shouldFocusSearch: Boolean get() = isSearchRequested && openListId == null && flight.shown == null

    /** The drawer owns search. Let the open page land back in its folder before focusing the field. */
    fun requestSearch() {
        if (openListId != null) back()
        isSearchRequested = true
    }

    private var manual by mutableStateOf<UserListDraft?>(null)
    var editDraft: UserListDraft?
        get() = manual
        set(value) {
            if (value != manual) pendingSave = null
            manual = value
        }

    /** The smart list editor's draft, for a new smart list or one being changed. */
    private var smart by mutableStateOf<SmartListDraft?>(null)
    var smartDraft: SmartListDraft?
        get() = smart
        set(value) {
            if (value != smart) pendingSave = null
            smart = value
        }

    // A reply only belongs to the editor that started the write, even if the same list is reopened.
    class SaveRequest internal constructor()
    private var pendingSave by mutableStateOf<SaveRequest?>(null)
    val saving: Boolean get() = pendingSave != null

    fun beginSave(): SaveRequest? {
        if (saving || !(isEditing || isNewListOpen)) return null
        return SaveRequest().also { pendingSave = it }
    }

    fun finishSave(request: SaveRequest, succeeded: Boolean, createdId: String? = null) {
        if (pendingSave !== request) return
        pendingSave = null
        if (!succeeded) return
        if (createdId != null) {
            isNewListOpen = false
            openList(createdId)
        } else {
            editDraft = null
            smartDraft = null
        }
    }

    /** The drawer, and the open page, have something under the bar. */
    var scrolled: Boolean by mutableStateOf(false)
    var isPageScrolled: Boolean by mutableStateOf(false)

    /** The open list on its way out of its folder and back. */
    val flight = ListFlight()

    val pageHasRow: Boolean
        get() = flight.shown != null && flight.page.hasRow && !isEditing && !saving &&
            (openListId != null || flight.isUnderBar)

    val isBarRaised: Boolean
        get() = when {
            bookSelection != null -> true
            openListId == null -> scrolled
            else -> isPageScrolled && openListSnapshot?.entries?.isEmpty() == true
        }

    /** The sheet stops below the bar. Its ink stays light even when the small name takes over. */
    val isBarOnColour: Boolean
        get() = !isEditing && !saving && flight.shown?.entries?.isNotEmpty() == true && flight.isUnderBar

    /** The raised bar also covers what is behind the clock. While books are picked on a list's colour, the colour stays. */
    val isBarScrimmed: Boolean get() = isBarRaised && !(bookSelection != null && isBarOnColour)

    /** The clock and the battery stand higher than the buttons, so the colour reaches them later. */
    val isClockOnColour: Boolean
        get() = isBarOnColour && flight.isUnderClock && (pageHasRow || !isBarScrimmed) && !flight.page.isOverClock

    /** A list's sheet that covers the whole window has put its paper behind the clock. */
    val isClockOnPaper: Boolean get() = flight.page.isOverClock

    private var naming by mutableStateOf(false)
    var isNewListOpen: Boolean
        get() = naming
        set(value) {
            if (naming && !value) pendingSave = null
            naming = value
        }

    /** New › Import a reading order was picked; the route opens the file picker and clears it. */
    var isImportRequested: Boolean by mutableStateOf(false)

    /** The lists picked while selecting several; null while not selecting. */
    var selection: Set<String>? by mutableStateOf(null)

    /** The lists Select all picks: every list the current place shows. The screen keeps it current. */
    var selectableIds: List<String> by mutableStateOf(emptyList())

    /** What Lists shows is open. */
    var isWhatListsShowsOpen: Boolean by mutableStateOf(false)

    /** New › Smart list asks which library its books are from. */
    var isSmartSourcePickOpen: Boolean by mutableStateOf(false)

    /** The open list's Rename, or its Delete list confirmation, is showing. */
    var isRenameOpen: Boolean by mutableStateOf(false)
    var deleteListId: String? by mutableStateOf(null)

    /** The bar's ••• asked for the open list's Add books or Change filters; the route starts it and clears it. */
    var isAddBooksRequested: Boolean by mutableStateOf(false)
    var isChangeFiltersRequested: Boolean by mutableStateOf(false)

    /** The books picked on the open list's page while selecting; null while not selecting. */
    var bookSelection: Set<String>? by mutableStateOf(null)

    var selectableBookIds: Set<String> by mutableStateOf(emptySet())
        private set

    val canSelectAllBooks: Boolean get() = !bookSelection.orEmpty().containsAll(selectableBookIds)

    /** A filter can hide a picked book while the selection bar is still open. */
    fun updateSelectableBooks(listId: String, ids: Set<String>) {
        if (listId != openListId) return
        selectableBookIds = ids
        val picked = bookSelection ?: return
        if (!ids.containsAll(picked)) bookSelection = picked.intersect(ids)
    }

    /** The open list as the page last drew it, for the bar's menu and selection actions. */
    private var snapshot by mutableStateOf<UserList?>(null)
    var openListSnapshot: UserList?
        get() = snapshot
        set(value) {
            if (value?.canDelete != true || value.id != deleteListId) deleteListId = null
            snapshot = value
        }

    /** The library opened for a list (a new smart list, a smart list's filters, books to add), or null. */
    var libraryMode: ListLibraryMode? by mutableStateOf(null)

    /** Add books was left some other way than Done or Stop adding, with picks in it: the app asks what to do. */
    var unsavedPicks: UnsavedListPicks? by mutableStateOf(null)

    /** Where the lists are scrolled to, kept while a list's page is open so Back lands where you were. */
    val gridState: LazyGridState = LazyGridState()
    internal var drawerPlaces = ListsColumnPlaces()
        private set

    fun endDrawerVisit() = drawerPlaces.endVisit()

    val isEditing: Boolean
        get() = editDraft != null || smartDraft != null

    fun openList(listId: String) {
        deleteListId = null
        openListId = listId
        editDraft = null
        smartDraft = null
        selection = null
        bookSelection = null
        selectableBookIds = emptySet()
        isPageScrolled = false
    }

    /** Whether Back has somewhere to go inside Lists. */
    val canGoBack: Boolean
        get() = selection != null || bookSelection != null || isEditing || openListId != null || isSearching || filter != ListsFilter.All

    /** Close selection, editor, list or filter in order. Return false at the root. */
    fun back(): Boolean = when {
        selection != null -> {
            selection = null
            true
        }
        bookSelection != null -> {
            bookSelection = null
            true
        }
        smartDraft != null -> {
            smartDraft = null
            true
        }
        editDraft != null -> {
            editDraft = null
            true
        }
        openListId != null -> {
            deleteListId = null
            openListId = null
            isPageScrolled = false
            true
        }
        isSearching -> {
            endSearch()
            true
        }
        filter != ListsFilter.All -> {
            filter = ListsFilter.All
            true
        }
        else -> false
    }

    companion object {
        private const val RouteFields = 3
        val Saver = listSaver<ListsRouteState, String?>(
            save = { state -> listOf(state.openListId, state.searchQuery, state.filter.key) + state.drawerPlaces.save() },
            restore = { saved ->
                ListsRouteState(openListId = saved[0], searchQuery = saved[1].orEmpty(), filter = ListsFilter.fromKey(saved.getOrNull(2)))
                    .also { it.drawerPlaces = ListsColumnPlaces.restore(saved.drop(RouteFields)) }
            },
        )
    }
}

@Composable
fun rememberListsRouteState(): ListsRouteState = rememberSaveable(saver = ListsRouteState.Saver) { ListsRouteState() }

/**
 * The library opened on a list's behalf, in [sourceType]'s library: making a smart list from its
 * Filters, changing a smart list's Filters picks, or picking books to add to a list. The library's
 * own filters ([previousFilters]) come back when it ends.
 */
sealed interface ListLibraryMode {
    val sourceType: SourceType

    data class NewSmart(
        override val sourceType: SourceType,
        val previousFilters: LibraryFilterState,
    ) : ListLibraryMode

    data class ChangeFilters(
        val listId: String,
        val listName: String,
        override val sourceType: SourceType,
        val previousFilters: LibraryFilterState,
    ) : ListLibraryMode

    data class AddBooks(
        val listId: String,
        val listName: String,
        override val sourceType: SourceType,
        // The books already in the list: their covers start picked, and unpicking one takes it out on Done.
        val inList: Set<String> = emptySet(),
        // A list on this device takes books from every library; a server's list only from its own.
        val everySource: Boolean = false,
    ) : ListLibraryMode {
        val selection = LibraryListSelection(inList)

        override fun covers(source: SourceType): Boolean = everySource || source == sourceType
    }

    /** Whether the mode goes on while [source]'s library is open. */
    fun covers(source: SourceType): Boolean = source == sourceType
}

/** Picks left behind with the library: [list] as it was then, and the session that holds them. */
class UnsavedListPicks(val list: UserList, val mode: ListLibraryMode.AddBooks) {
    /** "2 books added, 1 removed". */
    val summary: String
        get() {
            val added = mode.selection.added.size
            val removed = mode.selection.removed.size
            return when {
                removed == 0 -> "${modelBookCountLabel(added)} added"
                added == 0 -> "${modelBookCountLabel(removed)} removed"
                else -> "${modelBookCountLabel(added)} added, $removed removed"
            }
        }
}
