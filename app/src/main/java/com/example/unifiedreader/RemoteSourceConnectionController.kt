package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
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
    private val libraries = RemoteServerLibraries(remoteSource, libraryLists)
    private var signIn: Job? = null

    fun initialize(updateState: AppUiStateUpdater) {
        form.update(updateState) { connection -> connection.withStoredSession(sessionFlow.value) }
    }

    internal fun libraryActions(provider: AppUiStateProvider, update: AppUiStateUpdater, scope: CoroutineScope) =
        libraries.actions(form, provider, update, scope) { ids, inPlace ->
            sync(Refresh(ServerConnectionAction.Sync, inPlace, ids), provider, update, scope)
        }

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
                current.hasStoredSession -> current.savedValues(stored, libraries.saved).let { if (signingIn) it.ended() else it }
                else -> current.savedValues(stored, libraries.saved).ended()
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
        if (connection.isConnecting || connection.libraryPicker != null) return
        when (val preparation = remoteSource.prepareConnect(connection.copy(fullSyncThisRun = false))) {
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
                signIn = scope.launch { finishConnect(preparation, updateState, scope) }
            }
        }
    }

    private suspend fun finishConnect(
        preparation: RemoteSourcePreparation.Ready,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        val result = remoteSource.executeConnect(preparation)
        currentCoroutineContext().ensureActive()
        when (result) {
            is SourceConnectExecutionResult.Success -> {
                libraries.remember(preparation.request, result.availableLibraries, clearPages = true)
                currentCoroutineContext().ensureActive()
                form.update(updateState) {
                    result.connection.copy(activeAction = null, availableLibraries = result.availableLibraries)
                        .withCurrentStoredFlag(sessionFlow.value)
                }
                if (result.connection.librarySync?.needsChoice == true) libraries.open(form, updateState, scope)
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
                val current = form.connection(stateProvider())
                if (current.isConnecting && libraries.management != null) return@collectLatest
                if (!current.isConnecting) {
                    form.update(updateState) { connection ->
                        val restored = connection.withStoredSession(session)
                        remoteSource.refreshedConnectionState(
                            if (libraries.management == null) restored else restored.copy(availableLibraries = libraries.saved),
                        )
                    }
                }
                libraries.restore(session, form, updateState)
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
        sync(Refresh(action, inPlace), stateProvider, updateState, scope)
    }

    fun fastRefresh(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        preserveLibraryContext: Boolean = false,
    ) {
        sync(Refresh(ServerConnectionAction.FastSync, preserveLibraryContext), stateProvider, updateState, scope)
    }

    private class Refresh(
        val action: ServerConnectionAction,
        val stayInPlace: Boolean,
        val selection: Set<String>? = null,
    )

    private fun sync(
        refresh: Refresh,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        val action = refresh.action
        val selection = refresh.selection
        val connection = form.connection(stateProvider())
        if (connection.isConnecting || connection.libraryPicker != null) return
        when (val preparation = remoteSource.prepareRefresh(connection.copy(fullSyncThisRun = false))) {
            RemoteSourcePreparation.MissingSession -> form.update(updateState) { current ->
                current.copy(
                    message = remoteSource.missingSessionMessage(action), activeAction = null, isError = true, fullSyncThisRun = false,
                )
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
                        availableLibraries = connection.availableLibraries.ifEmpty { libraries.saved },
                    )
                }
                scope.launch {
                    if (selection != null && !libraries.select(selection)) {
                        form.update(updateState) {
                            it.copy(
                                isConnecting = false, activeAction = null, syncProgressLabel = null, syncProgressFraction = null,
                                isError = true, message = "Couldn’t save your library choices. Try again.",
                            )
                        }
                        return@launch
                    }
                    finishSync(preparation, refresh, updateState, scope, connection)
                }
            }
        }
    }

    private suspend fun finishSync(
        preparation: RemoteSourcePreparation.Ready,
        refresh: Refresh,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        before: RemoteSourceConnectionUiState,
    ) {
        val action = refresh.action
        val stayInPlace = refresh.stayInPlace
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
            SourceSyncExecutionResult.ChooseLibraries -> {
                form.update(updateState) { before.copy(availableLibraries = libraries.saved).withCurrentStoredFlag(sessionFlow.value) }
                libraries.open(form, updateState, scope, stayInPlace, refresh = libraries.management?.refreshOnOpen == true)
            }
            is SourceSyncExecutionResult.Success -> {
                if (result.connection.librarySync == null) sourceSyncTimes.markSynced(source)
                libraries.remember(preparation.request, result.availableLibraries, clearPages = result.hasCatalogChanges)
                val synced = result.connection.copy(
                    activeAction = null, availableLibraries = result.availableLibraries,
                    fullSyncThisRun = when (action) {
                        ServerConnectionAction.Sync, ServerConnectionAction.FullSync -> true
                        else -> before.fullSyncThisRun && !result.hasCatalogChanges
                    },
                )
                updateState { state -> form.afterSync(state, synced, stayInPlace) }
            }
            // The catalog stays as it was, and its libraries' reading defaults with it.
            is SourceSyncExecutionResult.Failure -> form.update(updateState) { current ->
                result.connection.copy(activeAction = null, availableLibraries = current.availableLibraries, fullSyncThisRun = false)
            }
        }
    }
}

private fun RemoteSourceConnectionUiState.savedValues(session: StoredSourceSession, libraries: List<Library>) =
    withStoredSession(session).copy(availableLibraries = availableLibraries.ifEmpty { libraries })

private fun RemoteSourceConnectionUiState.ended() =
    copy(isConnecting = false, activeAction = null, message = null, isError = false, password = "")
