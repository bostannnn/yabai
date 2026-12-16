package com.example.unifiedreader.feature.library

import androidx.compose.animation.animateContentSize
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.components.AppLayout
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.CompositionLocalProvider
import com.example.unifiedreader.ui.components.LocalJoinedChips
import com.example.unifiedreader.ui.components.LocalScaleJacket
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick as describeClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.ui.components.AppBadge
import com.example.unifiedreader.ui.components.LoopAppliedFilter
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppChipDefaults
import com.example.unifiedreader.ui.components.AppIcons

/** Keep Filters and Sort together, wrapping below the heading when both controls no longer fit. */
@Composable
internal fun LibraryFilterRow(
    heading: LibraryGridHeading? = null,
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
                AppSectionHeading(text = heading.title, count = heading.count, modifier = Modifier.padding(end = 12.dp))
            }
            val joined = heading != null
            FilterAndSortGroup(joined, scaleJacket) {
                LibraryFiltersChip(
                    appliedCount = appliedFilters.size,
                    enabled = filtersEnabled,
                    selected = filtersOpen,
                    onClick = { onOpenFilterPanel(null) },
                )
                if (!joined) Spacer(Modifier.weight(1f))
                FilterAndSortSeparator(joined)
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
    AppChip(
        selected = selected,
        enabled = enabled,
        onClick = onClick,
        modifier = Modifier.semantics {
            role = Role.Button
            describeClick(label = if (selected) "Close filters" else "Open filters", action = null)
            contentDescription = if (appliedCount > 0) "Filters, $appliedCount applied" else "Filters"
        },
        leadingIcon = {
            Icon(
                imageVector = AppIcons.FilterList,
                contentDescription = null,
                modifier = Modifier.size(AppChipDefaults.iconSize),
            )
        },
        label = {
            Row(
                // The chip already announces its label and applied count as one phrase.
                modifier = Modifier.animateContentSize(AppMotion.spatial()).clearAndSetSemantics {},
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(text = "Filters", maxLines = 1)
                if (appliedCount > 0) {
                    AppBadge(
                        shape = CircleShape,
                        color = MaterialTheme.colorScheme.primary,
                    ) {
                        Box(
                            modifier = Modifier
                                .defaultMinSize(minWidth = 20.dp, minHeight = 20.dp)
                                .padding(horizontal = 4.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                text = appliedCount.toString(),
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.SemiBold,
                                ),
                                textAlign = TextAlign.Center,
                            )
                        }
                    }
                }
            }
        },
    )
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

@Composable
private fun FilterAndSortGroup(
    joined: Boolean,
    scaleJacket: (@Composable (Modifier) -> Unit)?,
    content: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit,
) {
    // Scroll both controls together for exceptionally long labels. A weighted Filters chip can shrink to zero.
    val surface = if (joined) {
        Modifier.background(LocalLoopColors.current.raised, CircleShape).horizontalScroll(rememberScrollState())
    } else {
        Modifier.fillMaxWidth()
    }
    CompositionLocalProvider(LocalJoinedChips provides joined, LocalScaleJacket provides scaleJacket) {
        Row(surface, verticalAlignment = Alignment.CenterVertically, content = content)
    }
}

@Composable
private fun FilterAndSortSeparator(joined: Boolean) {
    if (joined) {
        Spacer(Modifier.width(1.dp).height(18.dp).background(LocalLoopColors.current.hair))
    } else {
        Spacer(modifier = Modifier.width(AppLayout.headingGap))
    }
}
