# Slice 45 · App dependency assembly

`YabaiAppGraph` builds the production graph in the `YabaiApp` package library. The Mac tests exercise it with isolated platform inputs. The phone shell and the visible root remain with line 46 and phase 3.

## 1. Files and dependency edges

| Path under `ios/` | Change |
|---|---|
| `YabaiKit/Package.swift` | Added library product and target `YabaiApp` and test target `YabaiAppTests`. No new package. |
| `YabaiKit/Sources/YabaiApp/YabaiAppConfiguration.swift`, `YabaiAppGraph.swift` | Platform inputs, public entry point, lifetimes and startup. |
| `AppModule.swift`, `AppPreferencesModule.swift`, `AppStateAssembly.swift` in the same folder | Store graph, preferences, state services and use cases. |
| `RemoteSourceContributionsModule.swift`, `KavitaSourceModule.swift`, `GrimmorySourceModule.swift` | Empty defaults, server bindings and ordered projections. |
| `AppReaderModule.swift`, `AppTranslationModule.swift`, `ArchiveDownloadReference.swift` | Reader factories, translation service, Keychain bridge and weak archive reference. |
| `AppCoverLoader.swift`, `AppHostBindings.swift` | ImageIO adapter, library providers and root environment modifier. |
| `YabaiKit/Tests/YabaiAppTests/YabaiAppTests.swift` | Integration tests and isolated platform doubles. |
| `reviews/app-assembly-swift.md` | This report. |

`YabaiApp` imports the existing kit through the following direct edges.

- `CoreModel`, `CoreCommon`, `CoreNetwork`, `CoreDatabase`, `YabaiUI`
- `DataRepository`, `DataLocal`, `DataKavita`, `DataGrimmory`
- `FeatureLibrary`, `FeatureLibraryCovers`, `FeatureLibraryShelves`, `FeatureNavigation`
- `FeatureReaderCore`, `FeatureReaderPreferences`, `FeatureReaderComics`, `FeatureReaderPDF`, `FeatureReaderEPUB`
- `FeatureDownloads`, `FeatureJournal`, `FeatureLists`, `FeatureSettings`, `FeatureTranslation`
- `AppCore`, `AppKavita`, `AppGrimmory`

`YabaiAppTests` depends on `YabaiApp`, `AppCore`, `AppKavita`, `AppGrimmory`, `CoreCommon`, `CoreModel`, `CoreDatabase`, `DataRepository`, `FeatureDownloads`, `FeatureLibrary`, `FeatureLists` and `FeatureSettings`. No other target changed. No existing member was made public. The app supplies the empty `KavitaPageSource: SourceComicPages` conformance. The archive invalidator and scope cancellation flag already have package visibility.

## 2. Kotlin coverage

The following tables cover all 130 declarations in the requested scope, counting `onCreate`, the 12 empty map declarations and repeated names in different modules. Each Kotlin module name denotes the corresponding `.kt` file. The source modules follow the current two-server layout after R. The app binds the existing implementations of injected classes. Only the module portions of `AppListsModule` and `AppLibraryTags` are included. `AppUpdatesModule` is excluded with the APK updater and `MainActivity` is line 46. No requested binding was set aside.

### AppModule

`AppStores.open` creates the storage and service instances. `stateServices` supplies the collaborators of the single `AppViewModel`. Protocol aliases in a row refer to the same backing object.

| Provider | Construction or alias |
|---|---|
| `provideReaderWorkCoordinator` | `ReaderWorkCoordinator` with the graph clock, shared by reader, pending sync, downloads, pages, local warmup and journal visit timing. |
| `provideAppActiveRouteStore`, `provideColdStartLibraryOrderStore`, `provideRemoteItemLocalStateCache` | `AppPreferences.route`, `order` and `localState` with individual startup suites. |
| `provideAppNetworkConnectivityMonitor` | The configured monitor feeds network change observation and the download scheduler. |
| `provideSourceNavigationStateCoordinator`, `provideSettingsStateCoordinator`, `provideLibraryBrowseStateCoordinator` | Each coordinator gets its matching preferences instance inside the navigation, settings or browse controller. |
| `provideDatabase` | `UnifiedReaderDatabaseFactory.create(at:)` opens one GRDB database for the graph. |
| `provideImportedComicArchiveDao`, `provideDownloadQueueDao`, `provideJournalDao`, `provideReadingProgressDao`, `provideReaderSessionStateDao` | Construct the five named DAOs over that database for local documents, queue, journal and reader persistence. |
| `provideAppStartupInitializer` | `AppStartupInitializer` with queue and policy. The existing iOS implementation omits Android legacy migrations. |
| `provideWorkManager`, `provideDownloadWorkScheduler` | The platform equivalent is `TaskDownloadWorkScheduler` with application scope, runner and monitor. |
| `provideDownloadQueueStore` | `DatabaseDownloadQueueStore` with queue DAO and clock. |
| `provideJournalRepository`, `provideJournalRepositoryContract`, `provideJournalEventRecorder` | `RoomJournalRepository` with journal DAO, shared remote catalog DAO and clock supplies all three. |
| `provideJournalReadingSessionRecorder` | `RemoteAwareJournalReadingSessionRecorder(delegate: journal)`. Kotlin marks the other two inputs unused. |
| `provideRemoteJournalPusher` | `RemoteJournalPusherRegistry` over ordered per-source pushers for the shared pending flush use case. |
| `provideDownloadCompletionSideEffects` | Cover backfill first, then `SourceProgressSyncDownloadCompletionSideEffect` with ordered syncs. |
| `provideDownloadedRemoteCoverBackfiller`, `provideDownloadedPdfCoverRenderer` | `DownloadedRemoteCoverCacheBackfiller` with caches, download sources, persistent cover store, access map, `CoreGraphicsDownloadedPdfCoverRenderer`, work coordinator and scope. |
| `provideRemoteDownloadQueueController`, `provideRemoteDownloadWorkerRunner` | Controller uses scheduler, queue store, ordered downloads and clock. Runner uses the same store, downloads and clock plus both effects and `policy.canScheduleDownload`. |
| `provideHttpClient` | One `buildHttpClient()` session for both server API factories and the image loader. |
| `provideSampleCatalogRepository`, `provideRoomRemoteCatalogRepository` | `SampleCatalogRepository` and `DatabaseRemoteCatalogRepository`. The latter uses the shared `RemoteCatalogDao`. |
| `provideRemoteCatalogWriter`, `provideRemoteCatalogReadiness`, `provideRemoteCatalogHydrator`, `provideStartupRemoteCatalogCacheSeeder`, `provideColdStartCatalogSeeder` | `stores.remoteCatalog` supplies writing, readiness, hydration and both seed interfaces. |
| `provideLibraryGridPager`, `provideReadableItemLookup`, `provideLibraryShelvesInputSource`, `provideRemoteLibraryCacheStore` | The same `remoteCatalog` supplies paging, lookup, shelf input and cache operations. |
| `provideLibraryShelvesInputResolver` | `AppLibraryShelvesInputResolver` with that input, shared library assembler and reader store. |
| `provideProgressSyncStore` | `ReaderSessionProgressStoreAdapter` over the reader store, reused by read status and keep-on-device actions. |
| `provideCompositeCatalogRepository`, `provideLibraryRepository`, `provideReadableItemRepository` | `stores.catalog` combines sample and database catalogs for both read contracts. |
| `provideLocalDocumentRepository`, `provideLocalDocumentDataSource`, `provideLocalDocumentHydrator` | `LocalDocumentRepository` with the three directory roots, import DAO, initializer, scope, `sessions.restoreItem`, previews and work coordinator. |
| `provideImportedItemDeletionService` | `DefaultImportedItemDeletionService` with documents and sessions, used by the deletion action. |
| `provideReaderSessionStore`, `provideReaderSessionStoreContract`, `provideReaderSessionHydrator`, `provideStartupReaderSessionCacheSeeder` | `RoomReaderSessionStore` with progress and session DAOs, startup forwarding reference, application write scope and clock. |
| `provideLocalComicPageSource`, `providePersistentComicPagePreviewStore` | `documents.comicPages` and one `PersistentComicPagePreviewStore` under `Caches/comic-page-previews` shared with downloaded and Kavita pages. |
| `provideCompositeComicPageSourceAsComicPageSource`, `provideComicPageSourceCacheController` | `stores.pages` for reading and invalidation. |
| `provideComicsReaderSessionAdapter`, `provideComicReaderProgressStore`, `provideComicReaderPreferencesStore` | `ComicsReaderSessionAdapter` over sessions, direction and mode preferences on the application scope supplies both roles. |

### Other app modules

| Kotlin file and declaration | Graph binding |
|---|---|
| AppCoroutinesModule · `provideAppDispatchers`, `provideApplicationScope` | Swift actor isolation and concurrent kit APIs replace dispatchers. One application `TaskScope` owns shared work. |
| AppPreferencesModule · `provideSourceNavigationPreferencesStore`, `provideSettingsPreferencesStore`, `provideLibraryBrowsePreferencesStore` | Navigation, settings and browse UserDefaults stores each receive their own data and startup suites and the application scope. |
| AppPreferencesModule · `provideComicReadingDirectionPreferencesStore`, `provideComicReaderModePreferencesStore` | Direction and mode UserDefaults stores shared between the comics adapter and owner controllers. |
| ReaderDisplayPreferencesModule · `provideReaderDisplayPreferences` | `ReaderDisplayPreferences` containing the page number and page color stores. |
| AppReaderModule · `provideReaderFactories` | Comics, iOS EPUB, PDF in that order. Journal decorators wrap comic progress and reader sessions with the work coordinator's visit start. All share the reading session recorder. Comics and PDF receive the page number store. EPUB receives the display pair, translation, overlay, fonts and caches. |
| AppTranslationModule · `provideTranslationService` | `AppleTranslationEngine` with the graph's `SwiftUITranslationModelPreparer`, translation preferences, application scope, separate DeepL client and `SecureDeepLKeyStore` over the shared secure storage. |
| AppListsModule · `provideUserListStore`, `provideListPreferencesStore`, `provideServerListStores` | `RoomUserListStore` and `RoomListPreferencesStore` over their respective DAOs. Call line 37's `provideServerListStores(sources:)` on the ordered shelf arrays. |
| AppLibraryTags · `provideLibraryTagChoiceStore` | `DatabaseLibraryTagChoiceStore` over the tag DAO with graph clock. |
| UnifiedReaderApp · `onCreate` | `loadStartupSettingsPreferences` on the settings startup suite supplies `graph.startupTheme` for the shell. |
| EmptyRemoteSourceContributionsModule · `documentReadCaches`, `remoteSources`, `covers`, `coverAccess`, `descriptions`, `comicPages`, `healthChecks`, `downloads`, `progressSyncs`, `journalPushers`, `addressPreferences`, `serverLists` | Twelve empty `SourceType` dictionaries in `RemoteSourceContributions`. Each enabled module contributes only its supported entries. |
| RemoteSourceContributionsModule · `provideSourceRemoteJournalPushers`, `provideRemoteSourceHealthChecks`, `provideRemoteItemDownloadDataSources`, `provideSourceProgressSyncs` | `inSourceOrder` traverses `SourceType.allCases`, skipping absent keys. `orderedSources` supplies the corresponding literal `KeyValuePairs` to the source coordinator. No dictionary iteration order is assumed. |
| RemoteSourceContributionsModule · `provideCompositeComicPageSource` | `CompositeComicPageSource` with local pages, downloaded archive pages, keyed streaming pages and the shared invalidation dispatcher. |

### Server modules

Each column describes the corresponding Kotlin source module and its Swift `addKavita` or `addGrimmory` assembly. Each factory creates the API for the address selected by the existing server code. Each column shares its own credential store and factory across its adapters, the same database and the same app services.

| Provider or map contribution | KavitaSourceModule | GrimmorySourceModule |
|---|---|---|
| Credentials | `provideKavitaCredentialStore` → `KeychainKavitaCredentialStore` | `provideGrimmoryCredentialStore` → `KeychainGrimmoryCredentialStore` |
| API | `provideKavitaApiFactory` → `ClosureKavitaApiFactory` building `KtorKavitaApi` | `provideGrimmoryApiFactory` → `ClosureGrimmoryApiFactory` building `KtorGrimmoryApi` |
| Catalog with remote writer, reader store, journal and clock | `provideKavitaCatalogSyncService` → `KavitaCatalogSyncService` | `provideGrimmoryCatalogSyncService` → `GrimmoryCatalogSyncService` |
| Remote sources with coordinator, credentials and shared policy | `kavita` → `AppKavitaRemoteSource` over `AppKavitaCoordinator` | `grimmory` → `AppGrimmoryRemoteSource` over `AppGrimmoryCoordinator` |
| Health | `provideKavitaRemoteSourceHealthCheck`, `healthCheck` → `KavitaRemoteSourceHealthCheck` | `provideGrimmoryRemoteSourceHealthCheck`, `healthCheck` → `GrimmoryRemoteSourceHealthCheck` |
| Address reset | `provideAddressPreference` → `SourceSessionServerAddressPreference<KavitaStoredSession>` | `provideAddressPreference` → `SourceSessionServerAddressPreference<GrimmoryStoredSession>` |
| Covers with shared resolver | `provideKavitaCoverRepository`, `coverDataSource` → `KavitaCoverRepository` | `provideGrimmoryCoverRepository`, `coverDataSource` → `GrimmoryCoverRepository` |
| Cover account access | `coverAccess` → `KavitaCoverAccess` | `coverAccess` → `GrimmoryCoverAccess` |
| Downloads with persistent files root and shared invalidation dispatcher | `downloadDataSource` → `KavitaContentRepository` | `provideGrimmoryContentRepository`, `provideGrimmoryContentDataSource`, `downloadDataSource` → one `GrimmoryContentRepository` with dispatcher callback |
| Progress with shared reader store | `provideKavitaProgressSyncService`, `progressSync` → `KavitaProgressSyncService` | `provideGrimmoryProgressSyncService`, `progressSync` → `GrimmoryProgressSyncService` |
| Book descriptions | `description` → `KavitaBookDescriptionSource` | `description` → `GrimmoryBookDescriptionSource` |
| Journal with shared repository | `journalPusher` → `KavitaSourceJournalPusher` with `KavitaJournalSessionClientAdapter` | `journalPusher` → `GrimmorySourceJournalPusher` with `GrimmoryJournalSessionClientAdapter` |
| Per-client `RoomServerShelfStore` with shared `ServerListDao` | `provideServerListStores` → `KavitaReadingListClientAdapter` then `KavitaCollectionClientAdapter` | `provideServerListStores` → `GrimmoryMagicShelfClientAdapter` then `GrimmoryShelfClientAdapter` |
| Streaming comics | `provideKavitaPageSource`, `comicPages` → `KavitaPageSource` with policy, scope, preview store and work coordinator | No entry |
| Temporary document cache | No entry | `documentReadCache` → `GrimmoryDocumentReadCache` wrapping `RemoteDocumentReadCache` with caches root and policy |
| Direct Want to read binding | `provideServerWantToRead` → `KavitaWantToReadAdapter` | No entry |

Both address preference callbacks copy the stored session with only `activeBaseUrl` cleared. The source-neutral address coordinator owns when to do that. The required, non-map Want to read parameter gets an inert `NoServerMirror` in configurations without Kavita. It returns no series ID and has no remote effect. Filtering the contributions leaves the kit's static source profiles and navigation defaults intact.

### Platform inputs and real defaults

| `YabaiAppConfiguration` input | Default and use |
|---|---|
| `applicationSupport` | `URL.applicationSupportDirectory`. Create it, open `yabai.sqlite` there and pass the root to downloaded files, local files and persistent covers. |
| `caches` | `URL.cachesDirectory` for temporary reader documents, cover work and palettes, previews, EPUB and archive extractions. |
| `documents` | `URL.documentsDirectory` for local import copies. |
| `fonts` | `Bundle.main.url(forResource: "fonts", withExtension: nil)`. Optional until the shell bundles the seven families. |
| `suiteName` | Identity function over the 15 names below. Tests prefix them with a unique ID per sandbox. |
| `keychainService`, `secureStorage` | Bundle identifier, falling back to `com.example.unifiedreader`. A nil override builds one `KeychainSessionSecureStorage` for both server stores and the DeepL adapter. |
| `configureSession` | Nil keeps CoreNetwork defaults. A supplied function configures a copy of each session configuration. LAN uses 2,000/5,000 ms and DeepL 8,000/15,000 ms connect/socket inputs. CoreNetwork applies the 5 s and 15 s idle intervals and disables cookies and URL caching. There is no separate URLSession connect timer here. |
| `network`, `clock` | `PathAppNetworkConnectivityMonitor()` and `currentEpochMillis`. The clock feeds injectable wall-clock dependencies. Existing kit delay and timeout implementations are unchanged. |
| `servers` | Both `.KAVITA` and `.GRIMMORY`. Either can be omitted. An empty set leaves all maps empty. |

| Preference owner | Suite names |
|---|---|
| Navigation | `unified_reader_source_navigation_preferences`, `unified_reader_source_navigation_startup_preferences` |
| Settings and process theme | `unified_reader_app_preferences`, `unified_reader_startup_preferences` |
| Browse | `unified_reader_library_browse_preferences`, `unified_reader_library_browse_startup_preferences` |
| Comics | `comic_reading_direction_preferences`, `comic_reader_mode_preferences` |
| Display | `reader_page_number_preferences`, `reader_page_color_preferences` |
| Translation | `translation` |
| Route, cold order, availability and sync | `unified_reader_active_route`, `cold_start_library_order`, `remote_item_local_state_cache`, `source_sync_times` |

### Construction, startup and cancellation

1. Retain one `try await YabaiAppGraph(configuration:)` for the process. `AppStores.open` runs off the main actor. It opens the database and reads the startup theme before constructing live preference stores. Existing eager preference and comics adapter collectors receive the application scope during construction. No server API call, queue recovery or explicit owner startup occurs in the providers.
2. Build the reader store with a weak startup forwarding actor. The in-process worker needs progress sync, which needs that store. After creating the runner, scheduler and queue, bind the forwarder to the single strongly owned `AppStartupInitializer` before exposing the graph. The listener retained by the archive invalidation dispatcher also needs to look up downloads. `ArchiveDownloadReference` borrows the graph-owned repository weakly on that edge to avoid retaining the dispatcher in a cycle.
3. On the main actor build the translation presenter, factories, toasts, state services and initial state, lists and tag owners. Link cancellation of the application scope to the dedicated owner scope immediately so even a first-frame paging window is covered. `owner.onCleared()` only ends owner work. `graph.cancel()` and graph teardown cancel both scopes. Teardown also invalidates both HTTP sessions.
4. Await `graph.start()` before presenting readers. Concurrent callers share the archive cleanup task. It changes the generation and calls the codec's locked, best-effort deletion of `comic-archives-solid`. A second guard after the await prevents duplicate launches.
5. Launch `remoteCatalog.observeCatalog()`, `lists.observeLists()`, `tags.observeSortings()` and `startup.initialize()` on the application scope in that order. This specifies launch order. Tasks can finish in any order. The initializer serializes recovery and calls `ensureScheduled` with the existing connectivity rule.
6. Call `owner.start()` once. Line 38 registers configured checks, initializes sources, restores settings, browse and cold state, and arranges the first progress seed. It wires direction and mode, stored sessions, reachability and queued downloads, probe errors, dirty progress and pending summaries, network changes, retry after hydration, catalog snapshots, downloads and journal state. It then starts cold capture, hydration and grid rebuild. Hydration awaits the same initializer before remote, local and reader hydration run concurrently. No duplicate pending observer is launched. The full journal and translation model work remain demand-driven.

### Earlier handoffs

| Lines or report | Filled here |
|---|---|
| Core, network, database, 12–16, 19–24 | One scope for application work, GRDB DAOs, platform preferences and secure storage, both API factories, address preferences, catalog observation, queue store, scheduler, worker and completion effects. |
| 25–30 · journal, local files, reader persistence and state | Shared journal recording, import restoration, session write scope, initial state and hydrator, state publication inputs and toast instance. |
| 31–33 · covers, navigation and library | Shared cover resolver, persistent store, visible registry, controller and preloader. Tag DAO and owner, route and order stores, navigation, settings, browse, snapshots, recompute and shelves. `LibraryGridPagingCache` already adapts the repository source/config in AppCore. It gets the owner scope and remote pager. |
| 34–36 · pending sync, lifecycle and actions | Shared progress registry, pushers, auto-flush policy, retry, pending coordinator, policy, health probes, network change handling, source controllers, work coordinator, previews, dispatcher and archive sources. `ReadableAccessResolver`, `RemoteReaderContentPreparer` and `CompositeComicPageSource` retain access decisions. The PDF and EPUB URL provider invokes local lookup, first supporting stored download, then keyed read cache in Kotlin order. |
| 37 · app-lists | User and preference DAOs, ordered server shelves, mirror and one `AppListsViewModel`. Its five observations run together. The graph exposes `lists` beside `owner`, which supplies `ListLibraryActions`. |
| 38 · app-state-owner | `AppStateAssembly.swift` builds all `AppStateServices` collaborators. The initial factory owns the navigation, route and recompute instances used throughout. The graph shares probes, policy, pager, reader stores, toasts and work coordinator and owns the startup entry point. |
| R, 39–41 and Grimmory round 1 | Server tables above implement the two wiring reports, including direct Want to read and the separate Grimmory cache. No removed-server binding. |
| 18, 50–53, 57 · readers and translation | Shared display preferences, journal decorators, translation suite, Keychain bridge, Apple engine and presenter, EPUB overlay and optional font directory. `View.yabaiAppServices` installs the presenter once when applied to the root. |
| 54 · library screens | The same modifier installs the image loader and palette cache. `graph.bindLibraryProviders(to:)` supplies cover URL, prefetch key, visible callback, paged badges and source-specific alphabet. Pass `owner.libraryGridPagingData` into the paged screen at creation. |

## 3. Tests

The specified wiring files have **0 Kotlin tests, 0 ported and 0 skipped**. This slice adds nine Swift Testing tests, including a four-case parameterized test. These are integration checks of the assembled instances. There is no new Kotlin logic module or fixture producer.

Every sandbox uses a unique temporary directory and real GRDB file, isolated defaults, an in-memory secure store, a fixed millisecond clock, a disconnected path monitor and a URL protocol that fails the test on any request. Tests cancel the application scope and wait for both tracked task counts to reach zero.

| Test | Evidence |
|---|---|
| `buildsOfflineAndSharesSingletons` | Database and 15 suites, session configurations, initial inactivity, shared reader, pages, adapter, pager, policy, health checks, work, lists, route, journal, toast identity and factory order. |
| `sourceBindings` | Both servers, each alone and neither. All 12 maps, ordered projections, source-specific entries, shelf order, startup and hydration. |
| `emptyLibraryAndApplicationCancellation` | First Library state with Kavita selected, four sample headings, no items, known empty local state and system theme. Concurrent starts yield one monitor subscription. Checks hydration and live policy, list and catalog changes through the shared graph. Cancelling stops updates and a second start cannot revive them. |
| `storedSessionAndIndependentGraphs` | A saved Kavita session and graphite theme appear in just one of two graphs. Owners, stores and lifetimes are independent. |
| `startupRecoversInterruptedDownloadsAndInvalidatesSolidArchives` | A real persisted Canceling entry becomes Canceled at the injected time. A stale extraction marker is removed at startup. |
| `readerAndLibraryProvidersUseSharedStores` | DeepL key, stored Kavita PDF lookup, first-frame grid refresh, badges, alphabet and cancellation before owner startup. |
| `bookReaderPrefersDownloadsThenFallsBackToGrimmoryCacheOffline` | Missing file, cached EPUB, stored copy taking precedence and cache restored after deleting the stored copy. |
| `coverLoaderDecodesLocalImageAndPalettePixels` | Generated local PNG, decoded dimensions, fill sizing and ARGB pixels. |
| `releasingGraphDropsDownloadAndReaderDependencies` | Weak references to the actual Kavita download repository and work coordinator clear after start, cancellation and release. This test exposed the original dispatcher retention cycle. |

## 4. Deviations, questions and remaining work

- **Background downloads remain open.** In-process tasks can freeze or stop when iOS suspends the process. Recovery keeps completed files and reschedules outstanding work. A background URLSession would require file-backed transfers in the two server clients, durable queue-entry/task identifiers, delegate handling on relaunch, authorization and failover handling, cancellation and progress reconciliation, and delivery of file moves and completion effects exactly once.
- **Solid RAR cache decision.** Invalidate and clear on each process start. This handles termination between invalidation and deletion at the cost of extracting even valid cached archives again. It affects disposable extractions only.
- **Platform equivalence.** ImageIO and Core Graphics supply oriented fill thumbnails and straight ARGB palette samples. Exact resampling and color management can differ from Coil. The small local PNG test does not measure phone rendering. CoreNetwork's connect-timeout limitation is described above. No new reader access rule was needed.
- **iOS-only APIs.** The `#if os(iOS)` branch imports `FeatureReaderEPUB` and calls its Readium-backed `epubReaderFactory` with `ReaderTranslationOverlay` wrapped in `AnyView`. The existing kit supplies the cross-platform PDF factory and Core Graphics cover renderer. No direct UIKit or PDFKit call was added. The iOS branch, real Keychain, live servers, Apple model installation, background suspension and on-device reader behavior were not exercised on the Mac.
- **Line 46.** Apply `.yabaiAppServices(graph)` once high in the visible root. Use `.unifiedReaderTheme(graph.startupTheme)` for the first frame and follow `graph.owner.uiState.themeMode` for live settings. Retain the graph across scene changes. Wire Compact navigation, source menus, library window and callbacks, cover generation and tag environment, reader presentation, list routes and effects, journal subscription, downloads sheet, settings, toasts, scene and memory events. Port the scaffold sync-settings projection to FeatureSettings and the deferred SourceListOrderTest case 3. Leave demand-driven translation startup with the settings and reader callers.
- **Shell and phase 3.** Create the thin Xcode target, `@main` and process bootstrap. Bundle `feature/reader-epub/src/main/assets/fonts/` as a directory named `fonts` preserving all seven family subdirectories. Without it Readium uses its built-ins. Configure `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`, orientation and signing in the app project. Run the simulator build and phone checks. No change to Android, design files, the port plan or signing was made.

## 5. Commands and final output

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests` returned 0. No warning came from either new target. ZIPFoundation's existing manifest emitted a watchOS v4 deprecation warning. The build used the offline checkout. No other target was edited, and the full suite was excluded as requested.

```text
✔ Test startupRecoversInterruptedDownloadsAndInvalidatesSolidArchives() passed after 0.269 seconds.
✔ Test emptyLibraryAndApplicationCancellation() passed after 0.288 seconds.
✔ Suite YabaiAppTests passed after 0.288 seconds.
✔ Test run with 9 tests in 1 suite passed after 0.288 seconds.
```

`git diff --check` returned 0 with no output. A local Python check counted Kotlin function names in the specified modules and compared their multiplicities with the report, including both server tables. Its final line was `130 Kotlin declarations. Missing from report: {}`. The provider mapping itself was checked by reading the Kotlin and Swift files.

## 6. Suggested IOS_PORT_PLAN.md entry

Mark queue line 45 implemented, pending review. The new YabaiApp library assembles both server modules and all empty map defaults, singleton stores, AppStateServices, owners, reader factories, translation and cover providers. Record the single application lifetime with linked owner cancellation and the decision to invalidate and clear solid RAR extractions on startup. Keep background transfers open. Nine offline Mac tests pass. Leave the root, shell, font bundle, app configuration and iOS validation to line 46 and phase 3.
