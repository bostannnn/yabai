package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSettingsDefaults
import com.example.unifiedreader.ui.components.AppSettingsGroup
import com.example.unifiedreader.ui.components.AppSettingsRowDivider
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

data class SyncSettingsUiState(
    val pendingCount: Int = 0,
    val queuedCount: Int = 0,
    val failedCount: Int = 0,
    val sourceGroups: List<SyncSettingsSourceGroup> = emptyList(),
    /** The day the oldest upload started waiting: "20 Oct". */
    val waitingSinceLabel: String? = null,
    /** When an upload was last tried, from any source: "today at 09:14". */
    val lastAttemptLabel: String? = null,
    /** Uploads for books no longer in their server's library, which no retry delivers. */
    val goneItems: List<SyncSettingsGoneItem> = emptyList(),
    val additional: AdditionalUploads? = null,
    val readingReady: Boolean = true,
    val journal: JournalSnapshot? = null,
) {
    val hasPending: Boolean
        get() = pendingCount > 0

    val goneBookCount: Int = goneItems.distinctBy(SyncSettingsGoneItem::bookKey).size
}

data class SyncSettingsSourceGroup(
    val sourceLabel: String,
    val stateLabel: String,
    val queuedCount: Int,
    val failedCount: Int,
    val lastAttemptLabel: String? = null,
    val lastError: String? = null,
    val items: List<SyncSettingsItemRow> = emptyList(),
    val sourceType: SourceType? = null,
)

/** One upload for a book no longer in the library; [bookKey] tells the books apart. */
data class SyncSettingsGoneItem(
    val bookKey: String,
    val title: String,
    val sourceLabel: String,
    val artifactLabel: String,
    val revision: Any? = null,
)

data class SyncSettingsItemRow(
    val title: String,
    val subtitle: String? = null,
    val artifactLabel: String,
    val stateLabel: String,
    val updatedAtLabel: String? = null,
    /** The book in the catalog, for its cover. */
    val itemId: String? = null,
    val revision: Any? = null,
)

/**
 * What waits to upload to the servers, and why. With nothing waiting it says so. With a queue: how many and
 * since when, when it last tried, Retry now, then each source with its books (a book's reading sessions on
 * one row, beside its cover) and the server's last answer in plain words. Last, the books no longer in the
 * library, with Keep on this device. Only BookOrbit offers Discard.
 */
@Composable
internal fun SyncStatusSettingsPage(
    state: SyncSettingsUiState,
    shared: Boolean,
    onRetrySync: () -> Unit,
    onKeepUploadsOnDevice: () -> Unit,
    contentTopInset: Dp,
    horizontalPadding: Dp,
    modifier: Modifier = Modifier,
    catalog: List<ReadableItem> = emptyList(),
    cover: (@Composable (ReadableItem, Modifier) -> Unit)? = null,
) {
    val books = remember(state.sourceGroups, state.goneItems, catalog, state.journal) { state.uploadBooks(catalog) }
    SettingsPageContainer(
        contentTopInset = contentTopInset,
        modifier = modifier,
        horizontalPadding = horizontalPadding,
    ) {
        val warning = state.additional?.warning
        if (warning != null) ServerProblemText(ServerProblem(warning))
        if (!state.hasPending) {
            when {
                state.checkingUploads -> SettingsPageLine(state.summaryLabel())
                warning == null || state.goneBookCount > 0 -> SyncCurrentHeader(state)
            }
        }
        if (state.hasPending) {
            SyncQueueHeader(state = state) {
                onRetrySync()
                state.additional?.retry?.invoke()
            }
            ListUploadRows(state.additional, catalog)
            state.sourceGroups.forEach { group ->
                key(group.sourceType, group.sourceLabel) {
                    SyncSourceGroup(group, books) { itemId -> SyncBookCover(books[itemId], cover) }
                }
            }
        }
        val (removed, unavailable) = state.goneItems.partition { it.isRemovedReading() }
        if (removed.isNotEmpty()) {
            SyncGoneGroup(state.copy(goneItems = removed, additional = null), books, cover, shared, onKeepUploadsOnDevice)
        }
        if (unavailable.isNotEmpty()) {
            val orbit = state.copy(goneItems = unavailable)
            SyncGoneGroup(orbit, books, cover, shared) { orbit.resolution()?.invoke(true) }
            DiscardGoneUploads(orbit)
        }
    }
}

@Composable
private fun SyncCurrentHeader(state: SyncSettingsUiState) {
    val hasGoneBooks = state.goneBookCount > 0
    val colors = LocalLoopColors.current
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                text = state.headerLabel(), style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.ExtraBold, color = colors.onBackground,
                modifier = Modifier.weight(1f).semantics { heading() },
            )
            if (!hasGoneBooks) Icon(AppIcons.Check, contentDescription = null, tint = colors.positive)
        }
        Text(
            text = if (hasGoneBooks) "Some uploads are unavailable" else "Everything is uploaded",
            style = MaterialTheme.typography.bodyMedium, color = colors.muted,
        )
    }
}

@Composable
private fun SyncGoneGroup(
    state: SyncSettingsUiState,
    books: Map<String, ReadableItem>,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
    shared: Boolean,
    onKeepUploadsOnDevice: () -> Unit,
) {
    val unavailable = state.unavailableSource()
    val rows = state.goneRows(books)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        AppSettingsGroup(label = if (unavailable == null) "No longer in your library" else "Unavailable uploads") {
            rows.forEachIndexed { index, row ->
                if (index > 0) AppSettingsRowDivider(inset = AppSettingsDefaults.dividerInsetNoIcon)
                AppBookRow(
                    title = row.title,
                    cover = { SyncBookCover(books[row.itemId], cover) },
                    supporting = { AppBookRowLine(row.line, maxLines = 2) },
                )
            }
        }
        Text(
            text = if (unavailable != null) {
                "Some books or highlights aren’t available on $unavailable. Sync again to retry. " +
                    "Keep on this device stops the uploads shown here."
            } else {
                "These books left your library on the server. Keep your reading on this device to stop uploads."
            },
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        AppTonalButton(
            onClick = onKeepUploadsOnDevice,
            modifier = Modifier.heightIn(min = SettingsActionButtonMinHeight),
        ) {
            Text(text = if (shared) state.goneItems.keepLabel() else "Keep on this device")
        }
    }
}

@Composable
private fun SyncQueueHeader(
    state: SyncSettingsUiState,
    onRetrySync: () -> Unit,
) {
    val colors = LocalLoopColors.current
    val status = state.pillLabel()
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        FlowRow(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = state.headerLabel(), style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.ExtraBold, color = colors.onBackground,
                modifier = Modifier.semantics { heading(); contentDescription = status },
            )
            AppTextButton(onClick = onRetrySync, colors = AppButtonDefaults.textColors(contentColor = colors.action)) {
                Icon(AppIcons.Refresh, contentDescription = null)
                Text(text = "Retry now", modifier = Modifier.padding(start = AppLayout.headingGap))
            }
        }
        if (state.goneBookCount > 0) SettingsPageLine(state.choiceBreakdown())
        val timing = listOfNotNull(
            state.waitingSinceLabel?.let { "Since $it" },
            state.lastAttemptLabel?.let { "Last tried $it" },
        )
        if (timing.isNotEmpty()) {
            Text(text = timing.joinToString(" · "), style = MaterialTheme.typography.bodyMedium, color = colors.muted)
        }
    }
}

@Composable
private fun SyncSourceGroup(
    group: SyncSettingsSourceGroup,
    books: Map<String, ReadableItem>,
    cover: @Composable (itemId: String?) -> Unit,
) {
    val expanded = rememberSaveable { mutableStateOf(false) }
    val rows = remember(group, books) { group.queueRows(books) }
    val visible = rows.visibleQueueRows(expanded.value)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        AppSettingsGroup(label = group.sourceLabel) {
            visible.forEachIndexed { index, row ->
                if (index > 0) AppSettingsRowDivider(inset = AppSettingsDefaults.dividerInsetNoIcon)
                SyncQueueRowItem(row) { cover(row.itemId) }
            }
            val hiddenCount = rows.size - visible.size
            if (hiddenCount > 0) {
                AppTextButton(
                    onClick = { expanded.value = true },
                    modifier = Modifier.padding(bottom = 14.dp),
                ) { Text("and $hiddenCount more") }
            }
        }
        group.lastError?.let { error -> ServerProblemText(uploadProblem(group.sourceType, error)) }
    }
}

/** Why the uploads wait: a server that doesn't answer in plain words, any other answer as it came. */
internal fun uploadProblem(source: SourceType?, error: String): ServerProblem = if (source == null) {
    ServerProblem(error)
} else {
    serverProblem(source, error, signedIn = true, next = "Uploads wait here until it answers.")
}

@Composable
private fun SyncQueueRowItem(row: SyncQueueRow, cover: @Composable () -> Unit) {
    val colors = LocalLoopColors.current
    AppBookRow(
        title = row.title,
        cover = cover,
        supporting = { AppBookRowLine(row.line, maxLines = 2) },
        trailing = {
            Text(
                text = if (row.failed) "Failed" else "Waiting",
                style = MaterialTheme.typography.labelLarge,
                color = if (row.failed) colors.danger else colors.muted,
            )
        },
    )
}

/** The book's cover; a book the catalog no longer has keeps the space with a book's glyph. */
@Composable
private fun SyncBookCover(book: ReadableItem?, cover: (@Composable (ReadableItem, Modifier) -> Unit)?) {
    val jacket = Modifier.width(AppBookRowDefaults.coverWidth).aspectRatio(2f / 3f)
    if (book != null && cover != null) {
        cover(book, jacket.clearAndSetSemantics {})
    } else {
        val colors = LocalLoopColors.current
        Box(jacket.background(colors.soft, RoundedCornerShape(LoopLayout.paperSampleRadius)), contentAlignment = Alignment.Center) {
            Icon(AppIcons.MenuBook, contentDescription = null, tint = colors.muted)
        }
    }
}

/** "2 waiting since 20 Oct", "1 failed, 1 waiting". */
internal fun SyncSettingsUiState.pillLabel(): String = when {
    goneBookCount > 0 -> choiceBreakdown()
    failedCount > 0 && queuedCount > 0 -> "$failedCount failed, $queuedCount waiting"
    failedCount > 0 -> "$failedCount failed"
    else -> listOfNotNull("$pendingCount waiting", waitingSinceLabel?.let { "since $it" }).joinToString(" ")
}

internal fun SyncSettingsUiState.summaryLabel(): String = when {
    checkingUploads -> "Checking uploads…"
    hasPending && goneBookCount > 0 -> "${pendingCount + goneBookCount} changes waiting"
    pendingCount == 1 -> "1 item waiting to upload"
    pendingCount > 1 -> "$pendingCount items waiting to upload"
    additional?.highlights?.any { it.unavailable } == true -> choiceLabel(goneBookCount)
    unavailableSource() != null -> {
        val unit = if (goneBookCount == 1) "book" else "books"
        if (goneItems.all { it.bookKey in additional?.goneIds.orEmpty() }) {
            "$goneBookCount $unit not available on ${unavailableSource()} now"
        } else "$goneBookCount $unit unavailable now"
    }
    goneBookCount == 1 -> "1 book no longer in your library"
    goneBookCount > 1 -> "$goneBookCount books no longer in your library"
    additional?.warning != null -> "Uploads paused"
    else -> "Up to date"
}

internal fun SyncSettingsUiState.detailLabel(): String = when {
    !readingReady -> "Checking reading uploads"
    additional?.checking == true -> "Checking lists"
    goneBookCount > 0 -> choiceBreakdown()
    failedCount > 0 && queuedCount > 0 -> "$failedCount failed, $queuedCount queued"
    failedCount > 0 -> "$failedCount failed"
    queuedCount > 0 -> "$queuedCount queued"
    else -> "Nothing waiting"
}

internal fun SyncSettingsUiState.headerLabel(): String = when {
    checkingUploads -> summaryLabel()
    goneBookCount > 0 && hasPending -> "${pendingCount + goneBookCount} waiting"
    goneBookCount > 0 -> choiceLabel(goneBookCount)
    hasPending -> "$pendingCount pending"
    else -> summaryLabel()
}

private fun SyncSettingsUiState.choiceBreakdown() =
    if (hasPending) "$pendingCount to upload · ${choiceLabel(goneBookCount)}" else choiceLabel(goneBookCount)
