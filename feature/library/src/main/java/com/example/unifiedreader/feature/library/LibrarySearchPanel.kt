package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppSearchPanel
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/** How the library's search panel was left, acted on once it has closed. */
sealed interface LibrarySearchPanelOutcome {
    /** Back or Cancel: the search goes back to what it was when the panel opened. */
    data object Cancel : LibrarySearchPanelOutcome

    /** A result was picked: open it. */
    data class Open(val item: ReadableItem) : LibrarySearchPanelOutcome

    /** Show all: the search stays on All books, as covers. */
    data object ShowAll : LibrarySearchPanelOutcome

    /** A tag the words name becomes a filter on All books, and the search makes way. */
    data class FilterByTag(val chip: LibraryBrowseChip) : LibrarySearchPanelOutcome
}

/** Search owns its scroll position. A list pick toggles selection without leaving the page. */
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
    // Published with the books, including while the previous complete result is still shown.
    tagSuggestions: List<LibrarySearchTagSuggestion> = emptyList(),
    anchor: Rect? = null,
    // The issues of one series, told apart by their numbers, instead of the source's books.
    inSeries: Boolean = false,
    // The search key and the rows wait for an answer to these exact words.
    resultsAreCurrent: Boolean = true,
    // Fetches the cover of a book the library has not shown yet.
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
    issues: @Composable () -> Unit = {},
) {
    val picks = LocalLibraryListSelection.current
    fun open(item: ReadableItem) {
        if (picks != null) picks.toggle(item) else onClosed(LibrarySearchPanelOutcome.Open(item))
    }
    val covers = rememberLibraryFilterCovers(tagPool, progressByItemId, coverImageUrlProvider, onCoverVisible)
    if (tagSuggestions.isNotEmpty()) PrepareLibraryFilterCovers(covers)
    val matches = searchBooksOrRecents(query, inSeries, results, selectedSource, progressByItemId)
    val rows = librarySearchRows(query, matches, SearchPlace(tagSuggestions.isNotEmpty(), inSeries, picks != null), resultsAreCurrent)
    val wide = LocalAppBackLayer.current != null || currentAppWindowWidth() == AppWindowWidth.Expanded
    AppSearchPanel(
        query = query, onQueryChange = onQueryChange, placeholder = placeholder,
        onDismissRequest = { onClosed(LibrarySearchPanelOutcome.Cancel) }, anchor = anchor,
        onSearch = { rows.firstResult()?.let(::open) }, beforeTyping = if (inSeries) issues else null,
    ) {
        for (section in rows.sections) {
            when (section) {
                SearchSection.Hint -> item { LibrarySearchPanelNote("Titles, authors, series, tags and the words of a description") }
                SearchSection.RecentlyRead -> item {
                    Column {
                        SearchLabel("Recently read")
                        RecentSearchCovers(
                            rows.books, progressByItemId, locallyAvailableItemIds, coverImageUrlProvider, onCoverVisible, ::open,
                        )
                    }
                }
                SearchSection.FilterBy -> searchTags(tagSuggestions, covers) { onClosed(LibrarySearchPanelOutcome.FilterByTag(it)) }
                SearchSection.NoMatches -> item { LibrarySearchEmpty(inSeries) { onQueryChange("") } }
                SearchSection.ShowAll -> item { LibrarySearchShowAll(rows.count, inSeries) { onClosed(LibrarySearchPanelOutcome.ShowAll) } }
                SearchSection.Books -> searchBooks(rows, inSeries, wide) { item ->
                    LibrarySearchResultRow(
                        item, searchResultTitle(item, inSeries), query, progressByItemId[item.id],
                        item.id in locallyAvailableItemIds, picks?.isSelected(item.id),
                        coverImageUrlProvider, onCoverVisible, onClick = { open(item) },
                    )
                }
            }
        }
    }
}

@Composable
private fun searchBooksOrRecents(
    query: String,
    inSeries: Boolean,
    results: List<ReadableItem>,
    source: SourceType,
    progress: Map<String, ItemProgressSummary>,
): List<ReadableItem> {
    if (query.isNotBlank() || inSeries) return results
    val limit = if (currentAppWindowWidth() == AppWindowWidth.Expanded) TabletRecentLimit else PhoneRecentLimit
    return remember(LibrarySearchCatalog(results), source, progress, limit) {
        recentLibraryTitles(results, source, progress, limit)
    }
}

private fun LazyListScope.searchBooks(
    rows: LibrarySearchRows,
    inSeries: Boolean,
    wide: Boolean,
    result: @Composable (ReadableItem) -> Unit,
) {
    item(key = "books") {
        SearchLabel(if (inSeries) librarySeriesKind(rows.books).plural else "Books", rows.count)
    }
    val columns = if (wide) 2 else 1
    itemsIndexed(rows.books.chunked(columns), key = { _, pair -> "books:${pair.first().id}" }) { index, pair ->
        val gutter = appGutter()
        if (index > 0) AppDivider(Modifier.padding(horizontal = gutter))
        Row(
            Modifier.fillMaxWidth().padding(horizontal = gutter),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap),
        ) {
            pair.forEach { book -> Box(Modifier.weight(1f)) { result(book) } }
            if (pair.size < columns) Spacer(Modifier.weight(1f))
        }
    }
}
