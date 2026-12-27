package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.librarySearchTagSuggestions
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting
import com.example.unifiedreader.ui.components.AppSearchPanel
import com.example.unifiedreader.ui.components.AppSearchPanelDefaults
import com.example.unifiedreader.ui.components.rememberAppSearchPanelState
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
 * words name as rows with their books, then the books that match, and Show all at the foot. It opens out of the bar's field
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
    // The sections Filters has here; a tag for any other is not offered. Null offers them all.
    filterPanels: List<LibraryFilterPanel>? = null,
    anchor: Rect? = null,
    // The issues of one series, told apart by their numbers, instead of the source's books.
    inSeries: Boolean = false,
    // False while [results] still belong to the words before these: they show, but the search key waits.
    resultsAreCurrent: Boolean = true,
    // Fetches the cover of a book the library has not shown yet.
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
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
    val tagSuggestions = searchSuggestions(query, tagPool, filterPanels, selectedSource)
    val covers = rememberLibraryFilterCovers(tagPool, progressByItemId, coverImageUrlProvider, onCoverVisible)
    if (searching) PrepareLibraryFilterCovers(covers)
    val shown = shownTitles(searching, results, selectedSource, progressByItemId)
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
        footer = showAllFooter(results.size.takeIf { searching && picks == null }, inSeries) {
            leave(LibrarySearchPanelOutcome.ShowAll)
        },
    ) {
        if (!searching && shown.isEmpty()) {
            item(key = "hint") { LibrarySearchPanelNote("Titles, authors, series, tags and the words of a description") }
            return@AppSearchPanel
        }
        searchTags(tagSuggestions, covers) { chip -> leave(LibrarySearchPanelOutcome.FilterByTag(chip)) }
        if (shown.isEmpty()) {
            if (resultsAreCurrent && tagSuggestions.isEmpty()) item(key = "none") { LibrarySearchEmpty { onQueryChange("") } }
            return@AppSearchPanel
        }
        item(key = "books") { LibrarySearchHeading(results.takeIf { searching }, inSeries) }
        if (showCovers) {
            item(key = "recentCovers") {
                RecentSearchCovers(shown, progressByItemId, locallyAvailableItemIds, coverImageUrlProvider, onCoverVisible, ::open)
            }
            return@AppSearchPanel
        }
        itemsIndexed(items = shown, key = { _, item -> item.id }) { index, item ->
            SearchRowDivider(index)
            LibrarySearchResultRow(
                item = item,
                title = searchResultTitle(item, inSeries),
                query = query,
                progress = progressByItemId[item.id],
                isDownloaded = item.id in locallyAvailableItemIds,
                picked = picks?.isSelected(item.id),
                coverImageUrlProvider = coverImageUrlProvider,
                onCoverVisible = onCoverVisible,
                onClick = { open(item) },
                modifier = Modifier.padding(horizontal = AppSearchPanelDefaults.rowMargin),
                contentPadding = AppSearchPanelDefaults.rowPadding,
            )
        }
        item(key = "end") { Spacer(Modifier.height(AppSearchPanelDefaults.listBottom)) }
    }
}

@Composable
private fun searchSuggestions(
    query: String,
    tagPool: List<ReadableItem>,
    filterPanels: List<LibraryFilterPanel>?,
    selectedSource: SourceType,
): List<LibrarySearchTagSuggestion> {
    val tagSorting = LocalLibraryTagSorting.current.sortingFor(selectedSource) ?: LibraryTagSorting()
    val tagSuggestions by produceState(emptyList<LibrarySearchTagSuggestion>(), query, tagPool, tagSorting, filterPanels) {
        value = if (query.isBlank() || tagPool.isEmpty()) {
            emptyList()
        } else {
            withContext(Dispatchers.Default) { librarySearchTagSuggestions(tagPool, query, tagSorting, panels = filterPanels) }
        }
    }
    return if (query.isBlank()) emptyList() else tagSuggestions
}

/** The books found, or before anything is typed the ones read last. */
@Composable
private fun shownTitles(
    searching: Boolean,
    results: List<ReadableItem>,
    source: SourceType,
    progress: Map<String, ItemProgressSummary>,
): List<ReadableItem> = remember(searching, results, source, progress) {
    if (searching) results.take(LibrarySearchPanelMaxRows) else recentLibraryTitles(results, source, progress)
}
