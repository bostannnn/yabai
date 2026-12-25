package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope

@OptIn(ExperimentalCoroutinesApi::class)
internal class RemoteSourceTestFixture(scope: TestScope, kavitaFailure: Throwable? = null) {
    val kavitaCredentials = FakeKavitaCredentialStore(
        KavitaStoredSession(
            displayName = "Kavita",
            baseUrl = "https://kavita.example",
            username = "reader",
            accessToken = "token",
            refreshToken = "refresh",
            apiKey = "key",
        ),
    )
    val grimmoryCredentials = FakeGrimmoryCredentialStore(
        GrimmoryStoredSession(
            displayName = "Grimmory",
            baseUrl = "https://grimmory.example",
            username = "reader",
            accessToken = "token",
            refreshToken = "refresh",
        ),
    )
    val kavitaSyncer = FakeKavitaCatalogSyncer(failure = kavitaFailure)
    val grimmorySyncer = FakeGrimmoryCatalogSyncer()
    private val connectivity = RemoteSourceConnectivityPolicy()
    val kavita = AppKavitaRemoteSource(
        AppKavitaCoordinator(kavitaSyncer, kavitaCredentials, connectivity), kavitaCredentials,
    )
    val grimmory = AppGrimmoryRemoteSource(
        AppGrimmoryCoordinator(grimmorySyncer, grimmoryCredentials, connectivity), grimmoryCredentials,
    )
    val sources: Map<SourceType, RemoteSource> = listOf(kavita, grimmory).associateBy { it.sourceType }
    val pages = FakeComicPageSourceCacheController()
    val libraries = FakeRemoteLibraryCacheStore()
    private val dispatcher = StandardTestDispatcher(scope.testScheduler)
    val covers = RemoteCoverController(
        coverDataSources = mapOf(
            SourceType.KAVITA to FakeKavitaCoverRepository(),
            SourceType.GRIMMORY to FakeGrimmoryCoverRepository(),
        ),
        coverAccess = mapOf(
            SourceType.KAVITA to KavitaCoverAccess(kavitaCredentials),
            SourceType.GRIMMORY to GrimmoryCoverAccess(grimmoryCredentials),
        ),
        remoteSourceConnectivityPolicy = connectivity,
        visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
        appDispatchers = AppDispatchers(io = dispatcher, default = dispatcher),
        applicationScope = scope.backgroundScope,
    )
    val factory = RemoteSourceConnectionControllerFactory(covers, SourceSyncTimeStore { null }, libraries, pages)
    val coordinator = AppRemoteSourcesCoordinator(sources, factory)
    var state = AppUiState(
        topLevel = TopLevelDestination.Settings,
        selectedSeriesKeys = mapOf(SourceType.KAVITA to "kavita-series"),
        selectedItemId = "open-item",
    )
    val stateProvider: AppUiStateProvider = { state }
    val updateState: AppUiStateUpdater = { transform -> state = transform(state) }

    init {
        coordinator.initialize(updateState)
    }
}
