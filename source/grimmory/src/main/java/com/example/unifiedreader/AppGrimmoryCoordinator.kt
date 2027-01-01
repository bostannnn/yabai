package com.example.unifiedreader

import kotlinx.coroutines.ensureActive
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import javax.inject.Inject

class AppGrimmoryCoordinator @Inject constructor(
    private val grimmoryCatalogSyncer: GrimmoryCatalogSyncer,
    private val grimmoryCredentialStore: GrimmoryCredentialStore,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    private val catalog: RemoteCatalogWriter? = null,
) {
    private val connectionPreparation = PasswordConnectionPreparation<GrimmoryCatalogSyncRequest, GrimmoryStoredSession>(
        source = SourceType.GRIMMORY,
        matchingStoredSession = ::matchingStoredSession,
        createRequest = { input ->
            GrimmoryCatalogSyncRequest(
                displayName = input.displayName,
                baseUrl = input.baseUrl,
                backupBaseUrl = input.backupBaseUrl,
                activeBaseUrl = input.activeBaseUrl,
                username = input.username,
                password = input.password,
                accessToken = input.savedSession?.accessToken,
                refreshToken = input.savedSession?.refreshToken,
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
    )

    fun refreshedConnectionState(connection: RemoteSourceConnectionUiState): RemoteSourceConnectionUiState =
        connectionPreparation.refreshedConnectionState(connection)

    internal fun prepareConnect(connection: RemoteSourceConnectionUiState): GrimmorySyncPreparation =
        connectionPreparation.prepareConnect(connection)

    internal fun prepareRefresh(connection: RemoteSourceConnectionUiState): GrimmorySyncPreparation =
        connectionPreparation.prepareRefresh(connection, grimmoryCredentialStore.sessionFlow.value)

    internal suspend fun executeSync(
        preparation: GrimmorySyncReady,
        clearCoverState: suspend () -> Unit,
        onProgress: (GrimmorySyncProgress) -> Unit = {},
        // The library's refresh (GrimmoryCatalogSyncer.refresh) instead of the full sync.
        refresh: Boolean = false,
    ): SourceSyncExecutionResult = runSuspendCatching {
        val result = if (refresh) {
            grimmoryCatalogSyncer.refresh(request = preparation.request, onProgress = onProgress)
        } else {
            grimmoryCatalogSyncer.sync(request = preparation.request, onProgress = onProgress)
        }
        persistRemoteSession(
            sessionStore = grimmoryCredentialStore,
            session = result.session,
            fallbackSession = preparation.fallbackSession,
            displayName = preparation.request.displayName,
            baseUrl = preparation.request.baseUrl,
            backupBaseUrl = preparation.request.backupBaseUrl,
            activeBaseUrl = result.activeBaseUrl ?: preparation.request.activeBaseUrl,
            username = preparation.request.username,
            toStoredSession = { activeSession, displayName, baseUrl, backupBaseUrl, activeBaseUrl, username ->
                activeSession.toStoredSession(
                    displayName = displayName,
                    baseUrl = baseUrl,
                    backupBaseUrl = backupBaseUrl,
                    activeBaseUrl = activeBaseUrl,
                    username = username,
                )
            },
            restoreFallbackSession = { savedSession, displayName, baseUrl, backupBaseUrl, activeBaseUrl, username ->
                savedSession.copy(
                    displayName = displayName,
                    baseUrl = baseUrl,
                    backupBaseUrl = backupBaseUrl,
                    activeBaseUrl = activeBaseUrl,
                    username = username,
                )
            },
        )
        remoteSourceConnectivityPolicy.markReachable(SourceType.GRIMMORY)
        if (result.hasCatalogChanges) {
            clearCoverState()
        }
        val progressPushWarning = progressPushWarningMessage(
            sourceLabel = "Grimmory",
            failures = result.progressPushFailures,
        )
        SourceSyncExecutionResult.Success(
            libraryCount = result.libraryCount,
            itemCount = result.itemCount,
            supportedFormatCounts = result.supportedFormatCounts,
            hasCatalogChanges = result.hasCatalogChanges,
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
        remoteSourceConnectivityPolicy.markFromFailure(SourceType.GRIMMORY, throwable)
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
        preparation: GrimmorySyncReady,
    ): SourceConnectExecutionResult = runSuspendCatching {
        val result = grimmoryCatalogSyncer.connect(preparation.request)
        kotlinx.coroutines.currentCoroutineContext().ensureActive()
        val previous = grimmoryCredentialStore.sessionFlow.value
        persistRemoteSession(
            sessionStore = grimmoryCredentialStore,
            session = result.session,
            fallbackSession = preparation.fallbackSession,
            displayName = preparation.request.displayName,
            baseUrl = preparation.request.baseUrl,
            backupBaseUrl = preparation.request.backupBaseUrl,
            activeBaseUrl = result.activeBaseUrl ?: preparation.request.activeBaseUrl,
            username = preparation.request.username,
            toStoredSession = { activeSession, displayName, baseUrl, backupBaseUrl, activeBaseUrl, username ->
                activeSession.toStoredSession(
                    displayName = displayName,
                    baseUrl = baseUrl,
                    backupBaseUrl = backupBaseUrl,
                    activeBaseUrl = activeBaseUrl,
                    username = username,
                )
            },
            restoreFallbackSession = { savedSession, displayName, baseUrl, backupBaseUrl, activeBaseUrl, username ->
                savedSession.copy(
                    displayName = displayName,
                    baseUrl = baseUrl,
                    backupBaseUrl = backupBaseUrl,
                    activeBaseUrl = activeBaseUrl,
                    username = username,
                )
            },
        )
        retirePreviousCatalog(previous)
        remoteSourceConnectivityPolicy.markReachable(SourceType.GRIMMORY)
        SourceConnectExecutionResult.Success(
            libraryCount = result.libraryCount,
            connection = preparation.activeConnection.copy(
                password = "",
                isConnecting = false,
                message = preparation.successConnectionMessage,
                isError = false,
            ).withCurrentStoredFlag(grimmoryCredentialStore.sessionFlow.value),
        )
    }.getOrElse { throwable ->
        remoteSourceConnectivityPolicy.markFromFailure(SourceType.GRIMMORY, throwable)
        SourceConnectExecutionResult.Failure(
            message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
            connection = preparation.activeConnection.copy(
                isConnecting = false,
                message = "${preparation.failurePrefix}: ${throwable.userFacingMessage()}",
                isError = true,
            ).withCurrentStoredFlag(grimmoryCredentialStore.sessionFlow.value),
        )
    }

    private suspend fun retirePreviousCatalog(previous: GrimmoryStoredSession?) {
        val saved = grimmoryCredentialStore.sessionFlow.value ?: return
        if (previous != null && !previous.matchesServerIdentity(saved.baseUrl, saved.backupBaseUrl, saved.username)) {
            kotlinx.coroutines.withContext(kotlinx.coroutines.NonCancellable) {
                catalog?.replaceSourceCatalog(SourceType.GRIMMORY, emptyList(), emptyList())
            }
        }
    }

    private fun matchingStoredSession(
        baseUrl: String,
        backupBaseUrl: String?,
        username: String,
    ): GrimmoryStoredSession? = grimmoryCredentialStore.sessionFlow.value?.takeIf { session ->
        session.matchesServerIdentity(
            baseUrl = baseUrl,
            backupBaseUrl = backupBaseUrl,
            username = username,
        )
    }
}

internal typealias GrimmorySyncPreparation = SourceSyncPreparation<GrimmoryCatalogSyncRequest, GrimmoryStoredSession>
internal typealias GrimmorySyncReady = SourceSyncPreparation.Ready<GrimmoryCatalogSyncRequest, GrimmoryStoredSession>
