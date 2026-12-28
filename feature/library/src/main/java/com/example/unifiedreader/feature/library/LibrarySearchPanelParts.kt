package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.appGutter
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.material3.Icon
import com.example.unifiedreader.ui.components.LoopEmptyMessage
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal fun LazyListScope.searchTags(
    suggestions: List<LibrarySearchTagSuggestion>,
    covers: LibraryFilterCovers?,
    onFilterByTag: (LibraryBrowseChip) -> Unit,
) {
    item(key = "tags") { SearchLabel("Filter by") }
    item(key = "pills") {
        LazyRow(
            contentPadding = PaddingValues(horizontal = appGutter()),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            items(suggestions) { tag -> LibrarySearchTagRow(tag, covers, onFilterByTag) }
        }
    }
}

@Composable
internal fun SearchLabel(text: String, count: Int? = null) {
    AppSectionHeading(
        text = text, count = count?.let(::formatCount),
        modifier = Modifier.padding(horizontal = appGutter(), vertical = AppLayout.headingGap),
    )
}

/** The field names the series. Each result names the issue. */
internal fun searchResultTitle(item: ReadableItem, inSeries: Boolean): String =
    if (inSeries) itemSeriesBrowsePrimaryText(item) else itemPrimaryText(item)

@Composable
internal fun LibrarySearchEmpty(inSeries: Boolean, onClear: () -> Unit) {
    LoopEmptyMessage(
        title = "No matches", body = if (inSeries) "Try a title or number." else "Try part of a name or a genre.",
        modifier = Modifier.fillMaxWidth().padding(horizontal = appGutter(), vertical = AppLayout.sectionGap),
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
        modifier = Modifier.padding(horizontal = appGutter(), vertical = AppLayout.gridGap),
    )
}

/** The last scrolling row, including when the keyboard is hidden. */
@Composable
internal fun LibrarySearchShowAll(count: Int, inSeries: Boolean, onClick: () -> Unit) {
    val all = "Show all ${formatCount(count)}"
    AppTextButton(
        onClick = onClick,
        colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
        contentPadding = PaddingValues(horizontal = appGutter(), vertical = AppLayout.gridGap),
    ) {
        Text(if (inSeries) all else "$all in All books", Modifier.weight(1f, fill = false))
        Icon(LoopIcons.Next, null, Modifier.padding(start = AppLayout.headingGap))
    }
}

internal fun recentLibraryTitles(
    items: List<ReadableItem>,
    source: SourceType,
    progress: Map<String, ItemProgressSummary>,
    limit: Int = PhoneRecentLimit,
    checkActive: () -> Unit = {},
): List<ReadableItem> {
    val recent = ArrayList<ReadableItem>(limit)
    val times = LongArray(limit)
    for (item in items) {
        checkActive()
        if (item.sourceType != source) continue
        val time = progress[item.id]?.lastReadAtEpochMillis ?: 0L
        // Strictly newer only: equal timestamps keep catalog order, even at the cutoff.
        if (time > times.last()) {
            var slot = recent.size.coerceAtMost(limit - 1)
            while (slot > 0 && time > times[slot - 1]) {
                times[slot] = times[slot - 1]
                slot--
            }
            if (recent.size == limit) recent.removeAt(recent.lastIndex)
            recent.add(slot, item)
            times[slot] = time
        }
    }
    return recent
}

internal const val PhoneRecentLimit = 6
internal const val TabletRecentLimit = 7
