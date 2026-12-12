# Slice 35 · Source lifecycle and startup

The shared lifecycle is implemented in AppCore. The saved Akira selection was lost on a real composite catalog startup. The test records the actual sequence and checks Kotlin's response to each snapshot. Android delivery order remains open.

## 1. Files and dependencies

New production files are under `YabaiKit/Sources/AppCore/`. The declaration table below lists all ten. The eight new test files are under `YabaiKit/Tests/AppCoreTests/` and are listed in section 3. This report is `reviews/app-source-lifecycle-swift.md`.

Three existing source files changed. The public `CoreCommon/AppStartupTasks.swift` requirement `initialize()` was nonthrowing. Both `AsyncMutex.withLock` and the real queue's `ensureScheduled` throw. The requirement now reads `async throws` so cancellation and recovery failure reach the caller and failed initialization can be retried. The seven calls in `AppCore/RoomReaderSessionStore.swift` and three in `DataLocal/LocalDocumentStore.swift` gained `try`. Existing nonthrowing implementations still conform.

No existing member needed a visibility change. No dependency edge, package edit, third-party library, signing change, iOS-only API, UI, design-system edit or Android change. The missing `RemoteSourceLibraryLists` pair and the `clearSourcePageCache(sourceType:)` requirement of the future `ComicPageSourceCacheController` are now in AppCore. The latter is the only method needed here.

## 2. Kotlin coverage

Kotlin paths are relative to `app/src/main/java/com/example/unifiedreader/`. Each owner in the first column includes its constructor. Same-named Swift files and declarations are used unless a different name or owner is given. Hilt injection and singleton creation belong to app assembly.

| Kotlin file and declaration | Swift destination and behavior |
|---|---|
| `AppRemoteSourcesCoordinator.kt` · `AppRemoteSourcesCoordinator(sources, controllerFactory)`, `controllers`, `initialize` | `AppRemoteSourcesCoordinator.swift` uses ordered `KeyValuePairs`, a lookup dictionary and an ordered key list. All controllers initialize in input order. |
| `onServerDisplayNameChanged`, `onServerBaseUrlChanged`, `onServerBackupBaseUrlChanged`, `onServerUsernameChanged`, `onServerPasswordChanged` | Same names on the coordinator delegate to the keyed form. Kotlin `getValue` throws `RemoteSourceLookupError.missingController` in Swift. |
| `connectServer`, `refreshSelectedRemoteLibrary`, `observeStoredSessions`, `refreshServerLibrary`, `fastSyncServerLibrary` | Same names. Selected refresh uses optional lookup, so Local is a no-op. Explicit keys are required. |
| `RemoteSourceConnectionController.kt` · `RemoteSourceConnectionController`, `remoteSource`, `remoteCoverController`, `sourceSyncTimes`, `form`, `source`, `sessionFlow`, `libraryLists` | `RemoteSourceConnectionController.swift` uses `covers` and `syncTimes` for the two collaborators. The list pair is retained only for `LIBRARY_LIST`. |
| `initialize`, `connect`, `finishConnect` | Same names. Read the stored session, guard against concurrent work, handle all preparation and execution cases, remember libraries before success. The discardable task handle permits joining or cancelling a connect. |
| `observeStoredSession` | Controller extension and `StoredSessionObservation` in `StoredSessionObservation.swift`. Renewals skip the form reset while busy. Cached lists require the same stored account by UTF-16 URL and username. |
| `refresh`, `fastRefresh`, `sync`, `finishSync`, `rememberLibraries`, `updateConnection` | Same controller. `deliverProgress` handles callbacks. Direct `form.update` replaces the forwarding method, with `finishConnection` for terminal action removal. Mark time, replace lists, conditionally clear pages and then apply navigation. |
| `RemoteSourceConnectionControllerFactory.kt` · factory, `remoteCoverController`, `sourceSyncTimes`, `libraryLists`, `create` | `RemoteSourceConnectionControllerFactory.swift` constructs the pair once from the two cache inputs, then a controller per source. |
| `RemoteSourceLibraryLists.kt` · pair, `libraryCacheStore`, `pageCacheController` | `RemoteSourceLibraryLists.swift` includes the narrow dependency from `ComicPageSourceCacheController.kt`. Composite implementation and trim methods belong to 36. |
| `RemoteSourceConnectionForm.kt` · form, `remoteSource`, `source`, `onDisplayNameChanged`, `onBaseUrlChanged`, `onBackupBaseUrlChanged`, `onUsernameChanged`, `onPasswordChanged` | `RemoteSourceConnectionForm.swift`. Primary, backup and username edits clear libraries. Password skips session matching. |
| `connection`, `update`, `updateInput`, `afterSync` | Same form. Mutating a value copy models Kotlin copy. In-place updates only replace the connection. Otherwise open Library, clear item and reader, subtract exactly the source's series keys. |
| `RemoteSourceConnectivityStartupCoordinator.kt` · coordinator, `healthChecks`, `remoteSourceConnectivityPolicy`, `sourceErrors`, `sourceErrorsFlow`, `checkedConfiguredSources` | `RemoteSourceConnectivityStartupCoordinator.swift`. Injected list and `policy`, ordered `RemoteSourceErrors` holding the original errors, read-only `RemoteSourceErrorsFlow` over `CurrentValueFlow`, locked once flag. |
| `checkConfiguredSources`, `retrySource`, `checkSource`, `currentStates` | Same names, with `beginCheck` for ordered checking and error removal. Only startup consumes budget. Retry uses the first matching check. Retryable failure marks offline, other failure clears reachability and publishes the error. |
| `AppNetworkChangeCoordinator.kt` · `StoredSessionServerAddressPreference(preferences)`, `preferPrimaryAddresses` | `AppNetworkChangeCoordinator.swift`, iterating `SourceType.allCases` and skipping absent contributions. |
| `AppNetworkChangeCoordinator`, `networkConnectivityMonitor`, `serverAddressPreference`, secondary injection constructor, `observeNewConnections` | Same file. A single protocol initializer handles both constructors as `monitor` and `preference`. Reuse `isNewConnectionAfter`, await preferences, then callback. |
| `AppStateHydrator.kt` · `AppStateHydrator`, `appStartupTasks`, `remoteCatalogHydrator`, `localDocumentHydrator`, `readerSessionHydrator`, `appDispatchers`, `hydrate` | `AppStateHydrator.swift`, stored as `startup`, `remote`, `local`, `reader`. Swift concurrency replaces dispatchers. |
| `AppStartupInitializer.kt` · `AppStartupTasks.initialize`, `AppStartupInitializer`, `initialized`, `initializationMutex`, `initialize`, `remoteDownloadQueueController`, `remoteSourceConnectivityPolicy` | Existing CoreCommon protocol and `AppStartupInitializer.swift`. Double check around asynchronous exclusion. `queue.ensureScheduled` receives `policy.canScheduleDownload`. Set the flag only after success. |
| `context`, `importedComicArchiveDao`, `readingProgressDao`, `readerSessionStateDao`, calls to `LocalDocumentBootstrapper` and `ReaderStateBootstrapper` | Omitted Android legacy migration inputs and calls as directed in §28. Comment at the call site. |

### Refactor and ownership

The old survey and queue predate R. The named source controllers are gone. Lines 28 and 62 already provide the sync types, source contracts, bound typed preparations, session flow, health results and address preference. `SourceSyncTimes` stays on 28. Step 2 keyed the app connection map and all events. Step 3 moved server implementations and checks out of the app. Step 4 supplies keyed preferences and source-owned series behavior. Stump was removed, line 42 was dropped and no Stump Swift was added.

None of the eight current Kotlin files directly names a server. Three indirect sites matter. Capability gating uses `RemoteSource.capabilities` backed by `sourceType.profile.capabilities`. The connect label uses `remoteSource.name` via the settings defaults. Refresh action, messages, progress, matching and series removal use the source's overrides. The network coordinator consumes keyed preferences. Only tests name the two servers.

### Concurrency

- The main actor owns state reads and edits. Preparation, busy checks, initial action, messages and progress are visible before connect or refresh returns. Caller-owned `TaskScope` jobs execute the suspended work. Cancellation, including a cancelled URL request, propagates without publishing an error. No synthetic cleanup of a cancelled busy state or checking probe was added.
- The synchronous source progress callback may run off actor. An ordered stream and a structured child deliver every report on the main actor and drain before completion. Compared with a direct Kotlin callback, UI publication can lag the callback until the actor runs.
- The caller runs the public async session and network collectors. Session observation applies all initial values in injected order before suspending. A conflated stream follows the typed session flow. Each new value cancels and joins its previous cache read. Scope cancellation ends the listener and lookup. Independent source collectors keep running when one fails.
- Startup uses `Mutex` for the fast flag and `AsyncMutex` across download recovery. A separate lock reserves the startup probe pass. Checks begin in budget order and execute concurrently. Probe results from `awaitAll` are unused. Explicit retries return the result directly.
- `@concurrent` and structured child tasks replace `withContext(appDispatchers.io)`. Hydration awaits startup first. It launches three children and consumes completions in remote, local, reader order, buffering out-of-order successes. Throwing group iteration propagates failure immediately, cancels and joins siblings. Both groups check parent cancellation after draining.

## 3. Test audit

The brief covers 26 Kotlin tests. **23 ported, 3 deferred to the server targets, 19 added.** Swift Testing display names retain the Kotlin names. No Android fixture JSON was generated or required.

| Swift file under `YabaiKit/Tests/AppCoreTests/` | Kotlin cases covered | Adaptation |
|---|---:|---|
| `RemoteSourceTestFixture.swift` | Support | Two `TypedRemoteSource` doubles replace real server coordinators, credential stores and syncers. They record typed requests and actions. Real factory, forms, controller, cover controller with test sources, sync-time store with nil suite, recording page and library caches. |
| `RemoteSourceConnectionControllerTest.swift` | 6/6 | Check synchronous action and message before draining the caller scope. Recorded full and fast requests and counts stand in for the two syncer APIs. Preserve navigation, selection, pages, Local and missing-session assertions. |
| `RemoteSourceConnectionLifecycleTest.swift` | 2/2 | Update typed current-value flows and wait for actual form and cache effects in place of virtual time. Both connects use the keyed coordinator. |
| `RemoteSourceConnectionFormTest.swift` | 5/5 | Each edit runs for both sources. Check the entire expected state and the other connection by full field equality. Swift structs do not expose Kotlin's reference identity for `assertSame`. |
| `RemoteSourceConnectivityStartupCoordinatorTest.swift` | 8/11 | Cases and the three deferrals below. Also 3 added tests. |
| `AppNetworkChangeCoordinatorTest.swift` | 2/2 | Feed a finite monitor sequence and check event history before each next pull, including offline and handoff. Also 1 added test. |
| `AppStartupAddedTest.swift` | 5 added | Concurrent once-only recovery, real queue with opposite connectivity policies, startup before all three gated hydrations and join, sibling cancellation on failure, composite startup with persisted Akira route. |
| `RemoteSourceConnectionAddedTest.swift` | 10 added | Both forms and both controllers with primary and backup, overlapping operations, ordered progress and preserved context, invalid and failed operations, cancelled HTTP connect, sign-out cancelling a lookup, account change during lookup, independent session collectors, required-key failure and immediate initial updates in reverse injection order. |

### Health checks by original test name

| Kotlin test | Check behavior or destination |
|---|---|
| startup probe skips configured source without startup budget | Online double, zero budget, zero calls and unknown state. |
| startup probe consumes budget and marks configured source online | Online double with one credit, one call. |
| startup probe marks source offline for retryable network failure | One credit, throw `URLError(.timedOut)` for the Kotlin timeout IOException. Offline with no source error. |
| retry source returns offline probe failure | Same thrown timeout on manual retry, including the original “timeout” message. |
| startup probe surfaces auth or protocol failure without classifying source online or offline | Throw a specific unauthorized NSError. Assert identity and unknown reachability. |
| startup probe leaves source untracked when no session is configured | Return `.notConfigured` with one credit. Assert absence from the map. |
| startup probe only runs once | Online double with two credits, two startup calls and one check. |
| startup probe does not call configured source APIs without source budget | Two valid-session online doubles with zero budget. Assert neither check was entered and the state map is empty. This covers the coordinator gate. The original three raw API counters require concrete checks. Repeat that binding assertion on line 43. |
| kavita startup health check accepts current access token before refreshing | **40**. Calls the check directly and inspects library fetch, refresh count and stored token. |
| kavita startup health check refreshes after rejected access token | **40**. Direct rejected-token, renewal and stored-token assertions. |
| grimmory startup health check refreshes its session without fetching catalogs | **41**. Direct refresh, zero library fetches and stored access token. |

The three added probe tests cover HTTP cancellation with a cancelled sibling, clearing an old failure on retry including a missing check, and concurrent once-only startup with ordered registration. The added network test drives both real generic session preference adapters from active backup addresses, checks enum order and primary preference inside the callback, and verifies repeated networks do nothing.

The exact Kotlin `RemoteSourceTestFixture` builds real server coordinators. Per the app split, line 43 owns end-to-end coverage of that fixture for the six controller, two lifecycle and five form cases. Those 13 shared behaviors already run here over doubles. No separate unported whole-stack case remains among the 26.

## 4. Deviations and questions

**Startup can drop the saved series selection.** `addedOpenQuestionStartupCanDropTheSavedSeriesSelection` saves and reopens the route, seeds two matching Akira issues in a Kavita library in in-memory GRDB, starts with a local import, observes `CompositeCatalogRepository` through the slice 33 use case and `AppCatalogStateCoordinator`, and runs `AppStateHydrator`. The database repository supplies readiness. The trace coalesces adjacent publications with identical item count, remote readiness and selection.

| Items | Remote ready | Akira selected |
|---|---|---|
| 1 local | no | yes |
| 1 local | yes | no |
| 1 local and 2 matching issues | yes | no |

The ready snapshot without matching items cleared the key, as Kotlin's `retainedSeriesKeys` does. The test asserts this rule for each actual publication, including retention if items win the race. It never requires the race to end a particular way. No behavior fix. Whether Android emits the intermediate state still needs the device check. The test covers the shared state path with a local document double and real reader store, before full app wiring.

No other intentional product behavior change. Mechanism differences are listed above. The real server calls, platform network handoff and device launch were not run.

## 5. Verification

All test commands used the kit script and offline resolution. No full-suite invocation, dependency fetch, simulator or Android build. No warnings in the changed targets. The existing ZIPFoundation manifest emitted a watchOS v4 deprecation warning.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
Akira composite startup — items=1, ready=false, selected=true → items=1, ready=true, selected=false → items=3, ready=true, selected=false
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.381 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.382 seconds.
✔ Test run with 395 tests in 61 suites passed after 0.383 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✘ Suite LibraryPreferencesAdditionsTest failed after 0.150 seconds with 1 issue.
✘ Test run with 18 tests in 4 suites failed after 0.150 seconds with 1 issue.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)

scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests
Interrupted after the parallel run stalled in the sandbox.

scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests --no-parallel
✔ Suite LocalDocumentComicWriterTest passed after 0.001 seconds.
✔ Test run with 54 tests in 7 suites passed after 1.502 seconds.

git diff --check
```

- CoreCommon had one documented sandbox failure at `LibraryPreferencesAdditionsTest.swift:86`. The startup batch `commit` returns false when UserDefaults cannot synchronize. The other 17 passed. Requests to run the two affected filters outside the sandbox were rejected with “approval request failed”. No outside result is claimed.
- DataLocal's serial filter completed twice. Its existing Content-URI cache test is disabled on iOS. The three focused import, persisted PDF hydration and removal cases also passed together.
- An early AppCore run hit the known process-wide `RemoteItemScopeIdsTest` identity race from line 34. Subsequent AppCore runs passed, including the final run. The cache and its tests were left alone.
- Earlier focused filters with the same script and flags passed for `AppCoreTests.RemoteSourceConnection` (13), `AppCoreTests.(RemoteSourceConnectivity|AppNetworkChange)` (13) and `AppCoreTests.AppStartupAddedTest` (5) before the final coverage additions. A name comparison against the five Kotlin files found only the three deliberate deferrals above. `git diff --check` produced no output.

## 6. Proposed IOS_PORT_PLAN.md update

Mark line 35 implemented pending review. AppCore now owns the shared keyed controller, form, factory, session observations, probes, network change, once-only recovery and startup hydration. Record the throwing CoreCommon startup requirement and caller updates. Record 23 ports, 3 server-specific deferrals and 19 additions. Keep the saved-series question open with the observed three-state trace and Android device check. No design-system change.

| Line | Remaining work |
|---|---|
| 36 | Complete the page-cache contract with reader memory methods and implement the composite. Reuse the clearing requirement here. Wire reader and download actions to shared source state. |
| 37 | Lists integration, mirroring, CBL and keep-downloaded behavior stay in their planned owners. No lists logic moved into the lifecycle. |
| 38 | State owner starts collectors in its scope, handles source errors and retries, coordinates startup and route persistence, and covers composite startup with full state wiring. Keep the existing shared-cache test race on the plan. |
| 40 | Actual Kavita remote source and health check, including the two named token tests. |
| 41 | Actual Grimmory remote source and health check, including the named refresh test. |
| 43 | Two-server integration over the real source fixture and shared app support. Verify the zero-budget API counters and end-to-end delegation described above. |
