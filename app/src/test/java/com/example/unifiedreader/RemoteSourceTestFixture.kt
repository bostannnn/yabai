package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope

@OptIn(ExperimentalCoroutinesApi::class)
internal class RemoteSourceTestFixture(scope: TestScope) {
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
    val stumpCredentials = FakeStumpCredentialStore(
        StumpStoredSession(
            displayName = "Stump",
            baseUrl = "https://stump.example",
            username = "reader",
            accessToken = "token",
            refreshToken = "refresh",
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
    val kavitaSyncer = FakeKavitaCatalogSyncer()
    val stumpSyncer = FakeStumpCatalogSyncer()
    val grimmorySyncer = FakeGrimmoryCatalogSyncer()
    private val connectivity = RemoteSourceConnectivityPolicy()
    val kavita = AppKavitaRemoteSource(
        AppKavitaCoordinator(kavitaSyncer, kavitaCredentials, connectivity), kavitaCredentials,
    )
    val stump = AppStumpRemoteSource(
        AppStumpCoordinator(stumpSyncer, stumpCredentials, connectivity), stumpCredentials,
    )
    val grimmory = AppGrimmoryRemoteSource(
        AppGrimmoryCoordinator(grimmorySyncer, grimmoryCredentials, connectivity), grimmoryCredentials,
    )
    val sources: Map<SourceType, RemoteSource> = listOf(kavita, stump, grimmory).associateBy { it.sourceType }
    val pages = FakeComicPageSourceCacheController()
    val libraries = FakeRemoteLibraryCacheStore()
    private val dispatcher = StandardTestDispatcher(scope.testScheduler)
    val covers = RemoteCoverController(
        coverDataSources = mapOf(
            SourceType.KAVITA to FakeKavitaCoverRepository(),
            SourceType.STUMP to FakeStumpCoverRepository(),
            SourceType.GRIMMORY to FakeGrimmoryCoverRepository(),
        ),
        coverAccess = mapOf(
            SourceType.KAVITA to KavitaCoverAccess(kavitaCredentials),
            SourceType.STUMP to StumpCoverAccess(stumpCredentials),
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
        selectedSeriesKeys = mapOf(SourceType.KAVITA to "kavita-series", SourceType.STUMP to "stump-series"),
        selectedItemId = "open-item",
    )
    val stateProvider: AppUiStateProvider = { state }
    val updateState: AppUiStateUpdater = { transform -> state = transform(state) }

    init {
        coordinator.initialize(updateState)
    }
}
