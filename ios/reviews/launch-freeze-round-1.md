# Slice 66 — launch freeze, round 1

All four review items are addressed. The five normal filters and both serial benchmark runs passed. The repeat run measured **1.80 s** through first publication on this arm64 Mac in debug (Swift 6.4.2). The 300 ms goal remains open. See the [updated benchmark table](launch-freeze-swift.md) for all four medians and the original baselines.

## Changes

Paths are relative to `YabaiKit/`. This report is new. The only other documentation change is `reviews/launch-freeze-swift.md`, which retains the earlier measurements.

1. **P1 — Benchmark isolation.** `Tests/FeatureLibraryTests/LaunchBenchmarkTests.swift:2,6–8` and `Tests/AppCoreTests/LaunchBenchmarkTests.swift:2,6–8` gate the two timed suites with Swift Testing’s `.enabled(if:)`. Only `YABAI_BENCHMARKS=1` enables the three tests. In the AppCore file at lines 29–52, the initialized driver's scope is cancelled before the timer starts. TaskScope starts later jobs cancelled, so the worker stops at `AppLibraryPendingRecompute.swift:52` before full computation. The timer still runs from immediately before `applyCatalog` through the first synchronous publication to the driver and both flows. Draining and the 20,000-item and 3,000-visible assertions remain outside it. No production scheduling or limits changed.
2. **P2 — Title comparisons.** `Sources/CoreModel/CoreModel.swift:76–97` compares Unicode scalars in order. Identical scalars skip folding. A differing pair uses the first unequal folded value, with exhaustion deciding prefixes. ASCII A–Z fold to a–z and all other ASCII passes through unchanged. Non-ASCII keeps the same mapping without a cache, avoiding shared state. The sort and input-index tie-break are unchanged.
3. **P2 — Filter membership.** `Sources/CoreModel/LibraryFilters.swift:201–203` now calls the existing `ModelStringSet.contains(_:)` for each candidate. The selected values already have a hash table keyed by literal UTF-16 units (`ModelStringCollections.swift:157`). Each pass reuses it, including the contextual facet passes. Candidate order, empty-filter handling and place and era expansion stay unchanged.
4. **P3 — First series title and description.** `Sources/CoreModel/SeriesGrouping.swift:37–43,50` uses a local loop for each field. It returns the original nonblank text at the first match, falling back to the first issue title or a nil description. In this checkout `LibrarySeriesRoots.swift:65–69` builds all roots in order and calls `buildSeriesContainer`. Both eager first-match searches were in that callee, so the roots file needed no edit.

## Visible items

A temporary FeatureLibrary test timed `buildVisibleLibraryItems` with the launch fixture’s 3,000 Grimmory books, empty filters and query, LAST_READ sort and the progress timestamp map built inside the timer. The source items and page counts came from an untimed quick projection. Empty filters never consult reading statuses. Each run checked the IDs against the quick projection. The before and after logs matched byte for byte for all 3,000 ordered IDs. The probe was removed before the final filters.

Only item 2 changed production code between the two runs. Three-sample medians were measured directly, independently of the older single-run stage breakdown.

| Visible-items stage | Before | After item 2 | Removed |
|---|---:|---:|---:|
| Wall | 1,049.88 ms | 43.68 ms | 1,006.20 ms (95.8%) |
| Thread CPU | 1,048.89 ms | 43.54 ms | 1,005.35 ms (95.8%) |

## Tests and parity

Added one Swift test, `Tests/CoreModelTests/CaseInsensitiveCompareTests.swift:5–39`. It checks all 900 ordered pairs of 30 titles against private copies of the previous comparator and fold. Cases include identical strings, empty strings, prefixes, ASCII case, digits, punctuation, Latin accents, combining marks, Cyrillic, Greek sigma forms, German ß and Turkish İ and ı. The three map mutation tests and both catalog reuse tests stayed enabled and passed. Existing filter tests were unchanged.

The five normal runs reported 1,257 tests including 10 skips. Three were the timed benchmarks, two were existing Kotlin scanner checks, three required the Android content URI cache and two require iPhone UI automation. No normal run printed a benchmark median. The only diagnostic was ZIPFoundation’s existing watchOS v4 deprecation.

The Kotlin references were `core/model/LibraryFilters.kt:128–144,215–219,265–294,421–428`, `LibrarySeriesRoots.kt:71–97` and `SeriesGrouping.kt:25–28,40–42`. This round changes existing Swift performance and test isolation only. Zero Kotlin files or tests to port, zero ported or omitted. No known behavior deviations, new iOS-only APIs or open parity questions. No Android execution, unfiltered suite, simulator or phone run.

## Commands and final lines

Temporary probe before item 2 and again immediately after it, in that order.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter roundOneVisibleProbe --no-parallel
Visible probe benchmark median (3 runs): 1.049878125 seconds, thread CPU 1.048886708 seconds
✔ Test roundOneVisibleProbe() passed after 6.108 seconds.
✔ Test run with 1 test in 0 suites passed after 6.109 seconds.
Visible probe benchmark median (3 runs): 0.043678333 seconds, thread CPU 0.043535041 seconds
✔ Test roundOneVisibleProbe() passed after 2.301 seconds.
✔ Test run with 1 test in 0 suites passed after 2.302 seconds.
```

The opt-in command ran twice with the same final code. The second run supplies the “After round 1” column.

```text
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter LaunchBenchmarkTests --no-parallel
LibrarySourceIndex.build benchmark median (3 runs): 1.063458542 seconds, thread CPU 1.045072 seconds
computeQuick cold benchmark median (3 runs): 1.913408625 seconds, thread CPU 1.772373792 seconds
computeQuick warm benchmark median (3 runs): 0.109160958 seconds, thread CPU 0.108456584 seconds
✔ Test run with 2 tests in 1 suite passed after 12.412 seconds.
Cold catalog main actor benchmark median (3 runs): 1.420996167 seconds, thread CPU 1.420748459 seconds
✔ Test run with 1 test in 1 suite passed after 6.379 seconds.

YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter LaunchBenchmarkTests --no-parallel
LibrarySourceIndex.build benchmark median (3 runs): 1.203978708 seconds, thread CPU 1.1148635 seconds
computeQuick cold benchmark median (3 runs): 1.644158333 seconds, thread CPU 1.609548875 seconds
computeQuick warm benchmark median (3 runs): 0.106817417 seconds, thread CPU 0.106661917 seconds
✔ Test run with 2 tests in 1 suite passed after 12.124 seconds.
Cold catalog main actor benchmark median (3 runs): 1.801441167 seconds, thread CPU 1.784972375 seconds
✔ Test run with 1 test in 1 suite passed after 7.416 seconds.
```

Normal runs with `YABAI_BENCHMARKS` unset, between the two opt-in runs.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter CoreModelTests
✔ Suite JournalModelsFixtureTest passed after 5.682 seconds.
✔ Test run with 178 tests in 59 suites passed after 5.683 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
➜ Test "computeQuick cold and warm benchmark" skipped.
➜ Test "LibrarySourceIndex.build benchmark" skipped.
✔ Suite LibraryScreenTopContentTest passed after 3.468 seconds.
✔ Test run with 369 tests in 70 suites passed after 3.468 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
➜ Test "Cold catalog main actor benchmark" skipped.
✔ Suite AppStateOwnerRound1Test passed after 1.665 seconds.
✔ Test run with 522 tests in 84 suites passed after 1.666 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Suite AppViewModelLibraryTest passed after 2.299 seconds.
✔ Test run with 107 tests in 6 suites passed after 2.299 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Suite AppListsHostsTests passed after 5.373 seconds.
✔ Test run with 81 tests in 13 suites passed after 5.374 seconds.

git diff --check
(no output)
```

## Suggested IOS_PORT_PLAN.md update

Record line 66’s benchmark isolation, scalar comparison, hashed membership and early series lookups alongside the ordered-map and catalog reuse fixes. Snapshot preparation runs off the main actor and quick publication remains synchronous. Keep the 300 ms goal and Release iPhone verification on line 73. Leave line 67 separate. No design change.
