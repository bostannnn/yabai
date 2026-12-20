package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.semantics.Role
import androidx.compose.material3.Icon
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.LibraryBrowseRow
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryTagField
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryTagKey
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.filterPanel
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.tags.LibraryTagSortSheet
import com.example.unifiedreader.feature.library.tags.LibraryTagSortTarget
import com.example.unifiedreader.feature.library.tags.LocalLibraryTagSorting
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopSectionTitle
import com.example.unifiedreader.ui.theme.LoopType
import com.example.unifiedreader.ui.components.AppTextButton

/**
 * The book page's About: the description, its tags and genres in rows (Set in, When, About,
 * Genre, as Filters names them and where you sorted them; a tag filters the library by it when
 * [onFilterByTag] is given, and opens its sort sheet on a long press), then the facts.
 */
@Composable
internal fun LibraryBookPageAbout(
    text: LibraryBookPageText,
    source: SourceType,
    descriptionLoading: Boolean,
    filterPanels: List<LibraryFilterPanel>?,
    onFilterByTag: ((LibraryBrowseChip) -> Unit)?,
) {
    val sorting = LocalLibraryTagSorting.current.sortingFor(source) ?: LibraryTagSorting()
    var sortTarget by remember(source) { mutableStateOf<LibraryTagSortTarget?>(null) }
    val inset = bookPageInset()
    Column(modifier = Modifier.fillMaxWidth()) {
        LoopSectionTitle("About", Modifier.padding(horizontal = inset - AppLayout.inset))
        if (descriptionLoading) {
            LibraryBookDescriptionPlaceholder()
        } else {
            LibraryExpandableText(
                text = text.description ?: "No description from ${source.displayName()}.",
                horizontalPadding = inset,
                style = LoopType.synopsis.copy(fontSize = 21.sp, lineHeight = 28.sp),
            )
        }
        val tagRows = remember(text.genres, text.tags, text.locations, text.moods, sorting) {
            libraryBookPageTagRows(text.genres, text.tags, text.locations, sorting, text.moods)
        }
        Column(modifier = Modifier.padding(horizontal = inset, vertical = AppLayout.headingGap)) {
            tagRows.forEach { (row, values) ->
                val supported = LibraryBrowseChip(row, values.first()).filterPanel in (filterPanels ?: source.profile.filterPanels)
                LibraryBookPageTagRow(
                    row = row,
                    values = values,
                    onFilterByTag = onFilterByTag.takeIf { supported },
                    onSort = if (row == LibraryBrowseRow.GENRE || row == LibraryBrowseRow.MOOD) {
                        null
                    } else {
                        { value -> sortTarget = libraryBookPageSortTarget(source, row, value, text) }
                    },
                )
                AppDivider(color = LocalLoopColors.current.hair)
            }
            text.facts.forEach { (label, value) ->
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 42.dp).padding(vertical = AppLayout.headingGap),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    LibraryBookPageRowLabel(text = label)
                    Text(
                        text = value, color = LocalLoopColors.current.onBackground,
                        style = MaterialTheme.typography.bodyMedium.copy(fontSize = 15.sp, fontWeight = FontWeight.SemiBold),
                        modifier = Modifier.weight(1f),
                    )
                }
                AppDivider(color = LocalLoopColors.current.hair)
            }
        }
    }
    sortTarget?.let { target ->
        LibraryTagSortSheet(target = target, onDismiss = { sortTarget = null }, onFilterByTag = onFilterByTag)
    }
}

/**
 * A book's tags by the sections [sorting] puts them in (a tag nobody sorted is About; a
 * Location is Set in), between genres and moods. Empty rows are omitted.
 */
internal fun libraryBookPageTagRows(
    genres: List<String>,
    tags: List<String>,
    locations: List<String>,
    sorting: LibraryTagSorting,
    moods: List<String> = emptyList(),
): List<Pair<LibraryBrowseRow, List<String>>> {
    val distinctTags = tags.distinctBy(::libraryTagKey)
    val places = (distinctTags.filter { sorting.kindOf(it) == LibraryTagKind.PLACE } + locations).distinctBy(::libraryTagKey)
    return listOf(
        LibraryBrowseRow.GENRE to genres.distinctBy(String::lowercase),
        LibraryBrowseRow.SET_IN to places,
        LibraryBrowseRow.WHEN to distinctTags.filter { sorting.kindOf(it) == LibraryTagKind.ERA },
        LibraryBrowseRow.ABOUT to distinctTags.filter { sorting.kindOf(it) == LibraryTagKind.THEME },
        LibraryBrowseRow.MOOD to moods.distinctBy(String::lowercase),
    ).filter { (_, values) -> values.isNotEmpty() }
}

/** A Set in value that is no tag of the book but one of its Locations is that Location. */
private fun libraryBookPageSortTarget(
    source: SourceType,
    row: LibraryBrowseRow,
    value: String,
    text: LibraryBookPageText,
): LibraryTagSortTarget {
    val key = libraryTagKey(value)
    val location = row == LibraryBrowseRow.SET_IN &&
        text.tags.none { libraryTagKey(it) == key } &&
        text.locations.any { libraryTagKey(it) == key }
    return LibraryTagSortTarget(source, if (location) LibraryTagField.LOCATION else LibraryTagField.TAG, value)
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun LibraryBookPageTagRow(
    row: LibraryBrowseRow,
    values: List<String>,
    onFilterByTag: ((LibraryBrowseChip) -> Unit)?,
    onSort: ((String) -> Unit)?,
) {
    var unfolded by rememberSaveable(row, values) { mutableStateOf(false) }
    val shown = if (unfolded) values else values.take(FoldedTagCount)
    Row(verticalAlignment = Alignment.Top) {
        LibraryBookPageRowLabel(text = row.label, modifier = Modifier.padding(top = LoopLayout.bookActionTopInset))
        FlowRow(
            modifier = Modifier.weight(1f),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            shown.forEach { value ->
                val colors = LocalLoopColors.current
                Row(
                    modifier = Modifier.combinedClickable(
                        role = Role.Button,
                        enabled = onFilterByTag != null,
                        onClick = { onFilterByTag?.invoke(LibraryBrowseChip(row, value)) },
                        onLongClick = onSort?.let { sort -> { sort(value) } },
                        onLongClickLabel = "Sort this tag",
                    ).heightIn(min = 44.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = value, modifier = Modifier.weight(1f, fill = false),
                        style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold,
                        color = if (onFilterByTag == null) colors.onBackground else colors.key,
                    )
                    if (onFilterByTag != null) Icon(LoopIcons.Diagonal, null, Modifier.size(12.dp), colors.key)
                }
            }
            val hidden = values.size - shown.size
            if (hidden > 0) {
                AppTextButton(
                    onClick = { unfolded = true },
                    modifier = Modifier.heightIn(min = 44.dp),
                ) {
                    Text(text = "+$hidden more", fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
}

/** The quiet label at the start of a tag row or a fact. */
@Composable
private fun LibraryBookPageRowLabel(
    text: String,
    modifier: Modifier = Modifier,
) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyMedium.copy(fontSize = 15.sp),
        color = LocalLoopColors.current.muted,
        modifier = modifier.fillMaxWidth(0.28f).padding(end = AppLayout.headingGap),
    )
}

/** A row's links shown before "+N more". */
private const val FoldedTagCount = 6
