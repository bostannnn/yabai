package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import java.util.logging.Logger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch

/** The shared settings/sign-in/sync lifecycle; all server policy comes from [remoteSource]. */
class RemoteSourceConnectionController(
    private val remoteSource: RemoteSource,
    private val remoteCoverController: RemoteCoverController,
    private val sourceSyncTimes: SourceSyncTimeStore,
    libraryLists: RemoteSourceLibraryLists,
) {
    val form = RemoteSourceConnectionForm(remoteSource)
    private val source = remoteSource.sourceType
    private val sessionFlow = remoteSource.sessionFlow
    private val libraryLists = libraryLists.takeIf { SourceCapability.LIBRARY_LIST in remoteSource.capabilities }

    fun initialize(updateState: AppUiStateUpdater) {
        form.update(updateState) { connection -> connection.withStoredSession(sessionFlow.value) }
    }

    private var signIn: Job? = null

    /** The saved server's libraries, so a form put back to its saved values gets its reading defaults back too. */
    private var savedLibraries: List<Library> = emptyList()

    /**
     * Ends a sign-in and puts the saved server back into the form; with no sign-in running it only drops what was
     * typed. A committed session survives cancellation. Refresh and background sync have their own lifetime.
     */
    fun cancelConnect(updateState: AppUiStateUpdater) {
        signIn?.cancel()
        signIn = null
        form.update(updateState) { current ->
            val signingIn = current.activeAction == ServerConnectionAction.Connect
            val stored = sessionFlow.value
            when {
                !signingIn && (stored == null || current.isConnecting) -> current
                stored == null -> current.ended()
                current.hasStoredSession -> current.savedValues(stored, savedLibraries).let { if (signingIn) it.ended() else it }
                else -> current.savedValues(stored, savedLibraries).ended()
            }
        }
    }

    fun connect(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        // One sign-in or sync at a time: a second would interleave its progress and save over the first.
        val connection = form.connection(stateProvider())
        if (connection.isConnecting) return
        when (val preparation = remoteSource.prepareConnect(connection)) {
            is RemoteSourcePreparation.Invalid -> form.update(updateState) {
                preparation.connection.copy(activeAction = null)
            }
            RemoteSourcePreparation.MissingSession -> Unit
            is RemoteSourcePreparation.Ready -> {
                form.update(updateState) {
                    preparation.activeConnection.copy(
                        isConnecting = true,
                        activeAction = ServerConnectionAction.Connect,
                        syncProgressFraction = null,
                        syncProgressLabel = null,
                        message = "Connecting to ${remoteSource.name}.",
                        isError = false,
                    )
                }
                signIn = scope.launch { finishConnect(preparation, updateState) }
            }
        }
    }

    private suspend fun finishConnect(
        preparation: RemoteSourcePreparation.Ready,
        updateState: AppUiStateUpdater,
    ) {
        val result = remoteSource.executeConnect(preparation)
        currentCoroutineContext().ensureActive()
        when (result) {
            is SourceConnectExecutionResult.Success -> {
                rememberLibraries(preparation.request, result.availableLibraries, clearPages = true)
                currentCoroutineContext().ensureActive()
                form.update(updateState) {
                    result.connection.copy(activeAction = null, availableLibraries = result.availableLibraries)
                        .withCurrentStoredFlag(sessionFlow.value)
                }
            }
            is SourceConnectExecutionResult.Failure -> form.update(updateState) {
                result.connection.copy(activeAction = null).withCurrentStoredFlag(sessionFlow.value)
            }
        }
    }

    /**
     * Follows the saved sign-in: a renewed token or a sign-in elsewhere updates the form, and a server that lists its
     * libraries shows the cached list straight away.
     */
    fun observeStoredSession(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
    ) {
        scope.launch {
            sessionFlow.collectLatest { session ->
                if (!form.connection(stateProvider()).isConnecting) {
                    form.update(updateState) { connection ->
                        remoteSource.refreshedConnectionState(connection.withStoredSession(session))
                    }
                }
                if (session == null || libraryLists == null) return@collectLatest
                val cachedLibraries = libraryLists.libraryCacheStore.getCachedLibraries(
                    sourceType = source,
                    baseUrl = session.baseUrl,
                    username = session.username,
                )
                savedLibraries = cachedLibraries
                if (cachedLibraries.isEmpty()) return@collectLatest
                form.update(updateState) { connection ->
                    val isSameAccount = connection.hasStoredSession &&
                        connection.baseUrl == session.baseUrl &&
                        connection.username == session.username
                    if (isSameAccount) connection.copy(availableLibraries = cachedLibraries) else connection
                }
            }
        }
    }

    /** Settings' full sync opens the library for a reader who is still there; the library's refresh keeps its current context. */
    fun refresh(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        inPlace: Boolean = false,
    ) {
        val action = if (inPlace) remoteSource.libraryRefreshAction else ServerConnectionAction.Sync
        sync(action, stayInPlace = inPlace, stateProvider, updateState, scope)
    }

    fun fastRefresh(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        preserveLibraryContext: Boolean = false,
    ) {
        sync(ServerConnectionAction.FastSync, stayInPlace = preserveLibraryContext, stateProvider, updateState, scope)
    }

    private fun sync(
        action: ServerConnectionAction,
        stayInPlace: Boolean,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        val connection = form.connection(stateProvider())
        if (connection.isConnecting) return
        when (val preparation = remoteSource.prepareRefresh(connection)) {
            RemoteSourcePreparation.MissingSession -> form.update(updateState) { current ->
                current.copy(message = remoteSource.missingSessionMessage(action), activeAction = null, isError = true)
            }
            is RemoteSourcePreparation.Invalid -> form.update(updateState) {
                preparation.connection.copy(activeAction = null)
            }
            is RemoteSourcePreparation.Ready -> {
                form.update(updateState) {
                    preparation.activeConnection.copy(
                        isConnecting = true,
                        activeAction = action,
                        syncProgressFraction = remoteSource.syncStartProgress.fraction,
                        syncProgressLabel = remoteSource.syncStartProgress.message,
                        message = remoteSource.syncingMessage(action),
                        isError = false,
                        availableLibraries = connection.availableLibraries.ifEmpty { savedLibraries },
                    )
                }
                scope.launch { finishSync(preparation, action, stayInPlace, updateState) }
            }
        }
    }

    private suspend fun finishSync(
        preparation: RemoteSourcePreparation.Ready,
        action: ServerConnectionAction,
        stayInPlace: Boolean,
        updateState: AppUiStateUpdater,
    ) {
        val result = remoteSource.executeSync(
            preparation = preparation,
            action = action,
            clearCoverState = { remoteCoverController.refreshSourceAfterCatalogSync(source) },
            onProgress = { progress ->
                form.update(updateState) { connection ->
                    connection.copy(
                        isConnecting = true,
                        activeAction = action,
                        syncProgressFraction = remoteSource.progressAfter(connection.syncProgressFraction, progress.fraction),
                        syncProgressLabel = progress.message,
                        message = remoteSource.syncingMessage(action),
                        isError = false,
                    )
                }
            },
        )
        when (result) {
            is SourceSyncExecutionResult.Success -> {
                sourceSyncTimes.markSynced(source)
                rememberLibraries(preparation.request, result.availableLibraries, clearPages = result.hasCatalogChanges)
                val synced = result.connection.copy(activeAction = null, availableLibraries = result.availableLibraries)
                updateState { state -> form.afterSync(state, synced, stayInPlace) }
            }
            // The catalog stays as it was, and its libraries' reading defaults with it.
            is SourceSyncExecutionResult.Failure -> form.update(updateState) { current ->
                result.connection.copy(activeAction = null, availableLibraries = current.availableLibraries)
            }
        }
    }

    /** Saves the library list a sign-in or sync returned, and drops cached pages that may be stale. */
    private suspend fun rememberLibraries(
        request: SourceSyncRequest,
        libraries: List<Library>,
        clearPages: Boolean,
    ) {
        val lists = libraryLists ?: return
        savedLibraries = libraries
        runSuspendCatching {
            lists.libraryCacheStore.replaceCachedLibraries(
                sourceType = source,
                baseUrl = request.baseUrl,
                username = request.username,
                libraries = libraries,
            )
        }.onFailure { error ->
            Logger.getLogger("RemoteSourceConnection").warning("Could not cache $source libraries (${error.javaClass.simpleName})")
        }
        if (clearPages) lists.pageCacheController.clearSourcePageCache(source)
    }
}

private fun RemoteSourceConnectionUiState.savedValues(session: StoredSourceSession, libraries: List<Library>) =
    withStoredSession(session).copy(availableLibraries = availableLibraries.ifEmpty { libraries })

private fun RemoteSourceConnectionUiState.ended() =
    copy(isConnecting = false, activeAction = null, message = null, isError = false, password = "")
