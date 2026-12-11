# Slice 63 — independent Stump-removal review

Reviewed `git diff HEAD -- .` against Android `09029a17..ac9a06d1`, including the coder's `stump-removal-swift.md`. Baseline Swift HEAD: `70bece7487a537ed7c42621104ef78bc92a9d421`. Regenerated CoreModel JSON and the Kotlin fixture-writer changes were treated as supplied inputs.

## Findings

### P2 — The download test no longer detects inclusion of a running source

- Swift: `YabaiKit/Tests/FeatureDownloadsTests/DownloadLogicAddedTest.swift:63–68` (`added_waitingSourcesKeepFirstSeenOrderAndQueuedCancelIsImmediate`).
- Kotlin contract: `../feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/RemoteDownloadQueueController.kt:258–261` at `ac9a06d1`; only Queued and PausedConnectivity entries contribute. This is a Swift-added regression test, not a missing Kotlin test port.
- Input now: paused Grimmory, queued Kavita twice, running Grimmory. The change replaces the paused Stump source with the same source already used by the running entry.
- Correct Kotlin/Swift result: `[GRIMMORY, KAVITA]`. An incorrect implementation that removes the status filter and simply deduplicates **all** entry sources now produces exactly that result too. Before the change, the running-only Grimmory source made that incorrect result distinguishable. The cancel assertions remain intact.
- Scratch verification **ran**: `Slice63DownloadsReviewScratch.runningSourceExclusionIsMaskedByReplacement`. It confirmed the masking with the current input, then used queued Kavita plus running Grimmory: the production Swift returned `[KAVITA]`, while the deliberately unfiltered oracle returned `[KAVITA, GRIMMORY]`. Production code was not modified.
- Restore a separate two-server case in which one server has only a Running entry. The inventory's “assertions maintained” description currently overstates the retained coverage.

### P2 — The reorder regression no longer checks skipping a disconnected first server

- Swift: `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift:47–53` (`reorder`).
- Kotlin contract: `../feature/navigation/src/main/java/com/example/unifiedreader/feature/navigation/SourceNavigationStateCoordinator.kt:10–14` at `ac9a06d1`: startup uses the first **visible/connected** source. This case is another Swift-added regression.
- Input now: only Grimmory connected; reorder to `[GRIMMORY, GRIMMORY]`, normalized to `[GRIMMORY, KAVITA, LOCAL]`.
- Correct Kotlin/Swift startup: `GRIMMORY`. An incorrect implementation that takes the first raw source whenever the connected set is nonempty now passes this assertion as well. Previously only Stump was connected while Grimmory remained first, so this test distinguished those behaviors. The saved-connection and normalization assertions are still present.
- Scratch verification **ran**: `Slice63NavigationReviewScratch.startupConnectionFilteringIsMaskedByReplacement`. With the current input, the raw first source equals the production startup. With only Kavita connected and the same reorder, production Swift returns `KAVITA`, while the raw first source is `GRIMMORY`.
- Use connected Kavita for this reorder case, or add that separate case, to retain the original independent assertion. This is a coverage regression, not an observed production navigation defect.

### P3 — Four prefetch ports use a different source from the updated Kotlin tests

- Kotlin: `../feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryVisibleCoverPrefetcherTest.kt:112–122`, especially line 116, at `ac9a06d1`.
- Swift: `YabaiKit/Tests/FeatureLibraryTests/LibraryVisibleCoverPrefetcherTest.swift:76–82`, especially line 80.
- Android changed the shared `remoteItem` helper from Stump to **Kavita**; Swift changed it to **Grimmory**. All four cases (`test0` through `test3`) use that helper. The coder's inventory describes the Grimmory replacement, but it does not match the specified Android revision.
- Concrete forward-scroll input: six remote CBZ items, visible slots 0–5, limit 2. Kotlin expects Kavita targets `item-4`, `item-5`; the Swift port exercises Grimmory targets with those IDs. The source remains part of each returned target's item.
- Scratch verification **ran**: `Slice63LibraryReviewScratch.prefetchPortUsesDifferentSourceFromAndroid`. It checked the helper and ran the forward-scroll case for both supported servers; both currently return the expected IDs and preserve their respective source. No current prefetch runtime defect was demonstrated.
- Change the shared Swift helper to Kavita to preserve the Kotlin inputs; any Grimmory coverage can remain an additional case.

## Test accounting

Counts refer to declarations, not expanded parameterized invocations, and to the slice's affected files rather than entire modules.

- Recounted at `ac9a06d1`: **207 Kotlin tests** in the coder's affected-file inventory. **159** are in files with Swift counterparts. At the removal delta, **155 retain the Kotlin cases**, while **4 have the prefetch input mismatch above**. The 155 include two existing state-level counterparts to Android prefetch instrumentation; native Compose execution is not claimed.
- **0 surviving in-scope Kotlin cases newly missing**. **48 lack counterparts already**: 35 historical Android database migration tests and 13 deferred Kavita progress-sync tests. These are not new omissions from this slice.
- Separately, **2 Swift-only regression cases are weakened**, as demonstrated above. The four prefetch assertions are retained but their source input differs.
- **50 Swift test declarations removed**: 33 in DataStumpTests; the partial-catalog port plus 8 Swift-only partial-fetch/cancellation/concurrency tests; 7 Android-removed core/library cases plus the Swift-only empty-Stump-container regression. The removed cases exercise the removed implementation. Mixed tests retain their surviving assertions.
- **10 permanent declarations added**, including the new Android stored-STUMP catalog test; **9 existing declarations** now run against both BOOKORBIT and STUMP. Three reviewer scratch declarations were added temporarily, run, and removed.
- Spot-checked retained assertions in `coversAndWording`, `downloadMembers`, `SwiftParityTests.seriesContainersPreserveSourceSpecificCoversAndAggregates`, repository `literalIdentityAndValueTypes`, `seriesMemberLookupsForContainersIssuesAndStandaloneSources`, failover URL cases, two-phase connectivity isolation, book-page actions, book-host containers, settings addresses/action forwarding, and the download/navigation cases above. No other dropped surviving assertion was identified in those checks.

## Production and persistence checks

No production behavior mismatch was demonstrated for Kavita, Grimmory or Local.

- All **18 changed Kotlin main files** in the requested diff were accounted for. The enum, profile/default URLs, series grouping, list-rule hint, SQL allowlist, cover directory constants, empty-state text and navigation icon removals match. The surviving three Swift profile bodies are byte-for-byte unchanged from HEAD. CoreModel fixture tests read and compare the regenerated JSON successfully.
- The comment-only changes in `LibraryFilterPanels`, `LibrarySeriesRoots`, `ServerTimestamps`, `RemoteCacheNames`, `LibraryGridCoverCard`, `LibraryBookPageHost` and `SourceSettingsEntry` need no additional Swift behavior change. The Swift book host already uses the remaining grouping profile.
- `AppActiveRouteStore`, `AppLibraryAutoRefreshCoordinator` and `AppListLibraryModes` have no current Swift counterparts. The first file's legacy selected-series-key cleanup remains for its future port; the other two Android changes are comments. DataStump, its tests/package references and Stump partial-catalog support are deleted. No AppStump target existed.
- Case-insensitive searches found **no Stump reference** in `YabaiKit/Sources`, `YabaiKit/Package.swift` or `AGENTS.md`. Remaining Swift test references are deliberate removed-value cases or opaque legacy reader IDs. The two remaining JSON cases are `remoteItemSourceType("stump:item:1:2") → null` and source-label fallback `"STUMP" → "STUMP"`.

The coder's persisted-source inventory covers the source-name readers found by the broader scan, including `SourceType.init(rawValue:)` references and the generic tag decoder:

| Decoder / owner | Inspected Swift locations | Obsolete-source behavior |
|---|---|---|
| Catalog entities and cached/projected rows | `CoreDatabase/RemoteCatalogEntityMappers.swift:34,47,103,129,198,224`; `RemoteCatalogTransactions.swift:23,38,61`; `CatalogSourceTypes.swift:3` | Optional mappers reject; known-source SQL excludes; rebuild guards do not trap. Raw catalog rows survive reads. |
| Journal rows and repository | `CoreDatabase/JournalEntityMappers.swift:6,57,112`; `FeatureJournal/JournalStore.swift:98` | Drop from domain snapshots; known-source refresh preserves hidden raw rows. |
| Download outer and nested source names | `FeatureDownloads/DownloadEntryEntityMapper.swift:7,68` | Hide the whole batch; retained rows/files are covered by the integration tests. |
| Server shelves and user-list entries | `FeatureLists/ServerShelves.swift:445`; `UserListStore.swift:213` | Optional mapping omits unknown entries. |
| List preferences, smart filters and route restoration | `FeatureLists/ListPreferences.swift:252–254`; `SmartLists.swift:168`; `ListsBrowse.swift:161` | Unknown enum choices omitted; unknown smart filter is nil; route filter falls back to All. |
| Startup/live navigation order and connected snapshot | `FeatureNavigation/SourceNavigationPreferencesStore.swift:103–109` | Ignore obsolete names and normalize the known order. |
| Library browse keys | `FeatureLibrary/LibraryBrowsePreferencesCodec.swift:21,211` | Iterate only known sources. |
| Library tag-choice rows | `FeatureLibrary/tags/LibraryTagChoiceStore.swift:60,82` | Generic guarded enum lookup omits obsolete source rows. |
| Sync timestamp keys | `AppCore/SourceSyncTimes.swift:43` | Iterate known sources; known-source writes retain obsolete stored keys. |
| Settings page keys | `FeatureSettings/SettingsPage.swift:50` | Unknown page is nil. |
| Item-ID prefixes and fixture enums | `CoreModel/DomainModels.swift:156`; `Tests/CoreModelTests/FixtureSupport.swift:150–156` | Unknown prefix is nil; typed fixture enum throws `FixtureFailure`. |

Paths in the table are relative to `YabaiKit/Sources` unless marked `Tests`. Reader mode/direction and per-item state use opaque IDs, not source-name decoding; preserving their old keys follows Kotlin. `KeychainSourceSessionStore` decodes string fields via a caller-provided session adapter, not `SourceType`. There is no `SourceType: Codable` conformance or forced source-lookup unwrap in these paths. No missing source-name store was found.

## Validation and limits

All 15 filtered target runs exited 0: **1,585 reported tests**, including the three temporary scratch tests (1,582 permanent tests). The existing **13 skips** were unchanged: two Kotlin-scanner tests, one opt-in real-Keychain test, two iPhone-only library tests, three documented stale shelf UI expectations, three settings platform/migration exclusions, and two Metal tests without an available device. No skip was added by this review.

Commands run:

```sh
git diff 09029a17..ac9a06d1 -- ../core ../data/repository ../feature ../app/src/main
git diff HEAD -- .
git show ac9a06d1:<Kotlin path>
git diff --check HEAD -- .
scripts/kit-test.sh --disable-automatic-resolution --filter CoreModelTests
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureDownloadsTests
# Once per remaining target below, after the build including all scratch tests:
scripts/kit-test.sh --skip-build --disable-automatic-resolution --filter <TargetTests>
```

Python/grep searches supplemented the diffs (`rg` is unavailable). `git diff --check` produced no output. Exact final test lines:

| Filter | Final output |
|---|---|
| CoreModelTests | `✔ Test run with 172 tests in 57 suites passed after 9.843 seconds.` |
| CoreDatabaseTests | `✔ Test run with 70 tests in 12 suites passed after 1.422 seconds.` |
| DataRepositoryTests | `✔ Test run with 155 tests in 25 suites passed after 0.687 seconds.` |
| FeatureLibraryTests | `✔ Test run with 367 tests in 69 suites passed after 10.984 seconds.` |
| FeatureLibraryCoversTests | `✔ Test run with 32 tests in 6 suites passed after 0.466 seconds.` |
| FeatureLibraryShelvesTests | `✔ Test run with 68 tests in 15 suites passed after 1.778 seconds.` |
| FeatureNavigationTests | `✔ Test run with 22 tests in 6 suites passed after 0.037 seconds.` |
| FeatureSettingsTests | `✔ Test run with 78 tests in 16 suites passed after 0.013 seconds.` |
| FeatureJournalTests | `✔ Test run with 137 tests in 15 suites passed after 3.516 seconds.` |
| FeatureListsTests | `✔ Test run with 73 tests in 15 suites passed after 0.109 seconds.` |
| FeatureReaderCoreTests | `✔ Test run with 114 tests in 21 suites passed after 1.143 seconds.` |
| FeatureReaderPreferencesTests | `✔ Test run with 37 tests in 9 suites passed after 0.021 seconds.` |
| FeatureDownloadsTests | `✔ Test run with 84 tests in 12 suites passed after 0.093 seconds.` |
| AppCoreTests | `✔ Test run with 49 tests in 4 suites passed after 0.019 seconds.` |
| YabaiUITests | `✔ Test run with 127 tests in 21 suites passed after 3.735 seconds.` |

Library, Navigation and Downloads counts each include one scratch test. The whole kit suite and DataLocalTests were not run. No Android tests, simulator/device rendering, actual legacy-device upgrade or live server/Keychain operation was executed; Android results above come from source and test assertions at the requested commit. The scratch tests ran Swift locally. No iOS-only API was introduced or relied on by this review.

## Files and plan update

Only `ios/reviews/stump-removal.md` is retained from this review. The coder's changes and supplied fixtures were left unchanged; scratch files were deleted.

`../IOS_PORT_PLAN.md` should record: slice 63 reviewed against `ac9a06d1`; no production removal mismatch found; restore the two Swift regression checks and align the four prefetch inputs before closing the review. Keep the existing app-route cleanup deferral and Claude's full-suite/device verification gate. This review does not edit the plan.
