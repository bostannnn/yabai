# Slice 8 — independent review of the app-core survey

> **Superseded in part, 2026-12-08.** The findings and the coverage checks below stand. "Corrected queue lines" does not: queue line 11 replaced
> the survey's slices with lines 12 to 46, and every back-edge of finding 1 has an owner there. Destinations changed too (server code goes to `AppKavita`, `AppGrimmory`, `AppStump`; local
> files to `DataLocal`; §13, §18, §30 and part of §17 to `AppCore`). See `../../IOS_PORT_PLAN.md`, "The `app`
> split", for the owners and the map from each section to its line.

Reviewed 2026-12-08 against `../app/src`, `AGENTS.md` (Layout and Reviewing), `../ARCHITECTURE_RULES.md`, and `../IOS_PORT_PLAN.md` (Slice queue). I did not write the survey or the Android code. Only this review is changed.

**Result: inventory, line counts, sizes and sampled test classifications pass; revise the dependency graph and mixed-file ownership before treating the proposed queue as implementable.** The survey already says G1/G2 are blockers and does not claim an unconditional topological order. The findings below make those blockers concrete and identify dependencies and ownership splits missing from its rows. They are not claims of a runtime defect in a Swift implementation.

Paths below are relative to `../app/src/main/java/com/example/unifiedreader/`, unless a source set or another module is specified. `A → B` means A needs B. A dependency already reachable through the declared Needs was not reported merely because it was not also listed directly. CoreModel is implicit, as the survey states.

## Findings, most severe first

### 1. P1 — the exact-file slices have missing back-edges, including cycles beyond the examples in G1/G2

**Survey:** `reviews/app-core-survey.md:13–19`, §11–36 and the proposed queue at line 844 onward. G1/G2 describe several target cycles, while the numeric Needs deliberately run from earlier slices to later consumers. However, the exact file sets also depend on later slices; the queue omits these concrete edges. G1/G2 are useful warnings, but are not providers of the missing declarations.

**True:** the following references require either an explicit prerequisite or a named extraction that removes that prerequisite. Merely adding all the numbers produces cycles, not a runnable queue.

| Missing edge / cycle | Source evidence and what must be available | Survey treatment / correction |
|---|---|---|
| 11 → 22 → 11 | `EncryptedSourceSessionStore.kt:13`, `EncryptedCredentialStore.kt:24` require `GrimmoryCredentialCipher`, declared at `GrimmoryCredentialStore.kt:58`; the Grimmory store in turn extends the shared encrypted store. | Cipher problem already identified in G1, but 11 has only 2 in numeric Needs. Extract the shared cipher contract/native store boundary before either server adapter or shared store implementation. |
| 13 → 28 → … → 13; 15 → 28 → 15 | `RoomReaderSessionStore.kt:33`, `LocalDocumentRepository.kt:21`, `LocalDocumentStore.kt:14` require `AppStartupTasks`, declared in `AppStartupInitializer.kt:11`. | Startup contracts already mentioned in G2. Their owner and an earlier delivery point still need to be explicit; 28 cannot supply a prerequisite to the reader/local stores on which its hydration depends. |
| 14 → 15 → 14 | `ArchiveComicPageSource.kt:42` and `LocalComicPageLoader.kt:63` use `LocalDocumentRecord` from `LocalDocumentSupport.kt:38`; `ComicArchiveCodecs.kt:48` uses that file's image-name predicate and natural comparator. `LocalDocumentRepository.kt:40` constructs `LocalComicPageSource`. | Archive/import cycle already mentioned in G2. Extract archive inputs/helpers or invert the record dependency; do not simply add 15 to 14 and call it scheduled. |
| 15 → 24 → 15 | `LibraryItemActions.kt:46–65` defines `DeleteRemoteLocalFileUseCase`, which takes `AppLibraryStateAssembler` (24) and recomputes local-availability presentation after deletion. | No 24 in §15 Needs. This is application coordination inside the DataRepository allocation, not just local persistence. Move the coordination to AppCore and retain storage operations behind a repository contract. |
| 16 → 20/22 → 16 | `BookDescriptionRepository.kt:37–51` has an injected constructor taking `KavitaBookDescriptionSource` and `GrimmoryBookDescriptionSource`. Those implement `RemoteBookDescriptionSource`, declared in the same repository file at lines 19–21. | §16 only names 4, 7 and FeatureLibrary. Keep its source-neutral constructor; the concrete server-selection constructor belongs in app wiring. The source contract must precede both adapters. |
| 17 → 20/21 → 17 | `ComicPageSourceCacheController.kt:37–43` takes concrete `KavitaPageSource` and `StumpPageSource`; those extend `RemoteComicPageSource` in 17. | §17 omits 20/21. Make composition consume reader-source contracts and construct the concrete set in app wiring. |
| 18 → 20/21/22 → 18; 19 → 22 → 19 | `DownloadedRemoteCoverCacheBackfillSideEffect.kt:48–50` takes all three credential stores. `SourceCoverRepository.kt:101–119` and `RemoteDocumentDownloadRepository.kt:129–130` call shared helpers in `GrimmoryCacheHelpers.kt:9–26`. | G1/G2 acknowledge credentials and mixed cache helpers, but 18/19 do not name the providers. Split shared cache helpers and inject source-owned cover information before the consumers. |
| 20/21/22 → 23 → 20/21/22 | `AppKavitaCoordinator.kt:99–103`, `AppStumpCoordinator.kt:91–95`, `AppGrimmoryCoordinator.kt:90–94` call shared preparation/state helpers in §23; their return types use `SourceSyncResults.kt`. | G1 acknowledges the shared state boundary. The contract-only portion of 23 must be separated from `AppUiState` and made available before server adapters. |
| 20/21/22 → 27 → … → 20/21/22 | The three coordinators call `progressPushWarningMessage` at `AppKavitaCoordinator.kt:167`, `AppStumpCoordinator.kt:174`, `AppGrimmoryCoordinator.kt:177`; it is defined in `AppProgressSyncNoticeController.kt:75` (27). | This concrete presentation-helper dependency is not in their Needs. Separate warning presentation from server sync or schedule its owning helper earlier. |
| 23 → 27 → 23 | `AppUiState.kt:123–124` stores `AppProgressSyncNotice` and `AppPendingRemoteSyncSummary`, from `AppProgressSyncNoticeController.kt:7` and `AppPendingRemoteSync.kt:64` (27). That controller takes `AppUiStateUpdater`/`Provider` at lines 22, 34–35. | §23 only lists server slices and foundations. Split the state DTOs from their controller before 23. |
| 24 → 28 → 24 | `AppLibraryAutoRefreshCoordinator.kt:21–23` takes `SourceSyncTimeStore` from `SourceSyncTimes.kt:23` (28). | §24 omits 28. Deliver the store/clock contract before the auto-refresh coordinator, keeping the Compose listener out of AppCore. |
| 24 → 36 → 24 | `AppLibraryRefreshState.kt:20–28` constructs `LibraryRefreshTopBarState`; its declaration is in `LibraryTopBar.kt:178–182` (36, Yabai app). | A kit logic target must not depend on the app target for its output model. Move the top-bar state contract to FeatureLibrary before 24; app rendering consumes it. |
| 27 → 29 → 27 | `AppPendingProgressFlushCoordinator.kt:29`, `AppProgressSyncStartupRetryCoordinator.kt:26`, `SourceProgressSyncFailureReporting.kt:8` require `RemoteItemLocalAvailability` from §29. | §27 omits 29. Extract the availability service into an earlier slice (its implementation consumes downloads and Grimmory read-cache APIs); leave reader action coordination in 29. |
| 29 → 32 → 29 | `AppRemoteDownloadController.kt:190–202` uses `AppToasts.removedDownload`; `AppToasts.kt:34–45` is allocated to §32. | §29 does not list 32 or mention this split. Put the toast/action helper before the download controller or inject the presentation callback. |
| 31 → 32 → 31 | `AppHomeReadingOrder.kt:21`, `AppReaderListContextSaver.kt:18`, `ListsRoute.kt:87` take `AppViewModel`. | G2 identifies this. FeatureLists should take feature contracts/callbacks, with AppViewModel-specific hosts in app assembly. |
| 31 → 36 → 31 | `ListsRoute.kt:399,470` calls `ThemedTopBarContainer` and `DrawerMenuButton`, declared in `UnifiedReaderTopBars.kt:119,137` (Yabai app). | This is an additional feature-to-app dependency. Shared top-bar primitives belong in YabaiUI; otherwise leave the host composition in the app rather than making FeatureLists import it. |
| 34 → 36 → 34 | `MainActivity.kt:38–43` calls `UnifiedReaderRoute` (36). | 34 is presented before 36 but includes the final entry point. Separate construction-only dependency assembly from final root-screen hookup, or move that hookup to 36. |

**Checked:** ran a bounded Python declaration/reference scan over the inventory, then read the references above and their declarations; discarded lexical collisions such as local `ResolvedComicArchive`, member `hasCatalogChanges`, `key`, `failure` and `itemById`. Ran a strongly-connected-component check on declared numeric Needs plus only the verified additions. Declared numeric graph: no cycles. Corrected literal-file graph: one cyclic component containing **11–34 and 36**. This confirms why G1/G2 must be resolved by splitting contracts/composition rather than by reordering the existing whole-file rows. No Swift scratch test is applicable to this planning artifact; these are source/dependency checks, not executed port behavior.

### 2. P1 — two library hosts are charged to the app shell despite owning library behavior

**Survey:** main rows `LibraryBookPageHost.kt` at survey line 147 and `LibrarySearchPanelHost.kt` at line 152 assign both to **Yabai app / 36**, with the generic note “screen assembly; embedded policy flagged below.” The ownership findings at lines 761–780 name other screen files, but do not identify these hosts' logic or its destination. The survey's accounting rule says a mixed file is charged wholly to its logic destination.

**True:**

- `LibrarySearchPanelHost.kt:24–38,56–83` owns search cancellation/restoration, the “open result” restoration rule, suppression of tag searching inside a series, validation of a tag against available panels, and clearing the search after tag selection. For example, Cancel restores `queryAtOpen`; FilterByTag updates filters only when its panel is allowed and then clears the query. These are FeatureLibrary search/filter rules. Keep only callbacks and visual assembly in Yabai app.
- `LibraryBookPageHost.kt:40–60,72–88` owns the related-book pool (source filtering and identity deduplication), series-container lookup, allowed tag filtering, and the decision between opening a series and applying a series filter. Those computations belong in FeatureLibrary, with source-specific interpretation delegated to the existing model/source helpers. The app can present/dismiss the page.

**Correction:** charge these two files to FeatureLibrary in a separate blocked integration slice, retaining tiny app wrappers in 36. Their source accounting is **181 main lines / 2 files**. This reduces 36 from **2,710 to 2,529** main lines and Yabai app from **3,836 / 17 files** to **3,655 / 15**; FeatureLibrary becomes **295 / 3** rather than **114 / 1**. The instrumented `LibraryTopBarSearchTest.kt` remains charged once to the app UI integration slice, because it tests the composed top bar/search flow. Main and test grand totals are unchanged.

The already-reported `AppModule.kt:854–859,872–877` local → downloaded → remote-cache reader fallback and `UnifiedReaderScaffold.kt:861–920` sync-settings presentation also need explicit extraction owners before 34/36 are runnable. I confirmed those survey concerns; I am not treating them as newly discovered defects. AppCore can own cross-feature resolution; settings presentation belongs in FeatureSettings (with AppCore adapting its source data). Do not carry these bodies into the thin app shell.

**Checked:** read the host implementations, provider closures, scaffold projection and architecture's app-shell/library/settings ownership rules. No behavior test executed; the finding is destination/scope, not output parity.

### 3. P2 — several prerequisites are missing even without the contract cycles

**Survey:** §12, §13, §19, §24 and §30 list the following incomplete Needs.

| Slice / survey says | What is true | Check |
|---|---|---|
| 12: `2; G1` | `RemoteSourceConnectivityPolicy.kt:166` calls the failover predicate from `RemoteServerAddressFailover.kt:43` (11). At lines 163/167 it uses `SourceProgressSyncFailure`, supplied by **queue 7**, in `../data/repository/src/main/kotlin/com/example/unifiedreader/SourceProgressSyncRegistry.kt`. | Read references/definition; command searched the same package in other main modules. Add 11 and 7. |
| 13: `4; reader foundations; G2` | `PendingProgressPush.kt:30,45` uses `decideRemoteProgressSync` and `RemoteProgressSyncDecision` from **queue 7**, `../data/repository/src/main/kotlin/com/example/unifiedreader/RemoteProgressSyncPolicy.kt`. `ProgressPushPlan.kt:51` calls the failover rethrow helper from 11. | Read call sites and helper; declaration scan established owning module. Add 7 and 11, separately from the startup-cycle blocker. |
| 19: `11,14; FeatureDownloads; G1` | `RemoteDownloadQueueWorkSupport.kt:50–61` invokes `SourceProgressSync.supports/syncItem`, whose contract is in **queue 7**, `../data/repository/src/main/kotlin/com/example/unifiedreader/SourceProgressSync.kt`. | Read class body and module definition. Add 7, separately from the cache-helper cycle. |
| 24: `13,15,16,23; …` | `AppCatalogStateCoordinator.kt:55,63,162,170` calls `retainedSeriesKey` from `AppActiveRouteStateBridge.kt:81` (25). It and `AppLibraryActionsCoordinator.kt:15` require `RemoteCoverController` (26). Neither 25 nor 26 is reachable from the original Needs. | Read calls and constructor signatures; checked declared transitive closure. Add 25 and 26 or extract/inject their contracts. |
| 30: `13; journal/reader foundations; G2` | `RemoteAwareJournalReadingSessionRecorder.kt:12,14` has constructor parameters typed as `RemoteItemLocalAvailability` (29) and `RemoteSourceConnectivityPolicy` (12). | Read the entire 32-line file. Add 29/12 for the literal declaration, or explicitly remove these unused constructor parameters during the native rewrite. Both are marked `UNUSED_PARAMETER`; there is no runtime call to either. |

The data/repository contracts intentionally share `package com.example.unifiedreader` with app code. Looking only at import lines misses them. The survey calls 12 a core:model-only area and 19 a downloads/model area; their module-level Calls/imports should name DataRepository as well.

### 4. P2 — the server progress-label helpers import an unscheduled UI prerequisite

**Survey:** §20 and §22 Needs name numerous feature foundations but not YabaiUI; their Calls/imports omit core:ui-components.

**True:** `KavitaSyncSteps.kt:3,20,25` and `GrimmorySyncSteps.kt:3,28` import/call `com.example.unifiedreader.ui.components.appCount`. It is supplied by core:ui-components → **YabaiUI**, from the decomposition of queue 10. None of their original numeric prerequisites reaches 10. Either add YabaiUI foundations explicitly or separate UI label formatting from the server-owned sync steps. Do not copy the formatter into a server target.

**Checked:** command inventoried imports for every file of all proposed slices; read these helpers and inspected `../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppTabPill.kt:100`, which defines `appCount` with `String.format(Locale.US, "%,d", count)`. This is independent of the G1 presentation contract cycle. The missing core:common mapping is already correctly raised by the survey; I did not invent a Swift target for it.

## Corrected queue lines

These are **dependency-faithful corrections to the current source accounting, not an executable topological order**. Existing G1/G2 and named foundations retain their meaning. The added prerequisites are incorporated into the Needs cells, not optional suggestions. Rows with back-edges stay blocked until the specific contracts/composition above are extracted; then replace those back-edges with the actual prerequisite slice IDs and recompute the affected sizes. The survey is reviewed, but its implementation breakdown still needs revision.

The new line 38 holds the two library hosts' behavior; it does not add source lines. Its app-only wrapper fragments are accounted with those files once. Original 37 remains the 413-line exclusion bucket, not an implementation session. Rows not listed below keep their original Needs and remain subject to the survey's existing blockers; no port is marked done.

| # | Lane | Slice | Kotlin | Needs | State |
|---|---|---|---|---|---|
| 8 | B | AppCore survey; independent review complete, dependency/ownership revision required | `app` | | Reviewed — revise queue before implementation |
| 11 | B | AppCore: Shared sessions and request recovery; 659 main / 557 test lines | `app`: exact set in survey §11 | 2; ownership gate G1; 22 (shared cipher contract) | Blocked — contract/composition split required |
| 12 | B | AppCore: Connectivity policy and monitor; 262 main / 58 test lines | `app`: exact set in survey §12 | 2; G1; 7, 11 | Proposed — prerequisites and G1 pending |
| 13 | B | FeatureReaderCore: Reader progress and session persistence; 707 main / 731 test lines | `app`: exact set in survey §13 | 4; FeatureReaderCore, FeatureReaderComics, FeatureReaderPreferences foundations; G2; 7, 11, 28 (startup contract) | Blocked — contract/composition split required |
| 14 | B | FeatureReaderComics: Local comic archive engine; 1,946 main / 997 test lines | `app`: exact set in survey §14 | FeatureReaderCore, FeatureReaderComics foundations; G2; 15 (archive inputs/helpers) | Blocked — contract/composition split required |
| 15 | B | DataRepository: Local import and storage; 1,201 main / 955 test lines | `app`: exact set in survey §15 | 4, 7, 14; FeatureReaderCore, FeatureReaderComics foundations; G2; direct imported APIs: FeatureDownloads foundations; 24, 28 (coordination/startup contracts) | Blocked — contract/composition split required |
| 16 | B | DataRepository: Catalog storage and descriptions; 683 main / 948 test lines | `app`: exact set in survey §16 | 4, 7; FeatureLibrary contracts; G2; 20, 22 (concrete description wiring) | Blocked — contract/composition split required |
| 17 | B | FeatureReaderComics: Remote and downloaded comic engines; 1,484 main / 488 test lines | `app`: exact set in survey §17 | 11, 12, 14, 15; FeatureDownloads, FeatureReaderCore, FeatureReaderComics foundations; G1, G2; 20, 21 (concrete page-source composition) | Blocked — contract/composition split required |
| 18 | B | FeatureLibraryCovers: Cover storage adapters and backfill; 512 main / 336 test lines | `app`: exact set in survey §18 | 11, 14, 15; FeatureLibrary, FeatureLibraryCovers, FeatureDownloads, FeatureReaderCore foundations; G1, G2; 20, 21, 22 (credentials/cache helpers) | Blocked — contract/composition split required |
| 19 | B | FeatureDownloads: Download persistence and scheduling bridge; 233 main / 197 test lines | `app`: exact set in survey §19 | 11, 14; FeatureDownloads foundations; G1; 7, 22 (progress contract/cache helper) | Blocked — contract/composition split required |
| 20 | B | DataKavita: Kavita application adapters; 2,385 main / 4,625 test lines | `app`: exact set in survey §20 | 3, 4, 7, 11, 12, 13, 16, 17, 18, 19; FeatureLists, FeatureJournal, FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderComics, FeatureReaderCore, FeatureReaderEPUB foundations; 22, 23, 27; YabaiUI foundations | Blocked — contract/composition split required |
| 21 | B | DataStump: Stump application adapters; 1,137 main / 1,862 test lines | `app`: exact set in survey §21 | 6, 4, 7, 11, 12, 13, 16, 17, 18, 19; FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderComics, FeatureReaderCore foundations; 22, 23, 27 | Blocked — contract/composition split required |
| 22 | B | DataGrimmory: Grimmory application adapters; 1,723 main / 2,553 test lines | `app`: exact set in survey §22 | 5, 4, 7, 11, 12, 13, 16, 18, 19; FeatureLists, FeatureJournal, FeatureSettings foundations; G1, G2; direct imported APIs: FeatureLibraryCovers, FeatureReaderCore foundations; 23, 27; YabaiUI foundations | Blocked — contract/composition split required |
| 23 | B | AppCore: Application state contracts; 803 main / 634 test lines | `app`: exact set in survey §23 | 20, 21, 22; FeatureLibrary, FeatureLibraryShelves, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings, FeatureJournal foundations; G1; 27 (state DTOs) | Blocked — contract/composition split required |
| 24 | B | AppCore: Coherent library state and paging; 2,657 main / 3,247 test lines | `app`: exact set in survey §24 | 13, 15, 16, 23; FeatureLibrary, FeatureLibraryShelves, FeatureDownloads, FeatureSettings foundations; G2; direct imported APIs: FeatureReaderCore foundations; 25, 26, 28, 36 (extract top-bar contract) | Blocked — contract/composition split required |
| 27 | B | AppCore: Pending progress and journal uploads; 1,019 main / 1,926 test lines | `app`: exact set in survey §27 | 7, 12, 13, 16, 23, 24; FeatureJournal, FeatureDownloads foundations; G2; direct imported APIs: FeatureReaderCore foundations; 29 (availability service) | Blocked — contract/composition split required |
| 29 | B | AppCore: Reader and download application actions; 962 main / 511 test lines | `app`: exact set in survey §29 | 13, 15, 16, 17, 19, 22, 23, 24, 25, 27, 28; FeatureLibrary, FeatureDownloads, FeatureReaderCore, YabaiUI foundations; 32 (toast helper) | Blocked — contract/composition split required |
| 30 | B | FeatureJournal: Journal reader hooks; 164 main / 377 test lines | `app`: exact set in survey §30 | 13; FeatureJournal, FeatureReaderCore, FeatureReaderComics foundations; G2; 12, 29 (or explicitly remove unused constructor parameters) | Blocked — contract/composition split required |
| 31 | B | FeatureLists: Lists state and application integration; 2,138 main / 161 test lines | `app`: exact set in survey §31 | 20, 22, 23, 24, 25, 29, 30; 10; FeatureLists, FeatureLibrary, FeatureLibraryCovers, FeatureJournal foundations; G2; 32, 36 (replace app-owned dependencies) | Blocked — contract/composition split required |
| 34 | B | Yabai app: Dependency wiring and platform entry; 1,126 main / 0 test lines | `app`: exact set in survey §34 | 2, 3, 4, 5, 6, 7, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33; FeatureReaderEPUB, FeatureReaderPDF, FeatureTranslation foundations; direct imported APIs: FeatureDownloads, FeatureJournal, FeatureLibrary, FeatureLibraryCovers, FeatureNavigation, FeatureReaderComics, FeatureReaderCore, FeatureReaderPreferences, FeatureSettings foundations; 36 (final root-screen hookup); resolve reader-access policy owner | Blocked — contract/composition split required |
| 36 | B | Yabai app: Screen hosts and navigation frame; 2,529 main / 642 test lines | `app`: survey §36 excluding `LibraryBookPageHost.kt`, `LibrarySearchPanelHost.kt` | 10, 24, 25, 29, 30, 31, 32, 33, 34, 35; FeatureNavigation, FeatureLibrary, FeatureLibraryShelves, FeatureJournal, FeatureSettings, FeatureReaderCore, FeatureTranslation foundations; G2; direct imported APIs: FeatureDownloads, FeatureLists, FeatureReaderPreferences foundations; 38; resolve embedded settings/presentation ownership | Blocked — contract/composition split required |
| 38 | B | FeatureLibrary: book-page/search behavior; 181 main / 0 separately charged test lines | `app`: `LibraryBookPageHost.kt` (91), `LibrarySearchPanelHost.kt` (90); app wrappers only in shell | 10, 23, 24; FeatureLibrary, FeatureLibraryShelves foundations; replace AppUiState dependency with feature inputs under G2 | Blocked — extract feature inputs and behavior; composed UI tests stay in 36 |

For an implementation-ready replacement, first give the shared session/cipher, startup, archive-input, description-source, sync-result/state, availability and UI-output contracts concrete owning targets and bounded delivery slices. Keep concrete constructors/root-screen hookup in late app assembly. This review does not guess source-line splits for declarations extracted from other mixed files; their existing totals remain whole-file accounting until a revised survey measures that split.

## Mechanical coverage, sizes and totals — passed

Ran a shell-invoked Python check which parsed only the main/test inventory rows, recursively enumerated `.kt` under the four requested source sets, invoked **`wc -l` separately for every file**, and compared path multisets and counts. Repeated mentions in prose and test-to-main mappings were not counted as duplicate inventory rows.

```text
Missing: []
Nonexistent: []
Duplicates: []
wc mismatches: []
main 198 29974
test 88 28868
sharedTest 1 1746
androidTest 3 595
```

All 27 area selectors (11–37) reconcile to the main/test inventory, including test-file counts. §35/37's prose uses theme basenames; those resolve uniquely to the `ui/theme/` paths in the main table and are not nonexistent files. All 26 proposed coding rows match their area totals. Largest proposed slice is 36: **2,710 main lines**, below 4,000. Test volume is a separate accounting column, so §32's 6,750 test lines is not a main-size violation.

| Area | Main files / lines | Test-support files / lines, all test source sets |
|---|---:|---:|
| 11 | 7 / 659 | 3 / 557 |
| 12 | 2 / 262 | 1 / 58 |
| 13 | 7 / 707 | 2 / 731 |
| 14 | 11 / 1,946 | 6 / 997 |
| 15 | 8 / 1,201 | 3 / 955 |
| 16 | 2 / 683 | 2 / 948 |
| 17 | 3 / 1,484 | 1 / 488 |
| 18 | 4 / 512 | 2 / 336 |
| 19 | 2 / 233 | 2 / 197 |
| 20 | 19 / 2,385 | 9 / 4,625 |
| 21 | 11 / 1,137 | 7 / 1,862 |
| 22 | 17 / 1,723 | 6 / 2,553 |
| 23 | 4 / 803 | 2 / 634 |
| 24 | 23 / 2,657 | 11 / 3,247 |
| 25 | 8 / 754 | 2 / 202 |
| 26 | 3 / 1,006 | 3 / 1,129 |
| 27 | 7 / 1,019 | 5 / 1,926 |
| 28 | 10 / 1,101 | 3 / 982 |
| 29 | 7 / 962 | 4 / 511 |
| 30 | 2 / 164 | 2 / 377 |
| 31 | 12 / 2,138 | 2 / 161 |
| 32 | 3 / 1,271 | 6 / 6,750 |
| 33 | 1 / 114 | 0 / 0 |
| 34 | 7 / 1,126 | 0 / 0 |
| 35 | 2 / 804 | 1 / 118 |
| 36 | 10 / 2,710 | 4 / 642 |
| 37 | 6 / 413 | 3 / 223 |

Recomputed every destination row in the Totals section from file rows: all match. Original main totals sum to **198 / 29,974**; test sources sum to **28,868 + 1,746 + 595 = 31,209** lines in **92** files. Original AppCore subtotal is **74 / 10,494 main** and **15,996 test-support lines**. Exclusions are **6 / 413 main**, **3 / 223 test lines**. Ported main work is **192 / 29,561**, plus exclusions gives the stated total. The two-host destination correction above preserves every grand total.

## Destination review coverage

Opened all **124 files outside the AppCore allocation**, including all six exclusions, all 17 Yabai-app files, every per-server, repository and feature-target file, and both YabaiUI files. Inspection was at import/declaration/ownership depth, with implementation bodies read for the findings and representative behavior; it was not a full behavioral audit of all 29,974 lines.

Also read focused AppCore sources across every remaining area: shared failover/session contracts (11), connectivity monitor/policy (12), `AppUiState`/sync-result contracts (23), library refresh/catalog coordination (24), comic-preference coordination (25), cover controller (26), pending uploads/notice controller (27), startup/hydration/sync-time store (28), reader/download/availability actions (29), and ViewModel assembly/toasts (32). This exceeds the 25-file minimum and spans all 27 areas.

**Ownership verdicts:** server-specific API/session/catalog/progress/list adapters belong in their Data target, with G1's shared contracts separated. The format-specific page engines/cache work belongs in FeatureReaderComics. Reader persistence/progress belongs in FeatureReaderCore subject to the documented comic/startup boundary. Local import/catalog composition belongs in DataRepository except for the application-coordination fragment in `LibraryItemActions.kt` and concrete constructors identified above. Feature downloads/journal/lists/tag behavior belongs in the corresponding feature. Android Hilt providers, worker entry-point lookup, Compose listeners and root-screen hookup are rewritten as native assembly/adapters, not copied into Mac logic.

The table below records every required non-AppCore file inspected; “conditional” means the logic owner is sound but the named mixed-file/contracts split is mandatory, not an approval to translate the entire file into that target.

| Area / proposed destination | Files opened | Verdict |
|---|---|---|
| 13 / FeatureReaderCore | `PendingProgressPush.kt`, `ProgressPushPlan.kt`, `ReaderBookEndHold.kt`, `ReaderSessionEntityCodec.kt`, `ReaderSessionHydrator.kt`, `ReaderSessionProgressStoreAdapter.kt`, `RoomReaderSessionStore.kt` | Conditional: shared reader persistence/progress owner is right; extract startup and comic-specific contracts (finding 1). |
| 14 / FeatureReaderComics | `ArchiveComicPageSource.kt`, `ComicArchiveCodecs.kt`, `ComicPageMemoryCaches.kt`, `ComicPagePrefetchJobs.kt`, `ContentArchiveSignature.kt`, `DownloadedRemoteComicArchiveEntryCache.kt`, `DownloadedRemoteComicCacheInvalidationDispatcher.kt`, `DownloadedRemoteComicEntryCacheCoordinator.kt`, `LocalComicPageLoader.kt`, `LocalComicPageSource.kt`, `ReaderMemoryTrim.kt` | Conditional: comics engine/cache owner is right; archive record/helpers must precede import and engine. |
| 15 / DataRepository | `ImportedItemDeletionService.kt`, `LibraryItemActions.kt`, `LocalCoverCache.kt`, `LocalDocumentArchiveParsing.kt`, `LocalDocumentImportProbe.kt`, `LocalDocumentRepository.kt`, `LocalDocumentStore.kt`, `LocalDocumentSupport.kt` | Conditional for import/storage; `LibraryItemActions.kt` contains AppCore coordination (finding 1). |
| 16 / DataRepository | `BookDescriptionRepository.kt`, `RemoteCatalogRepositories.kt` | Repository owner is right; move concrete description-source DI to app assembly. |
| 17 / FeatureReaderComics | `ComicPageSourceCacheController.kt`, `DownloadedRemoteComicPageSource.kt`, `RemoteComicPageSource.kt` | ReaderComics owner is right; concrete server composition must become injected reader contracts. |
| 18 / FeatureLibraryCovers | `DownloadedRemoteCoverCacheBackfillSideEffect.kt`, `RemoteCoverDataSource.kt`, `RemoteCoverVariants.kt`, `SourceCoverRepository.kt` | Cover owner is right; source credentials/cache identity must come through source-owned contracts. |
| 19 / FeatureDownloads | `RemoteDocumentDownloadRepository.kt`, `RemoteDownloadQueueWorkSupport.kt` | Downloads behavior/native scheduling belongs here; Hilt entry-point lookup is app assembly; add repository/shared-helper prerequisites. |
| 20 / DataKavita | `AppKavitaCoordinator.kt`, `KavitaAuthHelpers.kt`, `KavitaBookDescriptionSource.kt`, `KavitaCatalogFetch.kt`, `KavitaCatalogSyncService.kt`, `KavitaCollectionClientAdapter.kt`, `KavitaContentRepository.kt`, `KavitaCoverRepository.kt`, `KavitaJournalSessionClientAdapter.kt`, `KavitaPageSource.kt`, `KavitaProgressSyncService.kt`, `KavitaProgressSyncSupport.kt`, `KavitaReadingListClientAdapter.kt`, `KavitaSeriesMetadataFetch.kt`, `KavitaSessionContracts.kt`, `KavitaSessionSaving.kt`, `KavitaSyncSteps.kt`, `KavitaWantToReadAdapter.kt`, `SharedPreferencesKavitaCredentialStore.kt` | Server-specific logic owner is right; shared cipher/state/presentation helpers remain G1 splits (findings 1, 4). |
| 21 / DataStump | `AppStumpCoordinator.kt`, `SharedPreferencesStumpCredentialStore.kt`, `StumpAuthHelpers.kt`, `StumpCatalogSyncService.kt`, `StumpContentRepository.kt`, `StumpCoverRepository.kt`, `StumpPageSource.kt`, `StumpProgressSyncDiagnostics.kt`, `StumpProgressSyncService.kt`, `StumpProgressSyncSupport.kt`, `StumpSessionContracts.kt` | Server-specific logic owner is right; shared cipher/state/presentation helpers remain G1 splits. |
| 22 / DataGrimmory | `AppGrimmoryCoordinator.kt`, `GrimmoryAuthHelpers.kt`, `GrimmoryBookDescriptionSource.kt`, `GrimmoryCacheHelpers.kt`, `GrimmoryCatalogSyncService.kt`, `GrimmoryCatalogSyncUploads.kt`, `GrimmoryContentRepository.kt`, `GrimmoryCoverRepository.kt`, `GrimmoryCredentialStore.kt`, `GrimmoryJournalSessionClientAdapter.kt`, `GrimmoryMagicShelfClientAdapter.kt`, `GrimmoryProgressSyncService.kt`, `GrimmoryProgressSyncSupport.kt`, `GrimmoryShelfClientAdapter.kt`, `GrimmorySingleServerSupport.kt`, `GrimmorySyncSteps.kt`, `RemoteDocumentReadCache.kt` | Server-specific logic owner is right; shared cipher/cache helpers are not exclusively Grimmory and must be extracted. `RemoteDocumentReadCache` is correctly Grimmory-specific. |
| 30 / FeatureJournal | `JournalRecordingAdapters.kt`, `RemoteAwareJournalReadingSessionRecorder.kt` | Journal hooks owner is right; source capability selection needs source-owned policy; unused constructor dependencies need an explicit rewrite decision. |
| 31 / FeatureLists | `AddToListHost.kt`, `AppBookPageLists.kt`, `AppCblImport.kt`, `AppHomeReadingOrder.kt`, `AppListDownloads.kt`, `AppListFinished.kt`, `AppListLibraryModes.kt`, `AppListsCatalogData.kt`, `AppListsModule.kt`, `AppReaderListContextSaver.kt`, `AppSmartListSave.kt`, `ListsRoute.kt` | Lists logic owner is right; concrete AppViewModel/DI/top-bar wiring stays outside FeatureLists. |
| 33 / FeatureLibrary | `AppLibraryTags.kt` | Tag store/state owner is right; `AppLibraryTagsModule` provider and app-state/Compose host wiring stay in app assembly. |
| 34 / Yabai app | `AppCoroutinesModule.kt`, `AppModule.kt`, `AppPreferencesModule.kt`, `AppTranslationModule.kt`, `MainActivity.kt`, `ReaderDisplayPreferencesModule.kt`, `UnifiedReaderApp.kt` | App destination is right for construction/platform entry only; extract reader access policy and defer root-screen hookup. |
| 35 / YabaiUI | `ui/theme/UnifiedReaderDesignTokens.kt`, `ui/theme/UnifiedReaderTheme.kt` | YabaiUI owner is right; generated tokens control values, native theme mechanisms replace Android resources. |
| 36 / Yabai app | `AppJournalWarmup.kt`, `LibraryBookPageHost.kt`, `LibraryRoute.kt`, `LibrarySearchPanelHost.kt`, `LibraryTopBar.kt`, `ReaderFinishedHost.kt`, `SourceStartRoute.kt`, `UnifiedReaderRoute.kt`, `UnifiedReaderScaffold.kt`, `UnifiedReaderTopBars.kt` | App destination is right for shell/navigation composition only. Two host behavior allocations must change (finding 2); other embedded policy splits remain mandatory. |
| 37 / not ported | `AppUpdatesModule.kt`, `BootstrapSupport.kt`, `ImportedComicArchiveBootstrapper.kt`, `ReaderStateBootstrapper.kt`, `ui/theme/AndroidThemeMode.kt`, `ui/theme/AppLaunchSplashTheme.kt` | All six exclusions hold: APK updater, old Android preference-to-Room migration, AppCompat mode and per-theme Android launch mechanism. |

Additional concrete app-shell verdicts: `AppCoroutinesModule`, `AppPreferencesModule`, `AppTranslationModule`, `ReaderDisplayPreferencesModule`, `UnifiedReaderApp` and the platform portion of `MainActivity` are construction/entry wiring. `AppJournalWarmup` sequences a delayed subscription after library load and journal visibility; this can remain shell lifecycle orchestration with a caller-owned task. `UnifiedReaderRoute` connects lifecycle/import events to owners. `LibraryTopBar` and `UnifiedReaderTopBars` compose kit chrome, but shared primitives/output DTOs cannot remain app-owned when kit targets use them. `ReaderFinishedHost` delegates review decisions to journal APIs; list/next-item presentation and lookup should be handed to its owning feature. `SourceStartRoute` can host onboarding, while first-run persistence/platform package checks need a native adapter rather than Android code in AppCore. `LibraryRoute` navigation keys/transitions can remain thin navigation; browse-derived presentation and filter behavior must use FeatureLibrary. `UnifiedReaderScaffold` can merge screens/callbacks but must delegate settings projection and feature selection rules. These distinctions follow the survey's mixed-file rule rather than treating every annotation or `Context` import as a reason to drop the file.

## Test classification spot-check — passed for the sample

Read these **12 entire test files**, comprising **41 @Test declarations**: nine `port` files (33 cases) and all three `drop` files (8 cases). No sampled classification needs changing.

Paths in the first eleven rows are relative to `../app/src/test/java/com/example/unifiedreader/`; the final row is instrumented.

| File | Survey | Cases | Read result |
|---|---|---:|---|
| `LibraryPagingFeatureTest.kt` | port | 3 | Pure paging-eligibility predicates on domain/AppUiState inputs; no Android harness. |
| `LibraryRouteHeaderTest.kt` | port | 2 | Pure header/catalog-kind results; data fixture helper can be reproduced without the shared Android harness. |
| `LibraryScreenTransitionTest.kt` | port | 5 | Navigation depth/transition enum comparisons; no Compose runtime or framework setup. |
| `ComicPagePrefetchJobsTest.kt` | port | 3 | Caller-scope scheduling/cancellation with coroutine gates; translate scheduler controls, retain assertions. |
| `DownloadedRemoteComicEntryCacheCoordinatorTest.kt` | port | 2 | Empty-cache refresh and stale generation invalidation with fakes/coroutines. |
| `EpubHrefResolutionTest.kt` | port | 7 | String/URI-path resolution cases, including malformed percent escapes; no Android types. |
| `LocalDocumentComicWriterTest.kt` | port | 4 | XML metadata and model mapping; `content://test/doc` is a string fixture, not an Android Uri/Context call. |
| `SolidRarExtractionTest.kt` | port | 3 | Fake archive plus temporary filesystem, retry and retention assertions; no junrar/Android engine dependency in the test. Foundation filesystem substitutes are ordinary porting work. |
| `AppListLibraryModesTest.kt` | port | 4 | Series expansion, magic-shelf rule removal and selected-item differences; pure values. |
| `ui/theme/AppLaunchSplashResourceTest.kt` | drop | 3 | Tests Android vector/animated-vector XML and animation channels; static iOS launch has no corresponding mechanism. |
| `ui/theme/AppLaunchSplashThemeTest.kt` | drop | 4 | Android splash style/resource mappings and Compose colors; per-theme launch splash is explicitly not carried to iOS. |
| `../app/src/androidTest/java/com/example/unifiedreader/LaunchSplashDrawableTest.kt` | drop | 1 | AndroidJUnit4, instrumentation Context, drawable inflation, Bitmap/Canvas pixel checks. |

Also ran an import/usage screen over all **48 `port` rows** for Android, Compose/Lifecycle/Paging, Robolectric and Hilt harness references. No direct such import was found; an `AppReaderListContext` identifier match was a false positive, not Android `Context`. This does not prove that every transitive fixture is platform-independent. The explicitly selected files above were read rather than classified by grep alone.

Recounted **635 unit @Test declarations + 8 instrumented = 643**, shared support has zero. Inventory classifications are **48 port / 41 rewrite / 3 drop** files (the rewrite count includes shared support). No Swift tests were written, ported, weakened, or executed in this review; faithful/weakened/missing port counts are not applicable to a survey. The survey's mixed bootstrap-test exception remains important: preserve current download recovery; dropping legacy migration is not permission to drop recovery.

## Commands and evidence

- `rg` was attempted and unavailable (`zsh: command not found: rg`); used bounded Python/pathlib and `sed` instead.
- Read the required rules/queue and survey. Source reads and scans were bounded to `app/src`, with focused owning-declaration checks in `core`, `data` and `feature` main sources.
- Inventory command parsed Markdown rows, called `subprocess.check_output(["wc", "-l", path])` for each Kotlin file, checked actual paths/duplicates/counts, then grouped by area and destination. Final count output is reproduced above.
- Import/declaration command scanned all 198 main files, mapped package imports to the AGENTS targets, compared Needs including transitive reachability, and checked same-package declarations in data/repository. Candidate lexical matches were reviewed manually before inclusion.
- Graph check final output:

```text
Declared numeric graph cycles: []
With source-verified edges, cyclic components: [[11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 36]]
All main slice totals <= 4000: 2710
```

- Test-declaration recount: `test 635`, `sharedTest 0`, `androidTest 8`.
- Final `git diff --stat` was empty (no tracked-file modifications). `git status --short` showed only the new review and the pre-existing untracked survey:

```text
?? reviews/app-core-survey-review.md
?? reviews/app-core-survey.md
```
- No `kit-test.sh`, Android build or simulator run: this task permits only a review artifact and changes no implementation. Running a Swift suite would not validate a Kotlin survey's ownership graph. No scratch source files were created.

## What was not checked

- Full behavior of every method in all 198 main files; long files were inspected at ownership/dependency depth with targeted bodies. This is not a line-by-line port or performance review.
- Full assertions/transitive fake dependencies of the other 80 test/support files. All their inventory paths, line counts and classification labels were mechanically accounted; only the 12-file sample was read in full for classification.
- Android runtime, Hilt resolution, WorkManager behavior, real server calls, migrations, UI rendering, archive decoding, native Swift target compilation, and parity fixtures. There is no Swift implementation of these proposed slices under review.
- A compiler-resolved exhaustive call graph. The review combines all-file import scanning with verified same-package edges; unreported further edges may remain. No cycle-free Swift target graph is claimed until contracts are actually assigned.
- Final owning-target decisions for all G1/G2 extractions, core:common mapping, or the feature-foundation queue decomposition. These require the revised survey/plan; this review does not silently introduce targets or dependencies.

## Session / plan handoff

Created **`ios/reviews/app-core-survey-review.md` only**. All 290 Kotlin paths and line counts were covered mechanically; 124 mandatory non-AppCore destinations plus AppCore representatives were opened as described. Zero tests ported/added/executed; no behavior changes, commits, branches, signing or Android files touched.

`../IOS_PORT_PLAN.md` should link this review and record slice 8 as **survey reviewed; dependency/ownership revision required**. Preserve the verified 29,974 main and 31,209 test-support totals. Use the corrected blocked rows above as revision input; add an executable queue only after the named contract/composition splits and feature prerequisites have actual providers. Do not mark the proposed AppCore/feature implementation slices complete. The plan and original survey were not edited.
