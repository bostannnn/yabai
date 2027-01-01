package com.example.unifiedreader.feature.library

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.librarySearchTagSuggestions
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibraryBrowseRow
import com.example.unifiedreader.core.model.LibrarySearchMatchSource
import com.example.unifiedreader.core.model.LibrarySearchSnippet
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.filterPanel
import com.example.unifiedreader.core.model.librarySearchSnippet
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopJacketDefaults
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Suggestions on the grid after Show all, counted over the whole source. */
@Composable
internal fun rememberSearchTagSuggestions(
    source: SourceType,
    pool: List<ReadableItem>,
    query: String,
    panels: List<LibraryFilterPanel>,
    enabled: Boolean,
): List<LibrarySearchTagSuggestion> {
    val sorting = LocalLibraryTagSorting.current.sortingFor(source) ?: LibraryTagSorting()
    return produceState(emptyList<LibrarySearchTagSuggestion>(), query, LibrarySearchCatalog(pool), enabled, sorting, panels) {
        value = if (!enabled || query.isBlank()) emptyList() else withContext(Dispatchers.Default) {
            librarySearchTagSuggestions(pool, query, sorting, panels = panels)
        }
    }.value
}

/**
 * The tags a search names, above its results: "Set in Japan 96". Picking one filters the library by
 * it, so a word that is really a place, a time or a theme leads to every book that has it.
 */
@Composable
internal fun LibrarySearchTagStrip(
    suggestions: List<LibrarySearchTagSuggestion>,
    onFilterByTag: (LibraryBrowseChip) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(SearchChipGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = "Filter by",
            style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        suggestions.forEach { suggestion ->
            val quiet = LocalContentColor.current.copy(alpha = 0.72f)
            AppChip(
                selected = false,
                onClick = { onFilterByTag(suggestion.chip) },
                count = suggestion.count,
                label = {
                    Text(
                        text = buildAnnotatedString {
                            withStyle(SpanStyle(color = quiet, fontWeight = FontWeight.Medium)) { append(suggestion.chip.row.label) }
                            append(" ")
                            append(suggestion.chip.value)
                        },
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                },
            )
        }
    }
}

/** On the search page each pill shows the jackets behind its count. */
@Composable
internal fun LibrarySearchTagRow(
    suggestion: LibrarySearchTagSuggestion,
    covers: LibraryFilterCovers?,
    onFilterByTag: (LibraryBrowseChip) -> Unit,
    modifier: Modifier = Modifier,
) {
    val panel = suggestion.chip.filterPanel
    AppChip(
        selected = false,
        modifier = modifier.heightIn(min = 46.dp),
        onClick = { onFilterByTag(suggestion.chip) },
        count = suggestion.count,
        label = { Text(suggestion.chip.value, color = LocalLoopColors.current.onBackground, maxLines = 1) },
        leadingIcon = if (covers != null && panel != null) {
            { LibraryValueJackets(covers, panel, suggestion.chip.value, LoopJacketDefaults.header, slots = LibraryCoverIndex.PER_VALUE) }
        } else null,
    )
}

/**
 * A search result in the search panel: the cover, the title, who wrote it, and why it matched
 * when that isn't the title or a name: the sentence of its description (or the tag) with the
 * searched words marked, two lines at most, and where that came from. How far it is read stands after
 * its author; at the end is the way in, or while books are picked for a list, whether it is [picked].
 */
@Composable
internal fun LibrarySearchResultRow(
    item: ReadableItem,
    title: String,
    query: String,
    progress: ItemProgressSummary?,
    isDownloaded: Boolean,
    picked: Boolean?,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    contentPadding: PaddingValues = AppBookRowDefaults.contentPadding,
    readingStatus: LibraryReadingStatus? = null,
) {
    val snippet = remember(item, query) { librarySearchSnippet(item, query) }
    val status = item.shownReadingStatus(readingStatus ?: progress.readingStatus())
    val action = LocalLoopColors.current.action
    val marked = remember(title, query, action) {
        buildAnnotatedString {
            append(title)
            val mark = SpanStyle(color = action, textDecoration = TextDecoration.Underline)
            searchTitleMarks(title, query).forEach { addStyle(mark, it.first, it.last + 1) }
        }
    }
    AppBookRow(
        title = title,
        markedTitle = marked,
        titleStyle = AppBookType.title(title).copy(fontSize = 20.sp, lineHeight = 23.sp),
        modifier = if (picked == null) modifier else modifier.semantics { selected = picked },
        onClick = onClick,
        contentPadding = contentPadding,
        cover = {
            BookCover(
                item = item,
                isDownloaded = isDownloaded,
                isRead = status == LibraryReadingStatus.FINISHED,
                showReadBadge = false,
                modifier = Modifier
                    .width(42.dp)
                    .aspectRatio(2f / 3f),
            )
        },
        supporting = {
            val second = item.librarySecondaryText()?.takeUnless { item.repeatsNumber(title, it) }
            StatusByline(second, progress, status = status)
            snippet?.let { LibrarySearchReason(it, item.sourceType) }
        },
    ) {
        if (picked != null) {
            AppRoundCheck(checked = picked)
            return@AppBookRow
        }
        Icon(LoopIcons.Right, null, Modifier.size(ResultArrow), tint = LocalLoopColors.current.muted)
    }
}

/** Why a result matched: the sentence of its description, or the tag or genre, with the searched words marked. */
@Composable
private fun LibrarySearchReason(snippet: LibrarySearchSnippet, source: SourceType) {
    val colors = MaterialTheme.colorScheme
    val text = remember(snippet, colors) {
        snippet.marked(SpanStyle(background = colors.primaryContainer, color = colors.onPrimaryContainer, fontWeight = FontWeight.SemiBold))
    }
    if (snippet.source == LibrarySearchMatchSource.DESCRIPTION) {
        Column(verticalArrangement = Arrangement.spacedBy(SnippetGap)) {
            LibrarySearchReasonText(text, maxLines = 2)
            AppBookRowLine(text = snippet.source.label)
        }
        return
    }
    // A tag or genre, named the way Filters names it: "Set in Japan".
    val section = snippet.browseRowLabel(LocalLibraryTagSorting.current.sortingFor(source) ?: LibraryTagSorting())
    LibrarySearchReasonText(
        text = buildAnnotatedString {
            withStyle(SpanStyle(color = colors.onSurfaceVariant)) { append(section) }
            append(" ")
            append(text)
        },
        maxLines = 1,
    )
}

@Composable
private fun LibrarySearchReasonText(text: AnnotatedString, maxLines: Int) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurface,
        maxLines = maxLines,
        overflow = TextOverflow.Ellipsis,
    )
}

/** How far a result is read: "Finished", "12% read", or nothing before it is begun. */
internal fun librarySearchReadState(
    progress: ItemProgressSummary?,
    status: LibraryReadingStatus = progress.readingStatus(),
): String? = when (status) {
    LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED -> listOfNotNull(status.label, progress?.tileLabel).joinToString(" · ")
    LibraryReadingStatus.FINISHED -> status.label
    LibraryReadingStatus.NOT_STARTED -> null
    LibraryReadingStatus.IN_PROGRESS -> progress?.let { "${it.percentLabel} read" }
}

/** The section a tag or genre snippet belongs to, as you sorted the tag. */
private fun LibrarySearchSnippet.browseRowLabel(sorting: LibraryTagSorting): String = when {
    source == LibrarySearchMatchSource.GENRE -> LibraryBrowseRow.GENRE.label
    else -> when (sorting.kindOf(text)) {
        LibraryTagKind.PLACE -> LibraryBrowseRow.SET_IN.label
        LibraryTagKind.ERA -> LibraryBrowseRow.WHEN.label
        LibraryTagKind.THEME -> LibraryBrowseRow.ABOUT.label
    }
}

private fun LibrarySearchSnippet.marked(style: SpanStyle): AnnotatedString = buildAnnotatedString {
    append(text)
    matches.forEach { range ->
        if (range.first >= 0 && range.last < text.length) addStyle(style, range.first, range.last + 1)
    }
}

private val SearchChipGap = 8.dp
private val SnippetGap = 2.dp
private val ResultArrow = 15.dp
