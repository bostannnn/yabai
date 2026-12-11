# Slice 62 review — R catch-up, part 2

Reviewed the working-tree Swift changes, including untracked additions, against Kotlin `09029a17` and the refactor diff `0f474ad9..09029a17`. The scoped Kotlin feature, app, data/repository and source/core trees have no diff from `09029a17` in this checkout.

**Three findings: two test-fidelity gaps affecting three new cases, and an incomplete server-reference inventory. No production behavior mismatch was demonstrated in the reviewed refactor.** The nine requested test targets pass. Correct the test assertions and inventory before marking the slice fully reviewed.

## Findings, highest severity first

### 1. P2 — Preserve the whole prepared value in the two TypedRemoteSource test ports

- Kotlin: `source/core/src/test/java/com/example/unifiedreader/TypedRemoteSourceTest.kt:24`, `:28`, `:44`.
- Swift: `YabaiKit/Tests/AppCoreTests/TypedRemoteSourceTest.swift:23`, `:27`, `:39`.
- Kotlin checks that the executed preparation is the **original preparation object**, both after preparing another request and when forwarding sync. Swift checks only request identity, plus fallback-session identity for the first connect execution. The prepared `activeConnection`, `successConnectionMessage` and `failurePrefix` are never checked; the second connect and sync checks also omit the fallback session.
- Concrete negative-control input: a preparation retaining the original request and fallback session but carrying username `other-reader`, success message `Wrong connection message`, and failure prefix `Wrong failure prefix`. A second control keeps the request but drops the fallback session.
- Kotlin result: the original `assertSame(original, executed)` / `assertSame(preparation, executed)` rejects a substituted preparation. Swift result: the corresponding request/session predicates accept the first control, and the sync request-only predicate accepts the second. This weakens **two cases** beyond the necessary reference-to-value adaptation.
- Verification: **ran** temporary `Slice62ReviewScratchTest.preparedValueAssertionsNeedAllFields`. The negative controls passed those narrowed predicates while differing in the omitted fields. The same scratch test exercised the real `TypedRemoteSource` binding and checked every prepared field successfully. This is a test-coverage finding, not evidence that the current binding corrupts preparations. Kotlin assertions were inspected, not executed.
- Fix: capture and compare every field of the original ready value for both connect executions and sync; retain the request/session identity sentinels. No production change is needed for this finding.

### 2. P2 — The Settings ordering test no longer verifies that actions survive reordering

- Kotlin: `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/SourceSettingsOrderTest.kt:23`.
- Swift: `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift:28`–`:35`; fixture callbacks at `:15`–`:20`.
- Kotlin requires the exact original `SourceSettingsEntry`, which also preserves its `actions`. Swift compares the connection, connectivity, library rows and sync date but never checks actions. All supplied callbacks are no-ops.
- Concrete negative-control input: reorder `[KAVITA, GRIMMORY, STUMP]` into `[STUMP, GRIMMORY, KAVITA]`, then replace the first entry's callbacks with Kavita callbacks while retaining all Stump data fields.
- Kotlin result: a replacement entry fails the identity assertion. Swift result: every field predicate in the port still passes, although invoking the first entry's connect callback targets Kavita rather than Stump. This weakens **one case**.
- Verification: **ran** temporary `Slice62SettingsReviewScratchTest.orderPreservesActionsButCurrentAssertionsDoNotCheckThem`. Distinct recording callbacks proved that the current production sorter preserves the proper actions, and that the altered control passes the port's data comparisons. Kotlin was inspected, not executed.
- Fix: give the entries observable callbacks and verify that the reordered entries retain their original actions, including optional actions where present. Keep the existing data-field checks.

### 3. P3 — The claimed exhaustive server-name inventory omits production references

- Report: `reviews/r-catch-up-2-swift.md:392`–`:396` claims every matching source/test line is listed.
- Example Kotlin: `feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/covers/RemoteCoverStorageDirectories.kt:8`–`:15`.
- Example Swift: `YabaiKit/Sources/FeatureLibraryCovers/RemoteCoverStorageDirectories.swift:19`–`:24` contains all six server-named directory constants; none appears in the inventory.
- Input/check: case-insensitive `kavita|stump|grimmory` scan of Swift under `YabaiKit/Sources`, `YabaiKit/Tests` and `Yabai`, excluding the production DataKavita/DataGrimmory/DataStump and AppKavita/AppGrimmory/AppStump directories. This uses the inventory's stated scope, including test targets.
- Expected: each matching line has an inventory entry and reason. Actual: **3,178 matching lines, 2,437 listed; 11 production lines and 730 test lines omitted**. Existing entries have valid file/line references.
- Verification: **ran** temporary `Slice62ReviewScratchTest.serverReferenceInventoryIsComplete`; the completeness assertions failed with those counts. A separate Python scan produced the same counts. This is a report defect, not a runtime difference between the directory constants.

All omitted production references and their applicable reasons:

| Swift location | Missing reference | Reason it can remain |
|---|---|---|
| `CoreDatabase/CatalogSourceTypes.swift:3` | SQL names `KAVITA`, `STUMP`, `GRIMMORY` | The explicit SQL allowlist is intentional and belongs to slice 61. |
| `CoreModel/DomainModels.swift:5` | Source enum cases | CoreModel owns source identities. |
| `CoreModel/DomainModels.swift:201` | `kavitaCatalogSeriesKey` declaration | Canonical model metadata, retained in the Kotlin model. |
| `CoreModel/SeriesGrouping.swift:23`, `:59` | `kavitaSeriesCoverUrl` call/declaration | Source-owned policy inside CoreModel's grouping profile. |
| `FeatureLibraryCovers/RemoteCoverStorageDirectories.swift:19`–`:24` | Six cover-directory constants | Existing persisted directory names; the Kotlin file still declares the same constants and R does not change it. |

Paths in this table are under `YabaiKit/Sources/`. Regenerate the inventory with case-insensitive matching, including bare enum names, uppercase constant identifiers and lower-camel-case helpers. The omitted test references are test inputs, helpers or assertions, but the stated exhaustive list must include them or explicitly change its scope. The reasons given for the **listed** production references hold: profiles/model policy, unchanged sample data, the explicitly deferred Stump partial-fetch owner, the Kotlin-retained Kavita ordered-scope branch, and unchanged UI/icon/example content. AppCore production has no server-name matches.

## Coverage and caller handoff

Compared each changed Kotlin production file mapped to an existing Swift file, including its unchanged surrounding callers where needed. Compared old app blobs with their new module blobs before treating moves as no-ops.

| Area | Kotlin files/behavior checked | Result |
|---|---|---|
| FeatureLibrary | `LibrarySourceIndex`, `LibraryDerivedState`, `LibraryDerivedStateComputer`, `LibraryBookPageModel`, `LibraryCoverPreloadTargets`, `LibraryPageCounts`, `LibrarySeriesContinuationResolver`, `LibraryWindowBadges`, `RemoteDownloadActionAvailability`; app `LibraryBookPageHost` | Keyed source selections/grouping and profile reads match the new Kotlin. Progress, ratings, last-read aggregation, page counts, continuation, download tracking and window badges use the source's grouping. The remaining `.KAVITA` ordered-browse-key condition is also present in Kotlin. |
| FeatureLibraryShelves | `LibraryShelvesStateComputer` | Profile-based choice between remote and metadata series grouping matches. |
| FeatureNavigation | `SourceNavigationPreferencesStore` | Empty order falls back to the first declared source, matching Kotlin. |
| FeatureDownloads | `DownloadEntryEntityMapper`, `DownloadQueueStore`; app `RemoteItemLocalAvailability` | Unknown outer sources or any unknown nested action hide the whole persisted batch. Reads, overlap/retry paths and controller/worker operations see the filtered entries. Known malformed data still throws. Read-cache selection uses the item's source. |
| FeatureJournal | `JournalModels`, `JournalSourceOrder`, `JournalStateComputer`, `JournalStore` | Nullable mappers/filtering, profile-based local-write sync state and live rail ordering match. Existing store observations and per-source lookup callers retain the required filtering. |
| FeatureSettings | `SourceSettingsEntry`, pure ordering extraction from `SettingsScreen`, `SourceStartFlow` | Profile defaults/copy and declaration-order completion of rail order match. Finding 2 concerns tests only. |
| DataRepository catalog | app `RemoteCatalogRepositories`, including Swift's split `RemoteCatalogPaging` | Nullable collection/single reads and source-keyed series lookups match. Paged rows throw on unexpected nil mapping instead of being silently dropped after counting. |
| DataRepository shared access | Moves of `EncryptedCredentialStore`, `EncryptedSourceSessionStore`, `RemoteAccessSessionSupport`, `RemoteServerAddressFailover`, `RemoteSourceConnectivityPolicy`, `ServerBaseUrlValidation`, `SourceSessionContracts`, `TokenRefresh`; new `RemoteCacheNames` | Behavioral change in asset-path recognition uses profiles. Cache-name helpers match receiver-dependent defaults and explicit nil overloads. Other applicable changes are visibility/moves; the existing Keychain adaptation remains. The cache-name extraction was also compared with old app `SourceCoverRepository`. |
| FeatureReaderComics | Moves of `ComicPageMemoryCaches`, `ComicPagePrefetchJobs`, `RemoteComicPageSource`; `ReaderMemoryTrim` and extracted `ReaderMemoryTrimRequest` | No omitted behavioral delta found. Existing internal cache/prefetch visibility is sufficient because their Swift consumers remain in the same target. |
| AppCore / source/core | `RemoteSource`, `TypedRemoteSource`, `RemoteSourcePreparation`, `RemoteSourceHealthCheck`, `RemoteServerAddressPreference`; `RemoteSourceConnectionSupport`, `RemoteSourceErrorMessage`, `ProgressPushWarningMessage`, `RemoteCoordinatorSupport`, `SourceSyncResults`; retained `associateNotNull` | New contracts/default dispatch and bound typed preparation match. Hydration/error/warning extractions preserve existing behavior. Findings 1 and 2 do not establish production defects. |
| Pure moves / other owners | `DownloadedRemoteComicCacheInvalidationDispatcher`, `RemoteDocumentDownloadRepository`, `StumpPartialCatalogFetchSupport` and their applicable moved tests | Pure moves need no behavioral rewrite. Existing Swift owners/deferred Stump move are preserved. |

All **89** slice-61 handoff references are present in slice 62's handoff table: **52 production sites and 37 test sites**. Checked the affected functions against the new Kotlin, not just the table descriptions. No old fixed-source compatibility branch remains in those production sites where Kotlin has removed it. Nullable mapper uses already updated in slice 61 remain appropriate; changing them again was unnecessary.

`git diff --stat 0f474ad9..09029a17 -- ../data/kavita ../data/grimmory ../data/stump` is empty. Those API-client targets are unchanged by R.

## Test fidelity and execution

Inventory of Kotlin unit tests in the nine requested modules at `09029a17`:

| Module | Test files | `@Test` cases |
|---|---:|---:|
| feature/library | 40 | 227 |
| feature/library-shelves | 6 | 30 |
| feature/navigation | 4 | 13 |
| feature/downloads | 5 | 49 |
| feature/settings | 15 | 55 |
| feature/journal | 8 | 88 |
| feature/reader-comics | 20 | 133 |
| data/repository | 11 | 44 |
| source/core | 3 | 21 |
| **Total** | **112** | **660** |

These are module inventories, not a claim that this review re-audited every historical test port. The specifically requested changed/new test files contain **78 Kotlin cases**:

| Test file | Kotlin cases | Faithful / retained for the reviewed delta | Weakened | Partial / deferred |
|---|---:|---:|---:|---:|
| UnknownDownloadSourceTest | 3 | 3 | 0 | 0 |
| JournalSourceOrderTest | 3 | 3 | 0 | 0 |
| LibrarySeriesStateTest | 3 | 3 | 0 | 0 |
| SourceSettingsOrderTest | 3 | 2 | 1 | 0 |
| TypedRemoteSourceTest | 3 | 1 | 2 | 0 |
| LibraryBookPageModelTest | 18 | 18 | 0 | 0 |
| LibraryDerivedStateComputerTest | 17 | 17 | 0 | 0 |
| LibraryItemCardsTest | 13 | 13 | 0 | 0 |
| LibraryWindowBadgesTest | 3 | 3 | 0 | 0 |
| app RemoteCatalogRepositoriesTest | 10 | 10 | 0 | 0 |
| app UnknownJournalSourceIntegrationTest | 2 | 1 | 0 | 1 |
| **Total** | **78** | **74** | **3** | **1** |

No whole case is missing. For the 61 existing cases in the five changed test files, the R changes are API/call-site substitutions: source arguments and expectations are retained, and this slice does not remove existing assertions. The new-case total is **13 faithful, 3 weakened, 1 partial**, rather than the coder report's 16 complete plus 1 partial.

Acceptable adaptations: `LibrarySeriesStateTest` checks cache-hit counters in addition to value equality, preserving the Kotlin cache identity intent. Cancellation uses Swift `CancellationError` type checking; results use value equality where the Swift model is a value. Findings 1–2 concern omitted observable fields/callbacks, not the lack of JVM identity itself.

`UnknownDownloadSourceTest` retains all sources/statuses, both encodings, mixed known/unknown batches, counts, scheduling/worker/retry/remove/clear behavior, stored rows and file contents. The journal integration port preserves the full first case and the second case's raw-cache preservation assertions. Its actual Grimmory/Kavita push calls, pushed-session timestamps, known-session CLEAN transition and pushed-call count remain explicitly deferred to the server integration owner; FeatureJournal cannot take those server dependencies.

The 35 cases in the seven applicable moved test files remain present: EncryptedSourceSessionStore (3), RemoteAccessSessionSupport (2), RemoteServerAddressFailover (7), RemoteSourceConnectivityPolicy (2), RemoteCoordinatorSupport (16), RemoteDocumentDownloadRepository (2), ComicPagePrefetchJobs (3). Their Kotlin moves are unchanged; existing Keychain/platform adaptations were not newly altered.

Three permanent Swift-specific cases were added by the coder: literal/insertion-independent selection cache keys, cache-name overload defaults, and erased source/session-flow dispatch including nil emissions. The reviewer added **three temporary scratch tests**, ran them and deleted both scratch files. No reviewer test remains in the tree.

Final targeted run: **1,146 registered tests, 18 existing skips, no failures**, exit **0**. Counts by target: FeatureSettings 77, FeatureReaderComics 289, FeatureNavigation 20, FeatureLibrary 305, FeatureLibraryShelves 53, FeatureJournal 107, FeatureDownloads 83, DataRepository 164, AppCore 48. The existing skips concern platform/device cases, prior port decisions/stale UI assertions, and the real-Keychain test. No newly requested case was skipped by this run. CoreCommon was not selected, so the known sandbox-only `LibraryPreferencesAdditionsTest` failure was not exercised.

## Commands and final output

Read `AGENTS.md`, applicable architecture/port-plan sections, both coder reports, the scoped Kotlin diffs and moved-file comparisons. `rg` is unavailable; used scoped git/Python/grep searches instead.

```sh
git diff HEAD -- YabaiKit/Sources
git diff 0f474ad9..09029a17 -- <scoped Kotlin paths>
git diff 0f474ad9:<old app path> 09029a17:<new module path>
git diff --stat 09029a17 -- ../feature ../source/core ../data/repository ../app
git diff --stat 0f474ad9..09029a17 -- ../data/kavita ../data/grimmory ../data/stump
scripts/kit-test.sh --filter 'Slice62ReviewScratchTest|Slice62SettingsReviewScratchTest'
scripts/kit-test.sh --filter 'AppCoreTests|FeatureSettingsTests'
scripts/kit-test.sh --filter 'FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureNavigationTests|FeatureDownloadsTests|FeatureSettingsTests|FeatureJournalTests|FeatureReaderComicsTests|DataRepositoryTests|AppCoreTests'
git diff --check
```

Scratch evidence (the inventory failure is intentional review evidence):

```text
✔ Test orderPreservesActionsButCurrentAssertionsDoNotCheckThem() passed
✔ Test preparedValueAssertionsNeedAllFields() passed
Slice62 inventory: 3178 matches; 11 missing production lines; 730 missing test lines
✘ Test serverReferenceInventoryIsComplete() failed with 2 issues.
```

Final run after removing scratch files, exit 0:

```text
Build complete! (7,98 secs)
✔ Test run with 77 tests in 16 suites passed after 0.006 seconds.
✔ Test run with 289 tests in 41 suites passed after 0.528 seconds.
✔ Test run with 20 tests in 5 suites passed after 0.016 seconds.
✔ Test run with 305 tests in 56 suites passed after 3.093 seconds.
✔ Test run with 53 tests in 11 suites passed after 0.163 seconds.
✔ Test run with 107 tests in 11 suites passed after 0.054 seconds.
✔ Test run with 83 tests in 11 suites passed after 0.078 seconds.
✔ Test run with 164 tests in 26 suites passed after 0.301 seconds.
✔ Test run with 48 tests in 4 suites passed after 0.012 seconds.
```

`git diff --check`: exit 0, no output. Production diff remains byte-for-byte identical to the saved review-start diff.

## Not checked / deferred

- Kotlin/Gradle tests were not run and Kotlin-generated fixtures were not regenerated. Kotlin expected behavior here comes from the pinned source/assertions; Swift execution is reported separately.
- No simulator/device build, real server/network integration, or real-Keychain validation. No iOS-only API was added or required by the review.
- No full-kit run outside the nine requested targets; no claim about the full suite's current CoreCommon/DataLocal behavior.
- Compose-only changes with no existing Swift counterpart remain outside this logic catch-up: JournalScreen/JournalStatsContent presentation forwarding, LibraryTagsSettingsContent and FilterChipsSettingsPage/SettingsScreen views.
- Unported app coordinators/screens and explicitly deferred source/core contracts remain with their plan owners: PendingProgressPush/ProgressPushPlan, ReaderProgressEntityCodec/ReaderSessionProgressStoreAdapter, cover contracts/repository/variants, SourceComicPages, SourceDocumentReadCache and Hilt RemoteSourceKey. The supplied minimal read-cache probe remains sufficient for the already-ported availability helper.
- Historical behavior outside the refactor delta, exotic Unicode/calendar inputs, and all prior skipped UI assertions were not re-audited.

## Session changes and plan handoff

**Only persistent reviewer change:** created `ios/reviews/r-catch-up-2.md`. Temporary scratch tests were removed; production code, existing tests, coder report, Android, dependencies, signing and the plan were not changed. No commit, push or branch operation.

No demonstrated runtime deviation or Kotlin-behavior question remains from this review. The open issues are the three weakened new test cases and the incomplete report inventory.

`../IOS_PORT_PLAN.md` should record: slice 62 implementation reviewed against `09029a17`; nine targeted suites pass (1,146 registered, 18 existing skips); correct review findings 1–3 before marking Done. Keep the journal server-push portion with the server/integration slices and StumpPartialCatalogFetchSupport's owner move with line 42. Do not copy the coder report's “16 complete new cases” claim until the missing assertions are restored. No design-system change is needed.

## Fix round (Claude, 2026-12-11)

All three findings were fixed by Claude directly; a Codex round would have cost more than the fixes.

1. `TypedRemoteSourceTest`: both connect executions and the sync check now compare the whole prepared value
   (`isSame(as:)`: request and fallback session by identity, active connection, success message and failure prefix),
   in place of the request alone.
2. `SourceSettingsOrderTest`: the reorder case also builds entries with recording actions and checks that every
   action of each reordered entry (including the optional fast sync) still calls its own source.
3. `r-catch-up-2-swift.md`: the server-name inventory is regenerated with a case-insensitive scan; every production
   file is listed with its reason (including the five the coder missed), and test targets are given as counts.
