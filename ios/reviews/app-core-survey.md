# Android app → iOS ownership survey

> **Superseded in part, 2026-12-08.** The findings and the coverage checks below stand. "Corrected queue lines" does not: queue line 11 replaced
> the survey's slices with lines 12 to 46, and every back-edge of finding 1 has an owner there. Destinations changed too (server code goes to `AppKavita`, `AppGrimmory`, `AppStump`; local
> files to `DataLocal`; §13, §18, §30 and part of §17 to `AppCore`). See `../../IOS_PORT_PLAN.md`, "The `app`
> split", for the owners and the map from each section to its line.

Slice 8 · 2026-12-08 · survey only. No Swift or Android code was changed.

## Scope and accounting

All paths in the main table are relative to `app/src/main/java/com/example/unifiedreader/`. Test paths include their source set and are relative to `app/src/`; they have the same `java/com/example/unifiedreader/` prefix. Counts are individual `wc -l` results, including blank lines and comments. Every Kotlin file is assigned once; a mixed file is charged wholly to its logic destination, not split by guessed percentages. These are survey destinations, not approval of unresolved module boundaries.

Read `ios/AGENTS.md`, `ARCHITECTURE_RULES.md`, and the plan’s Decisions, Order of work, Slice queue and Android to iOS table. Inspected every Kotlin file’s declarations, dependencies and relevant implementation/test cases in the four requested source sets. This is a scope and dependency survey, not an exhaustive behavior audit or a parity test run.

The app depends on feature APIs that are not scheduled as foundations yet. “Feature… foundations” below means that module’s non-app contracts/logic must first have its own queue line; slice 10 is not a substitute for those implementations. `CoreModel` is an implicit prerequisite throughout.

## Ownership gates — resolve before scheduling dependent ports

**G1 — shared contracts and target cycles.** `SourceSessionContracts`, encrypted stores, `RemoteAccessSessionSupport`, address failover and connectivity policy are shared by all servers. Their accounting destination is AppCore under the plan’s helper/store rule, but DataKavita/DataGrimmory/DataStump cannot import AppCore if AppCore imports those targets. `GrimmoryCredentialStore.kt` also defines the cipher used by the other servers. `SourceSyncResults.kt` imports settings presentation types; the three `App…Coordinator` files use these types. The lower-level owner of shared contracts, the separation of presentation from server sync, and the shared cipher boundary need a decision. Do not copy these back-edges or invent a new target silently.

**G2 — cross-feature contracts and mixed files.** Archive engines use `LocalDocumentRecord` from local import code; local import uses archive engines. Reader persistence calls `AppStartupTasks`; repositories use startup/catalog interfaces; covers refer to concrete server credentials; list UI calls AppViewModel while AppViewModel assembles list state. Resolve these contract boundaries before implementation. Whole-file destinations below identify the logic owner; small wiring fragments stay in the app. No new target or final location for the disputed contracts is decided here.

Consequently the numbered slices below are a conditional implementation order: numeric prerequisites precede their consumers, but G1/G2 and the explicitly named unscheduled feature foundations are real blockers. There is no honest unconditional topological order for a literal whole-file translation of the current package. Do not mark the blocked rows runnable merely because earlier numeric rows completed.

## Main Kotlin inventory

| File | wc -l | Area / slice | Destination | Ownership note |
|---|---:|---|---|---|
| `AddToListHost.kt` | 95 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppActiveRouteStateBridge.kt` | 95 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppActiveRouteStore.kt` | 258 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppBookPageLists.kt` | 25 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppCatalogStateCoordinator.kt` | 302 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppCblImport.kt` | 60 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppColdStartLibraryViewCoordinator.kt` | 130 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppComicReaderModeController.kt` | 130 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppComicReadingDirectionController.kt` | 130 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppCoroutinesModule.kt` | 27 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `AppCoverPreloadController.kt` | 364 | 26 — Cover preload coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppGrimmoryCoordinator.kt` | 279 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `AppGrimmoryRemoteSourceController.kt` | 59 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppHomeReadingOrder.kt` | 47 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppInitialUiStateFactory.kt` | 46 | 32 — Application state owner and integration tests | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppJournalWarmup.kt` | 40 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `AppKavitaCoordinator.kt` | 315 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `AppKavitaRemoteSourceController.kt` | 78 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryActionsCoordinator.kt` | 68 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryAutoRefreshCoordinator.kt` | 48 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryBrowseController.kt` | 209 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryBrowseStateBridge.kt` | 25 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryDerivedStateBinding.kt` | 78 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryPendingRecompute.kt` | 94 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryProgressRefreshCoordinator.kt` | 60 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryReadStatusController.kt` | 20 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryRefreshState.kt` | 30 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryRetainedPresentations.kt` | 175 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryShelvesInputResolver.kt` | 41 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryShelvesStateBinding.kt` | 16 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryStateAssembler.kt` | 206 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryStateRecomputeCoordinator.kt` | 406 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppLibraryTags.kt` | 114 | 33 — Tag sorting integration | FeatureLibrary | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppListDownloads.kt` | 43 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppListFinished.kt` | 111 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppListLibraryModes.kt` | 336 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppListsCatalogData.kt` | 103 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppListsModule.kt` | 380 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. See ownership findings. |
| `AppModule.kt` | 882 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. See ownership findings. |
| `AppNavigationController.kt` | 60 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppNavigationStateBridge.kt` | 34 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppNetworkChangeCoordinator.kt` | 61 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppNetworkConnectivityMonitor.kt` | 79 | 12 — Connectivity policy and monitor | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppPagedWindowBadgeResolver.kt` | 134 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppPendingProgressFlushCoordinator.kt` | 281 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppPendingRemoteSync.kt` | 226 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppPendingRemoteSyncKeys.kt` | 91 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppPreferencesModule.kt` | 74 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `AppProgressSummaries.kt` | 148 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppProgressSyncNoticeController.kt` | 83 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppProgressSyncStartupRetryCoordinator.kt` | 122 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppReaderCompletionOrder.kt` | 24 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppReaderCoordinator.kt` | 528 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppReaderListContextSaver.kt` | 46 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppReaderNextItemResolver.kt` | 39 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppRemoteArtifactAutoFlushPolicy.kt` | 189 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppRemoteDownloadController.kt` | 227 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppRemoteSourcesCoordinator.kt` | 210 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppSettingsController.kt` | 34 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppSettingsStateBridge.kt` | 13 | 25 — Navigation and preference coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppSmartListSave.kt` | 90 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `AppStartupInitializer.kt` | 44 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. See ownership findings. |
| `AppStateHydrator.kt` | 28 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppStumpCoordinator.kt` | 312 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `AppStumpRemoteSourceController.kt` | 63 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppToasts.kt` | 75 | 32 — Application state owner and integration tests | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppTranslationModule.kt` | 45 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `AppUiState.kt` | 332 | 23 — Application state contracts | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `AppUpdatesModule.kt` | 46 | 37 — Android-only exclusions | not ported | APK updater has no iOS meaning. |
| `AppViewModel.kt` | 1,150 | 32 — Application state owner and integration tests | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. See ownership findings. |
| `AppViewModelSupport.kt` | 100 | 23 — Application state contracts | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `ArchiveComicPageSource.kt` | 199 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `BookDescriptionRepository.kt` | 98 | 16 — Catalog storage and descriptions | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `BootstrapSupport.kt` | 41 | 37 — Android-only exclusions | not ported | Android legacy preferences-to-Room migration. |
| `ColdStartLibraryOrderStore.kt` | 54 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `ComicArchiveCodecs.kt` | 430 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ComicPageMemoryCaches.kt` | 94 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ComicPagePrefetchJobs.kt` | 76 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ComicPageSourceCacheController.kt` | 210 | 17 — Remote and downloaded comic engines | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ContentArchiveSignature.kt` | 37 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `DownloadedRemoteComicArchiveEntryCache.kt` | 25 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `DownloadedRemoteComicCacheInvalidationDispatcher.kt` | 36 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `DownloadedRemoteComicEntryCacheCoordinator.kt` | 51 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `DownloadedRemoteComicPageSource.kt` | 318 | 17 — Remote and downloaded comic engines | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `DownloadedRemoteCoverCacheBackfillSideEffect.kt` | 345 | 18 — Cover storage adapters and backfill | FeatureLibraryCovers | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `EncryptedCredentialStore.kt` | 83 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `EncryptedSourceSessionStore.kt` | 66 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `GrimmoryAuthHelpers.kt` | 47 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryBookDescriptionSource.kt` | 34 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryCacheHelpers.kt` | 75 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. See ownership findings. |
| `GrimmoryCatalogSyncService.kt` | 247 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryCatalogSyncUploads.kt` | 142 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryContentRepository.kt` | 65 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryCoverRepository.kt` | 47 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryCredentialStore.kt` | 138 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryJournalSessionClientAdapter.kt` | 44 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryMagicShelfClientAdapter.kt` | 131 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryProgressSyncService.kt` | 93 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryProgressSyncSupport.kt` | 140 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmoryShelfClientAdapter.kt` | 100 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmorySingleServerSupport.kt` | 9 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `GrimmorySyncSteps.kt` | 38 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. |
| `ImportedComicArchiveBootstrapper.kt` | 99 | 37 — Android-only exclusions | not ported | Migrates old Android imported-file records; no old iOS install. |
| `ImportedItemDeletionService.kt` | 31 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `JournalRecordingAdapters.kt` | 132 | 30 — Journal reader hooks | FeatureJournal | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `KavitaAuthHelpers.kt` | 131 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaBookDescriptionSource.kt` | 43 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaCatalogFetch.kt` | 273 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaCatalogSyncService.kt` | 607 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaCollectionClientAdapter.kt` | 85 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaContentRepository.kt` | 60 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaCoverRepository.kt` | 46 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaJournalSessionClientAdapter.kt` | 41 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaPageSource.kt` | 221 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaProgressSyncService.kt` | 94 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaProgressSyncSupport.kt` | 109 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaReadingListClientAdapter.kt` | 102 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaSeriesMetadataFetch.kt` | 43 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaSessionContracts.kt` | 20 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaSessionSaving.kt` | 75 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaSyncSteps.kt` | 48 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `KavitaWantToReadAdapter.kt` | 39 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `LibraryBookPageHost.kt` | 91 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `LibraryGridPagingCache.kt` | 51 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `LibraryItemActions.kt` | 68 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `LibraryPagingFeature.kt` | 49 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `LibraryRoute.kt` | 484 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `LibrarySearchPanelHost.kt` | 90 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `LibraryTopBar.kt` | 243 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `ListsRoute.kt` | 802 | 31 — Lists state and application integration | FeatureLists | Feature behavior belongs to its owning feature; G2 where app contracts remain. Mixed Compose/logic: app retains assembly. |
| `LocalComicPageLoader.kt` | 881 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `LocalComicPageSource.kt` | 44 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `LocalCoverCache.kt` | 151 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `LocalDocumentArchiveParsing.kt` | 213 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `LocalDocumentImportProbe.kt` | 210 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `LocalDocumentRepository.kt` | 166 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `LocalDocumentStore.kt` | 80 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `LocalDocumentSupport.kt` | 282 | 15 — Local import and storage | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `MainActivity.kt` | 51 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `ObserveAppCatalogSnapshotsUseCase.kt` | 89 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `PendingProgressPush.kt` | 70 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ProgressPushPlan.kt` | 61 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ReadableAccessResolver.kt` | 50 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `ReaderBookEndHold.kt` | 24 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ReaderDisplayPreferencesModule.kt` | 32 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `ReaderFinishedHost.kt` | 141 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `ReaderMemoryTrim.kt` | 73 | 14 — Local comic archive engine | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ReaderSessionEntityCodec.kt` | 71 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ReaderSessionHydrator.kt` | 9 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ReaderSessionProgressStoreAdapter.kt` | 115 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ReaderStateBootstrapper.kt` | 139 | 37 — Android-only exclusions | not ported | Migrates old Android reader preferences; no old iOS install. |
| `RemoteAccessSessionSupport.kt` | 91 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteAwareJournalReadingSessionRecorder.kt` | 32 | 30 — Journal reader hooks | FeatureJournal | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `RemoteCatalogRepositories.kt` | 585 | 16 — Catalog storage and descriptions | DataRepository | Repository/storage composition belongs to the data layer; G2. |
| `RemoteComicPageSource.kt` | 956 | 17 — Remote and downloaded comic engines | FeatureReaderComics | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `RemoteCoordinatorSupport.kt` | 306 | 23 — Application state contracts | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteCoverController.kt` | 435 | 26 — Cover preload coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteCoverDataSource.kt` | 33 | 18 — Cover storage adapters and backfill | FeatureLibraryCovers | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `RemoteCoverPreloader.kt` | 207 | 26 — Cover preload coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteCoverVariants.kt` | 13 | 18 — Cover storage adapters and backfill | FeatureLibraryCovers | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `RemoteDocumentDownloadRepository.kt` | 133 | 19 — Download persistence and scheduling bridge | FeatureDownloads | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `RemoteDocumentReadCache.kt` | 94 | 22 — Grimmory application adapters | DataGrimmory | Server-specific behavior; extract shared contracts under G1. See ownership findings. |
| `RemoteDownloadQueueWorkSupport.kt` | 100 | 19 — Download persistence and scheduling bridge | FeatureDownloads | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `RemoteItemLocalAvailability.kt` | 26 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteItemLocalStateCache.kt` | 224 | 24 — Coherent library state and paging | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteReaderContentPreparer.kt` | 68 | 29 — Reader and download application actions | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteServerAddressFailover.kt` | 215 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteSourceConnectionController.kt` | 306 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteSourceConnectivityPolicy.kt` | 183 | 12 — Connectivity policy and monitor | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `RemoteSourceConnectivityStartupCoordinator.kt` | 190 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. See ownership findings. |
| `RoomReaderSessionStore.kt` | 357 | 13 — Reader progress and session persistence | FeatureReaderCore | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `ServerBaseUrlValidation.kt` | 49 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `SharedPreferencesKavitaCredentialStore.kt` | 33 | 20 — Kavita application adapters | DataKavita | Server-specific behavior; extract shared contracts under G1. |
| `SharedPreferencesStumpCredentialStore.kt` | 29 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `SourceCoverRepository.kt` | 121 | 18 — Cover storage adapters and backfill | FeatureLibraryCovers | Feature behavior belongs to its owning feature; G2 where app contracts remain. |
| `SourceProgressSyncFailureReporting.kt` | 27 | 27 — Pending progress and journal uploads | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `SourceSessionContracts.kt` | 66 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `SourceStartRoute.kt` | 204 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `SourceSyncResults.kt` | 65 | 23 — Application state contracts | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `SourceSyncTimes.kt` | 62 | 28 — Source lifecycle and startup coordination | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. Mixed Compose/logic: app retains assembly. |
| `StumpAuthHelpers.kt` | 49 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpCatalogSyncService.kt` | 222 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpContentRepository.kt` | 59 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpCoverRepository.kt` | 58 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpPageSource.kt` | 68 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpProgressSyncDiagnostics.kt` | 100 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpProgressSyncService.kt` | 96 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpProgressSyncSupport.kt` | 125 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `StumpSessionContracts.kt` | 19 | 21 — Stump application adapters | DataStump | Server-specific behavior; extract shared contracts under G1. |
| `TokenRefresh.kt` | 89 | 11 — Shared sessions and request recovery | AppCore | Cross-feature orchestration/state; Mac-testable after platform adapters. |
| `UnifiedReaderApp.kt` | 15 | 34 — Dependency wiring and platform entry | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `UnifiedReaderRoute.kt` | 351 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `UnifiedReaderScaffold.kt` | 920 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `UnifiedReaderTopBars.kt` | 146 | 36 — Screen hosts and navigation frame | Yabai app | Entry point, dependency wiring or screen assembly; embedded policy flagged below. |
| `ui/theme/AndroidThemeMode.kt` | 17 | 37 — Android-only exclusions | not ported | AppCompat night-mode mechanism. |
| `ui/theme/AppLaunchSplashTheme.kt` | 71 | 37 — Android-only exclusions | not ported | Android per-theme launch-style mechanism; iOS uses static launch. |
| `ui/theme/UnifiedReaderDesignTokens.kt` | 151 | 35 — Theme and visual tokens | YabaiUI | Shared theme/tokens belong to the UI kit; generated tokens are authoritative. |
| `ui/theme/UnifiedReaderTheme.kt` | 653 | 35 — Theme and visual tokens | YabaiUI | Shared theme/tokens belong to the UI kit; generated tokens are authoritative. |

## Test inventory

“port” keeps the behavioral cases in Swift Testing; “rewrite” keeps behavior but replaces the harness/platform mechanism. Fakes and coroutine schedulers still need Swift equivalents. File-level allocation uses the first listed main file as accounting owner; other files tested are not charged twice. Shared support is counted once, although both Android test source sets compile it. Main-file mappings name the tested implementation, not every dependency/fake.

| Test file | wc -l | @Test cases | Main files tested | Destination / slice | Disposition |
|---|---:|---:|---|---|---|
| `test/java/com/example/unifiedreader/AppCatalogStateCoordinatorTest.kt` | 1,346 | 12 | `AppCatalogStateCoordinator.kt` | AppCore / 24 | **rewrite** — Android/Compose/Paging/Lifecycle types; replace harness and platform values, keep behavior assertions |
| `test/java/com/example/unifiedreader/AppComicReaderModeControllerTest.kt` | 72 | 1 | `AppComicReaderModeController.kt` | AppCore / 25 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppComicReadingDirectionControllerTest.kt` | 130 | 2 | `AppComicReadingDirectionController.kt` | AppCore / 25 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppCoverPreloadControllerTest.kt` | 78 | 2 | `AppCoverPreloadController.kt` | AppCore / 26 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppGrimmoryCoordinatorTest.kt` | 183 | 4 | `AppGrimmoryCoordinator.kt` | DataGrimmory / 22 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppInitialUiStateFactoryTest.kt` | 216 | 4 | `AppInitialUiStateFactory.kt` | AppCore / 32 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppKavitaCoordinatorTest.kt` | 263 | 8 | `AppKavitaCoordinator.kt` | DataKavita / 20 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppLibraryAutoRefreshCoordinatorTest.kt` | 108 | 6 | `AppLibraryAutoRefreshCoordinator.kt` | AppCore / 24 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppLibraryProgressRefreshCoordinatorTest.kt` | 64 | 1 | `AppLibraryProgressRefreshCoordinator.kt` | AppCore / 24 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppLibraryRefreshStateTest.kt` | 50 | 2 | `AppLibraryRefreshState.kt` | AppCore / 24 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppLibraryStateRecomputeCoordinatorTest.kt` | 936 | 19 | `AppLibraryStateRecomputeCoordinator.kt` | AppCore / 24 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppListLibraryModesTest.kt` | 80 | 4 | `AppListLibraryModes.kt`, `AppSmartListSave.kt` | FeatureLists / 31 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppListsCatalogDataTest.kt` | 81 | 2 | `AppListsCatalogData.kt` | FeatureLists / 31 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppNetworkChangeCoordinatorTest.kt` | 50 | 2 | `AppNetworkChangeCoordinator.kt`, `AppNetworkConnectivityMonitor.kt` | AppCore / 28 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppPagedWindowBadgeResolverTest.kt` | 214 | 3 | `AppPagedWindowBadgeResolver.kt` | AppCore / 24 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/AppPendingProgressFlushCoordinatorTest.kt` | 1,334 | 20 | `AppPendingProgressFlushCoordinator.kt` | AppCore / 27 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/AppPendingRemoteSyncTest.kt` | 153 | 4 | `AppPendingRemoteSync.kt` | AppCore / 27 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppProgressSummariesTest.kt` | 68 | 2 | `AppProgressSummaries.kt` | AppCore / 24 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppProgressSyncNoticeControllerTest.kt` | 99 | 4 | `AppProgressSyncNoticeController.kt` | AppCore / 27 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppProgressSyncStartupRetryCoordinatorTest.kt` | 205 | 2 | `AppProgressSyncStartupRetryCoordinator.kt` | AppCore / 27 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/AppReaderCompletionOrderTest.kt` | 55 | 4 | `AppReaderCompletionOrder.kt` | AppCore / 29 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppReaderNextItemResolverTest.kt` | 120 | 3 | `AppReaderNextItemResolver.kt` | AppCore / 29 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppRemoteArtifactAutoFlushPolicyTest.kt` | 135 | 4 | `AppRemoteArtifactAutoFlushPolicy.kt` | AppCore / 27 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppStartupLibraryStateTest.kt` | 270 | 4 | `AppViewModel.kt`, `AppInitialUiStateFactory.kt`, `AppLibraryStateAssembler.kt` | AppCore / 32 | **rewrite** — Android/Compose/Paging/Lifecycle types; replace harness and platform values, keep behavior assertions |
| `test/java/com/example/unifiedreader/AppStumpCoordinatorTest.kt` | 100 | 3 | `AppStumpCoordinator.kt` | DataStump / 21 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppToastsTest.kt` | 93 | 4 | `AppToasts.kt` | AppCore / 32 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/AppViewModelRemoteDownloadsTest.kt` | 727 | 17 | `AppViewModel.kt`, `AppRemoteDownloadController.kt` | AppCore / 32 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/AppViewModelTest.kt` | 3,698 | 93 | `AppViewModel.kt` | AppCore / 32 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/BookDescriptionRepositoryTest.kt` | 113 | 6 | `BookDescriptionRepository.kt` | DataRepository / 16 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/BootstrapperTest.kt` | 498 | 4 | `AppStartupInitializer.kt`, `BootstrapSupport.kt`, `ImportedComicArchiveBootstrapper.kt`, `ReaderStateBootstrapper.kt` | AppCore / 28 | **rewrite** — Robolectric; drop 3 Android legacy/bootstrap-order cases, retain download recovery/rescheduling case with native scheduler |
| `test/java/com/example/unifiedreader/ColdStartLibraryOrderStoreTest.kt` | 54 | 3 | `ColdStartLibraryOrderStore.kt` | AppCore / 24 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/ComicArchiveSupportTest.kt` | 306 | 12 | `ComicArchiveCodecs.kt`, `LocalDocumentSupport.kt`, `ContentArchiveSignature.kt` | FeatureReaderComics / 14 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/ComicPagePrefetchJobsTest.kt` | 72 | 3 | `ComicPagePrefetchJobs.kt` | FeatureReaderComics / 14 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/DownloadedRemoteComicEntryCacheCoordinatorTest.kt` | 58 | 2 | `DownloadedRemoteComicEntryCacheCoordinator.kt` | FeatureReaderComics / 14 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/DownloadedRemoteComicPageSourceTest.kt` | 488 | 11 | `DownloadedRemoteComicPageSource.kt` | FeatureReaderComics / 17 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/DownloadedRemoteCoverCacheBackfillSideEffectTest.kt` | 248 | 3 | `DownloadedRemoteCoverCacheBackfillSideEffect.kt` | FeatureLibraryCovers / 18 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/EncryptedSourceSessionStoreTest.kt` | 197 | 3 | `EncryptedSourceSessionStore.kt` | AppCore / 11 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/EpubHrefResolutionTest.kt` | 47 | 7 | `LocalDocumentArchiveParsing.kt` | DataRepository / 15 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/GrimmoryCatalogSyncServiceTest.kt` | 1,326 | 24 | `GrimmoryCatalogSyncService.kt` | DataGrimmory / 22 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/GrimmoryCredentialStoreTest.kt` | 103 | 2 | `GrimmoryCredentialStore.kt` | DataGrimmory / 22 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/GrimmoryEpubProgressUploadTest.kt` | 97 | 4 | `GrimmoryProgressSyncSupport.kt` | DataGrimmory / 22 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/GrimmoryProgressSyncServiceTest.kt` | 596 | 11 | `GrimmoryProgressSyncService.kt` | DataGrimmory / 22 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/ImportedComicArchiveRepositoryTest.kt` | 844 | 18 | `LocalDocumentRepository.kt`, `LocalDocumentImportProbe.kt`, `LocalDocumentStore.kt`, `LocalCoverCache.kt`, `LocalDocumentSupport.kt` | DataRepository / 15 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/JournalRecordingAdaptersTest.kt` | 262 | 6 | `JournalRecordingAdapters.kt` | FeatureJournal / 30 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/KavitaAuthHelpersTest.kt` | 257 | 4 | `KavitaAuthHelpers.kt` | DataKavita / 20 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/KavitaCatalogSyncServiceTest.kt` | 1,871 | 32 | `KavitaCatalogSyncService.kt` | DataKavita / 20 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/KavitaCoverRepositoryTest.kt` | 292 | 3 | `KavitaCoverRepository.kt` | DataKavita / 20 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/KavitaCredentialStoreTest.kt` | 64 | 2 | `SharedPreferencesKavitaCredentialStore.kt`, `KavitaSessionContracts.kt` | DataKavita / 20 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/KavitaEpubProgressTest.kt` | 158 | 8 | `KavitaProgressSyncSupport.kt` | DataKavita / 20 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/KavitaPageSourceTest.kt` | 862 | 27 | `KavitaPageSource.kt` | DataKavita / 20 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/KavitaProgressSyncSupportTest.kt` | 804 | 13 | `KavitaProgressSyncSupport.kt` | DataKavita / 20 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/KavitaSyncStepsTest.kt` | 54 | 3 | `KavitaSyncSteps.kt`, `AppViewModelSupport.kt` | DataKavita / 20 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/LibraryGridPagingCacheTest.kt` | 95 | 2 | `LibraryGridPagingCache.kt` | AppCore / 24 | **rewrite** — Android/Compose/Paging/Lifecycle types; replace harness and platform values, keep behavior assertions |
| `test/java/com/example/unifiedreader/LibraryItemActionsTest.kt` | 67 | 1 | `RemoteDownloadQueueWorkSupport.kt` | FeatureDownloads / 19 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/LibraryPagingFeatureTest.kt` | 39 | 3 | `LibraryPagingFeature.kt` | AppCore / 24 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/LibraryRouteHeaderTest.kt` | 35 | 2 | `LibraryRoute.kt` | Yabai app / 36 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/LibraryScreenTransitionTest.kt` | 55 | 5 | `LibraryRoute.kt` | Yabai app / 36 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/LocalComicPageLoaderTest.kt` | 416 | 8 | `LocalComicPageLoader.kt` | FeatureReaderComics / 14 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/LocalDocumentComicWriterTest.kt` | 64 | 4 | `LocalDocumentArchiveParsing.kt`, `LocalDocumentSupport.kt` | DataRepository / 15 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/ObserveAppCatalogSnapshotsUseCaseTest.kt` | 273 | 5 | `ObserveAppCatalogSnapshotsUseCase.kt` | AppCore / 24 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RarComicArchiveCodecSolidTest.kt` | 62 | 2 | `ComicArchiveCodecs.kt` | FeatureReaderComics / 14 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/ReadableAccessResolverTest.kt` | 209 | 9 | `ReadableAccessResolver.kt` | AppCore / 29 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/ReaderSessionEntityCodecTest.kt` | 92 | 3 | `ReaderSessionEntityCodec.kt` | FeatureReaderCore / 13 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteAccessSessionSupportTest.kt` | 160 | 2 | `RemoteAccessSessionSupport.kt` | AppCore / 11 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RemoteAwareJournalReadingSessionRecorderTest.kt` | 115 | 3 | `RemoteAwareJournalReadingSessionRecorder.kt` | FeatureJournal / 30 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteCatalogRepositoriesTest.kt` | 835 | 10 | `RemoteCatalogRepositories.kt` | DataRepository / 16 | **rewrite** — Android/Compose/Paging/Lifecycle types; replace harness and platform values, keep behavior assertions |
| `test/java/com/example/unifiedreader/RemoteCoordinatorSupportTest.kt` | 599 | 16 | `RemoteCoordinatorSupport.kt` | AppCore / 23 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RemoteCoverCacheFileNameTest.kt` | 88 | 4 | `SourceCoverRepository.kt`, `GrimmoryCacheHelpers.kt` | FeatureLibraryCovers / 18 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RemoteCoverControllerTest.kt` | 832 | 16 | `RemoteCoverController.kt` | AppCore / 26 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteCoverPreloaderTest.kt` | 219 | 4 | `RemoteCoverPreloader.kt` | AppCore / 26 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteDocumentDownloadRepositoryTest.kt` | 130 | 2 | `RemoteDocumentDownloadRepository.kt` | FeatureDownloads / 19 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteDocumentReadCacheTest.kt` | 248 | 5 | `RemoteDocumentReadCache.kt` | DataGrimmory / 22 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteItemScopeIdsTest.kt` | 35 | 2 | `AppUiState.kt` | AppCore / 23 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RemoteReaderContentPreparerTest.kt` | 127 | 3 | `RemoteReaderContentPreparer.kt` | AppCore / 29 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/RemoteServerAddressFailoverTest.kt` | 200 | 7 | `RemoteServerAddressFailover.kt` | AppCore / 11 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RemoteSourceConnectivityPolicyTest.kt` | 58 | 2 | `RemoteSourceConnectivityPolicy.kt` | AppCore / 12 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RemoteSourceConnectivityStartupCoordinatorTest.kt` | 434 | 11 | `RemoteSourceConnectivityStartupCoordinator.kt` | AppCore / 28 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/RoomReaderSessionStoreTest.kt` | 639 | 14 | `RoomReaderSessionStore.kt` | FeatureReaderCore / 13 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/SolidRarExtractionTest.kt` | 83 | 3 | `ComicArchiveCodecs.kt` | FeatureReaderComics / 14 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/StumpAuthHelpersTest.kt` | 151 | 1 | `StumpAuthHelpers.kt` | DataStump / 21 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/StumpCatalogSyncServiceTest.kt` | 399 | 5 | `StumpCatalogSyncService.kt` | DataStump / 21 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/StumpCoverRepositoryTest.kt` | 149 | 2 | `StumpCoverRepository.kt` | DataStump / 21 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/StumpCredentialStoreTest.kt` | 103 | 2 | `SharedPreferencesStumpCredentialStore.kt`, `StumpSessionContracts.kt` | DataStump / 21 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/StumpPageSourceTest.kt` | 462 | 12 | `StumpPageSource.kt` | DataStump / 21 | **rewrite** — Robolectric setup; replace Android resources/URI/storage/graphics with native adapters, keep behavior cases |
| `test/java/com/example/unifiedreader/StumpProgressSyncSupportTest.kt` | 498 | 6 | `StumpProgressSyncSupport.kt` | DataStump / 21 | **port** — Swift Testing; retain behavioral assertions and async/fake dependencies |
| `test/java/com/example/unifiedreader/ui/theme/AppLaunchSplashResourceTest.kt` | 67 | 3 | `ui/theme/AppLaunchSplashTheme.kt` | not ported / 37 | **drop** — Android splash XML/style/drawable mechanism; native static launch checks belong to UI work |
| `test/java/com/example/unifiedreader/ui/theme/AppLaunchSplashThemeTest.kt` | 113 | 4 | `ui/theme/AppLaunchSplashTheme.kt`, `ui/theme/UnifiedReaderTheme.kt` | not ported / 37 | **drop** — Android splash XML/style/drawable mechanism; native static launch checks belong to UI work |
| `test/java/com/example/unifiedreader/ui/theme/ThemeCharacterTest.kt` | 118 | 5 | `ui/theme/UnifiedReaderTheme.kt` | YabaiUI / 35 | **rewrite** — Android/Compose/Paging/Lifecycle types; replace harness and platform values, keep behavior assertions |
| `sharedTest/java/com/example/unifiedreader/AppViewModelTestSupport.kt` | 1,746 | 0 | `AppViewModel.kt` | AppCore / 32 | **rewrite** — Shared fixture support, zero @Test cases; replace ViewModelStore/Lifecycle and Uri, reuse fakes in logic and UI suites |
| `androidTest/java/com/example/unifiedreader/LaunchSplashDrawableTest.kt` | 43 | 1 | `ui/theme/AppLaunchSplashTheme.kt` | not ported / 37 | **drop** — Android splash XML/style/drawable mechanism; native static launch checks belong to UI work |
| `androidTest/java/com/example/unifiedreader/LibraryTopBarSearchTest.kt` | 104 | 2 | `LibraryTopBar.kt`, `LibrarySearchPanelHost.kt` | Yabai app / 36 | **rewrite** — Compose instrumentation/Android framework; native UI test or device integration form, not Mac-only Swift Testing |
| `androidTest/java/com/example/unifiedreader/UnifiedReaderAppFlowTest.kt` | 448 | 5 | `UnifiedReaderRoute.kt`, `UnifiedReaderScaffold.kt`, `AppViewModel.kt` | Yabai app / 36 | **rewrite** — Compose instrumentation/Android framework; native UI test or device integration form, not Mac-only Swift Testing |

`LibraryItemActionsTest` actually exercises `RemoteDownloadWorkerRunner` in `feature:downloads`, rather than the similarly named app use-case file; its app bridge allocation is only for accounting. `AppViewModelTest` also exercises route storage, reader orchestration, memory trimming and source controllers. Its 3,698 lines stay together in the final AppCore integration slice; earlier slices must reuse its relevant cases, not omit them because the file is scheduled later. The same applies to shared fakes: prepare only the needed fake contracts early, then port the shared support file as a whole in the integration slice.

## Areas and proposed session slices

Each heading defines an exact file set: every main-table row with that slice number, and every test-table row with that number. This is an exact selector, not a prefix glob that could include unrelated files. Main lines include wiring portions of mixed files; test totals include assigned shared support and instrumented tests. Exclusions have an accounting row, not a coding session.

### 11. Shared sessions and request recovery — AppCore

**Main:** 659 lines / 7 files. **Tests:** 557 lines / 3 files.

Defines stored sessions, encrypted persistence, synchronized token renewal and primary/backup address retries. Preserve account identity checks, cancellation and protection against concurrent refreshes.

**Exact main set:** `EncryptedCredentialStore.kt`, `EncryptedSourceSessionStore.kt`, `RemoteAccessSessionSupport.kt`, `RemoteServerAddressFailover.kt`, `ServerBaseUrlValidation.kt`, `SourceSessionContracts.kt`, `TokenRefresh.kt`.

**Calls/imports:** `core:model`, `core:network`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; Android Keystore/cipher → Keychain (plan).

**Needs:** 2; ownership gate G1.

**Verification:** URL normalization, address rewriting and session identity: fixtures; encryption, concurrent refresh and persistence: hand-ported tests.

### 12. Connectivity policy and monitor — AppCore

**Main:** 262 lines / 2 files. **Tests:** 58 lines / 1 files.

Tracks default-network identity and per-source reachability, and gates operations separately. Network availability is not proof that a configured server is reachable.

**Exact main set:** `AppNetworkConnectivityMonitor.kt`, `RemoteSourceConnectivityPolicy.kt`.

**Calls/imports:** `core:model`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** ConnectivityManager → native network monitor; NWPathMonitor is a proposed counterpart, absent from plan table; Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 2; G1.

**Verification:** Gate truth tables and network-transition predicates: fixtures; monitor delivery: hand-ported tests.

### 13. Reader progress and session persistence — FeatureReaderCore

**Main:** 707 lines / 7 files. **Tests:** 731 lines / 2 files.

Stores reader sessions and progress, serializes queued writes, and prevents old uploads from overwriting newer local edits. Includes shared upload outcomes and book-end holds; persistence and comic-specific preference conversion need the ownership review in G2.

**Exact main set:** `PendingProgressPush.kt`, `ProgressPushPlan.kt`, `ReaderBookEndHold.kt`, `ReaderSessionEntityCodec.kt`, `ReaderSessionHydrator.kt`, `ReaderSessionProgressStoreAdapter.kt`, `RoomReaderSessionStore.kt`.

**Calls/imports:** `core:database`, `core:model`, `feature:reader-comics`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan).

**Needs:** 4; FeatureReaderCore, FeatureReaderComics, FeatureReaderPreferences foundations; G2.

**Verification:** Entity codecs, conflict decisions and hold predicates: fixtures; write ordering, cancellation and compare-and-replace: hand-ported tests.

### 14. Local comic archive engine — FeatureReaderComics

**Main:** 1,946 lines / 11 files. **Tests:** 997 lines / 6 files.

Reads ZIP/RAR entries, loads and downsamples pages, manages bounded caches and prioritizes visible work over prefetch. Retains the solid-RAR extraction behavior and generation checks that stop stale work repopulating a cleared cache.

**Exact main set:** `ArchiveComicPageSource.kt`, `ComicArchiveCodecs.kt`, `ComicPageMemoryCaches.kt`, `ComicPagePrefetchJobs.kt`, `ContentArchiveSignature.kt`, `DownloadedRemoteComicArchiveEntryCache.kt`, `DownloadedRemoteComicCacheInvalidationDispatcher.kt`, `DownloadedRemoteComicEntryCacheCoordinator.kt`, `LocalComicPageLoader.kt`, `LocalComicPageSource.kt`, `ReaderMemoryTrim.kt`.

**Calls/imports:** `core:model`, `feature:reader-comics`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Bitmap decoding/cache → ImageIO plus bounded native caches (ImageIO in plan); ContentResolver/Uri → copied Files-picker input and file URLs (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** FeatureReaderCore, FeatureReaderComics foundations; G2.

**Verification:** Entry ordering and retention decisions: fixtures; decoding, archive IO, cache races and prefetch: hand-ported tests.

### 15. Local import and storage — DataRepository

**Main:** 1,201 lines / 8 files. **Tests:** 955 lines / 3 files.

Probes and imports comics, EPUB and PDF, derives metadata and covers, persists imported records and deletes local items. Android URI access is replaced by the agreed copied-file import behavior; archive and cover ownership remain G2 questions.

**Exact main set:** `ImportedItemDeletionService.kt`, `LibraryItemActions.kt`, `LocalCoverCache.kt`, `LocalDocumentArchiveParsing.kt`, `LocalDocumentImportProbe.kt`, `LocalDocumentRepository.kt`, `LocalDocumentStore.kt`, `LocalDocumentSupport.kt`.

**Calls/imports:** `core:database`, `core:model`, `feature:downloads`, `feature:reader-comics`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Bitmap decoding/cache → ImageIO plus bounded native caches (ImageIO in plan); ContentResolver/Uri → copied Files-picker input and file URLs (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 4, 7, 14; FeatureReaderCore, FeatureReaderComics foundations; G2; direct imported APIs: FeatureDownloads foundations.

**Verification:** Metadata parsing, EPUB href resolution and record mapping: fixtures; file access, persistence and import lifecycle: hand-ported tests.

### 16. Catalog storage and descriptions — DataRepository

**Main:** 683 lines / 2 files. **Tests:** 948 lines / 2 files.

Combines catalog repositories, exposes bounded item/member queries and SQL-backed paging, and seeds cold-start views. Loads missing book descriptions on demand with remembered empty results and failure fallback.

**Exact main set:** `BookDescriptionRepository.kt`, `RemoteCatalogRepositories.kt`.

**Calls/imports:** `core:database`, `core:model`, `data:repository`, `feature:library`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 4, 7; FeatureLibrary contracts; G2.

**Verification:** Catalog merge/projection inputs: fixtures where plain data; DAO, paging and description-cache interaction: hand-ported tests.

### 17. Remote and downloaded comic engines — FeatureReaderComics

**Main:** 1,484 lines / 3 files. **Tests:** 488 lines / 1 files.

Combines local, downloaded and streamed page sources and resolves downloaded archive contents. Manages remote byte/preview caches, preemption, invalidation and reader-work priorities.

**Exact main set:** `ComicPageSourceCacheController.kt`, `DownloadedRemoteComicPageSource.kt`, `RemoteComicPageSource.kt`.

**Calls/imports:** `core:common`, `core:model`, `feature:downloads`, `feature:reader-comics`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Bitmap decoding/cache → ImageIO plus bounded native caches (ImageIO in plan); ContentResolver/Uri → copied Files-picker input and file URLs (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 11, 12, 14, 15; FeatureDownloads, FeatureReaderCore, FeatureReaderComics foundations; G1, G2.

**Verification:** Page/cache-key selection: fixtures where plain data; network, image and cancellation behavior: hand-ported tests.

### 18. Cover storage adapters and backfill — FeatureLibraryCovers

**Main:** 512 lines / 4 files. **Tests:** 336 lines / 2 files.

Defines remote-cover contracts and shared server-cover cache operations, and backfills covers from downloaded documents. PDF rendering and archive extraction are platform adapters; server credential references need G1/G2 resolution.

**Exact main set:** `DownloadedRemoteCoverCacheBackfillSideEffect.kt`, `RemoteCoverDataSource.kt`, `RemoteCoverVariants.kt`, `SourceCoverRepository.kt`.

**Calls/imports:** `core:common`, `core:model`, `feature:downloads`, `feature:library`, `feature:library-covers`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Bitmap decoding/cache → ImageIO plus bounded native caches (ImageIO in plan); PdfRenderer → PDFKit (plan); ContentResolver/Uri → copied Files-picker input and file URLs (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 11, 14, 15; FeatureLibrary, FeatureLibraryCovers, FeatureDownloads, FeatureReaderCore foundations; G1, G2.

**Verification:** Variant and cache-name mapping: fixtures; downloads, image rendering and deferred backfill: hand-ported tests.

### 19. Download persistence and scheduling bridge — FeatureDownloads

**Main:** 233 lines / 2 files. **Tests:** 197 lines / 2 files.

Stores remote documents atomically and invalidates their cached archive indexes on replacement or deletion. Bridges queue execution to WorkManager and triggers progress sync after completion; preserve the workflow while replacing its scheduler.

**Exact main set:** `RemoteDocumentDownloadRepository.kt`, `RemoteDownloadQueueWorkSupport.kt`.

**Calls/imports:** `core:model`, `feature:downloads`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** ContentResolver/Uri → copied Files-picker input and file URLs (plan); WorkManager → background URLSession (plan).

**Needs:** 11, 14; FeatureDownloads foundations; G1.

**Verification:** File-name rules: fixtures; atomic writes, queue scheduling and completion effects: hand-ported tests.

### 20. Kavita application adapters — DataKavita

**Main:** 2,385 lines / 19 files. **Tests:** 4,625 lines / 9 files.

Connects with saved or renewed credentials, performs full/fast catalog sync, pulls and uploads progress and journal data, and adapts lists, collections, covers and pages. Preserves incremental metadata fingerprints, serial fetch behavior and immediate saving of renewed credentials.

**Exact main set:** `AppKavitaCoordinator.kt`, `KavitaAuthHelpers.kt`, `KavitaBookDescriptionSource.kt`, `KavitaCatalogFetch.kt`, `KavitaCatalogSyncService.kt`, `KavitaCollectionClientAdapter.kt`, `KavitaContentRepository.kt`, `KavitaCoverRepository.kt`, `KavitaJournalSessionClientAdapter.kt`, `KavitaPageSource.kt`, `KavitaProgressSyncService.kt`, `KavitaProgressSyncSupport.kt`, `KavitaReadingListClientAdapter.kt`, `KavitaSeriesMetadataFetch.kt`, `KavitaSessionContracts.kt`, `KavitaSessionSaving.kt`, `KavitaSyncSteps.kt`, `KavitaWantToReadAdapter.kt`, `SharedPreferencesKavitaCredentialStore.kt`.

**Calls/imports:** `core:database`, `core:model`, `core:ui-components`, `data:kavita`, `feature:journal`, `feature:library-covers`, `feature:lists`, `feature:reader-comics`, `feature:reader-core`, `feature:reader-epub`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; Android Keystore/cipher → Keychain (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 3, 4, 7, 11, 12, 13, 16, 17, 18, 19; FeatureLists, FeatureJournal, FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderComics, FeatureReaderCore, FeatureReaderEPUB foundations.

**Verification:** Fast delta plans, sync fractions, cache naming and progress conversion: fixtures; API sequencing/auth/races: hand-ported tests.

### 21. Stump application adapters — DataStump

**Main:** 1,137 lines / 11 files. **Tests:** 1,862 lines / 7 files.

Connects and syncs per-library series while preserving cached entries after partial failures. Adapts content, page and cover access and handles progress conflicts with diagnostic events.

**Exact main set:** `AppStumpCoordinator.kt`, `StumpAuthHelpers.kt`, `StumpCatalogSyncService.kt`, `StumpContentRepository.kt`, `StumpCoverRepository.kt`, `StumpPageSource.kt`, `StumpProgressSyncDiagnostics.kt`, `StumpProgressSyncService.kt`, `StumpProgressSyncSupport.kt`, `StumpSessionContracts.kt`, `SharedPreferencesStumpCredentialStore.kt`.

**Calls/imports:** `core:model`, `data:stump`, `feature:library-covers`, `feature:reader-comics`, `feature:reader-core`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; Android Keystore/cipher → Keychain (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 6, 4, 7, 11, 12, 13, 16, 17, 18, 19; FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderComics, FeatureReaderCore foundations.

**Verification:** Progress-operation selection and diagnostic data: fixtures; partial sync, authentication and page loading: hand-ported tests.

### 22. Grimmory application adapters — DataGrimmory

**Main:** 1,723 lines / 17 files. **Tests:** 2,553 lines / 6 files.

Syncs the catalog and subsequent uploads/history without refetching a saved catalog when an upload fails. Adapts saved sessions, EPUB progress, shelves, magic shelves, descriptions, covers and transient reader document caching.

**Exact main set:** `AppGrimmoryCoordinator.kt`, `GrimmoryAuthHelpers.kt`, `GrimmoryBookDescriptionSource.kt`, `GrimmoryCacheHelpers.kt`, `GrimmoryCatalogSyncService.kt`, `GrimmoryCatalogSyncUploads.kt`, `GrimmoryContentRepository.kt`, `GrimmoryCoverRepository.kt`, `GrimmoryCredentialStore.kt`, `GrimmoryJournalSessionClientAdapter.kt`, `GrimmoryMagicShelfClientAdapter.kt`, `GrimmoryProgressSyncService.kt`, `GrimmoryProgressSyncSupport.kt`, `GrimmoryShelfClientAdapter.kt`, `GrimmorySingleServerSupport.kt`, `GrimmorySyncSteps.kt`, `RemoteDocumentReadCache.kt`.

**Calls/imports:** `core:model`, `core:ui-components`, `data:grimmory`, `feature:journal`, `feature:library-covers`, `feature:lists`, `feature:reader-core`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; Android Keystore/cipher → Keychain (plan); ContentResolver/Uri → copied Files-picker input and file URLs (plan); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 5, 4, 7, 11, 12, 13, 16, 18, 19; FeatureLists, FeatureJournal, FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderCore foundations.

**Verification:** Progress conversion, cache names and sync-step math: fixtures; sync/history/upload sequencing and shelf API behavior: hand-ported tests.

### 23. Application state contracts — AppCore

**Main:** 803 lines / 4 files. **Tests:** 634 lines / 2 files.

Defines application/catalog snapshots and typed sync preparation/results. Converts saved sessions into connection state and validates shared connect/refresh input; server conversions are mixed into shared helpers.

**Exact main set:** `AppUiState.kt`, `AppViewModelSupport.kt`, `RemoteCoordinatorSupport.kt`, `SourceSyncResults.kt`.

**Calls/imports:** `core:model`, `data:grimmory`, `data:kavita`, `data:stump`, `feature:journal`, `feature:library`, `feature:library-shelves`, `feature:reader-core`, `feature:reader-preferences`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Coroutines/Flow → async tasks/AsyncSequence; no special Android mechanism in this area..

**Needs:** 20, 21, 22; FeatureLibrary, FeatureLibraryShelves, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings, FeatureJournal foundations; G1.

**Verification:** State scope IDs, connect preparation and state conversion: fixtures plus existing tests.

### 24. Coherent library state and paging — AppCore

**Main:** 2,657 lines / 23 files. **Tests:** 3,247 lines / 11 files.

Assembles library snapshots and commits grid, shelves and badges coherently while retaining the last completed presentation per view. Restores cold-start order, uses bounded SQL badge inputs and cancels stale recomputes; library-owned computations must remain in their feature.

**Exact main set:** `AppCatalogStateCoordinator.kt`, `AppColdStartLibraryViewCoordinator.kt`, `AppLibraryActionsCoordinator.kt`, `AppLibraryAutoRefreshCoordinator.kt`, `AppLibraryBrowseController.kt`, `AppLibraryBrowseStateBridge.kt`, `AppLibraryDerivedStateBinding.kt`, `AppLibraryPendingRecompute.kt`, `AppLibraryProgressRefreshCoordinator.kt`, `AppLibraryReadStatusController.kt`, `AppLibraryRefreshState.kt`, `AppLibraryRetainedPresentations.kt`, `AppLibraryShelvesInputResolver.kt`, `AppLibraryShelvesStateBinding.kt`, `AppLibraryStateAssembler.kt`, `AppLibraryStateRecomputeCoordinator.kt`, `AppPagedWindowBadgeResolver.kt`, `AppProgressSummaries.kt`, `ColdStartLibraryOrderStore.kt`, `LibraryGridPagingCache.kt`, `LibraryPagingFeature.kt`, `ObserveAppCatalogSnapshotsUseCase.kt`, `RemoteItemLocalStateCache.kt`.

**Calls/imports:** `core:common`, `core:model`, `data:repository`, `feature:downloads`, `feature:library`, `feature:library-shelves`, `feature:reader-core`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; ContentResolver/Uri → copied Files-picker input and file URLs (plan); Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 13, 15, 16, 23; FeatureLibrary, FeatureLibraryShelves, FeatureDownloads, FeatureSettings foundations; G2; direct imported APIs: FeatureReaderCore foundations.

**Verification:** Progress summaries, paging eligibility and state bridges: fixtures; coherent commits, stale results and paging cancellation: hand-ported tests.

### 25. Navigation and preference coordination — AppCore

**Main:** 754 lines / 8 files. **Tests:** 202 lines / 2 files.

Restores active routes including fallback reader items and adapts source-order and settings state. Reconciles comic mode/direction overrides when catalog or preferences change; the underlying policy belongs to reader preferences.

**Exact main set:** `AppActiveRouteStateBridge.kt`, `AppActiveRouteStore.kt`, `AppComicReaderModeController.kt`, `AppComicReadingDirectionController.kt`, `AppNavigationController.kt`, `AppNavigationStateBridge.kt`, `AppSettingsController.kt`, `AppSettingsStateBridge.kt`.

**Calls/imports:** `core:model`, `data:repository`, `feature:navigation`, `feature:reader-comics`, `feature:reader-core`, `feature:reader-preferences`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 13, 23; FeatureNavigation, FeatureReaderPreferences, FeatureReaderComics, FeatureSettings foundations; direct imported APIs: FeatureReaderCore foundations.

**Verification:** Route snapshots and bridges: fixtures; persisted restoration and preference observation: hand-ported tests.

### 26. Cover preload coordination — AppCore

**Main:** 1,006 lines / 3 files. **Tests:** 1,129 lines / 3 files.

Coordinates visible-cover work, source cache resets and bulk preload/retry/cancel jobs. Retains grouped issue failures and postpones cover publication while the viewport is scrolling.

**Exact main set:** `AppCoverPreloadController.kt`, `RemoteCoverController.kt`, `RemoteCoverPreloader.kt`.

**Calls/imports:** `core:common`, `core:model`, `feature:library`, `feature:library-covers`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 12, 18, 20, 21, 22, 23; FeatureLibrary, FeatureLibraryCovers, FeatureSettings foundations.

**Verification:** Failure/pending grouping: fixtures; preload, scroll deferral and cancellation: hand-ported tests.

### 27. Pending progress and journal uploads — AppCore

**Main:** 1,019 lines / 7 files. **Tests:** 1,926 lines / 5 files.

Observes pending progress and journal artifacts, throttles duplicate attempts and retries after hydration or connectivity changes. Keeps an open book end local until exit and reports online failures separately from offline queuing.

**Exact main set:** `AppPendingProgressFlushCoordinator.kt`, `AppPendingRemoteSync.kt`, `AppPendingRemoteSyncKeys.kt`, `AppProgressSyncNoticeController.kt`, `AppProgressSyncStartupRetryCoordinator.kt`, `AppRemoteArtifactAutoFlushPolicy.kt`, `SourceProgressSyncFailureReporting.kt`.

**Calls/imports:** `core:model`, `data:repository`, `feature:journal`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 7, 12, 13, 16, 23, 24; FeatureJournal, FeatureDownloads foundations; G2; direct imported APIs: FeatureReaderCore foundations.

**Verification:** Pending summaries, fingerprints, key selection and backoff with injected time: fixtures; observation and flush races: hand-ported tests.

### 28. Source lifecycle and startup coordination — AppCore

**Main:** 1,101 lines / 10 files. **Tests:** 982 lines / 3 files.

Sequences source controllers, startup hydration, health probes and network-change retries. Persists successful sync times and restores primary-address preference on a new network; source health-check implementations are mixed into the shared coordinator.

**Exact main set:** `AppGrimmoryRemoteSourceController.kt`, `AppKavitaRemoteSourceController.kt`, `AppNetworkChangeCoordinator.kt`, `AppRemoteSourcesCoordinator.kt`, `AppStartupInitializer.kt`, `AppStateHydrator.kt`, `AppStumpRemoteSourceController.kt`, `RemoteSourceConnectionController.kt`, `RemoteSourceConnectivityStartupCoordinator.kt`, `SourceSyncTimes.kt`.

**Calls/imports:** `core:common`, `core:database`, `core:model`, `data:kavita`, `data:stump`, `feature:downloads`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table); Compose → SwiftUI assembly; move effect-owned logic to testable owners.

**Needs:** 11, 12, 15, 16, 20, 21, 22, 23, 24, 26, 27; FeatureDownloads, FeatureSettings foundations; G1.

**Verification:** Sync-time and transition data: fixtures; startup, probes and controller sequencing: hand-ported tests. Legacy bootstrap calls are omitted.

### 29. Reader and download application actions — AppCore

**Main:** 962 lines / 7 files. **Tests:** 511 lines / 4 files.

Chooses reader access and next-item order, prepares remote content and sequences reader open/close/completion. Coordinates download actions with source readiness and library refresh; reader policy embedded in orchestration is a G2 review item.

**Exact main set:** `AppReaderCompletionOrder.kt`, `AppReaderCoordinator.kt`, `AppReaderNextItemResolver.kt`, `AppRemoteDownloadController.kt`, `ReadableAccessResolver.kt`, `RemoteItemLocalAvailability.kt`, `RemoteReaderContentPreparer.kt`.

**Calls/imports:** `core:model`, `core:ui-components`, `feature:downloads`, `feature:library`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 13, 15, 16, 17, 19, 22, 23, 24, 25, 27, 28; FeatureLibrary, FeatureDownloads, FeatureReaderCore, YabaiUI foundations.

**Verification:** Access decisions and list completion candidates: fixtures; reader opening, close/flush and download actions: hand-ported tests.

### 30. Journal reader hooks — FeatureJournal

**Main:** 164 lines / 2 files. **Tests:** 377 lines / 2 files.

Decorates reader stores to record real page changes and reader visits, including undoing a finish when reading resumes on the same visit. Marks remotely uploadable reading sessions dirty according to source capability.

**Exact main set:** `JournalRecordingAdapters.kt`, `RemoteAwareJournalReadingSessionRecorder.kt`.

**Calls/imports:** `core:model`, `feature:journal`, `feature:reader-comics`, `feature:reader-core`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 13; FeatureJournal, FeatureReaderCore, FeatureReaderComics foundations; G2.

**Verification:** Page-number and sync-state mappings: fixtures; recording/delegation: hand-ported tests.

### 31. Lists state and application integration — FeatureLists

**Main:** 2,138 lines / 12 files. **Tests:** 161 lines / 2 files.

Computes cached catalog-wide list data, mirrors server list mutations, imports CBL reading orders and keeps upcoming books downloaded. Includes list routes, dialogs and reader-list context restoration: count the whole mixed files here, but retain only screen assembly in the app.

**Exact main set:** `AddToListHost.kt`, `AppBookPageLists.kt`, `AppCblImport.kt`, `AppHomeReadingOrder.kt`, `AppListDownloads.kt`, `AppListFinished.kt`, `AppListLibraryModes.kt`, `AppListsCatalogData.kt`, `AppListsModule.kt`, `AppReaderListContextSaver.kt`, `AppSmartListSave.kt`, `ListsRoute.kt`.

**Calls/imports:** `core:database`, `core:model`, `core:ui-components`, `core:ui-theme`, `feature:journal`, `feature:library`, `feature:lists`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** ContentResolver/Uri → copied Files-picker input and file URLs (plan); Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table); Compose → SwiftUI assembly; move effect-owned logic to testable owners.

**Needs:** 20, 22, 23, 24, 25, 29, 30; 10; FeatureLists, FeatureLibrary, FeatureLibraryCovers, FeatureJournal foundations; G2.

**Verification:** Series expansion, filter-to-list rules and catalog inputs: fixtures; ViewModel jobs/storage: hand-ported; Compose routes: UI rewrite.

### 32. Application state owner and integration tests — AppCore

**Main:** 1,271 lines / 3 files. **Tests:** 6,750 lines / 6 files.

Owns the observable application state and delegates top-level actions and lifecycle events. Extract the remaining policy from the large ViewModel rather than reproducing an iOS god object; toast action behavior is included.

**Exact main set:** `AppInitialUiStateFactory.kt`, `AppToasts.kt`, `AppViewModel.kt`.

**Calls/imports:** `core:model`, `core:ui-components`, `data:repository`, `feature:downloads`, `feature:journal`, `feature:library`, `feature:navigation`, `feature:reader-comics`, `feature:reader-core`, `feature:reader-preferences`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** ContentResolver/Uri → copied Files-picker input and file URLs (plan); Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 23, 24, 25, 26, 27, 28, 29, 30, 31; 10; G2; direct imported APIs: FeatureDownloads, FeatureLibrary, FeatureNavigation, FeatureReaderComics, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings foundations.

**Verification:** Initial-state and toast models: fixtures; lifecycle, event ordering and end-to-end state integration: hand-ported tests.

### 33. Tag sorting integration — FeatureLibrary

**Main:** 114 lines / 1 files. **Tests:** 0 lines / 0 files.

Persists tag-placement changes through the feature store and provides settings/tag UI state. The file mixes a Hilt provider, ViewModel work and composable assembly; the feature owns sorting behavior.

**Exact main set:** `AppLibraryTags.kt`.

**Calls/imports:** `core:database`, `core:model`, `feature:library`, `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table); Compose → SwiftUI assembly; move effect-owned logic to testable owners.

**Needs:** 4, 10, 23, 32; FeatureLibrary, FeatureSettings foundations; G2.

**Verification:** Hand-ported state/store tests; UI rewrite. No dedicated app test file.

### 34. Dependency wiring and platform entry — Yabai app

**Main:** 1,126 lines / 7 files. **Tests:** 0 lines / 0 files.

Constructs application dependencies, installs reader factories and attaches platform entry points. Android Application/Activity/Hilt setup is replaced by SwiftUI app assembly; reader access policy in provider closures is a reported extraction issue.

**Exact main set:** `AppCoroutinesModule.kt`, `AppModule.kt`, `AppPreferencesModule.kt`, `AppTranslationModule.kt`, `MainActivity.kt`, `ReaderDisplayPreferencesModule.kt`, `UnifiedReaderApp.kt`.

**Calls/imports:** `core:common`, `core:database`, `core:model`, `core:network`, `core:ui-components`, `core:ui-theme`, `data:grimmory`, `data:kavita`, `data:repository`, `data:stump`, `feature:downloads`, `feature:journal`, `feature:library`, `feature:library-covers`, `feature:navigation`, `feature:reader-comics`, `feature:reader-core`, `feature:reader-epub`, `feature:reader-pdf`, `feature:reader-preferences`, `feature:settings`, `feature:translation`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; WorkManager → background URLSession (plan); Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table).

**Needs:** 2, 3, 4, 5, 6, 7, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33; FeatureReaderEPUB, FeatureReaderPDF, FeatureTranslation foundations; direct imported APIs: FeatureDownloads, FeatureJournal, FeatureLibrary, FeatureLibraryCovers, FeatureNavigation, FeatureReaderComics, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings foundations.

**Verification:** Hand-ported integration/launch checks only; Hilt is not ported.

### 35. Theme and visual tokens — YabaiUI

**Main:** 804 lines / 2 files. **Tests:** 118 lines / 1 files.

Defines application palettes, typography, shapes and theme character. Use generated tokens as authority and apply the agreed System-to-Paper/Graphite mapping instead of Android dynamic color.

**Exact main set:** `UnifiedReaderDesignTokens.kt`, `UnifiedReaderTheme.kt`.

**Calls/imports:** `feature:settings`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** Compose → SwiftUI assembly; move effect-owned logic to testable owners.

**Needs:** 9, 10; FeatureSettings theme contract.

**Verification:** Palette/contrast values: fixtures where plain data; Compose color/theme behavior: rewrite.

### 36. Screen hosts and navigation frame — Yabai app

**Main:** 2,710 lines / 10 files. **Tests:** 642 lines / 4 files.

Assembles library, journal, settings and reader-finished screens and hosts navigation, search and first launch. Rebuild according to the agreed phone layout, including the floating tab bar and bottom search; embedded business decisions remain extraction questions.

**Exact main set:** `AppJournalWarmup.kt`, `LibraryBookPageHost.kt`, `LibraryRoute.kt`, `LibrarySearchPanelHost.kt`, `LibraryTopBar.kt`, `ReaderFinishedHost.kt`, `SourceStartRoute.kt`, `UnifiedReaderRoute.kt`, `UnifiedReaderScaffold.kt`, `UnifiedReaderTopBars.kt`.

**Calls/imports:** `core:model`, `core:ui-components`, `core:ui-theme`, `data:repository`, `feature:downloads`, `feature:journal`, `feature:library`, `feature:library-shelves`, `feature:lists`, `feature:navigation`, `feature:reader-core`, `feature:reader-preferences`, `feature:settings`, `feature:translation`, `feature:updates`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; ContentResolver/Uri → copied Files-picker input and file URLs (plan); Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Compose → SwiftUI assembly; move effect-owned logic to testable owners.

**Needs:** 10, 24, 25, 29, 30, 31, 32, 33, 34, 35; FeatureNavigation, FeatureLibrary, FeatureLibraryShelves, FeatureJournal, FeatureSettings, FeatureReaderCore, FeatureTranslation foundations; G2; direct imported APIs: FeatureDownloads, FeatureLists, FeatureReaderPreferences foundations.

**Verification:** Header/screen keys can use fixtures; transitions, lifecycle and Compose instrumentation need native UI tests.

### 37. Android-only exclusions — not ported

**Main:** 413 lines / 6 files. **Tests:** 223 lines / 3 files.

Drops the APK updater wiring, migration of old Android preferences into Room, AppCompat night-mode setup and per-theme Android launch-style switching. This does not drop current reader persistence, download recovery or the native iOS static launch screen.

**Exact main set:** `AppUpdatesModule.kt`, `BootstrapSupport.kt`, `ImportedComicArchiveBootstrapper.kt`, `ReaderStateBootstrapper.kt`, `AndroidThemeMode.kt`, `AppLaunchSplashTheme.kt`.

**Calls/imports:** `core:common`, `core:database`, `core:model`, `core:network`, `feature:reader-comics`, `feature:reader-core`, `feature:reader-preferences`, `feature:settings`, `feature:updates`. Same-package dependencies and ownership gates are additional to these imports.

**Android mechanisms:** SharedPreferences/DataStore → UserDefaults (plan); credentials → Keychain; ContentResolver/Uri → copied Files-picker input and file URLs (plan); Room → GRDB (plan); Paging → bounded native paging adapter (not specified by plan); Lifecycle/ViewModel/saved state → caller-owned tasks, observable state and state restoration (restoration in plan; no exact Lifecycle mapping); Hilt scopes → explicit dependency construction and caller-owned lifetimes (not specified by plan table); Compose → SwiftUI assembly; move effect-owned logic to testable owners.

**Needs:** None.

**Verification:** Drop mechanism-specific tests; retain mixed-file current behavior tests as described below.

## Findings and unresolved ownership

| Evidence | Finding / question |
|---|---|
| `AppModule.kt:820–882`, `provideReaderFactories` | Provider closures choose local → downloaded → remote-cache document access twice, for EPUB and PDF. This embeds reader/cache policy in dependency wiring. Calls are deferred until the reader asks, so this is not evidence that the provider performs network IO at construction. Extract to an owning resolver; exact owner is unresolved. |
| `AppViewModel.kt:499–580`, `:950–977`, `:1118` | The ViewModel contains cache retention, pending-upload selection, import/deletion outcomes and source-error state mapping, in addition to forwarding events. Keep its orchestration testable; do not reproduce the 1,150-line state owner as the Xcode app shell. Policy ownership needs review. |
| `AppListsModule.kt:78–380` | A file named Module also owns a ViewModel with catalog caches, keep-downloaded dedupe, server mutation and Want-to-read mirroring. Assign its logic to FeatureLists; Hilt providers remain app wiring. The server-specific mirroring boundary is unresolved. |
| `AppListDownloads.kt`, `AppCblImport.kt`, `AppListsCatalogData.kt`, `AppListLibraryModes.kt`, `AppSmartListSave.kt`, `ListsRoute.kt` | Compose effects and routes contain download dedupe, file IO, whole-catalog calculations, series expansion and list conversion. Do not bury those behaviors in SwiftUI view bodies; preserve pure policy and hand-port lifecycle tests. |
| `AppReaderCoordinator.kt` (528 lines), `AppLibraryStateRecomputeCoordinator.kt` (406), `AppCoverPreloadController.kt` (364), `AppCatalogStateCoordinator.kt` (302), `RemoteSourceConnectionController.kt` (306) | Exceed the architecture’s 250-line coordinator boundary; require an explicit extraction plan. This survey records ownership and scope, not an approved extraction design. |
| `RemoteSourceConnectivityStartupCoordinator.kt` | Shared probing and concrete Kavita/Stump/Grimmory health checks coexist. Whole-file accounting is AppCore; source checks must be separated into their server owners before preserving the architecture. |
| `RemoteDocumentReadCache.kt` | Despite its generic name it accepts Grimmory API/session collaborators and caches Grimmory books. Destination is DataGrimmory, not generic AppCore. |
| `GrimmoryCacheHelpers.kt` | Shared string/hash/cover-identity/address helpers coexist with Grimmory-specific cache names. Whole-file accounting follows DataGrimmory; shared helper ownership must be settled rather than introducing a dependency from other servers to Grimmory. |
| `ReaderSessionEntityCodec.kt`, `ReaderSessionProgressStoreAdapter.kt`, `RoomReaderSessionStore.kt` | Shared reader persistence imports comic preferences and startup contracts. FeatureReaderCore is the proposed logic owner, but database adapter placement and comic dependencies are unresolved; CoreDatabase should not gain feature policy. |
| `LocalDocumentRepository.kt`, `LocalDocumentImportProbe.kt`, `LocalCoverCache.kt`, `ComicArchiveCodecs.kt` | Local source has no dedicated target in the table. DataRepository is the proposed repository destination; parser/cover/engine contract separation needs review. No DataLocal target is created by this survey. |
| `AppStartupInitializer.kt:26–42` | Two old-Android migrations are irrelevant on a fresh iOS database, but `ensureScheduled` is current download recovery and must survive. Do not drop the initializer or its entire test file. |
| `AppCoroutinesModule.kt`, imports of `core.common.AppDispatchers` / `ApplicationScope` | `core:common` is a real app dependency but has no Swift target in AGENTS.md. Decide where dispatcher/scope abstractions belong; do not add a target without review. |
| `AppLibraryTags.kt` imports `feature.library.tags`; journal imports use `com.example.unifiedreader.journal` | These are subpackages of feature:library and feature:journal, not missing standalone modules. Translation is covered by FeatureTranslation; APK updates are explicitly excluded. |
| `UnifiedReaderScaffold.kt`, `UnifiedReaderRoute.kt`, `LibraryRoute.kt`, `SourceStartRoute.kt` | Screen assembly contains selection/sync presentation, import and lifecycle decisions. Destination is Yabai app for shell assembly, but behavioral portions must use feature/AppCore collaborators. Exact extraction boundaries remain open. |
| Theme and splash files | Literal Android palettes/shapes are survey evidence, not permission to override generated design tokens. AppCompat/dynamic-color/splash resource tests have no identical iOS counterpart; theme character tests still matter. |

No `SavedStateHandle` dependency was found in the requested main Kotlin files; restoration uses SharedPreferences and Compose saveable state. Hilt Singleton/ViewModel scopes and coroutine scopes are present. No runtime profiler or startup IO audit was performed, so absence of additional performance violations is not claimed.

## Non-Kotlin files inspected

| Path relative to app/src | Role / inspection |
|---|---|
| `main/AndroidManifest.xml` | XML manifest; 8 elements; platform resource wiring |
| `main/res/drawable/ic_launcher_background.xml` | XML shape; 2 elements; platform resource wiring |
| `main/res/drawable/ic_launcher_foreground.png` | binary asset; not decoded or executed |
| `main/res/drawable/ic_launcher_monochrome.png` | binary asset; not decoded or executed |
| `main/res/drawable/launch_mark.xml` | XML vector; 53 elements; platform resource wiring |
| `main/res/drawable-v31/launch_mark.xml` | XML animated-vector; 3473 elements; platform resource wiring |
| `main/res/font/manrope.ttf` | binary asset; not decoded or executed |
| `main/res/mipmap-anydpi-v26/ic_launcher.xml` | XML adaptive-icon; 4 elements; platform resource wiring |
| `main/res/mipmap-anydpi-v26/ic_launcher_round.xml` | XML adaptive-icon; 4 elements; platform resource wiring |
| `main/res/values/colors.xml` | XML resources; 2 elements; platform resource wiring |
| `main/res/values/launch_attrs.xml` | XML resources; 3 elements; platform resource wiring |
| `main/res/values/launch_bools.xml` | XML resources; 2 elements; platform resource wiring |
| `main/res/values/launch_colors.xml` | XML resources; 27 elements; platform resource wiring |
| `main/res/values/strings.xml` | XML resources; 2 elements; platform resource wiring |
| `main/res/values/themes.xml` | XML resources; 68 elements; platform resource wiring |
| `main/res/values-night/launch_bools.xml` | XML resources; 2 elements; platform resource wiring |
| `main/res/values-night/launch_colors.xml` | XML resources; 5 elements; platform resource wiring |
| `main/res/values-night-v31/launch_colors.xml` | XML resources; 3 elements; platform resource wiring |
| `main/res/values-night-v34/launch_colors.xml` | XML resources; 3 elements; platform resource wiring |
| `main/res/values-v31/launch_colors.xml` | XML resources; 3 elements; platform resource wiring |
| `main/res/values-v34/launch_colors.xml` | XML resources; 3 elements; platform resource wiring |
| `test/resources/comic-archives/rar4-solid.rar` | binary asset; not decoded or executed |

Manifest declares Android entry points/permissions; icon XML/PNGs, launch vectors/styles/palettes and Manrope are app resources. The RAR file is the solid-archive test fixture and must accompany equivalent archive tests. Binary images/fonts/archive contents were not visually rendered or decoded; no new dependencies were installed. Resources are outside Kotlin wc totals.

## Totals

| Destination | Main files | Main lines | test lines | sharedTest lines | androidTest lines | All test lines |
|---|---:|---:|---:|---:|---:|---:|
| AppCore | 74 | 10,494 | 14,250 | 1,746 | 0 | 15,996 |
| DataGrimmory | 17 | 1,723 | 2,553 | 0 | 0 | 2,553 |
| DataKavita | 19 | 2,385 | 4,625 | 0 | 0 | 4,625 |
| DataRepository | 10 | 1,884 | 1,903 | 0 | 0 | 1,903 |
| DataStump | 11 | 1,137 | 1,862 | 0 | 0 | 1,862 |
| FeatureDownloads | 2 | 233 | 197 | 0 | 0 | 197 |
| FeatureJournal | 2 | 164 | 377 | 0 | 0 | 377 |
| FeatureLibrary | 1 | 114 | 0 | 0 | 0 | 0 |
| FeatureLibraryCovers | 4 | 512 | 336 | 0 | 0 | 336 |
| FeatureLists | 12 | 2,138 | 161 | 0 | 0 | 161 |
| FeatureReaderComics | 14 | 3,430 | 1,485 | 0 | 0 | 1,485 |
| FeatureReaderCore | 7 | 707 | 731 | 0 | 0 | 731 |
| Yabai app | 17 | 3,836 | 90 | 0 | 552 | 642 |
| YabaiUI | 2 | 804 | 118 | 0 | 0 | 118 |
| not ported | 6 | 413 | 180 | 0 | 43 | 223 |
| **Total** | **198** | **29,974** | **28,868** | **1,746** | **595** | **31,209** |

Reconciled exactly with the brief: main 198 files / 29,974 lines; test 88 / 28,868; sharedTest 1 / 1,746; androidTest 3 / 595. No count differences. Test lines are allocated to the destination of the primary behavior under test, including dropped Android mechanism files; they are not estimates of eventual Swift line counts.

## Session report and proposed queue update

1. **File created:** `ios/reviews/app-core-survey.md` only. No code, plan, signing, branches or commits changed.
2. **Read:** the required rules/plan sections; all 198 main Kotlin files, 88 unit-test files, shared test support and 3 instrumented test files at survey depth; XML resources, resource inventory and app build dependencies/source-set wiring. No Kotlin file was excluded from inventory.
3. **Tests:** 635 unit-test `@Test` declarations; 8 instrumented `@Test` declarations; shared support has none. Zero tests ported, added or executed in this survey. Dispositions and mixed-file exceptions are in the test table. Fixture writers were not created or run; Android app fixtures still need an authorized Kotlin writer and a working Android build environment.
4. **Could not determine:** final ownership of G1/G2 contracts, missing core:common mapping, native adapters and unscheduled feature-foundation dates. No runtime parity claims. Planned iPhone deviations (copied imports, static splash, System palette, phone navigation) come from the plan; this survey introduces none.
5. **Commands/checks:** `cat`/`sed` for rules and focused source reads; Python pathlib/re for source inventory, declaration/import/test inspection and XML parsing; individual `wc -l` calls for every Kotlin file. `rg` was unavailable (`zsh: command not found: rg`), so bounded Python searches were used. Final count output: `29974 total` (main), `28868 total` (test), `1746 .../AppViewModelTestSupport.kt`, `595 total` (androidTest). Validation output: `Main rows 198`, `Test rows 92`, `SavedStateHandle occurrences 0`; `git status --short` showed only `?? reviews/app-core-survey.md`. No kit-test run: no Swift change, and building would write files beyond the one authorized survey artifact.
6. **Plan update:** mark slice 8 surveyed, link this file, and add the proposed lane-B rows below. Keep G1/G2 rows blocked until ownership is settled; replace named feature prerequisites with actual queue IDs when slice 10 is decomposed. Do not edit the existing phase ordering or claim implementation complete.

| # | Lane | Slice | Kotlin | Needs | State |
|---|---|---|---|---|---|
| 11 | B | AppCore: Shared sessions and request recovery; 659 main / 557 test lines | `app`: exact set in survey §11 | 2; ownership gate G1 | Proposed — ownership blocked |
| 12 | B | AppCore: Connectivity policy and monitor; 262 main / 58 test lines | `app`: exact set in survey §12 | 2; G1 | Proposed — ownership blocked |
| 13 | B | FeatureReaderCore: Reader progress and session persistence; 707 main / 731 test lines | `app`: exact set in survey §13 | 4; FeatureReaderCore, FeatureReaderComics, FeatureReaderPreferences foundations; G2 | Proposed — ownership blocked |
| 14 | B | FeatureReaderComics: Local comic archive engine; 1,946 main / 997 test lines | `app`: exact set in survey §14 | FeatureReaderCore, FeatureReaderComics foundations; G2 | Proposed — ownership blocked |
| 15 | B | DataRepository: Local import and storage; 1,201 main / 955 test lines | `app`: exact set in survey §15 | 4, 7, 14; FeatureReaderCore, FeatureReaderComics foundations; G2; direct imported APIs: FeatureDownloads foundations | Proposed — ownership blocked |
| 16 | B | DataRepository: Catalog storage and descriptions; 683 main / 948 test lines | `app`: exact set in survey §16 | 4, 7; FeatureLibrary contracts; G2 | Proposed — ownership blocked |
| 17 | B | FeatureReaderComics: Remote and downloaded comic engines; 1,484 main / 488 test lines | `app`: exact set in survey §17 | 11, 12, 14, 15; FeatureDownloads, FeatureReaderCore, FeatureReaderComics foundations; G1, G2 | Proposed — ownership blocked |
| 18 | B | FeatureLibraryCovers: Cover storage adapters and backfill; 512 main / 336 test lines | `app`: exact set in survey §18 | 11, 14, 15; FeatureLibrary, FeatureLibraryCovers, FeatureDownloads, FeatureReaderCore foundations; G1, G2 | Proposed — ownership blocked |
| 19 | B | FeatureDownloads: Download persistence and scheduling bridge; 233 main / 197 test lines | `app`: exact set in survey §19 | 11, 14; FeatureDownloads foundations; G1 | Proposed — ownership blocked |
| 20 | B | DataKavita: Kavita application adapters; 2,385 main / 4,625 test lines | `app`: exact set in survey §20 | 3, 4, 7, 11, 12, 13, 16, 17, 18, 19; FeatureLists, FeatureJournal, FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderComics, FeatureReaderCore, FeatureReaderEPUB foundations | Proposed — ownership blocked |
| 21 | B | DataStump: Stump application adapters; 1,137 main / 1,862 test lines | `app`: exact set in survey §21 | 6, 4, 7, 11, 12, 13, 16, 17, 18, 19; FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderComics, FeatureReaderCore foundations | Proposed — ownership blocked |
| 22 | B | DataGrimmory: Grimmory application adapters; 1,723 main / 2,553 test lines | `app`: exact set in survey §22 | 5, 4, 7, 11, 12, 13, 16, 18, 19; FeatureLists, FeatureJournal, FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderCore foundations | Proposed — ownership blocked |
| 23 | B | AppCore: Application state contracts; 803 main / 634 test lines | `app`: exact set in survey §23 | 20, 21, 22; FeatureLibrary, FeatureLibraryShelves, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings, FeatureJournal foundations; G1 | Proposed — ownership blocked |
| 24 | B | AppCore: Coherent library state and paging; 2,657 main / 3,247 test lines | `app`: exact set in survey §24 | 13, 15, 16, 23; FeatureLibrary, FeatureLibraryShelves, FeatureDownloads, FeatureSettings foundations; G2; direct imported APIs: FeatureReaderCore foundations | Proposed — ownership blocked |
| 25 | B | AppCore: Navigation and preference coordination; 754 main / 202 test lines | `app`: exact set in survey §25 | 13, 23; FeatureNavigation, FeatureReaderPreferences, FeatureReaderComics, FeatureSettings foundations; direct imported APIs: FeatureReaderCore foundations | Proposed — prerequisites pending |
| 26 | B | AppCore: Cover preload coordination; 1,006 main / 1,129 test lines | `app`: exact set in survey §26 | 12, 18, 20, 21, 22, 23; FeatureLibrary, FeatureLibraryCovers, FeatureSettings foundations | Proposed — prerequisites pending |
| 27 | B | AppCore: Pending progress and journal uploads; 1,019 main / 1,926 test lines | `app`: exact set in survey §27 | 7, 12, 13, 16, 23, 24; FeatureJournal, FeatureDownloads foundations; G2; direct imported APIs: FeatureReaderCore foundations | Proposed — ownership blocked |
| 28 | B | AppCore: Source lifecycle and startup coordination; 1,101 main / 982 test lines | `app`: exact set in survey §28 | 11, 12, 15, 16, 20, 21, 22, 23, 24, 26, 27; FeatureDownloads, FeatureSettings foundations; G1 | Proposed — ownership blocked |
| 29 | B | AppCore: Reader and download application actions; 962 main / 511 test lines | `app`: exact set in survey §29 | 13, 15, 16, 17, 19, 22, 23, 24, 25, 27, 28; FeatureLibrary, FeatureDownloads, FeatureReaderCore, YabaiUI foundations | Proposed — prerequisites pending |
| 30 | B | FeatureJournal: Journal reader hooks; 164 main / 377 test lines | `app`: exact set in survey §30 | 13; FeatureJournal, FeatureReaderCore, FeatureReaderComics foundations; G2 | Proposed — ownership blocked |
| 31 | B | FeatureLists: Lists state and application integration; 2,138 main / 161 test lines | `app`: exact set in survey §31 | 20, 22, 23, 24, 25, 29, 30; 10; FeatureLists, FeatureLibrary, FeatureLibraryCovers, FeatureJournal foundations; G2 | Proposed — ownership blocked |
| 32 | B | AppCore: Application state owner and integration tests; 1,271 main / 6,750 test lines | `app`: exact set in survey §32 | 23, 24, 25, 26, 27, 28, 29, 30, 31; 10; G2; direct imported APIs: FeatureDownloads, FeatureLibrary, FeatureNavigation, FeatureReaderComics, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings foundations | Proposed — ownership blocked |
| 33 | B | FeatureLibrary: Tag sorting integration; 114 main / 0 test lines | `app`: exact set in survey §33 | 4, 10, 23, 32; FeatureLibrary, FeatureSettings foundations; G2 | Proposed — ownership blocked |
| 34 | B | Yabai app: Dependency wiring and platform entry; 1,126 main / 0 test lines | `app`: exact set in survey §34 | 2, 3, 4, 5, 6, 7, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33; FeatureReaderEPUB, FeatureReaderPDF, FeatureTranslation foundations; direct imported APIs: FeatureDownloads, FeatureJournal, FeatureLibrary, FeatureLibraryCovers, FeatureNavigation, FeatureReaderComics, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings foundations | Proposed — prerequisites pending |
| 35 | B | YabaiUI: Theme and visual tokens; 804 main / 118 test lines | `app`: exact set in survey §35 | 9, 10; FeatureSettings theme contract | Proposed — prerequisites pending |
| 36 | B | Yabai app: Screen hosts and navigation frame; 2,710 main / 642 test lines | `app`: exact set in survey §36 | 10, 24, 25, 29, 30, 31, 32, 33, 34, 35; FeatureNavigation, FeatureLibrary, FeatureLibraryShelves, FeatureJournal, FeatureSettings, FeatureReaderCore, FeatureTranslation foundations; G2; direct imported APIs: FeatureDownloads, FeatureLists, FeatureReaderPreferences foundations | Proposed — ownership blocked |
