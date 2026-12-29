package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope

class AppRemoteSourcesCoordinator @Inject constructor(
    sources: Map<SourceType, @JvmSuppressWildcards RemoteSource>,
    controllerFactory: RemoteSourceConnectionControllerFactory,
) {
    private val controllers = sources.mapValues { (_, source) -> controllerFactory.create(source) }

    fun initialize(updateState: AppUiStateUpdater) = controllers.values.forEach { it.initialize(updateState) }

    internal fun libraryActions(
        source: SourceType,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) = controllers[source]?.libraryActions(stateProvider, updateState, scope)

    fun onServerDisplayNameChanged(source: SourceType, displayName: String, updateState: AppUiStateUpdater) {
        controllers.getValue(source).form.onDisplayNameChanged(displayName, updateState)
    }

    fun onServerBaseUrlChanged(source: SourceType, baseUrl: String, updateState: AppUiStateUpdater) {
        controllers.getValue(source).form.onBaseUrlChanged(baseUrl, updateState)
    }

    fun onServerBackupBaseUrlChanged(
        source: SourceType,
        backupBaseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(source).form.onBackupBaseUrlChanged(backupBaseUrl, updateState)
    }

    fun onServerUsernameChanged(source: SourceType, username: String, updateState: AppUiStateUpdater) {
        controllers.getValue(source).form.onUsernameChanged(username, updateState)
    }

    fun onServerPasswordChanged(
        source: SourceType,
        password: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(source).form.onPasswordChanged(password, updateState)
    }

    fun cancelConnect(source: SourceType, updateState: AppUiStateUpdater) {
        controllers.getValue(source).cancelConnect(updateState)
    }

    fun connectServer(
        source: SourceType,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(source).connect(stateProvider, updateState, scope)
    }

    /** The library's Refresh library, by hand or by itself: each server's light refresh, in place. */
    fun refreshSelectedRemoteLibrary(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers[stateProvider().selectedSource]?.refresh(stateProvider, updateState, scope, inPlace = true)
    }

    fun observeStoredSessions(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
    ) {
        controllers.values.forEach { it.observeStoredSession(scope, stateProvider, updateState) }
    }

    fun refreshServerLibrary(
        source: SourceType,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(source).refresh(stateProvider, updateState, scope)
    }

    fun fastSyncServerLibrary(
        source: SourceType,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        preserveLibraryContext: Boolean = false,
    ) {
        controllers.getValue(source).fastRefresh(stateProvider, updateState, scope, preserveLibraryContext)
    }
}
