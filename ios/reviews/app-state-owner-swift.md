# Slice 38 – Application state owner

Implemented the two current Kotlin files in `AppCore`. The filtered macOS run passed 509 tests across 80 suites. Five Kotlin tests moved here, 15 Swift tests were added and 101 tests require line 43. The saved series can still disappear when readiness arrives first. The owner test verifies that the cleared key is saved.

## 1. Files and ownership

New files in `YabaiKit/Sources/AppCore/` follow. Counts include imports, comments and blank lines.

| Swift file | Lines | Responsibility |
|---|---:|---|
| `AppViewModel.swift` | 240 | Observable entry points, injected lifetime and forwarding |
| `AppStateServices.swift` | 116 | Immutable references to the caller's collaborators, shared across actions |
| `AppInitialUiStateFactory.swift` | 44 | In-memory snapshot, scopes, route restoration, initial recompute and deferred hydration |
| `AppStatePublication.swift` | 75 | Observable state, recompute callbacks, saved route, observation streams and download completion signature |
| `AppOwnerStartup.swift` | 112 | Ordered start, first progress and observer registration |
| `AppOwnerBooks.swift` | 114 | Import, removal, mark read, queue results and opening a downloaded fallback |
| `AppOwnerLibrary.swift` | 67 | Browse and navigation actions, sort reset, paged badges and journal edits |
| `AppOwnerReader.swift` | 66 | Selection, completion, page retention, back and stop |
| `AppOwnerSync.swift` | 107 | Progress and availability callbacks, ordered probes, retries, failure reporting and startup messages |
| `AppJournalSnapshots.swift` | 77 | Full journal subscription, replay and delayed stop |

Modified existing AppCore files

- `AppComicPreferenceObservation.swift`, `AppComicReadingDirectionController.swift` and `AppComicReaderModeController.swift` expose the initial preferences internally and avoid repeating a matching first publication. Reconciliation keeps its own inputs.
- `AppRemoteSourcesCoordinator.swift` separates the immediate session pass from the async collectors. `RemoteSourceConnectivityStartupCoordinator.swift` separates probe registration from execution for startup and retry. `AppNetworkChangeCoordinator.swift` registers the iterator and records the initial path synchronously so an immediate reconnect can be detected.
- `RemoteItemScopeIds.swift` allows a task-local cache with the original shared single-entry default.

New files in `YabaiKit/Tests/AppCoreTests/` are `AppInitialUiStateFactoryTest.swift`, `AppOwnerHarness.swift`, `AppOwnerTestSupport.swift`, `AppStateOwnerAddedTest.swift` and `AppOwnerRecoveryAddedTest.swift`. Modified `RemoteItemScopeIdsTest.swift`. This report is the only file outside the package.

No dependency edges, manifest changes, third-party packages, changes of existing members to public, signing changes or iOS-only APIs. New public entry points are the factory, service container, observable owner and read-only journal sequence. The existing journal save and keep-uploads use cases live in `DataRepository`. The journal protocol and snapshot live in `CoreModel`. `FeatureDownloads` provides the download snapshot. No new feature dependency was necessary.

## 2. Kotlin coverage

Both production files are under `app/src/main/java/com/example/unifiedreader/`. Every class, constructor property, state property, initializer, method, file helper and constant is mapped below. Swift names identify the entry point even when it delegates to a smaller type. Line numbers refer to this checkout.

### AppInitialUiStateFactory.kt (46 lines)

| Kotlin line | Declaration | Swift in AppInitialUiStateFactory.swift |
|---:|---|---|
| 5 | `AppInitialUiStateFactory` | `init` (L10) |
| 6 | `navigationController` | `navigation` (L4) |
| 7 | `activeRouteStore` | `route` (L5) |
| 8 | `appStateHydrator` | `hydrator` (L7) |
| 9 | `catalogSnapshotsUseCase` | `snapshots` (L8) |
| 10 | `libraryStateRecomputeCoordinator` | `recompute` (L6) |
| 12 | `create` | `create` (L22) |
| 43 | `hydrateAfterInitialState` | `hydrateAfterInitialState` (L43) |

### AppViewModel.kt (1,038 lines)

`services` means the injected `AppStateServices` instance. The owner shares the initial factory's navigation, route and recompute instances to preserve their state across initialization and updates.

| Kotlin line | Declaration | Swift |
|---:|---|---|
| 48 | `AppViewModel` | `AppViewModel.init(services:scope:)` |
| 49 | `navigationController` | `services.initial.navigation` |
| 50 | `activeRouteStore` | `services.initial.route` |
| 51 | `initialUiStateFactory` | `services.initial` |
| 52 | `libraryBrowseController` | `services.browse` |
| 53 | `settingsController` | `services.settings` |
| 54 | `remoteDownloadController` | `services.downloads` |
| 55 | `catalogStateCoordinator` | `services.catalog` |
| 56 | `libraryActionsCoordinator` | `services.library` |
| 57 | `libraryReadStatusController` | `services.readStatus` |
| 58 | `comicReadingDirectionController` | `services.direction` |
| 59 | `comicReaderModeController` | `services.mode` |
| 60 | `readerCoordinator` | `services.reader` |
| 61 | `remoteSourcesCoordinator` | `services.sources` |
| 62 | `remoteSourceConnectivityStartupCoordinator` | `services.checks` |
| 63 | `remoteSourceConnectivityPolicy` | `services.policy` |
| 64 | `appNetworkChangeCoordinator` | `services.network` |
| 65 | `progressSyncNoticeController` | `services.notices` |
| 66 | `journalEntrySaveUseCase` | `services.saveEntry` |
| 67 | `keepUploadsOnDeviceUseCase` | `services.keepUploads` |
| 68 | `journalRepository` | `services.journal` |
| 69 | `progressSyncStartupRetryCoordinator` | `services.startupRetry` |
| 70 | `coverPreloadController` | `services.covers` |
| 71 | `comicPageSourceCacheController` | `services.pageCache` |
| 72 | `comicPageSource` | `services.pages` and `AppViewModel.comicPageSource` |
| 73 | `comicReaderProgressStore` | `services.comicProgress` and `AppViewModel.comicReaderProgressStore` |
| 74 | `comicReaderPreferencesStore` | `services.comicPreferences` and `AppViewModel.comicReaderPreferencesStore` |
| 75 | `readerSessionStore` | `services.sessions` and `AppViewModel.readerSessionStore` |
| 76 | `readerFactories` | `services.factories` and `AppViewModel.readerFactories` |
| 77 | `readerWorkCoordinator` | `services.work` and `AppViewModel.readerWorkCoordinator` |
| 78 | `libraryStateRecomputeCoordinator` | `services.initial.recompute` |
| 79 | `coldStartLibraryViewCoordinator` | `services.coldStart` |
| 80 | `libraryGridPager` | `services.pager` |
| 81 | `pagedWindowBadgeResolver` | `services.badges` |
| 82 | `libraryAutoRefreshCoordinator` | `services.autoRefresh` |
| 84 | `uiState` | `AppViewModel.uiState` (L24) |
| 86 | `downloadsSnapshot` | `AppViewModel.downloadsSnapshot` (L25) |
| 88 | `isDownloadsSheetVisible` | `AppViewModel.isDownloadsSheetVisible` (L26) |
| 91 | `toasts` | `AppViewModel.toasts` (L27) |
| 92 | `lastDownloadedAvailabilitySignature` | `AppStatePublication.lastDownloadedAvailabilitySignature` |
| 94 | `init` | `AppViewModel.start` → `AppOwnerStartup.start` |
| 117 | `libraryGridPagingCache` | `services.pagingCache` |
| 120 | `libraryGridPagingData` | `AppViewModel.libraryGridPagingData` (L60) |
| 132 | `resolvePagedWindowBadges` | `AppViewModel.resolvePagedWindowBadges` (L65) |
| 149 | `pagedAlphabetSections` | `AppViewModel.pagedAlphabetSections` (L68) |
| 154 | `onTopLevelSelected` | `AppViewModel.onTopLevelSelected` (L72) |
| 161 | `openLibrarySource` | `AppViewModel.openLibrarySource` (L75) |
| 168 | `onSourceSelected` | `AppViewModel.onSourceSelected` (L78) |
| 172 | `moveSourceUp` | `AppViewModel.moveSourceUp` (L79) |
| 182 | `reorderSources` | `AppViewModel.reorderSources` (L81) |
| 191 | `recordConnectedSources` | `AppViewModel.recordConnectedSources` (L82) |
| 195 | `moveSourceDown` | `AppViewModel.moveSourceDown` (L80) |
| 205 | `onLibraryFiltersChanged` | `AppViewModel.onLibraryFiltersChanged` (L86, 89) |
| 220 | `onLibrarySearchQueryChanged` | `AppViewModel.onLibrarySearchQueryChanged` (L92) |
| 228 | `clearLibraryFilters` | `AppViewModel.clearLibraryFilters` (L95) |
| 237 | `onLibrarySortModeChanged` | `AppViewModel.onLibrarySortModeChanged` (L96) |
| 250 | `onLibraryGridCellSizeChanged` | `AppViewModel.onLibraryGridCellSizeChanged` (L97) |
| 258 | `onLibraryFadeReadItemsChanged` | `AppViewModel.onLibraryFadeReadItemsChanged` (L100) |
| 266 | `onLibraryCoverAsPrintedChanged` | `AppViewModel.onLibraryCoverAsPrintedChanged` (L103) |
| 270 | `onLibraryFilterPanelsChanged` | `AppViewModel.onLibraryFilterPanelsChanged` (L106) |
| 283 | `onItemSelected` | `AppViewModel.onItemSelected` (L109) |
| 288 | `onListItemSelected` | `AppViewModel.onListItemSelected` (L110) |
| 301 | `restoreReaderListContext` | `AppViewModel.restoreReaderListContext` (L113) |
| 307 | `onLibraryDirectionSelected` | `AppViewModel.onLibraryDirectionSelected` (L116) |
| 318 | `onSeriesDirectionSelected` | `AppViewModel.onSeriesDirectionSelected` (L119) |
| 329 | `seriesReadingDirectionFor` | `AppViewModel.seriesReadingDirectionFor` (L122) |
| 336 | `onLibraryReaderModeSelected` | `AppViewModel.onLibraryReaderModeSelected` (L125) |
| 347 | `onSeriesReaderModeSelected` | `AppViewModel.onSeriesReaderModeSelected` (L128) |
| 358 | `seriesReaderModeFor` | `AppViewModel.seriesReaderModeFor` (L131) |
| 365 | `libraryScrollPositionFor` | `AppViewModel.libraryScrollPositionFor` (L134) |
| 369 | `onLibraryScrollPositionChanged` | `AppViewModel.onLibraryScrollPositionChanged` (L137) |
| 379 | `coverImageUrlFor` | `AppViewModel.coverImageUrlFor` (L140) |
| 386 | `prepareCoverSource` | `AppViewModel.prepareCoverSource` (L143) |
| 392 | `coverPrefetchKeyFor` | `AppViewModel.coverPrefetchKeyFor` (L144) |
| 400 | `coverResetGeneration` | `AppViewModel.coverResetGeneration` (L35) |
| 403 | `ensureCoverCached` | `AppViewModel.ensureCoverCached` (L147) |
| 415 | `onLibraryViewportScrollingChanged` | `AppViewModel.onLibraryViewportScrollingChanged` (L150) |
| 421 | `onBackPressed` | `AppViewModel.onBackPressed` (L153) |
| 433 | `onReaderNextRequested` | `AppViewModel.onReaderNextRequested` (L154) |
| 443 | `onReaderCompletionRequested` | `AppViewModel.onReaderCompletionRequested` (L155) |
| 452 | `dismissReaderCompletion` | `AppViewModel.dismissReaderCompletion` (L156) |
| 456 | `startReaderCompletionNextItem` | `AppViewModel.startReaderCompletionNextItem` (L157) |
| 466 | `refreshProgress` | `AppViewModel.refreshProgress` (L158) |
| 482 | `flushPendingRemoteProgress` | `AppViewModel.flushPendingRemoteProgress` (L159) |
| 491 | `onAppStopped` | `AppViewModel.onAppStopped` (L160) |
| 500 | `onTrimMemory` | `AppViewModel.onTrimMemory` (L161) |
| 510 | `activeReaderPageCacheRetention` | `AppOwnerReader.retention` |
| 520 | `trimReaderCachesBeforeLeavingReader` | `AppOwnerReader.back` |
| 528 | `retryPendingRemoteSync` | `AppViewModel.retryPendingRemoteSync` (L162) |
| 533 | `keepGoneUploadsOnDevice` | `AppViewModel.keepGoneUploadsOnDevice` (L163) |
| 539 | `retryPendingRemoteSync` | `AppOwnerSync.retry` |
| 583 | `onDeleteImportedItem` | `AppViewModel.onDeleteImportedItem` (L167) |
| 589 | `onDocumentImported` | `AppViewModel.onDocumentImported` (L168) |
| 596 | `onDownloadRemoteItem` | `AppViewModel.onDownloadRemoteItem` (L171) |
| 605 | `onDownloadRemoteItems` | `AppViewModel.onDownloadRemoteItems` (L172) |
| 615 | `onKeepDownloaded` | `AppViewModel.onKeepDownloaded` (L173) |
| 624 | `onDownloadAgain` | `AppViewModel.onDownloadAgain` (L174) |
| 633 | `showDownloadResult` | `AppOwnerBooks.showDownloadResult` |
| 637 | `onDeleteRemoteLocalFile` | `AppViewModel.onDeleteRemoteLocalFile` (L175) |
| 647 | `onSetReadStatus` | `AppViewModel.onSetReadStatus` (L176) |
| 649 | `onSetReadStatus` | `AppViewModel.onSetReadStatus` (L177) |
| 658 | `dismissProgressSyncNotice` | `AppViewModel.dismissProgressSyncNotice` (L164) |
| 666 | `showDownloadsSheet` | `AppViewModel.showDownloadsSheet` (L178) |
| 670 | `hideDownloadsSheet` | `AppViewModel.hideDownloadsSheet` (L179) |
| 674 | `cancelDownload` | `AppViewModel.cancelDownload` (L180) |
| 681 | `retryDownload` | `AppViewModel.retryDownload` (L181) |
| 687 | `removeDownload` | `AppViewModel.removeDownload` (L184) |
| 689 | `clearCompletedDownloads` | `AppViewModel.clearCompletedDownloads` (L185) |
| 691 | `openDownloadedEntry` | `AppViewModel.openDownloadedEntry` (L186) |
| 707 | `onThemeModeSelected` | `AppViewModel.onThemeModeSelected` (L187) |
| 716 | `saveJournalEntry` | `AppViewModel.saveJournalEntry` (L190) |
| 730 | `deleteItemJournal` | `AppViewModel.deleteItemJournal` (L193) |
| 736 | `onServerDisplayNameChanged` | `AppViewModel.onServerDisplayNameChanged` (L195) |
| 744 | `onServerBaseUrlChanged` | `AppViewModel.onServerBaseUrlChanged` (L198) |
| 752 | `onServerBackupBaseUrlChanged` | `AppViewModel.onServerBackupBaseUrlChanged` (L201) |
| 760 | `onServerUsernameChanged` | `AppViewModel.onServerUsernameChanged` (L204) |
| 768 | `onServerPasswordChanged` | `AppViewModel.onServerPasswordChanged` (L207) |
| 776 | `connectServer` | `AppViewModel.connectServer` (L210) |
| 785 | `retrySelectedSourceConnection` | `AppViewModel.retrySelectedSourceConnection` (L213) |
| 793 | `refreshSelectedRemoteLibrary` | `AppViewModel.refreshSelectedRemoteLibrary` (L214) |
| 802 | `onLibraryShown` | `AppViewModel.onLibraryShown` (L217) |
| 806 | `refreshServerLibrary` | `AppViewModel.refreshServerLibrary` (L218) |
| 815 | `fastSyncServerLibrary` | `AppViewModel.fastSyncServerLibrary` (L222) |
| 824 | `preloadCovers` | `AppViewModel.preloadCovers` (L226) |
| 833 | `retryFailedCovers` | `AppViewModel.retryFailedCovers` (L230) |
| 842 | `cancelCoverPreload` | `AppViewModel.cancelCoverPreload` (L234) |
| 849 | `clearCachedCovers` | `AppViewModel.clearCachedCovers` (L237) |
| 857 | `importDocument` | `AppViewModel.importDocument` (L169) |
| 870 | `deleteImportedItem` | `AppViewModel.deleteImportedItem` (L170) |
| 884 | `observeAppState` | `AppOwnerStartup.observeAppState` |
| 987 | `journalFullSnapshotFlow` | `AppViewModel.journalFullSnapshotFlow` (L36) |
| 992 | `updateUiState` | `AppStatePublication.update / publish` |
| 1006 | `reportProgressSyncFailures` | `AppOwnerSync.failures` |
| 1016 | `unavailableRemoteSourceTypes` | `AppOwnerSync.onNewConnection` filters offline remote entries in encounter order |
| 1024 | `AppUiState.withStartupSourceErrors` | `AppOwnerSync.swift` extension of the same name |
| 1038 | `JournalSnapshotKeepAliveMillis` | `JournalSharing.unsubscribe` sleeps for 120,000 ms |

No production declarations deferred. Kotlin inherits ViewModel cleanup. `AppViewModel.onCleared()` and `deinit` cancel the dedicated caller-supplied scope. `AppToasts.kt` was covered in line 30. The former support helpers and session conversions belong to lines 28, 40 and 41.

### Refactor and earlier handoffs

The survey's 1,271 lines predate the server refactor. The two current files total 1,084 lines. The five form edits, connect, refresh and fast sync all take a source key. Startup errors fold over `orderedRemoteConnections()`, update `withConnection` and use the existing profile-backed `displayName()` and error text. Navigation and route restoration carry `selectedSeriesKeys` by source. Recompute uses the existing profile policy. Import supplies the destination in the current state passed to `updateLibraryState`. Neither current file names a concrete server. The only source exclusions in the new sync code are for local data. No Stump code was added. Line 43 needs the two surviving server targets even though its queue text still says three.

| Handoff | Implementation and boundary |
|---|---|
| 29, reader persistence | The injected reader session store supplies progress, hydration and flush requests. Stop requests a drain on the longer-lived store scope. |
| 30, app-state | Factory consumes the public catalog snapshot, computes known and refreshing from scope coverage and applies the saved route. Publication uses the existing state and download types. Book actions reuse AppToasts. |
| 31, app-covers | Owner forwards URL, preparation, prefetch key, reset generation, cache requests and viewport scrolling. The cache callback ignores errors as in Kotlin. Preload, retry, cancel and clear use the shared updater and owner scope where required. |
| 32, app-navigation and round 1 | Factory and owner call route, navigation, browse and settings bridges. The caller reports connected sources via `recordConnectedSources`. Both preference observers run on the owner lifetime. Selection uses the existing reader bridge. |
| 33, app-library-state | Publication supplies the provider, updater and route-saving publisher for ordinary and seeded commits. Startup wires restore, seed, catalog observation, capture and rebuild. Library and book actions supply paging, badges, availability refresh and selection. See invalid progress below. |
| 34, app-pending-sync | Dirty progress drives summaries and notice callbacks. Startup retry after hydration uses the reader's attempt recorder. Manual and network retry deduplicate sources in order, record failed probes, then flush. Dismissal and keeping gone uploads use their existing controllers. |
| 35, app-source-lifecycle | Start initializes sources, sessions, reachability, error collection and the network monitor. Explicit retry and auto-refresh are forwarded. The composite startup test and cache isolation address both open questions. |
| 36, app-reader-actions | Reader actions receive the current state, catalog, refresh and failure callbacks. Back trims first. Stop saves, flushes progress, requests a store write drain and clears caches. Reachability schedules queued downloads. |
| 37, app-lists | Owner conforms to `ListLibraryActions`, exposes the injected lists owner and supports temporary filters, navigation and selection. `AppOwnerReader.selection` uses `listItemSelection`. Restoration uses `AppUiState.restoreReaderListContext`. `AppOwnerBooks.keepDownloaded` passes the scheduling policy to `keepDownloadedAction`. Application observation and screen effects remain with 45 and 46. |

## 3. Tests

| Kotlin suite | Total | Ported | Deferred to 43 |
|---|---:|---:|---:|
| AppInitialUiStateFactoryTest | 4 | 4 | 0 |
| AppViewModelTest | 87 | 1 | 86 |
| AppViewModelRemoteDownloadsTest | 15 | 0 | 15 |
| Total | 106 | 5 | 101 |

### Ported

`AppInitialUiStateFactoryTest.swift` keeps the Kotlin display names and assertions. The standalone preferences test uses a unique UserDefaults suite and reopens the store. No Android fixtures are required.

- `create builds initial shell from in-memory catalog without hydrating`
- `create applies restored route source without hydrating`
- `create clears stale fallback reader route`
- `hydrate after initial state runs full app hydration later`
- `shared preferences active route store persists fallback reader item`

### Added

The harness injects fake repositories, sources, health checks, session state, cache, journal, scheduling and grid collaborators around the existing coordinators. It uses in-memory database storage for the queue and composite catalog cases. Inputs include two Akira CBZ issues from Kavita, a Grimmory EPUB and a local CBZ import. The signature test drives the publication boundary directly to count refreshes. The queue test goes through the owner.

- `addedInvalidPercentageThrowsBeforePublishingInitialState`
- `addedStartChecksThenInitializesBothSourcesRestoresAndRebuildsOnce`
- `addedProgressBeforeHydrationSeedsShelvesAndSavesRoute`
- `addedUpdatePublishesObservableReaderRouteAndRestoresListContext`
- `addedUnchangedCompletionSetSkipsAvailabilityButUpdatesActiveIDs`
- `addedDownloadQueuedWhileCheckingThenScheduledWithViewToast`
- `addedLocalImportMarkReadAndDeleteShowToasts`
- `addedListModeUsesTemporaryFiltersAndListSelectionOpensBook`
- `addedCancelledURLRequestToastsNothing`
- `addedFullJournalIsLazySharedAndClearingStopsObservers`
- `addedCompositeReadyBeforeIssuesClearsSavedSelectionAndDoesNotRestoreIt`
- `addedNetworkReturnImmediatelyAfterStartRetriesOfflineSource`
- `addedStartupErrorUsesSourceNameAndExplicitRetryRegistersImmediately`
- `addedCancelledProbeDoesNotPublishAnErrorOrToast`
- `addedInvalidProgressDuringImportKeepsPublishedSelectionAndThrows`

### Deferred by body inspection

Every case below calls `createViewModel`. Even cases limited to local actions enter `app/src/sharedTest/java/com/example/unifiedreader/AppViewModelTestSupport.kt` and construct both real remote source adapters and coordinators at lines 369–389. The single exception in the ViewModel suites only opens the preferences store. No assertion from the 101 integration cases is counted as ported.

#### AppViewModelTest.kt (86)

1. `on item selected opens reader and back returns to library`
2. `persisted active reader route restores selected item and progress on recreation`
3. `persisted off catalog active reader route restores fallback reader item`
4. `persisted library series sub-screen restores on recreation`
5. `reader route restores after process death before the catalog has loaded`
6. `series route survives process death until the catalog has loaded`
7. `restored series route is dropped once the loaded catalog lacks it`
8. `app stop persists active route and clears reader memory caches`
9. `ui hidden trim drops previews and distant pages around active reader page`
10. `back from reader drops previews and distant pages before returning to library`
11. `critical trim clears reader memory caches`
12. `on item selected waits for remote progress sync before opening reader`
13. `on downloaded item selected opens reader without waiting for remote progress sync`
14. `downloaded EPUB opens after its progress pull`
15. `downloaded EPUB opens without its progress pull once the pull times out`
16. `downloaded EPUB opens when its progress pull fails`
17. `downloaded item network progress failure opens reader silently and marks source unavailable`
18. `downloaded item non-network progress failure opens reader and shows notice`
19. `downloaded item stale progress failure does not show against new selection`
20. `remote item open waits while source probe is checking`
21. `retry selected source connection checks offline source again`
22. `network availability retries pending remote sync automatically`
23. `network availability flushes pending remote sync after failed online attempt`
24. `initial network availability does not retry pending offline source until network returns`
25. `a wifi to cellular handoff retries an unavailable source`
26. `offline read status change queues pending progress without notice or sync attempt`
27. `offline journal save queues pending journal entry without notice or sync attempt`
28. `online read status sync failure shows notice after real attempt`
29. `startup pending progress pushes downloaded remote items when source is online`
30. `remote progress sync non-network failure still opens reader and shows notice`
31. `remote progress sync network failure keeps reader closed and marks source unavailable`
32. `remote progress sync network failure prevents remote file preparation`
33. `series selection prevents stale remote open from previous item`
34. `import success adds item and opens reader`
35. `import failure leaves selection closed`
36. `import failure from settings stays on settings`
37. `open library source returns to library and switches source`
38. `imported epub opens local reader`
39. `local library item selection opens reader without remote connectivity`
40. `import success preserves comic metadata on imported item`
41. `refresh progress rebuilds summaries from stored progress`
42. `refresh progress uses session page count for epub page locator`
43. `refresh progress shows percent summary from generic reader session store`
44. `refresh progress keeps epub page count for percent progress`
45. `repository flow updates refresh ui state`
46. `library filters combine groups with and and values with or`
47. `library filters are scoped per source`
48. `hiding a filter panel clears that panels active filters`
49. `library filter narrows kavita items by selected remote library`
50. `library search matches item metadata and is scoped per source`
51. `library browse preferences restore persisted filters and sort per source`
52. `library browse changes persist into preferences store`
53. `library sort modes order filtered visible items`
54. `changing library sort resets saved scroll for the selected sort context`
55. `kavita comics are grouped by series on top level and open issue list on tap`
56. `reader next request opens next unread issue in same series`
57. `library scroll positions are kept per browse context when entering and leaving kavita series`
58. `changing search in a series creates a fresh root browse context`
59. `library scroll position cache evicts oldest contexts`
60. `browse context key distinguishes delimiter heavy filter values`
61. `kavita root series does not synthesize aggregate progress unless every issue is finished`
62. `kavita root series exposes completed progress when every issue is finished`
63. `kavita root series omits display progress from issue activity`
64. `theme mode selection updates ui state`
65. `selected source hydration reflects remote catalog readiness`
66. `connect kavita authenticates quickly and waits for explicit sync`
67. `connect kavita with stored session reuses saved credentials for quick connect`
68. `connect kavita with edited backup url uses saved session on connect path`
69. `refresh kavita requires password when stored session has no api key`
70. `cached kavita cover is used immediately after startup and preserved on kavita sync`
71. `library fast sync preserves selected kavita series`
72. `clear cached kavita covers removes cached cover on demand`
73. `stored kavita session restores cached libraries without live fetch`
74. `stored kavita session does not hydrate libraries from unrelated legacy source snapshot`
75. `stored kavita session keeps cached libraries without observed live fetch`
76. `connect grimmory authenticates quickly and waits for explicit sync`
77. `connect grimmory with stored session reuses saved credentials for quick connect`
78. `refresh grimmory library uses stored session and keeps source on grimmory`
79. `library refresh on grimmory keeps the open book and saves only what changed`
80. `grimmory library refreshes by itself when shown and not again right after`
81. `a grimmory sync asked for while one runs is not started a second time`
82. `cached grimmory cover is published after visible prefetch`
83. `refresh grimmory library shows http warning for stored backup url`
84. `connect grimmory validates server url before syncing`
85. `connect grimmory allows public http server url`
86. `delete imported item removes it clears selection and clears reader state`

#### AppViewModelRemoteDownloadsTest.kt (15)

1. `download grimmory item marks it local and enables location filter`
2. `download from a source nothing has reached yet checks the source and starts`
3. `download again marks the item downloaded while its first download is still listed`
4. `download grimmory failure is recorded in downloads snapshot`
5. `remove failed download clears it from downloads snapshot`
6. `download grimmory success remains successful when progress sync fails`
7. `download kavita item marks it local and enables location filter`
8. `download kavita series container downloads all child issues and marks series local`
9. `download selected kavita issues enqueues one batch and marks all local`
10. `partially downloaded kavita series stays local but still exposes series download action`
11. `partially downloaded kavita series reports already local and failed downloads separately`
12. `remove failed partial series download clears downloaded local state`
13. `series download tracks root and child ids and blocks duplicate child request`
14. `download stopped without a user cancel stays queued and shows no error`
15. `delete grimmory local file removes downloaded state`

## 4. Concurrency, deviations and questions

- Construction reads navigation, route and the in-memory snapshot, then initializes the existing recompute coordinator. The caller runs `start()` once on the main actor. It consumes the probe budget, registers checking and launches the checks, initializes sources, restores settings, browse and cold state, handles or awaits the first nonempty progress, starts observers and capture, then launches hydration and grid rebuild in order. The two jobs may finish in either order. The startup test checks the synchronous prefix, current state and one rebuild.
- Direction, mode, stored sessions, reachability, startup errors, dirty progress, network changes, post-hydration retry, catalog, download entries and lightweight journal writes follow Kotlin order. Current values are applied inline where available. A matching first replay is skipped. The network monitor records its baseline before the first actor hop.
- The observable owner reads its nested observable publication. Current-value streams mirror committed state for cold capture and distinct catalog items for the journal join. A full snapshot starts at nil, is shared on demand and retains its latest value across subscriber gaps. The test verifies lazy sharing, continued production after unsubscribe and cancellation on clear. The two-minute expiration itself was checked in code only.
- Each download emission updates active IDs. A nil previous signature lets the first empty completion set refresh. Subsequent refreshes compare the existing set of entry and item pairs. Reordering the same completions skips work. A different entry ID triggers a refresh.
- Clearing cancels the owner's scope, including the journal and capture. The application stores and lists lifetime belong to the caller. The cancellation checks suppress state commits and result toasts from cancelled work. Tests cover `URLError.cancelled` during a write and a probe. No cancellation is turned into a source failure.
- `LibraryProgressError.invalidPercentage` propagates at throwing boundaries such as initial creation and catalog assembly during import. At the existing nonthrowing state callback it is logged and the last published state and route stay visible. The tests inject NaN at creation and import. The callback catch itself was inspected in code.
- Swift uses URL for Uri, typed memory pressure for Android trim levels and throwing methods for fallible controller lookups. Cache calls require awaiting. Back checks the reader and literal item ID again after trimming so it cannot close a different book opened during suspension. The host must await the lifecycle methods.
- **Saved series remains an open Android question.** A controlled composite startup held back both issues. One local item and an unready source retained the key. Readiness with only that local item cleared it and saved the cleared route. Both issues arrived and the key stayed absent. The existing ungated composite trace also showed this sequence in the final run. Kept the Kotlin behavior. Android device timing was not tested.
- **Cache race addressed.** Three identity or eviction tests now bind separate `RemoteItemScopeIds.Cache` instances with `$cache.withValue`. Other suites cannot evict their entries. Production callers still share one entry. The existing concurrent lazy-set test still reads the entry it owns.

## 5. Verification

Ran `scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` on macOS using the existing package cache. Final lines follow.

```text
✔ Suite CompositeComicPageSourceAddedTest passed after 0.457 seconds.
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.467 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.469 seconds.
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 0.891 seconds.
✔ Suite ListsRouteAddedTest passed after 0.896 seconds.
✔ Test run with 509 tests in 80 suites passed after 0.897 seconds.
```

No warnings in AppCore or AppCoreTests. The existing ZIPFoundation manifest emitted a deprecated watchOS v4 warning. `git diff --check` returned no output. Read-only inspection used `rg`, `sed`, `cat`, `git status --short` and Python to check declaration coverage and test names. Only AppCore changed. The full suite, simulator and Android tests were outside this run.

## 6. Suggested update to IOS_PORT_PLAN.md

Mark line 38 implemented and ready for independent review. Record 1,084 Kotlin lines, 5 ports, 15 additions, 101 deferred tests, 509 filtered tests passing and no added dependencies. Close the cache identity race. Keep the saved-series question open for Android verification. No design-system change is needed.

- **43** Build the shared test graph over AppCore, AppKavita and AppGrimmory. Port the 101 tests above plus earlier real-server handoffs, including persistence-backed pending sync. Retain the queue's option to split the integration tests.
- **45** Assemble the services, one dedicated owner scope, its paging cache, the shared policy and probes, reader work and stores, ordered source bindings, toast state and lists owner. Supply the factory with the same navigation, route and recompute instances used for the owner's lifetime. Start application-level catalog and list observation on the application scope. Run owner startup once from the lifetime entry point. Keep providers free of side effects.
- **46** Bind the owner to the root and screens, report connected sources, wire paging, cover and scroll events, subscribe to the full journal while the loaded shell is visible, host toasts and the downloads sheet, restore list context and mount list effects. Handle back, scene stop, memory pressure and final owner disposal. Include the scaffold sync settings projection and SourceListOrderTest case 3.
