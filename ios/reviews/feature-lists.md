# Slice 21 review — FeatureLists

Changes requested. One reproduced behavior mismatch, six weakened test ports, and changed test fixtures. The submitted suite passes; that does not cover the mismatch below.

Paths below: `K/` = `../feature/lists/src/main/java/com/example/unifiedreader/feature/lists/`; `KT/` = `../feature/lists/src/test/java/com/example/unifiedreader/feature/lists/`; `S/` = `YabaiKit/Sources/FeatureLists/`; `ST/` = `YabaiKit/Tests/FeatureListsTests/`.

## Findings

### P2 — An empty CBL Volume changes which issue is imported

- Kotlin: `K/CblImport.kt:44`, `:67`, `:74–78`. Swift: `S/CblImport.swift:162–168`.
- Input: `<ReadingList><Books><Book Series="Saga" Number="1" Volume="" /></Books></ReadingList>`. The library contains, in order, `stump:1` (Saga #1, volume null) and `kavita:1` (Saga #1, volume `2020`); neither has a published year.
- Kotlin retains the empty volume and gives the second candidate one point: a non-null string contains `""`. It imports **`kavita:1`**.
- Swift's Foundation `range(of: "", options: .literal)` is nil, so both candidates score zero and the first wins: **`stump:1`**. This changes edition/source selection for an otherwise valid CBL with empty metadata.
- Verification: **ran** `emptyCblVolumeUsesKotlinAgreement`; its Kotlin-expected assertion failed with actual `["stump:1"]`. A local OpenJDK 21 probe verified the Java string primitive and a translation of the scoring/first-maximum loop, returning `kavita:1`. This was not an execution of the Kotlin module.
- Preserve Kotlin's empty-substring behavior in `agreement` and add a regression with these candidates in this order.

### P2 — Six ports dropped the single-result guarantee

Kotlin's `single()` rejects an extra result. These Swift tests inspect `.first` without an accompanying count assertion:

| Test (Swift function) | Kotlin line(s) | Swift line(s) |
|---|---|---|
| SmartListsTest.oldFilter | `KT/SmartListsTest.kt:68` | `ST/SmartListsTest.swift:43` |
| SmartListsTest.allSources | `KT/SmartListsTest.kt:99` | `ST/SmartListsTest.swift:69` |
| ServerShelfStoreTest.membership | `KT/ServerShelfStoreTest.kt:113,122` | `ST/ServerShelfStoreTest.swift:84,90` |
| ServerShelfStoreTest.renameDelete | `KT/ServerShelfStoreTest.kt:147` | `ST/ServerShelfStoreTest.swift:112` |
| ServerShelfStoreTest.countChange | `KT/ServerShelfStoreTest.kt:204,216` | `ST/ServerShelfStoreTest.swift:159,172` |
| ServerShelfStoreTest.reorder | `KT/ServerShelfStoreTest.kt:230` | `ST/ServerShelfStoreTest.swift:186` |

- Input/result distinction: a result containing the expected first shelf/list plus an unwanted second one fails Kotlin's `single()` but passes the Swift first-element assertions. A stale shelf after refresh is one regression the lost assertion could miss.
- Verification: **ran** `firstChecksAcceptExtraShelf` against a store with `Reading club` and `ZZ extra shelf`, and `firstChecksAcceptExtraSmartList` against a two-list result. The first-element checks passed while a checked translation of `single()` rejected each array. These probes demonstrate weaker assertions, not a claim that the current store spontaneously duplicates rows. The six locations were checked by reading.
- Restore count checks or a checked single-element helper in all six tests.

### P3 — Shared test helpers replace original fixture fields

- Kotlin example: `KT/ListDownloadsTest.kt:63–81`. Swift: `ST/ListDownloadsTest.swift:8–16`, using `ST/ListsTestSupport.swift:9–12,23–30`.
- For the entry `a`, Kotlin supplies `(source=GRIMMORY, format=EPUB, libraryId="g", title="a", primaryText=null)`. Swift supplies `(KAVITA, CBZ, "kavita:library:1", "Book a", "Book a")`. The catalog items in the same tests also get the helper's Kavita library ID.
- Verification: **ran** `downloadFixtureRetainsKotlinFields` against the submitted test helper; all five Kotlin-field expectations failed with the values above. This is a test-input mismatch, not a demonstrated production failure on those fields.
- Other fixture-only differences found by reading: CollectionSeriesTest.ids changes the finished timestamp from 0 to 1; FinishedListsTest and HomeReadingOrderTest change library IDs; ListsBrowseTest.finishedLists/row change finished labels/timestamps; RuledServerListStoreTest.kinds changes the book title/library; SmartListEditorPartsTest.counts/culprit/none change library IDs; WantToReadMirrorTest changes titles/library IDs. The two weakened SmartLists tests also change library IDs, and membership changes the local book fixture.
- Restore the original values rather than using another test's defaults. These changes are not required by Swift and contradict the coder report's claim that all inputs were retained.

## Test accounting

All 60 Kotlin test display names are present. No test is missing, skipped or disabled. Counts below distinguish faithful inputs/assertions from fixture-only drift; the weakened column takes precedence when a test has both problems.

| Kotlin suite | Kotlin tests | Faithful | Same assertions, changed fixtures | Weakened |
|---|---:|---:|---:|---:|
| CblImportTest | 3 | 3 | 0 | 0 |
| CollectionSeriesTest | 3 | 2 | 1 | 0 |
| FinishedListsTest | 2 | 0 | 2 | 0 |
| HomeReadingOrderTest | 2 | 0 | 2 | 0 |
| ListDownloadsTest | 3 | 0 | 3 | 0 |
| ListsBrowseTest | 9 | 7 | 2 | 0 |
| ListsSourceOrderTest | 1 | 1 | 0 | 0 |
| RuledServerListStoreTest | 2 | 1 | 1 | 0 |
| ServerShelfSourceGuardTest | 3 | 3 | 0 | 0 |
| ServerShelfStoreTest | 13 | 9 | 0 | 4 |
| SmartListEditorPartsTest | 4 | 1 | 3 | 0 |
| SmartListsTest | 5 | 3 | 0 | 2 |
| UserListBooksTest | 8 | 8 | 0 | 0 |
| WantToReadMirrorTest | 2 | 0 | 2 | 0 |
| **Total** | **60** | **38** | **16** | **6** |

Thus 54 retain their asserted behavior, but only 38 also preserve the exercised fixture values. Incidental fixture changes were not counted as production bugs.

The 11 additions are real executable tests: two CBL parsing cases and nine tests covering real GRDB store operations, persistence, route restoration/back behavior, flow combination/cancellation/failure, cells, editor/page helpers and string/tie behavior. All passed. Async coroutine tests, ordered collection wrappers, Pair wrappers, and checked throwing calls are reasonable platform adaptations; they do not justify the findings above.

## Coverage and handoff

- Compared all 14 whole files: CblImport, CollectionSeries, FinishedLists, HomeReadingOrder, ListDownloads, ListPreferences, ListsBrowse, ListsCells, ServerShelves, SmartLists, UserListBooks, UserListModels, UserListStore and WantToReadMirror.
- Compared the selected non-view declarations in ListsRouteState, SmartListEditor, SmartListEditorParts, SmartListRuleSheets, UserListPage, ListsParts and ListsScreen, including draft/rule helpers, phrases, counts, pills, captions and the ten action callbacks.
- Read all 14 Kotlin test files and their Swift counterparts, the test fakes/support, added tests, coder report, `git diff HEAD`, and the new target files. The CoreModel diff only exposes the existing form codecs; Package.swift adds the product, target and tests.
- Store call order matches the inspected Kotlin: local create before entry addition; server changes before cache writes; reread after rename/update; save each successful reorder move; separate preference-setting writes in the original order. Inspected the existing GRDB DAO transaction bodies used for replacement, addition, deletion and reordering; no discrepancy found there. This is source inspection, not fault injection of every write.
- Server checks retain the refactor: collection eligibility uses `sourceType.profile.capabilities`, downloads/filter offerings use the shared helpers, unknown persisted source names are omitted, and catalog server sections use `inRailOrder(sourceOrder)`. The three source-guard tests and rail-order test passed. Kavita's collection ID prefix remains because the current Kotlin retains it too.
- The reported line-59 leftovers are explicitly accounted for: Compose views/state ownership, scroll binding, sizes, NewListServer/dialog text, WhatListsShowsSheet helpers, AddToListSheet caption and local view event handlers. No additional missing requested declaration was found. App-side coordination/mirroring remains line 37; routes/hosts remain their later UI integration work.

## Limits, deviations and questions

- No full Kotlin/Android build, JVM-generated JSON fixture corpus, iOS simulator build, visual review or full-kit test run. The Java probe checks only the CBL primitive/scoring translation. The requested FeatureLists suite does not execute CoreCommon's known sandbox failure.
- Did not audit unported Compose view bodies, later app integration, live servers, or every cancellation/interleaving of store writes. Existing lower-target behavior was inspected where necessary, not comprehensively re-reviewed.
- The coder explicitly discloses that empty Rows/Books report their error on key access instead of construction; normal generated cells are nonempty. This invalid-input timing change is not the CBL finding.
- No design-system change is needed for these findings. No product-policy question blocks fixing them: retain the current Kotlin behavior, including the empty-volume scoring quirk.

## Files changed, commands and plan update

Only `reviews/feature-lists.md` remains changed by this review. The temporary Swift scratch test and Java probe were removed. Production code, submitted tests and coder report were not edited.

Commands/results:

- `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests` — exit 0 before probes: `✔ Test run with 71 tests in 15 suites passed after 0.048 seconds.`
- `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsReviewScratchTests` — final probe run exit 1, intentionally exposing the mismatches: `✘ Test run with 4 tests in 1 suite failed after 0.001 seconds with 6 issues.` Two cardinality probes passed; CBL failed once and fixture fidelity failed five expectations.
- `/opt/homebrew/opt/openjdk@21/bin/java YabaiKit/Tests/FeatureListsTests/FeatureListsReviewProbe.java` — exit 0:

```text
Java contains empty volume: true
Kotlin agreement/max-first translation: kavita:1
```

- After deleting probes, reran `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests` — exit 0:

```text
✔ Suite FeatureListsAddedTests passed after 0.044 seconds.
✔ Test run with 71 tests in 15 suites passed after 0.045 seconds.
```

- `git diff --check` — exit 0, no output. Test-name inventory: 60 original names present, 71 submitted Swift tests.

Suggested `../IOS_PORT_PLAN.md` update (not edited): line 21 implemented and reviewed, **fixes required** for CBL empty-volume matching and test fidelity; 71 submitted tests pass, independent regression reproduces the mismatch. Keep line 21 open pending fixes/review. Lines 37 and 59 remain open with the coder's explicit handoff inventory. No iOS-only API was introduced by this logic target.
