package com.example.unifiedreader

import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction

/** A preparation keeps its typed request and execution together, without casts at the app boundary. */
sealed interface RemoteSourcePreparation {
    data class Invalid(val connection: RemoteSourceConnectionUiState) : RemoteSourcePreparation
    data object MissingSession : RemoteSourcePreparation

    /** A prepared operation bound to the source that created it. */
    abstract class Ready : RemoteSourcePreparation {
        abstract val request: SourceSyncRequest
        abstract val activeConnection: RemoteSourceConnectionUiState

        abstract suspend fun executeConnect(): SourceConnectExecutionResult
        abstract suspend fun executeSync(
            action: ServerConnectionAction,
            clearCoverState: suspend () -> Unit,
            onProgress: (SourceSyncProgress) -> Unit,
        ): SourceSyncExecutionResult
    }
}
