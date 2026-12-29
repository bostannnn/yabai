package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.fillMaxSize
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppScreenHost
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LoopType
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSideSheetScope
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTonalButton

/** What the journal's side sheet shows. Pages stack: Back returns to the one before, × closes. */
internal sealed interface JournalSheetPage {
    data class Day(val day: JournalActivityDay) : JournalSheetPage

    data class Item(val itemId: String) : JournalSheetPage {
        fun requestRemoval(dismissThen: (() -> Unit) -> Unit, onRemoveItem: (String) -> Unit) {
            // Let disposal submit the draft before the user can confirm deletion.
            dismissThen { onRemoveItem(itemId) }
        }
    }

    /** The finished books carrying one name under Most read. */
    data class Name(val group: JournalMostReadGroup, val row: JournalFacetRow) : JournalSheetPage

    /** Every name of one kind, from its See all. */
    data class AllNames(val group: JournalMostReadGroup) : JournalSheetPage

    /** The period's finished books, or only the ones waiting for a rating. */
    data class Finished(val waitingOnly: Boolean) : JournalSheetPage
    data object Ratings : JournalSheetPage
    data object Stacks : JournalSheetPage
    data object ReadingTime : JournalSheetPage
}

/**
 * The journal's side sheet (a bottom sheet on phones), like the library's book page: a day's
 * books, a name's books, a kind's names, or one book's journal with its rating, review and
 * reading sessions. A rating saves when it is tapped and a review when its field is left.
 */
@Composable
internal fun JournalSheet(
    pages: List<JournalSheetPage>,
    overview: JournalPeriodOverview,
    itemSummaries: List<JournalItemSummary>,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onOpenPage: (JournalSheetPage) -> Unit,
    onFinishedTab: (Boolean) -> Unit,
    onBack: () -> Unit,
    onSaveJournalEntry: (JournalItemRef, Int?, String) -> Unit,
    onRemoveItem: (String) -> Unit,
    onOpenInLibrary: ((ReadableItem) -> Unit)?,
    onDismiss: () -> Unit,
) {
    val closeMissing = if (pages.size > 1) onBack else onDismiss
    val openItem = { id: String -> onOpenPage(JournalSheetPage.Item(id)) }
    JournalSheetFrame(pages, overview, onBack, onDismiss) { page, sheet ->
        val browser = remember(overview, page) { overview.titleBrowser(page) }
        // Each page starts at its top.
        val listState = remember(page) { LazyListState() }
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(start = AppLayout.inset, end = AppLayout.inset, bottom = 28.dp),
        ) {
            when (page) {
                is JournalSheetPage.Day -> dayPage(
                    day = page.day,
                    entries = overview.dayEntries(page.day),
                    coverImageUrlProvider = coverImageUrlProvider,
                    onCoverVisible = onCoverVisible,
                    onOpenItem = openItem,
                )
                is JournalSheetPage.Name -> namePage(
                    page = page,
                    summaries = overview.facetSummaries(page.row),
                    coverImageUrlProvider = coverImageUrlProvider,
                    onCoverVisible = onCoverVisible,
                    onOpenItem = openItem,
                )
                is JournalSheetPage.AllNames -> allNamesPage(overview, page.group, onOpenPage)
                JournalSheetPage.ReadingTime -> readingTimeRows(overview, coverImageUrlProvider, onCoverVisible, openItem)
                JournalSheetPage.Stacks -> ratingStacks(overview, coverImageUrlProvider, onCoverVisible, openItem)
                is JournalSheetPage.Finished, JournalSheetPage.Ratings -> journalTitleBrowser(
                    browser, onFinishedTab, coverImageUrlProvider, onCoverVisible, openItem,
                )
                is JournalSheetPage.Item -> item(key = "item:${page.itemId}") {
                    val summary = itemSummaries.firstOrNull { it.item.itemId == page.itemId }
                    if (summary == null) {
                        // Removed while open: step back, or close when it was the first page.
                        LaunchedEffect(page.itemId) { closeMissing() }
                    } else {
                        JournalItemPage(
                            summary = summary,
                            coverImageUrlProvider = coverImageUrlProvider,
                            onCoverVisible = onCoverVisible,
                            onSaveJournalEntry = onSaveJournalEntry,
                            onOpenInLibrary = onOpenInLibrary?.let { open ->
                                summary.catalogItem?.let { catalogItem -> { open(catalogItem); sheet.dismiss() } }
                            },
                            onRemove = { page.requestRemoval(sheet::dismissThen, onRemoveItem) },
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun JournalSheetFrame(
    pages: List<JournalSheetPage>,
    overview: JournalPeriodOverview,
    onBack: () -> Unit,
    onDismiss: () -> Unit,
    content: @Composable (JournalSheetPage, AppSideSheetScope) -> Unit,
) {
    if (pages.isEmpty()) return
    LoopDetailSheet(onDismissRequest = onDismiss) {
        // Plays the sheet's exit before it closes.
        val dismiss = { dismiss() }
        // Back and Close where every sheet has them; each page's title is its first content.
        AppPanelHeader(
            title = when (val current = pages.last()) {
                is JournalSheetPage.Day -> "${current.day.dayOfMonth} ${longMonthName(current.day.month)} ${current.day.year}"
                is JournalSheetPage.Finished -> "Finished"
                is JournalSheetPage.Item -> "Reading journal"
                JournalSheetPage.Ratings, JournalSheetPage.Stacks -> "Ratings"
                JournalSheetPage.ReadingTime -> "What you read"
                is JournalSheetPage.AllNames -> "Most read"
                else -> null
            },
            prominent = true,
            onBack = if (pages.size > 1) onBack else null,
            onClose = { dismiss() },
        )
        // A page opened from this one slides in from the end and Back slides it out, as a settings page does;
        // the back gesture scrubs to the page before, and the journal under the sheet stays put.
        AppScreenHost(
            screen = pages,
            modifier = Modifier.sheetPage(this, journalPageHeight(pages.singleOrNull(), overview)),
            back = if (pages.size > 1) AppScreenBack(target = pages.dropLast(1), onBack = onBack) else null,
            transitionFor = { from, to -> if (to.size > from.size) AppScreenTransition.Forward else AppScreenTransition.Backward },
        ) { shown ->
            content(shown.last(), this@LoopDetailSheet)
        }
        if (pages.last() is JournalSheetPage.Item) {
            LoopPrimaryAction("Done", AppIcons.Check, dismiss, Modifier.padding(AppLayout.inset))
        }
    }
}

private const val MaxVisibleBooks = 8

private fun Modifier.sheetPage(column: ColumnScope, height: Dp?): Modifier = with(column) {
    if (height == null) weight(1f) else weight(1f, fill = false).heightIn(max = height)
}

/**
 * How tall a short list of books keeps its sheet, or null for a page that takes the full height: the animated
 * host fills its constraints. A longer list, or larger text, scrolls inside the same LazyColumn.
 */
private fun journalPageHeight(page: JournalSheetPage?, overview: JournalPeriodOverview): Dp? {
    // What stands above and below the books, and how many there are.
    val (around, books) = when (page) {
        is JournalSheetPage.Day -> 60.dp to overview.dayEntries(page.day).size
        is JournalSheetPage.Finished -> 104.dp to overview.browserTitles(page.waitingOnly).size
        JournalSheetPage.Ratings -> 36.dp to overview.browserTitles(waitingOnly = null).size
        else -> return null
    }
    return around + 84.dp * books.coerceIn(1, MaxVisibleBooks)
}

private fun LazyListScope.pageTitle(title: String, summary: String?) {
    item(key = "title") {
        Column(modifier = Modifier.padding(bottom = 12.dp)) {
            Text(text = title, style = MaterialTheme.typography.headlineSmall.copy(fontSize = 22.sp, lineHeight = 28.sp), fontWeight = FontWeight.SemiBold)
            summary?.takeIf(String::isNotBlank)?.let { line ->
                Text(text = line, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

private fun LazyListScope.namePage(
    page: JournalSheetPage.Name,
    summaries: List<JournalItemSummary>,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onOpenItem: (String) -> Unit,
) {
    val count = page.group.rows.firstOrNull { it.row.label == page.row.label }?.countLabel
    pageTitle(title = page.row.label, summary = listOfNotNull(page.group.title, count).joinToString(" · "))
    items(summaries, key = { summary -> summary.item.itemId }) { summary ->
        JournalSheetBookRow(
            summary = summary,
            line = summary.finishedAtEpochMillis?.let { "Finished ${formatShortDate(it)}" }.orEmpty(),
            showRate = true,
            coverImageUrlProvider = coverImageUrlProvider,
            onCoverVisible = onCoverVisible,
            onClick = { onOpenItem(summary.item.itemId) },
        )
    }
}

private fun LazyListScope.allNamesPage(
    overview: JournalPeriodOverview,
    group: JournalMostReadGroup,
    open: (JournalSheetPage) -> Unit,
) {
    item {
        val groups = remember(overview) { journalMostReadGroups(overview.topFacets, overview.mediaByItemId()) }
        JournalCategoryTabs(groups, group) { open(JournalSheetPage.AllNames(it)) }
    }
    val maxCount = group.rows.maxOfOrNull { it.row.count }?.coerceAtLeast(1) ?: 1
    items(group.rows, key = { row -> row.row.label }) { row ->
        JournalMostReadRowItem(row = row, maxCount = maxCount, onClick = { open(JournalSheetPage.Name(group, row.row)) })
    }
}

/** A book in a sheet's list: its cover, title, one line, and its stars or Rate. */
@Composable
internal fun JournalSheetBookRow(
    summary: JournalItemSummary,
    line: String,
    showRate: Boolean,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    duration: String? = null,
    coverWidth: Dp = AppBookRowDefaults.coverWidth,
    onClick: () -> Unit,
) {
    AppBookRow(
        title = summary.item.displayTitle,
        titleStyle = LoopType.title.copy(fontSize = 22.sp, lineHeight = 26.sp),
        onClick = onClick,
        cover = {
            JournalCoverArt(
                item = summary.item,
                catalogItem = summary.catalogItem,
                coverImageUrlProvider = coverImageUrlProvider,
                onCoverVisible = onCoverVisible,
                modifier = Modifier
                    .width(coverWidth)
                    .aspectRatio(2f / 3f)
                    .clip(RoundedCornerShape(4.dp)),
            )
        },
        supporting = {
            if (line.isNotBlank()) AppBookRowLine(text = line)
        },
    ) {
        val rating = summary.entry?.rating
        when {
            duration != null -> Text(
                text = duration,
                style = MaterialTheme.typography.titleMedium.copy(fontFeatureSettings = "tnum"),
                fontWeight = FontWeight.Bold,
            )
            rating != null -> Row(verticalAlignment = Alignment.CenterVertically) {
                val tint = LocalLoopColors.current.highlight
                Text(journalRatingValueLabel(rating), color = tint, style = MaterialTheme.typography.titleMedium)
                Icon(AppIcons.Star, contentDescription = "stars", tint = tint, modifier = Modifier.size(AppLayout.gridGap))
            }
            showRate -> Text(
                text = "Rate",
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.SemiBold,
                color = LocalLoopColors.current.action,
            )
        }
    }
}

/** Read-only stars for a rating out of 10. */
@Composable
internal fun JournalStars(
    rating: Int,
    modifier: Modifier = Modifier,
) {
    Row(modifier = modifier, horizontalArrangement = Arrangement.spacedBy(1.dp)) {
        (0 until 5).forEach { index ->
            val filled = (rating - index * 2).coerceIn(0, 2)
            Icon(
                imageVector = when (filled) {
                    2 -> AppIcons.Star
                    1 -> AppIcons.StarHalf
                    else -> AppIcons.StarBorder
                },
                contentDescription = null,
                modifier = Modifier.size(14.dp),
                tint = if (filled > 0) LocalLoopColors.current.highlight else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
            )
        }
    }
}

/** One book's journal: what it is, the rating and review, the reading sessions, and removal. */
@Composable
private fun JournalItemPage(
    summary: JournalItemSummary,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onSaveJournalEntry: (JournalItemRef, Int?, String) -> Unit,
    onOpenInLibrary: (() -> Unit)?,
    onRemove: () -> Unit,
) {
    val item = summary.item
    val entry = summary.entry
    val reviewState = rememberJournalReviewState(
        itemId = item.itemId,
        initialRating = entry?.rating,
        initialReviewText = entry?.reviewText.orEmpty(),
    )
    val latestSave by rememberUpdatedState {
        if (reviewState.editedText && reviewState.reviewText.trim() != entry?.reviewText.orEmpty().trim()) {
            onSaveJournalEntry(item.copy(editRating = false), reviewState.selectedRating, reviewState.reviewText.trim())
        }
    }
    // A review still being typed is kept when the page or the sheet goes away.
    DisposableEffect(item.itemId) { onDispose { latestSave() } }
    Column(verticalArrangement = Arrangement.spacedBy(22.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
            JournalCoverArt(
                item = item,
                catalogItem = summary.catalogItem,
                coverImageUrlProvider = coverImageUrlProvider,
                onCoverVisible = onCoverVisible,
                imageVariant = LibraryCoverImageVariant.Grid,
                modifier = Modifier
                    .width(96.dp)
                    .aspectRatio(2f / 3f)
                    .clip(RoundedCornerShape(6.dp)),
            )
            Column(modifier = Modifier.weight(1f).padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    text = item.displayTitle,
                    style = MaterialTheme.typography.headlineSmall.copy(fontSize = 22.sp, lineHeight = 28.sp),
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 3,
                    overflow = TextOverflow.Ellipsis,
                )
                item.displaySubtitle?.let { subtitle ->
                    Text(text = subtitle, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                itemActivityLine(summary).takeIf(String::isNotBlank)?.let { line ->
                    Text(text = line, style = MaterialTheme.typography.bodySmall.copy(fontSize = 13.sp), color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                onOpenInLibrary?.let { open ->
                    AppTonalButton(onClick = open, modifier = Modifier.padding(top = 8.dp).height(42.dp)) {
                        Icon(imageVector = AppIcons.MenuBook, contentDescription = null, modifier = Modifier.size(18.dp))
                        Text(text = "Open in library", modifier = Modifier.padding(start = 8.dp))
                    }
                }
            }
        }
        JournalItemRating(reviewState.selectedRating) { rating ->
            reviewState.selectedRating = rating
            onSaveJournalEntry(item.copy(editReview = false), rating, reviewState.reviewText.trim())
        }
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            ItemPageLabel("Review")
            JournalReviewField(
                state = reviewState,
                source = item.sourceType,
                showLabel = false,
                modifier = Modifier.onFocusChanged { focus -> if (!focus.hasFocus) latestSave() },
            )
        }
        val sessions = summary.sessions.sortedByDescending(JournalReadingSession::startedAtEpochMillis)
        if (sessions.isNotEmpty()) {
            Column {
                ItemPageLabel("Sessions · ${sessions.size}")
                Spacer(modifier = Modifier.height(4.dp))
                sessions.take(MaxSessionsShown).forEach { session ->
                    Row(modifier = Modifier.fillMaxWidth().padding(vertical = AppLayout.headingGap)) {
                        Text(
                            text = "${formatSessionDay(session.startedAtEpochMillis)} · ${formatJournalTime(session.startedAtEpochMillis)}",
                            modifier = Modifier.weight(1f),
                            style = MaterialTheme.typography.bodyMedium.copy(fontFeatureSettings = "tnum"),
                        )
                        Text(
                            text = listOfNotNull(
                                session.positivePageDelta().takeIf { it > 0 }?.counted("page"),
                                session.durationMillis.takeIf { it > 0L }?.let(::journalOverviewDuration),
                            ).joinToString(" · "),
                            style = MaterialTheme.typography.bodyMedium.copy(fontFeatureSettings = "tnum"),
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
                if (sessions.size > MaxSessionsShown) {
                    Text(
                        text = "and ${sessions.size - MaxSessionsShown} earlier",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
        Box {
            AppTextButton(
                onClick = onRemove,
                colors = AppButtonDefaults.destructiveTextColors(),
            ) {
                Text(text = "Remove from journal", fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
private fun JournalItemRating(rating: Int?, onChange: (Int?) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { ItemPageLabel("Your rating") }
            AppTextButton(onClick = { onChange(null) }, enabled = rating != null) {
                Text("Clear rating", color = if (rating != null) LocalLoopColors.current.action else LocalLoopColors.current.muted)
            }
        }
        JournalRatingEditor(selectedRating = rating, onRatingSelected = onChange)
    }
}

@Composable
private fun ItemPageLabel(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp),
        fontWeight = FontWeight.SemiBold,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
}

/** "Finished 17 Oct · 3 sessions · 1 h 1 min". */
private fun itemActivityLine(summary: JournalItemSummary): String = listOfNotNull(
    summary.finishedAtEpochMillis?.let { "Finished ${formatShortDate(it)}" },
    summary.sessionCount.takeIf { it > 0 }?.counted("session"),
    summary.totalReadingTimeMillis.takeIf { it > 0L }?.let(::formatJournalMinutes),
).joinToString(" · ")

private fun formatSessionDay(epochMillis: Long): String =
    java.text.SimpleDateFormat("EEE d MMM", java.util.Locale.US).format(java.util.Date(epochMillis))

private const val MaxSessionsShown = 20
