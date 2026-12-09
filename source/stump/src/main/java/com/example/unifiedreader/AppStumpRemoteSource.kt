package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import javax.inject.Inject

class AppStumpRemoteSource @Inject constructor(
    private val stumpCoordinator: AppStumpCoordinator,
    stumpCredentialStore: StumpCredentialStore,
) : TypedRemoteSource<StumpCatalogSyncRequest, StumpStoredSession>() {
    override val sourceType = SourceType.STUMP
    override val sessionFlow = stumpCredentialStore.sessionFlow
    override val capabilities = setOf(
        SourceCapability.LIBRARY_LIST,
        SourceCapability.COMIC_PAGE_STREAMING,
        SourceCapability.BOOK_DESCRIPTIONS,
        SourceCapability.PROGRESS_SYNC,
    )

    override fun prepareConnectRequest(connection: RemoteSourceConnectionUiState) = stumpCoordinator.prepareConnect(connection)

    override fun prepareRefreshRequest(connection: RemoteSourceConnectionUiState) = stumpCoordinator.prepareRefresh(connection)

    override fun refreshedConnectionState(connection: RemoteSourceConnectionUiState) =
        stumpCoordinator.refreshedConnectionState(connection)

    override suspend fun executeConnectRequest(preparation: StumpSyncReady) = stumpCoordinator.executeConnect(preparation)

    override suspend fun executeSyncRequest(
        preparation: StumpSyncReady,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult = stumpCoordinator.executeSync(
        preparation = preparation,
        clearCoverState = clearCoverState,
        onProgress = { progress -> onProgress(SourceSyncProgress(progress.message, progress.fraction)) },
    )

    override val syncStartProgress = SourceSyncProgress(message = "Preparing Stump sync...", fraction = 0f)

    /** Stump reports a fraction for every step, so the bar follows it. */
    override fun progressAfter(current: Float?, reported: Float?): Float? = reported?.coerceIn(0f, 1f) ?: current

    override val seriesToCloseOnSync = setOf(SourceType.KAVITA, SourceType.STUMP)
}
