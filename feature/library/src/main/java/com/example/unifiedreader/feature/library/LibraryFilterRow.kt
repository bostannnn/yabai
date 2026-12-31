package com.example.unifiedreader.feature.library

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalScaleJacket
import com.example.unifiedreader.ui.components.LoopAppliedFilter
import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.LoopCatalogCommands
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The heading lends its remaining width to the joined Search, Filter and Sort controls. */
@Composable
internal fun LibraryFilterRow(
    heading: LibraryGridHeading? = null,
    series: LibrarySeriesPage? = null,
    download: LibraryPileCommand? = null,
    frame: LibraryListFrame? = null,
    showConnectionStatus: Boolean = true,
    scaleJacket: (@Composable (Modifier) -> Unit)? = null,
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    sortMode: LibrarySortMode,
    sortReversed: Boolean = false,
    gridCellSizeDp: Int,
    fadeReadItems: Boolean,
    showSortControl: Boolean,
    availableSortModes: List<LibrarySortMode> = LibrarySortMode.entries,
    lockedSortLabel: String? = null,
    // null opens the filter sheet at the top; a panel opens it at that section.
    onOpenFilterPanel: (LibraryFilterPanel?) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onSortModeChanged: (LibrarySortMode) -> Unit,
    onGridCellSizeDpChanged: (Int) -> Unit,
    onFadeReadItemsChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    onCoverAsPrintedChanged: ((Boolean) -> Unit)? = null,
) {
    val view = heading?.view ?: LibraryView.All
    val appliedFilters = remember(filterPanels, filterState, libraryTitlesById, view) {
        appliedLibraryFilters(filterState, filterPanels, libraryTitlesById).besides(view)
    }
    val filtersEnabled = remember(filterPanels, filterState, filterFacets, libraryTitlesById) {
        !filterState.isEmpty || filterPanels.any { it.isEnabled(filterState, filterFacets, libraryTitlesById) }
    }
    val commands = @Composable {
        CompositionLocalProvider(LocalScaleJacket provides scaleJacket) {
            val tools = LocalHeader.current?.tools
            LoopCatalogCommands(
                search = tools?.takeUnless { it.isSearching || it.isPicking && frame?.tools?.adding == null }?.searchButton,
                filter = {
                    LibraryFiltersChip(
                        appliedCount = appliedFilters.size, enabled = filtersEnabled,
                        onClick = { onOpenFilterPanel(null) },
                    )
                },
                order = {
                    LibraryBrowseOptionsSelector(
                        series = series,
                        sortMode = sortMode,
                        sortReversed = sortReversed,
                        gridCellSizeDp = gridCellSizeDp,
                        fadeReadItems = fadeReadItems,
                        showSortOptions = showSortControl,
                        availableSortModes = availableSortModes,
                        countSort = heading?.countSort ?: LibrarySortMode.ISSUE_COUNT.label,
                        lockedSortLabel = lockedSortLabel,
                        onSortModeChanged = onSortModeChanged,
                        onGridCellSizeDpChanged = onGridCellSizeDpChanged,
                        onFadeReadItemsChanged = onFadeReadItemsChanged,
                        onCoverAsPrintedChanged = onCoverAsPrintedChanged,
                    )
                },
            )
        }
    }
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        CompositionLocalProvider(LocalSeriesStatus provides series?.status) {
            LibraryHeadingCommands(frame, showConnectionStatus, heading, series, download, onFilterStateChanged, commands)
        }
        if (appliedFilters.isNotEmpty()) {
            // What hangs out of the window beside the pane holds no chips.
            val room = if (frame?.slide == null) Modifier else Modifier.width(frame.commandRoom)
            AppliedFilterChips(appliedFilters, onOpenFilterPanel, onFilterStateChanged, room)
        }
    }
}

@Composable
private fun LibraryHeadingCommands(
    frame: LibraryListFrame?,
    showConnectionStatus: Boolean,
    heading: LibraryGridHeading?,
    series: LibrarySeriesPage?,
    download: LibraryPileCommand?,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    commands: @Composable () -> Unit,
) {
    val tools = frame?.tools
    val onSheet = LocalHeader.current?.tools
    val title = @Composable {
        if (heading != null) {
            val gap = Modifier.padding(end = AppLayout.headingGap)
            if (series != null) SeriesTitle(heading, series, gap) else LibraryViewHeading(heading, onFilterStateChanged, gap)
        }
    }
    if (tools != null) {
        LibraryListCommands(
            frame, tools, showConnectionStatus, commands = commands,
            heading = {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (series != null) tools.back()
                    title()
                }
            },
            actions = {
                val command = download.takeIf { showSeriesDownload(series, tools.isSearching) }
                CompositionLocalProvider(LocalSeriesDownload provides command) {
                    tools.actions(series != null)
                }
            },
        )
    } else if (series != null && heading != null && onSheet != null) {
        PhoneSeriesHeading(series, heading, onSheet, download, commands)
    } else {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { title() }
            commands()
        }
    }
}

internal fun showSeriesDownload(series: LibrarySeriesPage?, isSearching: Boolean): Boolean =
    series != null && !isSearching

/** Filter command with the number of active values. */
@Composable
fun LibraryFiltersChip(
    appliedCount: Int,
    enabled: Boolean,
    onClick: () -> Unit,
    selected: Boolean = false,
) {
    val colors = LocalLoopColors.current
    LoopCatalogCommand(
        expandedMinWidth = 96.dp,
        active = selected,
        enabled = enabled,
        onClick = onClick,
        onClickLabel = if (selected) "Close filters" else "Open filters",
        modifier = Modifier.semantics {
            contentDescription = if (appliedCount > 0) "Filters, $appliedCount applied" else "Filters"
        },
    ) {
        Icon(LoopIcons.CatalogFilter, null, Modifier.size(18.dp), tint = colors.spot)
        val inline = currentAppWindowWidth() == AppWindowWidth.Expanded && appliedCount > 0
        if (!isLibraryCompactWindow()) Text(
            if (inline) "Filter $appliedCount" else "Filter",
            Modifier.clearAndSetSemantics {}, color = colors.onBackground, maxLines = 1,
            fontSize = 14.sp, letterSpacing = (-0.25).sp, fontWeight = FontWeight(680),
        )
        if (appliedCount > 0 && !inline) {
            Text(
                appliedCount.toString(), modifier = Modifier.clearAndSetSemantics {},
                fontWeight = FontWeight.Bold, fontSize = 14.sp, color = colors.spot,
            )
        }
    }
}

@Composable
internal fun AppliedFilterChips(
    filters: List<LibraryAppliedFilter>,
    onOpenFilterPanel: (LibraryFilterPanel?) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier.horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        filters.forEach { filter ->
            LoopAppliedFilter(
                filter.label,
                onEdit = { onOpenFilterPanel(filter.panel) },
                onRemove = { onFilterStateChanged(filter.without) },
            )
        }
    }
}

@Composable
internal fun FilterOverviewSearch(findQuery: String, onFindQueryChanged: (String) -> Unit) {
    AppSearchField(
        query = findQuery,
        onQueryChange = onFindQueryChanged,
        placeholder = if (LocalDensity.current.fontScale > 1.3f) "Search filters" else "Genre, author, place or tag",
        contentDescription = "Search filters by genre, author, place or tag",
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = AppLayout.inset),
    )
}
