package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState

/** App-state access for a connection; named fields remain here until the keyed-state step. */
class RemoteSourceConnectionForm(private val remoteSource: RemoteSource) {
    private val source = remoteSource.sourceType

    fun onDisplayNameChanged(displayName: String, updateState: AppUiStateUpdater) {
        updateInput(updateState) { connection -> connection.copy(displayName = displayName) }
    }

    fun onBaseUrlChanged(baseUrl: String, updateState: AppUiStateUpdater) {
        updateInput(updateState) { connection ->
            connection.copy(baseUrl = baseUrl, availableLibraries = emptyList())
        }
    }

    fun onBackupBaseUrlChanged(backupBaseUrl: String, updateState: AppUiStateUpdater) {
        updateInput(updateState) { connection ->
            connection.copy(backupBaseUrl = backupBaseUrl, availableLibraries = emptyList())
        }
    }

    fun onUsernameChanged(username: String, updateState: AppUiStateUpdater) {
        updateInput(updateState) { connection ->
            connection.copy(username = username, availableLibraries = emptyList())
        }
    }

    fun onPasswordChanged(password: String, updateState: AppUiStateUpdater) {
        update(updateState) { connection ->
            connection.copy(password = password, activeAction = null, message = null, isError = false)
        }
    }

    fun connection(state: AppUiState): RemoteSourceConnectionUiState = when (source) {
        SourceType.KAVITA -> state.kavitaConnection
        SourceType.STUMP -> state.stumpConnection
        SourceType.GRIMMORY -> state.grimmoryConnection
        SourceType.LOCAL -> error("The device's own files have no server connection.")
    }

    private fun AppUiState.withConnection(connection: RemoteSourceConnectionUiState): AppUiState = when (source) {
        SourceType.KAVITA -> copy(kavitaConnection = connection)
        SourceType.STUMP -> copy(stumpConnection = connection)
        SourceType.GRIMMORY -> copy(grimmoryConnection = connection)
        SourceType.LOCAL -> this
    }

    fun update(
        updateState: AppUiStateUpdater,
        transform: (RemoteSourceConnectionUiState) -> RemoteSourceConnectionUiState,
    ) {
        updateState { state -> state.withConnection(transform(connection(state))) }
    }

    /** A form edit: clears the last message and checks whether the form still matches the saved sign-in. */
    private fun updateInput(
        updateState: AppUiStateUpdater,
        transform: (RemoteSourceConnectionUiState) -> RemoteSourceConnectionUiState,
    ) {
        update(updateState) { connection ->
            remoteSource.refreshedConnectionState(transform(connection).copy(activeAction = null, message = null, isError = false))
        }
    }

    internal fun afterSync(
        state: AppUiState,
        connection: RemoteSourceConnectionUiState,
        stayInPlace: Boolean,
    ): AppUiState {
        if (stayInPlace) return state.withConnection(connection)
        val seriesToClose = remoteSource.seriesToCloseOnSync
        return state.copy(
            topLevel = TopLevelDestination.Library,
            selectedSource = source,
            selectedItemId = null,
            activeReader = null,
            selectedKavitaSeriesKey = state.selectedKavitaSeriesKey.takeUnless { SourceType.KAVITA in seriesToClose },
            selectedStumpSeriesKey = state.selectedStumpSeriesKey.takeUnless { SourceType.STUMP in seriesToClose },
        ).withConnection(connection)
    }
}
