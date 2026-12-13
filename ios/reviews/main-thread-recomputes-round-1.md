# Slice 67 — main-thread recomputes, round 1

All three Lists measurements met their debug goals. All six ordinary filters and the serial benchmark command passed. The first Library Search key still took 65 ms on Kavita and 48 ms on Grimmory. This round only measured that path.

## Results

Three-run medians on the arm64 Mac, Swift 6.4.2, debug. Times below are wall / synchronous thread CPU in milliseconds. Review values come from [the review](main-thread-recomputes.md) and were measured separately. The [original table](main-thread-recomputes-swift.md) now includes every round 1 result and the regression limits.

| Operation | Review wall | Round 1 wall / CPU | Debug wall goal |
|---|---:|---:|---:|
| Lists, equal prepared refresh | 710.28 | 4.540 / 4.542 | <20 |
| Lists, unrelated item added | 15.4 | 3.149 / 3.150 | <5 |
| Lists, `List 1` | 870 | 11.499 / 11.500 | <50 |
| Library Search, first `h`, Kavita | 72.47 | 65.446 / 65.448 | — |
| Library Search, warm `h`, Kavita | 20.37 | 18.662 / 18.663 | — |
| Library Search, first `h`, Grimmory | 64.92 | 48.485 / 48.487 | — |
| Library Search, warm `h`, Grimmory | 16.26 | 11.286 / 11.287 | — |

The remaining wall / CPU medians were 4.006 / 4.006 and 4.049 / 4.049 for warm `house` on Kavita and Grimmory, 2.698 / 2.482 and 0.202 / 0.202 for local Lists first open and unchanged reopen, and 0.039 / 0.040 for the indexed page turn. The source index took 106.549 / 106.551, cold and warm quick computation took 194.819 / 194.810 and 0.029 / 0.029, and first publication took 196.273 / 196.267. Unchanged paths also varied substantially between runs. This round made no launch optimization.

## Changes and checks

Swift paths below start at `YabaiKit/Sources/` or `YabaiKit/Tests/`. The only documentation edits are this report and the original coder's report.

### 1. Equal-data publication

- `FeatureLists/ListCatalogBooks.swift:4–47` defines an immutable lookup and reuses an earlier entry buffer only after full ordered entry equality. `AppCore/AppListsCatalogData.swift:5–18,57–70,87–92` creates one lookup per prepared result and supplies the preceding books to the existing concurrent refresh. Fresh shelf and smart-list conversion, Stalled timestamps and real item changes are preserved. No catalog-wide item equality runs in the publication path.
- `AppCore/AppListsModule.swift:14–21`, `AppCore/ListsRoute.swift:70–75` and the other writer, `AppCore/AddToListHost.swift:13,28–35`, publish a reference only on replacement. `YabaiApp/ListsRoute.swift:125–133` passes that reference through to `FeatureLists/ListsScreenState.swift:14–15,59–113,124–135`. The presentation key tracks lookup identity. Found-book views observe the computed map through the reference independently of cell revision. Existing value-map entry points remain available.
- New `AppCoreTests/ListsLookupTests.swift:8–33` checks stable identity, observed replacement and metadata. `FeatureListsTests/ListPreviewTests.swift:36–80` checks a found book outside the cover slots, its title and cover, same-ID metadata, the fourth cover, and changing which four books appear. It verifies the first position and the unchanged revision on lookup-only updates.
- `YabaiAppTests/ListsBenchmarkTests.swift:57–140` adds a gated real-host test. Each replacement independently rebuilds the 20,000 items, 442 progress summaries and connected Kavita shelves. It checks different lookup identities, equal item maps, 80 custom lists of 200 chapters, 10 title-ordered collections of 100 series, Want to read and Stalled. The retained host publishes all 92 presentations and advances the same screen's revision. The frame owner's live progress is empty, as in the review. The timer spans `ListHosts.update()`. Catalog preparation, the equality assertion, database work and drawing are outside it.
- Kotlin references are `app/AppListsCatalogData.kt:63–100`, `app/ListsRoute.kt:105–145` and `feature/lists/ListsScreen.kt:103–135,248–270`.

### 2. Preview misses

- New `FeatureLists/ListPreviews.swift:5–98`, `ListsScreenState.swift:115–157,193–201` and `UserListModels.swift:101–113` separate the four cover lookups from catalog changes. A lookup-only miss skips membership and progress work. For a changed catalog, the preview checks ordered entries once, compares other fields separately and retains finished counts unless entries, order, kind or a member's finished status changed. A removed progress record can clear a count. Hidden previews are included when the expanded Hidden fold uses them.
- Found-book location lines create first-position maps only for reading orders they reference. Matching entries and order retain them. Duplicate book IDs keep the first sorted position. A different list with a duplicate list ID still resolves against its own entries.
- `FeatureListsTests/ListPreviewTests.swift:82–122` adds duplicate progress, kind, order, progress removal and hidden-fold/search tests. Lines 9–32 retain the existing duplicate-position and tile checks. The gated test at `YabaiAppTests/ListsBenchmarkTests.swift:113–126` adds an unrelated Grimmory book to the lookup, times the screen update, checks revision and restores the original inputs between samples.
- Kotlin references are `feature/lists/ListsBrowse.kt:129–148,278–325`, `ListsParts.kt:71–80` and `UserListBooks.kt:140–158`.

### 3. Lists search

- `FeatureLists/ListsBrowse.swift:314–336` and `ListsSupport.swift:24–49` replace string construction and comparison at every possible UTF-16 window with one folded needle and literal matching of each examined field. ASCII uses lowercase. Other text uses the existing simple case fold, made package-visible at `CoreModel/CoreModel.swift:85`. Queries containing the replacement character retain the original split-surrogate behavior.
- Kotlin `feature/lists/ListsBrowse.kt:258–285` sorts before taking 60. The Swift path keeps the stable comparator, first matching entry, literal book IDs and first distinct list memberships. `FeatureListsTests/ListPreviewTests.swift:126–152` tests a late match ahead of 65 ties, duplicate memberships, primary text, case and literal Unicode comparisons against the old matcher.
- `YabaiAppTests/ListsBenchmarkTests.swift:127–134` times `setQuery("List 1")` including cells and rows, checks 11 lists and zero books, and clears between runs. This is a list-name match. Broad book matches can spend additional time on grouping and sorting.

### 4. Library Search samples

`AppCoreTests/RecomputeBenchmarkTests.swift:10–59` times the first nonblank `h` on each fresh owner, clears, times another `h` and retains the warm `hous` to `house` sample. The worker settles between calls, outside the timers. Both broad queries immediately publish 2,000 Kavita or 3,000 Grimmory results. No Library Search production edits. The new samples use the existing 90-second wall guard and separate CPU regression limits shown in the original table. The tighter Lists goals above are measured targets.

### 5. Resolvable ID order

`AppCore/PendingCatalog.swift:28–45` shares sorted first catalog offsets between the ID set and book resolution, matching `app/AppPendingRemoteSyncKeys.kt:82–90`. `AppCoreTests/PendingCatalogTests.swift:7–10` checks iteration as an array. Catalog `z, a` and pending keys `a, z` yield `z, a`. This restores the internal iteration order. Membership, summary and push order stay the same.

## Scope and questions

Seven ordinary Swift tests and one gated test were added. The existing Search benchmark gained four measurements. No new Kotlin port was in scope, with zero Kotlin tests to port, zero ported and zero omitted. Kotlin was read only. No known user-visible behavior changes, new iOS-only APIs or design questions. The ordinary runs skipped seven gated benchmarks, two Kotlin scanner tests, two device tests and three Android archive-cache cases. The benchmark filter also selected the independently disabled streaming download test. No new warnings. ZIPFoundation's watchOS v4 warning and the previously recorded DataGrimmoryTests effect warnings appeared during builds.

## Commands and final lines

Run from `ios/`. Each ordinary filter ran separately with the benchmark variable unset. No unfiltered suite, Android build, simulator, Release or phone run.

```sh
unset YABAI_BENCHMARKS
for target in CoreModelTests FeatureLibraryTests FeatureListsTests AppCoreTests AppIntegrationTests YabaiAppTests
do
  scripts/kit-test.sh --disable-automatic-resolution --filter "$target"
done
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter Benchmark --no-parallel
git diff --check HEAD -- .
```

```text
CoreModelTests
✔ Suite JournalModelsFixtureTest passed after 3.238 seconds.
✔ Test run with 180 tests in 60 suites passed after 3.238 seconds.
FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 1.934 seconds.
✔ Test run with 373 tests in 71 suites passed after 1.934 seconds.
FeatureListsTests
✔ Suite FeatureListsAddedTests passed after 0.345 seconds.
✔ Test run with 112 tests in 22 suites passed after 0.345 seconds.
AppCoreTests
✔ Suite ListsRouteAddedTest passed after 0.939 seconds.
✔ Test run with 530 tests in 87 suites passed after 0.940 seconds.
AppIntegrationTests
✔ Suite AppViewModelLibraryTest passed after 1.369 seconds.
✔ Test run with 107 tests in 6 suites passed after 1.369 seconds.
YabaiAppTests
✔ Suite AppListsHostsTests passed after 3.455 seconds.
✔ Test run with 84 tests in 14 suites passed after 3.456 seconds.
Benchmark
✔ Test run with 2 tests in 1 suite passed after 2.000 seconds.
✔ Test run with 2 tests in 1 suite passed after 1.243 seconds.
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
✔ Suite RecomputeBenchmarkTests passed after 4.454 seconds.
✔ Test run with 3 tests in 2 suites passed after 5.670 seconds.
git diff --check HEAD -- .
(no output)
```

Earlier focused runs used the same script and resolution option. The last two used the benchmark flag and `--no-parallel`. The first gated probe exposed the repeated entry comparison on a cover miss. The final run above separates all three Lists loops so the extra book cannot affect any equal-refresh sample.

```text
--filter 'ListPreviewTests|PendingCatalogTests|ListsScreensRound2Test'
✔ Test run with 9 tests in 2 suites passed after 0.192 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.005 seconds.
--filter 'ListPreviewTests|ListsBenchmarkTests|PendingCatalogTests'
✘ Test run with 2 tests in 1 suite failed after 3.438 seconds with 1 issue.
✔ Test run with 6 tests in 1 suite passed after 0.005 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.004 seconds.
--filter 'ListPreviewTests|ListsBenchmarkTests|ListsLookupTests'
✔ Test run with 2 tests in 1 suite passed after 2.034 seconds.
✔ Test run with 6 tests in 1 suite passed after 0.005 seconds.
✔ Test run with 1 test in 1 suite passed after 0.005 seconds.
```

## Suggested IOS_PORT_PLAN.md update

Line 67, lane A — round 1 debug checks passed. Record the prepared Lists refresh, cover miss and query at 4.54, 3.15 and 11.50 ms. Quick Library Search publication stays synchronous. First broad keys still exceed 30 ms. Pending IDs follow first catalog offsets. Verify the 300 ms Release launch goal separately. Keep line 73 phone checks for first and warm search, Lists opening and refresh, page turns and startup. No design-system change.
