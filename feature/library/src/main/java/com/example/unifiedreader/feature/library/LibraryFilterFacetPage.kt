package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppTextButton

/**
 * One long facet (Author, Series, ...) as a page inside the filter sheet: a search field, the
 * picks pinned under "Selected", then the remaining values with book counts and available covers.
 */
@Composable
internal fun LibraryFilterFacetPage(
    panel: LibraryFilterPanel,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onBack: () -> Unit,
    // A letter grid's letter: the page opens scrolled to that letter's group.
    initialLetter: String? = null,
    covers: LibraryFilterSeriesCovers? = null,
) {
    var query by rememberSaveable(panel) { mutableStateOf("") }
    val groups = remember(panel, filterState, filterFacets, libraryTitlesById, query) {
        libraryFacetPageGroups(panel, filterState, filterFacets, libraryTitlesById, query)
    }
    val valueCount = remember(panel, filterState, filterFacets) {
        libraryFacetValueCount(panel, filterState, filterFacets)
    }
    Column(modifier = Modifier.fillMaxWidth()) {
        FacetHeader(
            panel, filterState, valueCount, query, onQueryChange = { query = it },
            onFilterStateChanged = onFilterStateChanged, onBack = onBack,
        )
        val listState = rememberLazyListState()
        LaunchedEffect(panel, initialLetter) {
            val letter = initialLetter ?: return@LaunchedEffect
            val index = libraryFacetPageLetterIndex(groups, letter) ?: return@LaunchedEffect
            listState.scrollToItem(index)
        }
        LazyColumn(
            state = listState,
            modifier = Modifier.weight(1f, fill = false),
        ) {
            // A lazy list keeps its first visible item in place when items arrive above it. At the
            // top that item is this spacer, so a value picked there shows up under "Selected"
            // instead of landing above the screen.
            item(key = "top") { Spacer(modifier = Modifier.height(4.dp)) }
            if (groups.isEmpty()) {
                item(key = "empty") {
                    Text(
                        text = "No matches",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = 20.dp, vertical = 16.dp),
                    )
                }
            }
            groups.forEach { group ->
                item(key = "group:${group.title}") {
                    if (group.title == "Selected" || valueCount > 20) AppSheetLabel(
                        text = group.title,
                        modifier = Modifier.animateItem(),
                    )
                }
                items(group.values, key = { value -> "value:${value.value}" }) { value ->
                    FacetValueRow(
                        value = value,
                        panel = panel,
                        covers = covers,
                        onToggle = { onFilterStateChanged(filterState.toggling(panel, value.value)) },
                        modifier = Modifier.animateItem(),
                    )
                }
            }
        }
    }
}

@Composable
private fun FacetHeader(
    panel: LibraryFilterPanel,
    filterState: LibraryFilterState,
    valueCount: Int,
    query: String,
    onQueryChange: (String) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onBack: () -> Unit,
) {
    Column {
        AppPanelHeader(
            title = panel.label,
            onBack = onBack,
            backContentDescription = "Back to filters",
        ) {
            if (filterState.selectedValues(panel).isNotEmpty()) {
                AppTextButton(onClick = { onFilterStateChanged(filterState.clearing(panel)) }) {
                    Text(text = "Clear", fontWeight = FontWeight.SemiBold)
                }
            }
        }
        AppSearchField(
            query = query,
            onQueryChange = onQueryChange,
            placeholder = "Search $valueCount ${panel.pluralLabel}",
            height = FacetSearchFieldHeight,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = AppLayout.inset, vertical = 6.dp),
        )
    }
}

/** A value on a facet page: its name, how many books it has, and a round check. */
@Composable
private fun FacetValueRow(
    value: LibraryFacetPageValue,
    panel: LibraryFilterPanel,
    covers: LibraryFilterSeriesCovers?,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = LibraryFilterSheetRowHeight)
                .toggleable(value = value.selected, role = Role.Checkbox, onValueChange = { onToggle() })
                .padding(start = 20.dp, end = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (covers != null) {
                val item = when (panel) {
                    LibraryFilterPanel.Genre -> covers.genreCover(value.label)
                    LibraryFilterPanel.Series -> covers.booksOf(value.label).firstOrNull()
                    LibraryFilterPanel.SetIn, LibraryFilterPanel.When, LibraryFilterPanel.Tag -> covers.tagCover(value.label)
                    else -> null
                }
                if (item != null) covers.cover(item, Modifier.width(28.dp).height(42.dp))
            }
            Text(
                text = value.label,
                color = if (value.selected) LocalLoopColors.current.action else LocalLoopColors.current.onBackground,
                fontWeight = FontWeight.SemiBold,
                style = MaterialTheme.typography.bodyLarge.copy(fontSize = 15.sp),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            value.count?.let { count ->
                Text(
                    text = if (count == 1) "1 book" else "$count books",
                    style = MaterialTheme.typography.labelMedium.copy(
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        fontFeatureSettings = "tnum",
                    ),
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            AppRoundCheck(checked = value.selected)
        }
    }
}

private val FacetSearchFieldHeight = 42.dp


/**
 * The lazy list index of [letter]'s group label on a facet page: the top spacer, then each group's label
 * and values in turn. Null when the page has no group for it.
 */
internal fun libraryFacetPageLetterIndex(groups: List<LibraryFacetPageGroup>, letter: String): Int? {
    var index = 1
    groups.forEach { group ->
        if (group.title == letter) return index
        index += 1 + group.values.size
    }
    return null
}
