package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.LoopEmptyMessage
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.text.NumberFormat

internal fun LazyListScope.searchTags(
    suggestions: List<LibrarySearchTagSuggestion>,
    covers: LibraryFilterCovers?,
    onFilterByTag: (LibraryBrowseChip) -> Unit,
) {
    if (suggestions.isEmpty()) return
    item(key = "tags") { AppSheetLabel(text = "Filter by") }
    itemsIndexed(suggestions.take(ShownTags), key = { _, tag -> "tag:${tag.chip.row}:${tag.chip.value}" }) { index, tag ->
        SearchRowDivider(index)
        LibrarySearchTagRow(tag, covers, onFilterByTag, Modifier.padding(horizontal = AppLayout.inset))
    }
}

/** What the rows are: the books or issues [found], or the last ones read when nothing is typed yet. */
@Composable
internal fun LibrarySearchHeading(found: List<ReadableItem>?, inSeries: Boolean) {
    if (found == null) return AppSheetLabel(text = "Recently read")
    val kind = if (inSeries) librarySeriesKind(found).plural else "Books"
    AppSheetLabel(text = kind, value = NumberFormat.getIntegerInstance().format(found.size))
}

/** Inside a series its name is said above, so an issue is called by its number. */
internal fun searchResultTitle(item: ReadableItem, inSeries: Boolean): String =
    if (inSeries) itemSeriesBrowsePrimaryText(item) else itemPrimaryText(item)

internal fun showAllFooter(count: Int?, inSeries: Boolean, onClick: () -> Unit): (@Composable () -> Unit)? =
    if (count == null || count == 0) null else { { LibrarySearchShowAll(count, inSeries, onClick) } }

// Larger type needs the room of a full-width result row.
internal fun showRecentCovers(searching: Boolean, fontScale: Float) = !searching && fontScale < RecentRowFontScale

/** Between two rows, never over the first: the label above it is space enough. */
@Composable
internal fun SearchRowDivider(index: Int) {
    if (index > 0) AppSheetDivider()
}

@Composable
internal fun LibrarySearchEmpty(onClear: () -> Unit) {
    LoopEmptyMessage(
        title = "No matches", body = "Try part of a name or a genre.",
        modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.sectionGap),
    ) {
        LoopPrimaryAction("Clear search", LoopIcons.Next, onClear)
    }
}

@Composable
internal fun LibrarySearchPanelNote(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyMedium,
        color = LocalLoopColors.current.muted,
        modifier = Modifier.padding(AppLayout.inset),
    )
}

/** The panel's foot: every match as covers, on All books or on the page of the series. */
@Composable
private fun LibrarySearchShowAll(count: Int, inSeries: Boolean, onClick: () -> Unit) {
    val all = "Show all ${NumberFormat.getIntegerInstance().format(count)}"
    LoopPrimaryAction(
        if (inSeries) all else "$all in All books", LoopIcons.Next, onClick,
        modifier = Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap),
    )
}

internal fun recentLibraryTitles(
    items: List<ReadableItem>,
    source: SourceType,
    progress: Map<String, ItemProgressSummary>,
    checkActive: () -> Unit = {},
): List<ReadableItem> {
    val recent = ArrayList<ReadableItem>(RecentTitleLimit)
    val times = LongArray(RecentTitleLimit)
    for (item in items) {
        checkActive()
        if (item.sourceType != source) continue
        val time = progress[item.id]?.lastReadAtEpochMillis ?: 0L
        // Strictly newer only: equal timestamps keep catalog order, even at the cutoff.
        if (time > times.last()) {
            var slot = recent.size.coerceAtMost(RecentTitleLimit - 1)
            while (slot > 0 && time > times[slot - 1]) {
                times[slot] = times[slot - 1]
                slot--
            }
            if (recent.size == RecentTitleLimit) recent.removeAt(recent.lastIndex)
            recent.add(slot, item)
            times[slot] = time
        }
    }
    return recent
}

/** The panel lists this many; Show all has the rest. */
internal const val LibrarySearchPanelMaxRows = 50
private const val RecentTitleLimit = 6

/** The books are what a search is for, so the tags it names keep to a few rows above them. */
private const val ShownTags = 3
private const val RecentRowFontScale = 1.4f
