package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import javax.inject.Inject

class AppKavitaRemoteSource @Inject constructor(
    private val kavitaCoordinator: AppKavitaCoordinator,
    kavitaCredentialStore: KavitaCredentialStore,
) : TypedRemoteSource<KavitaCatalogSyncRequest, KavitaStoredSession>() {
    override val sourceType = SourceType.KAVITA
    override val sessionFlow = kavitaCredentialStore.sessionFlow
    override val capabilities = setOf(
        SourceCapability.LIBRARY_LIST,
        SourceCapability.FAST_SYNC,
        SourceCapability.COMIC_PAGE_STREAMING,
        SourceCapability.SERVER_COLLECTIONS,
        SourceCapability.READING_LISTS,
        SourceCapability.WANT_TO_READ,
        SourceCapability.JOURNAL_SESSION_PUSH,
        SourceCapability.BOOK_DESCRIPTIONS,
        SourceCapability.PROGRESS_SYNC,
    )

    override val libraryRefreshAction = ServerConnectionAction.FastSync

    override fun prepareConnectRequest(connection: RemoteSourceConnectionUiState) = kavitaCoordinator.prepareConnect(connection)

    override fun prepareRefreshRequest(connection: RemoteSourceConnectionUiState) = kavitaCoordinator.prepareRefresh(connection)

    override fun refreshedConnectionState(connection: RemoteSourceConnectionUiState) =
        kavitaCoordinator.refreshedConnectionState(connection)

    override suspend fun executeConnectRequest(preparation: KavitaSyncReady) = kavitaCoordinator.executeConnect(preparation)

    override suspend fun executeSyncRequest(
        preparation: KavitaSyncReady,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult {
        val report = { progress: KavitaSyncProgress -> onProgress(SourceSyncProgress(progress.message, progress.fraction)) }
        return if (action == ServerConnectionAction.FastSync) {
            kavitaCoordinator.executeFastSync(preparation, clearCoverState = clearCoverState, onProgress = report)
        } else {
            kavitaCoordinator.executeSync(preparation, clearCoverState = clearCoverState, onProgress = report)
        }
    }

    override val syncStartProgress = SourceSyncProgress(KavitaSyncSteps.connecting.message, KavitaSyncSteps.connecting.fraction)

    override fun syncingMessage(action: ServerConnectionAction): String =
        if (action == ServerConnectionAction.FastSync) "Fast syncing Kavita library." else super.syncingMessage(action)

    override fun missingSessionMessage(action: ServerConnectionAction): String =
        if (action == ServerConnectionAction.FastSync) {
            "Connect to Kavita before fast syncing the library."
        } else {
            super.missingSessionMessage(action)
        }

    override val seriesToCloseOnSync = setOf(SourceType.KAVITA)
}
