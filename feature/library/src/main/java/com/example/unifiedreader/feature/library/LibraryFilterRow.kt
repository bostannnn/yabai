package com.example.unifiedreader.feature.library

import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.AppLayout
import androidx.compose.runtime.CompositionLocalProvider
import com.example.unifiedreader.ui.components.LocalScaleJacket
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.ui.components.AppBadge
import com.example.unifiedreader.ui.components.LoopAppliedFilter
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppChipDefaults
import com.example.unifiedreader.ui.components.AppIcons

/** Keep Filters and Sort together, wrapping below the heading when both controls no longer fit. */
@Composable
internal fun LibraryFilterRow(
    heading: LibraryGridHeading? = null,
    tools: TabletLibraryTools? = null,
    scaleJacket: (@Composable (Modifier) -> Unit)? = null,
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    sortMode: LibrarySortMode,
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
        !filterState.isEmpty || filterPanels.any { panel ->
            panel.isEnabled(filterState = filterState, filterFacets = filterFacets, libraryTitlesById = libraryTitlesById)
        }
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
                    tools?.search?.invoke()
                    LibraryFiltersChip(
                        appliedCount = appliedFilters.size,
                        enabled = filtersEnabled,
                        selected = filtersOpen,
                        onClick = { onOpenFilterPanel(null) },
                    )
                    LibraryBrowseOptionsSelector(
                        sortMode = sortMode,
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
                    tools?.actions?.invoke()
                }
            }
        }
        if (appliedFilters.isNotEmpty()) {
            AppliedFilterChips(appliedFilters, onOpenFilterPanel, onFilterStateChanged)
        }
    }
}


/** "Filters", with a 20 dp accent badge counting the applied values. */
@Composable
fun LibraryFiltersChip(
    appliedCount: Int,
    enabled: Boolean,
    onClick: () -> Unit,
    selected: Boolean = false,
) {
    val colors = LocalLoopColors.current
    LoopCatalogCommand(
        active = selected,
        enabled = enabled,
        onClick = onClick,
        onClickLabel = if (selected) "Close filters" else "Open filters",
        modifier = Modifier.semantics {
            contentDescription = if (appliedCount > 0) "Filters, $appliedCount applied" else "Filters"
        },
    ) {
        Icon(AppIcons.FilterList, null, Modifier.size(AppChipDefaults.iconSize), tint = colors.onBackground)
        Text("Filters", Modifier.clearAndSetSemantics {}, color = colors.onBackground, style = MaterialTheme.typography.labelLarge)
        if (appliedCount > 0) {
            AppBadge(shape = CircleShape, color = colors.action) {
                Text(
                    appliedCount.toString(),
                    modifier = Modifier.defaultMinSize(minWidth = 20.dp, minHeight = 20.dp).clearAndSetSemantics {},
                    style = MaterialTheme.typography.labelMedium,
                    textAlign = TextAlign.Center,
                    color = colors.onAction,
                )
            }
        }
    }
}

@Composable
private fun AppliedFilterChips(
    filters: List<LibraryAppliedFilter>,
    onOpenFilterPanel: (LibraryFilterPanel?) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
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
