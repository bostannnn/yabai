package com.example.unifiedreader

import kotlinx.coroutines.ensureActive
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import javax.inject.Inject

class AppKavitaCoordinator @Inject constructor(
    private val kavitaCatalogSyncer: KavitaCatalogSyncer,
    private val kavitaCredentialStore: KavitaCredentialStore,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
) {
    private val connectionPreparation = PasswordConnectionPreparation<KavitaCatalogSyncRequest, KavitaStoredSession>(
        source = SourceType.KAVITA,
        matchingStoredSession = ::matchingStoredSession,
        createRequest = { input ->
            KavitaCatalogSyncRequest(
                displayName = input.displayName,
                baseUrl = input.baseUrl,
                backupBaseUrl = input.backupBaseUrl,
                activeBaseUrl = input.activeBaseUrl,
                username = input.username,
                password = input.password,
                accessToken = input.savedSession?.accessToken,
                refreshToken = input.savedSession?.refreshToken,
                apiKey = input.savedSession?.apiKey,
            )
        },
        copyFallback = { saved, input ->
            saved.copy(
                displayName = input.displayName,
                baseUrl = input.baseUrl,
                backupBaseUrl = input.backupBaseUrl,
                activeBaseUrl = input.activeBaseUrl,
                username = input.username,
            )
        },
        validateStoredSession = { session ->
            if (session.apiKey.isNullOrBlank()) {
                "Re-enter the Kavita password once to refresh the API key for covers and reading."
            } else {
                null
            }
        },
    )

    fun refreshedConnectionState(connection: RemoteSourceConnectionUiState): RemoteSourceConnectionUiState =
        connectionPreparation.refreshedConnectionState(connection)

    internal fun prepareConnect(connection: RemoteSourceConnectionUiState): KavitaSyncPreparation =
        connectionPreparation.prepareConnect(connection)

    internal fun prepareRefresh(connection: RemoteSourceConnectionUiState): KavitaSyncPreparation =
        connectionPreparation.prepareRefresh(connection, kavitaCredentialStore.sessionFlow.value)

    internal suspend fun executeSync(
        preparation: KavitaSyncReady,
        clearCoverState: suspend () -> Unit,
        onProgress: (KavitaSyncProgress) -> Unit = {},
    ): SourceSyncExecutionResult = runSuspendCatching {
        val result = kavitaCatalogSyncer.sync(
            request = preparation.request,
            onProgress = onProgress,
            onSessionRenewed = kavitaCredentialStore.renewedTokensSaver(preparation),
        )
        kavitaCredentialStore.saveAfterRun(
            preparation = preparation,
            session = result.session,
            activeBaseUrl = result.activeBaseUrl,
        )
        remoteSourceConnectivityPolicy.markReachable(SourceType.KAVITA)
        clearCoverState()
        val progressPushWarning = progressPushWarningMessage(
            sourceLabel = "Kavita",
            failures = result.progressPushFailures,
        )
        SourceSyncExecutionResult.Success(
            libraryCount = result.libraryCount,
            itemCount = result.itemCount,
            supportedFormatCounts = result.supportedFormatCounts,
            availableLibraries = result.libraries,
            hasCatalogChanges = true,
            connection = preparation.activeConnection.copy(
                password = "",
                hasStoredSession = true,
                isConnecting = false,
                syncProgressFraction = null,
                syncProgressLabel = null,
                message = listOfNotNull(preparation.successConnectionMessage, progressPushWarning)
                    .joinToString(" "),
                isError = progressPushWarning != null,
            ),
        )
    }.getOrElse { throwable ->
        remoteSourceConnectivityPolicy.markFromFailure(SourceType.KAVITA, throwable)
        SourceSyncExecutionResult.Failure(
            message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
            connection = preparation.activeConnection.copy(
                isConnecting = false,
                syncProgressFraction = null,
                syncProgressLabel = null,
                message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
                isError = true,
            ),
        )
    }

    internal suspend fun executeFastSync(
        preparation: KavitaSyncReady,
        clearCoverState: suspend () -> Unit,
        onProgress: (KavitaSyncProgress) -> Unit = {},
    ): SourceSyncExecutionResult = runSuspendCatching {
        val result = kavitaCatalogSyncer.fastSync(
            request = preparation.request,
            onProgress = onProgress,
            onSessionRenewed = kavitaCredentialStore.renewedTokensSaver(preparation),
        )
        kavitaCredentialStore.saveAfterRun(
            preparation = preparation,
            session = result.session,
            activeBaseUrl = result.activeBaseUrl,
        )
        remoteSourceConnectivityPolicy.markReachable(SourceType.KAVITA)
        if (result.hasCatalogChanges) {
            clearCoverState()
        }
        val progressPushWarning = progressPushWarningMessage(
            sourceLabel = "Kavita",
            failures = result.progressPushFailures,
        )
        SourceSyncExecutionResult.Success(
            libraryCount = result.libraryCount,
            itemCount = result.itemCount,
            supportedFormatCounts = result.supportedFormatCounts,
            availableLibraries = result.libraries,
            hasCatalogChanges = result.hasCatalogChanges,
            connection = preparation.activeConnection.copy(
                password = "",
                hasStoredSession = true,
                isConnecting = false,
                syncProgressFraction = null,
                syncProgressLabel = null,
                message = listOfNotNull(
                    preparation.successConnectionMessage.replaceFirst(
                        oldValue = "Kavita library synced.",
                        newValue = "Kavita fast sync complete.",
                    ),
                    progressPushWarning,
                ).joinToString(" "),
                isError = progressPushWarning != null,
            ),
        )
    }.getOrElse { throwable ->
        remoteSourceConnectivityPolicy.markFromFailure(SourceType.KAVITA, throwable)
        SourceSyncExecutionResult.Failure(
            message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
            connection = preparation.activeConnection.copy(
                isConnecting = false,
                syncProgressFraction = null,
                syncProgressLabel = null,
                message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
                isError = true,
            ),
        )
    }

    internal suspend fun executeConnect(
        preparation: KavitaSyncReady,
    ): SourceConnectExecutionResult = runSuspendCatching {
        val result = kavitaCatalogSyncer.connect(
            request = preparation.request,
            onSessionRenewed = kavitaCredentialStore.renewedTokensSaver(preparation),
        )
        kotlinx.coroutines.currentCoroutineContext().ensureActive()
        kavitaCredentialStore.saveAfterRun(
            preparation = preparation,
            session = result.session,
            activeBaseUrl = result.activeBaseUrl,
        )
        remoteSourceConnectivityPolicy.markReachable(SourceType.KAVITA)
        SourceConnectExecutionResult.Success(
            libraryCount = result.libraryCount,
            availableLibraries = result.libraries,
            connection = preparation.activeConnection.copy(
                password = "",
                isConnecting = false,
                syncProgressFraction = null,
                syncProgressLabel = null,
                message = preparation.successConnectionMessage,
                isError = false,
            ).withCurrentStoredFlag(kavitaCredentialStore.sessionFlow.value),
        )
    }.getOrElse { throwable ->
        remoteSourceConnectivityPolicy.markFromFailure(SourceType.KAVITA, throwable)
        SourceConnectExecutionResult.Failure(
            message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
            connection = preparation.activeConnection.copy(
                isConnecting = false,
                syncProgressFraction = null,
                syncProgressLabel = null,
                message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
                isError = true,
            ).withCurrentStoredFlag(kavitaCredentialStore.sessionFlow.value),
        )
    }

    private fun matchingStoredSession(
        baseUrl: String,
        backupBaseUrl: String?,
        username: String,
    ): KavitaStoredSession? = kavitaCredentialStore.sessionFlow.value?.takeIf { session ->
        session.matchesServerIdentity(
            baseUrl = baseUrl,
            backupBaseUrl = backupBaseUrl,
            username = username,
        )
    }
}

internal typealias KavitaSyncPreparation = SourceSyncPreparation<KavitaCatalogSyncRequest, KavitaStoredSession>
internal typealias KavitaSyncReady = SourceSyncPreparation.Ready<KavitaCatalogSyncRequest, KavitaStoredSession>
