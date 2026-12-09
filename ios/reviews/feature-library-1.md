# FeatureLibrary part 1 — slice 15 review

One P2 finding in the additive CoreCommon change. No further findings in the scoped FeatureLibrary logic or test ports. The existing suites pass; a temporary regression test reproduced the finding and was removed.

## Findings

### P2 — Batch startup commits can erase concurrent writes through the existing string API

**Swift:** `YabaiKit/Sources/CoreCommon/StartupPreferences.swift:31–44`, especially the read at line 34 and whole-domain replacement at line 43; the existing writers at lines 50–56 do not take `editLock`.

**Kotlin counterpart:** `../feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryBrowsePreferencesCodec.kt:205–258`, the single `SharedPreferences.Editor` transaction. CoreCommon has no direct Kotlin file: the brief explicitly maps its batch operation to that editor and requires the existing string operations to retain their behavior.

`commit` reads the entire preferences domain, changes its private copy, then replaces the domain. Its mutex serializes other batch commits, but neither `putStringApplied` nor `putStringCommitted` participates. A string write between the read and replacement disappears even when the batch never mentions its key. This affects callers mixing the two public APIs on the same suite; the current FeatureLibrary writer itself uses batches exclusively.

**Input:** a fresh suite and one `UserDefaultsStartupPreferences` instance; two concurrent tasks. One performs 100 two-field batches setting `size` and `flag`. The other writes `legacy-0` through `legacy-99`, each to `"saved"`. Run separately with applied and committed string writes. All calls finish before reading the keys.

- **Kotlin/required result:** all 100 unrelated string keys remain. A SharedPreferences editor merges its changed keys into the current shared state; it does not replace unrelated keys from an earlier snapshot.
- **Swift result, confirmation run:** the applied variant lost 37 keys (`legacy-57` through `legacy-93`); the committed variant lost four (`legacy-2` through `legacy-5`). An earlier applied-only run also failed, losing 40 keys. The particular lost keys depend on scheduling.
- **Verification:** ran the Swift scratch test `Slice15ReviewScratchTest.mixedStartupWriters`, parameterized over both string methods, using `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests`. Both cases failed. Kotlin's expected result is from the editor contract and source inspection; Android was not executed.

Serialize all three startup write APIs against the same read/modify/write critical section while preserving the existing commit/apply distinction. Add a regression covering mixed batch and legacy writes, not just concurrent batches.

## Test-port audit

Compared the input setup, cases, assertions and supporting fakes in all 21 requested test files. The list contains **106 Kotlin tests**, not 101. **104 are faithfully ported and executing; 0 weakened; 0 unexpected missing.** The two cases explicitly deferred by the review instruction are excluded from findings.

| Kotlin / Swift test file | Kotlin cases | Faithful executing |
| --- | ---: | ---: |
| LibraryBrowseItemsTest | 5 | 5 |
| LibraryAppliedFiltersTest | 3 | 3 |
| LibraryBrowsePreferencesStoreTest | 8 | 8 |
| LibraryBrowseStateCoordinatorTest | 6 | 6 |
| LibraryFilterGroupsTest | 4 | 4 |
| LibraryGridConfigurationTest | 14 | 14 |
| LibraryNavigationControlsTest | 4 | 4 |
| LibraryEmptyReasonTest | 2 | 2 |
| LibraryFilterComponentsTest | 4 | 4 |
| LibraryFilterOverviewModelTest | 11 | 9 |
| LibraryFilterSheetModelTest | 10 | 10 |
| LibraryGridHeadingTest | 5 | 5 |
| LibraryFilterDefinitionsTest | 2 | 2 |
| LibraryPageRangeModelTest | 11 | 11 |
| LibraryFiltersIntegrationTest | 3 | 3 |
| LibraryPageSortTest | 2 | 2 |
| LibraryProgressTest | 1 | 1 |
| LibraryViewModeTest | 2 | 2 |
| LibrarySearchReadStateTest | 1 | 1 |
| tags/LibraryTagChoiceStoreTest | 3 | 3 |
| tags/LibraryTagsPageModelTest | 5 | 5 |

The grid test's table-driven loops retain the individual Kotlin inputs and expectations. Its Compose comparison uses the same width, density, gap and minimum size, with the expected eight cells and 288-pixel minimum width pinned because Compose is unavailable. The store tests retain initial-read synchronization, the silent startup source and recovery after an IO failure. Locale-sensitive assertions use explicit `en_US`. The existing test fakes' original string behavior and counters remain intact for their existing uses.

The full Kotlin module contains 224 tests in 39 files; the remaining 118 are outside this slice. The implementation adds 18 FeatureLibrary tests and four CoreCommon tests. FeatureLibrary registers 124 tests, with 122 executing and two instructed deferrals; CoreCommon executes 13.

## Scope checked

Read and compared all 19 whole Kotlin files listed in the brief, plus the named declarations in `LibraryProgress`, `LibraryCoverImageRequests`, `LibrarySearchResults`, `LibraryNavigationControls` and `LibraryEmptyState`. Compared all 24 corresponding Swift source files, package changes, both CoreCommon additions, the visibility-only `kotlinInt` export, both adjusted test fakes, and the coder's report.

The review covered:

- Every codec field/key and enum spelling, URL-safe unpadded Base64, normalization and ordered lists, removal of defaults, old known-panel fallback and insertion of new panels, and startup/DataStore symmetry, including Kotlin's explicit-default-panel marker behavior.
- Store initialization, IO-only retry and fallback-before-delay, cache writes on received values and after all six setters, cancellation and protocol dispatch. The separate latest-value get/copy/set sequence matches Kotlin's AtomicReference sequence; neither implementation makes that compound operation atomic across concurrent setters, so that shared behavior is not a port finding.
- Ordered coordinator maps, browse/search/filter precedence, natural decimal issue ordering and stable ties; chip/facet models, selection counts and labels, timeline/century/named-period ordering, length buckets, page ranges and parsing, grid presets/adaptive pixel arithmetic, alphabet helpers, tag entity conversion/grouping and page models.
- Int32 persistence alongside existing string/boolean entries and ordered startup changes. Existing storage paths are unchanged apart from the mixed-writer interaction described above. Flow termination handlers retain the nonblocking lock pattern from AGENTS.md.

Four temporary reviewer tests were run, then deleted: mixed startup writers (two failing cases); a 200-combination adaptive-grid matrix (eight widths × five scales × five presets); all page stops, intermediate typed bounds and length-bucket spans; and concurrent preference writes with 150 collector cancellations. The latter three passed in both scratch runs. No deadlock occurred in the exercised cancellation scenario.

## Commands and results

All package commands included `--disable-automatic-resolution`; no dependency fetch was requested. The scratch confirmation exited 1 solely for the two reproduced mixed-writer failures:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✘ Test "Review: startup batches coexist with legacy string writes" with 2 test cases failed after 0.155 seconds with 2 issues.
✔ Test "Review: cancellation while library preference streams publish" passed after 0.279 seconds.
✘ Test run with 128 tests in 24 suites failed after 0.280 seconds with 2 issues.
```

After deleting the scratch file, all required checks exited 0 with zero warnings:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryBrowsePreferencesStoreTest passed after 0.029 seconds.
✔ Test run with 124 tests in 23 suites passed after 0.029 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.027 seconds.
✔ Test run with 13 tests in 3 suites passed after 0.027 seconds.

scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.006 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.006 seconds.
```

The full script runs separate executables: 1,264 registered tests in total, not just the final AppCore summary of 44. `git diff --check` exited 0 with no output. Scoped source reads, `git status --short`, `git diff`, and a per-file test inventory were also used. The first scratch build needed a test-only `@testable import CoreCommon` correction; it was not a production compilation failure.

## Not checked / handoff

- No Android/Robolectric execution or Kotlin-generated fixtures: the brief supplies no Android SDK. Kotlin results were checked from the owning sources and original tests.
- No simulator/device build, rendered screens, excluded composables, or part-2 files. No claim of exhaustive scheduler-interleaving coverage or cross-process UserDefaults durability testing.
- Only `reviews/feature-library-1.md` remains created by this review. Production code, existing tests, the coder's report, Android, design docs and plan are unchanged. The temporary scratch file was removed.
- Suggested `../IOS_PORT_PLAN.md` status: **slice 15 reviewed; one reproduced P2 in CoreCommon startup batch/string-write concurrency requires a fix and regression; existing offline suites pass.** Retain screen-level parity work for later slices. No plan or parity file was edited.

## Resolution (Claude, 2026-12-09)

- P2 fixed in `Sources/CoreCommon/StartupPreferences.swift`: `commit`, `putStringCommitted` and `putStringApplied`
  all take the same lock, and a batch applies each change with `set`/`removeObject` instead of replacing the
  persistent domain. Regression: `LibraryPreferencesAdditionsTest.batchesBesideStringWrites` (both string writers,
  100 batches beside 100 string writes), passing.
- The two deferred tests now run: `libraryFacetPageLetterIndex` (`LibraryFilterFacetPage.swift`) and
  `libraryFilterSeriesLine` (`LibraryFilterOverviewSections.swift`) are ported. `FeatureLibraryTests` 124, all run.
