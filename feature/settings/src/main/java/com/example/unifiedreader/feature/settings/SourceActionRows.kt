package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppSettingsGroup
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSettingsRowDivider
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** What a connected server can do: sync now on a tap, and the pages for its covers and its reading defaults. */
@Composable
internal fun SourceActionRows(entry: SourceSettingsEntry, uploadLabel: String?, onOpen: (SourceTopic) -> Unit) {
    val actions = entry.actions
    AppSettingsGroup {
        SyncRow(
            entry = entry,
            title = "Sync now",
            icon = AppIcons.Refresh,
            // Sync times are kept from 0.17.0 on, so an older install's library has synced before: until the next
            // sync, say what Sync does, not that it never ran.
            idleLine = entry.syncLine(),
            runs = { it == ServerConnectionAction.Sync || it == ServerConnectionAction.FullSync },
            onClick = actions.onSync,
        )
        AppSettingsRowDivider()
        if (uploadLabel != null) {
            ReadingUploadsRow(uploadLabel) { onOpen(SourceTopic.SyncStatus) }
            AppSettingsRowDivider()
        }
        if (entry.canChooseLibraries) {
            LibraryChoiceRow(entry.connection, checkNotNull(actions.libraries).open)
            AppSettingsRowDivider()
        }
        actions.onFastSync?.let { fastSync ->
            SyncRow(
                entry = entry,
                title = "Fast sync",
                icon = LoopIcons.ClockY,
                idleLine = "Only what changed on the server lately",
                runs = { it == ServerConnectionAction.FastSync },
                onClick = fastSync,
            )
            AppSettingsRowDivider()
        }
        val covers = coversLine(entry.connection.coverPreload)
        AppSettingsRow(
            title = SourceTopic.Covers.title,
            icon = LoopIcons.LayerY,
            supporting = covers.text,
            supportingColor = if (covers.isProblem) LocalLoopColors.current.alert else Color.Unspecified,
            supportingContent = entry.connection.coverPreload.takeIf { it.isRunning }?.let { running ->
                { RowProgressBar(running.progressFraction) }
            },
            onClick = { onOpen(SourceTopic.Covers) },
        )
        val grouping = !entry.connection.librarySync?.seriesDefaults.isNullOrEmpty()
        if (grouping || entry.readingDirectionLibraries.isNotEmpty() || entry.readerModeLibraries.isNotEmpty()) {
            AppSettingsRowDivider()
            AppSettingsRow(
                title = SourceTopic.ReadingDefaults.title,
                icon = AppIcons.MenuBook,
                supporting = if (grouping) "Grouping and reading by library" else "Layout and direction by library",
                onClick = { onOpen(SourceTopic.ReadingDefaults) },
            )
        }
    }
}

@Composable
private fun ReadingUploadsRow(label: String, onOpen: () -> Unit) {
    AppSettingsRow(
        title = SourceTopic.SyncStatus.title,
        icon = LoopIcons.RestartY,
        supporting = label,
        onClick = onOpen,
    )
}

internal fun SourceSettingsEntry.syncLine(): String {
    val full = connection.lastFullSyncAt
    val status = when {
        connection.uploadWarning != null -> "Uploads paused"
        full != null -> "Last full sync ${formatSettingsMoment(full)}"
        lastSyncedAtEpochMillis != null -> "Synced ${formatSettingsMoment(lastSyncedAtEpochMillis)}"
        else -> "Gets new and changed books from the server"
    }
    val explanation = sourceType.profile.syncExplanation ?: return status
    return "$status\n$explanation"
}

@Composable
private fun LibraryChoiceRow(connection: RemoteSourceConnectionUiState, choose: () -> Unit) {
    AppSettingsRow(
        title = "Libraries to sync",
        icon = AppIcons.Shelf,
        supporting = connection.libraryChoiceLine(),
        enabled = !connection.isConnecting,
        onClick = choose,
    )
}

/** A sync that starts on a tap. While it runs the row says its step over a bar; while anything else runs it waits. */
@Composable
private fun SyncRow(
    entry: SourceSettingsEntry,
    title: String,
    icon: ImageVector,
    idleLine: String,
    runs: (ServerConnectionAction) -> Boolean,
    onClick: () -> Unit,
) {
    val state = buildServerConnectionActionState(entry.connection.toFormState())
    val running = state.activeAction?.let(runs) == true
    AppSettingsRow(
        title = if (running) "Syncing" else title,
        icon = icon,
        iconTint = LocalLoopColors.current.action,
        supporting = if (running) entry.connection.syncProgressLabel ?: "Asking the server what changed" else idleLine,
        supportingContent = if (running) ({ RowProgressBar(entry.connection.syncProgressFraction) }) else null,
        onClick = if (running) null else onClick,
        enabled = running || state.canSync,
        showChevron = false,
    )
}

internal data class CoversLine(val text: String, val isProblem: Boolean = false)

/** The covers row's line: the job under way, what it left undone, how it went, or what it is for. */
internal fun coversLine(covers: CoverPreloadUiState): CoversLine {
    val running = covers.runningLabel
    val result = covers.result
    val message = covers.message
    return when {
        running != null -> CoversLine(running)
        covers.failedTitleCount > 0 -> CoversLine(failedCoversTitle(covers.failedTitleCount), isProblem = true)
        message != null && covers.isError -> CoversLine(message, isProblem = true)
        result != null && result.total > 0 -> CoversLine("${result.loaded} of ${result.total} loaded in the last run")
        else -> CoversLine(message ?: "Keep covers here for browsing offline")
    }
}

/** "1 cover didn't download", "3 covers didn't download". */
internal fun failedCoversTitle(count: Int): String =
    if (count == 1) "1 cover didn't download" else "$count covers didn't download"

/** A long job's bar under its row's words, as wide as they are; null is the moving bar. */
@Composable
private fun RowProgressBar(fraction: Float?) {
    AppProgressBar(fraction = fraction, modifier = Modifier.fillMaxWidth().padding(top = AppLayout.headingGap))
}
