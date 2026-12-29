package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import javax.inject.Inject
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

internal typealias BookOrbitPreparation = SourceSyncPreparation<BookOrbitStoredSession, BookOrbitStoredSession>
internal typealias BookOrbitReady = SourceSyncPreparation.Ready<BookOrbitStoredSession, BookOrbitStoredSession>

class AppBookOrbitCoordinator @Inject constructor(
    private val syncer: BookOrbitCatalogSyncer,
    private val store: BookOrbitCredentialStore,
    private val connectivity: RemoteSourceConnectivityPolicy,
) {
    fun refreshedConnectionState(connection: RemoteSourceConnectionUiState): RemoteSourceConnectionUiState {
        val backup = normalizeServerBaseUrl(connection.backupBaseUrl)
        val session = matchingSession(normalizeServerBaseUrl(connection.baseUrl), backup)
            ?.takeIf { connection.backupBaseUrl.isBlank() || backup != null }
        return connection.copy(
            username = "",
            hasStoredSession = session != null,
            newerThanTested = session?.newerThanTested == true,
            downloadWarning = session?.downloadWarning,
        )
    }

    // Never reuse a saved key for an address the user just added to the form.
    private fun matchingSession(base: String?, backup: String?) =
        store.sessionFlow.value?.takeIf { it.baseUrl == base && it.backupBaseUrl == backup }

    internal fun prepareConnect(connection: RemoteSourceConnectionUiState): BookOrbitPreparation {
        val input = prepareRemoteConnectInput(
            connection = connection,
            displayName = connection.displayName.ifBlank { SourceType.BOOKORBIT.displayName() },
            baseUrl = connection.baseUrl,
            backupBaseUrl = connection.backupBaseUrl,
            username = "",
            password = connection.password.trim(),
            invalidConnection = { connection.failed(it) },
            matchingStoredSession = { base, backup, _ -> matchingSession(base, backup) },
            missingRequiredFieldsMessage = "Enter a name for this BookOrbit server.",
            missingCredentialMessage = "Enter your BookOrbit API key.",
        )
        return when (input) {
            is RemoteConnectionInputPreparation.Invalid -> SourceSyncPreparation.Invalid(input.connection)
            is RemoteConnectionInputPreparation.Ready -> with(input.input) {
                val request = BookOrbitStoredSession(
                    displayName, baseUrl, backupBaseUrl, activeBaseUrl,
                    accessToken = password ?: checkNotNull(savedSession).accessToken,
                )
                SourceSyncPreparation.Ready(
                    request, connection.copy(baseUrl = baseUrl, backupBaseUrl = backupBaseUrl.orEmpty(), username = "", password = ""),
                    savedSession, connectionSuccessMessage("Connected to BookOrbit.", cleartextWarningMessage),
                    "Couldn’t connect to BookOrbit. Check the address and API key.",
                )
            }
        }
    }

    internal fun prepareRefresh(connection: RemoteSourceConnectionUiState): BookOrbitPreparation = when (
        val input = prepareRemoteRefreshInput(
            connection = connection,
            storedSession = store.sessionFlow.value,
            restoreConnection = { state, session -> state.withStoredSession(session) },
            refreshedConnectionState = ::refreshedConnectionState,
            invalidConnection = { state, message -> state.failed(message) },
        )
    ) {
        StoredSessionRefreshInputPreparation.MissingSession -> SourceSyncPreparation.MissingSession
        is StoredSessionRefreshInputPreparation.Invalid -> SourceSyncPreparation.Invalid(input.connection)
        is StoredSessionRefreshInputPreparation.Ready -> SourceSyncPreparation.Ready(
            input.session, input.connection, input.session,
            connectionSuccessMessage("BookOrbit library synced.", input.cleartextWarningMessage),
            "Couldn’t sync BookOrbit. Try again.",
        )
    }

    internal suspend fun executeConnect(ready: BookOrbitReady): SourceConnectExecutionResult = runSuspendCatching {
        val result = syncer.connect(ready.request)
        currentCoroutineContext().ensureActive()
        store.save(result.session)
        check(store.sessionFlow.value?.matchesKey(result.session) == true)
        SourceConnectExecutionResult.Success(result.libraries.size, result.libraries, ready.completed(result.session))
    }.getOrElse { failure ->
        val state = ready.failure(failure, connecting = true)
        SourceConnectExecutionResult.Failure(checkNotNull(state.message), state)
    }

    internal suspend fun executeSync(
        ready: BookOrbitReady,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult = runSuspendCatching {
        val (connection, outcome) = syncer.sync(ready.request, onProgress)
        if (outcome.hasCatalogChanges) clearCoverState()
        SourceSyncExecutionResult.Success(
            libraryCount = outcome.libraryCount,
            itemCount = outcome.itemCount,
            supportedFormatCounts = outcome.supportedFormatCounts,
            availableLibraries = connection.libraries,
            hasCatalogChanges = outcome.hasCatalogChanges,
            connection = ready.completed(connection.session),
        )
    }.getOrElse { failure ->
        val state = ready.failure(failure, connecting = false)
        SourceSyncExecutionResult.Failure(checkNotNull(state.message), state)
    }

    private fun BookOrbitReady.completed(session: BookOrbitStoredSession): RemoteSourceConnectionUiState {
        connectivity.markReachable(SourceType.BOOKORBIT)
        val message = if (session.canDownload) successConnectionMessage else "$successConnectionMessage $DOWNLOAD_PERMISSION"
        return activeConnection.withStoredSession(session).copy(
            isConnecting = false, message = message, isError = false,
        ).withCurrentStoredFlag(store.sessionFlow.value)
    }

    private fun BookOrbitReady.failure(error: Throwable, connecting: Boolean): RemoteSourceConnectionUiState {
        connectivity.markFromFailure(SourceType.BOOKORBIT, error)
        val failed = activeConnection.failed(error.bookOrbitMessage(failurePrefix, connecting))
        return refreshedConnectionState(failed).withCurrentStoredFlag(store.sessionFlow.value)
    }

    private fun RemoteSourceConnectionUiState.failed(reason: String) = copy(
        password = "", isConnecting = false, syncProgressFraction = null, syncProgressLabel = null, message = reason, isError = true,
    )
}
