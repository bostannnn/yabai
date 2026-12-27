package com.example.unifiedreader

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.downloads.DownloadsToolbarButton
import com.example.unifiedreader.feature.library.LibraryBarOnSheet
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarSearchField
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarSearchFieldTag
import com.example.unifiedreader.feature.library.LibraryRefreshAction
import com.example.unifiedreader.feature.library.LibrarySelectionTools
import com.example.unifiedreader.feature.library.LibrarySelectionTopBar
import com.example.unifiedreader.feature.library.LibraryTopBarMoreMenu
import com.example.unifiedreader.feature.library.bindTabletLibraryTools
import com.example.unifiedreader.feature.library.libraryClockIsWhite
import com.example.unifiedreader.feature.library.libraryFoldTools
import com.example.unifiedreader.feature.library.libraryHomeIsThere
import com.example.unifiedreader.feature.library.libraryListHoldsBar
import com.example.unifiedreader.feature.library.libraryStandsOnColour
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppStatusPill
import com.example.unifiedreader.ui.components.AppStatusTone
import com.example.unifiedreader.ui.components.AppTopBarCentredRow
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.appRowReach
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.StatusIconsOver
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * The library's bar: the menu button (back inside a series or a Kavita list), the search field
 * centred on the bar, Downloads and "•••". The field is the door to the search panel, which opens
 * out of it. The field names what it searches ("Search Kavita",
 * "Search Neon Ronin") and carries the source's connection badge while it is not online. The
 * glass shows once the grid has scrolled under the bar; while books are selected the bar is the
 * selection bar. On a list that covers the books you are reading, and on a series, all of it stands on the list's sheet.
 */
@Composable
fun LibraryTopBar(
    selectedSource: SourceType,
    sourceConnectivity: SourceConnectivityState,
    searchQuery: String,
    // The open series, Kavita list or collection: the field searches it and the bar offers back.
    contextTitle: String?,
    downloadSelectionState: LibraryDownloadSelectionTopBarState = LibraryDownloadSelectionTopBarState(),
    refreshState: LibraryRefreshTopBarState = LibraryRefreshTopBarState(),
    onSourceConnectivityClick: () -> Unit,
    // Null where the rail shows: the bar has no menu button then.
    onDrawerClick: (() -> Unit)?,
    onSearchQueryChanged: (String) -> Unit,
    // The field is the door to the search panel; it reports where it is, for the panel to open out of.
    onSearchFieldClick: () -> Unit = {},
    onSearchFieldBounds: (Rect) -> Unit = {},
    onRefreshClick: () -> Unit = {},
    downloadsButtonState: DownloadsButtonState,
    onDownloadsClick: () -> Unit,
    onDownloadSelectionModeChanged: (Boolean) -> Unit = {},
    onSelectAllDownloadItems: () -> Unit = {},
    // Picking books for a list: its name, and Done.
    addingToList: String? = null,
    onDoneAdding: () -> Unit = {},
    onImportLocalFileClick: () -> Unit,
    onLeaveSeries: () -> Unit,
    // Whether the grid has scrolled under the bar.
    scrolled: Boolean = false,
    // The "•••" menu's long-press tip, until the first selection; only server sources select.
    showSelectionTip: Boolean = false,
    onSourceClick: (() -> Unit)? = null,
) {
    val selecting = downloadSelectionState.isSelectionMode
    val fold = libraryFoldTools()
    LibraryTopBarEffects(searchQuery, libraryStandsOnColour(), onSearchQueryChanged)
    if (!libraryHomeIsThere()) return
    val onSheet = libraryListHoldsBar()
    val openSources = onSourceClick ?: onDrawerClick
    val rail = openSources == null
    val actions = @Composable { ink: Color?, inSeries: Boolean ->
        BrowseBarActions(
            // One button of a series downloads what is left, and leads to the queue while it does.
            downloadsButtonState.takeUnless { inSeries }, onDownloadsClick,
            onImportLocalFileClick, refreshState.action(onRefreshClick), showSelectionTip && selectedSource != SourceType.LOCAL,
            downloadSelectionState.canStartSelection, onDownloadSelectionModeChanged, ink,
        )
    }
    val picked = @Composable { ink: Color? ->
        LibrarySelectionTopBar(
            selectedCount = downloadSelectionState.selectedCount, selectableCount = downloadSelectionState.selectableCount,
            onClose = { onDownloadSelectionModeChanged(false) }, onSelectAll = onSelectAllDownloadItems,
            addingTo = addingToList, onDoneAdding = onDoneAdding, onSearchToAdd = onSearchFieldClick,
            modifier = Modifier.fillMaxWidth(), ink = ink,
        )
    }
    // Keep the grid in place through Offline → Checking → Online, and a selection, on a wide tablet.
    val joined = (rail || fold != null || onSheet) && bindTabletLibraryTools(
        source = selectedSource,
        status = { SourceConnectivityBadge(selectedSource, sourceConnectivity, onSourceConnectivityClick, wide = true) },
        onSearch = onSearchFieldClick, onBounds = onSearchFieldBounds,
        selection = LibrarySelectionTools(
            downloadSelectionState.selectedCount, downloadSelectionState.selectableCount,
            { onDownloadSelectionModeChanged(false) }, onSelectAllDownloadItems, addingToList, onDoneAdding,
        ).takeIf { selecting },
        back = { LoopIconButton(LoopIcons.Left, "Back to source library", onLeaveSeries) },
        searchLabel = "Search ${contextTitle ?: selectedSource.displayName()}",
        field = if (searchQuery.isBlank()) null else {
            {
                SearchFieldOnSheet(searchQuery, contextTitle != null, onSearchQueryChanged, onSearchFieldClick, onSearchFieldBounds)
            }
        },
        name = { SourceOnSheet(selectedSource, sourceConnectivity, openSources, onSourceConnectivityClick) },
    ) { inSeries -> actions(null, inSeries) }
    LibraryBarSwap(fold.takeUnless { onSheet }, picked = selecting && onSheet, { LibraryBarOnSheet { picked(null) } }) { books ->
        LibraryPileBar(
            books, selecting, selectedSource, sourceConnectivity, searchQuery, onSourceConnectivityClick,
            onOpenSources = openSources, onSearchQueryChanged, onSearchFieldClick, onSearchFieldBounds,
            selectionBar = { picked(LocalLoopColors.current.coverInk) },
            actions = { actions(LocalLoopColors.current.coverInk, false) },
        )
    }
    if (fold == null && !joined && !onSheet) {
        SelectableBar(selecting, scrolled, picked) {
            LibraryBrowseBar(
                selectedSource, sourceConnectivity, searchQuery, contextTitle, scrolled,
                onSourceConnectivityClick, onDrawerClick, onSourceClick, onSearchQueryChanged,
                onSearchFieldClick, onSearchFieldBounds, onLeaveSeries, { actions(it, contextTitle != null) },
            )
        }
    }
}

/** The selection bar fades in over the search bar and back, with the bar's color. */
@Composable
private fun SelectableBar(
    selecting: Boolean,
    scrolled: Boolean,
    picked: @Composable (ink: Color?) -> Unit,
    content: @Composable () -> Unit,
) {
    ThemedTopBarContainer(
        surfaceVisible = scrolled || selecting,
        containerColor = if (selecting) UnifiedReaderThemeTokens.colors.surfaceSelected else null,
    ) {
        AnimatedContent(
            targetState = selecting,
            transitionSpec = { fadeIn(AppMotion.effects()) togetherWith fadeOut(AppMotion.effects()) },
            contentAlignment = Alignment.Center,
            label = "libraryTopBarSelection",
        ) { showSelectionBar -> if (showSelectionBar) picked(null) else content() }
    }
}

@Composable
private fun LibraryBrowseBar(
    selectedSource: SourceType,
    sourceConnectivity: SourceConnectivityState,
    searchQuery: String,
    contextTitle: String?,
    scrolled: Boolean,
    onSourceConnectivityClick: () -> Unit,
    onDrawerClick: (() -> Unit)?,
    onSourceClick: (() -> Unit)?,
    onSearchQueryChanged: (String) -> Unit,
    onSearchFieldClick: () -> Unit,
    onSearchFieldBounds: (Rect) -> Unit,
    onLeaveSeries: () -> Unit,
    actions: @Composable (ink: Color?) -> Unit,
) {
    val home = contextTitle == null && searchQuery.isBlank()
    // A library without books has no pile to stand on, and still switches to another one here. Scrolling down hides
    // the dock and its Search, so the scrolled bar has one.
    if (home && onSourceClick != null) {
        SourceControls(
            selectedSource, sourceConnectivity, onSourceConnectivityClick, onSourceClick, actions, scrolled,
            search = {
                if (scrolled) {
                    LoopIconButton(
                        LoopIcons.ToolbarSearch, "Search ${selectedSource.displayName()}", onSearchFieldClick,
                        modifier = Modifier.testTag(LibraryBrowseTopBarSearchFieldTag)
                            .onGloballyPositioned { onSearchFieldBounds(it.boundsInWindow()) },
                        style = LoopIconStyle.Plain, iconSize = 21.dp,
                    )
                }
            },
        )
        return
    }
    // The field is centred on the bar, so it shares one centre with the page under it.
    AppTopBarCentredRow(
        modifier = Modifier.fillMaxWidth(),
        leading = {
            LibraryLeadingAction(contextTitle, onLeaveSeries, onDrawerClick)
        },
        trailing = { actions(null) },
    ) {
        LibraryBrowseTopBarSearchField(
            query = searchQuery,
            onQueryChanged = onSearchQueryChanged,
            placeholder = if (contextTitle == null) "Search" else "Title or number",
            trailingContent = if (searchQuery.isEmpty()) {
                { SourceConnectivityBadge(selectedSource, sourceConnectivity, onSourceConnectivityClick) }
            } else null,
            onClick = onSearchFieldClick,
            modifier = Modifier.onGloballyPositioned { coordinates ->
                onSearchFieldBounds(coordinates.boundsInWindow())
            },
        )
    }
}

@Composable
private fun LibraryLeadingAction(contextTitle: String?, onLeaveSeries: () -> Unit, onDrawerClick: (() -> Unit)?) {
    when {
        contextTitle != null -> LoopIconButton(LoopIcons.Left, "Back to source library", onLeaveSeries)
        onDrawerClick != null -> DrawerMenuButton(onClick = onDrawerClick)
    }
}

@Composable
private fun BrowseBarActions(
    downloads: DownloadsButtonState?,
    onDownloads: () -> Unit,
    onImport: () -> Unit,
    refresh: LibraryRefreshAction?,
    showTip: Boolean,
    canStartSelection: Boolean,
    select: (Boolean) -> Unit,
    ink: Color?,
) {
    val tint = ink ?: LocalLoopColors.current.onBackground
    val style = if (ink == null) LoopIconStyle.Raised else LoopIconStyle.Reading
    Row(verticalAlignment = Alignment.CenterVertically) {
        if (downloads != null) DownloadsToolbarButton(state = downloads, onClick = onDownloads, tint = tint, style = style)
        LibraryTopBarMoreMenu(
            onImportFile = onImport, refresh = refresh, showSelectionTip = showTip, ink = tint, style = style,
            onSelect = if (canStartSelection) ({ select(true) }) else null,
        )
    }
}

private fun LibraryRefreshTopBarState.action(refresh: () -> Unit) =
    if (isVisible) LibraryRefreshAction(enabled = isEnabled, refreshing = isRefreshing, onRefresh = refresh) else null

data class LibraryDownloadSelectionTopBarState(
    val isSelectionMode: Boolean = false,
    val selectedCount: Int = 0,
    val selectableCount: Int = 0,
    val canStartSelection: Boolean = selectableCount > 0,
)

data class LibraryRefreshTopBarState(
    val isVisible: Boolean = false,
    val isEnabled: Boolean = false,
    val isRefreshing: Boolean = false,
)

/**
 * A server's connection inside the search field: "Offline" (a tap retries) or "Checking". Online
 * is the normal case and shows nothing; Local has no connection.
 */
@Composable
internal fun SourceConnectivityBadge(
    sourceType: SourceType,
    state: SourceConnectivityState,
    onClick: (() -> Unit)?,
    ink: Color? = null,
    wide: Boolean = false,
) {
    if (sourceType == SourceType.LOCAL) return
    val offline = when (state) {
        SourceConnectivityState.Offline -> true
        SourceConnectivityState.Checking -> false
        SourceConnectivityState.Online,
        SourceConnectivityState.Unknown -> return
    }
    // Offline is a state, not an error: a dot and a word like Checking (design system, AppStatusPill).
    AppStatusPill(
        label = when {
            !offline -> "Checking"
            wide -> "Offline · Retry"
            else -> "Offline"
        },
        tone = AppStatusTone.Neutral,
        ink = ink,
        modifier = Modifier
            .padding(start = if (ink == null) 0.dp else AppLayout.headingGap, end = AppLayout.headingGap)
            .then(if (offline && onClick != null) Modifier.clickable(onClickLabel = "Retry connection", onClick = onClick) else Modifier)
            .semantics {
                contentDescription = if (offline) {
                    "${sourceType.displayName()} connection is offline. Downloaded and cached content only. Retry connection."
                } else {
                    "${sourceType.displayName()} connection is checking"
                }
            },
    )
}

@Composable
private fun SourceControls(
    source: SourceType,
    connectivity: SourceConnectivityState,
    retry: () -> Unit,
    open: () -> Unit,
    actions: @Composable (ink: Color?) -> Unit,
    scrolled: Boolean,
    search: @Composable () -> Unit,
) {
    val ink = LocalLoopColors.current.onBackground
    // The bar already sits on appGutter(). Only the glass needs the extra inset inside it.
    val row = if (!scrolled && currentAppWindowWidth() == AppWindowWidth.Compact) {
        Modifier.appRowReach(AppTopBarDefaults.contentPadding)
    } else Modifier
    Row(row.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        // The buttons keep their room: the status loses its word first, then the name shortens.
        Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically) {
            ReadingSource(source, ink, open)
            SourceConnectivityBadge(source, connectivity, retry, ink)
        }
        search()
        actions(null)
    }
}

@Composable
private fun LibraryTopBarEffects(searchQuery: String, onColour: Boolean, onSearchQueryChanged: (String) -> Unit) {
    StatusIconsOver(colour = libraryClockIsWhite(onColour))
    val focusManager = LocalFocusManager.current
    // Back clears a query before it leaves the screen.
    BackHandler(enabled = searchQuery.isNotBlank()) {
        onSearchQueryChanged("")
        focusManager.clearFocus()
    }
}
