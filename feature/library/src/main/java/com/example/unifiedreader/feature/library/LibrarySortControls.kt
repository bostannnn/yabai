package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import com.example.unifiedreader.core.model.LibrarySortMode

internal const val LibraryGridSizeSliderTag = "library-grid-size-slider"
private const val LibraryBrowseSortSectionId = "sort"

@Composable
internal fun LibraryBrowseOptionsSelector(
    sortMode: LibrarySortMode,
    series: LibrarySeriesPage? = null,
    sortReversed: Boolean = false,
    gridCellSizeDp: Int,
    fadeReadItems: Boolean,
    showSortOptions: Boolean,
    availableSortModes: List<LibrarySortMode> = LibrarySortMode.entries,
    lockedSortLabel: String? = null,
    onSortModeChanged: (LibrarySortMode) -> Unit,
    onGridCellSizeDpChanged: (Int) -> Unit,
    onFadeReadItemsChanged: (Boolean) -> Unit,
    onCoverAsPrintedChanged: ((Boolean) -> Unit)? = null,
) {
    val sanitizedGridCellSizeDp = sanitizeLibraryGridCellSizeDp(gridCellSizeDp)
    val seriesOptions = series?.sortOptions()
    val catalogSort = series == null && showSortOptions && lockedSortLabel == null
    LibraryBrowseOptionsMenu(
        catalogCommand = true,
        sortOrder = sortMode.orderDescription(sortReversed).takeIf { catalogSort },
        label = when {
            seriesOptions != null -> seriesOptions.first { it.selected }.label
            lockedSortLabel != null -> "Order"
            showSortOptions -> sortMode.label
            else -> "View"
        },
        selected = sanitizedGridCellSizeDp != defaultLibraryGridCellSizeDp || fadeReadItems ||
            sortChanged(series, showSortOptions, sortMode, sortReversed, lockedSortLabel),
        optionSections = when {
            seriesOptions != null -> listOf(LibraryBrowseOptionSection("series", "Sort by", seriesOptions))
            catalogSort -> listOf(catalogOptions(availableSortModes, sortMode, sortReversed))
            else -> emptyList()
        },
        lockedOption = lockedSortLabel?.let { label ->
            LibraryBrowseLockedOption(
                sectionTitle = "Order",
                label = label,
            )
        },
        gridCellSizeDp = sanitizedGridCellSizeDp,
        fadeReadItems = fadeReadItems,
        onOptionSelected = { _, id ->
            onSortModeChanged(LibrarySortMode.valueOf(id))
        },
        onGridCellSizeDpChanged = onGridCellSizeDpChanged,
        onFadeReadItemsChanged = onFadeReadItemsChanged,
        onCoverAsPrintedChanged = onCoverAsPrintedChanged,
    )
}

private fun sortChanged(
    series: LibrarySeriesPage?,
    showSort: Boolean,
    mode: LibrarySortMode,
    reversed: Boolean,
    locked: String?,
): Boolean = when {
    series != null -> !series.unreadFirst
    locked != null -> true
    else -> showSort && (mode != defaultLibrarySortMode || reversed)
}

private fun catalogOptions(
    modes: List<LibrarySortMode>,
    selected: LibrarySortMode,
    reversed: Boolean,
) = LibraryBrowseOptionSection(
    id = LibraryBrowseSortSectionId,
    title = "Sort by",
    options = modes.map { mode ->
        LibraryBrowseOption(
            id = mode.name,
            label = mode.label,
            selected = mode == selected,
            order = mode.orderDescription(reversed).takeIf { mode == selected },
        )
    },
)
