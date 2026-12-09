# Server source refactor plan

Live handoff for making servers pluggable, so that BookOrbit can be added beside Kavita, Stump and Grimmory, and a
server can later be removed by deleting its module. A fresh session reads this file first and continues from
"Status".

Branch: `claude/source-refactor`, cut from `main` at `0f474ad9` (Release 0.47.0). Not pushed, not merged: the user
decides the merge.

## Decisions (by the user, 2026-12-09)

- Refactor now, not after the iOS port. The iOS port holds queue lines 30, 31, 33, 35, 36, 38, 39-43 and 45 in
  `IOS_PORT_PLAN.md` (on `ios-port`) until this work lands. This branch never touches `ios/`.
- Grimmory stays; BookOrbit is added beside it.
- Scope of this round: steps 1 to 3 below, plus the unknown-`SourceType` guard. Steps 4 and 5 wait until the user
  has seen 1 to 3.
- Step 3's home: new Android modules `source:core` plus `source:kavita`, `source:grimmory`, `source:stump`, not
  the `data:*` modules. `data:kavita`, `data:grimmory`, `data:stump` stay pure JVM API clients (the iOS
  `DataKavita`, `DataGrimmory`, `DataStump` ports and their Kotlin fixture writers rest on that). This mirrors the
  iOS split: `DataRepository` / `AppCore` / `AppKavita`, `AppGrimmory`, `AppStump`.
- Every step changes no behaviour. Each step ends with the full suite plus `detekt lintDebug` green and its own
  commit.

## Target layout

| Layer | Android module | iOS counterpart | Holds |
|---|---|---|---|
| API clients | `data:kavita`, `data:grimmory`, `data:stump` (unchanged) | `DataKavita`, `DataGrimmory`, `DataStump` | DTOs, HTTP, mapping |
| Shared server access | `data:repository` | `DataRepository` (line 22) | stored sessions and session stores, address failover, token renewal, URL validation, connectivity policy, shared cache-name helpers |
| Server contract | `source:core` (new) | `AppCore` (line 28) | `RemoteSource`, `SourceCapability`, the sync requests, preparations and results, the shared connect and refresh helpers |
| One server each | `source:kavita`, `source:grimmory`, `source:stump` (new) | `AppKavita`, `AppGrimmory`, `AppStump` (lines 39-42) | the server's coordinator, catalog sync, progress sync, content, covers, credentials, descriptions, list and journal adapters, health check, and its `RemoteSource` implementation |
| Wiring | `app` | app target | one generic connection controller driven by `RemoteSource`, the Hilt map, state |

A module may depend only on modules above it in this table, plus `core:*` and the `feature:*` modules it already
uses through the moved code.

## The contract (step 1)

- `RemoteSource`: one per server, non-generic at the surface so Hilt can collect them. Says which `SourceType` it
  is, its `SourceCapability` set, its stored-session flow, and the server-specific half of connect and sync
  (prepare connect, prepare refresh, refreshed connection state, execute connect, execute sync, start progress,
  messages) that today lives in the three `App…RemoteSourceController` subclasses.
- `SourceCapability`: what a server can do, so later code asks for a capability instead of naming a server.
  Declared per server to match today's behaviour and pinned by a test. Not consumed by anything in this round
  except where step 1 needs it.
- Hilt: each server binds its `RemoteSource` `@IntoMap` under a `SourceType` key. `app` reads
  `Map<SourceType, RemoteSource>`; `AppRemoteSourcesCoordinator` loops or looks up instead of naming three
  controllers.

## Steps

1. **Contract.** Create `source:core` with the contract and the sync contract types it needs; turn the three
   controller subclasses into `RemoteSource` implementations driven by one generic controller in `app`; collect
   them with Hilt. Public `onKavita…`/`onStump…`/`onGrimmory…` entry points stay as thin delegation until step 2.
2. **Keyed state.** `AppUiState.kavitaConnection`, `stumpConnection`, `grimmoryConnection` become one
   `Map<SourceType, RemoteSourceConnectionUiState>` (with a lookup helper); the per-server form events become keyed
   ones (`onServerDisplayNameChanged(source, value)` and so on); the `when` blocks in
   `RemoteSourceConnectionController` that pick a named field go away.
3. **Move**, in four commits:
   - 3a. The shared pieces the server classes use move down first, following the iOS plan's "Contract owners"
     table (`IOS_PORT_PLAN.md` on `ios-port`, section "The `app` split"): shared server access (encrypted session
     and credential stores, the credential cipher now in `GrimmoryCredentialStore.kt` but used by all three, address
     failover, token renewal, URL validation, connectivity policy, shared cache-name helpers) to `data:repository`;
     the contracts a server implements or calls (coordinator support, cover data source and the shared cover
     repository base, the progress-push and download contracts) to `source:core`; the remote comic page source to
     `feature:reader-comics` and the description source contract to `feature:library`, if their dependencies allow.
     No server file moves in 3a.
   - 3b. Stump's classes to `source:stump` (smallest; proves the pattern, including its Hilt module).
   - 3c. Grimmory's to `source:grimmory`.
   - 3d. Kavita's to `source:kavita`.
- **Guard.** `RemoteCatalogEntityMappers.kt` maps an unknown stored source type to `KAVITA`
  (`enumValueOfOrDefault(defaultValue = SourceType.KAVITA)`). A build that meets a source type it does not know (a
  downgrade after BookOrbit) must not show those rows as Kavita books.
4. *(later, not this round)* Replace the remaining `when (sourceType)` blocks module by module with capability or
   map lookups.
5. *(later, not this round)* `source:bookorbit` with `data:bookorbit`.

## How the work is run

Codex writes the Kotlin from short briefs (`codex exec`, see the iOS plan for the command); Claude reviews the
diff, runs Gradle (Codex's sandbox cannot) and commits. No Claude subagents. Build environment:
`JAVA_HOME=/opt/homebrew/opt/openjdk@21`, `ANDROID_HOME=/opt/homebrew/share/android-commandlinetools`.

## Status

**2026-12-09, step 3c (Grimmory): done.** `source:grimmory` holds Grimmory; 1,971 tests, 0 failures (50 now run
in `source:grimmory`); `detekt lintDebug` pass; 23 detekt findings moved with their files, totals unchanged.
Next: 3d (Kavita).

**2026-12-09, step 3b (Stump): done.** `source:stump` holds Stump; 1,971 tests, 0 failures (31 now run in
`source:stump`); `detekt lintDebug` pass; the three Stump lint findings moved with their file. Next: 3c (Grimmory).

**2026-12-09, step 3a (shared pieces down): done.** 26 files moved with `git mv`, 11 split out; 1,971 tests, 0
failures (moved tests counted once); `detekt lintDebug` pass; baseline totals unchanged (detekt 1,599, lint 154
findings, only moved with their files). Codex's sandbox cannot write the git index, so it hands over a patch plus an
apply script (`git apply` + `git mv`); Claude reads the script, then applies it. Next: 3b (Stump).

**2026-12-09, step 2 (keyed state): done.** 1,971 tests (10 new), 0 failures; `detekt lintDebug` pass.
`AppViewModel.kt` 1,150 → 1,039 lines, `AppRemoteSourcesCoordinator.kt` 193 → 99. Next: step 3 (move).

**2026-12-09, step 1 (contract): done.** Codex wrote it, Claude reviewed the diff against the old controllers.
`:app:assembleDebug`, `testDebugUnitTest` plus the five JVM `test` tasks (1,961 tests, 0 failures: the 1,945 of the
baseline plus 16 new) and `detekt lintDebug` pass.

Baseline before any change: `:app:assembleDebug` builds; 1,945 tests, 0 failures.

Local build trap: after a class moves from `app` to another module, `:app:kspDebugUnitTestKotlin` can fail with a
KSP "Error while resolving FirRegularClassImpl" caused by `FileNotFoundException …classes.jar!/…/<Moved>.class`.
It is a stale incremental cache, not a code error: delete `app/build/kspCaches` and `app/build/generated/ksp`.

## For the iOS port: files moved or renamed, signatures changed

Filled in per step. Each entry: old path → new path, and every public or internal signature that changed.

### Step 1 (contract)

What it is: `source:core` holds `RemoteSource` (non-generic; Hilt map value), `TypedRemoteSource<Request, Session>`
(each server's typed base; binds the typed preparation to its execution, no casts), `RemoteSourcePreparation`
(`Invalid`, `MissingSession`, `Ready` with `request`, `activeConnection`, `executeConnect`, `executeSync`),
`SourceCapability` and the map key `RemoteSourceKey(SourceType)`. `app` has one concrete
`RemoteSourceConnectionController` built per source by `RemoteSourceConnectionControllerFactory`; the form events
live in `RemoteSourceConnectionForm`. `RemoteSourcesModule` binds the three sources `@IntoMap`.

Capabilities (pinned by `RemoteSourcesContractTest`): all three `BOOK_DESCRIPTIONS`, `PROGRESS_SYNC`; Kavita and
Stump `LIBRARY_LIST`, `COMIC_PAGE_STREAMING`; Kavita and Grimmory `FAST_SYNC`, `JOURNAL_SESSION_PUSH`; Kavita only
`SERVER_COLLECTIONS`, `READING_LISTS`, `WANT_TO_READ`; Grimmory only `SERVER_SHELVES`, `SMART_SHELVES`.
`LIBRARY_LIST` is the only one read so far (it switches on the library-list cache the Kavita and Stump controllers
were given before).

Per-server policy now on the contract: `libraryRefreshAction` (Kavita and Grimmory refresh in place with
`FastSync`, Stump with `Sync`), `seriesToCloseOnSync` (Kavita closes the Kavita series, Stump closes both, Grimmory
none: the old `withoutOpenSeries` overrides), `progressAfter` (Stump overrides), `syncingMessage` and
`missingSessionMessage` (Kavita's fast-sync wording).

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `T` = `app/src/test/java/com/example/unifiedreader/`,
`S` = `source/core/src/main/java/com/example/unifiedreader/`, `D` = `data/repository/src/main/kotlin/com/example/unifiedreader/`.
Every moved file keeps package `com.example.unifiedreader`.

Moved or renamed:

- `A/SourceSyncResults.kt` → `S/SourceSyncResults.kt`
- `A/SourceSessionContracts.kt` → `D/SourceSessionContracts.kt`
- `A/AppKavitaRemoteSourceController.kt` → `A/AppKavitaRemoteSource.kt` (now `AppKavitaRemoteSource : TypedRemoteSource`)
- `A/AppStumpRemoteSourceController.kt` → `A/AppStumpRemoteSource.kt`
- `A/AppGrimmoryRemoteSourceController.kt` → `A/AppGrimmoryRemoteSource.kt`

New: `source/core/build.gradle.kts`, `source/core/lint-baseline.xml` (empty form), `S/RemoteSource.kt`,
`S/RemoteSourceKey.kt`, `S/RemoteSourcePreparation.kt`, `S/SourceCapability.kt`, `S/TypedRemoteSource.kt`,
`source/core/src/test/.../TypedRemoteSourceTest.kt`, `A/RemoteSourceConnectionControllerFactory.kt`,
`A/RemoteSourceConnectionForm.kt`, `A/RemoteSourceLibraryLists.kt` (extracted unchanged from the controller file),
`A/RemoteSourcesModule.kt`, `T/RemoteSourceConnectionControllerTest.kt`, `T/RemoteSourceConnectionLifecycleTest.kt`,
`T/RemoteSourceTestFixture.kt`, `T/RemoteSourcesContractTest.kt`.

Changed: `settings.gradle.kts`, `app/build.gradle.kts`, `A/AppRemoteSourcesCoordinator.kt`,
`A/RemoteSourceConnectionController.kt`, `app/src/sharedTest/.../AppViewModelTestSupport.kt`.

Signatures:

- `AppRemoteSourcesCoordinator` constructor: `Map<SourceType, @JvmSuppressWildcards RemoteSource>` and
  `RemoteSourceConnectionControllerFactory` instead of the three controllers. Every public method keeps its
  signature (one-line delegation until step 2).
- `RemoteSourceConnectionController<Request, Session>` (abstract, generic) → `RemoteSourceConnectionController`
  (concrete, non-generic), constructor `(RemoteSource, RemoteCoverController, SourceSyncTimeStore,
  RemoteSourceLibraryLists)`; `refresh(…, inPlace)` and `fastRefresh(…, preserveLibraryContext)` now live on it;
  `sync` is private. Its five form methods (`onDisplayNameChanged`, `onBaseUrlChanged`, `onBackupBaseUrlChanged`,
  `onUsernameChanged`, `onPasswordChanged`) moved to `RemoteSourceConnectionForm`, same parameters.
- The abstract members `prepareConnect`, `prepareRefresh`, `executeConnect`, `executeSync` moved to the contract;
  typed hooks are `prepareConnectRequest`, `prepareRefreshRequest`, `executeConnectRequest`, `executeSyncRequest`
  on `TypedRemoteSource`. `withoutOpenSeries` → `seriesToCloseOnSync`.
- Each `App…RemoteSource` constructor takes only its coordinator and credential store.
- `internal` → public, otherwise unchanged: `SourceSyncProgress`, `SourceSyncPreparation`,
  `SourceSyncExecutionResult`, `SourceConnectExecutionResult`; `SourceSessionStore<T>.activeSessionFor(ReadableItem)`,
  `StoredSourceSession.matchesServerIdentity(String, String?, String)`, `configuredBaseUrlCandidates()`,
  `baseUrlCandidates()`, `List<ReadableItem>.forSource(SourceType)`.


### Step 2 (keyed state)

`AppUiState`'s `kavitaConnection`, `stumpConnection`, `grimmoryConnection` → one
`connections: Map<SourceType, RemoteSourceConnectionUiState>` (default: one entry per remote source, built as the old
defaults). New internal helpers in `A/AppConnectionState.kt`: `AppUiState.connection(source)` (entry or the
source's default), `AppUiState.withConnection(source, connection)` (no-op for `LOCAL`),
`AppUiState.orderedRemoteConnections()` (Kavita, Stump, Grimmory, by `SourceType.entries`).

Display orders are unchanged and now written out where they differ from that: Settings lists Kavita, Grimmory, Stump
(`SourceStartRoute.kt`, `rememberSourceSettingsEntries`); smart lists offer Grimmory, Kavita, Stump, then this
device (`ListsRoute.kt`, `smartListSources`); the rail and drawer follow `serverSessions` (Kavita, Stump, Grimmory,
then the user's saved order). Step 4 should decide where a display order lives (the contract, or one list in `app`).

Keyed methods, same in `AppViewModel` and `AppRemoteSourcesCoordinator`, each with `source: SourceType` added first
and every other parameter unchanged (`{X}` = Kavita, Stump, Grimmory):

| Old | New |
|---|---|
| `on{X}DisplayNameChanged` | `onServerDisplayNameChanged(source, …)` |
| `on{X}BaseUrlChanged` | `onServerBaseUrlChanged(source, …)` |
| `on{X}BackupBaseUrlChanged` | `onServerBackupBaseUrlChanged(source, …)` |
| `on{X}UsernameChanged` | `onServerUsernameChanged(source, …)` |
| `on{X}PasswordChanged` | `onServerPasswordChanged(source, …)` |
| `connect{X}Server` | `connectServer(source, …)` |
| `refresh{X}Library` | `refreshServerLibrary(source, …)` (Settings' full sync) |
| `fastSyncKavitaLibrary` | `fastSyncServerLibrary(source, …)` |

`AppUiState`'s constructor and `copy` lose the three parameters and gain `connections`. Nothing about connections is
persisted from `AppUiState`; the encrypted per-server stores are untouched. No `feature:*` API changed: `app` call
sites adapt (`{ viewModel.onServerBaseUrlChanged(SourceType.KAVITA, it) }`).

Files: new `A/AppConnectionState.kt`, `T/AppConnectionStateTest.kt`, `T/RemoteSourceConnectionFormTest.kt`; changed
`A/AppCoverPreloadController.kt`, `A/AppLibraryRefreshState.kt`, `A/AppNavigationStateBridge.kt`,
`A/AppRemoteSourcesCoordinator.kt`, `A/AppUiState.kt`, `A/AppViewModel.kt`, `A/LibraryRoute.kt`, `A/ListsRoute.kt`,
`A/RemoteSourceConnectionForm.kt`, `A/SourceStartRoute.kt`, `A/UnifiedReaderScaffold.kt` and five test files. Nothing
moved or renamed.

### Step 3a (shared pieces down)

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `D` = `data/repository/src/main/kotlin/com/example/unifiedreader/`,
`S` = `source/core/src/main/java/com/example/unifiedreader/`, `C` = `feature/reader-comics/src/main/java/com/example/unifiedreader/`,
`L` = `feature/library/src/main/java/com/example/unifiedreader/`. Packages unchanged.

Whole files moved:

| Old → new | Why there |
|---|---|
| `A/EncryptedCredentialStore.kt` → `D/` | shared credential persistence |
| `A/EncryptedSourceSessionStore.kt` → `D/` | shared encrypted session store |
| `A/RemoteAccessSessionSupport.kt` → `D/` | token renewal, authenticated requests |
| `A/RemoteServerAddressFailover.kt` → `D/` | address failover |
| `A/TokenRefresh.kt` → `D/` | token renewal |
| `A/RemoteSourceConnectivityPolicy.kt` → `D/` | connectivity policy |
| `A/ServerBaseUrlValidation.kt` → `D/` | URL validation |
| `A/DownloadedRemoteComicCacheInvalidationDispatcher.kt` → `S/` | download and reader integration |
| `A/RemoteCoordinatorSupport.kt` → `S/` | coordination contracts |
| `A/RemoteCoverDataSource.kt` → `S/` | server cover contract |
| `A/SourceCoverRepository.kt` → `S/` | shared cover repository base |
| `A/RemoteCoverVariants.kt` → `S/` | library-to-covers adapter |
| `A/PendingProgressPush.kt` → `S/` | progress-push contract |
| `A/ProgressPushPlan.kt` → `S/` | progress-push execution |
| `A/RemoteDocumentDownloadRepository.kt` → `S/` | shared download base |
| `A/ReaderSessionProgressStoreAdapter.kt` → `S/` | reader and progress integration |
| `A/RemoteComicPageSource.kt` → `C/` | remote page-source base (as iOS line 26) |
| `A/ComicPageMemoryCaches.kt` → `C/` | needed by the page-source base |
| `A/ComicPagePrefetchJobs.kt` → `C/` | needed by the page-source base |

Split (new file ← declarations taken from):

| New file | From |
|---|---|
| `D/GrimmoryCredentialCipher.kt` | `GrimmoryCredentialCipher`, `AndroidKeystoreGrimmoryCredentialCipher` from `A/GrimmoryCredentialStore.kt` (used by all three servers; names, key alias, algorithm and format unchanged) |
| `D/RemoteCacheNames.kt` | the shared helpers of `A/GrimmoryCacheHelpers.kt` and the naming helpers of `A/SourceCoverRepository.kt` |
| `S/ReaderProgressEntityCodec.kt` | the progress conversions of `A/ReaderSessionEntityCodec.kt` |
| `S/RemoteSourceConnectionSupport.kt` | `withStoredSession` from `A/AppViewModelSupport.kt` |
| `S/RemoteSourceErrorMessage.kt` | `userFacingMessage` from `A/AppViewModelSupport.kt` |
| `S/ProgressPushWarningMessage.kt` | `progressPushWarningMessage` from `A/AppProgressSyncNoticeController.kt` |
| `C/ReaderMemoryTrimRequest.kt` | three value types from `A/ReaderMemoryTrim.kt` |
| `L/RemoteBookDescriptionSource.kt` | `FetchedDescription`, `RemoteBookDescriptionSource` from `A/BookDescriptionRepository.kt` (the repository stays in `app`) |
| `A/KavitaSessionConversions.kt`, `A/StumpSessionConversions.kt`, `A/GrimmorySessionConversions.kt` | the three `toStoredSession` functions from `A/AppViewModelSupport.kt` (move with their servers in 3b-3d) |

Tests moved unchanged from `app/src/test/…`: `RemoteAccessSessionSupportTest`, `RemoteServerAddressFailoverTest`,
`RemoteSourceConnectivityPolicyTest`, `EncryptedSourceSessionStoreTest` → `data:repository`;
`RemoteCoordinatorSupportTest`, `RemoteDocumentDownloadRepositoryTest` → `source:core`; `ComicPagePrefetchJobsTest` →
`feature:reader-comics`.

Visibility, names and signatures otherwise unchanged:

- `internal` → public: `StoredSessionFields`, `EncryptedCredentialStore`, `Context.credentialPreferences`,
  `AccessTokenStoredSession`, `AccessTokenSessionRequestRunner`, `GrimmoryCredentialCipher`,
  `AndroidKeystoreGrimmoryCredentialCipher`, `RemoteServerAddressResult`, `runWithServerAddressFailover`,
  `runWithStoredSessionAddressFailover`, `isRemoteServerAddressRetryableFailure`, `rethrowIfServerAddressUnreachable`,
  both URL-rewrite functions, `TokenRefreshResult`, `TokenRenewal`, `RefreshingTokens`, `runWithTokenRefresh`,
  `TokenRenewal.run`, `HTTP_WARNING_MESSAGE`, `normalizeServerBaseUrl`, `validateServerBaseUrl`,
  `ServerBaseUrlValidation`, `String.toSafeFileSegment`, `ReadableItem.coverIdentityFileSegment()`,
  `remoteCacheFileName`, `remoteLegacyCacheFileNames`, `RemoteConnectionInput`, `RemoteConnectionInputPreparation`,
  `StoredSessionRefreshInputPreparation`, the backup-address overloads of `refreshedRemoteConnectionState`,
  `prepareRemoteConnectInput`, `persistRemoteSession`, `prepareRemoteRefreshInput`, `connectionSuccessMessage`,
  `LibraryCoverImageVariant.toCoverAssetVariant`, `PendingProgressPush`, `ReaderProgressSnapshot.newerServerCopy`,
  `ProgressPushPlan`, `pushDirtyProgress`, `ReadingProgressEntity.toSnapshot`, `ReaderProgressSnapshot.toEntity`,
  `RemoteSourceConnectionUiState.withStoredSession`, `Throwable.userFacingMessage`, `progressPushWarningMessage`,
  `ComicPageMemoryCaches`, `ComicPagePrefetchJobs`.
- `SourceCoverRepository`'s constructor and its abstract `coverCacheFileName`, `legacyCoverCacheFileNames`,
  `downloadCover`: `internal` → `protected`.
- `AccessTokenSessionRequestRunner.isUnauthorized`, `renewEarlyIfDue`, `refreshSessionAfterUnauthorized`: private →
  `@PublishedApi internal` (the public inline `run` needs them).

New module dependencies: `data:repository` → `core:network`; `feature:reader-comics` → `data:repository`;
`source:core` → `core:database`, `feature:library`, `feature:library-covers`, `feature:reader-core`,
`feature:reader-comics`, `feature:downloads` (as the iOS `AppCore` sits above the features). Test-only:
Robolectric and androidx test core for `data:repository` and `source:core`.

Still in `app` on purpose: `BookDescriptionRepository` (injects the concrete servers' description sources), the app
state helpers, notices, the Android memory-trim policy, the reader-session preference conversions.

### Step 3b (Stump)

New module `source:stump` (`com.example.unifiedreader.source.stump`), Android library with the new
`yabai.android.hilt` convention plugin (`build-logic/convention/.../AndroidHiltConventionPlugin.kt`: applies KSP and
Hilt; registered in `build-logic/convention/build.gradle.kts` and `gradle/libs.versions.toml`). Depends on
`source:core`, `data:stump`, `data:repository`, `core:common`, `core:model`, `feature:library-covers`,
`feature:reader-core`, `feature:reader-comics`, `feature:settings`. Only `app` depends on it.

Moved byte for byte from `app/src/main/java/com/example/unifiedreader/` to
`source/stump/src/main/java/com/example/unifiedreader/` (package unchanged): `AppStumpCoordinator.kt`,
`AppStumpRemoteSource.kt`, `SharedPreferencesStumpCredentialStore.kt`, `StumpAuthHelpers.kt`,
`StumpCatalogSyncService.kt`, `StumpContentRepository.kt`, `StumpCoverRepository.kt`, `StumpPageSource.kt`,
`StumpProgressSyncDiagnostics.kt`, `StumpProgressSyncService.kt`, `StumpProgressSyncSupport.kt`,
`StumpSessionContracts.kt`, `StumpSessionConversions.kt`.

Split from `A/RemoteSourceConnectivityStartupCoordinator.kt`: `StumpRemoteSourceHealthCheck` →
`source/stump/…/StumpRemoteSourceHealthCheck.kt`; `RemoteSourceHealthCheck`, `RemoteSourceHealthCheckResult`,
`RemoteSourceConnectivityProbeResult` → `source/core/…/RemoteSourceHealthCheck.kt` (unchanged).

Hilt: new `StumpSourceModule` (`SingletonComponent`) holds the six former `AppModule.provideStump…` providers
(same parameters, returns, scopes), a new `provideStumpRemoteSourceHealthCheck(StumpApiFactory,
StumpCredentialStore)`, and the `@IntoMap @RemoteSourceKey(SourceType.STUMP)` binding that was in
`RemoteSourcesModule`. `AppModule.provideRemoteSourceHealthChecks` now takes `stumpHealthCheck:
StumpRemoteSourceHealthCheck` instead of `stumpApiFactory` and `stumpCredentialStore`. Providers that combine
servers (health-check, download-source and progress-sync lists, the composite page source,
`BookDescriptionRepository`) stay in `app`. No declaration changed name, signature or visibility.

Tests moved to `source/stump/src/test/…`: `AppStumpCoordinatorTest`, `StumpAuthHelpersTest`,
`StumpCatalogSyncServiceTest`, `StumpCoverRepositoryTest`, `StumpCredentialStoreTest`, `StumpPageSourceTest`,
`StumpProgressSyncSupportTest` (31 cases); new `StumpTestSupport.kt` copies `FakeStumpCatalogSyncer`,
`FakeStumpCredentialStore` and `sampleItem` (the originals stay for `app` tests). `RemoteSourcesContractTest` now
reads the server bindings from every module that has them.

### Step 3c (Grimmory)

New Android library `source:grimmory`, namespace `com.example.unifiedreader.source.grimmory`, using
`yabai.android.library` and `yabai.android.hilt`, following `source:stump`. Only `app` depends on it.

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `G` =
`source/grimmory/src/main/java/com/example/unifiedreader/`; test files move between the corresponding
`src/test/java/com/example/unifiedreader/` directories. All Kotlin packages remain `com.example.unifiedreader`.

Whole files moved `A/<name>` → `G/<name>`:

- `AppGrimmoryCoordinator.kt`, `AppGrimmoryRemoteSource.kt`, `GrimmoryAuthHelpers.kt`,
  `GrimmoryBookDescriptionSource.kt`, `GrimmoryCacheHelpers.kt`, `GrimmoryCatalogSyncService.kt`,
  `GrimmoryCatalogSyncUploads.kt`, `GrimmoryContentRepository.kt`, `GrimmoryCoverRepository.kt`,
  `GrimmoryCredentialStore.kt`, `GrimmoryJournalSessionClientAdapter.kt`, `GrimmoryMagicShelfClientAdapter.kt`,
  `GrimmoryProgressSyncService.kt`, `GrimmoryProgressSyncSupport.kt`, `GrimmorySessionConversions.kt`,
  `GrimmoryShelfClientAdapter.kt`, `GrimmorySingleServerSupport.kt`, `GrimmorySyncSteps.kt`.
- `RemoteDocumentReadCache.kt`: despite the generic name, it only supports Grimmory EPUB/PDF documents;
  its app consumers still inject it.

Split unchanged: `GrimmoryRemoteSourceHealthCheck` from `A/RemoteSourceConnectivityStartupCoordinator.kt` →
`G/GrimmoryRemoteSourceHealthCheck.kt`. No additional declaration moved to `source:core` or another lower
module, and no new app-state interface was needed. The credential cipher remains in `data:repository`.

Visibility changes: `ReadableItem.grimmoryCacheFileName(extension: String, coverUrl: String? = this.coverUrl): String`
and `ReadableItem.grimmoryLegacyCacheFileNames(extension: String, session: StoredSourceSession? = null): List<String>`
are now public rather than internal, because app's cover backfiller and mixed-source tests call them. Their names,
parameters, defaults and implementations are unchanged. No other moved production declaration changes name,
signature or visibility.

Hilt: new `G/GrimmorySourceModule.kt` (`SingletonComponent`) owns the seven former `AppModule` providers:
`provideGrimmoryCredentialStore`, `provideGrimmoryApiFactory`, `provideGrimmoryCatalogSyncService`,
`provideGrimmoryContentRepository`, `provideGrimmoryContentDataSource`, `provideGrimmoryCoverRepository`,
`provideGrimmoryProgressSyncService`. Parameters, return types, scopes and construction are unchanged; their
owner is now `GrimmorySourceModule.Companion`. The `grimmory(AppGrimmoryRemoteSource): RemoteSource` binding
moves unchanged from `RemoteSourcesModule` with `@IntoMap @RemoteSourceKey(SourceType.GRIMMORY)`.
New unscoped provider `provideGrimmoryRemoteSourceHealthCheck(GrimmoryApiFactory, GrimmoryCredentialStore)`
constructs the extracted health check, as Stump's module does.

`AppModule.provideRemoteSourceHealthChecks` replaces its `grimmoryApiFactory` and `grimmoryCredentialStore`
parameters with `grimmoryHealthCheck: GrimmoryRemoteSourceHealthCheck`; its list remains Kavita, Stump, Grimmory.
The description source, journal adapter, read cache, shelf and magic-shelf adapters already had `@Inject`
constructors in this checkout, rather than explicit providers; they move intact and are processed in the new
module. `AppListsModule` needs no edits: it already takes the adapters by injection. All combined providers,
`BookDescriptionRepository`, journal recording and reader wiring stay in `app`; all list orders are unchanged.

Tests moved unchanged (50 cases): `AppGrimmoryCoordinatorTest.kt`, `GrimmoryCatalogSyncServiceTest.kt`,
`GrimmoryCredentialStoreTest.kt`, `GrimmoryEpubProgressUploadTest.kt`, `GrimmoryProgressSyncServiceTest.kt`,
`RemoteDocumentReadCacheTest.kt`. New `GrimmoryTestSupport.kt` copies only `FakeGrimmoryCatalogSyncer` and
`FakeGrimmoryCredentialStore` from app shared test support; the originals remain for app tests. App's
`RemoteSourcesContractTest` includes `GrimmorySourceModule`. Mixed-source cache-name, startup health-check,
cover, access, download, connection and ViewModel tests remain in app because they also exercise app/Kavita
classes. No assertions changed.

Dependencies: `app` → `source:grimmory`; `source:grimmory` → `source:core`, `data:grimmory`, `data:repository`,
`core:model`, `core:ui-components` (the existing `appCount` formatter), `feature:library`, `feature:library-covers`,
`feature:reader-core`, `feature:downloads`, `feature:lists`, `feature:settings`. Libraries and test libraries follow
Stump: coroutines, Ktor core, Hilt/KSP; JUnit, AndroidX test core, Robolectric and coroutines-test.

Created module build file and baselines; registered in `settings.gradle.kts` and `app/build.gradle.kts`.
Transferred 23 exact detekt entries from app; the lint baseline is the existing empty-file form because none of
the moved files had lint issues. No moved file had a design-ratchet entry. Exact global finding multisets are
unchanged. No files under `ios/` changed. Build, tests, detekt and lint verified by Claude.

## Open questions

- `RemoteSourceConnectionUiState` lives in `feature:settings`, so `source:core` depends on `feature:settings`.
  Acceptable for now; moving the type lower is a later cleanup.
