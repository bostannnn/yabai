package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.feature.library.tags.bookCountLabel
import com.example.unifiedreader.ui.components.AppCheckRow
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopEmptyMessage
import com.example.unifiedreader.ui.components.LoopJacketDefaults
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import kotlinx.coroutines.launch

/**
 * One long list (Genre, Author, Series, ...) as a page inside Filters: a search field, the picks pinned under
 * "Selected", then every other value with its covers and books, by letter once there are many. Set in and When open in
 * the order that says most, by size and in time; a search lists them like the others.
 */
@Composable
internal fun LibraryFilterFacetPage(
    panel: LibraryFilterPanel,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onBack: () -> Unit,
    onClose: () -> Unit,
    covers: LibraryFilterCovers? = null,
) {
    var query by rememberSaveable(panel) { mutableStateOf("") }
    val groups = remember(panel, filterState, filterFacets, libraryTitlesById, query) {
        libraryFacetPageGroups(panel, filterState, filterFacets, libraryTitlesById, query)
    }
    val lettered = remember(panel, filterState, filterFacets) { libraryFacetValueCount(panel, filterState, filterFacets) > LetteredFrom }
    val listState = rememberLazyListState()
    Column(modifier = Modifier.fillMaxWidth()) {
        FacetHeader(panel, filterState, onFilterStateChanged, onBack, onClose)
        AppSearchField(
            query = query,
            onQueryChange = { query = it },
            placeholder = panel.findPrompt,
            modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
        )
        val ownOrder = query.isBlank() && (panel == LibraryFilterPanel.SetIn || panel == LibraryFilterPanel.When)
        val rail = lettered && query.isBlank() && !ownOrder
        Row(Modifier.weight(1f, fill = false)) {
            LazyColumn(state = listState, modifier = Modifier.weight(1f)) {
                // A lazy list keeps its first visible item in place when items arrive above it. At the
                // top that item is this spacer, so a value picked there shows up under "Selected"
                // instead of landing above the screen.
                item(key = "top") { Spacer(modifier = Modifier.height(AppLayout.headingGap)) }
                when {
                    groups.isEmpty() -> item(key = "empty") { NoFacetMatches { query = "" } }
                    ownOrder && panel == LibraryFilterPanel.SetIn -> places(filterState, filterFacets, onFilterStateChanged)
                    ownOrder -> item(key = "timeline") {
                        LibraryFilterTimeline(
                            filterState, filterFacets, onFilterStateChanged, Modifier.padding(horizontal = AppLayout.inset),
                        )
                    }
                    else -> groups.forEach { group ->
                        facetLabel(group, lettered)
                        facetValues(
                            group, panel, covers, endInset = if (rail) AppLayout.headingGap else AppLayout.inset,
                        ) { value -> onFilterStateChanged(filterState.toggling(panel, value.value)) }
                    }
                }
                item(key = "end") { Spacer(modifier = Modifier.height(AppLayout.headingGap)) }
            }
            if (rail) FacetLetters(groups, listState)
        }
    }
}

@Composable
private fun FacetHeader(
    panel: LibraryFilterPanel,
    filterState: LibraryFilterState,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onBack: () -> Unit,
    onClose: () -> Unit,
) {
    AppPanelHeader(
        title = panel.label, onBack = onBack, backContentDescription = "Back to filters",
        onClose = onClose, closeContentDescription = "Close filters",
    ) {
        if (filterState.selectedValues(panel).isNotEmpty()) {
            AppTextButton(onClick = { onFilterStateChanged(filterState.clearing(panel)) }) { Text("Clear") }
        }
    }
}

private fun LazyListScope.places(
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
) {
    val rows = libraryFilterPlaceRows(state, facets, limit = Int.MAX_VALUE)
    val biggest = rows.maxOfOrNull { it.count ?: 0 } ?: 0
    items(rows, key = { row -> "place:${row.city}:${row.value}" }) { row ->
        LibraryFilterPlaceRow(
            row, biggest, onToggle = { onFilterStateChanged(state.toggling(LibraryFilterPanel.SetIn, row.value)) },
            modifier = Modifier.animateItem().padding(horizontal = AppLayout.inset),
        )
    }
}

private fun LazyListScope.facetLabel(group: LibraryFacetPageGroup, lettered: Boolean) {
    item(key = "group:${group.title}") {
        if (lettered || group.title == SelectedGroupTitle) AppSheetLabel(text = group.title, modifier = Modifier.animateItem())
    }
}

private fun LazyListScope.facetValues(
    group: LibraryFacetPageGroup,
    panel: LibraryFilterPanel,
    covers: LibraryFilterCovers?,
    endInset: Dp,
    onToggle: (LibraryFacetPageValue) -> Unit,
) {
    items(group.values, key = { value -> "value:${value.value}" }) { value ->
        AppCheckRow(
            label = value.label,
            checked = value.selected,
            onClick = { onToggle(value) },
            supporting = when {
                panel == LibraryFilterPanel.Series && covers != null ->
                    libraryFilterSeriesLine(value.count, covers.readCount(value.label, value.count))
                else -> value.count?.let(::bookCountLabel)
            },
            jackets = covers?.let {
                {
                    val key = if (panel == LibraryFilterPanel.Library) value.value else value.label
                    LibraryValueJackets(it, panel, key, LoopJacketDefaults.row)
                }
            },
            modifier = Modifier.animateItem().padding(start = AppLayout.inset, end = endInset),
        )
    }
}

/** The library's own letter rail beside a long list. */
@Composable
private fun FacetLetters(groups: List<LibraryFacetPageGroup>, listState: LazyListState) {
    val scope = rememberCoroutineScope()
    val starts = remember(groups) { libraryFacetLetterStarts(groups) }
    val active by remember(starts, listState) {
        derivedStateOf { starts.entries.lastOrNull { it.value <= listState.firstVisibleItemIndex }?.key }
    }
    AlphabetNavigationRail(
        sections = starts.keys.toList(),
        activeSection = active,
        onSectionSelected = { letter -> starts[letter]?.let { scope.launch { listState.scrollToItem(it) } } },
        modifier = Modifier.padding(vertical = AppLayout.headingGap),
    )
}

@Composable
private fun NoFacetMatches(onClear: () -> Unit) {
    LoopEmptyMessage(
        title = "No matches", body = "Try part of a name.",
        modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.sectionGap),
    ) {
        LoopSecondaryAction("Clear search", onClear)
    }
}

/**
 * Where each letter's label stands in a facet page's list: the spacer at the top, then each group's label and values
 * in turn. The picks at the top are no letter.
 */
internal fun libraryFacetLetterStarts(groups: List<LibraryFacetPageGroup>): Map<String, Int> {
    var index = 1
    return buildMap {
        groups.forEach { group ->
            if (group.title != SelectedGroupTitle) put(group.title, index)
            index += 1 + group.values.size
        }
    }
}

/** From how many values a list is cut by letter. */
private const val LetteredFrom = 20
