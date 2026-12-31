package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesStateComputer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope

/** Wires the catalog without starting observation or advancing the test scheduler. */
@OptIn(ExperimentalCoroutinesApi::class)
internal class AppCatalogTestHarness(
    scope: TestScope,
    items: List<ReadableItem>,
    libraries: List<Library> = emptyList(),
    initialHydrated: Boolean = true,
    withRemoteCovers: Boolean = true,
) {
    private val dispatcher = StandardTestDispatcher(scope.testScheduler)
    val dispatchers = AppDispatchers(io = dispatcher, default = dispatcher)
    private val libraryRepository = FakeLibraryRepository(libraries)
    val repository = FakeReadableItemRepository(items)
    val settings = FakeSettingsPreferencesStore()
    val readiness = FakeRemoteCatalogReadiness(initialHydrated = initialHydrated)
    val policy = RemoteSourceConnectivityPolicy()
    val covers = RemoteCoverController(
        coverDataSources = if (withRemoteCovers) {
            mapOf(
                SourceType.KAVITA to FakeKavitaCoverRepository(),
                SourceType.GRIMMORY to FakeGrimmoryCoverRepository(),
            )
        } else {
            emptyMap()
        },
        coverAccess = if (withRemoteCovers) {
            mapOf(
                SourceType.KAVITA to KavitaCoverAccess(FakeKavitaCredentialStore()),
                SourceType.GRIMMORY to GrimmoryCoverAccess(FakeGrimmoryCredentialStore()),
            )
        } else {
            emptyMap()
        },
        remoteSourceConnectivityPolicy = policy,
        visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
        appDispatchers = dispatchers,
        applicationScope = scope.backgroundScope,
    )
    val recomputeCoordinator by lazy {
        AppLibraryStateRecomputeCoordinator(
            libraryDerivedStateComputer = LibraryDerivedStateComputer(),
            libraryShelvesStateComputer = LibraryShelvesStateComputer(
                seriesContinuationResolver = LibrarySeriesContinuationResolver(),
            ),
            appDispatchers = dispatchers,
        )
    }

    fun recomputingUpdater(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        publishState: (AppUiState) -> Unit,
    ): AppUiStateUpdater = { reducer ->
        recomputeCoordinator.updateState(stateProvider(), reducer, scope, publishState)
    }

    fun coordinator(
        downloads: List<RemoteItemDownloadDataSource>,
        documents: FakeLocalDocumentRepository = FakeLocalDocumentRepository(),
        reader: FakeReaderSessionStore = FakeReaderSessionStore(),
        cache: RemoteItemLocalStateCache = EmptyRemoteItemLocalStateCache,
        snapshotDispatchers: AppDispatchers = dispatchers,
    ): AppCatalogStateCoordinator {
        val assembler = AppLibraryStateAssembler(documents, downloads, cache)
        return AppCatalogStateCoordinator(
            libraryRepository = libraryRepository,
            readableItemRepository = repository,
            localDocumentRepository = documents,
            libraryStateAssembler = assembler,
            observeAppCatalogSnapshotsUseCase = ObserveAppCatalogSnapshotsUseCase(
                settingsPreferencesStore = settings,
                libraryRepository = libraryRepository,
                readableItemRepository = repository,
                remoteCatalogReadiness = readiness,
                localDocumentRepository = documents,
                readerSessionStore = reader,
                libraryStateAssembler = assembler,
                appDispatchers = snapshotDispatchers,
            ),
            readerSessionStore = reader,
            remoteCoverController = covers,
            appDispatchers = dispatchers,
        )
    }
}
