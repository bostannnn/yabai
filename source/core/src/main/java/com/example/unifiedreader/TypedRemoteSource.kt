package com.example.unifiedreader

import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import kotlinx.coroutines.flow.StateFlow

/** Keeps each server's request/session pair typed; only the prepared operation crosses into app wiring. */
abstract class TypedRemoteSource<Request : SourceSyncRequest, Session : StoredSourceSession> : RemoteSource {
    abstract override val sessionFlow: StateFlow<Session?>

    protected abstract fun prepareConnectRequest(
        connection: RemoteSourceConnectionUiState,
    ): SourceSyncPreparation<Request, Session>

    protected abstract fun prepareRefreshRequest(
        connection: RemoteSourceConnectionUiState,
    ): SourceSyncPreparation<Request, Session>

    protected abstract suspend fun executeConnectRequest(
        preparation: SourceSyncPreparation.Ready<Request, Session>,
    ): SourceConnectExecutionResult

    protected abstract suspend fun executeSyncRequest(
        preparation: SourceSyncPreparation.Ready<Request, Session>,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult

    final override fun prepareConnect(connection: RemoteSourceConnectionUiState): RemoteSourcePreparation =
        prepareConnectRequest(connection).bindExecution()

    final override fun prepareRefresh(connection: RemoteSourceConnectionUiState): RemoteSourcePreparation =
        prepareRefreshRequest(connection).bindExecution()

    private fun SourceSyncPreparation<Request, Session>.bindExecution(): RemoteSourcePreparation = when (this) {
        is SourceSyncPreparation.Invalid -> RemoteSourcePreparation.Invalid(connection)
        SourceSyncPreparation.MissingSession -> RemoteSourcePreparation.MissingSession
        is SourceSyncPreparation.Ready -> {
            val preparation = this
            object : RemoteSourcePreparation.Ready() {
                override val request: SourceSyncRequest = preparation.request
                override val activeConnection = preparation.activeConnection

                override suspend fun executeConnect(): SourceConnectExecutionResult = executeConnectRequest(preparation)

                override suspend fun executeSync(
                    action: ServerConnectionAction,
                    clearCoverState: suspend () -> Unit,
                    onProgress: (SourceSyncProgress) -> Unit,
                ): SourceSyncExecutionResult = executeSyncRequest(preparation, action, clearCoverState, onProgress)
            }
        }
    }
}
