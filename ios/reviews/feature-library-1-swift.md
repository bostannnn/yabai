# FeatureLibrary part 1 — slice 15 coder report

The interrupted drafts were retained, compared against the listed Kotlin sources and tests, completed, formatted, built and tested offline. All in-scope production declarations are present. **There is one unresolved scope conflict: two of the requested tests exercise helpers in explicitly excluded source files.** They are retained by their original names as disabled tests, with their assertion bodies preserved under `#if false`. The requested clarification has not received an answer. This is not a claim that every requested test executes.

## 1. Files created or changed

Paths below are relative to `ios/YabaiKit/` unless stated otherwise. The new files include the interrupted run's untracked drafts, completed in place.

### FeatureLibrary sources (24)

- `Sources/FeatureLibrary/LibraryAppliedFilters.swift`
- `Sources/FeatureLibrary/LibraryBrowseItems.swift`
- `Sources/FeatureLibrary/LibraryBrowsePreferencesCodec.swift`
- `Sources/FeatureLibrary/LibraryBrowsePreferencesStore.swift`
- `Sources/FeatureLibrary/LibraryBrowseStateCoordinator.swift`
- `Sources/FeatureLibrary/LibraryCoverImageRequests.swift`
- `Sources/FeatureLibrary/LibraryEmptyState.swift`
- `Sources/FeatureLibrary/LibraryFilterComponents.swift`
- `Sources/FeatureLibrary/LibraryFilterDefinitions.swift`
- `Sources/FeatureLibrary/LibraryFilterOverviewModel.swift`
- `Sources/FeatureLibrary/LibraryFilterSectionsModel.swift`
- `Sources/FeatureLibrary/LibraryFilterSheetModel.swift`
- `Sources/FeatureLibrary/LibraryGridConfiguration.swift`
- `Sources/FeatureLibrary/LibraryGridHeading.swift`
- `Sources/FeatureLibrary/LibraryNavigationControls.swift`
- `Sources/FeatureLibrary/LibraryPageRangeModel.swift`
- `Sources/FeatureLibrary/LibraryPageRangePreferences.swift`
- `Sources/FeatureLibrary/LibraryPageSort.swift`
- `Sources/FeatureLibrary/LibraryProgress.swift`
- `Sources/FeatureLibrary/LibrarySearchResults.swift`
- `Sources/FeatureLibrary/LibrarySupport.swift`
- `Sources/FeatureLibrary/tags/LibraryTagChoiceStore.swift`
- `Sources/FeatureLibrary/tags/LibraryTagSortingContext.swift`
- `Sources/FeatureLibrary/tags/LibraryTagsPageModel.swift`

### Tests and package

- `Tests/FeatureLibraryTests/`: 21 files named after the requested Kotlin test files, the shared `LibraryTestSupport.swift`, and two added suites, `LibraryBrowsePreferencesCodecAddedTest.swift` and `LibraryParityAddedTest.swift` (24 files total). All previous drafts retained. Repaired unfinished Kotlin syntax and missing `try` expressions, restored original test display names, and restored `single()` cardinality assertions rather than weakening them to `first`.
- `Tests/CoreCommonTests/LibraryPreferencesAdditionsTest.swift`: four additive storage tests.
- `Package.swift`: only the `FeatureLibrary` product, target and test target added. Dependencies: `CoreModel`, `CoreCommon`, `CoreDatabase`, `YabaiUI`, GRDB. GRDB is imported by the tag observation cursor. `FeatureReaderPreferences` is not imported and was not added. No new external dependency/version.
- `ios/reviews/feature-library-1-swift.md`: this report.

### Every lower-target and existing-test change

- `Sources/CoreCommon/PreferencesDataStore.swift`: `PreferenceValue.int(Int32)`, equality/hash discriminator, `PreferencesSnapshot.int(_:)`, and reading/writing the ordered persistent `"int"` entries. Existing string/boolean paths and observation behavior unchanged.
- `Sources/CoreCommon/StartupPreferences.swift`: protocol requirements `getInt`, `getBoolean`, `commit(StartupPreferencesEdit)`; an ordered value-list edit with string/int/boolean/remove changes; synchronous committed UserDefaults batch preserving unrelated keys, serialized by a mutex. Typed getters distinguish CFBoolean from numeric NSNumber (bridging otherwise coerces booleans to integers). Existing string commit/apply implementations unchanged.
- `Sources/CoreModel/CoreModel.swift`: **only `kotlinInt(_ value: Double)` made public; body unchanged.** Used for Kotlin's saturating/NaN-to-zero numeric conversions in grid and histogram calculations. No other CoreModel helpers changed.
- `Tests/FeatureSettingsTests/SettingsTestSupport.swift`: `SettingsRecordingStartupPreferences` gains typed-value backing, the two getters and an ordered batch implementation. Existing string storage and commit/apply counters retain their meaning.
- `Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift`: same additive conformance in `RecordingStartupPreferences`, preserving the existing tests/counters.

No Android, design-system, plan, parity checklist, signing, branch, commit or push changes.

## 2. Kotlin files covered and omissions

Kotlin base: `feature/library/src/main/java/com/example/unifiedreader/feature/library/`.

Whole logic files covered: `LibrarySupport`, `LibraryBrowseItems`, `LibraryPageSort`, `LibraryBrowseStateCoordinator`, `LibraryBrowsePreferencesStore`, `LibraryBrowsePreferencesCodec`, `LibraryPageRangePreferences`, `LibraryGridConfiguration`, `LibraryFilterDefinitions`, `LibraryFilterComponents`, `LibraryFilterSheetModel`, `LibraryAppliedFilters`, `LibraryFilterOverviewModel`, `LibraryFilterSectionsModel`, `LibraryPageRangeModel`, `LibraryGridHeading`, and `tags/LibraryTagChoiceStore`, `tags/LibraryTagSortingContext`, `tags/LibraryTagsPageModel`.

Specified exceptions: `LibraryViewMode.gridCells` and `LocalLibraryTagSorting` are omitted. No composables, `LibraryPerfLog` or part-2 code were ported.

Partial files covered exactly as requested:

- `LibraryProgress`: `isComplete`, `hasStarted`.
- `LibraryCoverImageRequests`: `LibraryCoverImageVariant` only.
- `LibrarySearchResults`: `librarySearchReadState` only.
- `LibraryNavigationControls`: section ordering, first offsets, active section, back-to-top predicate and threshold.
- `LibraryEmptyState`: reason enum and precedence resolver.

The codec's original draft was compressed rather than missing fields: the completed file shares its decoder between the two backing stores and keeps all 14 filter fields, sort, visible/known panel lists, grid size, both flags, exact keys and URL-safe unpadded Base64. Tests now pin the complete wire map independently of its decoder.

The GRDB adapter now calls `next(isolation: self)` in its per-collector cursor. It starts no forwarding or detached task. The preferences collector belongs to the injected TaskScope. The optional cover setter is a protocol requirement with a no-op default witness forwarded to a private helper; the unlabeled convenience overload forwards to that requirement. Tests exercise overriding dispatch through the protocol and the no-op default.

### Two tests outside the allowed source list

1. `LibraryFilterOverviewModelTest` — **“a letter opens the page at that letter's label”** needs `LibraryFilterFacetPage.kt:200–207`, `libraryFacetPageLetterIndex`.
2. Same suite — **“a series line says how far you are”** needs `LibraryFilterOverviewSections.kt:232–239`, `libraryFilterSeriesLine`.

Neither helper is among the permitted whole files or partial declarations. The brief says “port only what is listed here” and excludes every other file. Their tests are preserved and disabled, not replaced by test-only implementations. To run them, authorize those two pure declarations or assign them to the later UI slice. No lower-target ownership blocker was found.

## 3. Tests

The Kotlin module has **224 tests in 39 files**. The requested 21 files contain **106 tests**, not the brief's stated 101 (the listed per-file numbers sum to 106).

**104 ported and executing faithfully; 0 weakened; 2 retained but disabled for the source-scope conflict above.** The remaining 118 module tests belong to later slices.

| Test file | Kotlin | Executing | Disabled |
|---|---:|---:|---:|
| `LibraryAppliedFiltersTest.swift` | 3 | 3 | 0 |
| `LibraryBrowseItemsTest.swift` | 5 | 5 | 0 |
| `LibraryBrowsePreferencesStoreTest.swift` | 8 | 8 | 0 |
| `LibraryBrowseStateCoordinatorTest.swift` | 6 | 6 | 0 |
| `LibraryEmptyReasonTest.swift` | 2 | 2 | 0 |
| `LibraryFilterComponentsTest.swift` | 4 | 4 | 0 |
| `LibraryFilterDefinitionsTest.swift` | 2 | 2 | 0 |
| `LibraryFilterGroupsTest.swift` | 4 | 4 | 0 |
| `LibraryFilterOverviewModelTest.swift` | 11 | 9 | 2 |
| `LibraryFilterSheetModelTest.swift` | 10 | 10 | 0 |
| `LibraryFiltersIntegrationTest.swift` | 3 | 3 | 0 |
| `LibraryGridConfigurationTest.swift` | 14 | 14 | 0 |
| `LibraryGridHeadingTest.swift` | 5 | 5 | 0 |
| `LibraryNavigationControlsTest.swift` | 4 | 4 | 0 |
| `LibraryPageRangeModelTest.swift` | 11 | 11 | 0 |
| `LibraryPageSortTest.swift` | 2 | 2 | 0 |
| `LibraryProgressTest.swift` | 1 | 1 | 0 |
| `LibrarySearchReadStateTest.swift` | 1 | 1 | 0 |
| `LibraryViewModeTest.swift` | 2 | 2 | 0 |
| `tags/LibraryTagChoiceStoreTest.swift` | 3 | 3 | 0 |
| `tags/LibraryTagsPageModelTest.swift` | 5 | 5 | 0 |

The real DataStore/Robolectric tests run over fresh unique UserDefaults suites and a controlled PreferencesDataStore throwing PreferencesIOError. First-read readiness and bounded flow waits preserve the Kotlin race protections. Test cleanup cancels and drains each scope. The Compose adaptive-grid test uses the same case (1264 points at 2×, 140-point minimum, 16-point gap), pinned to 8 columns and 288-pixel minimum width instead of calling Compose itself. Locale-sensitive assertions use explicit `en_US` instead of mutating the process locale.

**18 added FeatureLibrary tests:** six codec tests (full persistent and startup round trips, complete wire-map/one-batch checks, default removal, newly introduced panels, normalization/Base64 and malformed values) and twelve parity tests (393 points at 3× for all five sizes, pixel rounding, mixed-case alphabet/facet ordering, German grouping, coordinator order, protocol dispatch, six silent setters, fallback-before-retry/cancellation, non-IO termination, real DAO observation/injected clock/empty batch, tag grouping and unknown enums, natural numeric sorting, progress and input boundaries).

**4 added CoreCommon tests:** typed Int32 equality/hash/access, persistent round trip with bounds and other types, ordered startup batch including remove/type changes, and concurrent batches retaining all keys.

FeatureLibrary: **124 registered, 122 execute, 2 disabled**. CoreCommon: **13 execute**. Full package: **1264 registered, 1253 execute, 11 skipped**. Nine skips predate this slice (three settings decisions, two unavailable-Metal tests, real Keychain opt-in, network benchmark, two Kotlin source-scanner tests). No Kotlin fixture generation: this is an Android module and the brief provides no Android SDK; no Android code was modified.

## 4. Deviations and questions

- Platform mappings follow the brief: UserDefaults instead of DataStore/SharedPreferences, GRDB instead of Room, CurrentValueFlow/ModelFlow instead of Kotlin flows, caller-owned TaskScope, and Float points instead of Compose Dp. `AppLayout.gridGap` exists and supplies **16**; no copied fallback constant.
- Swift throwing getters/functions cover Kotlin's exceptions on NaN round-to-int, invalid page-stop indices and negative take limits instead of trapping. Natural decimal tokens compare exact digits, including arbitrarily long numbers, rather than Foundation Decimal's limited precision. Normal finite inputs retain Kotlin results.
- NumberFormatter takes an explicit last defaulted locale parameter for the count-label functions. `LibraryPageScaleMarks` is initialized once, as Kotlin's top-level value is.
- The Kotlin **176** default remains; the phone's Small starting layout is a later screen/wiring decision, not an unauthorized change to the stored logic default.
- Kotlin quirks preserved: the startup writer retains the known-panel marker if a caller explicitly supplies the default panel list, although it removes the visible-list key; nil/default-normalized panel maps remove both. Local does not support Tag, so a saved `[Format, Tag]` resolves to `[Format]`. Unknown tag regions become nil for TAG and Elsewhere for LOCATION, despite the broader wording of Kotlin's “skipped” comment.
- No intentional difference in normal library behavior. No iOS-only API was introduced or relied upon. Simulator/device validation was not run and remains the reviewer's responsibility.
- **Open question:** resolve the two excluded-helper tests above. This prevents an unconditional “all requested cases execute” completion claim.

## 5. Commands and final output

`git status --short`, `git diff`, scoped source/test reads and `git diff --check` were used to inspect and verify the resumed work. `rg` is unavailable, so scoped `grep`, `find` and Python reads were used. `swift format format --in-place --recursive` formatted only the FeatureLibrary source/test directories; the two changed/new CoreCommon files were also formatted. No fetch or automatic dependency resolution was permitted.

The first builds found the unfinished test syntax and the GRDB cursor's concurrency error; both were fixed. Initial added-test failures were incorrect expected values (grid gap and Local's unsupported Tag panel), corrected against the Kotlin/shared model.

Final required commands, in order (all exit 0):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test "Added: IO fallback emits the latest startup cache before retry and cancellation stops retry" passed after 0.032 seconds.
✔ Suite LibraryParityAddedTest passed after 0.033 seconds.
✔ Test run with 124 tests in 23 suites passed after 0.033 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.025 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.025 seconds.
✔ Test run with 13 tests in 3 suites passed after 0.025 seconds.

scripts/kit-test.sh --disable-automatic-resolution
✔ Test addedSecondSyncTimeStoreReadsFirstWrite() passed after 0.008 seconds.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.009 seconds.
✔ Suite SourceContractsAddedTest passed after 0.009 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.009 seconds.
```

The full script runs each test executable separately; its last line is AppCore's 44-test summary, not the package total. The per-executable registered counts are `125 + 69 + 74 + 35 + 110 + 20 + 124 + 33 + 163 + 100 + 99 + 41 + 153 + 61 + 13 + 44 = 1264`. All three final logs contain **zero warnings**, including the changed targets. Earlier clean compilation exposed three existing unnecessary-effect warnings in DataGrimmoryTests, outside this slice; those files were not changed.

`git diff --check`: exit 0, no output.

## 6. Suggested IOS_PORT_PLAN.md and parity updates

Do not mark slice 15 unconditionally complete until the reviewer resolves the two-test scope conflict. Suggested status: **FeatureLibrary part 1 implemented and offline-validated; 104/106 requested Kotlin cases executing, two UI-helper cases deferred pending scope decision; review/iOS build pending.** Record the CoreCommon additions, the visibility-only `kotlinInt` export, 18 FeatureLibrary and four CoreCommon additions, and full totals above. Part 2 continues in the same target; do not duplicate the declarations already ported.

`ios/parity/library.md` lines covered **in part** (retain screen-level checkboxes as pending):

- 23: progress completion/just-started labels and predicates; not shelf selection or activity derivation.
- 57–64: catalog heading model, cover size presets/adaptive pixel columns and docked-grid calculations.
- 74, 77–78: issue title helpers, cover-shape preference and back-to-top visibility; drawing/scroll action remains.
- 83, 93–95: sort labels/default persistence, page captions, canonical issue order/search tie-break, alphabet section model; menus/rail remain.
- 99–106: per-source panels, old-list insertion, hidden-filter clearing, filter application integration, facet counts and removable applied values.
- 110–125: filter header/count models, Find/section representations, page-range logic, section availability and tag settings models/store; both excluded UI helpers and all views remain.
- 133, 139, 146: search read-state labels, relevance precedence and per-source in-memory query state.
- 190–198: empty-reason precedence only; no rendered states.
- 223: grid size to cover-image variant; no image requests.
- 235–237: browse preference persistence/startup snapshot and database tag choices; docked-open/tips preferences remain.

No design-system change is needed for this logic slice. No plan or parity file was edited.
