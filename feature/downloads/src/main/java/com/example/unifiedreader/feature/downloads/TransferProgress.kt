package com.example.unifiedreader.feature.downloads

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import com.example.unifiedreader.core.network.BodyProgress
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.withContext
import kotlinx.coroutines.ensureActive
import java.util.Locale

internal data class TransferProgress(val itemId: String, val received: Long, val total: Long?) {
    val label: String
        get() = total?.let { "${size(received)} of ${size(it)}" } ?: size(received)
    val fraction: Float?
        get() = total?.takeIf { it > 0 }?.let { (received.toFloat() / it).coerceIn(0f, 1f) }

    private fun size(bytes: Long): String = when {
        bytes >= MEGABYTE -> String.format(Locale.getDefault(), "%.1f MB", bytes.toDouble() / MEGABYTE)
        bytes >= KILOBYTE -> "${bytes / KILOBYTE} KB"
        else -> "$bytes B"
    }
}

private const val KILOBYTE = 1_000L
private const val MEGABYTE = 1_000_000L

// Byte samples are transient. Only the queue's committed file IDs survive a restart.
private val transfers = MutableStateFlow<Map<String, TransferProgress>>(emptyMap())
internal val liveTransfers = transfers.asStateFlow()

internal suspend fun <T> withTransferProgress(entry: String, item: String, operation: suspend () -> T): T {
    val listener = BodyProgress { received, total ->
        transfers.update { it + (entry to TransferProgress(item, received, total)) }
    }
    try {
        return withContext(listener) {
            // The provider may cancel this child scope and then throw an I/O error.
            // Check this job before crossing back to the still-active worker.
            try {
                operation()
            } catch (failure: java.io.IOException) {
                ensureActive()
                throw failure
            }
        }
    } finally {
        transfers.update { it - entry }
    }
}

internal fun DownloadEntry.runningFraction(sample: TransferProgress?): Float? {
    if (status != DownloadEntryStatus.Running || sample == null || sample.itemId != currentItemId) return null
    return sample.fraction?.takeUnless { sample.itemId in completedItemIds }
}

@Composable
fun DownloadEntriesSnapshot.liveButtonState(): DownloadsButtonState =
    if (entries.any { it.status == DownloadEntryStatus.Running }) buttonState(liveTransfers.collectAsState().value)
    else buttonState
