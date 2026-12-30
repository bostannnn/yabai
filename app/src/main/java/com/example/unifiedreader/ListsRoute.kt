package com.example.unifiedreader

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceListKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.library.VisibleResolvedLibraryCover
import com.example.unifiedreader.feature.lists.ListCover
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.ListsChoices
import com.example.unifiedreader.feature.lists.ListsRecency
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.NewListServer
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.withWantToReadSync
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.orderedForScreen
import com.example.unifiedreader.feature.lists.sortedEntries
import com.example.unifiedreader.feature.lists.toDraft
import com.example.unifiedreader.feature.lists.toSmartDraft
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import kotlinx.coroutines.delay

/** A book opened in Your order carries its list along so Read next follows it. */
@Composable
internal fun ListsRoute(
    state: ListsRouteState,
    uiState: AppUiState,
    viewModel: AppViewModel,
    listsViewModel: AppListsViewModel,
    contentTopInset: Dp,
    onSearchLibrary: (String) -> Unit,
    modifier: Modifier = Modifier,
    // A Kavita collection's series opens in its library.
    onOpenSeries: (ReadableItem) -> Unit = {},
    // Where you sorted each tag, for the smart list editor's Tag rule.
    tagKindOf: (String) -> LibraryTagKind = { LibraryTagKind.THEME },
    // Search results and the pile both open details in the book’s library.
    onOpenBookPage: ((ReadableItem) -> Unit)? = null,
) {
    val current = rememberUpdatedState(uiState)
    DisposableEffect(state) {
        onDispose {
            state.endSearch()
            if (current.value.topLevel != TopLevelDestination.Lists) state.endDrawerVisit()
        }
    }
    val route = remember(state, viewModel, listsViewModel) { state.destination(current, viewModel, listsViewModel) }
    val stored by listsViewModel.lists.collectAsStateWithLifecycle()
    val storedShelves by listsViewModel.shelves.collectAsStateWithLifecycle()
    val choices by listsViewModel.choices.collectAsStateWithLifecycle()
    // Show the last catalog while its replacement is computed.
    val catalogData = rememberListsCatalogData(listsViewModel, uiState, computeNowWhenMissing = true).value
        ?: error("Lists' catalog data is worked out at once when none is kept")
    val connected = connectedListServers(uiState)
    val cover = rememberListCover(viewModel)
    val (catalog, openList) = route.rememberCatalog(catalogData, connected, choices, stored.isNotEmpty() && storedShelves != null)
    val backClosesPage = rememberListsBackHandler(state, openList)
    route.PageRequests(openList)
    val below = modifier.padding(LocalLibraryEdges.current)
    val draft = state.editDraft
    val smartDraft = state.smartDraft
    when {
        state.saving -> AppSettingsRow(
            title = "Saving changes…",
            supporting = smartDraft?.name ?: draft?.name,
            modifier = below.padding(top = contentTopInset + AppLayout.contentTop),
        )
        smartDraft != null -> route.SmartEditor(
            smartDraft, openList, connected, storedShelves, cover, tagKindOf, contentTopInset, below,
        )
        openList != null && draft?.listId == openList.id -> route.ManualEditor(
            openList, catalogData.itemsById, cover, contentTopInset, below,
        )
        else -> route.Browse(
            openList, catalogData, catalog, choices, stored, cover, tagKindOf, onOpenBookPage, onOpenSeries,
            backClosesPage, contentTopInset, uiState.selectedSource.displayName(), onSearchLibrary, modifier,
        )
    }
    route.ListDialogs(openList, catalog, connected)
}

/** The page itself takes predictive Back. Editing and selection close first. */
@Composable
internal fun rememberListsBackHandler(state: ListsRouteState, open: UserList?): Boolean {
    val pageReady = !state.isEditing && !state.saving && state.bookSelection == null
    val closesPage = open != null && pageReady
    BackHandler(enabled = !LocalAppScreenLeaving.current && state.canGoBack && !closesPage) { state.back() }
    return closesPage
}

private fun ListsRouteState.destination(ui: State<AppUiState>, app: AppViewModel, lists: AppListsViewModel) =
    ListsDestination(this, ui, app, lists)

/** The screen's state and the two owners that receive its actions. */
internal class ListsDestination(
    val state: ListsRouteState,
    current: State<AppUiState>,
    val viewModel: AppViewModel,
    val listsViewModel: AppListsViewModel,
) {
    val uiState by current
}

@Composable
private fun ListsDestination.rememberCatalog(
    catalogData: ListsCatalogData,
    connected: Set<SourceType>,
    choices: ListsChoices,
    loaded: Boolean,
): Pair<ListsCatalog, UserList?> {
    val preferences by listsViewModel.preferences.collectAsStateWithLifecycle()
    val itemsById = catalogData.itemsById
    SideEffect { listsViewModel.catalog = itemsById }
    val progress = uiState.progressByItemId
    // A list you open keeps its place in the drawer until you leave Lists, so Back finds its folder where it was.
    var recency by remember { mutableStateOf(ListsRecency()) }
    val lists = remember(catalogData, recency) {
        orderedForScreen(catalogData.stored, catalogData.stalled, catalogData.finished.list, recency)
    }
    val shelves = catalogData.shelves
    LaunchedEffect(connected) { if (connected.isNotEmpty()) listsViewModel.refreshShelves() }
    val openList = state.openListId?.let { id ->
        lists.firstOrNull { list -> list.id == id } ?: shelves.firstOrNull { shelf -> shelf.id == id }
    }
    // A newly created list may open before the database hands it back.
    LaunchedEffect(state.openListId, openList == null, loaded) {
        if (state.openListId != null && openList == null && loaded) {
            delay(500)
            state.back()
        }
    }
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
    return catalog to remember(openList, connected) { openList?.withWantToReadSync(connected) }
}

@Composable
private fun ListsDestination.PageRequests(openList: UserList?) {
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
}

// Change a list: a smart list saved from Filters opens them in its library; an older smart list
// or a magic shelf its rules; a collection its editor.
internal fun ListsDestination.editList(list: UserList) {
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

internal fun ListsDestination.addBooks(list: UserList) {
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

/** Open [item] and carry [list]'s reading order into Read next. */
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

/** Connected sources with lists or shelves. */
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
