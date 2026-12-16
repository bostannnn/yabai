package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppChoiceRow
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LocalAppScreenBackGesture
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.components.LoopProgress
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.LoopActionKey
import com.example.unifiedreader.ui.components.LoopBookHeading
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSectionTitle
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Everything about one book in a side sheet (a bottom sheet on phones): its cover, Continue,
 * Mark finished and Download, its progress, how it opens, its description, genres and facts,
 * rows of more in its series, more by its author and similar books, and at the end the quiet
 * row that removes it. [relatedPool] is
 * where those rows come from (the books of its source); a cover there shows that book's page.
 * A tag or genre filters the library by it when [onFilterByTag] is given.
 * [onBack], when given, returns to the book this page was opened from (Back, or the arrow).
 */
@Composable
fun LibraryBookPage(
    item: ReadableItem,
    relatedPool: List<ReadableItem>,
    actionContext: LibraryItemActionContext,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onOpen: (ReadableItem) -> Unit,
    onShowBook: (ReadableItem) -> Unit,
    onDeleteImported: (ReadableItem) -> Unit,
    onDismiss: () -> Unit,
    onBack: (() -> Unit)? = null,
    onFilterByTag: ((LibraryBrowseChip) -> Unit)? = null,
    // "See all" on the series row; given the page's book.
    onSeeAllInSeries: ((ReadableItem) -> Unit)? = null,
) {
    val progress = actionContext.progressByItemId[item.id]
    // Hundreds or thousands of books to compare, so not on the main thread.
    val related by produceState(LibraryBookPageRelated(), item.id, relatedPool) {
        value = withContext(Dispatchers.Default) { libraryBookPageRelated(item, relatedPool) }
    }
    val description = rememberLibraryBookDescription(item)
    val text = remember(item, progress, related.seriesPosition, description.text) {
        libraryBookPageText(item, progress, related.seriesPosition, description = description.text)
    }
    var confirmRemove by remember(item.id) { mutableStateOf(false) }
    // A cover in the rows swaps the page's book; the new one starts at its top.
    val listState = remember(item.id) { LazyListState() }
    val origin = rememberBookOrigin(item.id)
    LoopDetailSheet(onDismissRequest = onDismiss, origin = origin?.let { it::bounds }) {
        // Back steps to the previous book before it closes the sheet. Not the screen host's
        // gesture: the library under the sheet stays put.
        CompositionLocalProvider(LocalAppScreenBackGesture provides null) {
            AppScreenBackHandler(enabled = onBack != null) { onBack?.invoke() }
        }
        AppPanelHeader(
            title = item.sourceType.displayName(),
            compactTop = isLibraryCompactWindow(),
            onBack = onBack,
            onClose = { dismiss() },
            backContentDescription = "Previous book",
            closeContentDescription = "Close book page",
        )
        LazyColumn(
            state = listState,
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(bottom = 24.dp),
        ) {
            item(key = "top:${item.id}") {
                LibraryBookPageTop(
                    item = item,
                    text = text,
                    partialDownload = related.partialDownloadLabel(actionContext.locallyAvailableItemIds),
                    progress = progress,
                    actionContext = actionContext,
                    coverImageUrlProvider = coverImageUrlProvider,
                    onSeries = onSeeAllInSeries?.takeUnless { item.isSeriesContainer }?.let { seeAll ->
                        { seeAll(item); dismiss() }
                    },
                )
            }
            val direction = actionContext.seriesReadingDirectionFor(item)
            val mode = actionContext.seriesReaderModeFor(item)
            if (direction != null || mode != null) {
                item(key = "reading") {
                    // AppChoiceRow pads itself 20 dp, in line with the heading and About.
                    Column(modifier = Modifier.padding(top = 8.dp)) {
                        AppSheetLabel(text = "Reading")
                        direction?.let { selected ->
                            AppChoiceRow(
                                label = "Direction",
                                options = ComicReadingDirection.entries,
                                selected = selected,
                                onSelected = { picked -> actionContext.onSeriesDirectionSelected(item, picked) },
                                optionLabel = ComicReadingDirection::wordsLabel,
                            )
                        }
                        mode?.let { selected ->
                            AppChoiceRow(
                                label = "Open as",
                                options = ComicReaderMode.entries,
                                selected = selected,
                                onSelected = { picked -> actionContext.onSeriesReaderModeSelected(item, picked) },
                                optionLabel = ComicReaderMode::label,
                            )
                        }
                    }
                }
            }
            item(key = "about") {
                LibraryBookPageAbout(
                    text = text,
                    source = item.sourceType,
                    descriptionLoading = description.loading,
                    onFilterByTag = onFilterByTag?.let { filter -> { chip: LibraryBrowseChip -> filter(chip); dismiss() } },
                )
            }
            val lists = actionContext.listsContaining(item)
            if (lists.isNotEmpty()) {
                item(key = "lists") {
                    LibraryBookPageLists(lists) { listId ->
                        actionContext.onOpenList(listId)
                        dismiss()
                    }
                }
            }
            related.seriesName?.takeIf { related.moreInSeries.isNotEmpty() }?.let { series ->
                item(key = "series") {
                    LibraryBookPageRow(
                        title = "More in $series",
                        books = related.moreInSeries,
                        coverImageUrlProvider = coverImageUrlProvider,
                        onShowBook = onShowBook,
                        onSeeAll = onSeeAllInSeries?.let { seeAll -> { seeAll(item); dismiss() } },
                    )
                }
            }
            related.authorName?.let { author ->
                item(key = "author") {
                    LibraryBookPageRow(
                        title = "More by $author",
                        books = related.moreByAuthor,
                        coverImageUrlProvider = coverImageUrlProvider,
                        onShowBook = onShowBook,
                    )
                }
            }
            if (related.similar.isNotEmpty()) {
                item(key = "similar") {
                    LibraryBookPageRow(
                        title = "Similar",
                        books = related.similar,
                        coverImageUrlProvider = coverImageUrlProvider,
                        onShowBook = onShowBook,
                    )
                }
            }
            // Removing is at the end, out of the way of reading.
            val removals = libraryBookFileActions(item, actionContext).filter { it.isRemoval }
            if (removals.isNotEmpty()) {
                item(key = "remove") {
                    Column(modifier = Modifier.padding(top = 12.dp)) {
                        AppSheetDivider()
                        removals.forEach { action ->
                            LibraryBookPageRemoveRow(
                                action = action,
                                onClick = when (action) {
                                    LibraryBookFileAction.RemoveImported -> { -> confirmRemove = true }
                                    else -> { -> actionContext.onDeleteDownloadedItem(item) }
                                },
                            )
                        }
                    }
                }
            }
        }
        val obstruction = LocalAppToastState.current?.bottomObstruction ?: 0.dp
        Box(Modifier.padding(bottom = obstruction).padding(AppLayout.inset)) {
            LoopPrimaryAction(
                text.primaryAction, if (item.isSeriesContainer) AppIcons.GridView else AppIcons.MenuBook,
                bookAction = true,
                onClick = {
                    onOpen(item)
                    this@LoopDetailSheet.dismiss()
                },
            )
        }
    }
    if (confirmRemove) {
        LibraryDeleteImportedItemDialog(
            item = item,
            coverImageUrlProvider = coverImageUrlProvider,
            onDismiss = { confirmRemove = false },
            onConfirmDelete = { removed ->
                confirmRemove = false
                onDeleteImported(removed)
                onDismiss()
            },
        )
    }
}

private fun headingMetadata(
    item: ReadableItem,
    progress: ItemProgressSummary?,
    actionContext: LibraryItemActionContext,
    partialDownload: String?,
): String = buildList {
    add(if (item.isSeriesContainer) "Series" else item.format.name)
    if (!item.isSeriesContainer) libraryItemPageCount(item, progress)?.let { count ->
        add(if (count == 1) "1 page" else "$count pages")
    }
    if (partialDownload == null && !item.isLocalImport && actionContext.isDownloaded(item)) add("On device")
}.joinToString(" · ")

@Composable
private fun LibraryBookPageTop(
    item: ReadableItem,
    text: LibraryBookPageText,
    partialDownload: String?,
    progress: ItemProgressSummary?,
    actionContext: LibraryItemActionContext,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onSeries: (() -> Unit)?,
) {
    val colors = LocalLoopColors.current
    val metadata = headingMetadata(item, progress, actionContext, partialDownload)
    Column(Modifier.padding(AppLayout.inset), verticalArrangement = Arrangement.spacedBy(AppLayout.inset)) {
        LoopBookHeading(text.title, metadata, text.creators, text.seriesLine, onSeries) { jacket ->
            LibraryCover(
                item = item,
                coverUrl = coverImageUrlProvider(item, LibraryCoverImageVariant.GridLarge),
                imageVariant = LibraryCoverImageVariant.GridLarge,
                pile = item.isSeriesContainer,
                modifier = jacket,
            )
        }
        if (partialDownload != null) {
            Text(partialDownload, style = MaterialTheme.typography.bodyMedium, color = colors.muted)
        }
        if (progress != null && text.progressLine != null) {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(
                            text.progressLine, style = MaterialTheme.typography.titleLarge,
                            fontWeight = FontWeight.Bold, color = colors.onBackground,
                        )
                        text.progressPages?.let { pages ->
                            Text(pages, style = MaterialTheme.typography.labelMedium, color = colors.muted)
                        }
                    }
                    if (libraryBookCanMarkUnread(item, progress)) {
                        AppTextButton(
                            onClick = { actionContext.onSetReadStatus(item, false) },
                            colors = AppButtonDefaults.textColors(contentColor = colors.muted),
                        ) { Text("Mark unread", fontWeight = FontWeight.SemiBold) }
                    }
                }
                LoopProgress(progress.fraction)
            }
        }
        val actions = bookPageActions(item, progress, actionContext)
        if (actions.isNotEmpty()) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                actions.forEach { action ->
                    LoopActionKey(action.label, action.icon, action.enabled, action.onClick, Modifier.weight(1f))
                }
            }
        }
    }
}

internal class BookPageAction(
    val label: String,
    val icon: ImageVector,
    val enabled: Boolean = true,
    val onClick: () -> Unit,
)

/** Mark finished or unread, Download, and Add to list; removing a file is the row at the page's end. */
@Composable
internal fun bookPageActions(
    item: ReadableItem,
    progress: ItemProgressSummary?,
    actionContext: LibraryItemActionContext,
): List<BookPageAction> {
    val read = when (libraryBookReadAction(item, progress)) {
        LibraryBookReadAction.MarkFinished ->
            BookPageAction(label = "Mark finished", icon = AppIcons.Check) { actionContext.onSetReadStatus(item, true) }
        LibraryBookReadAction.MarkUnread ->
            BookPageAction(label = "Mark unread", icon = AppIcons.History) { actionContext.onSetReadStatus(item, false) }
        null -> null
    }
    val files = libraryBookFileActions(item, actionContext).mapNotNull { action ->
        when (action) {
            LibraryBookFileAction.Downloading ->
                BookPageAction(label = "Downloading", icon = AppIcons.HourglassTop, enabled = false, onClick = {})
            LibraryBookFileAction.Download ->
                BookPageAction(label = "Download", icon = AppIcons.Download) { actionContext.onDownloadItem(item) }
            LibraryBookFileAction.RemoveImported,
            LibraryBookFileAction.RemoveDownload -> null
        }
    }
    val addToList = actionContext.onAddToList?.let { onAddToList ->
        BookPageAction(label = "Add to list", icon = AppIcons.Checklist) { onAddToList(item) }
    }
    return listOfNotNull(read) + files + listOfNotNull(addToList)
}

/**
 * A quiet 48 dp row at the end of the page: "Remove from library" in the error colour (it asks
 * first), or "Remove download" in the text colour (its toast has Undo).
 */
@Composable
private fun LibraryBookPageRemoveRow(
    action: LibraryBookFileAction,
    onClick: () -> Unit,
) {
    val removesBook = action == LibraryBookFileAction.RemoveImported
    val color = if (removesBook) LocalLoopColors.current.danger else LocalLoopColors.current.onBackground
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 8.dp, vertical = 4.dp)
            .clip(RoundedCornerShape(12.dp))
            .clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = 48.dp)
            .padding(horizontal = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(imageVector = AppIcons.Delete, contentDescription = null, tint = color, modifier = Modifier.size(20.dp))
        Text(
            text = if (removesBook) "Remove from library" else "Remove download",
            style = MaterialTheme.typography.bodyMedium.copy(fontSize = 14.sp, fontWeight = FontWeight.SemiBold),
            color = color,
        )
    }
}

/** A row of covers, four across with 12 dp between them; a cover shows that book's page. */
@Composable
private fun LibraryBookPageRow(
    title: String,
    books: List<ReadableItem>,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onShowBook: (ReadableItem) -> Unit,
    onSeeAll: (() -> Unit)? = null,
) {
    Column(modifier = Modifier.fillMaxWidth()) {
        AppSheetDivider()
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(end = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            LoopSectionTitle(title, Modifier.weight(1f))
            onSeeAll?.let { seeAll ->
                AppTextButton(onClick = seeAll, modifier = Modifier.padding(top = 6.dp)) {
                    Text(text = "See all", fontWeight = FontWeight.SemiBold)
                }
            }
        }
        BoxWithConstraints(modifier = Modifier.fillMaxWidth()) {
            val coverWidth: Dp = (maxWidth - AppLayout.inset * 2 - RelatedCoverGap * 3) / 4
            LazyRow(
                contentPadding = PaddingValues(horizontal = AppLayout.inset),
                horizontalArrangement = Arrangement.spacedBy(RelatedCoverGap),
            ) {
                items(books, key = ReadableItem::id) { book ->
                    LibraryCover(
                        item = book,
                        coverUrl = coverImageUrlProvider(book, LibraryCoverImageVariant.Grid),
                        imageVariant = LibraryCoverImageVariant.Grid,
                        modifier = Modifier
                            .width(coverWidth)
                            .aspectRatio(LibraryCoverAspectRatio)
                            .semantics { contentDescription = book.libraryDisplayLabel() }
                            .clickable { onShowBook(book) },
                    )
                }
            }
        }
    }
}

private val RelatedCoverGap = 12.dp
