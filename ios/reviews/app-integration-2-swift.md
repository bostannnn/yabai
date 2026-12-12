# Slice 64 · App integration tests, part 2

All 52 requested cases are enabled. The 107 tests in AppIntegrationTests passed three consecutive offline runs. The early-Back race is tracked separately from the Kotlin test sequence.

## 1. Files and shared support

Paths in the table are relative to [YabaiKit/Tests/AppIntegrationTests](../YabaiKit/Tests/AppIntegrationTests/).

| Swift file | Change | Lines | Purpose |
|---|---|---:|---|
| [AppViewModelLibraryTest.swift](../YabaiKit/Tests/AppIntegrationTests/AppViewModelLibraryTest.swift) | New | 931 | 46 remaining owner cases |
| [AppStartupLibraryStateTest.swift](../YabaiKit/Tests/AppIntegrationTests/AppStartupLibraryStateTest.swift) | New | 121 | 4 startup cases and the blocked and failing scan sources |
| [ReadableAccessResolverIntegrationTest.swift](../YabaiKit/Tests/AppIntegrationTests/ReadableAccessResolverIntegrationTest.swift) | New | 39 | Real Grimmory read cache and offline resolver |
| [RemoteSourceConnectivityStartupIntegrationTest.swift](../YabaiKit/Tests/AppIntegrationTests/RemoteSourceConnectivityStartupIntegrationTest.swift) | New | 34 | Both real health checks with raw API counters |
| [ProgressFakes.swift](../YabaiKit/Tests/AppIntegrationTests/ProgressFakes.swift) | Modified | 167 | Allow throwing actions in the existing task-local completion marker |
| [ServerFakes.swift](../YabaiKit/Tests/AppIntegrationTests/ServerFakes.swift) | Modified | 368 | Turn the two unused probe stubs into recording APIs and record the first cache result |
| [AppViewModelTestSupport.swift](../YabaiKit/Tests/AppIntegrationTests/AppViewModelTestSupport.swift) | Modified | 232 | Allow the cache cases to supply the owner scope |

The four new test files contain **1,125 Swift lines** including local helpers. The whole target has 2,127 suite lines and 1,367 shared support lines, 3,494 total. A second owner file keeps the original 727-line suite unchanged. This report is `reviews/app-integration-2-swift.md`.

The existing factory already accepts the cache, navigation, browse, reader, server and download collaborators. I reused the real owner, sources, coordinators, session fakes, sample items, clock, bounded wait, completion marker and cancellation-aware gate. The 55 earlier tests are unchanged. The factory still creates a fresh scope by default. No changes to Package.swift, dependencies, production, Android, signing, design or the plan. No iOS-only APIs.

## 2. Kotlin scope

The four Kotlin files live under `app/src/test/java/com/example/unifiedreader/`. The graph follows `app/src/sharedTest/java/com/example/unifiedreader/AppViewModelTestSupport.kt`.

| Kotlin file | Tests in file | This slice | Other cases |
|---|---:|---:|---|
| AppViewModelTest.kt | 87 | 46 | Slice 43 covered 40 and slice 38 covered the SharedPreferences route case. The trailing unused assertRemoteCoverUrl helper has no call in this slice. |
| AppStartupLibraryStateTest.kt | 4 | 4 | None |
| ReadableAccessResolverTest.kt | 9 | 1 | Eight already covered by AppCoreTests |
| RemoteSourceConnectivityStartupCoordinatorTest.kt | 11 | 1 | Seven coordinator cases and three individual health-check cases belong to earlier suites. The existing AppCore double-based zero-budget test stays in place. |
| **Total** | **111** | **52** | **59 outside this slice** |

No Stump case, fake or branch occurs in those files or the shared Kotlin support. **Stump omissions 0**. No fixture generation for this Android app module. No additional Swift-only cases.

## 3. Test mapping

All 52 Kotlin display names and the per-case assertion counts match. There are 211 Swift expectations, plus requirements for single elements and bounded waits. Classifying each case once gives **11 faithful without case-specific adaptations, 41 adapted, 0 disabled, 0 skipped**. The owner suite contributes 7 faithful and 39 adapted, startup 3 and 1, the resolver 0 and 1, and connectivity 1 and 0. Direct async calls, main-actor isolation and teardown are common Swift test mechanics. The labels below identify case-specific differences described in section 4. Lines refer to function declarations.

### AppViewModelTest.kt → AppViewModelLibraryTest.swift

| Kotlin line | Kotlin name and Swift display name | Swift function | Swift line | Checks | Port |
|---:|---|---|---:|---:|---|
| 1435 | refresh progress rebuilds summaries from stored progress | `storedProgress` | 29 | 2 | Wait |
| 1489 | refresh progress uses session page count for epub page locator | `sessionPageCount` | 47 | 1 | Wait |
| 1523 | refresh progress shows percent summary from generic reader session store | `percentSummary` | 60 | 1 | Wait |
| 1550 | refresh progress keeps epub page count for percent progress | `percentPageCount` | 71 | 1 | Wait |
| 1583 | repository flow updates refresh ui state | `repositoryUpdates` | 83 | 2 | Wait |
| 1618 | library filters combine groups with and and values with or | `combineFilters` | 105 | 5 | Wait |
| 1673 | library filters are scoped per source | `sourceFilters` | 130 | 3 | Wait |
| 1703 | hiding a filter panel clears that panels active filters | `hidePanel` | 144 | 3 | Faithful |
| 1748 | library filter narrows kavita items by selected remote library | `remoteLibraryFilter` | 162 | 3 | Wait |
| 1806 | library search matches item metadata and is scoped per source | `metadataSearch` | 188 | 8 | Wait |
| 1864 | library browse preferences restore persisted filters and sort per source | `restoreBrowse` | 220 | 4 | Wait |
| 1906 | library browse changes persist into preferences store | `persistBrowse` | 239 | 4 | Wait |
| 1951 | library sort modes order filtered visible items | `sortModes` | 258 | 7 | Wait |
| 2030 | changing library sort resets saved scroll for the selected sort context | `sortScrollReset` | 296 | 4 | Faithful |
| 2067 | kavita comics are grouped by series on top level and open issue list on tap | `groupAndOpenSeries` | 329 | 9 | Wait |
| 2112 | reader next request opens next unread issue in same series | `nextUnread` | 349 | 3 | Wait |
| 2144 | library scroll positions are kept per browse context when entering and leaving kavita series | `seriesScroll` | 363 | 7 | Wait |
| 2193 | changing search in a series creates a fresh root browse context | `searchInSeries` | 383 | 3 | Wait |
| 2233 | library scroll position cache evicts oldest contexts | `evictScroll` | 400 | 2 | Faithful |
| 2248 | browse context key distinguishes delimiter heavy filter values | `delimiterKeys` | 411 | 1 | Wait |
| 2263 | kavita root series does not synthesize aggregate progress unless every issue is finished | `incompleteSeries` | 427 | 2 | Faithful |
| 2309 | kavita root series exposes completed progress when every issue is finished | `completeSeries` | 440 | 4 | Faithful |
| 2359 | kavita root series omits display progress from issue activity | `issueActivity` | 458 | 2 | Faithful |
| 2414 | theme mode selection updates ui state | `darkTheme` | 473 | 2 | Wait |
| 2428 | selected source hydration reflects remote catalog readiness | `sourceHydration` | 484 | 2 | Wait |
| 2449 | connect kavita authenticates quickly and waits for explicit sync | `connectKavita` | 526 | 14 | Wait |
| 2502 | connect kavita with stored session reuses saved credentials for quick connect | `reconnectKavita` | 554 | 6 | Wait |
| 2541 | connect kavita with edited backup url uses saved session on connect path | `changeBackup` | 570 | 7 | Wait |
| 2576 | refresh kavita requires password when stored session has no api key | `missingAPIKey` | 588 | 4 | Wait |
| 2607 | cached kavita cover is used immediately after startup and preserved on kavita sync | `preserveKavitaCover` | 609 | 4 | Wait + URL |
| 2673 | library fast sync preserves selected kavita series | `fastSyncSeries` | 630 | 6 | Wait |
| 2729 | clear cached kavita covers removes cached cover on demand | `clearKavitaCovers` | 657 | 4 | Wait + URL |
| 2766 | stored kavita session restores cached libraries without live fetch | `restoreCachedLibraries` | 695 | 2 | Wait + error |
| 2813 | stored kavita session does not hydrate libraries from unrelated legacy source snapshot | `ignoreLegacySnapshot` | 704 | 2 | Wait + error |
| 2851 | stored kavita session keeps cached libraries without observed live fetch | `keepCachedLibraries` | 716 | 3 | Wait |
| 2911 | connect grimmory authenticates quickly and waits for explicit sync | `connectGrimmory` | 744 | 13 | Wait |
| 2953 | connect grimmory with stored session reuses saved credentials for quick connect | `reconnectGrimmory` | 769 | 7 | Wait |
| 2991 | refresh grimmory library uses stored session and keeps source on grimmory | `refreshGrimmory` | 786 | 8 | Wait + URL |
| 3050 | library refresh on grimmory keeps the open book and saves only what changed | `refreshOpenBook` | 808 | 6 | Wait |
| 3091 | grimmory library refreshes by itself when shown and not again right after | `automaticRefresh` | 829 | 2 | Wait |
| 3112 | a grimmory sync asked for while one runs is not started a second time | `duplicateSync` | 844 | 4 | Wait |
| 3140 | cached grimmory cover is published after visible prefetch | `visiblePrefetch` | 868 | 2 | Wait + URL |
| 3182 | refresh grimmory library shows http warning for stored backup url | `backupHTTPWarning` | 880 | 1 | Wait |
| 3215 | connect grimmory validates server url before syncing | `validateGrimmoryURL` | 891 | 3 | Wait |
| 3237 | connect grimmory allows public http server url | `publicHTTP` | 903 | 3 | Wait |
| 3259 | delete imported item removes it clears selection and clears reader state | `deleteImported` | 916 | 5 | Faithful |

### AppStartupLibraryStateTest.kt → AppStartupLibraryStateTest.swift

| Kotlin line | Kotlin name and Swift display name | Swift function | Swift line | Checks | Port |
|---:|---|---|---:|---:|---|
| 27 | cached kavita catalog appears before startup hydration completes | `cachedCatalog` | 15 | 5 | Faithful |
| 57 | stale cached local availability shows local filter results immediately on startup | `staleAvailability` | 50 | 3 | Faithful |
| 104 | partial cached local availability keeps uncached selected library pending on startup | `partialAvailability` | 62 | 3 | Faithful |
| 169 | failed startup availability refresh keeps stale local filter results | `failedRefresh` | 80 | 4 | Wait + error |

### ReadableAccessResolverTest.kt → ReadableAccessResolverIntegrationTest.swift

| Kotlin line | Kotlin name and Swift display name | Swift function | Swift line | Checks | Port |
|---:|---|---|---:|---:|---|
| 77 | offline cached readable file opens locally where supported | `offlineCachedBook` | 10 | 1 | File |

### RemoteSourceConnectivityStartupCoordinatorTest.kt → RemoteSourceConnectivityStartupIntegrationTest.swift

| Kotlin line | Kotlin name and Swift display name | Swift function | Swift line | Checks | Port |
|---:|---|---|---:|---:|---|
| 158 | startup probe does not call configured source APIs without source budget | `noSourceBudget` | 10 | 4 | Faithful |

## 4. Adaptations and questions

- **Lifetime and waiting.** Each of the 50 owner cases defers graph cleanup before construction, including both owners in the delimiter test. MainActor and the owner's explicit start replace Robolectric and dispatcher setup. Bounded observations yield until publication or a ten-second failure deadline. SelectionCompletion tracks the finite work inherited by tasks from one action, including throwing server methods. This avoids passing a repeated-value or negative check against an earlier snapshot. No new case advances a Kotlin timer. The graph retains its injected clock. The zero-budget runTest maps to awaiting checkConfiguredSources directly.
- **Progress, filters and navigation.** The four explicit refreshes wait for their own work because the initial snapshot can already contain the summary. Catalog library and item emissions remain adjacent. Filter, query, sort, series, theme and hydration cases use the relevant presentation, preference write or action completion where Swift publishes asynchronously. The preference writer is serial, so the grid-size write follows filters and sort. The two Akira Back cases let the first catalog replay settle, then wait for the full selection work before Back and check the root immediately. The two sort changes, selection and Next, and selection, search and Back stay adjacent. The three aggregate-progress cases read the initial computed state directly. Swift's single-element helper and requirements preserve Kotlin single() cardinality. ThemeMode.Dark maps to .dark. Deletion awaits the internal owner operation through @testable import AppCore as the Kotlin runBlocking case does.
- **Connections and covers.** Server checks wait for the command to return and for a non-busy connection with a message. The initial combined run read “Connecting to Grimmory.” in the public HTTP case before final publication. Waiting for the terminal state preserved the original HTTP warning assertion. That was a test timing issue. The first automatic refresh must finish before the second appearance. During a blocked sync, the second Sync and Refresh run together, with only those later commands tracked before checking counts and releasing the gate. The open-book case keeps opening the source and selecting the book adjacent. The four URL cases use Foundation file URLs with the same absolute strings as the Android URIs. The Grimmory prefetch test checks the first getter result directly, then checks again after ensure. These are fake cover addresses and create no files.
- **Library cache.** The three cases record the actual first result and wait for the owner scope to return to its 17 persistent tasks after catalog replay and progress debounce registration. Empty lookups publish no UI change. Any nonempty result also requires the libraries to appear, regardless of seeding. The offline failures and the failed availability scan use TestFailure with Kotlin's exact illegal-state messages.
- **Startup.** The cached catalog is read immediately with hydration held off. The two blocked scans use TestGate in place of CompletableDeferred and release after the initial state checks. The failing case requires a new catalog items identity, a scan failure and an idle refresh before checking the stale result. Swift Testing reports the checked expressions in place of JUnit state.toString() failure messages.
- **Real server handoffs.** A unique temporary directory replaces Context.cacheDir and File. The resolver test writes the same cached document under the real Grimmory filename, supplies an empty credential store and no download sources, and removes the directory in defer. The nonthrowing API factory records a test failure on unexpected use. No selected case opens SharedPreferences. The in-memory stores and SourceSyncTimeStore(suiteName: nil) preserve the Kotlin null provider, so there is no UserDefaults domain to clean up. Recording APIs count getLibraries and refreshSession under a mutex. The configured sessions and exactly the three Kotlin zero counters plus the empty state map are checked. The Kavita recorder follows the empty unauthorized-token set used by this test.

**Questions.** The Kotlin expectations pass after the tap finishes. Back during a pending series recompute can leave the issue grid and series key visible in Swift. Android production behavior remains open. The existing “Startup can drop the saved series selection” question stays open for Android verification. These new cases do not restore a saved series across hydration. No new withKnownIssue or disabled test was needed.

## 5. Verification

Ran from ios/ with cached packages. The first verification run printed ZIPFoundation's existing watchOS v4 manifest deprecation. No AppIntegrationTests warning, skip or known issue appeared in the three runs. Android, the simulator and the full package suite were outside this check.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.745 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.746 seconds.
✔ Test run with 107 tests in 6 suites passed after 0.746 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.709 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.710 seconds.
✔ Test run with 107 tests in 6 suites passed after 0.710 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.708 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.708 seconds.
✔ Test run with 107 tests in 6 suites passed after 0.708 seconds.

```

The focused startup and handoff run passed 6 cases. The first 25 owner cases also passed together before the remaining cases were added. A local Python check compared Kotlin names, order and assertion counts with Swift and checked the cleanup defers. git diff --check passed silently. A separate whitespace scan included the new files.

## 6. Suggested IOS_PORT_PLAN.md update

Mark line 64 complete for the 46 remaining AppViewModel cases, all four AppStartupLibraryState cases, the offline Grimmory read cache and the real zero-budget startup probe. Record 52 enabled additions and 107 tests passing three consecutive offline runs. Track Back during a pending series recompute separately from the saved-series open question and retain the existing slice 43 handling. The full suite remains with the outside-sandbox reviewer.
