package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.navigation.navigationIcon
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppTonalIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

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
    SourceStartPage(onBack = onClose.takeIf { mode != SourceStartMode.FirstLaunch }) {
        val colors = LocalLoopColors.current
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Icon(AppIcons.CollectionsBookmark, contentDescription = null, tint = colors.action)
            Text(
                if (mode == SourceStartMode.FirstLaunch) "Yabai" else "Add a source",
                style = MaterialTheme.typography.titleMedium,
                color = colors.onBackground,
                fontWeight = FontWeight.Bold,
            )
        }
        Text(
            text = buildAnnotatedString {
                append("Where are\nyour ")
                withStyle(LoopType.wideTitle.copy(color = colors.action, fontStyle = FontStyle.Italic).toSpanStyle()) {
                    append("books?")
                }
            },
            modifier = Modifier.padding(vertical = AppLayout.gridGap).semantics { heading() },
            style = MaterialTheme.typography.displaySmall.copy(
                fontWeight = FontWeight.ExtraBold, fontSize = 46.sp, lineHeight = 50.sp, letterSpacing = (-2).sp,
            ),
            color = colors.onBackground,
        )
        Text(
            text = "Connect a library or open a file. You can add more sources later.",
            style = LoopType.synopsis,
            color = colors.muted,
        )
        Spacer(Modifier.height(AppLayout.sectionGap))
        servers.forEach { entry ->
            SourceStartChoice(
                icon = entry.sourceType.navigationIcon(),
                title = entry.sourceType.displayName(),
                supporting = if (entry.connection.hasStoredSession) "Finish first sync" else entry.sourceType.startChoiceLine(),
                onClick = { onServerSelected(entry.sourceType) },
            )
        }
        SourceStartChoice(
            icon = SourceType.LOCAL.navigationIcon(),
            title = "Files on this device",
            supporting = "Import EPUB, PDF, CBZ or CBR files",
            onClick = onImportFile,
        )
        AppDivider(color = colors.hair)
        if (mode == SourceStartMode.FirstLaunch) {
            AppTextButton(onClick = onClose, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                Text(text = "Not now", fontWeight = FontWeight.SemiBold, color = colors.action)
            }
        }
    }
}

@Composable
private fun SourceStartChoice(
    icon: ImageVector,
    title: String,
    supporting: String,
    onClick: () -> Unit,
) {
    val colors = LocalLoopColors.current
    val mark = when (icon) {
        AppIcons.Folder -> colors.positive
        AppIcons.CollectionsBookmark -> colors.highlight
        else -> colors.action
    }
    AppDivider(color = colors.hair)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = 88.dp)
            .padding(vertical = AppLayout.gridGap),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        SourceBadge(icon, mark)
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title, style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold, color = colors.onBackground,
            )
            Text(
                text = supporting,
                style = MaterialTheme.typography.bodyMedium.copy(fontSize = 14.sp),
                color = colors.muted,
            )
        }
        Icon(
            imageVector = AppIcons.ArrowForward,
            contentDescription = null,
            tint = colors.muted,
        )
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
        cancel()
        editingPending = false
    }
    AppScreenBackHandler(enabled = editingPending) { closeEditor() }
    SourceStartPage(onBack = if (editingPending) closeEditor else onBack, reconnect = reconnect || editingPending) {
        if (reconnect || editingPending || !connection.hasStoredSession) {
            ConnectionStep(entry, cancel, initiallyEditing = reconnect || editingPending) {
                onSigningIn(true)
                entry.actions.onConnect()
            }
            if (editingPending && !connection.isConnecting) {
                AppTextButton(onClick = closeEditor, modifier = Modifier.align(Alignment.CenterHorizontally)) { Text("Cancel") }
            }
            return@SourceStartPage
        }
        FirstSyncContent(entry, signingIn, canConnectAnother, onOpenLibrary, onConnectAnother, { editingPending = true }, preview)
    }
}

@Composable
private fun SourceBadge(icon: ImageVector, mark: Color) {
    Box(
        modifier = Modifier
            .size(44.dp)
            .clip(RoundedCornerShape(AppLayout.gridGap))
            .background(mark.copy(alpha = if (LocalLoopColors.current.highContrast) 0f else 0.13f)),
        contentAlignment = Alignment.Center,
    ) {
        Icon(imageVector = icon, contentDescription = null, tint = mark)
    }
}

@Composable
internal fun SourceHeading(source: SourceType, status: String? = null) {
    val colors = LocalLoopColors.current
    val accent = if (source.navigationIcon() == AppIcons.CollectionsBookmark) colors.highlight else colors.action
    Column {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            SourceBadge(source.navigationIcon(), accent)
            Text(source.displayName(), color = colors.onBackground, fontWeight = FontWeight.Bold)
        }
        Text(
            buildAnnotatedString {
                if (status != null) {
                    append(status)
                } else {
                    append("Connect to\n")
                    withStyle(LoopType.title.copy(color = accent, fontStyle = FontStyle.Italic).toSpanStyle()) {
                        append(source.displayName())
                    }
                }
            },
            style = MaterialTheme.typography.headlineLarge.copy(
                fontSize = 40.sp, lineHeight = 42.sp, fontWeight = FontWeight.ExtraBold,
            ),
            color = colors.onBackground,
            modifier = Modifier.padding(top = AppLayout.gridGap).semantics { heading() },
        )
    }
}

/** A page of the flow: a centred column (the full width on phones) under an optional back arrow. */
@Composable
private fun SourceStartPage(
    onBack: (() -> Unit)?,
    reconnect: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    Column(
        modifier = Modifier
            .fillMaxSize()
            .windowInsetsPadding(WindowInsets.safeDrawing)
            .verticalScroll(rememberScrollState())
            .padding(horizontal = if (compact) 16.dp else 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(modifier = Modifier.fillMaxWidth().height(56.dp), contentAlignment = Alignment.CenterStart) {
            if (onBack != null) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                ) {
                    AppTonalIconButton(onClick = onBack) {
                        Icon(AppIcons.ArrowBack, contentDescription = "Back", tint = LocalLoopColors.current.onBackground)
                    }
                    Text(
                        if (reconnect) "Reconnect" else "Add a source",
                        style = MaterialTheme.typography.titleMedium,
                        color = LocalLoopColors.current.onBackground,
                    )
                }
            }
        }
        Column(
            modifier = Modifier
                .widthIn(max = SourceStartColumnMaxWidth)
                .fillMaxWidth()
                .padding(top = if (compact) 16.dp else 56.dp, bottom = 32.dp),
            content = content,
        )
    }
}

@Composable
internal fun SourceStartLead(text: String) {
    Text(
        text = text,
        style = LoopType.synopsis,
        color = LocalLoopColors.current.muted,
        modifier = Modifier.padding(top = 10.dp),
    )
}

private fun SourceType.startChoiceLine(): String = profile.startChoiceLine

private val SourceStartColumnMaxWidth = 560.dp

@Composable
private fun FirstSyncContent(
    entry: SourceSettingsEntry,
    signingIn: Boolean,
    canConnectAnother: Boolean,
    onOpenLibrary: () -> Unit,
    onConnectAnother: () -> Unit,
    onEditDetails: () -> Unit,
    preview: @Composable () -> Unit,
) {
    Column {
        val sync = firstSyncState(entry.connection, entry.lastSyncedAtEpochMillis, startingSync = signingIn)
        Spacer(Modifier.height(AppLayout.sectionGap))
        SourceHeading(entry.sourceType, sync.title)
        if (sync.failed) {
            SourceStartLead("You’re signed in. Check your connection and try syncing again.")
        } else {
            sync.detail?.let { SourceStartLead(it) }
        }
        Spacer(Modifier.height(AppLayout.sectionGap))
        if (!sync.failed && !sync.notStarted) preview()
        if (sync.running) {
            AppProgressBar(fraction = entry.connection.syncProgressFraction, modifier = Modifier.fillMaxWidth())
            SourceStartLead("You can leave this page while your library syncs.")
        }
        if (sync.failed || sync.notStarted) {
            LoopPrimaryAction(if (sync.failed) "Try again" else "Sync now", AppIcons.Refresh, entry.actions.onSync)
            if (sync.notStarted) {
                AppTextButton(onClick = onEditDetails, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                    Text("Edit details")
                }
            }
            AppTextButton(onClick = onOpenLibrary, modifier = Modifier.align(Alignment.CenterHorizontally)) { Text("Open library") }
        } else {
            LoopPrimaryAction("Open library", entry.sourceType.navigationIcon(), onOpenLibrary)
        }
        if (canConnectAnother) {
            AppTextButton(onClick = onConnectAnother, modifier = Modifier.align(Alignment.CenterHorizontally)) { Text("Connect another") }
        }
    }
}
