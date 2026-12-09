package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import javax.inject.Inject

class AppGrimmoryRemoteSource @Inject constructor(
    private val grimmoryCoordinator: AppGrimmoryCoordinator,
    grimmoryCredentialStore: GrimmoryCredentialStore,
) : TypedRemoteSource<GrimmoryCatalogSyncRequest, GrimmoryStoredSession>() {
    override val sourceType = SourceType.GRIMMORY
    override val sessionFlow = grimmoryCredentialStore.sessionFlow
    override val capabilities = setOf(
        SourceCapability.FAST_SYNC,
        SourceCapability.SERVER_SHELVES,
        SourceCapability.SMART_SHELVES,
        SourceCapability.JOURNAL_SESSION_PUSH,
        SourceCapability.BOOK_DESCRIPTIONS,
        SourceCapability.PROGRESS_SYNC,
    )

    override val libraryRefreshAction = ServerConnectionAction.FastSync

    override fun prepareConnectRequest(connection: RemoteSourceConnectionUiState) = grimmoryCoordinator.prepareConnect(connection)

    override fun prepareRefreshRequest(connection: RemoteSourceConnectionUiState) = grimmoryCoordinator.prepareRefresh(connection)

    override fun refreshedConnectionState(connection: RemoteSourceConnectionUiState) =
        grimmoryCoordinator.refreshedConnectionState(connection)

    override suspend fun executeConnectRequest(preparation: GrimmorySyncReady) = grimmoryCoordinator.executeConnect(preparation)

    override suspend fun executeSyncRequest(
        preparation: GrimmorySyncReady,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult = grimmoryCoordinator.executeSync(
        preparation = preparation,
        clearCoverState = clearCoverState,
        refresh = action == ServerConnectionAction.FastSync,
        onProgress = { progress -> onProgress(SourceSyncProgress(progress.message, progress.fraction)) },
    )

    override val syncStartProgress =
        SourceSyncProgress(GrimmorySyncSteps.connecting.message, GrimmorySyncSteps.connecting.fraction)
}
