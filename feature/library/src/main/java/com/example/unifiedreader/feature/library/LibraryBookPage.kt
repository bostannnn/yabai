package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.AppSideSheetScope
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.BookFilmEnabled
import com.example.unifiedreader.ui.components.BookPagePlace
import com.example.unifiedreader.ui.components.LocalAppBookPlaces
import com.example.unifiedreader.ui.components.LoopActionKey
import com.example.unifiedreader.ui.components.LoopBookHeading
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.LoopProgress
import com.example.unifiedreader.ui.components.LoopSectionTitle
import com.example.unifiedreader.ui.theme.LocalLoopColors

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
    onOpen: (ReadableItem) -> Unit,
    onShowBook: (ReadableItem) -> Unit,
    onDeleteImported: (ReadableItem) -> Unit,
    onDismiss: () -> Unit,
    onBack: (() -> Unit)? = null,
    onFilterByTag: ((LibraryBrowseChip) -> Unit)? = null,
    // "See all" on the series row; given the page's book.
    onSeeAllInSeries: ((ReadableItem) -> Unit)? = null,
) {
    val again = LocalLibraryReadAgain.current
    val progress = actionContext.progressByItemId[item.id]
    // Keep the ready rows as well as the scroll offset on Back. A temporarily shorter list
    // would otherwise clamp the restored offset while we compare the library off the UI thread.
    val scrolls = remember { mutableMapOf<String, LazyListState>() }
    val related = rememberBookPageRelated(item, relatedPool)
    val description = rememberLibraryBookDescription(item)
    val text = remember(item, progress, related.seriesPosition, description.text) {
        libraryBookPageText(item, progress, related.seriesPosition, description = description.text)
    }
    var confirmRemove by remember(item.id) { mutableStateOf(false) }
    val inset = bookPageInset()
    val options = AppSheetOptions(
        width = AppSideSheetDefaults.detailWidth,
        wideInsets = PaddingValues(horizontal = AppSideSheetDefaults.margin, vertical = LoopLayout.bookActionTopInset),
        containerColor = LocalLoopColors.current.background,
    )
    val origin = rememberBookOrigin(item.id)
    val shown = origin?.takeIf { it.id == item.id }
    val stack = rememberSeriesStack(item, shown?.stack, actionContext)
    val places = LocalAppBookPlaces.current
    val canLift = BookFilmEnabled && !item.isSeriesContainer && !LocalLoopColors.current.highContrast
    LoopDetailSheet(onDismissRequest = onDismiss, origin = origin?.place, showsOrigin = shown != null, options = options) {
        BookPageHeader(item, onBack)
        BookPageBody(
            item, actionContext, related, text, description.loading, stack, progress,
            scrolls.getOrPut(item.id) { LazyListState() }, inset, onShowBook, onFilterByTag,
            onSeeAll = onSeeAllInSeries?.let { seeAll -> { seeAll(item); dismiss() } },
            onRemoveImported = { confirmRemove = true },
        )
        BookPagePrimaryAction(item, text.primaryAction, inset) {
            openLibraryBook(item, progress, again, onOpen)
            if (canLift && android.animation.ValueAnimator.areAnimatorsEnabled() && places?.placeToLeave(item.id) != null) {
                fadeAway()
            } else {
                dismiss()
            }
        }
    }
    if (confirmRemove) {
        LibraryDeleteImportedItemDialog(
            item = item,
            onDismiss = { confirmRemove = false },
            onConfirmDelete = { removed ->
                confirmRemove = false
                onDeleteImported(removed)
                onDismiss()
            },
        )
    }
}

@Composable
internal fun bookPageInset(): Dp = if (isLibraryCompactWindow()) AppLayout.inset else LoopLayout.bookWideInset

/** What a kit row, which has the sheets' own inset, needs more to stand in line with this page. */
@Composable
internal fun bookPageRowInset(): Dp = bookPageInset() - AppLayout.inset

@Composable
private fun AppSideSheetScope.BookPageBody(
    item: ReadableItem,
    actionContext: LibraryItemActionContext,
    related: LibraryBookPageRelated,
    text: LibraryBookPageText,
    descriptionLoading: Boolean,
    stack: LibrarySeriesStack?,
    progress: ItemProgressSummary?,
    scroll: LazyListState,
    inset: Dp,
    onShowBook: (ReadableItem) -> Unit,
    onFilterByTag: ((LibraryBrowseChip) -> Unit)?,
    onSeeAll: (() -> Unit)?,
    onRemoveImported: () -> Unit,
) {
    LazyColumn(
        state = scroll,
        modifier = Modifier.weight(1f),
        contentPadding = PaddingValues(bottom = 24.dp),
    ) {
        item(key = "top:${item.id}") {
            LibraryBookPageTop(
                item = item,
                stack = stack,
                text = text,
                partialDownload = related.partialDownloadLabel(actionContext.locallyAvailableItemIds),
                progress = progress,
                actionContext = actionContext,
                onSeries = onSeeAll?.takeUnless { item.isSeriesContainer },
            )
        }
        bookPageReadingOptions(item, actionContext, inset)
        item(key = "about") {
            LibraryBookPageAbout(
                text = text, source = item.sourceType, descriptionLoading = descriptionLoading,
                filterPanels = actionContext.bookFilterPanels, onFilterByTag = onFilterByTag,
            )
        }
        bookPageLists(item, actionContext) { dismiss() }
        bookPageRelatedRows(related, onShowBook, onSeeAll)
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
                                LibraryBookFileAction.RemoveImported -> onRemoveImported
                                else -> { -> actionContext.onDeleteDownloadedItem(item) }
                            },
                        )
                    }
                }
            }
        }
    }
}

private fun headingMetadata(
    item: ReadableItem,
    progress: ItemProgressSummary?,
): String = buildList {
    add(item.format.name)
    libraryItemPageCount(item, progress)?.let { count ->
        add(if (count == 1) "1 page" else "$count pages")
    }
}.joinToString(" · ")

@Composable
private fun LibraryBookPageTop(
    item: ReadableItem,
    stack: LibrarySeriesStack?,
    text: LibraryBookPageText,
    partialDownload: String?,
    progress: ItemProgressSummary?,
    actionContext: LibraryItemActionContext,
    onSeries: (() -> Unit)?,
) {
    val colors = LocalLoopColors.current
    val metadata = if (item.isSeriesContainer) {
        text.seriesLine ?: "Series"
    } else {
        headingMetadata(item, progress)
    }
    val series = text.seriesLine.takeUnless { item.isSeriesContainer }
    Column(
        Modifier.padding(horizontal = bookPageInset()).padding(top = AppLayout.gridGap, bottom = AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        LoopBookHeading(text.title, metadata, text.creators, series, onSeries) { jacket ->
            BookCover(
                item = item,
                imageVariant = LibraryCoverImageVariant.GridLarge,
                pile = item.isSeriesContainer,
                pileToStart = item.isComicSeries && actionContext.seriesReadingDirectionFor(item) == ComicReadingDirection.RTL,
                stack = stack,
                modifier = jacket.then(rememberBookJacket(item.id, BookPagePlace).modifier),
            )
        }
        if (partialDownload != null) {
            Text(partialDownload, style = MaterialTheme.typography.bodyMedium, color = colors.muted)
        }
        val reading = progress?.takeIf { it.hasStarted || it.isComplete }
        if (!item.isSeriesContainer && reading != null) {
            BookProgressRow(item, reading, text.progressCaption, actionContext)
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

@Composable
private fun BookProgressRow(
    item: ReadableItem,
    progress: ItemProgressSummary,
    caption: String?,
    actionContext: LibraryItemActionContext,
) {
    val colors = LocalLoopColors.current
    Column {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 44.dp),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                progress.percentLabel, style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.ExtraBold, letterSpacing = (-0.6).sp, color = colors.onBackground,
            )
            Text(
                caption.orEmpty(), modifier = Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium, color = colors.muted,
            )
            if (libraryBookCanMarkUnread(item, progress)) {
                AppTextButton(
                    onClick = { actionContext.onSetReadStatus(item, false) },
                    colors = AppButtonDefaults.textColors(contentColor = colors.muted),
                    contentPadding = PaddingValues(),
                ) { Text("Mark unread", fontWeight = FontWeight.SemiBold, fontSize = 13.sp) }
            }
        }
        LoopProgress(progress.fraction)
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
            BookPageAction(label = "Mark finished", icon = LoopIcons.Finish) { actionContext.onSetReadStatus(item, true) }
        LibraryBookReadAction.MarkUnread ->
            BookPageAction(label = "Mark unread", icon = LoopIcons.Redo) { actionContext.onSetReadStatus(item, false) }
        null -> null
    }
    val files = libraryBookFileActions(item, actionContext).mapNotNull { action ->
        when (action) {
            LibraryBookFileAction.Downloading ->
                BookPageAction(label = "Downloading", icon = LoopIcons.History, enabled = false, onClick = {})
            LibraryBookFileAction.Download ->
                BookPageAction(label = "Download", icon = LoopIcons.Download) { actionContext.onDownloadItem(item) }
            LibraryBookFileAction.RemoveImported,
            LibraryBookFileAction.RemoveDownload -> null
        }
    }
    // A cached server copy can still be removed below. It has no second download action.
    val saved = if (files.isEmpty() && !item.isLocalImport && actionContext.isDownloaded(item)) {
        val downloads = actionContext.onOpenDownloads
        BookPageAction("On device", LoopIcons.Saved, enabled = downloads != null, onClick = downloads ?: {})
    } else null
    val addToList = actionContext.onAddToList?.let { onAddToList ->
        BookPageAction(label = "Add to list", icon = LoopIcons.Addlist) { onAddToList(item) }
    }
    return listOfNotNull(read) + files + listOfNotNull(saved, addToList)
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
            .padding(horizontal = bookPageRowInset())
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

/** A row of covers, three across with 12 dp between them; a cover shows that book's page. */
@Composable
internal fun LibraryBookPageRow(
    title: String,
    books: List<ReadableItem>,
    onShowBook: (ReadableItem) -> Unit,
    modifier: Modifier = Modifier,
    onSeeAll: (() -> Unit)? = null,
) {
    Column(modifier = modifier.fillMaxWidth()) {
        AppSheetDivider()
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = bookPageRowInset(), end = 8.dp),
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
            val inset = bookPageInset()
            val coverWidth: Dp = (maxWidth - inset * 2 - RelatedCoverGap * 2) / 3
            LazyRow(
                contentPadding = PaddingValues(horizontal = inset),
                horizontalArrangement = Arrangement.spacedBy(RelatedCoverGap),
            ) {
                items(books, key = ReadableItem::id) { book ->
                    Column(
                        Modifier.width(coverWidth).clickable(role = Role.Button) { onShowBook(book) },
                        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                    ) {
                        BookCover(
                            item = book,
                            imageVariant = LibraryCoverImageVariant.Grid,
                            modifier = Modifier.fillMaxWidth().aspectRatio(LibraryCoverAspectRatio)
                                .clearAndSetSemantics { contentDescription = book.libraryDisplayLabel() },
                        )
                        Text(
                            book.libraryBookTitle(),
                            style = AppBookType.title(book.libraryBookTitle()).copy(fontSize = 17.sp, lineHeight = 19.sp),
                            maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.clearAndSetSemantics {},
                        )
                    }
                }
            }
        }
    }
}

private val RelatedCoverGap = 12.dp
