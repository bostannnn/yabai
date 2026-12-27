package com.example.unifiedreader

import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState

/** Form edits and app-state access for one remote source. */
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

    fun connection(state: AppUiState): RemoteSourceConnectionUiState = state.connection(source)

    fun update(
        updateState: AppUiStateUpdater,
        transform: (RemoteSourceConnectionUiState) -> RemoteSourceConnectionUiState,
    ) {
        updateState { state -> state.withConnection(source, transform(connection(state))) }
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

    /**
     * A full sync can take minutes. It opens the library for a reader who is still in Settings, and never takes
     * one out of a book, a series or a list opened in the meantime.
     */
    internal fun afterSync(
        state: AppUiState,
        connection: RemoteSourceConnectionUiState,
        stayInPlace: Boolean,
    ): AppUiState {
        val waitsForIt = state.topLevel == TopLevelDestination.Settings && state.activeReader == null
        if (stayInPlace || !waitsForIt) return state.withConnection(source, connection)
        val seriesToClose = remoteSource.seriesToCloseOnSync
        return state.copy(
            topLevel = TopLevelDestination.Library,
            selectedSource = source,
            selectedItemId = null,
            activeReader = null,
            selectedSeriesKeys = state.selectedSeriesKeys - seriesToClose,
        ).withConnection(source, connection)
    }
}
