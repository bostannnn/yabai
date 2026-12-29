package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.navigation.SourceBookPreview
import com.example.unifiedreader.feature.navigation.SourceMark
import com.example.unifiedreader.ui.components.AppDialog
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppStatusTone
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.components.appTextButtonOnEdge
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * One remote source. Connected: the server, which opens its account, what it holds, then the rows that sync it
 * and open its covers and reading defaults. Not connected, it is the sign-in form.
 */
@Composable
internal fun SourceSettingsPage(
    entry: SourceSettingsEntry,
    catalog: List<ReadableItem>,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
    onOpen: (SourceTopic) -> Unit,
    contentTopInset: Dp,
    horizontalPadding: Dp,
    modifier: Modifier = Modifier,
) {
    SettingsPageContainer(
        contentTopInset = contentTopInset,
        modifier = modifier,
        horizontalPadding = horizontalPadding,
    ) {
        val connection = entry.connection
        if (!connection.hasStoredSession) {
            SourceSignIn(entry)
            return@SettingsPageContainer
        }
        // A sync or a connection that went wrong says so here, above everything it affects.
        connection.message?.takeIf { connection.isError }?.let { message ->
            val offline = entry.connectivity == SourceConnectivityState.Offline
            ServerProblemText(serverProblem(entry.sourceType, message, signedIn = true, unreachable = offline))
        }
        ServerRow(entry, onEdit = { onOpen(SourceTopic.Account) })
        ServerNotices(connection)
        SourceLibraryPreview(entry, catalog, cover)
        SourceActionRows(entry, onOpen)
    }
}

/** A server you haven't signed in to: whose page this is, what signing in brings, and the form. */
@Composable
private fun SourceSignIn(entry: SourceSettingsEntry) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        SourceMark(entry.sourceType)
        Text(
            entry.sourceType.signInLine(),
            modifier = Modifier.weight(1f, fill = false).widthIn(max = LoopSettingsLayout.formWidth),
            style = MaterialTheme.typography.bodyMedium,
            color = LocalLoopColors.current.muted,
        )
    }
    ServerConnectionForm(
        state = entry.connection.toFormState(),
        actions = entry.actions,
        onConnect = entry.actions.onConnect,
        onCancelConnect = entry.actions.onCancelConnect,
    )
}

/**
 * Edit account: the saved server in the sign-in form. A reconnect that works closes the page ([onDone]); one that
 * doesn't says why and keeps what you typed.
 */
@Composable
internal fun SourceAccountPage(
    entry: SourceSettingsEntry,
    onDone: () -> Unit,
    contentTopInset: Dp,
    horizontalPadding: Dp,
) {
    val connection = entry.connection
    var submitted by rememberSaveable(entry.sourceType) { mutableStateOf(false) }
    val done by rememberUpdatedState(onDone)
    LaunchedEffect(submitted, connection.isConnecting, connection.hasStoredSession, connection.isError) {
        if (submitted && !connection.isConnecting) {
            submitted = false
            if (connection.hasStoredSession && !connection.isError) done()
        }
    }
    SettingsPageContainer(contentTopInset = contentTopInset, horizontalPadding = horizontalPadding) {
        ServerConnectionForm(
            state = connection.toFormState(),
            actions = entry.actions,
            onConnect = {
                submitted = true
                entry.actions.onConnect()
            },
            onCancelConnect = {
                submitted = false
                entry.actions.onCancelConnect()
            },
        )
        entry.actions.libraries?.let { actions ->
            RemoveServer(entry) {
                actions.remove()
                onDone()
            }
        }
    }
}

@Composable
private fun RemoveServer(entry: SourceSettingsEntry, remove: () -> Unit) {
    var confirm by rememberSaveable(entry.sourceType) { mutableStateOf(false) }
    val connection = entry.connection
    val enabled = connection.hasStoredSession && !connection.isConnecting && !connection.isRemoving &&
        connection.coverPreload.canClearCache
    AppTextButton(onClick = { confirm = true }, modifier = Modifier.appTextButtonOnEdge(), enabled = enabled) {
        Text("Remove server", color = LocalLoopColors.current.alert)
    }
    if (confirm) {
        val close = { confirm = false }
        AppDialog(
            onDismissRequest = close,
            title = { Text("Remove ${entry.sourceType.displayName()}?") },
            text = { Text("This removes the saved key, books and downloads from this device. Your server stays unchanged.") },
            dismissButton = { AppDialogDismissButton("Cancel", close) },
            confirmButton = {
                AppDialogConfirmButton(
                    "Remove",
                    onClick = {
                        close()
                        remove()
                    },
                    destructive = true,
                    enabled = enabled,
                )
            },
        )
    }
}

/** A connected server's state as the source page shows it: Connected, Offline or Checking. */
internal fun serverConnectionStatus(connectivity: SourceConnectivityState): SourceHubStatus = when (connectivity) {
    // Offline is a state, not an error: the same quiet tone as Checking (design system, AppStatusPill).
    SourceConnectivityState.Offline -> SourceHubStatus("Offline", AppStatusTone.Neutral)
    SourceConnectivityState.Checking -> SourceHubStatus("Checking", AppStatusTone.Neutral)
    else -> SourceHubStatus("Connected", AppStatusTone.Good)
}

/** "reader · backup books.example.com": who is signed in, and the second address if there is one. */
internal fun serverAccountLine(connection: RemoteSourceConnectionUiState): String? = listOfNotNull(
    connection.username.takeIf(String::isNotBlank),
    connection.backupBaseUrl.takeIf(String::isNotBlank)?.let { "backup ${settingsHostLabel(it)}" },
).joinToString(" · ").ifEmpty { null }

/** The server itself: its mark, its address, its state and account. The whole row opens the account. */
@Composable
private fun ServerRow(entry: SourceSettingsEntry, onEdit: () -> Unit) {
    val connection = entry.connection
    val status = serverConnectionStatus(entry.connectivity)
    AppSettingsRow(
        title = settingsHostLabel(connection.baseUrl).ifBlank { entry.sourceType.displayName() },
        supporting = listOfNotNull(status.label, serverAccountLine(connection)).joinToString(" · "),
        supportingTone = status.tone,
        onClick = onEdit.takeUnless { connection.isRemoving },
        showChevron = false,
        leading = { SourceRowMark(entry) },
        trailing = {
            Icon(AppIcons.Edit, contentDescription = SourceTopic.Account.title, tint = LocalLoopColors.current.action)
        },
    )
}

/** A row's leading slot is made for a drag handle, which overhangs its line; the mark stands on it. */
@Composable
private fun SourceRowMark(entry: SourceSettingsEntry) {
    SourceMark(entry.sourceType, Modifier.padding(start = AppLayout.headingGap))
}

@Composable
internal fun ServerNotices(connection: RemoteSourceConnectionUiState, modifier: Modifier = Modifier) {
    if (!connection.hasStoredSession || (connection.downloadWarning == null && !connection.newerThanTested)) return
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        connection.downloadWarning?.let { ServerProblemText(ServerProblem(it)) }
        connection.versionLine?.let { SettingsPageLine(it) }
    }
}

/** A line of the page's own, aligned with the group headings. */
@Composable
internal fun SettingsPageLine(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
}

@Composable
private fun SourceLibraryPreview(
    entry: SourceSettingsEntry,
    catalog: List<ReadableItem>,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
) {
    val preview = remember(entry.sourceType, catalog) { SourceBookPreview(entry.sourceType, catalog) }
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        AppSectionHeading("Library", count = preview.label)
        if (cover != null && preview.sample.isNotEmpty()) {
            Row(
                Modifier.fillMaxWidth().clearAndSetSemantics {},
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) {
                preview.sample.forEach { item ->
                    cover(
                        item,
                        Modifier.weight(1f, fill = false).widthIn(max = LoopSettingsLayout.previewCoverWidth).aspectRatio(2f / 3f),
                    )
                }
            }
        }
    }
}
