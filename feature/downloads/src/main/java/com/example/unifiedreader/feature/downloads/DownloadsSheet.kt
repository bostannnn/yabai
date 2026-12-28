package com.example.unifiedreader.feature.downloads

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyItemScope
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.ResolvedLibraryCover
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.appProgressRing
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/**
 * The Downloads sheet: what is downloading now (a raised block with the file it is on and a progress ring),
 * what waits, what couldn't download and why, and what finished, by day. A finished row opens the
 * book's page; Read on a single book opens it straight away.
 */
@Composable
fun DownloadsSheet(
    snapshot: DownloadEntriesSnapshot,
    queuedFiles: Map<String, Set<String>>,
    itemResolver: (String) -> ReadableItem?,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onDismiss: () -> Unit,
    onCancel: (String) -> Unit,
    onRemove: (String) -> Unit,
    onRetry: (String) -> Unit,
    onClearCompleted: () -> Unit,
    onReadEntry: (String) -> Unit,
    onOpenBookPage: (itemId: String, source: SourceType) -> Unit,
    downloadedItems: List<ReadableItem> = emptyList(),
    onBrowseLibrary: (() -> Unit)? = null,
) {
    AppAdaptiveSheet(
        onDismissRequest = onDismiss,
        options = AppSheetOptions(
            width = AppSideSheetDefaults.downloadsWidth,
            expandable = snapshot.entries.isNotEmpty() || downloadedItems.isNotEmpty(),
        ),
    ) {
        val closeSheet = { dismiss() }
        val openBookPage: (String, SourceType) -> Unit = { itemId, source ->
            dismissThen { onOpenBookPage(itemId, source) }
        }
        AppPanelHeader(
            title = "Downloads",
            prominent = true,
            onClose = closeSheet,
        )
        val rowContext = DownloadRowContext(itemResolver, coverImageUrlProvider, onCoverVisible, queuedFiles)
        if (snapshot.entries.isEmpty()) {
            val browse = onBrowseLibrary?.let { navigate ->
                { dismissThen(navigate) }
            }
            EmptyDownloads(downloadedItems, rowContext, openBookPage, closeSheet, browse)
        } else {
            TransferQueue(snapshot, rowContext, onCancel, onRemove, onRetry, onClearCompleted, onReadEntry, openBookPage)
        }
    }
}

@Composable
private fun TransferQueue(
    snapshot: DownloadEntriesSnapshot,
    rowContext: DownloadRowContext,
    onCancel: (String) -> Unit,
    onRemove: (String) -> Unit,
    onRetry: (String) -> Unit,
    onClearCompleted: () -> Unit,
    onReadEntry: (String) -> Unit,
    openBookPage: (String, SourceType) -> Unit,
) {
    // The clock for "Today" and the times, read again whenever the entries change.
    val now = remember(snapshot) { System.currentTimeMillis() }
    val bySection = remember(snapshot, rowContext.queuedFiles) {
        snapshot.entries.groupBy { it.rowSection(rowContext.queuedFiles[it.id]) }
    }
    val completed = bySection[DownloadsSheetSection.Finished].orEmpty()
    val hasHistory = remember(snapshot) { snapshot.entries.any { it.sheetSection() == DownloadsSheetSection.Finished } }
    val finishedDays = remember(completed, now) { finishedDownloadsByDay(completed, now) }
    val commands = DownloadHistoryActions(onRetry, onRemove, onReadEntry, openBookPage, onClearCompleted)
    LazyColumn(
        modifier = Modifier.fillMaxWidth(),
        contentPadding = PaddingValues(bottom = 24.dp),
    ) {
        bySection[DownloadsSheetSection.Downloading]?.let { entries ->
            items(entries, key = DownloadEntry::id) { entry ->
                DownloadRunningBlock(
                    entry = entry, context = rowContext, onCancel = onCancel, modifier = Modifier.downloadRowMotion(this),
                )
            }
        }
        bySection[DownloadsSheetSection.Waiting]?.let { entries ->
            sectionHeading(DownloadsSheetSection.Waiting, entries.size)
            items(entries, key = DownloadEntry::id) { entry ->
                val item = rowContext.displayItem(entry)
                DownloadRow(
                    entry = entry, item = item, line = entry.waitingLabel(item), context = rowContext,
                    modifier = Modifier.downloadRowMotion(this),
                ) {
                    if (entry.canCancel) AppIconButton(onClick = { onCancel(entry.id) }) {
                        Icon(
                            imageVector = AppIcons.Close,
                            contentDescription = "Cancel download",
                            modifier = Modifier.size(20.dp),
                        )
                    }
                }
            }
        }
        bySection[DownloadsSheetSection.Failed]?.let { entries ->
            sectionHeading(DownloadsSheetSection.Failed, entries.size)
            items(entries, key = DownloadEntry::id) { entry ->
                DownloadRow(
                    entry = entry,
                    item = rowContext.displayItem(entry),
                    line = entry.attentionLabel(rowContext.queuedFiles[entry.id].orEmpty(), now),
                    onClick = entry.retainedBookAction(rowContext.queuedFiles[entry.id], openBookPage),
                    lineIsError = true,
                    context = rowContext,
                    modifier = Modifier.downloadRowMotion(this),
                ) {
                    RetryAndRemove(entry = entry, onRetry = onRetry, onRemove = onRemove)
                }
            }
        }
        // Removed downloads still belong to Clear history, even when none remain on device.
        if (hasHistory) downloadHistory(finishedDays, now, rowContext, commands)
    }
}

private data class DownloadHistoryActions(
    val retry: (String) -> Unit,
    val remove: (String) -> Unit,
    val read: (String) -> Unit,
    val open: (String, SourceType) -> Unit,
    val clear: () -> Unit,
)

private fun LazyListScope.downloadHistory(
    days: List<DownloadsDayGroup>,
    now: Long,
    context: DownloadRowContext,
    actions: DownloadHistoryActions,
) {
    val entries = days.flatMap { it.entries }
    val attention = entries.filter { it.status == DownloadEntryStatus.Canceled }
    if (attention.isNotEmpty()) {
        sectionHeading(DownloadsSheetSection.Finished, attention.size, "Stopped")
        items(attention, key = DownloadEntry::id) { entry ->
            val book = context.displayItem(entry)
            DownloadRow(
                entry, book, entry.finishedLabel(book, now), context,
                onClick = { actions.open(entry.selectedItemId, entry.sourceType) },
                modifier = Modifier.downloadRowMotion(this),
            ) { RetryAndRemove(entry, actions.retry, actions.remove) }
        }
    }
    val ready = entries.size - attention.size
    val verified = entries.all { it.status != DownloadEntryStatus.Completed || it.id in context.queuedFiles }
    if (ready > 0) sectionHeading(DownloadsSheetSection.Finished, ready, if (verified) "On device" else "Finished")
    days.forEach { day ->
        val books = day.entries.filter { it.status == DownloadEntryStatus.Completed }
        if (books.isNotEmpty() && days.size > 1) item(key = "day-${day.label}") { AppSheetLabel(text = day.label) }
        items(books, key = DownloadEntry::id) { entry ->
            val item = context.displayItem(entry)
            val available = entry.availableOffline(context.queuedFiles[entry.id])
            val detail = entry.finishedLabel(item, now)
            DownloadRow(
                entry, item, if (available) "Available offline · $detail" else detail, context,
                onClick = { actions.open(entry.selectedItemId, entry.sourceType) },
                modifier = Modifier.downloadRowMotion(this),
            ) {
                if (available && entry.opensDirectly) {
                    AppTextButton(onClick = { actions.read(entry.id) }) {
                        Icon(AppIcons.MenuBook, null, Modifier.size(18.dp))
                        Text("Read", Modifier.padding(start = AppLayout.headingGap))
                    }
                } else {
                    Icon(AppIcons.NavigateNext, null)
                }
            }
        }
    }
    item(key = "history-note") {
        Column(Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap)) {
            AppDivider(color = LocalLoopColors.current.hair)
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text("Files stay on this device.", Modifier.weight(1f),
                    style = MaterialTheme.typography.bodySmall, color = LocalLoopColors.current.muted)
                AppTextButton(onClick = actions.clear) { Text("Clear history", fontWeight = FontWeight.SemiBold) }
            }
        }
    }
}

/** A download moves between sections (running, finished, failed) and leaves on Clear list instead of cutting. */
private fun Modifier.downloadRowMotion(scope: LazyItemScope): Modifier = with(scope) {
    this@downloadRowMotion.animateItem(
        fadeInSpec = AppMotion.effects(),
        placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
        fadeOutSpec = AppMotion.effects(),
    )
}

private val RunningPanelMargin = 12.dp

/** What every row needs to draw its cover and title. */
internal class DownloadRowContext(
    private val itemResolver: (String) -> ReadableItem?,
    val coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    val onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    val queuedFiles: Map<String, Set<String>>,
) {
    fun displayItem(entry: DownloadEntry): ReadableItem? = entry.displayItemForDownloads(itemResolver)
}

private fun LazyListScope.sectionHeading(
    section: DownloadsSheetSection,
    count: Int,
    label: String? = null,
) {
    item(key = "section-${section.name}-$label") {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 44.dp)
                .padding(start = AppLayout.inset, end = 8.dp, top = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val title = label ?: when (section) {
                DownloadsSheetSection.Waiting -> "In queue"
                DownloadsSheetSection.Failed -> "Needs attention"
                else -> section.title
            }
            // Two levels in this sheet: a section over its days, so the section takes the page's
            // group label and a day the sheet's label.
            Text(
                text = "$title  $count",
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
                color = LocalLoopColors.current.onBackground, modifier = Modifier.weight(1f),
            )
        }
    }
}

@Composable
private fun DownloadRunningBlock(
    entry: DownloadEntry,
    context: DownloadRowContext,
    onCancel: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val item = context.displayItem(entry)
    val sample = liveTransfers.collectAsState().value[entry.id]?.takeIf { it.itemId == entry.currentItemId }
    // The worker clears the byte sample before the queue publishes the completed file.
    val lastSample = remember(entry.id, entry.currentItemId) { mutableStateOf<TransferProgress?>(null) }
    if (sample != null) SideEffect { lastSample.value = sample }
    val progress = entry.fileProgressFraction(sample ?: lastSample.value)
    val detail = listOfNotNull(sample?.label, entry.fileProgressLabel()).joinToString(" · ")
    val colors = LocalLoopColors.current
    AppPanel(modifier.fillMaxWidth().padding(horizontal = RunningPanelMargin, vertical = LoopLayout.segmentInset)) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(AppBookRowDefaults.coverGap),
            horizontalArrangement = Arrangement.spacedBy(AppBookRowDefaults.coverGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            DownloadCover(item = item, entry = entry, context = context, width = 64.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                Text(
                    "Downloading",
                    color = colors.action, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold,
                )
                val title = entry.currentItemTitle?.takeIf(String::isNotBlank) ?: item?.libraryPrimaryText() ?: entry.selectedItemTitle
                Text(
                    title, style = AppBookType.title(title).copy(fontSize = 26.sp, lineHeight = 29.sp), color = colors.onBackground,
                    maxLines = 3, overflow = TextOverflow.Ellipsis,
                )
                (detail.takeIf(String::isNotBlank) ?: downloadItemDetail(item))?.let {
                    Text(it, color = colors.muted, style = MaterialTheme.typography.labelLarge.copy(fontFeatureSettings = "tnum"))
                }
            }
            TransferControl(entry, progress, onCancel)
        }
    }
}

@Composable
private fun TransferControl(entry: DownloadEntry, progress: Float?, onCancel: (String) -> Unit) {
    val ink = LocalLoopColors.current.action
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(LoopLayout.segmentInset)) {
        val ring = Modifier.size(48.dp).appProgressRing(progress, diameter = 44.dp)
        if (entry.canCancel) {
            AppIconButton(onClick = { onCancel(entry.id) }, modifier = ring) {
                Icon(AppIcons.Stop, contentDescription = "Stop", tint = ink)
            }
        } else {
            Box(ring)
        }
        progress?.let {
            Text(
                text = java.text.NumberFormat.getPercentInstance().format(it),
                style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, color = ink,
            )
        }
    }
}

/** A retained offline book still has its [item] after its history [entry] is cleared. */
@Composable
internal fun DownloadRow(
    entry: DownloadEntry?,
    item: ReadableItem?,
    line: String,
    context: DownloadRowContext,
    lineIsError: Boolean = false,
    onClick: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
    trailing: @Composable RowScope.() -> Unit,
) {
    // A flat row on the sheet: its text on the sheet's inset, the ripple a little wider.
    val status = entry?.status ?: DownloadEntryStatus.Completed
    AppBookRow(
        title = item?.libraryPrimaryText() ?: requireNotNull(entry).selectedItemTitle,
        titleStyle = LoopType.title.copy(fontSize = 22.sp, lineHeight = 26.sp),
        titleMaxLines = 2,
        modifier = modifier.padding(horizontal = 8.dp),
        onClick = onClick,
        contentPadding = PaddingValues(start = AppLayout.inset - 8.dp, end = 4.dp, top = 6.dp, bottom = 6.dp),
        cover = { DownloadCover(item = item, entry = entry, context = context, width = AppBookRowDefaults.coverWidth) },
        supporting = {
            AppBookRowLine(
                text = line,
                color = when {
                    lineIsError || status == DownloadEntryStatus.Canceled -> LocalLoopColors.current.danger
                    status == DownloadEntryStatus.Completed -> LocalLoopColors.current.positive
                    else -> LocalLoopColors.current.muted
                },
                // An error, or a stopped download beside its two buttons, wraps instead of losing its end.
                maxLines = when {
                    lineIsError -> 3
                    status == DownloadEntryStatus.Canceled || status == DownloadEntryStatus.Canceling -> 2
                    else -> 1
                },
            )
        },
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, content = trailing)
    }
}

@Composable
internal fun DownloadCover(
    item: ReadableItem?,
    entry: DownloadEntry?,
    context: DownloadRowContext,
    width: Dp,
    modifier: Modifier = Modifier,
) {
    Box(modifier = modifier.size(width = width, height = width * 1.5f)) {
        if (item != null) {
            LaunchedEffect(item.id) {
                context.onCoverVisible(item, LibraryCoverImageVariant.ShelfRow)
            }
            ResolvedLibraryCover(
                item = item,
                coverImageUrlProvider = context.coverImageUrlProvider,
                imageVariant = LibraryCoverImageVariant.ShelfRow,
                showReadBadge = false,
                modifier = Modifier.fillMaxSize(),
            )
        } else {
            Icon(
                imageVector = if (entry?.status == DownloadEntryStatus.Failed) AppIcons.ErrorOutline else AppIcons.Download,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.align(Alignment.Center),
            )
        }
    }
}

@Composable
private fun RetryAndRemove(
    entry: DownloadEntry,
    onRetry: (String) -> Unit,
    onRemove: (String) -> Unit,
) {
    if (entry.canRetry) {
        AppTextButton(onClick = { onRetry(entry.id) }) {
            Text("Retry", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
        }
    }
    if (entry.canRemove) {
        // Deletes the files this download got.
        AppIconButton(onClick = { onRemove(entry.id) }) {
            Icon(
                imageVector = AppIcons.Delete,
                contentDescription = "Remove download and its files",
                modifier = Modifier.size(20.dp),
            )
        }
    }
}
