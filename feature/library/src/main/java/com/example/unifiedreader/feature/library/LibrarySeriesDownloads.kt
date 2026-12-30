package com.example.unifiedreader.feature.library

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.isStreamOnly
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.ui.components.AppDialog
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton
import com.example.unifiedreader.ui.components.LoopIcons
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

/** Queued issues still count until their files arrive. A reread needs the whole series. */
fun librarySeriesMissing(
    issues: List<ReadableItem>,
    progress: Map<String, ItemProgressSummary>,
    onDevice: Set<String>,
): List<ReadableItem> {
    val unread = issues.filterNot { progress[it.id]?.isComplete == true }
    return unread.ifEmpty { issues }.filterNot { it.id in onDevice || it.isStreamOnly() }
}

/** Show the queue only when every missing file has already been requested. */
fun librarySeriesDownloadBatch(
    missing: List<ReadableItem>,
    queued: Set<String>,
    active: Set<String>,
): Pair<List<ReadableItem>, Boolean> {
    val remaining = missing.filterNot { it.id in queued || it.id in active }
    return if (remaining.isEmpty()) missing to missing.isNotEmpty() else remaining to false
}

/** An empty batch means “On this device” only when the entire series can be saved. */
fun librarySeriesDownloadOffer(
    issues: List<ReadableItem>,
    progress: Map<String, ItemProgressSummary>,
    onDevice: Set<String>,
    queued: Set<String>,
    active: Set<String>,
): Pair<List<ReadableItem>, Boolean>? {
    val missing = librarySeriesMissing(issues, progress, onDevice)
    if (missing.isEmpty() && issues.any(ReadableItem::isStreamOnly)) return null
    return librarySeriesDownloadBatch(missing, queued, active)
}

class LibrarySeriesDownloads(
    val missing: List<ReadableItem>,
    val active: Boolean,
    val download: (List<ReadableItem>) -> Unit,
    val sizeLabel: (Long) -> String,
    val sizeOf: suspend (List<ReadableItem>) -> Long? = { null },
    /** Shows the queue, while these files are in it. */
    val openQueue: (() -> Unit)? = null,
)

@Composable
internal fun LibrarySeriesPage.downloadCommand(): LibraryPileCommand? {
    val batch = downloads ?: return null
    return if (batch.missing.isEmpty()) {
        LibraryPileCommand(LoopIcons.Check, "On this device", compact = null)
    } else {
        rememberDownloadCommand(batch, kind)
    }
}

@Composable
private fun rememberDownloadCommand(batch: LibrarySeriesDownloads, kind: LibrarySeriesKind): LibraryPileCommand {
    val items = batch.missing
    var confirming by remember(items, batch.active) { mutableStateOf(false) }
    var submitted by remember(items, batch.active) { mutableStateOf(false) }
    // The queue reports asynchronously. A rejected request never becomes active and must allow a retry.
    if (submitted) LaunchedEffect(Unit) {
        delay(QueueHandoffMillis)
        submitted = false
    }
    val count = formatCount(items.size)
    val label = "Download $count"
    if (confirming) {
        val noun = if (items.size == 1) kind.singular else kind.plural.lowercase()
        SeriesDownloadDialog(
            title = "$label $noun?",
            batch = batch,
            dismiss = { confirming = false },
            confirm = {
                if (confirming && !submitted && !batch.active) {
                    confirming = false
                    submitted = true
                    batch.download(items)
                }
            },
        )
    }
    return if (batch.active) {
        LibraryPileCommand(LoopIcons.Download, "Downloading $count", count, press = batch.openQueue)
    } else {
        LibraryPileCommand(LoopIcons.Download, label, count, press = if (submitted) null else ({ confirming = true }))
    }
}

internal fun seriesSizePrompt(items: List<ReadableItem>): String? {
    val source = items.firstOrNull()?.sourceType ?: return null
    return if (source == SourceType.KAVITA && items.all { it.sourceType == source }) {
        "Asking ${source.displayName()} how large they are"
    } else null
}

@Composable
private fun SeriesDownloadDialog(
    title: String,
    batch: LibrarySeriesDownloads,
    dismiss: () -> Unit,
    confirm: () -> Unit,
) {
    val sizeOf by rememberUpdatedState(batch.sizeOf)
    val label by rememberUpdatedState(batch.sizeLabel)
    val prompt = seriesSizePrompt(batch.missing)
    val size by produceState(prompt, batch.missing) {
        value = prompt
        if (prompt == null) return@produceState
        val bytes = withContext(Dispatchers.Default) { runSuspendCatching { sizeOf(batch.missing) }.getOrNull() }
        value = bytes?.takeIf { it > 0 }?.let(label)
    }
    AppDialog(
        onDismissRequest = dismiss,
        title = { Text(title) },
        text = size?.takeIf { prompt != null }?.let { line -> { Text(line) } },
        confirmButton = { AppDialogConfirmButton("Download", confirm) },
        dismissButton = { AppDialogDismissButton("Not now", dismiss) },
    )
}

private const val QueueHandoffMillis = 2_000L
