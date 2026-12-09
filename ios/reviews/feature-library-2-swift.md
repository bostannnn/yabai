# FeatureLibrary part 2 — slice 16 coder report

2026-12-09. The requested logic is implemented in the existing `FeatureLibrary` target. All **124 assigned Kotlin cases** and **19 added regression tests** execute and pass (18 additions in FeatureLibrary, one in CoreModel). No tests from this slice are skipped or weakened.

**Acceptance is blocked by one unchanged CoreCommon test.** The required full offline run exits 1 because `LibraryPreferencesAdditionsTest.startupBatch` receives `false` from `UserDefaultsStartupPreferences.commit`, which returns `UserDefaults.synchronize()`. The subsequent value/type/order checks pass. A separate CoreCommon run reproduces the same failure. No CoreCommon source or test was changed. The required FeatureLibrary and CoreModel runs pass; all three final runs contain zero compiler warnings. A successful full run is still required before marking slice 16 done.

## 1. Files created or changed

Paths in this section are relative to `ios/YabaiKit/`, except the report.

### New production files (32)

- `Sources/FeatureLibrary/BookDescriptionRepository.swift`
- `Sources/FeatureLibrary/LibraryBookDescription.swift`
- `Sources/FeatureLibrary/LibraryBookPageAbout.swift`
- `Sources/FeatureLibrary/LibraryBookPageHost.swift`
- `Sources/FeatureLibrary/LibraryBookPageModel.swift`
- `Sources/FeatureLibrary/LibraryCover.swift`
- `Sources/FeatureLibrary/LibraryCoverPalette.swift`
- `Sources/FeatureLibrary/LibraryCoverPlaceholder.swift`
- `Sources/FeatureLibrary/LibraryCoverPreloadTargets.swift`
- `Sources/FeatureLibrary/LibraryDerivedState.swift`
- `Sources/FeatureLibrary/LibraryDerivedStateComputer.swift`
- `Sources/FeatureLibrary/LibraryDownloadSelection.swift`
- `Sources/FeatureLibrary/LibraryHeader.swift`
- `Sources/FeatureLibrary/LibraryItemActionContext.swift`
- `Sources/FeatureLibrary/LibraryItemCards.swift`
- `Sources/FeatureLibrary/LibraryOrderedItemScope.swift`
- `Sources/FeatureLibrary/LibraryPageCounts.swift`
- `Sources/FeatureLibrary/LibraryPerfLog.swift`
- `Sources/FeatureLibrary/LibraryRatingBadgeState.swift`
- `Sources/FeatureLibrary/LibraryReadingCardModel.swift`
- `Sources/FeatureLibrary/LibraryScrollPosition.swift`
- `Sources/FeatureLibrary/LibraryScrollRestore.swift`
- `Sources/FeatureLibrary/LibrarySearchPanel.swift`
- `Sources/FeatureLibrary/LibrarySearchPanelHost.swift`
- `Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift`
- `Sources/FeatureLibrary/LibrarySeriesNext.swift`
- `Sources/FeatureLibrary/LibrarySourceIndex.swift`
- `Sources/FeatureLibrary/LibraryTopBar.swift`
- `Sources/FeatureLibrary/LibraryTopBarControls.swift`
- `Sources/FeatureLibrary/LibraryVisibleCoverPrefetcher.swift`
- `Sources/FeatureLibrary/LibraryWindowBadges.swift`
- `Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift`

### Every change to part 1, lower targets and the package

- `Sources/FeatureLibrary/LibraryCoverImageRequests.swift`: added the requested image sizes, decode policy, `IntSize`, and optional bitmap-config enum, plus CoreModel/Foundation imports. The existing `LibraryCoverImageVariant` is unchanged. **This is the only part 1 source changed.** Its other 25 source files and existing test files, including `LibraryTestSupport.swift`, are unchanged.
- `Sources/CoreModel/CoreModel.swift`: appended the public `kotlinStringHashCode(_:)`, using wrapping Int32 arithmetic over UTF-16. No existing helper body or visibility changed.
- `Tests/CoreModelTests/KotlinStringHashCodeAddedTest.swift`: added Java hash parity for the empty string, `hello`, `Привет`, and `世界`.
- `Package.swift`: added only `FeatureReaderPreferences` to FeatureLibrary's dependencies. No other manifest change, external dependency, resolution or version change.
- No YabaiUI change was needed: `Hsl`, `AppCoverSwatches` and `AppRGBA` were already accessible.

### New test and report files

- The 19 test files in the table below, under `Tests/FeatureLibraryTests/`.
- `Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift`: 17 added cases.
- `Tests/FeatureLibraryTests/LibraryPartTwoTestSupport.swift`: test-only collection/date helpers, using the existing part 1 assertion helpers. Kotlin `single()` retains a cardinality assertion.
- `BookDescriptionRepositoryTest.swift` also contains the separate one-case `BookDescriptionRepositoryAddedTest` suite.
- `ios/reviews/feature-library-2-swift.md`: this report.

All edits are inside `ios/`. No Android, design-system, plan, parity-checklist, signing, branch, commit or push changes.

## 2. Kotlin files covered and omissions

Base: `feature/library/src/main/java/com/example/unifiedreader/feature/library/`.

All 18 whole files in the brief are covered: `LibraryDerivedStateComputer`, `LibraryDerivedState`, `LibraryPageCounts`, `LibrarySourceIndex`, `LibraryOrderedItemScope`, `LibrarySeriesContinuationResolver`, `LibrarySeriesNext`, `LibraryRatingBadgeState`, `RemoteDownloadActionAvailability`, `LibraryItemActionContext`, `LibraryItemCards`, `LibraryDownloadSelection`, `LibraryCoverPreloadTargets`, `LibraryBookPageModel`, `LibraryReadingCardModel`, `LibraryScrollRestore`, `LibraryScrollPosition`, and `LibraryPerfLog`.

The specified logic declarations and their supporting helpers/constants are covered in `LibraryWindowBadges`, `LibraryHeader`, `LibraryBookDescription`, `LibraryCoverImageRequests`, `LibraryCoverPalette`, `LibraryCoverPlaceholder`, `LibraryBookPageAbout`, `LibraryVisibleCoverPrefetcher`, `LibraryCover`, `LibraryTopBarControls`, and `LibrarySearchPanel`.

From `app/src/main/java/com/example/unifiedreader/`:

- `BookDescriptionRepository.kt`: source-neutral repository, `FetchedDescription`, `RemoteBookDescriptionSource`, internal `ItemDetailsStore`, and `DatabaseItemDetailsStore` over the existing DAO's `getCatalogDescription`, `getDetails` and `insertOrReplace`. Public construction accepts the DAO, source closure and clock; internal construction accepts the fakeable store.
- `LibraryTopBar.kt`: `LibraryRefreshTopBarState` only.
- `LibraryBookPageHost.kt`: public pure lookup/pool/container function and tag/series action functions. Shelves arrive as a list; no dependency on shelves or AppUiState.
- `LibrarySearchPanelHost.kt`: public pure presentation/outcome functions. Cancel and Open restore the initial query, ShowAll keeps it, FilterByTag clears it and applies only a visible panel's filter.

Deliberately omitted as requested: every composable, the repository's concrete-source injected constructor, `isLibraryCompactWindow`, the placeholder drawing/measuring/fitting code, cover animation/tint, `LocalLibraryCoverGeneration`, `LibraryScreenContentTypes`, `LibrarySelectionTip`, `LibrarySearchPanelController`, `LibraryDownloadSelectionTopBarState`, and the refresh extension on AppUiState. No other part 1 implementation was re-ported.

### Parity checklist lines covered in part

References are to `ios/parity/library.md` as read in this worktree. None is ticked: these are logic checks, not phone verification.

| Lines | Logic covered here; remaining work |
|---|---|
| 12 | Per-source raw/root/series index; grid and navigation remain. |
| 24–26 | Continuation resolver, reading-card text/segments/time estimates, reading-order action value; shelf selection and rendering remain. |
| 56, 65–76 | Header summary, ratings, completed-root rollup, placeholder spec and comic classification; layout, drawing and interaction remain. |
| 85–94 | Derived-state sort/filter orchestration, latest series activity and aggregate page counts; menus remain. |
| 135–149 | Search placeholder, tag-pool gate, empty-query results and all exit outcomes; controller, suggestions and panel rendering remain. |
| 153–177 | Book lookup, text, description, facts/tags, file-action choices, related rows and see-all rules; sheet stack, drawing and actual actions remain. |
| 180, 184–186 | Manual read-state eligibility and download selection reconciliation; callbacks and bulk-action UI remain. |
| 190 | Refresh action/state values only; refresh coordination and top bar remain. |
| 206–207 | Context-key generation and scroll-restore decisions; screen hooks and the app's saved-position LRU remain. |
| 219 | Early badges, recompute overlay, prefix-30/full resolution and window signature; screen rerun keys must include recomputed inputs. |
| 228, 230–231 | Image request sizing/policy, preload and visible-prefetch targets/delays, pixel clustering and palette caches; image loader, execution scheduling and animation remain. |

## 3. Tests

The feature's Kotlin module has **224 tests in 39 files**. Part 1 now provides all 106 cases (the current plan records the subsequent fixes to its original coder report). This slice ports the other **118**, plus **6** app repository cases. Test display names match the Kotlin names. The following counts are executing cases; none in this table is disabled.

| Swift test file | Kotlin | Ported | Added |
|---|---:|---:|---:|
| `LibraryDerivedStateComputerTest.swift` | 17 | 17 | 0 |
| `LibraryBookPageModelTest.swift` | 18 | 18 | 0 |
| `LibraryItemCardsTest.swift` | 13 | 13 | 0 |
| `LibraryCoverPlaceholderTest.swift` | 10 | 10 | 0 |
| `LibraryReadingCardModelTest.swift` | 9 | 9 | 0 |
| `LibraryScrollRestoreTest.swift` | 8 | 8 | 0 |
| `LibrarySeriesContinuationResolverTest.swift` | 7 | 7 | 0 |
| `LibraryTileProgressTest.swift` | 6 | 6 | 0 |
| `LibraryCoverPaletteTest.swift` | 5 | 5 | 0 |
| `LibraryCoverImageRequestsTest.swift` | 5 | 5 | 0 |
| `LibraryDownloadSelectionTest.swift` | 4 | 4 | 0 |
| `LibraryVisibleCoverPrefetcherTest.swift` | 4 | 4 | 0 |
| `LibraryWindowBadgesTest.swift` | 3 | 3 | 0 |
| `LibraryHeaderTest.swift` | 3 | 3 | 0 |
| `LibraryCoverPreloadTargetsTest.swift` | 2 | 2 | 0 |
| `LibraryRatingBadgeStateTest.swift` | 2 | 2 | 0 |
| `LibraryBookPageTagRowsTest.swift` | 1 | 1 | 0 |
| `LibraryWindowBadgesResolveTest.swift` | 1 | 1 | 0 |
| `BookDescriptionRepositoryTest.swift` | 6 | 6 | 1 |
| `LibraryPartTwoAddedTest.swift` | — | — | 17 |
| `KotlinStringHashCodeAddedTest.swift` (CoreModel) | — | — | 1 |
| **Total this slice** | **124** | **124** | **19** |

Adaptations preserve each case: cache `assertSame` checks assert equal outputs and a cache hit; Paging snapshots are arrays of optionals with the original leading/trailing placeholders; Robolectric badge recomposition is two explicit resolves with changed inputs; repository fake-store cases use the internal constructor. Closure-bearing values are checked through their data fields. The original generic-chapter cases include Cyrillic.

Added coverage: both 24-entry caches evict at 25 and promote reads; rebuilt equal inputs hit; non-ASCII Base64url; decimal half-up 4.25 → 4.3; language region/non-code; calendar-day counting across the New York DST change; Java string hashes and a known placeholder palette index; known grey/red swatches and transparency; exact palette text with/without accent and `none`, read by a second cache; prefix/full/empty/unneeded window resolves; all book/search host branches; Swift cancellation and a cancelled URL request are rethrown.

- **FeatureLibrary:** 266 registered, 266 execute and pass, 44 suites, zero warnings. This includes part 1, all requested part 2 tests, the repository and all FeatureLibrary additions.
- **CoreModel:** 154 registered, 152 execute and pass, two pre-existing Kotlin-source-scanner skips, 51 suites, zero warnings.
- **Full package:** 1,557 registered, 1,548 execute, 1,547 pass, one fails, nine pre-existing skips, zero warnings. The skips are three Settings decisions, two unavailable-Metal checks, real Keychain opt-in, the opt-in network benchmark and two Kotlin-source-scanner tests.
- **CoreCommon recheck:** 14 execute, 13 pass, the same startup-commit test fails. No tests were removed, disabled or relaxed to obtain a pass.

No Kotlin fixtures were generated: the brief identifies an Android module with no SDK/fixtures on this Mac. Android was not changed. The test data and expected outputs come from the supplied Kotlin cases and the added known-value checks.

## 4. Deviations, mappings and questions

- **Intentional cache difference:** Kotlin's reference-identity boxes become content equality with count-only hashing for those collection fields. Rebuilt equal inputs can hit where Kotlin misses; returned values are the same. The source index, derived cache and facets cache remain under one mutex; both LRU limits are 24. Tests read internal hit counters. Ordered UTF-16-keyed CoreModel collections preserve Kotlin string identity and iteration order.
- **Platform mechanisms:** palette singleton/context/Coil becomes a mutex-protected instance with an injected cache-directory URL and `LibraryCoverPixelSource`; pixel work retains Kotlin Float clustering, stable ordering and first-wins ties. CryptoKit SHA-1 names and Java unsigned hex text retain the disk format. I/O failures remain ignored. No image loader or dispatcher hop is introduced.
- `LibraryPerfLog` uses `os.Logger`, debug level, the requested subsystem/category, monotonic nanoseconds and the same labels/`%.2f ms` text. Logging stays on the corresponding compute/extraction paths and `section` rethrows.
- Compose badge production and app hosts become pure functions; the eventual screen owns task lifetime, reruns, dismissal and callbacks. The window signature records count and UTF-16 first/last IDs. No new autonomous task, detached task, continuation or observer was introduced, so no additional TaskScope/flow lock protocol was needed.
- Function-bearing data values are Sendable structs with Sendable closures, without equality. Other data values are Hashable/Sendable. Kotlin Pair values for facts/tag rows become small named Swift structs. Kotlin public/internal API boundaries are retained, with the specified app-facing rules public.
- `IntSize`, optional `argb8888`, AppRGBA and Foundation dates/locales replace platform types. Day differences use Gregorian calendar days in the requested zone. Locale-sensitive language/count APIs accept a defaulted locale; Java decimal half-up rating formatting is implemented through Decimal rather than C formatting. Java hash overflow uses Int32; Kotlin milliseconds remain Int64.
- Operations that can fail in Kotlin propagate Swift errors: source grouping/derived compute, invalid negative take limits, and reused progress-formatting errors. The description repository handles ordinary failures with the original fallback and rethrows cancellation, including cancelled URLSession work.
- Preserved Kotlin behavior: an unstarted continuation has no progress record at all; partial root progress is not synthesized; series ratings include rated issues independently of completion; paged derived items bypass in-memory sort/filter; a fresh cached nil description falls back to the item's description; source absence/fetch-nil can use the stale stored description. No intentional change to normal library outputs beyond the specified cache-hit mapping.
- No iOS-only API was introduced. No simulator/device run was attempted. UI rendering, image-loader integration and on-device performance are not validated by these Mac tests.

**Open validation blocker:** `Tests/CoreCommonTests/LibraryPreferencesAdditionsTest.swift:66` fails on the Bool returned by the unchanged `Sources/CoreCommon/StartupPreferences.swift` commit implementation (`defaults.synchronize()`). Value assertions pass. The failure repeats in a standalone CoreCommon run; its underlying persistence/environment cause is not established by this task. The current plan records prior full verification outside the sandbox. This brief permits only visibility changes to existing lower-target helpers, plus the named hash addition, so no CoreCommon behavior or test was changed. Next step: rerun the full command outside this restricted environment; if it still fails, investigate CoreCommon in its own authorized change. Do not mark the full-suite gate passed on the evidence here.

## 5. Commands and final output

Scoped source/test reads, test-name/count comparisons, `git status --short`, `git diff`, `git diff --check` and `swift format format --in-place` were used. Formatting covered only new Swift files and the extended cover-request file. `rg` is unavailable; scoped grep/Python reads were used. Temporary generation/audit scripts were removed. Final logs are under the ignored `YabaiKit/.build/slice16-*.log`.

Initial compilation/translation issues were corrected; the first complete FeatureLibrary run's three assertion failures came from optional-string interpolation in translated expected values and were corrected against the Kotlin. Final required command order and results:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test "Added: cover setter dispatches through the protocol and all setters commit without collection" passed after 0.705 seconds.
✔ Suite LibraryParityAddedTest passed after 0.716 seconds.
✔ Test run with 266 tests in 44 suites passed after 0.716 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter CoreModelTests
✔ Test kotlinFixtures() passed after 3.793 seconds.
✔ Suite JournalModelsFixtureTest passed after 3.794 seconds.
✔ Test run with 154 tests in 51 suites passed after 3.794 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.007 seconds.
✔ Suite SourceContractsAddedTest passed after 0.007 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.008 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
Exit 1

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✘ Suite LibraryPreferencesAdditionsTest failed after 0.133 seconds with 1 issue.
✘ Test run with 14 tests in 3 suites failed after 0.134 seconds with 1 issue.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
Exit 1

git diff --check
(no output; exit 0)
```

All test commands used the prescribed script and `--disable-automatic-resolution`; no dependency fetch was allowed. No further full rerun was used to hide the reproducible lower-target failure.

## 6. What IOS_PORT_PLAN.md should now say

Do not mark line 16 Done yet. Suggested status:

> Implemented 2026-12-09, awaiting full-suite validation/review: FeatureLibrary logic part 2, 32 new source files and the existing cover-request file extended. All 118 remaining feature Kotlin tests and six repository tests execute; 18 new FeatureLibrary regressions and one CoreModel Java-hash regression. FeatureLibrary 266/266 passes; CoreModel 152 executable tests pass (two existing skips). Full offline suite blocked by unchanged CoreCommon startup-commit Bool assertion, reproduced separately. No compiler warnings. Coder report: `ios/reviews/feature-library-2-swift.md`. No phone validation or parity ticks.

Add the decided part-2 mappings to Decisions when accepting the slice: count-hashed content cache keys with two 24-entry LRUs, mutex ownership, os Logger timing, injected pixel source and SHA-1 palette cache, pure host/window rules, source-neutral description repository over ItemDetailsDao, Foundation locale/calendar mappings and Java half-up/hash compatibility. The app supplies concrete description sources and the cover decoder later. Keep the line 54 screen/controller exclusions, and leave the parity checklist unchecked until phone verification.
