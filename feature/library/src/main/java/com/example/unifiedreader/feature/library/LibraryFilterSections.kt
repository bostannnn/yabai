package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.selected
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.buildLibraryTagFilterFacets
import com.example.unifiedreader.core.model.withTagFacets
import com.example.unifiedreader.feature.library.tags.bookCountLabel
import com.example.unifiedreader.ui.components.AppCheckRow
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.LoopEmptyMessage
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.components.LoopJacketDefaults
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * [facets] with Set in, When, About and Mood counted again from [pool] with your tag [sorting]: the
 * library's own facets come without it, so every tag is in About and only Kavita's Locations are
 * places. Unchanged while there is no pool (a series, a list) or the sorting hasn't loaded.
 */
@Composable
internal fun rememberLibraryFilterFacetsWithTags(
    facets: LibraryFilterFacets,
    pool: List<ReadableItem>,
    filters: LibraryFilterState,
    sorting: LibraryTagSorting?,
    readingStatusByItemId: Map<String, LibraryReadingStatus>,
    pageCountByItemId: Map<String, Int>,
    locallyAvailableItemIds: Set<String>,
): LibraryFilterFacets {
    val tagged by produceState<LibraryFilterFacets?>(
        initialValue = null,
        pool,
        filters,
        sorting,
        readingStatusByItemId,
        pageCountByItemId,
        locallyAvailableItemIds,
    ) {
        if (pool.isEmpty() || sorting == null) {
            value = null
            return@produceState
        }
        value = withContext(Dispatchers.Default) {
            buildLibraryTagFilterFacets(
                items = pool,
                filters = filters,
                tagKindOf = sorting::kindOf,
                downloadedRemoteItemIds = locallyAvailableItemIds,
                readingStatusProvider = { item -> readingStatusByItemId[item.id] },
                pageCountProvider = { item -> pageCountByItemId[item.id] },
            )
        }
    }
    val sections = tagged ?: return facets
    return remember(facets, sections) { facets.withTagFacets(sections) }
}

/** Find's matches, grouped under their sections; a tap picks or drops the value. */
@Composable
internal fun LibraryFilterFindResults(
    groups: List<LibraryFilterFindGroup>,
    state: LibraryFilterState,
    covers: LibraryFilterCovers?,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClear: () -> Unit,
) {
    if (groups.isEmpty()) {
        LoopEmptyMessage(
            title = "No matches", body = "Try part of a genre, an author, a place or a tag.",
            modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.sectionGap),
        ) {
            LoopSecondaryAction("Clear search", onClear)
        }
        return
    }
    Column(modifier = Modifier.fillMaxWidth()) {
        groups.forEach { group ->
            AppSheetLabel(text = group.panel.label)
            group.matches.forEach { match ->
                AppCheckRow(
                    label = match.label,
                    checked = match.selected,
                    onClick = { onFilterStateChanged(state.toggling(match.panel, match.value)) },
                    supporting = match.count?.let(::bookCountLabel),
                    found = match.matchStart until match.matchEnd,
                    jackets = covers?.let {
                        {
                            LibraryValueJackets(
                                it, match.panel, if (match.panel == LibraryFilterPanel.Library) match.value else match.label,
                                LoopJacketDefaults.row,
                            )
                        }
                    },
                    modifier = Modifier.padding(horizontal = AppLayout.inset),
                )
            }
        }
    }
}
