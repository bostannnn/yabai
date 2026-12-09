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

    fun onKavitaDisplayNameChanged(
        displayName: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.KAVITA).form.onDisplayNameChanged(displayName, updateState)
    }

    fun onKavitaBaseUrlChanged(
        baseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.KAVITA).form.onBaseUrlChanged(baseUrl, updateState)
    }

    fun onKavitaBackupBaseUrlChanged(
        backupBaseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.KAVITA).form.onBackupBaseUrlChanged(backupBaseUrl, updateState)
    }

    fun onKavitaUsernameChanged(
        username: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.KAVITA).form.onUsernameChanged(username, updateState)
    }

    fun onKavitaPasswordChanged(
        password: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.KAVITA).form.onPasswordChanged(password, updateState)
    }

    fun onStumpDisplayNameChanged(
        displayName: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.STUMP).form.onDisplayNameChanged(displayName, updateState)
    }

    fun onStumpBaseUrlChanged(
        baseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.STUMP).form.onBaseUrlChanged(baseUrl, updateState)
    }

    fun onStumpBackupBaseUrlChanged(
        backupBaseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.STUMP).form.onBackupBaseUrlChanged(backupBaseUrl, updateState)
    }

    fun onStumpUsernameChanged(
        username: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.STUMP).form.onUsernameChanged(username, updateState)
    }

    fun onStumpPasswordChanged(
        password: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.STUMP).form.onPasswordChanged(password, updateState)
    }

    fun onGrimmoryDisplayNameChanged(
        displayName: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.GRIMMORY).form.onDisplayNameChanged(displayName, updateState)
    }

    fun onGrimmoryBaseUrlChanged(
        baseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.GRIMMORY).form.onBaseUrlChanged(baseUrl, updateState)
    }

    fun onGrimmoryBackupBaseUrlChanged(
        backupBaseUrl: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.GRIMMORY).form.onBackupBaseUrlChanged(backupBaseUrl, updateState)
    }

    fun onGrimmoryUsernameChanged(
        username: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.GRIMMORY).form.onUsernameChanged(username, updateState)
    }

    fun onGrimmoryPasswordChanged(
        password: String,
        updateState: AppUiStateUpdater,
    ) {
        controllers.getValue(SourceType.GRIMMORY).form.onPasswordChanged(password, updateState)
    }

    fun connectKavitaServer(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(SourceType.KAVITA).connect(stateProvider, updateState, scope)
    }

    fun connectStumpServer(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(SourceType.STUMP).connect(stateProvider, updateState, scope)
    }

    fun connectGrimmoryServer(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(SourceType.GRIMMORY).connect(stateProvider, updateState, scope)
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

    fun refreshKavitaLibrary(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(SourceType.KAVITA).refresh(stateProvider, updateState, scope)
    }

    fun fastSyncKavitaLibrary(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        preserveLibraryContext: Boolean = false,
    ) {
        controllers.getValue(SourceType.KAVITA).fastRefresh(stateProvider, updateState, scope, preserveLibraryContext)
    }

    fun refreshStumpLibrary(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(SourceType.STUMP).refresh(stateProvider, updateState, scope)
    }

    fun refreshGrimmoryLibrary(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        controllers.getValue(SourceType.GRIMMORY).refresh(stateProvider, updateState, scope)
    }
}
