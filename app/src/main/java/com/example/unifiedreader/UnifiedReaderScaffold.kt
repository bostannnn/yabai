package com.example.unifiedreader

import androidx.compose.animation.AnimatedContent
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import com.example.unifiedreader.feature.navigation.sourceNavigationHasDock
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesDock
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.feature.settings.SourceSettingsEntry
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.resolveLibraryFilterPanels
import com.example.unifiedreader.core.model.shortDayLabel
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.downloads.DownloadsSheet
import com.example.unifiedreader.feature.downloads.liveButtonState
import com.example.unifiedreader.feature.journal.JournalScreen
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.type
import com.example.unifiedreader.feature.library.ReadingHeaderHost
import com.example.unifiedreader.feature.library.LibrarySelectionBottomBar
import com.example.unifiedreader.feature.library.LocalLibraryAmbientActive
import com.example.unifiedreader.feature.library.LocalLibraryCoverAsPrinted
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.canSelectInLibrary
import com.example.unifiedreader.feature.library.libraryDownloadSelectableItems
import com.example.unifiedreader.feature.library.rememberLibrarySelectionTip
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserKind
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserOptionsButton
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserTopBar
import com.example.unifiedreader.feature.library.shelves.browserState
import com.example.unifiedreader.feature.library.shelves.rememberLibraryShelfBrowserSearchQuery
import com.example.unifiedreader.feature.library.shelves.rememberLibraryShelfBrowserViewState
import com.example.unifiedreader.feature.lists.rememberListsRouteState
import com.example.unifiedreader.feature.navigation.SourceNavigationDestination
import com.example.unifiedreader.feature.navigation.SourceNavigationFrame
import com.example.unifiedreader.feature.navigation.canAddNavigationSource
import com.example.unifiedreader.feature.navigation.knownConnectedServers
import com.example.unifiedreader.feature.navigation.LibrarySourcePicker
import com.example.unifiedreader.feature.navigation.navigationSources
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesRail
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.settings.SettingsPage
import com.example.unifiedreader.feature.settings.SettingsPageSaver
import com.example.unifiedreader.feature.settings.SettingsTagsPage
import com.example.unifiedreader.feature.library.LocalLibraryListSelection
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting
import com.example.unifiedreader.feature.settings.SettingsScreen
import com.example.unifiedreader.feature.settings.SourceStartMode
import com.example.unifiedreader.feature.settings.SyncSettingsGoneItem
import com.example.unifiedreader.feature.settings.SyncSettingsItemRow
import com.example.unifiedreader.feature.settings.SyncSettingsSourceGroup
import com.example.unifiedreader.feature.settings.SyncSettingsUiState
import com.example.unifiedreader.feature.settings.direction.buildComicReadingDirectionLibraryRows
import com.example.unifiedreader.feature.settings.formatSettingsMoment
import com.example.unifiedreader.feature.settings.mode.buildComicReaderModeLibraryRows
import com.example.unifiedreader.feature.settings.parent
import com.example.unifiedreader.feature.settings.settingsUsesSidePane
import com.example.unifiedreader.feature.updates.AppUpdateActions
import com.example.unifiedreader.feature.updates.AppUpdateState
import com.example.unifiedreader.ui.components.AppBackground
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppToastHost
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppGlassState
import com.example.unifiedreader.ui.components.appGlassSource
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.rememberAppGlassState
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import java.text.DateFormat
import java.util.Date
import kotlinx.coroutines.launch

@Composable
fun UnifiedReaderScaffold(
    uiState: AppUiState,
    libraryViewMode: LibraryViewMode,
    onLibraryViewModeChanged: (LibraryViewMode) -> Unit,
    onImportLocalFileClick: () -> Unit,
    viewModel: AppViewModel,
    updateState: AppUpdateState = AppUpdateState(),
    updateActions: AppUpdateActions = AppUpdateActions(),
    // "Add a server" and Connect on an empty library open the start flow.
    onStartSource: (SourceStartRequest) -> Unit = {},
    // The user's lists; without it there is no Lists screen and no Add to list.
    listsViewModel: AppListsViewModel? = null,
    // Where you put each tag in Filters; without it every tag is in About and Settings has no Tags.
    tagsViewModel: AppLibraryTagsViewModel? = null,
) {
    val themeColors = UnifiedReaderThemeTokens.colors
    val drawerState = rememberDrawerState(initialValue = DrawerValue.Closed)
    val drawerScope = rememberCoroutineScope()
    // The rail and the dock hold everything the drawer does (the library's own name picks its source), so only a
    // window with neither, a phone on its side, has the menu button and the drawer.
    val usesRail = sourceNavigationUsesRail()
    val openDrawer: (() -> Unit)? = if (usesRail || sourceNavigationHasDock()) {
        null
    } else {
        { drawerScope.launch { drawerState.open() } }
    }
    var selectingDownloads by rememberSaveable(uiState.libraryBrowseContextKey) {
        mutableStateOf(false)
    }
    var selectedDownloadItemIds by rememberSaveable(uiState.libraryBrowseContextKey) {
        mutableStateOf<List<String>>(emptyList())
    }
    // The rendered downloadable items reported up by the active library screen (paged snapshot or
    // in-memory). For the paged path that's only the loaded window, so select-all/download add the
    // recompute's [AppUiState.visibleItems] (see libraryDownloadSelectableItems).
    var selectableDownloadItems by remember(uiState.libraryBrowseContextKey) {
        mutableStateOf<List<ReadableItem>>(emptyList())
    }
    var hasScreenSelectableDownloadItems by remember(uiState.libraryBrowseContextKey) {
        mutableStateOf(false)
    }
    var activeLibraryShelfBrowserKind by rememberSaveable(uiState.libraryBrowseContextKey) {
        mutableStateOf<LibraryShelfBrowserKind?>(null)
    }
    // Which library screens (by browse context) have scrolled their grid under the bar.
    val libraryScrolled = remember { mutableStateMapOf<String, Boolean>() }
    var settingsPage by rememberSaveable(stateSaver = SettingsPageSaver) {
        mutableStateOf<SettingsPage?>(null)
    }
    val settingsUsesSidePane = settingsUsesSidePane(currentAppWindowWidth())
    // Settings › Tags opens on the library's source, or on the one Filters sent you from.
    var tagsSettingsSource by rememberSaveable { mutableStateOf(uiState.selectedSource) }
    val tagSorting = rememberLibraryTagSortingContext(
        tagsViewModel = tagsViewModel,
        items = uiState.items,
        coverImageUrlProvider = remember(viewModel) { viewModel::coverImageUrlFor },
    ) { source ->
        tagsSettingsSource = source
        settingsPage = SettingsPage.Tags
        viewModel.onTopLevelSelected(TopLevelDestination.Settings)
    }
    // Whether anything has scrolled under the settings and journal bars (they then need their glass).
    var settingsScrolled by remember { mutableStateOf(false) }
    var journalScrolled by remember { mutableStateOf(false) }
    val listsState = listsViewModel?.routeState ?: rememberListsRouteState()
    var filtersToSave by remember { mutableStateOf<LibraryFilterState?>(null) }
    // The library opened on a list's behalf (a new smart list, a smart list's filters, books to add).
    val listMode = listsState.libraryMode
    val adding = (listMode as? ListLibraryMode.AddBooks)?.takeIf {
        uiState.topLevel == TopLevelDestination.Library && it.covers(uiState.selectedSource)
    }
    val isLibraryDownloadSelectionMode = selectingDownloads || adding != null
    var listFilterRequest by remember { mutableStateOf(0) }
    val onListFailure = rememberShelfFailureToast()
    // Leaving that library another way (the rail, another source) ends the mode, the library's own filters back.
    var listModeSeenInLibrary by remember(listMode) { mutableStateOf(false) }
    LaunchedEffect(listMode, uiState.topLevel, uiState.selectedSource) {
        val mode = listMode ?: return@LaunchedEffect
        val inside = uiState.topLevel == TopLevelDestination.Library && mode.covers(uiState.selectedSource)
        if (inside) {
            listModeSeenInLibrary = true
        } else if (listModeSeenInLibrary) {
            leaveListLibraryMode(listsState, viewModel, listsViewModel)
        }
    }
    val openListOnLists: (String) -> Unit = { listId ->
        listsState.openList(listId)
        viewModel.onTopLevelSelected(TopLevelDestination.Lists)
    }
    // Add to list for a book's page (the page stays under the sheet) or for a selection.
    var addToListItems by remember { mutableStateOf<List<ReadableItem>?>(null) }
    var addToListFromBookPage by remember { mutableStateOf(false) }
    // The journal's "Open in library" and a finished download: the book's page, once its source
    // has loaded it.
    var pendingBookPageItemId by rememberSaveable { mutableStateOf<String?>(null) }
    LaunchedEffect(uiState.topLevel) {
        if (uiState.topLevel != TopLevelDestination.Library) pendingBookPageItemId = null
    }
    var activeLibraryShelfSearchQuery by rememberLibraryShelfBrowserSearchQuery(
        browseContextKey = uiState.libraryBrowseContextKey,
        browserKind = activeLibraryShelfBrowserKind,
    )
    val libraryShelfBrowserViewState = rememberLibraryShelfBrowserViewState(uiState.libraryBrowseContextKey)
    // The library's search panel, opened from the bar's field.
    val librarySearchPanel = rememberLibrarySearchPanelController()
    val activeLibraryShelfBrowser = if (uiState.topLevel == TopLevelDestination.Library) {
        activeLibraryShelfBrowserKind?.let(uiState.libraryShelvesState::browserState)
    } else {
        null
    }
    // The whole view's selectable roots, once the recompute has landed: the fallback before the
    // screen reports, and the rest of a paged view beyond its loaded window.
    val visibleDownloadableItems = remember(
        uiState.visibleItems,
        uiState.selectedSource,
        uiState.remoteDownloadActionAvailability.downloadableItemIds,
        uiState.remoteDownloadActionAvailability.activeDownloadingItemIds,
    ) {
        uiState.visibleItems.filter { item ->
            item.canSelectInLibrary(
                uiState.selectedSource,
                uiState.remoteDownloadActionAvailability.downloadableItemIds,
                uiState.remoteDownloadActionAvailability.activeDownloadingItemIds,
            )
        }
    }
    val isPagedLibrary = LibraryPagingFeature.isPageable(uiState)
    val effectiveSelectableDownloadItems = remember(
        hasScreenSelectableDownloadItems,
        selectableDownloadItems,
        visibleDownloadableItems,
        isPagedLibrary,
    ) {
        libraryDownloadSelectableItems(
            screenSelectableItems = selectableDownloadItems.takeIf { hasScreenSelectableDownloadItems },
            viewDownloadableItems = visibleDownloadableItems,
            isPaged = isPagedLibrary,
        )
    }
    val effectiveSelectableDownloadItemIds = remember(effectiveSelectableDownloadItems) {
        effectiveSelectableDownloadItems.mapTo(mutableSetOf(), ReadableItem::id)
    }
    val selectedDownloadItemIdSet = selectedDownloadItemIds
        .filter { itemId -> itemId in effectiveSelectableDownloadItemIds }
        .toSet()

    LaunchedEffect(
        effectiveSelectableDownloadItemIds,
        selectedDownloadItemIds,
        selectingDownloads,
    ) {
        val sanitizedSelection = selectedDownloadItemIds
            .filter { itemId -> itemId in effectiveSelectableDownloadItemIds }
        if (sanitizedSelection != selectedDownloadItemIds) {
            selectedDownloadItemIds = sanitizedSelection
        }
        if (effectiveSelectableDownloadItemIds.isEmpty() && selectingDownloads) {
            selectingDownloads = false
            selectedDownloadItemIds = emptyList()
        }
    }
    // See all stays open when its shelf empties (it says so); it closes when the library does.
    LaunchedEffect(uiState.topLevel) {
        if (uiState.topLevel != TopLevelDestination.Library) {
            activeLibraryShelfBrowserKind = null
        }
    }
    BackHandler(enabled = activeLibraryShelfBrowser != null) {
        activeLibraryShelfBrowserKind = null
    }
    // Selection starts with a long-press and has no button of its own, so the tip in the "•••"
    // menu explains it until the first time.
    val librarySelectionTip = rememberLibrarySelectionTip()

    fun updateLibraryDownloadSelectionMode(enabled: Boolean) {
        // Closing the selection while picking books for a list goes back to the list, adding nothing.
        if (!enabled && adding != null && listsViewModel != null) {
            finishAddingBooks(false, listsState, viewModel, listsViewModel, onListFailure)
        }
        selectingDownloads = enabled && adding == null
        if (enabled) {
            librarySelectionTip.markSelected()
        } else {
            selectedDownloadItemIds = emptyList()
        }
    }
    // Let the route pop a series without discarding the list draft.
    BackHandler(enabled = isLibraryDownloadSelectionMode && !(adding != null && uiState.isSeriesBrowseActive)) {
        updateLibraryDownloadSelectionMode(false)
    }

    // A list's mode starts: Filters open for a smart list's, the selection for books to add.
    LaunchedEffect(listMode) {
        when (listMode) {
            is ListLibraryMode.AddBooks -> Unit
            null -> listFilterRequest = 0
            else -> listFilterRequest += 1
        }
    }
    LaunchedEffect(adding) {
        if (adding != null) {
            selectingDownloads = false
            selectedDownloadItemIds = emptyList()
            librarySelectionTip.markSelected()
        }
    }

    fun doneAddingBooks() {
        if (listsViewModel != null) finishAddingBooks(true, listsState, viewModel, listsViewModel, onListFailure)
    }

    fun selectAllLibraryDownloadItems() {
        if (adding != null) {
            adding.selection.selectAll(effectiveSelectableDownloadItems)
        } else {
            selectedDownloadItemIds = effectiveSelectableDownloadItems.map { item -> item.id }
        }
    }

    fun downloadSelectedLibraryItems() {
        val selectedItems = effectiveSelectableDownloadItems
            .filter { item -> item.id in selectedDownloadItemIdSet }
        if (selectedItems.isEmpty()) return
        viewModel.onDownloadRemoteItems(selectedItems)
        updateLibraryDownloadSelectionMode(false)
    }

    fun markSelectedLibraryItemsRead(markAsRead: Boolean) {
        val selectedItems = effectiveSelectableDownloadItems
            .filter { item -> item.id in selectedDownloadItemIdSet }
        if (selectedItems.isEmpty()) return
        viewModel.onSetReadStatus(selectedItems, markAsRead)
        updateLibraryDownloadSelectionMode(false)
    }

    val comicSources = SourceType.entries.filter { SourceCapability.COMIC_PAGE_STREAMING in it.profile.capabilities }
    val readingDirectionLibrariesBySource = comicSources.associateWith { source ->
        remember(uiState.connection(source).availableLibraries, uiState.comicReadingDirectionPreferences) {
            buildComicReadingDirectionLibraryRows(
                availableLibraries = uiState.connection(source).availableLibraries,
                preferences = uiState.comicReadingDirectionPreferences,
                sourceType = source,
            )
        }
    }
    val readerModeLibrariesBySource = comicSources.associateWith { source ->
        remember(uiState.connection(source).availableLibraries, uiState.comicReaderModePreferences) {
            buildComicReaderModeLibraryRows(
                availableLibraries = uiState.connection(source).availableLibraries,
                preferences = uiState.comicReaderModePreferences,
                sourceType = source,
            )
        }
    }

    // One glass state for the whole shell: the drawer and the top bar both blur the content.
    var choosingSource by remember { mutableStateOf(false) }
    val glassState = rememberAppGlassState()
    CompositionLocalProvider(
        LocalAppGlassState provides glassState,
        LocalLibraryAmbientActive provides (uiState.topLevel == TopLevelDestination.Library &&
            !choosingSource && !librarySearchPanel.isOpen && drawerState.isClosed && activeLibraryShelfBrowser == null),
        LocalLibraryTagSorting provides tagSorting,
        LocalLibraryListSelection provides adding?.selection,
        LocalLibraryCoverAsPrinted provides uiState.libraryCoverAsPrinted,
    ) {
    val waitingUpdateVersion = updateState.newerRelease?.version?.toString()
    // The rail and the drawer list the connected servers; the set is kept for the next launch.
    val connectedServers = uiState.navigationConnectedServers
    val canAddSource = canAddNavigationSource(connectedServers) || hasUnfinishedSource(uiState)
    val knownConnectedServers = knownConnectedServers(uiState.serverSessions)
    LaunchedEffect(knownConnectedServers) {
        knownConnectedServers?.let(viewModel::recordConnectedSources)
    }
    val warmJournalSnapshot = rememberWarmJournalSnapshot(viewModel, uiState)
    if (choosingSource) {
        LibrarySourcePicker(
            sources = navigationSources(uiState.sourceOrder, connectedServers),
            selected = uiState.selectedSource,
            items = uiState.items,
            cover = rememberListCover(viewModel),
            onSelect = viewModel::openLibrarySource,
            onOrder = {
                settingsPage = SettingsPage.DrawerOrder
                viewModel.onTopLevelSelected(TopLevelDestination.Settings)
            },
            onAdd = if (canAddSource) {
                { onStartSource(SourceStartRequest(SourceStartMode.AddSource)) }
            } else null,
            onDismiss = { choosingSource = false },
        )
    }
    SourceNavigationFrame(
        drawerState = drawerState,
        sourceOrder = navigationSources(uiState.sourceOrder, connectedServers),
        showAddSource = canAddSource,
        settingsBadge = waitingUpdateVersion,
        selectedDestination = when (uiState.topLevel) {
            TopLevelDestination.Library -> SourceNavigationDestination.Source(uiState.selectedSource)
            TopLevelDestination.Lists -> SourceNavigationDestination.Lists
            TopLevelDestination.Journal -> SourceNavigationDestination.Journal
            TopLevelDestination.Settings -> SourceNavigationDestination.Settings
        },
        onDestinationSelected = { destination ->
            drawerScope.launch {
                drawerState.close()
            }
            when (destination) {
                is SourceNavigationDestination.Source -> viewModel.openLibrarySource(destination.sourceType)
                SourceNavigationDestination.AddSource -> onStartSource(SourceStartRequest(SourceStartMode.AddSource))
                SourceNavigationDestination.Lists -> viewModel.onTopLevelSelected(TopLevelDestination.Lists)
                SourceNavigationDestination.Journal -> viewModel.onTopLevelSelected(TopLevelDestination.Journal)
                SourceNavigationDestination.Settings -> {
                    // Picking Settings in the drawer always lands on the hub, even if a page was open.
                    settingsPage = null
                    viewModel.onTopLevelSelected(TopLevelDestination.Settings)
                }
            }
        },
    ) {
        val browsing = !isLibraryDownloadSelectionMode && !librarySearchPanel.isOpen && activeLibraryShelfBrowser == null
        val editingLists = listsState.isEditing || listsState.selection != null || listsState.bookSelection != null
        val showDock = browsing && !editingLists && listMode == null && sourceNavigationUsesDock()
        ReadingHeaderHost {
        LibraryViewport(
            floating = showDock && uiState.topLevel == TopLevelDestination.Library,
            bottomBar = {
                if (isLibraryDownloadSelectionMode && uiState.topLevel == TopLevelDestination.Library && listMode == null) {
                    LibrarySelectionBottomBar(
                        selectedCount = selectedDownloadItemIdSet.size,
                        selectedItems = {
                            effectiveSelectableDownloadItems.asSequence().filter { it.id in selectedDownloadItemIdSet }
                        },
                        cover = rememberListCover(viewModel),
                        onDownload = if (uiState.selectedSource == SourceType.LOCAL) null else ::downloadSelectedLibraryItems,
                        onMarkRead = ::markSelectedLibraryItemsRead,
                        onAddToList = listsViewModel?.let {
                            {
                                val selectedItems = effectiveSelectableDownloadItems
                                    .filter { item -> item.id in selectedDownloadItemIdSet }
                                if (selectedItems.isNotEmpty()) {
                                    addToListFromBookPage = false
                                    addToListItems = selectedItems
                                    updateLibraryDownloadSelectionMode(false)
                                }
                            }
                        },
                    )
                } else if (showDock) {
                    LibraryDock(
                        destination = uiState.topLevel,
                        onSelect = { destination ->
                            if (destination == TopLevelDestination.Settings) settingsPage = null
                            viewModel.onTopLevelSelected(destination)
                        },
                        onSearch = { librarySearchPanel.open(uiState.selectedLibrarySearchQuery) },
                        hasLists = listsViewModel != null,
                        settingsBadge = waitingUpdateVersion,
                    )
                }
            },
        ) { viewport, dockHeight ->
            // Content fills the screen and scrolls under the floating glass top bar; each
            // screen keeps AppTopBarDefaults.contentInset of top padding so its first row
            // starts below the bar.
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(viewport)
                    .onPreviewKeyEvent { event ->
                        if (!isLibraryDownloadSelectionMode || uiState.topLevel != TopLevelDestination.Library) {
                            return@onPreviewKeyEvent false
                        }
                        val key = event.key
                        if (key == Key.Escape || (event.isCtrlPressed && key == Key.A)) {
                            if (event.type == KeyEventType.KeyDown) {
                                if (key == Key.Escape) updateLibraryDownloadSelectionMode(false) else selectAllLibraryDownloadItems()
                            }
                            true
                        } else false
                    },
            ) {
                // Toasts float over the content (beside the rail), blurring it like the bars.
                AppToastHost(modifier = Modifier.padding(bottom = dockHeight).zIndex(1f), aboveNavigationBar = false)
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .appGlassSource(),
                ) {
                    AppScreenHost(
                        screen = uiState.topLevel,
                        modifier = Modifier.fillMaxSize(),
                    ) { topLevel ->
                        when (topLevel) {
                            TopLevelDestination.Library -> LibraryRoute(
                                uiState = uiState,
                                viewMode = libraryViewMode,
                                pagedGridFlow = if (LibraryPagingFeature.isPageable(uiState)) {
                                    remember(
                                        uiState.selectedSource,
                                        uiState.selectedLibrarySortMode,
                                        uiState.selectedLibraryFilters,
                                    ) {
                                        viewModel.libraryGridPagingData(
                                            source = uiState.selectedSource,
                                            sortMode = uiState.selectedLibrarySortMode,
                                            filters = uiState.selectedLibraryFilters,
                                        )
                                    }
                                } else {
                                    null
                                },
                                pagedWindowBadgeResolver = viewModel::resolvePagedWindowBadges,
                                pagedAlphabetSectionsProvider = viewModel::pagedAlphabetSections,
                                browseContextKey = uiState.libraryBrowseContextKey,
                                initialScrollPosition = viewModel.libraryScrollPositionFor(uiState.libraryBrowseContextKey),
                                scrollToTopRequest = uiState.libraryScrollToTopRequest,
                                coverImageUrlProvider = viewModel::coverImageUrlFor,
                                coverPrefetchKeyProvider = viewModel::coverPrefetchKeyFor,
                                onPrepareCoverSource = viewModel::prepareCoverSource,
                                onCoverVisible = viewModel::ensureCoverCached,
                                onCoverViewportScrollingChanged = viewModel::onLibraryViewportScrollingChanged,
                                onScrollPositionChanged = { position ->
                                    viewModel.onLibraryScrollPositionChanged(
                                        contextKey = uiState.libraryBrowseContextKey,
                                        position = position,
                                    )
                                },
                                isDownloadSelectionMode = isLibraryDownloadSelectionMode,
                                selectedDownloadItemIds = selectedDownloadItemIds,
                                onDownloadSelectionModeChanged = ::updateLibraryDownloadSelectionMode,
                                onSelectedDownloadItemIdsChanged = { selectedIds ->
                                    selectedDownloadItemIds = selectedIds
                                },
                                onSelectableDownloadItemsChanged = { selectableItems ->
                                    hasScreenSelectableDownloadItems = true
                                    selectableDownloadItems = selectableItems
                                },
                                onItemSelected = viewModel::onItemSelected,
                                seriesReadingDirectionFor = viewModel::seriesReadingDirectionFor,
                                onSeriesDirectionSelected = viewModel::onSeriesDirectionSelected,
                                seriesReaderModeFor = viewModel::seriesReaderModeFor,
                                onSeriesReaderModeSelected = viewModel::onSeriesReaderModeSelected,
                                onDeleteImportedItem = viewModel::onDeleteImportedItem,
                                onDownloadRemoteItem = viewModel::onDownloadRemoteItem,
                                onOpenDownloads = viewModel::showDownloadsSheet,
                                onDeleteRemoteLocalFile = viewModel::onDeleteRemoteLocalFile,
                                onSetReadStatus = viewModel::onSetReadStatus,
                                onFilterStateChanged = { filters -> viewModel.onLibraryFiltersChanged(filters, persist = listMode == null) },
                                onClearFilters = viewModel::clearLibraryFilters,
                                onScrolledChanged = { contextKey, scrolled ->
                                    if (scrolled == null) libraryScrolled.remove(contextKey) else libraryScrolled[contextKey] = scrolled
                                },
                                onImportLocalFile = onImportLocalFileClick,
                                onConnectSource = { server -> onStartSource(SourceStartRequest(SourceStartMode.AddSource, server)) },
                                onRetrySourceConnection = viewModel::retrySelectedSourceConnection,
                                onSyncLibrary = viewModel::refreshSelectedRemoteLibrary,
                                onSortModeChanged = viewModel::onLibrarySortModeChanged,
                                onViewModeChanged = onLibraryViewModeChanged,
                                onGridCellSizeDpChanged = viewModel::onLibraryGridCellSizeChanged,
                                onFadeReadItemsChanged = viewModel::onLibraryFadeReadItemsChanged,
                                onCoverAsPrintedChanged = viewModel::onLibraryCoverAsPrintedChanged,
                                showSortControl = !uiState.isSeriesBrowseActive,
                                activeShelfBrowserKind = activeLibraryShelfBrowserKind,
                                onActiveShelfBrowserKindChanged = { activeLibraryShelfBrowserKind = it },
                                shelfSearchQuery = activeLibraryShelfSearchQuery,
                                onShelfSearchQueryChanged = { query -> activeLibraryShelfSearchQuery = query },
                                shelfBrowserViewState = libraryShelfBrowserViewState,
                                onAddToList = listsViewModel?.let {
                                    { item ->
                                        addToListFromBookPage = true
                                        addToListItems = listOf(item)
                                    }
                                },
                                listsContaining = listsViewModel?.let { rememberBookListMemberships(it, uiState) } ?: { emptyList() },
                                onOpenList = openListOnLists,
                                readingOrderCard = listsViewModel?.let {
                                    rememberHomeReadingOrderCard(it, viewModel, uiState, onOpenList = openListOnLists)
                                },
                                onSaveFiltersAsList = listsViewModel?.let { { filters -> filtersToSave = filters } },
                                filterListMode = listsViewModel?.let {
                                    listFilterMode(listMode, uiState, listsState, viewModel, it, onSaveAsList = { filters -> filtersToSave = filters }, onFailure = onListFailure)
                                },
                                filterPanelRequest = listFilterRequest,
                                selectAnyItem = adding != null,
                                onLibrarySearchQueryChanged = viewModel::onLibrarySearchQueryChanged,
                                bookPageRequest = pendingBookPageItemId,
                                onBookPageRequestHandled = { pendingBookPageItemId = null },
                                contentTopInset = AppTopBarDefaults.contentInset,
                                modifier = Modifier.fillMaxSize(),
                            )

                            TopLevelDestination.Lists -> if (listsViewModel != null) {
                                ListsRoute(
                                    state = listsState,
                                    uiState = uiState,
                                    viewModel = viewModel,
                                    listsViewModel = listsViewModel,
                                    contentTopInset = AppTopBarDefaults.contentInset,
                                    modifier = Modifier.fillMaxSize(),
                                    onOpenSeries = { series ->
                                        viewModel.openLibrarySource(series.sourceType)
                                        viewModel.onItemSelected(series)
                                    },
                                    tagKindOf = remember(tagSorting.sortingBySource) {
                                        val sortings = tagSorting.sortingBySource.orEmpty()
                                        val kindOf: (String) -> LibraryTagKind = { tag -> sortings.tagKindOf(tag) }
                                        kindOf
                                    },
                                    onOpenBookPage = { item ->
                                        pendingBookPageItemId = item.id
                                        viewModel.openLibrarySource(item.sourceType)
                                    },
                                )
                            }

                            TopLevelDestination.Journal -> {
                                // The heavy full journal snapshot (stats/timelines/catalog join) is
                                // built in the background once the library has loaded (see
                                // rememberWarmJournalSnapshot); until the first one, the lightweight
                                // write-state stands in (the journal shows its books as loading).
                                JournalScreen(
                                    sourceOrder = uiState.sourceOrder,
                                    snapshot = warmJournalSnapshot?.value ?: uiState.journalSnapshot,
                                    coverImageUrlProvider = viewModel::coverImageUrlFor,
                                    onCoverVisible = viewModel::ensureCoverCached,
                                    onDeleteItemJournal = viewModel::deleteItemJournal,
                                    onSaveJournalEntry = viewModel::saveJournalEntry,
                                    onOpenInLibrary = { item ->
                                        pendingBookPageItemId = item.id
                                        viewModel.openLibrarySource(item.sourceType)
                                    },
                                    // The bar holds the menu button at most, so the journal's own header starts in its place.
                                    contentTopInset = AppTopBarDefaults.topMargin,
                                    besideMenuButton = openDrawer != null,
                                    onScrolledChanged = { scrolled -> journalScrolled = scrolled },
                                    modifier = Modifier.fillMaxSize(),
                                    finishedLists = listsViewModel?.let { rememberJournalFinishedLists(it, uiState) }.orEmpty(),
                                    listCover = rememberJournalListCover(viewModel),
                                    onOpenLibrary = { viewModel.openLibrarySource(uiState.selectedSource) },
                                )
                            }

                            TopLevelDestination.Settings -> SettingsRoute(
                                cover = rememberListCover(viewModel),
                                uiState = uiState,
                                sources = rememberSourceSettingsEntries(
                                    uiState, viewModel, readingDirectionLibrariesBySource, readerModeLibrariesBySource,
                                ),
                                onThemeModeSelected = viewModel::onThemeModeSelected,
                                onSourceOrderChanged = viewModel::reorderSources,
                                onLibraryFilterPanelsChanged = viewModel::onLibraryFilterPanelsChanged,
                                onRetrySync = viewModel::retryPendingRemoteSync,
                                onKeepUploadsOnDevice = viewModel::keepGoneUploadsOnDevice,
                                onLibraryDirectionSelected = viewModel::onLibraryDirectionSelected,
                                onLibraryReaderModeSelected = viewModel::onLibraryReaderModeSelected,
                                page = settingsPage,
                                onPageChanged = { page ->
                                    if (page == SettingsPage.Tags && settingsPage != page) tagsSettingsSource = uiState.selectedSource
                                    settingsPage = page
                                },
                                tagsPage = tagsViewModel?.let {
                                    rememberSettingsTagsPage(tagSorting, tagsSettingsSource, uiState.sourceOrder) { source ->
                                        tagsSettingsSource = source
                                    }
                                },
                                updateState = updateState,
                                updateActions = updateActions,
                                onScrolledChanged = { scrolled -> settingsScrolled = scrolled },
                                contentTopInset = AppTopBarDefaults.contentInset,
                                hubHasMenuButton = openDrawer != null,
                                modifier = Modifier.fillMaxSize(),
                            )
                        }
                    }
                }
                Box(modifier = Modifier.align(Alignment.TopCenter)) {
                    CompositionLocalProvider(LocalDrawerButtonDot provides (waitingUpdateVersion != null)) {
                        // The bar changes with the screen under it, on the screen's fade-through.
                        AnimatedContent(
                            targetState = uiState.topLevel,
                            transitionSpec = { topBarFadeThrough() },
                            contentAlignment = Alignment.TopCenter,
                            label = "topLevelTopBar",
                        ) { topLevel ->
                            when (topLevel) {
                                TopLevelDestination.Library -> AnimatedContent(
                                    targetState = activeLibraryShelfBrowser,
                                    contentKey = { browser -> browser?.kind },
                                    transitionSpec = { topBarFadeThrough() },
                                    contentAlignment = Alignment.TopCenter,
                                    label = "libraryTopBar",
                                ) { shelfBrowser ->
                                    if (shelfBrowser != null) {
                                        LibraryShelfBrowserTopBar(
                                            searchQuery = activeLibraryShelfSearchQuery,
                                            onSearchQueryChanged = { query -> activeLibraryShelfSearchQuery = query },
                                            onBack = { activeLibraryShelfBrowserKind = null },
                                            scrolled = libraryShelfBrowserViewState.scrolled,
                                            actions = if (currentAppWindowWidth() == AppWindowWidth.Compact) {
                                                {
                                                    LibraryShelfBrowserOptionsButton(
                                                        shelves = uiState.libraryShelvesState,
                                                        kind = shelfBrowser.kind,
                                                        viewState = libraryShelfBrowserViewState,
                                                        gridCellSizeDp = uiState.libraryGridCellSizeDp,
                                                        onGridCellSizeDpChanged = viewModel::onLibraryGridCellSizeChanged,
                                                        iconOnly = true,
                                                    )
                                                }
                                            } else {
                                                null
                                            },
                                        )
                                    } else {
                                        LibraryTopBar(
                                            selectedSource = uiState.selectedSource,
                                            sourceConnectivity = uiState.selectedSourceConnectivity,
                                            searchQuery = uiState.selectedLibrarySearchQuery,
                                            contextTitle = uiState.selectedLibraryContextTitle,
                                            downloadSelectionState = LibraryDownloadSelectionTopBarState(
                                                isSelectionMode = isLibraryDownloadSelectionMode,
                                                selectedCount = adding?.selection?.selectedCount ?: selectedDownloadItemIdSet.size,
                                                selectableCount = effectiveSelectableDownloadItemIds.size,
                                            ),
                                            refreshState = uiState.libraryRefreshTopBarState(),
                                            onSourceConnectivityClick = viewModel::retrySelectedSourceConnection,
                                            onDrawerClick = openDrawer,
                                            onSourceClick = if (usesRail) null else { { choosingSource = true } },
                                            onSearchQueryChanged = viewModel::onLibrarySearchQueryChanged,
                                            onSearchFieldClick = { librarySearchPanel.open(uiState.selectedLibrarySearchQuery) },
                                            onSearchFieldBounds = { bounds -> librarySearchPanel.anchor = bounds },
                                            onRefreshClick = viewModel::refreshSelectedRemoteLibrary,
                                            downloadsButtonState = viewModel.downloadsSnapshot.liveButtonState(),
                                            onDownloadsClick = viewModel::showDownloadsSheet,
                                            onDownloadSelectionModeChanged = ::updateLibraryDownloadSelectionMode,
                                            onSelectAllDownloadItems = ::selectAllLibraryDownloadItems,
                                            addingToList = adding?.listName,
                                            onDoneAdding = ::doneAddingBooks,
                                            onImportLocalFileClick = onImportLocalFileClick,
                                            onLeaveSeries = viewModel::onBackPressed,
                                            showSelectionTip = librarySelectionTip.shouldShow,
                                            // Until the screen reports, the saved scroll position says.
                                            scrolled = libraryScrolled[uiState.libraryBrowseContextKey]
                                                ?: viewModel.libraryScrollPositionFor(uiState.libraryBrowseContextKey).let { position ->
                                                    position.index > 0 || position.offset > 0
                                                },
                                        )
                                    }
                                }

                                TopLevelDestination.Lists -> if (listsViewModel != null) {
                                    ListsTopBar(
                                        state = listsState,
                                        listsViewModel = listsViewModel,
                                        onDrawerClick = openDrawer,
                                        catalog = uiState.items,
                                    )
                                }

                                TopLevelDestination.Journal -> JournalTopBar(
                                    onDrawerClick = openDrawer,
                                    scrolled = journalScrolled,
                                )

                                TopLevelDestination.Settings -> SettingsTopBar(
                                    title = if (settingsUsesSidePane) null else settingsPage?.title,
                                    onDrawerClick = openDrawer,
                                    onBack = if (settingsPage != null && !settingsUsesSidePane) {
                                        { settingsPage = settingsPage?.parent }
                                    } else {
                                        null
                                    },
                                    scrolled = settingsScrolled,
                                )
                            }
                        }
                    }
                }
                if (uiState.topLevel == TopLevelDestination.Library && activeLibraryShelfBrowser == null) {
                    LibrarySearchPanelHost(
                        controller = librarySearchPanel,
                        uiState = uiState,
                        coverImageUrlProvider = viewModel::coverImageUrlFor,
                        onCoverVisible = viewModel::ensureCoverCached,
                        onSearchQueryChanged = viewModel::onLibrarySearchQueryChanged,
                        onFiltersChanged = { filters -> viewModel.onLibraryFiltersChanged(filters, persist = listMode == null) },
                        onOpenItem = viewModel::onItemSelected,
                        onFiltersSetAside = { filters -> viewModel.onLibraryFiltersChanged(filters, persist = false) },
                    )
                }
                if (listsViewModel != null) {
                    UnsavedListPicksDialog(listsState, catalog = { viewModel.uiState.items }, listsViewModel, onListFailure)
                    KeepListBooksDownloaded(listsViewModel, uiState, onQueue = viewModel::onKeepDownloaded)
                }
                val saving = filtersToSave
                if (saving != null && listsViewModel != null) {
                    SaveFiltersAsListDialog(
                        filters = saving,
                        uiState = uiState,
                        listsViewModel = listsViewModel,
                        onOpenList = openListOnLists,
                        onDismiss = { filtersToSave = null },
                        onCreated = if (listMode is ListLibraryMode.NewSmart) {
                            { listId -> endListLibraryMode(listsState, viewModel, openListId = listId) }
                        } else {
                            null
                        },
                    )
                }
                val addToList = addToListItems
                if (addToList != null && listsViewModel != null) {
                    AddToListHost(
                        items = addToList,
                        cover = rememberListCover(viewModel),
                        libraryItems = uiState.items,
                        connectedSources = connectedListServers(uiState),
                        listsViewModel = listsViewModel,
                        onDismiss = { addToListItems = null },
                        onBack = if (addToListFromBookPage) {
                            { addToListItems = null }
                        } else {
                            null
                        },
                    )
                }
                if (viewModel.isDownloadsSheetVisible) {
                    DownloadsSheet(
                        snapshot = viewModel.downloadsSnapshot,
                        downloadedItems = remember(uiState.items, uiState.locallyAvailableRemoteItemIds) {
                            uiState.items.filter { it.id in uiState.locallyAvailableRemoteItemIds }
                        },
                        onBrowseLibrary = { viewModel.openLibrarySource(uiState.selectedSource) },
                        itemResolver = { itemId ->
                            uiState.items.firstOrNull { item -> item.id == itemId }
                        },
                        coverImageUrlProvider = viewModel::coverImageUrlFor,
                        onCoverVisible = viewModel::ensureCoverCached,
                        onDismiss = viewModel::hideDownloadsSheet,
                        onCancel = viewModel::cancelDownload,
                        onRemove = viewModel::removeDownload,
                        onRetry = viewModel::retryDownload,
                        onClearCompleted = viewModel::clearCompletedDownloads,
                        onReadEntry = viewModel::openDownloadedEntry,
                        onOpenBookPage = { itemId, source ->
                            pendingBookPageItemId = itemId
                            viewModel.hideDownloadsSheet()
                            viewModel.openLibrarySource(source)
                        },
                    )
                }
            }
        }
        }
    }
    }
}

@Composable
private fun SettingsRoute(
    cover: @Composable (ReadableItem, Modifier) -> Unit,
    uiState: AppUiState,
    sources: List<SourceSettingsEntry>,
    onThemeModeSelected: (ThemeMode) -> Unit,
    onSourceOrderChanged: (List<SourceType>) -> Unit,
    onLibraryFilterPanelsChanged: (SourceType, List<LibraryFilterPanel>) -> Unit,
    onRetrySync: () -> Unit,
    onKeepUploadsOnDevice: () -> Unit,
    onLibraryDirectionSelected: (String, ComicReadingDirection) -> Unit,
    onLibraryReaderModeSelected: (String, ComicReaderMode) -> Unit,
    page: SettingsPage?,
    onPageChanged: (SettingsPage?) -> Unit,
    updateState: AppUpdateState,
    updateActions: AppUpdateActions,
    onScrolledChanged: (Boolean) -> Unit,
    contentTopInset: Dp = 0.dp,
    hubHasMenuButton: Boolean = true,
    modifier: Modifier = Modifier,
    tagsPage: SettingsTagsPage? = null,
) {
    val context = LocalContext.current
    val versionName = remember(context) {
        runCatching {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName
        }.getOrNull().orEmpty()
    }
    AppBackground(
        modifier = modifier.fillMaxWidth(),
        color = MaterialTheme.colorScheme.background,
    ) {
        SettingsScreen(
            catalog = uiState.items,
            cover = cover,
            page = page,
            onPageChanged = onPageChanged,
            themeMode = uiState.themeMode,
            onThemeModeSelected = onThemeModeSelected,
            sources = sources,
            sourceOrder = uiState.sourceOrder,
            onSourceOrderChanged = onSourceOrderChanged,
            libraryFilterPanelsBySource = SourceType.entries.associateWith { sourceType ->
                resolveLibraryFilterPanels(
                    sourceType = sourceType,
                    preferredPanels = uiState.libraryFilterPanelsBySource[sourceType],
                )
            },
            onLibraryFilterPanelsChanged = onLibraryFilterPanelsChanged,
            syncSettings = uiState.pendingRemoteSyncSummary.toSyncSettingsUiState(uiState.sourceOrder),
            onRetrySync = onRetrySync,
            onKeepUploadsOnDevice = onKeepUploadsOnDevice,
            onLibraryDirectionSelected = onLibraryDirectionSelected,
            onLibraryReaderModeSelected = onLibraryReaderModeSelected,
            versionName = versionName,
            barInset = contentTopInset,
            hubHasMenuButton = hubHasMenuButton,
            updateState = updateState,
            updateActions = updateActions,
            onScrolledChanged = onScrolledChanged,
            tagsPage = tagsPage,
        )
    }
}

internal fun AppPendingRemoteSyncSummary.toSyncSettingsUiState(sourceOrder: List<SourceType>): SyncSettingsUiState {
    val order = groups.map { it.sourceType }.inRailOrder(sourceOrder)
    return SyncSettingsUiState(
        pendingCount = totalCount,
        queuedCount = queuedCount,
        failedCount = failedCount,
        waitingSinceLabel = groups.flatMap { it.items }.mapNotNull { it.updatedAtEpochMillis }.minOrNull()?.let { shortDayLabel(it) },
        lastAttemptLabel = groups.mapNotNull { it.lastAttempt?.attemptedAtEpochMillis }.maxOrNull()?.let { formatSettingsMoment(it) },
        sourceGroups = groups.sortedBy { order.indexOf(it.sourceType) }.map { group ->
            SyncSettingsSourceGroup(
                sourceLabel = group.sourceType.displayName(),
                stateLabel = group.syncStatusLabel(),
                queuedCount = group.queuedCount,
                failedCount = group.failedCount,
                lastAttemptLabel = group.lastAttempt?.attemptedAtEpochMillis?.let { attemptedAt ->
                    "Last attempt: ${attemptedAt.toSettingsDateTimeLabel()}"
                },
                lastError = group.lastAttempt?.errorMessage,
                sourceType = group.sourceType,
                items = group.items.map { item ->
                    SyncSettingsItemRow(
                        title = item.itemTitle,
                        subtitle = item.itemSubtitle,
                        artifactLabel = item.artifact.settingsLabel(),
                        stateLabel = item.state.settingsLabel(),
                        updatedAtLabel = item.updatedAtEpochMillis?.let { updatedAt -> "since ${shortDayLabel(updatedAt)}" },
                        itemId = item.itemId,
                    )
                },
            )
        },
        goneItems = goneItems
            .sortedWith(compareBy({ item -> item.itemTitle.lowercase() }, { item -> item.artifact.ordinal }))
            .map { item ->
                SyncSettingsGoneItem(
                    bookKey = item.itemId,
                    title = item.itemTitle,
                    sourceLabel = item.sourceType.displayName(),
                    artifactLabel = item.artifact.settingsLabel(),
                )
            },
    )
}

private fun AppPendingRemoteSyncSourceGroup.syncStatusLabel(): String = when {
    failedCount > 0 -> "Needs retry"
    connectivityState == SourceConnectivityState.Offline -> "Offline"
    connectivityState == SourceConnectivityState.Checking -> "Checking"
    connectivityState == SourceConnectivityState.Online -> "Online"
    else -> "Queued"
}

private fun RemoteSyncArtifact.settingsLabel(): String = when (this) {
    RemoteSyncArtifact.PROGRESS -> "Progress"
    RemoteSyncArtifact.JOURNAL_ENTRY -> "Journal entry"
    RemoteSyncArtifact.READING_SESSION -> "Reading session"
}

private fun AppPendingRemoteSyncItemState.settingsLabel(): String = when (this) {
    AppPendingRemoteSyncItemState.QUEUED -> "Queued"
    AppPendingRemoteSyncItemState.FAILED -> "Failed"
}

private fun Long.toSettingsDateTimeLabel(): String =
    DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT).format(Date(this))
