package com.example.unifiedreader

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarSearchField
import com.example.unifiedreader.feature.library.LocalLibraryDockInset
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.lists.ListCover
import com.example.unifiedreader.feature.lists.ListFlightStage
import com.example.unifiedreader.feature.lists.ListFolderArt
import com.example.unifiedreader.feature.lists.ListPageRow
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.ListsChoices
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.ListsScreen
import com.example.unifiedreader.feature.lists.ListsScreenActions
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListBook
import com.example.unifiedreader.feature.lists.UserListUnderWay
import com.example.unifiedreader.feature.lists.readingOrderUnderWay
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.components.appGutter

@Composable
internal fun ListsDestination.Browse(
    openList: UserList?,
    catalogData: ListsCatalogData,
    catalog: ListsCatalog,
    choices: ListsChoices,
    stored: List<UserList>,
    cover: ListCover,
    tagKindOf: (String) -> LibraryTagKind,
    onOpenBookPage: ((ReadableItem) -> Unit)?,
    onOpenSeries: (ReadableItem) -> Unit,
    backClosesPage: Boolean,
    contentTopInset: Dp,
    modifier: Modifier = Modifier,
) {
    val itemsById = catalogData.itemsById
    val progress = uiState.progressByItemId
    fun openBook(list: UserList, book: UserListBook) {
        val item = book.item ?: return
        // A collection's comic series opens in the library; a book (a book series' first) opens as any list's does.
        if (item.isSeriesContainer()) {
            onOpenSeries(item)
        } else {
            openBookFromList(viewModel, listsViewModel, list, item)
        }
    }

    val edges = LocalLibraryEdges.current
    val bottomInset = edges.calculateBottomPadding() + LocalLibraryDockInset.current
    val underWay = remember(stored, itemsById, progress) { readingOrderUnderWay(stored, itemsById, progress) }
    val actions = remember(this, onOpenSeries, onOpenBookPage) {
        ListsScreenActions(
            onFilterChange = { filter -> state.filter = filter },
            onPlaceChoiceChange = listsViewModel::setPlaceChoice,
            onOpenList = { list -> state.openList(list.id) },
            onContinue = { under -> openBook(under.list, under.next) },
            onOpenBook = onOpenBookPage ?: {},
            onPin = { chosen, pin -> listsViewModel.setPinned(chosen.map(UserList::id), pin) },
            onHide = { chosen, hide -> listsViewModel.setHidden(chosen.map(UserList::id), hide) },
            onEdit = { list -> editList(list) },
            onSelectionChange = { selection -> state.selection = selection },
            onShowWhatListsShows = { state.isWhatListsShowsOpen = true },
        )
    }
    val art = rememberListFolderArt(viewModel)
    val focus = LocalFocusManager.current
    // The search that found the list leaves its keyboard behind.
    LaunchedEffect(openList?.id) { if (openList != null) focus.clearFocus() }
    ListFlightStage(
        flight = state.flight, open = openList, itemsById = itemsById, art = art,
        backEnabled = backClosesPage, onBack = { state.back() }, modifier = modifier,
        drawer = { Drawer(catalog, choices, underWay, itemsById, cover, art, actions, contentTopInset, bottomInset) },
        page = { list ->
            ListPageRoute(
                list = list, state = state, uiState = uiState, catalogData = catalogData,
                cover = cover, art = art, tagKindOf = tagKindOf,
                library = rememberListPageLibrary(uiState, viewModel, onOpenBookPage),
                row = ListPageRow(
                    menu = { ListPageMoreButton(list.id, state, catalog.preference(list), rowActions(), LoopIconStyle.Raised) },
                    selection = { ListBooksSelection(state, rowActions().onChangeBooks) },
                ),
                actions = ListPageActions(
                    onOpenBook = ::openBook, onEdit = this@Browse::editList, onAddBooks = this@Browse::addBooks,
                    onSetOrder = listsViewModel::setOrder, onSetHideFinished = listsViewModel::setHideFinished,
                    onSetKeepDownloaded = listsViewModel::setKeepNextDownloaded,
                ),
                insets = ListPageInsets(top = edges.calculateTopPadding() + contentTopInset, bottom = bottomInset),
            )
        },
    )
}

@Composable
private fun ListsDestination.rowActions() = listsBarActions(listsViewModel)

@Composable
private fun ListsDestination.Drawer(
    catalog: ListsCatalog,
    choices: ListsChoices,
    underWay: UserListUnderWay?,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    art: ListFolderArt,
    actions: ListsScreenActions,
    contentTopInset: Dp,
    bottomInset: Dp,
) {
    val edges = LocalLibraryEdges.current
    val sides = Modifier.padding(
        start = edges.calculateStartPadding(LocalLayoutDirection.current),
        end = edges.calculateEndPadding(LocalLayoutDirection.current),
        top = edges.calculateTopPadding() + contentTopInset,
    )
    Column(sides.fillMaxSize()) {
        if (state.selection == null) {
            val focusSearch = state.shouldFocusSearch
            LibraryBrowseTopBarSearchField(
                query = state.searchQuery,
                onQueryChanged = { query -> state.searchQuery = query },
                autoFocus = focusSearch,
                placeholder = "Search lists and books",
                queryContentDescription = "Search lists",
                modifier = Modifier.fillMaxWidth().padding(horizontal = appGutter()),
            )
            if (focusSearch) {
                // The keyboard may have been hidden while the field kept focus.
                val keyboard = LocalSoftwareKeyboardController.current
                LaunchedEffect(state) {
                    keyboard?.show()
                    state.isSearchRequested = false
                }
            }
        }
        ListsScreen(
            catalog = catalog,
            underWay = underWay.takeIf { state.searchQuery.isBlank() && state.filter == ListsFilter.All },
            itemsById = itemsById,
            searchQuery = state.searchQuery,
            filter = state.filter,
            choices = choices,
            selection = state.selection,
            cover = cover,
            actions = actions,
            contentTopInset = Dp.Hairline,
            onScrolledChanged = { scrolled -> state.scrolled = scrolled },
            modifier = Modifier.weight(1f),
            gridState = state.gridState,
            art = art,
            flight = state.flight,
            contentBottomInset = if (state.selection == null) bottomInset else Dp.Hairline,
        )
        state.selection?.let { selection ->
            Row(
                Modifier.fillMaxWidth().padding(horizontal = appGutter(), vertical = AppLayout.headingGap)
                    .padding(bottom = bottomInset),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
            ) {
                ListsSelectionBar(state, selection, listsViewModel)
            }
        }
    }
}

/** Multi-list actions stay below the picker so the selection count has room in the header. */
@Composable
private fun RowScope.ListsSelectionBar(
    state: ListsRouteState,
    selection: Set<String>,
    listsViewModel: AppListsViewModel,
) {
    val toasts = LocalAppToastState.current
    val ids = selection.toList()
    AppTonalButton(
        onClick = {
            // Only the ones not pinned yet, so Undo leaves the others pinned.
            val preferences = listsViewModel.preferences.value
            val pinning = ids.filter { id -> preferences[id]?.isPinned != true }
            state.selection = null
            listsViewModel.setPinned(pinning, pinned = true)
            toasts?.show(
                AppToastMessage(
                    text = if (pinning.size == 1) "1 list pinned" else "${pinning.size} lists pinned",
                    actionLabel = "Undo",
                    onAction = { listsViewModel.setPinned(pinning, pinned = false) },
                ),
            )
        },
        modifier = Modifier.weight(1f),
        enabled = ids.isNotEmpty(),
    ) {
        Text(text = "Pin", fontWeight = FontWeight.SemiBold)
    }
    AppTonalButton(
        onClick = {
            state.selection = null
            listsViewModel.setHidden(ids, hidden = true)
            toasts?.show(
                AppToastMessage(
                    text = if (ids.size == 1) "1 list hidden" else "${ids.size} lists hidden",
                    actionLabel = "Undo",
                    onAction = { listsViewModel.setHidden(ids, hidden = false) },
                ),
            )
        },
        modifier = Modifier.weight(1f),
        enabled = ids.isNotEmpty(),
    ) {
        Text(text = "Hide", fontWeight = FontWeight.SemiBold)
    }
}
