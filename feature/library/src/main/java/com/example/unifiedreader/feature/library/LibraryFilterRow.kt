package com.example.unifiedreader.feature.library

import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.LoopCatalogCommands
import com.example.unifiedreader.ui.components.LoopIcons
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.ui.components.AppLayout
import androidx.compose.runtime.CompositionLocalProvider
import com.example.unifiedreader.ui.components.LocalScaleJacket
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.ui.components.AppSearchField
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.ui.components.LoopAppliedFilter
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/** Keep Filters and Sort together, wrapping below the heading when both controls no longer fit. */
@Composable
internal fun LibraryFilterRow(
    heading: LibraryGridHeading? = null,
    tools: TabletLibraryTools? = null,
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
    // The filters are docked open beside the library: the Filters chip shows as selected.
    filtersOpen: Boolean = false,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onSortModeChanged: (LibrarySortMode) -> Unit,
    onGridCellSizeDpChanged: (Int) -> Unit,
    onFadeReadItemsChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    onCoverAsPrintedChanged: ((Boolean) -> Unit)? = null,
) {
    val appliedFilters = remember(filterPanels, filterState, libraryTitlesById) {
        appliedLibraryFilters(filterState, filterPanels, libraryTitlesById)
    }
    val filtersEnabled = remember(filterPanels, filterState, filterFacets, libraryTitlesById) {
        !filterState.isEmpty || filterPanels.any { it.isEnabled(filterState, filterFacets, libraryTitlesById) }
    }
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        FlowRow(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            if (heading != null) {
                AppSectionHeading(
                    text = heading.title, count = heading.count, prominent = true,
                    modifier = Modifier.padding(end = AppLayout.headingGap),
                )
            }
            CompositionLocalProvider(LocalScaleJacket provides scaleJacket) {
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                    verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                    itemVerticalAlignment = Alignment.CenterVertically,
                ) {
                    tools?.search?.invoke(showConnectionStatus)
                    LoopCatalogCommands(
                        filter = {
                            LibraryFiltersChip(
                                appliedCount = appliedFilters.size, enabled = filtersEnabled, selected = filtersOpen,
                                onClick = { onOpenFilterPanel(null) },
                            )
                        },
                        order = {
                            LibraryBrowseOptionsSelector(
                                sortMode = sortMode,
                                sortReversed = sortReversed,
                                gridCellSizeDp = gridCellSizeDp,
                                fadeReadItems = fadeReadItems,
                                showSortOptions = showSortControl,
                                availableSortModes = availableSortModes,
                                lockedSortLabel = lockedSortLabel,
                                onSortModeChanged = onSortModeChanged,
                                onGridCellSizeDpChanged = onGridCellSizeDpChanged,
                                onFadeReadItemsChanged = onFadeReadItemsChanged,
                                onCoverAsPrintedChanged = onCoverAsPrintedChanged,
                            )
                        },
                    )
                    tools?.actions?.invoke()
                }
            }
        }
        if (appliedFilters.isNotEmpty() && !filtersOpen) {
            AppliedFilterChips(appliedFilters, onOpenFilterPanel, onFilterStateChanged)
        }
    }
}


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
        Text(
            if (inline) "Filter $appliedCount" else "Filter",
            Modifier.clearAndSetSemantics {}, color = colors.onBackground,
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
