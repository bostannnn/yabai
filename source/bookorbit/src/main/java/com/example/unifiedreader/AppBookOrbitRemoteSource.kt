package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import javax.inject.Inject

class AppBookOrbitRemoteSource @Inject constructor(
    private val coordinator: AppBookOrbitCoordinator,
    store: BookOrbitCredentialStore,
) : TypedRemoteSource<BookOrbitRequest, BookOrbitStoredSession>() {
    override val libraryManagement = coordinator.libraryManagement
    override val sourceType = SourceType.BOOKORBIT
    override val sessionFlow = store.sessionFlow
    override val libraryRefreshAction = ServerConnectionAction.FastSync
    override val syncStartProgress = SourceSyncProgress("Connecting", null)

    override fun refreshedConnectionState(connection: RemoteSourceConnectionUiState) =
        coordinator.refreshedConnectionState(connection)

    override fun prepareConnectRequest(connection: RemoteSourceConnectionUiState) = coordinator.prepareConnect(connection)
    override fun prepareRefreshRequest(connection: RemoteSourceConnectionUiState) = coordinator.prepareRefresh(connection)
    override suspend fun executeConnectRequest(preparation: BookOrbitReady) = coordinator.executeConnect(preparation)

    override suspend fun executeSyncRequest(
        preparation: BookOrbitReady,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ) = coordinator.executeSync(preparation, clearCoverState, onProgress, refresh = action == ServerConnectionAction.FastSync)
}
