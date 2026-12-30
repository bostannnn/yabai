package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import javax.inject.Inject
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

class BookOrbitRequest internal constructor(
    internal val session: BookOrbitStoredSession,
    internal val addressRevision: Long,
    internal val signInIsCurrent: (() -> Boolean)? = null,
) : SourceSyncRequest {
    override val baseUrl get() = session.baseUrl
    override val username get() = session.username
}

internal typealias BookOrbitPreparation = SourceSyncPreparation<BookOrbitRequest, BookOrbitStoredSession>
internal typealias BookOrbitReady = SourceSyncPreparation.Ready<BookOrbitRequest, BookOrbitStoredSession>

class AppBookOrbitCoordinator @Inject constructor(
    private val syncer: BookOrbitCatalogSyncer,
    private val store: BookOrbitCredentialStore,
    private val connectivity: RemoteSourceConnectivityPolicy,
) {
    internal val libraryManagement = BookOrbitLibraryManagement(store, syncer)

    fun refreshedConnectionState(connection: RemoteSourceConnectionUiState): RemoteSourceConnectionUiState {
        val backup = normalizeServerBaseUrl(connection.backupBaseUrl)
        val session = matchingSession(normalizeServerBaseUrl(connection.baseUrl), backup)
            ?.takeIf { connection.backupBaseUrl.isBlank() || backup != null }
        return connection.copy(
            username = "",
            hasStoredSession = session != null,
            newerThanTested = session?.newerThanTested == true,
            uploadWarning = session?.uploadWarning,
            downloadWarning = session?.downloadWarning,
            lastFullSyncAt = session?.lastFullSyncAt,
        )
    }

    // Never reuse a saved key for an address the user just added to the form.
    private fun matchingSession(base: String?, backup: String?) =
        store.sessionFlow.value?.takeIf { it.baseUrl == base && it.backupBaseUrl == backup }

    internal fun prepareConnect(connection: RemoteSourceConnectionUiState): BookOrbitPreparation {
        val signInIsCurrent = store.beginSignIn()
        val revision = store.addressRevision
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
                    BookOrbitRequest(request, revision, signInIsCurrent),
                    connection.copy(baseUrl = baseUrl, backupBaseUrl = backupBaseUrl.orEmpty(), username = "", password = ""),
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
            BookOrbitRequest(input.session, store.addressRevision), input.connection, input.session,
            connectionSuccessMessage("BookOrbit library synced.", input.cleartextWarningMessage),
            "Couldn’t sync BookOrbit. Try again.",
        )
    }

    internal suspend fun executeConnect(ready: BookOrbitReady): SourceConnectExecutionResult = runSuspendCatching {
        val request = ready.request
        val isCurrent = checkNotNull(request.signInIsCurrent)
        val result = syncer.connect(request.session)
        currentCoroutineContext().ensureActive()
        syncer.publish(result.session, isCurrent) {
            store.updateSession { current ->
                check(isCurrent())
                // Publish the sign-in and its sync state in the same encrypted preferences commit.
                val next = current?.takeIf { it.sameOwner(result.session) }?.let {
                    result.session.copy(
                        librarySync = it.librarySync, mergedBooks = it.mergedBooks,
                        goneItems = if (it.accessToken == result.session.accessToken) it.goneItems else emptySet(),
                        cardRevisions = it.cardRevisions, progressEchoes = it.progressEchoes,
                        changeMarks = if (it.accessToken == result.session.accessToken) it.changeMarks else null,
                        readOnlyKey = it.readOnlyKey && !result.writable && it.accessToken == result.session.accessToken,
                        heldVersion = it.heldVersion?.takeIf { version -> version == result.session.serverVersion },
                    )
                } ?: result.session
                if (store.addressRevision == request.addressRevision) next else {
                    // A network reset wins even when the previous preference was already primary.
                    val active = current?.takeIf { it.sameAccountAndServer(result.session) }?.activeBaseUrl
                    next.copy(activeBaseUrl = active)
                }
            }
        }
        val saved = checkNotNull(store.sessionFlow.value)
        check(saved.sameAccountAndServer(result.session))
        SourceConnectExecutionResult.Success(
            result.libraries.size, result.libraries.map { it.withContent(saved.librarySync) }, ready.completed(saved),
        )
    }.getOrElse { failure ->
        val state = ready.failure(failure, connecting = true)
        SourceConnectExecutionResult.Failure(checkNotNull(state.message), state)
    }

    internal suspend fun executeSync(
        ready: BookOrbitReady,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
        refresh: Boolean = false,
    ): SourceSyncExecutionResult = runSuspendCatching {
        val request = ready.request.session
        val result = if (refresh) syncer.refresh(request, onProgress) else syncer.sync(request, onProgress)
        val (connection, outcome) = when (result) {
            BookOrbitSyncResult.ChooseLibraries -> return@runSuspendCatching SourceSyncExecutionResult.ChooseLibraries
            is BookOrbitSyncResult.Synced -> result
        }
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
        val message = when {
            session.queueHeld -> READING_PAUSED
            session.canDownload -> successConnectionMessage
            else -> "$successConnectionMessage $DOWNLOAD_PERMISSION"
        }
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
