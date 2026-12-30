package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.requiresUsername
import com.example.unifiedreader.feature.settings.direction.ReadingDirectionLibraryUiState
import com.example.unifiedreader.feature.settings.mode.ReaderModeLibraryUiState
import com.example.unifiedreader.ui.components.AppStatusTone

/** One remote server's connection as the settings UI shows it: the form, the saved sign-in and any sync under way. */
data class RemoteSourceConnectionUiState(
    val source: SourceType,
    val displayName: String = source.defaultServerName(),
    val baseUrl: String = source.defaultServerUrl(),
    val backupBaseUrl: String = source.defaultBackupServerUrl(),
    val username: String = "",
    val password: String = "",
    /** The server's libraries after a sign-in; Kavita and BookOrbit list them. */
    val availableLibraries: List<Library> = emptyList(),
    val hasStoredSession: Boolean = false,
    /** False until the stored session (or its absence) has loaded after launch. */
    val isSessionKnown: Boolean = false,
    val isConnecting: Boolean = false,
    val activeAction: ServerConnectionAction? = null,
    val syncProgressFraction: Float? = null,
    val syncProgressLabel: String? = null,
    val coverPreload: CoverPreloadUiState = CoverPreloadUiState(),
    val message: String? = null,
    val isError: Boolean = false,
    val newerThanTested: Boolean = false,
    val uploadWarning: String? = null,
    val downloadWarning: String? = null,
    val librarySync: LibrarySyncState? = null,
    val libraryPicker: LibraryPickerRequest? = null,
    val lastFullSyncAt: Long? = null,
) {
    // A draft credential can be an API key. Never include it in diagnostic state dumps.
    override fun toString(): String = "RemoteSourceConnectionUiState(source=$source, hasStoredSession=$hasStoredSession)"

    val canSubmit: Boolean
        get() = !isConnecting && baseUrl.isNotBlank() &&
            (!source.requiresUsername || (displayName.isNotBlank() && username.isNotBlank())) &&
            (password.isNotBlank() || hasStoredSession)
}

private fun SourceType.defaultServerName(): String = profile.displayName.takeUnless { this == SourceType.LOCAL }.orEmpty()

private fun SourceType.defaultServerUrl(): String = profile.defaultServerUrl

private fun SourceType.defaultBackupServerUrl(): String = profile.defaultBackupServerUrl

/** Servers with a sync selection keep the time with that selection, including a fresh null. */
fun RemoteSourceConnectionUiState.lastSyncOr(sharedTime: Long?): Long? =
    if (librarySync != null) librarySync.lastSyncedAt else sharedTime

/** Everything a source page can do, bundled so the app wires one object per source. */
data class RemoteSourceSettingsActions(
    val onDisplayNameChanged: (String) -> Unit,
    val onBaseUrlChanged: (String) -> Unit,
    val onBackupBaseUrlChanged: (String) -> Unit,
    val onUsernameChanged: (String) -> Unit,
    val onPasswordChanged: (String) -> Unit,
    val onConnect: () -> Unit,
    val onSync: () -> Unit,
    val onFastSync: (() -> Unit)? = null,
    val onPreloadCovers: () -> Unit,
    val onRetryFailedCovers: () -> Unit,
    val onCancelCoverPreload: () -> Unit,
    val onClearCoverCache: () -> Unit,
    val onCancelConnect: () -> Unit = {},
    val libraries: ServerLibraryActions? = null,
)

/** One remote source as the settings hub and its page see it. */
data class SourceSettingsEntry(
    val sourceType: SourceType,
    val connection: RemoteSourceConnectionUiState,
    val actions: RemoteSourceSettingsActions,
    val connectivity: SourceConnectivityState = SourceConnectivityState.Unknown,
    val readingDirectionLibraries: List<ReadingDirectionLibraryUiState> = emptyList(),
    val readerModeLibraries: List<ReaderModeLibraryUiState> = emptyList(),
    /** When its library last synced on this device, if it has. */
    val lastSyncedAtEpochMillis: Long? = null,
)

/** A source's line on the hub and the tone of the dot before it. */
data class SourceHubStatus(
    val label: String,
    val tone: AppStatusTone,
)

/**
 * The line under a source's name on the hub: what it is doing, or when it last synced. Connected
 * and reachable is the good dot. A missing download permission gets a problem dot.
 */
fun remoteSourceHubStatus(
    connection: RemoteSourceConnectionUiState,
    connectivity: SourceConnectivityState,
    lastSyncedAtEpochMillis: Long?,
    nowEpochMillis: Long = System.currentTimeMillis(),
    uploads: SyncSettingsUiState? = null,
): SourceHubStatus = when {
    connection.isConnecting -> when (connection.activeAction) {
        ServerConnectionAction.Connect, null -> SourceHubStatus("Connecting", AppStatusTone.Neutral)
        ServerConnectionAction.Sync,
        ServerConnectionAction.FastSync,
        ServerConnectionAction.FullSync -> SourceHubStatus("Syncing", AppStatusTone.Neutral)
    }
    !connection.hasStoredSession -> SourceHubStatus("Not connected", AppStatusTone.Neutral)
    connectivity == SourceConnectivityState.Offline -> SourceHubStatus("Offline", AppStatusTone.Neutral)
    connectivity == SourceConnectivityState.Checking -> SourceHubStatus("Checking", AppStatusTone.Neutral)
    connection.uploadWarning != null -> SourceHubStatus("Uploads paused", AppStatusTone.Problem)
    connection.downloadWarning != null -> SourceHubStatus("“Download books” is off", AppStatusTone.Problem)
    connection.lastFullSyncAt != null -> libraryStatus(
        connection.source, uploads, connection.lastFullSyncAt, nowEpochMillis, full = true,
    )
    lastSyncedAtEpochMillis != null -> libraryStatus(connection.source, uploads, lastSyncedAtEpochMillis, nowEpochMillis)
    else -> SourceHubStatus("Connected", AppStatusTone.Good)
}

private fun libraryStatus(
    source: SourceType, uploads: SyncSettingsUiState?, last: Long, now: Long, full: Boolean = false,
): SourceHubStatus {
    val synced = "Synced ${formatSettingsShortMoment(last, now)}"
    val line = if (full) synced else "Library up to date"
    val count = uploads?.waitingFor(source) ?: 0
    return when {
        uploads?.checkingUploads == true -> SourceHubStatus("Checking uploads…", AppStatusTone.Neutral)
        count > 0 -> SourceHubStatus(
            "$line · $count ${if (count == 1) "change" else "changes"} waiting", AppStatusTone.Neutral,
        )
        else -> SourceHubStatus(synced, AppStatusTone.Good)
    }
}

internal fun RemoteSourceConnectionUiState.toFormState(): ServerConnectionFormState = ServerConnectionFormState(
    displayName = displayName,
    baseUrl = baseUrl,
    backupBaseUrl = backupBaseUrl,
    username = username,
    password = password,
    hasStoredSession = hasStoredSession,
    isConnecting = isConnecting,
    activeAction = activeAction,
    syncProgressFraction = syncProgressFraction,
    syncProgressLabel = syncProgressLabel,
    message = message,
    isError = isError,
    canConnect = canSubmit,
    sourceType = source,
)

/** Keep Settings and the start flow in rail order, including sources newly added to the app. */
fun orderedSourceSettingsEntries(
    entries: List<SourceSettingsEntry>,
    sourceOrder: List<SourceType>,
): List<SourceSettingsEntry> {
    val order = entries.map(SourceSettingsEntry::sourceType).inRailOrder(sourceOrder)
    return entries.sortedBy { entry -> order.indexOf(entry.sourceType) }
}
