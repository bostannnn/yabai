package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.feature.library.tags.bookCountLabel
import com.example.unifiedreader.ui.components.AppCheckRow
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppSheetSectionEnd
import com.example.unifiedreader.ui.components.AppTimeline
import com.example.unifiedreader.ui.components.AppTimelineEntry
import com.example.unifiedreader.ui.components.LoopCountBands
import com.example.unifiedreader.ui.components.LoopCountOption
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.followsSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * A section whose values stand in the overview, with their books counted. Reading status needs no label: its five
 * words say what they are. Every section ends the same distance above the next.
 */
@Composable
internal fun LibraryFilterOpenSection(
    panel: LibraryFilterPanel,
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    covers: LibraryFilterCovers?,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onShowAll: () -> Unit,
) {
    val options = remember(panel, state, facets, libraryTitlesById) {
        libraryFilterSectionOptions(panel, state, facets, libraryTitlesById, OpenValueLimit)
    }
    val allCount = remember(panel, state, facets) { libraryFacetValueCount(panel, state, facets) }
    Column(modifier = Modifier.fillMaxWidth()) {
        if (panel == LibraryFilterPanel.ReadingStatus) {
            LoopCountBands(
                options = options.map { LoopCountOption(it.label, it.count, it.selected, it.readingStatus?.glyph) },
                onToggle = { onFilterStateChanged(options[it].toggled) },
                // A band brings its own edge, for the touch and the focus around it.
                modifier = Modifier.padding(horizontal = AppLayout.inset - AppLayout.headingGap)
                    .padding(top = AppLayout.headingGap).followsSheet(),
            )
        } else {
            AppSheetLabel(
                text = panel.label,
                more = "All ${appCount(allCount)}".takeIf { panel.opensAsPage && allCount > options.size },
                onMore = onShowAll,
                modifier = Modifier.followsSheet(),
            )
            if (panel == LibraryFilterPanel.Genre) {
                LibraryGenreGrid(options, covers, onFilterStateChanged)
            } else {
                LibraryFacetButtons(options, onFilterStateChanged)
            }
        }
        // Every choice reaches past what is drawn of it; with this the next label stands where a sheet's sections end.
        Spacer(Modifier.height(AppLayout.headingGap))
    }
}

/** An open section none of whose values is left under the other filters: it keeps its place and says so. */
@Composable
internal fun LibraryFilterNothingSection(panel: LibraryFilterPanel) {
    Column(modifier = Modifier.fillMaxWidth().followsSheet()) {
        AppSheetLabel(text = panel.label)
        Text(
            text = "None with these filters",
            style = MaterialTheme.typography.bodyMedium,
            color = LocalLoopColors.current.muted,
            modifier = Modifier.padding(horizontal = AppLayout.inset),
        )
        AppSheetSectionEnd()
    }
}

/**
 * A longer list as one row that opens its page: what is picked in it by name, or how many values it has. One with
 * nothing left under the other filters stays, and says "None".
 */
@Composable
internal fun LibraryFilterFacetRow(
    panel: LibraryFilterPanel,
    hasChoice: Boolean,
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    onOpen: () -> Unit,
) {
    val picks = remember(panel, state, libraryTitlesById) { libraryFilterRowPicks(panel, state, libraryTitlesById) }
    val all = remember(panel, state, facets) { libraryFacetValueCount(panel, state, facets) }
    val colors = LocalLoopColors.current
    AppSettingsRow(
        title = panel.sectionLabel,
        enabled = hasChoice,
        onClick = onOpen,
        modifier = Modifier.followsSheet(),
        trailing = {
            Text(
                text = when {
                    !hasChoice -> "None"
                    picks != null -> picks
                    all > 0 -> appCount(all)
                    else -> "Any"
                },
                color = if (picks != null) colors.action else colors.muted,
                style = MaterialTheme.typography.labelLarge.copy(fontSize = 14.sp, fontFeatureSettings = "tnum"),
                fontWeight = if (picks != null) FontWeight.Bold else FontWeight.Medium,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.End,
                modifier = Modifier.widthIn(max = RowValueMaxWidth),
            )
        },
    )
}

/** "12 of 41 read", "All 9 read", or the count alone before any is read. */
internal fun libraryFilterSeriesLine(total: Int?, read: Int): String? = when {
    total == null -> null
    read <= 0 -> bookCountLabel(total)
    read >= total -> "All ${appCount(total)} read"
    else -> "${appCount(read)} of ${appCount(total)} read"
}

/** Set in: the places with most books first, with bars that compare them; a picked country's cities under it. */
@Composable
internal fun LibraryFilterPlaceRow(row: LibraryFilterPlaceRow, biggest: Int, onToggle: () -> Unit, modifier: Modifier = Modifier) {
    AppCheckRow(
        label = row.value,
        checked = row.selected,
        supporting = row.count?.let(::bookCountLabel),
        share = if (biggest > 0) (row.count ?: 0).toFloat() / biggest else null,
        indent = row.city,
        onClick = onToggle,
        modifier = modifier,
    )
}

/** When: the piles in time order on one line, the named periods where their years fall. */
@Composable
internal fun LibraryFilterTimeline(
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    modifier: Modifier = Modifier,
) {
    val rows = remember(state, facets) { libraryFilterTimelineRows(state, facets) }
    AppTimeline(
        entries = rows.map { row ->
            AppTimelineEntry(key = row.value, label = row.value, count = row.count, selected = row.selected, period = row.period)
        },
        onToggle = { entry -> onFilterStateChanged(state.toggling(LibraryFilterPanel.When, entry.key)) },
        modifier = modifier,
    )
}

private val RowValueMaxWidth = 200.dp
