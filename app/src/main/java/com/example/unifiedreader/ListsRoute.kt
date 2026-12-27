package com.example.unifiedreader

import androidx.activity.compose.BackHandler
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
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceListKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarSearchField
import com.example.unifiedreader.feature.library.LocalLibraryDockInset
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.library.VisibleResolvedLibraryCover
import com.example.unifiedreader.feature.lists.ListCover
import com.example.unifiedreader.feature.lists.ListEditorFrame
import com.example.unifiedreader.feature.lists.ListFlightStage
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.ListsRecency
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.ListsScreen
import com.example.unifiedreader.feature.lists.ListsScreenActions
import com.example.unifiedreader.feature.lists.NewListDialog
import com.example.unifiedreader.feature.lists.NewListServer
import com.example.unifiedreader.feature.lists.SmartListDraft
import com.example.unifiedreader.feature.lists.SmartListEditor
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListBook
import com.example.unifiedreader.feature.lists.UserListEditor
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.WhatListsShowsSheet
import com.example.unifiedreader.feature.lists.books
import com.example.unifiedreader.feature.lists.orderedForScreen
import com.example.unifiedreader.feature.lists.readingOrderUnderWay
import com.example.unifiedreader.feature.lists.sortedEntries
import com.example.unifiedreader.feature.lists.toDraft
import com.example.unifiedreader.feature.lists.toSmartDraft
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.components.appGutter
import kotlinx.coroutines.delay

/**
 * The Lists destination: every list, one list, or one list being edited, as [state] says. A book
 * opened from a list in Your order carries the list along, so Read next follows it. Grimmory's
 * shelves show while Grimmory is connected, and are read again from the server when Lists opens
 * (the store keeps that to once every few minutes).
 */
@Composable
internal fun ListsRoute(
    state: ListsRouteState,
    uiState: AppUiState,
    viewModel: AppViewModel,
    listsViewModel: AppListsViewModel,
    contentTopInset: Dp,
    modifier: Modifier = Modifier,
    // A Kavita collection's series opens in its library.
    onOpenSeries: (ReadableItem) -> Unit = {},
    // Where you sorted each tag, for the smart list editor's Tag rule.
    tagKindOf: (String) -> LibraryTagKind = { LibraryTagKind.THEME },
    // A book that a search on Lists found opens its page in its library.
    onOpenBookPage: (ReadableItem) -> Unit = {},
) {
    val stored by listsViewModel.lists.collectAsStateWithLifecycle()
    val storedShelves by listsViewModel.shelves.collectAsStateWithLifecycle()
    val preferences by listsViewModel.preferences.collectAsStateWithLifecycle()
    val choices by listsViewModel.choices.collectAsStateWithLifecycle()
    // The books by id (with the series Kavita's collections hold, which the catalog lists only as issues),
    // smart lists, Stalled, Finished and the servers' lists, worked out off the main thread; opening Lists shows
    // the last ones at once.
    val catalogData = rememberListsCatalogData(listsViewModel, uiState, computeNowWhenMissing = true).value
        ?: error("Lists' catalog data is worked out at once when none is kept")
    val itemsById = catalogData.itemsById
    SideEffect { listsViewModel.catalog = itemsById }
    val progress = uiState.progressByItemId
    val onDevice = uiState.locallyAvailableRemoteItemIds
    // A list you open keeps its place in the drawer until you leave Lists, so Back finds its folder where it was.
    var recency by remember { mutableStateOf(ListsRecency()) }
    val lists = remember(catalogData, recency) {
        orderedForScreen(catalogData.stored, catalogData.stalled, catalogData.finished.list, recency)
    }
    val connected = connectedListServers(uiState)
    val shelves = catalogData.shelves
    LaunchedEffect(connected) { if (connected.isNotEmpty()) listsViewModel.refreshShelves() }
    val onShelfFailure = rememberShelfFailureToast()
    val cover = rememberListCover(viewModel)
    val openList = state.openListId?.let { id ->
        lists.firstOrNull { list -> list.id == id } ?: shelves.firstOrNull { shelf -> shelf.id == id }
    }
    // A list deleted (or never loaded) closes. Wait for the first load, and a moment more, since a
    // list just made is opened before the database hands it back.
    val loaded = stored.isNotEmpty() && storedShelves != null
    LaunchedEffect(state.openListId, openList == null, loaded) {
        if (state.openListId != null && openList == null && loaded) {
            delay(500)
            state.back()
        }
    }
    // The page's own Back moves with the finger ([ListFlightStage]).
    val backClosesPage = openList != null && !state.isEditing && !state.saving && state.bookSelection == null
    BackHandler(enabled = state.canGoBack && !backClosesPage) { state.back() }
    // A server's list reads its books again as its page opens, and every list's page opening puts it first in Recent.
    LaunchedEffect(openList?.id) {
        openList?.takeIf { it.server != null }?.let(listsViewModel::refreshList)
        openList?.let { list ->
            recency = recency.holding(list, preferences[list.id])
            listsViewModel.markPageOpened(list.id)
        }
    }
    val catalog = remember(lists, shelves, preferences, choices.showing, progress, uiState.sourceOrder, recency) {
        ListsCatalog(
            own = lists, server = shelves, preferences = preferences, showing = choices.showing,
            progressByItemId = progress, sourceOrder = uiState.sourceOrder,
        ).holding(recency)
    }
    // Select all picks what the current place shows.
    SideEffect { state.selectableIds = catalog.visibleOf(state.filter).map(UserList::id) }

    fun openBook(list: UserList, book: UserListBook) {
        val item = book.item ?: return
        // A collection's comic series opens in the library; a book (a book series' first) opens as any list's does.
        if (item.sourceType == SourceType.KAVITA && item.isSeriesContainer()) {
            onOpenSeries(item)
        } else {
            openBookFromList(viewModel, listsViewModel, list, item)
        }
    }

    // Change a list: a smart list saved from Filters opens them in its library; an older smart list
    // or a magic shelf its rules; a collection its editor.
    fun editList(list: UserList) {
        val picks = list.smart?.filter
        when {
            list.changesInFilters && picks != null -> startListLibraryMode(
                mode = ListLibraryMode.ChangeFilters(
                    listId = list.id,
                    listName = list.name,
                    sourceType = picks.sourceType,
                    previousFilters = uiState.ownLibraryFilters(picks.sourceType),
                ),
                filters = picks.filters,
                state = state,
                viewModel = viewModel,
            )
            list.smart != null -> {
                state.openList(list.id)
                state.smartDraft = list.toSmartDraft()
            }
            else -> {
                state.openList(list.id)
                state.editDraft = list.toDraft()
            }
        }
    }

    fun addBooks(list: UserList) {
        startListLibraryMode(
            mode = ListLibraryMode.AddBooks(
                listId = list.id,
                listName = list.name,
                sourceType = addBooksSource(list, uiState),
                inList = list.entries.mapTo(LinkedHashSet()) { entry -> entry.itemId },
                everySource = list.server == null,
            ),
            filters = null,
            state = state,
            viewModel = viewModel,
        )
    }

    SideEffect { state.openListSnapshot = openList }
    LaunchedEffect(state.isAddBooksRequested, state.isChangeFiltersRequested, openList?.id) {
        val list = openList ?: return@LaunchedEffect
        if (state.isAddBooksRequested) {
            state.isAddBooksRequested = false
            addBooks(list)
        }
        if (state.isChangeFiltersRequested) {
            state.isChangeFiltersRequested = false
            editList(list)
        }
    }

    val edges = LocalLibraryEdges.current
    val bottomInset = edges.calculateBottomPadding() + LocalLibraryDockInset.current
    val below = modifier.padding(edges)
    val draft = state.editDraft
    val smartDraft = state.smartDraft
    when {
        state.saving -> AppSettingsRow(
            title = "Saving changes…",
            supporting = smartDraft?.name ?: draft?.name,
            modifier = below.padding(top = contentTopInset + AppLayout.contentTop),
        )
        smartDraft != null -> ListEditorFrame(
            saveLabel = if (smartDraft.onServer == null) "Save list" else "Save shelf",
            canSave = smartDraft.canSave,
            onSave = { listsViewModel.saveListEditor(state, onShelfFailure) },
            modifier = below,
        ) {
            SmartListEditor(
                draft = smartDraft,
                onDraftChange = { state.smartDraft = it },
                items = uiState.items,
                progressByItemId = progress,
                onDevice = onDevice,
                servers = magicShelfServers(connected, listsViewModel, uiState.sourceOrder),
                canDelete = !smartDraft.isNew,
                onDelete = {
                    val list = openList
                    state.smartDraft = null
                    if (list != null) {
                        listsViewModel.deleteList(list, onFailure = onShelfFailure)
                        state.back()
                    }
                },
                cover = cover,
                contentTopInset = contentTopInset,
                modifier = Modifier.fillMaxSize(),
                shelfNames = remember(storedShelves, connected) {
                    storedShelves.orEmpty()
                        .filter { shelf ->
                            SourceCapability.SERVER_SHELVES in shelf.sourceType.profile.capabilities &&
                                shelf.kind == UserListKind.ServerShelf && shelf.sourceType in connected
                        }
                        .map { shelf -> shelf.remote.name }
                },
                tagKindOf = tagKindOf,
            )
        }
        openList != null && draft != null && draft.listId == openList.id -> ListEditorFrame(
            saveLabel = "Done",
            canSave = draft.name.isNotBlank(),
            onSave = { listsViewModel.saveListEditor(state, onShelfFailure) },
            modifier = below,
        ) {
            UserListEditor(
                draft = draft,
                onDraftChange = { state.editDraft = it },
                entriesById = remember(openList) { openList.entries.associateBy { entry -> entry.itemId } },
                itemsById = itemsById,
                canDelete = openList.kind == UserListKind.User || openList.kind == UserListKind.Smart || openList.server != null,
                cover = cover,
                onDelete = {
                    listsViewModel.deleteList(openList, onFailure = onShelfFailure)
                    state.editDraft = null
                    state.back()
                },
                contentTopInset = contentTopInset,
                modifier = Modifier.fillMaxSize(),
                orders = openList.orders,
                serverName = openList.server?.sourceType?.displayName(),
                canReorder = openList.kind != UserListKind.ServerShelf && openList.kind != UserListKind.ServerCollection,
                showsBooks = openList.kind != UserListKind.Smart,
            )
        }
        else -> {
            val underWay = remember(stored, itemsById, progress) { readingOrderUnderWay(stored, itemsById, progress) }
            val actions = remember(state, listsViewModel, onOpenBookPage) {
                ListsScreenActions(
                    onFilterChange = { filter -> state.filter = filter },
                    onPlaceChoiceChange = listsViewModel::setPlaceChoice,
                    onOpenList = { list -> state.openList(list.id) },
                    onContinue = { under -> openBook(under.list, under.next) },
                    onOpenBook = onOpenBookPage,
                    onPin = { chosen, pin -> listsViewModel.setPinned(chosen.map(UserList::id), pin) },
                    onHide = { chosen, hide -> listsViewModel.setHidden(chosen.map(UserList::id), hide) },
                    onEdit = { list -> editList(list) },
                    onSelectionChange = { selection -> state.selection = selection },
                    onShowWhatListsShows = { state.isWhatListsShowsOpen = true },
                )
            }
            val art = rememberListFolderArt(viewModel)
            ListFlightStage(
                flight = state.flight, open = openList, itemsById = itemsById, art = art,
                backEnabled = backClosesPage, onBack = { state.back() }, modifier = modifier,
                drawer = {
                    val sides = Modifier.padding(
                        start = edges.calculateStartPadding(LocalLayoutDirection.current),
                        end = edges.calculateEndPadding(LocalLayoutDirection.current),
                        top = edges.calculateTopPadding() + contentTopInset,
                    )
                    Column(sides.fillMaxSize()) {
                        if (state.selection == null) {
                            LibraryBrowseTopBarSearchField(
                                query = state.searchQuery,
                                onQueryChanged = { query -> state.searchQuery = query },
                                placeholder = "Search lists and books",
                                queryContentDescription = "Search lists",
                                modifier = Modifier.fillMaxWidth().padding(horizontal = appGutter()),
                            )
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
                },
                page = { list ->
                    ListPageRoute(
                        list = list, state = state, uiState = uiState, catalogData = catalogData,
                        cover = cover, art = art, tagKindOf = tagKindOf,
                        actions = ListPageActions(
                            onOpenBook = ::openBook, onEdit = ::editList, onAddBooks = ::addBooks,
                            onSetOrder = listsViewModel::setOrder, onSetHideFinished = listsViewModel::setHideFinished,
                            onSetKeepDownloaded = listsViewModel::setKeepNextDownloaded,
                        ),
                        insets = ListPageInsets(top = edges.calculateTopPadding() + contentTopInset, bottom = bottomInset),
                    )
                },
            )
        }
    }
    if (state.isWhatListsShowsOpen) {
        WhatListsShowsSheet(
            catalog = catalog,
            onShowingChange = listsViewModel::setShowing,
            onShowAgain = { list -> listsViewModel.setHidden(listOf(list.id), hidden = false) },
            onDismiss = { state.isWhatListsShowsOpen = false },
        )
    }
    val importCbl = rememberCblImport(listsViewModel, uiState) { listId -> state.openList(listId) }
    LaunchedEffect(state.isImportRequested) {
        if (state.isImportRequested) {
            state.isImportRequested = false
            importCbl()
        }
    }
    if (state.isSmartSourcePickOpen) {
        SmartListSourceDialog(
            sources = smartListSources(uiState),
            onPick = { source ->
                state.isSmartSourcePickOpen = false
                startListLibraryMode(
                    mode = ListLibraryMode.NewSmart(source, previousFilters = uiState.ownLibraryFilters(source)),
                    filters = LibraryFilterState(),
                    state = state,
                    viewModel = viewModel,
                )
            },
            onBuildRules = {
                state.isSmartSourcePickOpen = false
                state.smartDraft = SmartListDraft()
            },
            onDismiss = { state.isSmartSourcePickOpen = false },
        )
    }
    if (state.isRenameOpen && openList != null) {
        RenameListDialog(
            list = openList,
            onSave = { name, description ->
                state.isRenameOpen = false
                renameList(openList, name, description, listsViewModel, onShelfFailure)
            },
            onDismiss = { state.isRenameOpen = false },
        )
    }
    if (state.isDeleteOpen && openList != null) {
        DeleteListDialog(
            list = openList,
            onDelete = {
                state.isDeleteOpen = false
                listsViewModel.deleteList(openList, onFailure = onShelfFailure)
                state.back()
            },
            onDismiss = { state.isDeleteOpen = false },
        )
    }
    if (state.isNewListOpen) {
        NewListDialog(
            onCreate = { name, server ->
                listsViewModel.createNamedList(state, name, server, onShelfFailure)
            },
            onDismiss = { state.isNewListOpen = false },
            servers = newListServers(connected, uiState.sourceOrder),
            creating = state.saving,
        )
    }
}

/** The library's cover, with its cache, for list tiles and rows. */
@Composable
internal fun rememberListCover(viewModel: AppViewModel): ListCover = remember(viewModel) {
    { item, modifier ->
        VisibleResolvedLibraryCover(
            item = item,
            coverImageUrlProvider = viewModel::coverImageUrlFor,
            onCoverVisible = viewModel::ensureCoverCached,
            modifier = modifier,
        )
    }
}

/**
 * Opens [item] from [list]: the list becomes the one under way, and a reading order goes along
 * with the book, so Read next follows it.
 */
internal fun openBookFromList(
    viewModel: AppViewModel,
    listsViewModel: AppListsViewModel,
    list: UserList,
    item: ReadableItem,
) {
    if (list.kind == UserListKind.User || list.kind == UserListKind.WantToRead || list.kind == UserListKind.Smart) listsViewModel.markOpened(list.id)
    viewModel.onListItemSelected(
        item = item,
        listContext = if (list.isReadingOrder) {
            AppReaderListContext(
                listId = list.id,
                title = list.name,
                itemIds = list.sortedEntries().map { entry -> entry.itemId },
            )
        } else {
            null
        },
    )
}

/** The servers whose lists show: Kavita's reading lists and Grimmory's shelves, while each is connected. */
internal fun connectedListServers(uiState: AppUiState): Set<SourceType> = buildSet {
    SourceType.entries.inRailOrder(uiState.sourceOrder).forEach { source ->
        val capabilities = source.profile.capabilities
        if ((SourceCapability.READING_LISTS in capabilities || SourceCapability.SERVER_SHELVES in capabilities) &&
            uiState.connection(source).hasStoredSession
        ) {
            add(source)
        }
    }
}

/** Where New list can keep a list besides this device: a Kavita reading list, a Grimmory shelf. */
internal fun newListServers(
    sources: Set<SourceType>,
    sourceOrder: List<SourceType> = SourceType.entries.toList(),
): List<NewListServer> =
    sources.inRailOrder(sourceOrder).mapNotNull { source ->
        when (source.profile.newListKind) {
            SourceListKind.ReadingList -> NewListServer.readingList(source)
            SourceListKind.Shelf -> NewListServer.shelf(source)
            null -> null
        }
    }

/** The libraries a smart list can come from: the connected servers and this device. */
internal fun smartListSources(uiState: AppUiState): List<SourceType> =
    SourceType.entries.inRailOrder(uiState.sourceOrder)
        .filter { source -> source != SourceType.LOCAL && uiState.connection(source).hasStoredSession } + SourceType.LOCAL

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

/** Where else a smart list can be kept: Grimmory, as a magic shelf, while it is connected. */
internal fun magicShelfServers(
    connected: Set<SourceType>,
    listsViewModel: AppListsViewModel,
    sourceOrder: List<SourceType>,
): List<SourceType> =
    connected.inRailOrder(sourceOrder).filter { source ->
        SourceCapability.SMART_SHELVES in source.profile.capabilities &&
            listsViewModel.keepsRuledLists(source)
    }

/**
 * Where you sorted [tag]: the first source that puts it under Set in or When, else About (a tag
 * nobody has sorted is About, as in Filters).
 */
internal fun Map<SourceType, LibraryTagSorting>.tagKindOf(tag: String): LibraryTagKind =
    values.map { sorting -> sorting.kindOf(tag) }.firstOrNull { kind -> kind != LibraryTagKind.THEME } ?: LibraryTagKind.THEME
