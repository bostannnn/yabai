package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSideSheetScope
import com.example.unifiedreader.ui.components.LocalAppScreenBackGesture
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
internal fun rememberBookPageRelated(item: ReadableItem, relatedPool: List<ReadableItem>): LibraryBookPageRelated {
    val pages = remember(relatedPool) { mutableMapOf<ReadableItem, LibraryBookPageRelated>() }
    var related by remember(item, relatedPool) { mutableStateOf(pages[item] ?: LibraryBookPageRelated()) }
    LaunchedEffect(item, relatedPool) {
        if (item !in pages) {
            related = withContext(Dispatchers.Default) { libraryBookPageRelated(item, relatedPool) }
            pages[item] = related
        }
    }
    return related
}

@Composable
internal fun AppSideSheetScope.BookPageHeader(item: ReadableItem, onBack: (() -> Unit)?) {
    // Back steps to the previous book before it closes the sheet. Not the screen host's
    // gesture: the library under the sheet stays put.
    CompositionLocalProvider(LocalAppScreenBackGesture provides null) {
        AppScreenBackHandler(enabled = onBack != null) { onBack?.invoke() }
    }
    AppPanelHeader(
        title = when {
            item.isSeriesContainer -> "Series"
            item.isLocalImport -> "Local file"
            else -> item.sourceType.displayName()
        },
        compactTop = isLibraryCompactWindow(),
        onBack = onBack,
        onClose = { dismiss() },
        backContentDescription = "Previous book",
        closeContentDescription = "Close book page",
    )
}

internal fun LazyListScope.bookPageReadingOptions(item: ReadableItem, actionContext: LibraryItemActionContext, inset: Dp) {
    val direction = actionContext.seriesReadingDirectionFor(item)
    val mode = actionContext.seriesReaderModeFor(item)
    if (direction != null || mode != null) {
        item(key = "reading") {
            Column(
                Modifier.padding(horizontal = inset, vertical = AppLayout.gridGap),
                verticalArrangement = Arrangement.spacedBy(AppLayout.inset),
            ) {
                direction?.let { selected ->
                    SeriesChoice(
                        label = "Direction",
                        options = ComicReadingDirection.entries,
                        selected = selected,
                        onSelected = { picked -> actionContext.onSeriesDirectionSelected(item, picked) },
                        optionLabel = ComicReadingDirection::wordsLabel,
                        icon = { if (it == ComicReadingDirection.LTR) LoopIcons.Next else LoopIcons.Prev },
                    )
                }
                mode?.let { selected ->
                    SeriesChoice(
                        label = "Open as",
                        options = ComicReaderMode.entries,
                        selected = selected,
                        onSelected = { picked -> actionContext.onSeriesReaderModeSelected(item, picked) },
                        optionLabel = ComicReaderMode::label,
                        icon = { if (it == ComicReaderMode.Paged) LoopIcons.Book else LoopIcons.ScrollY },
                    )
                }
            }
        }
    }
}

@Composable
private fun <T> SeriesChoice(
    label: String,
    options: List<T>,
    selected: T,
    onSelected: (T) -> Unit,
    optionLabel: (T) -> String,
    icon: (T) -> ImageVector,
) {
    val largeText = LocalDensity.current.fontScale > 1.15f
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(label, style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted)
        AppSegmentedRow(Modifier.fillMaxWidth(), graphic = true) {
            options.forEach { option ->
                AppSegment(
                    selected = option == selected,
                    onClick = { onSelected(option) },
                    modifier = if (largeText) Modifier else Modifier.heightIn(max = 48.dp),
                    label = {
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(icon(option), null, Modifier.size(18.dp))
                            Text(optionLabel(option))
                        }
                    },
                )
            }
        }
    }
}

internal fun LazyListScope.bookPageLists(item: ReadableItem, actionContext: LibraryItemActionContext, dismiss: () -> Unit) {
    val lists = actionContext.listsContaining(item)
    if (lists.isNotEmpty()) {
        item(key = "lists") {
            LibraryBookPageLists(lists) { listId ->
                actionContext.onOpenList(listId)
                dismiss()
            }
        }
    }
}

internal fun LazyListScope.bookPageRelatedRows(
    related: LibraryBookPageRelated,
    onShowBook: (ReadableItem) -> Unit,
    onSeeAll: (() -> Unit)?,
) {
    if (related.moreInSeries.isNotEmpty()) {
        item(key = "series") {
            LibraryBookPageRow(
                "More in this series", related.moreInSeries,
                onShowBook = onShowBook,
                onSeeAll = onSeeAll,
            )
        }
    }
    related.authorName?.let { author ->
        item(key = "author") {
            LibraryBookPageRow(
                "More by $author", related.moreByAuthor,
                onShowBook = onShowBook,
            )
        }
    }
    if (related.similar.isNotEmpty()) {
        item(key = "similar") {
            LibraryBookPageRow(
                "Similar titles", related.similar,
                onShowBook = onShowBook,
            )
        }
    }
}

@Composable
internal fun BookPagePrimaryAction(item: ReadableItem, label: String, inset: Dp, onClick: () -> Unit) {
    val obstruction = LocalAppToastState.current?.bottomObstruction ?: 0.dp
    Box(Modifier.padding(start = inset, end = inset, top = AppLayout.headingGap, bottom = obstruction + inset)) {
        LoopPrimaryAction(
            label, if (item.isSeriesContainer) LoopIcons.Grid else LoopIcons.Book,
            bookAction = true, onClick = onClick,
        )
    }
}
