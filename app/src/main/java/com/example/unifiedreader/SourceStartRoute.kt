package com.example.unifiedreader

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.edit
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.ServerLibraryActions
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.settings.RemoteSourceSettingsActions
import com.example.unifiedreader.feature.settings.ServerLibraryPicker
import com.example.unifiedreader.feature.settings.SourceSettingsEntry
import com.example.unifiedreader.feature.settings.SourceStartFlow
import com.example.unifiedreader.feature.settings.SourceStartMode
import com.example.unifiedreader.feature.settings.direction.ReadingDirectionLibraryUiState
import com.example.unifiedreader.feature.settings.mode.ReaderModeLibraryUiState
import com.example.unifiedreader.feature.settings.lastSyncOr
import com.example.unifiedreader.feature.settings.showSourceChoice
import com.example.unifiedreader.ui.theme.StatusIconsOver

/**
 * What opened the start flow: the first launch, "Add a server", or Connect on an empty library,
 * which opens straight on that [server]'s page.
 */
data class SourceStartRequest(
    val mode: SourceStartMode,
    val server: SourceType? = null,
)

/**
 * The start flow's request, kept across configuration changes. A fresh install that has not yet
 * answered "Where are your books?" starts with it open.
 */
@Composable
internal fun rememberSourceStartRequest(): MutableState<SourceStartRequest?> {
    val context = LocalContext.current.applicationContext
    return rememberSaveable(stateSaver = SourceStartRequestSaver) {
        mutableStateOf(SourceStartRequest(SourceStartMode.FirstLaunch).takeIf { firstLaunchPending(context) })
    }
}

/** Shared by setup, Settings and both Library refresh actions. */
@Composable
internal fun ServerLibraryPickerHost(uiState: AppUiState, actionsFor: (SourceType) -> ServerLibraryActions?) {
    val connection = uiState.connections.values.firstOrNull { it.libraryPicker != null } ?: return
    val actions = actionsFor(connection.source) ?: return
    ServerLibraryPicker(connection, actions)
}

/** The start flow over the whole app, while [request] is set. */
@Composable
internal fun SourceStartHost(
    request: SourceStartRequest,
    uiState: AppUiState,
    viewModel: AppViewModel,
    onImportLocalFileClick: () -> Unit,
    onFinished: () -> Unit,
) {
    // It covers the app with the plain page, whatever the library under it stands on.
    StatusIconsOver(colour = false, coversApp = true)
    val context = LocalContext.current.applicationContext
    val finish = {
        markFirstLaunchDone(context)
        onFinished()
    }
    SourceStartFlow(
        mode = request.mode,
        initialServer = request.server,
        catalog = uiState.items,
        cover = rememberListCover(viewModel),
        servers = rememberSourceSettingsEntries(uiState = uiState, viewModel = viewModel).map { it.forRequest(request) },
        onImportFile = {
            finish()
            viewModel.openLibrarySource(SourceType.LOCAL)
            onImportLocalFileClick()
        },
        onServerConnected = { server ->
            markFirstLaunchDone(context)
            // The first server connected opens when the app starts.
            if (uiState.navigationConnectedServers.none { it != server }) {
                viewModel.reorderSources(listOf(server) + uiState.sourceOrder.filter { it != server })
            }
        },
        onOpenLibrary = { server ->
            finish()
            viewModel.openLibrarySource(server)
        },
        onClose = {
            finish()
            if (request.mode == SourceStartMode.FirstLaunch) viewModel.openLibrarySource(SourceType.LOCAL)
        },
    )
}

/** A previous sync's success message is stale when this server just rejected a session. */
private fun SourceSettingsEntry.forRequest(request: SourceStartRequest): SourceSettingsEntry {
    val reconnecting = request.mode == SourceStartMode.Reconnect && sourceType == request.server
    if (!reconnecting || connection.isConnecting || connection.isError) return this
    val warning = listOf(connection.baseUrl, connection.backupBaseUrl).firstNotNullOfOrNull { address ->
        (validateServerBaseUrl(address) as? ServerBaseUrlValidation.Valid)?.cleartextWarningMessage
    }
    return copy(connection = connection.copy(message = warning))
}

/** Each server as Settings and the start flow see it: its connection, its actions, its last sync. */
@Composable
internal fun rememberSourceSettingsEntries(
    uiState: AppUiState,
    viewModel: AppViewModel,
    readingDirectionLibrariesBySource: Map<SourceType, List<ReadingDirectionLibraryUiState>> = emptyMap(),
    readerModeLibrariesBySource: Map<SourceType, List<ReaderModeLibraryUiState>> = emptyMap(),
): List<SourceSettingsEntry> {
    val syncTimes = rememberSourceSyncTimes()
    val actionsBySource = remember(viewModel) {
        SourceType.entries.filterNot { it == SourceType.LOCAL }.associateWith { source ->
            RemoteSourceSettingsActions(
                onDisplayNameChanged = { viewModel.onServerDisplayNameChanged(source, it) },
                onBaseUrlChanged = { viewModel.onServerBaseUrlChanged(source, it) },
                onBackupBaseUrlChanged = { viewModel.onServerBackupBaseUrlChanged(source, it) },
                onUsernameChanged = { viewModel.onServerUsernameChanged(source, it) },
                onPasswordChanged = { viewModel.onServerPasswordChanged(source, it) },
                onCancelConnect = { viewModel.cancelConnect(source) },
                onConnect = { viewModel.connectServer(source) },
                libraries = viewModel.serverLibraryActions(source),
                onSync = { viewModel.refreshServerLibrary(source) },
                onFastSync = if (source.profile.showsSettingsFastSyncAction) {
                    { viewModel.fastSyncServerLibrary(source) }
                } else {
                    null
                },
                onPreloadCovers = { viewModel.preloadCovers(source) },
                onRetryFailedCovers = { viewModel.retryFailedCovers(source) },
                onCancelCoverPreload = { viewModel.cancelCoverPreload(source) },
                onClearCoverCache = { viewModel.clearCachedCovers(source) },
            )
        }
    }
    return SourceType.entries.inRailOrder(uiState.sourceOrder).filterNot { it == SourceType.LOCAL }.map { source ->
        val connection = uiState.connection(source)
        SourceSettingsEntry(
            sourceType = source,
            lastSyncedAtEpochMillis = connection.lastSyncOr(syncTimes[source]),
            connection = connection,
            connectivity = uiState.sourceConnectivityBySource[source] ?: SourceConnectivityState.Unknown,
            readingDirectionLibraries = readingDirectionLibrariesBySource[source].orEmpty(),
            readerModeLibraries = readerModeLibrariesBySource[source].orEmpty(),
            actions = actionsBySource.getValue(source),
        )
    }
}

private val SourceStartRequestSaver: Saver<SourceStartRequest?, String> = Saver(
    save = { request -> request?.let { "${it.mode.name}:${it.server?.name.orEmpty()}" } ?: "" },
    restore = ::restoreSourceStartRequest,
)

/**
 * The first launch is owed by a fresh install (installed, never updated) that has not answered it;
 * an update over an older version never shows it.
 */
private fun firstLaunchPending(context: Context): Boolean {
    if (firstLaunchPreferences(context).getBoolean(KeyFirstLaunchDone, false)) return false
    val info = runCatching { context.packageManager.getPackageInfo(context.packageName, 0) }.getOrNull() ?: return false
    return info.firstInstallTime == info.lastUpdateTime
}

private fun markFirstLaunchDone(context: Context) {
    firstLaunchPreferences(context).edit { putBoolean(KeyFirstLaunchDone, true) }
}

private fun firstLaunchPreferences(context: Context): SharedPreferences =
    context.getSharedPreferences(FirstLaunchPreferences, Context.MODE_PRIVATE)

private const val FirstLaunchPreferences = "first_launch"
private const val KeyFirstLaunchDone = "done"

/** Keep Add a source reachable if every server is connected but one still needs its first sync. */
@Composable
internal fun hasUnfinishedSource(uiState: AppUiState): Boolean {
    val syncTimes = rememberSourceSyncTimes()
    return uiState.navigationConnectedServers.any { source ->
        val session = uiState.connection(source)
        session.hasStoredSession && session.showSourceChoice(SourceStartMode.AddSource, session.lastSyncOr(syncTimes[source]))
    }
}
