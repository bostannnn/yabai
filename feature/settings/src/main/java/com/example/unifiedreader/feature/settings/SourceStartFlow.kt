package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.navigation.SourceMark
import com.example.unifiedreader.feature.navigation.navigationIcon
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Reconnect goes straight to the rejected server’s credentials, even when a session is stored. */
enum class SourceStartMode {
    FirstLaunch,
    AddSource,
    Reconnect,
}

/**
 * "Where are your books?": the servers not connected yet and the files on this device. Picking a
 * server opens its connect page in place, which signs in and then shows the first sync, with the
 * library a tap away. [initialServer] opens straight on that server's page (Connect Kavita from an
 * empty library), and Back from there closes the flow.
 */
@Composable
fun SourceStartFlow(
    mode: SourceStartMode,
    servers: List<SourceSettingsEntry>,
    onImportFile: () -> Unit,
    onServerConnected: (SourceType) -> Unit,
    onOpenLibrary: (SourceType) -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
    initialServer: SourceType? = null,
    catalog: List<ReadableItem> = emptyList(),
    cover: (@Composable (ReadableItem, Modifier) -> Unit)? = null,
) {
    var page by rememberSaveable { mutableStateOf(initialServer) }
    var signingIn by rememberSaveable { mutableStateOf<SourceType?>(null) }
    val cancel = {
        val active = signingIn
        signingIn = null
        servers.firstOrNull { it.sourceType == active }?.actions?.onCancelConnect?.invoke()
        Unit
    }
    val back = {
        cancel()
        if (initialServer == null && page != null) page = null else onClose()
    }
    // A server's page opened from the choices goes back to them; one opened directly closes the flow.
    val pageBack = page?.takeIf { initialServer == null }?.let { AppScreenBack<SourceType?>(target = null) { back() } }
    AppScreenBackHandler(enabled = pageBack == null && (mode != SourceStartMode.FirstLaunch || page != null)) { back() }
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(LocalLoopColors.current.background),
    ) {
        AppScreenHost(
            screen = page,
            back = pageBack,
            transitionFor = { _, to -> if (to != null) AppScreenTransition.Forward else AppScreenTransition.Backward },
            modifier = Modifier.fillMaxSize(),
        ) { shown ->
            val entry = shown?.let { server -> servers.firstOrNull { it.sourceType == server } }
            if (entry == null) {
                SourceStartChoices(
                    mode = mode,
                    servers = servers.filter { it.connection.showSourceChoice(mode, it.lastSyncedAtEpochMillis) },
                    onServerSelected = { server -> page = server },
                    onImportFile = onImportFile,
                    onClose = onClose,
                )
            } else {
                SourceConnectPage(
                    entry = entry,
                    canConnectAnother = servers.any { !it.connection.hasStoredSession && it.sourceType != entry.sourceType },
                    onServerConnected = if (mode == SourceStartMode.Reconnect) { _ -> onClose() } else onServerConnected,
                    reconnect = mode == SourceStartMode.Reconnect,
                    onOpenLibrary = { onOpenLibrary(entry.sourceType) },
                    onConnectAnother = { page = null },
                    onBack = back,
                    signingIn = signingIn == entry.sourceType,
                    onSigningIn = { signingIn = if (it) entry.sourceType else null },
                    cancel = cancel,
                    preview = { SyncedBooks(entry.sourceType, catalog, cover) },
                )
            }
        }
    }
}

@Composable
private fun SourceStartChoices(
    mode: SourceStartMode,
    servers: List<SourceSettingsEntry>,
    onServerSelected: (SourceType) -> Unit,
    onImportFile: () -> Unit,
    onClose: () -> Unit,
) {
    val colors = LocalLoopColors.current
    val firstLaunch = mode == SourceStartMode.FirstLaunch
    SourceStartPage(
        bar = if (firstLaunch) null else SourceStartBar("Add a source", onClose),
        statement = {
            if (firstLaunch) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                ) {
                    Icon(AppIcons.CollectionsBookmark, contentDescription = null, tint = colors.action)
                    Text(
                        "Yabai", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
                        color = colors.onBackground,
                    )
                }
            }
            SourceStartHeadline("Where are\nyour ", accented = "books?", accent = colors.action)
            SourceStartLead("Connect a library or open a file. You can add more sources later.")
        },
    ) {
        servers.forEach { entry ->
            SourceStartChoice(
                source = entry.sourceType,
                title = entry.sourceType.displayName(),
                supporting = if (entry.connection.hasStoredSession) "Finish first sync" else entry.sourceType.profile.startChoiceLine,
                onClick = { onServerSelected(entry.sourceType) },
            )
        }
        SourceStartChoice(
            source = SourceType.LOCAL,
            title = "Files on this device",
            supporting = "Import EPUB, PDF, CBZ or CBR files",
            onClick = onImportFile,
        )
        AppDivider(color = colors.hair)
        if (firstLaunch) {
            LoopSecondaryAction("Not now", onClose, Modifier.fillMaxWidth().padding(top = AppLayout.headingGap))
        }
    }
}

@Composable
private fun SourceStartChoice(
    source: SourceType,
    title: String,
    supporting: String,
    onClick: () -> Unit,
) {
    val colors = LocalLoopColors.current
    val type = MaterialTheme.typography
    AppDivider(color = colors.hair)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = LoopSettingsLayout.choiceMinHeight)
            .padding(vertical = AppLayout.gridGap),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        SourceMark(source)
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = if (startsWide()) type.titleLarge else type.titleMedium, color = colors.onBackground)
            Text(text = supporting, style = type.bodyMedium, color = colors.muted)
        }
        Icon(imageVector = AppIcons.ArrowForward, contentDescription = null, tint = colors.muted)
    }
}

/**
 * A server's connect page. Before signing in: the form. Once signed in from here, it starts the
 * first sync and shows it filling, with Open library ready at once, since books appear as they
 * arrive.
 */
@Composable
private fun SourceConnectPage(
    entry: SourceSettingsEntry,
    canConnectAnother: Boolean,
    reconnect: Boolean,
    onServerConnected: (SourceType) -> Unit,
    onOpenLibrary: () -> Unit,
    onConnectAnother: () -> Unit,
    onBack: () -> Unit,
    signingIn: Boolean,
    onSigningIn: (Boolean) -> Unit,
    cancel: () -> Unit,
    preview: @Composable () -> Unit,
) {
    val connection = entry.connection
    var editingPending by rememberSaveable(entry.sourceType) { mutableStateOf(false) }
    val setSigningIn by rememberUpdatedState(onSigningIn)
    val connected by rememberUpdatedState(onServerConnected)
    LaunchedEffect(signingIn, connection.hasStoredSession, connection.isConnecting, connection.isError) {
        if (signingIn && !connection.isConnecting) {
            setSigningIn(false)
            if (connection.hasStoredSession && !connection.isError) {
                editingPending = false
                connected(entry.sourceType)
                entry.actions.onSync()
            }
        }
    }
    val closeEditor = {
        // Ends a sign-in, and puts the saved server back over anything typed and not sent.
        onSigningIn(false)
        entry.actions.onCancelConnect()
        editingPending = false
    }
    AppScreenBackHandler(enabled = editingPending) { closeEditor() }
    val bar = SourceStartBar(
        title = if (reconnect || editingPending) "Reconnect" else "Add a source",
        onBack = if (editingPending) closeEditor else onBack,
    )
    if (reconnect || editingPending || !connection.hasStoredSession) {
        ConnectionStep(
            entry, bar, cancel,
            initiallyEditing = reconnect || editingPending,
            onCloseForm = closeEditor.takeIf { editingPending },
        ) {
            onSigningIn(true)
            entry.actions.onConnect()
        }
    } else {
        FirstSyncPage(
            entry, bar,
            sync = firstSyncState(connection, entry.lastSyncedAtEpochMillis, startingSync = signingIn),
            onOpenLibrary = onOpenLibrary,
            onConnectAnother = onConnectAnother.takeIf { canConnectAnother },
            onEditDetails = { editingPending = true },
            preview = preview,
        )
    }
}

@Composable
private fun FirstSyncPage(
    entry: SourceSettingsEntry,
    bar: SourceStartBar,
    sync: FirstSyncState,
    onOpenLibrary: () -> Unit,
    onConnectAnother: (() -> Unit)?,
    onEditDetails: () -> Unit,
    preview: @Composable () -> Unit,
) {
    SourceStartPage(
        bar = bar,
        statement = {
            SourceHeading(entry.sourceType, sync.title)
            when {
                sync.failed -> ServerProblemLead(
                    serverProblem(
                        entry.sourceType, sync.detail.orEmpty(), signedIn = true,
                        next = "You're signed in, so you can sync as soon as it answers.",
                    ),
                )
                sync.running -> SourceStartLead("Books appear as they arrive, so you can start reading now.")
                else -> sync.detail?.let { SourceStartLead(it) }
            }
        },
    ) {
        if (!sync.failed && !sync.notStarted) preview()
        if (sync.running) {
            AppProgressBar(fraction = entry.connection.syncProgressFraction, modifier = Modifier.fillMaxWidth())
            Text(
                sync.detail ?: "Syncing", Modifier.padding(top = AppLayout.headingGap, bottom = AppLayout.gridGap),
                style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted,
            )
        }
        val wide = Modifier.fillMaxWidth()
        if (sync.failed || sync.notStarted) {
            LoopPrimaryAction(if (sync.failed) "Try again" else "Sync now", AppIcons.Refresh, entry.actions.onSync, wide)
            LoopSecondaryAction("Edit details", onEditDetails, wide)
            LoopSecondaryAction("Open library", onOpenLibrary, wide)
        } else {
            LoopPrimaryAction("Open library", entry.sourceType.navigationIcon(), onOpenLibrary, wide)
        }
        if (onConnectAnother != null) LoopSecondaryAction("Connect another", onConnectAnother, wide)
    }
}
