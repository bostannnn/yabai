package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.librarySearchTagSuggestions
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSearchPanel
import com.example.unifiedreader.ui.components.AppSearchPanelDefaults
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.rememberAppSearchPanelState
import java.text.NumberFormat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** How the library's search panel was left, acted on once it has closed. */
sealed interface LibrarySearchPanelOutcome {
    /** Outside, Back or Close: the search goes back to what it was when the panel opened. */
    data object Cancel : LibrarySearchPanelOutcome

    /** A result was picked: open it. */
    data class Open(val item: ReadableItem) : LibrarySearchPanelOutcome

    /** Show all: the search stays on All books, as covers. */
    data object ShowAll : LibrarySearchPanelOutcome

    /** A tag the words name becomes a filter on All books, and the search makes way. */
    data class FilterByTag(val chip: LibraryBrowseChip) : LibrarySearchPanelOutcome
}

/**
 * The library's search sheet (AppSearchPanel): the tags the
 * words name, then the books that match, and Show all at the foot. It opens out of the bar's field
 * ([anchor]) and is left through [onClosed], once its exit has played. While books are picked for a
 * list ([LocalLibraryListSelection]) a result is picked instead of opened, and the panel stays.
 */
@Composable
fun LibrarySearchPanel(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    // The books the search finds in the whole source, whatever the library's filters hide.
    results: List<ReadableItem>,
    selectedSource: SourceType,
    // The source's books, for the tags the words name; empty where tags don't apply (a series).
    tagPool: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    locallyAvailableItemIds: Set<String>,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onClosed: (LibrarySearchPanelOutcome) -> Unit,
    anchor: Rect? = null,
    // False while [results] still belong to the words before these: they show, but the search key waits.
    resultsAreCurrent: Boolean = true,
) {
    val picks = LocalLibraryListSelection.current
    val panelState = rememberAppSearchPanelState()
    fun leave(next: LibrarySearchPanelOutcome) {
        panelState.dismiss { onClosed(next) }
    }
    fun open(item: ReadableItem) {
        if (picks != null) picks.toggle(item) else leave(LibrarySearchPanelOutcome.Open(item))
    }
    val searching = query.isNotBlank()
    val tagSuggestions = searchSuggestions(query, tagPool, selectedSource)
    val shown = remember(searching, results, selectedSource, progressByItemId) {
        if (searching) results.take(LibrarySearchPanelMaxRows)
        else recentLibraryTitles(results, selectedSource, progressByItemId)
    }
    val showCovers = picks == null && showRecentCovers(searching, LocalDensity.current.fontScale)
    val listState = rememberLazyListState()
    // New words start the list from the top, where the best match is.
    LaunchedEffect(query) { listState.scrollToItem(0) }
    AppSearchPanel(
        query = query,
        onQueryChange = onQueryChange,
        placeholder = placeholder,
        onDismissRequest = { onClosed(LibrarySearchPanelOutcome.Cancel) },
        anchor = anchor,
        state = panelState,
        listState = listState,
        onSearch = { shown.firstOrNull().takeIf { searching && resultsAreCurrent }?.let(::open) },
        footer = showAllFooter(results.size.takeIf { searching && picks == null }) { leave(LibrarySearchPanelOutcome.ShowAll) },
    ) {
        if (!searching && shown.isEmpty()) {
            item(key = "hint") { LibrarySearchPanelNote("Titles, authors, series, tags and the words of a description") }
            return@AppSearchPanel
        }
        if (tagSuggestions.isNotEmpty()) {
            item(key = "tags") {
                LibrarySearchTagStrip(
                    suggestions = tagSuggestions,
                    onFilterByTag = { chip -> leave(LibrarySearchPanelOutcome.FilterByTag(chip)) },
                    modifier = Modifier.padding(start = AppLayout.inset, end = AppLayout.inset, top = AppLayout.headingGap),
                )
            }
        }
        if (shown.isEmpty()) {
            if (resultsAreCurrent) item(key = "none") { LibrarySearchEmpty { onQueryChange("") } }
            return@AppSearchPanel
        }
        item(key = "books") { LibrarySearchHeading(results.size.takeIf { searching }) }
        if (showCovers) {
            item(key = "recentCovers") {
                RecentSearchCovers(shown, progressByItemId, locallyAvailableItemIds, coverImageUrlProvider, ::open)
            }
            return@AppSearchPanel
        }
        items(items = shown, key = { item -> item.id }) { item ->
            LibrarySearchResultRow(
                item = item,
                title = itemPrimaryText(item),
                query = query,
                progress = progressByItemId[item.id],
                isDownloaded = item.id in locallyAvailableItemIds,
                picked = picks?.isSelected(item.id),
                coverImageUrlProvider = coverImageUrlProvider,
                onClick = { open(item) },
                modifier = Modifier.padding(horizontal = AppSearchPanelDefaults.rowMargin),
                contentPadding = AppSearchPanelDefaults.rowPadding,
            )
        }
        item(key = "end") { Spacer(Modifier.height(AppSearchPanelDefaults.listBottom)) }
    }
}

/** What the rows are: the books found ([count]), or the last ones read when nothing is typed yet. */
@Composable
private fun LibrarySearchHeading(count: Int?) {
    if (count == null) AppSheetLabel(text = "Recently read")
    else AppSheetLabel(text = "Books", value = NumberFormat.getIntegerInstance().format(count))
}

private fun showAllFooter(count: Int?, onClick: () -> Unit): (@Composable () -> Unit)? =
    if (count == null || count == 0) null else { { LibrarySearchShowAll(count = count, onClick = onClick) } }

// Larger type needs the room of a full-width result row.
private fun showRecentCovers(searching: Boolean, fontScale: Float) = !searching && fontScale < RecentRowFontScale

@Composable
private fun searchSuggestions(
    query: String,
    tagPool: List<ReadableItem>,
    selectedSource: SourceType,
): List<LibrarySearchTagSuggestion> {
    val tagSorting = LocalLibraryTagSorting.current.sortingFor(selectedSource) ?: LibraryTagSorting()
    val tagSuggestions by produceState(emptyList<LibrarySearchTagSuggestion>(), query, tagPool, tagSorting) {
        value = if (query.isBlank() || tagPool.isEmpty()) {
            emptyList()
        } else {
            withContext(Dispatchers.Default) { librarySearchTagSuggestions(tagPool, query, tagSorting) }
        }
    }
    return if (query.isBlank()) emptyList() else tagSuggestions
}

@Composable
private fun LibrarySearchEmpty(onClear: () -> Unit) {
    AppSheetLabel(text = "Books", value = NumberFormat.getIntegerInstance().format(0))
    Column(
        modifier = Modifier.fillMaxWidth().padding(AppLayout.inset),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Text("No matches", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
        Text("Try part of a title or a name.", style = MaterialTheme.typography.bodyMedium, textAlign = TextAlign.Center)
        LoopPrimaryAction("Clear search", AppIcons.Close, onClear)
    }
}

@Composable
private fun LibrarySearchPanelNote(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(AppLayout.inset),
    )
}

/** The panel's foot: every match on All books, as covers. */
@Composable
private fun LibrarySearchShowAll(count: Int, onClick: () -> Unit) {
    LoopPrimaryAction(
        "Show all ${NumberFormat.getIntegerInstance().format(count)} in All books", AppIcons.GridView, onClick,
        modifier = Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
    )
}

internal fun recentLibraryTitles(
    items: List<ReadableItem>,
    source: SourceType,
    progress: Map<String, ItemProgressSummary>,
): List<ReadableItem> = items.asSequence()
    .filter { it.sourceType == source && (progress[it.id]?.lastReadAtEpochMillis ?: 0L) > 0L }
    .sortedByDescending { progress[it.id]?.lastReadAtEpochMillis }
    .take(RecentTitleLimit)
    .toList()

/** The panel lists this many; Show all has the rest. */
internal const val LibrarySearchPanelMaxRows = 50
private const val RecentTitleLimit = 6
private const val RecentRowFontScale = 1.4f
