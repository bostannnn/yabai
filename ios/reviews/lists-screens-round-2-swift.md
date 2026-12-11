# Slice 59 — Lists screens, fix round 2

Fixed the five requested P2 findings. Each regression was executed and failed before its fix; all five pass in the final FeatureLists run. Changes are confined to `ios/`. The two earlier reports are unchanged.

## 1. Files created or changed

Paths relative to `ios/`:

- Changed `YabaiKit/Sources/FeatureLists/ListsScreenState.swift`: complete-catalog selection payloads, normalized place choice, retained captions, cover-grid letter headings.
- Changed `YabaiKit/Sources/FeatureLists/ListsScreen+Views.swift`: draw retained captions; extracted the production strip-tile renderer for the computation-count regression.
- Created `YabaiKit/Sources/FeatureLists/ListsCellPresentation.swift`: retained row/search lines and the phone cover-grid letter-heading adaptation.
- Changed `YabaiKit/Sources/FeatureLists/UserListPageState.swift`: retain each item's `isSeries` decision and the saved-picks/narrowing chip visibility branches.
- Changed `YabaiKit/Sources/FeatureLists/UserListPage+Views.swift`: use the owner's chip visibility; expose the actual optional Filters chip internally so the test invokes its real callback.
- Created `YabaiKit/Tests/FeatureListsTests/ListsScreensRound2Test.swift`: five regression tests, including both Pin/Hide cases and all 48 saved view/sort/kind combinations.
- Changed `YabaiKit/Tests/FeatureListsTests/ListsScreenOwnersAddedTest.swift`: corrected the obsolete expectation that the owner forces Rows to expect Covers. All other assertions remain.
- Created this report, `reviews/lists-screens-round-2-swift.md`.

No YabaiUI, FeatureLibrary, package/dependency, Android, signing, generated-token, design-system, or external Markdown changes were made in this round. No Stump-specific Swift was added. No commit, branch, push, or fetch was performed. Existing uncommitted slice work was preserved.

## 2. Kotlin coverage

The fixes follow these source paths under `feature/lists/src/main/java/com/example/unifiedreader/feature/lists/`:

- `ListsScreen.kt`: selection survives place changes; `placeChoice` supplies the place view; cell construction is retained separately from selection.
- `ListsParts.kt`, `ListsBrowse.kt`, `ListsCells.kt`: strip captions, context-sensitive row captions, and a search book's list positions. Existing caption algorithms and slice-21 cell-building behavior remain unchanged.
- `UserListPage.kt:250–266`: saved-picks Filters branch before ordinary narrowing; `:315` and `:558`: per-item Kavita series decision and caption choice.
- `ListPreferences.kt` / the existing Swift `ListsChoices.placeChoice`: old persisted Rows choices normalize to Covers.
- `app/src/main/java/com/example/unifiedreader/ListsRoute.kt:774–799`: Pin and Hide use all selected IDs.

The regressions reuse the existing `ListsBrowseTest` and `CollectionSeriesTest` fixtures; saved Filter picks use the existing `toListRules` conversion. Kotlin and Gradle were not executed and no new JVM fixtures are claimed. Other screen/editor/sheet code is outside the five findings and was not changed or re-ported.

## 3. Findings, regressions, and failing-then-passing evidence

The module still has **60 Kotlin unit tests in 14 files**, with their existing Swift ports unchanged (the slice-21 report classifies 48 as faithful and 12 as coroutine adaptations). There are **zero Kotlin instrumentation tests** for these screens. This round ports no additional Kotlin test, skips none, and adds **five Swift regressions**. FeatureLists now runs **100 tests in 20 suites** (95 before this round). The old screen-owner Rows expectation was corrected, not dropped.

The first red run introduced only test seams around the original drawing computations and the original Filters visibility predicate. The fixes followed the observed failures. The Filters fixture was corrected from legacy encoded rules to a spec containing both generated rules and saved picks; that exact fixture was separately rerun with the original visibility predicate and failed with `filtersCount == 1` before the fixed predicate was restored.

### 1. Pin and Hide preserve selection across places

`selectedLists` resolves IDs against `catalog.listsOf(.All)`. Select all still uses the current place's `selectableIds`.

`selectionAcrossPlacesKeepsBothPayloadIDs(pin:)` selects `list:a` on All, switches to Kavita, selects `kavita:shelf:1`, then invokes Hide or Pin. Both payloads are asserted against the written-out array `["list:a", "kavita:shelf:1"]`, never against `selectedLists`. It also verifies selection closes and Kavita's subsequent Select all excludes the device list.

```text
Before: payload.withLock { $0 } → ["kavita:shelf:1"]
✘ Test selectionAcrossPlacesKeepsBothPayloadIDs(pin:) with 2 test cases failed after 0.887 seconds with 2 issues.
```

### 2. Collection captions distinguish series and books

`UserListPageState.Book` retains `isSeries`, computed from `item.sourceType == .KAVITA && item.isSeriesContainer()`. The retained caption chooses `seriesRowLine` or `rowLine` from that decision, regardless of the list kind.

`collectionKeepsSeriesAndBookCaptions` uses Saga and Dune from `CollectionSeriesTest`: Saga is a series with `2 issues`; Dune is an ordinary book with `EPUB`. Updating Dune's reading progress verifies its caption becomes `Page 25 of 100`.

```text
Before: dune.line → "Series" (expected "EPUB")
Before: Dune's progressed line → "25%" (expected "Page 25 of 100")
✘ Test collectionKeepsSeriesAndBookCaptions() failed after 0.885 seconds with 2 issues.
```

### 3. An empty saved-Filters list keeps its Filters chip

The owner retains `showsFilters`: editable device saved picks always show the chip, with their applied count; the fallback narrowing chip requires resolved books and excludes collections. The view consumes that state. Its existing `openFilters` routes saved picks to Edit.

`emptySavedFiltersChipKeepsCountAndEditAction` uses a Grimmory Not started smart list, generated rules plus saved picks, Date added, and zero books. It obtains the production chip, checks badge count 1, invokes its `onClick`, and verifies Edit fires once while narrowing does not. It also checks empty ordinary lists, populated ordinary narrowing, and collection exclusion.

```text
Before (corrected saved-picks fixture, original visibility predicate):
filtersCount → 1
page.filtersChip → nil
✘ Test emptySavedFiltersChipKeepsCountAndEditAction() failed after 0.054 seconds with 1 issue.
✘ Test run with 1 test in 1 suite failed after 0.055 seconds with 1 issue.
```

This is the actual chip callback, invoked through `@testable import YabaiUI`; no native pointer/touch interaction is claimed.

### 4. Drawing consumes retained captions

`ListPresentation` retains strip tile captions. `ListsCellPresentation` retains row lines with their kind/place context and search-book location lines. The drawing path no longer calls `tileCaption`, `lineOf`, or `whereLine`.

The owner's existing cell key includes catalog identity, place/choices, query, fold, under-way state and columns; the catalog is immutable and includes progress. The list-presentation key includes catalog identity and cover-item inputs. Selection and redraws change neither key.

`captionsRecomputeOnlyWhenInputsChange` injects `onCaptionComputation` at the actual computation calls, counting tile/row/book derivations. It renders the production strip tile and search rows with ImageRenderer: repeated drawing and selection/synchronization do no caption work. It separately changes query, choices, catalog contents and progress, verifies recomputation, then redraws without further work. It also checks the retained book-position and updated progress text.

```text
Before, first drawing:
counts → [book: 2, row: 4, tile: 1]
before → [:]
Expectation failed: counts == before
✘ Test captionsRecomputeOnlyWhenInputsChange() failed after 0.885 seconds with 17 issues.
```

The count dictionary above omits only Swift's qualified enum type names for readability. No timing threshold or frame-rate claim is used.

### 5. Place pages use the cover grid

Removed the owner-level `.Rows` override. The page now uses `choices.placeChoice(shown)` unchanged, including normalization of old Rows preferences. The phone owner inserts letter headings into its cover cells and retains jump targets; the existing three-column packing, grid gap and letter strip remain. The slice-21 pure Kotlin cell builder is untouched. Finished/Hidden fold rows and search rows keep their existing behavior.

`placePagesUseTilesForEverySavedChoice` checks all 48 view/sort/kind combinations, including saved Rows: 24 lists produce 24 tiles and eight rows of three tiles, with no ordinary list-row cells. For Name sorting it verifies the letter label, strip, target and current-letter update beyond 20 lists.

```text
Before: state.page?.choice.view → Rows (expected Covers)
Before: tile count → 0 (expected 24)
✘ Test placePagesUseTilesForEverySavedChoice() failed after 0.885 seconds with 192 issues.
```

**Correction to the coder's report:** its section 5 claim that Rows were a decided iPhone adaptation is incorrect. The design system requires cover tiles for every place and no Show as control. The iPhone wording “then the rows” describes the following content; it does not override the cover-grid rule. Neither existing report was edited.

### Final passing regression output

```text
✔ Test collectionKeepsSeriesAndBookCaptions() passed after 1.331 seconds.
✔ Test emptySavedFiltersChipKeepsCountAndEditAction() passed after 1.331 seconds.
✔ Test selectionAcrossPlacesKeepsBothPayloadIDs(pin:) with 2 test cases passed after 1.331 seconds.
✔ Test captionsRecomputeOnlyWhenInputsChange() passed after 1.331 seconds.
✔ Test placePagesUseTilesForEverySavedChoice() passed after 1.331 seconds.
```

## 4. Deviations, questions, and visual inspection

No new behavioral deviation from Kotlin was introduced for selection, captions or Filters. Retaining drawing computations is the Swift ownership requirement. Cover-grid letter headings and the letter strip follow the binding iPhone design; the Kotlin cell builder itself only emits those headings for Rows, so the adaptation lives in the phone presentation layer. No design-system edit is needed for these five fixes.

Re-rendered `YabaiKit/.build/slice59-renders/lists-top.png` at **393 points** via the existing `addedListsTopAt393` smoke test and visually inspected it. The reading-order card precedes the place chips; Your lists uses three aligned cover columns with captions. The last place chip is clipped at the right edge in the static scroll-content fixture. The other existing smoke tests also ran.

The render mounts production child content outside native scroll containers. It does not establish native scrolling, letter-strip touch gestures, menu interactions, navigation, sheet behavior, VoiceOver or Dynamic Type. No simulator/device build was run. No iOS-only API was introduced or newly relied upon by this round. App assembly and store writes remain outside slice 59.

No outstanding question blocks these five fixes. Claude still owns the outside-sandbox full suite and device validation.

## 5. Commands and final output

All SwiftPM invocations used `scripts/kit-test.sh` with `--disable-automatic-resolution` and the existing `.build` resolution. **The full suite was not run.** Initial test compilation errors in the new fixture were corrected before the executable red runs; an unnecessary `try` warning was removed before the final FeatureLists run.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter ListsScreensRound2Test
✘ Test run with 5 tests in 1 suite failed after 0.888 seconds with 214 issues.
(exit 1: initial red run; use the separate saved-picks red run below for finding 3)

scripts/kit-test.sh --disable-automatic-resolution --filter ListsScreensRound2Test.emptySavedFiltersChipKeepsCountAndEditAction
✘ Test run with 1 test in 1 suite failed after 0.055 seconds with 1 issue.
(exit 1: corrected fixture against original visibility)

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Test run with 100 tests in 20 suites passed after 1.335 seconds.
(exit 0)

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 129 tests in 22 suites passed after 2.911 seconds.
(exit 0)

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 367 tests in 68 suites passed after 6.217 seconds.
(exit 0)

git diff HEAD --check
(no output; exit 0)
```

An intermediate focused run passed findings 1, 2, 4 and 5 but exposed the legacy Filters fixture; its log is retained as `slice59-round2-green.log` despite that run exiting 1. The authoritative final passing output is the FeatureLists log above.

Final builds have only the existing ZIPFoundation watchOS-v4 deprecation warning. The new presentation/test files were formatted with `xcrun swift-format format --in-place`; other source formatting was left intact. Inspection used `git status --short`, `git diff HEAD`, scoped file reads/diffs and the image viewer. `rg` is unavailable in this environment, so scoped `grep`/`find` were used.

Logs, the five original modified-file snapshots, and the scoped round-2 diff are retained under `YabaiKit/.build/slice59-round2/`; command logs also remain at `/tmp/slice59-round2-*.log`. The smoke image remains under `.build/slice59-renders/`.

## 6. What `../IOS_PORT_PLAN.md` should say

Record that slice 59's five requested fixes are complete: cross-place Pin/Hide, per-item collection captions, empty saved-Filters chip/action, retained drawing captions with computation-count coverage, and cover-grid place pages with letter headings/jump targets. Correct the earlier Rows adaptation claim. Record FeatureLists **100**, YabaiUI **129**, and FeatureLibrary **367** passing tests, and the inspected 393-point Lists top render.

Keep Claude's outside-sandbox full-suite check and native/device validation pending. Do not mark lines 37/46 integration, app routing/store writes, or phone acceptance complete from this Mac run. No plan or design-system file was edited.
