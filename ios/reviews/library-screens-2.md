# Slice 55 review — library screens, part 2

Changes requested: **one P1 and three P2 findings**, reproduced in five temporary Swift tests. The three required suites pass. Passing tests do not cover the failing interactions below.

Reviewed the working-tree changes and untracked files against `HEAD`; committed slice 61 changes are excluded. Kotlin references below use `K/` for `../feature/library/src/main/java/com/example/unifiedreader/feature/library/`; Swift references use `S/` for `YabaiKit/Sources/FeatureLibrary/`. Line numbers refer to the reviewed working tree.

## Findings, most severe first

### P1 — Exact pages replaces subsequent filter picks with the sheet's initial filters

- **Swift:** `S/LibraryFilterSheet.swift:60`.
- **Kotlin:** `K/LibraryFilterSheet.kt:523–526`; `K/LibraryPagesFilterSection.kt:101–114`.
- **Input:** open Filters with no picks; pick Genre = Fantasy; enter `100` in Exact pages' From field and commit it.
- **Kotlin result:** the current filter state is copied with only `pages` changed: Fantasy remains selected, with a minimum of 100 pages.
- **Swift result:** `genres` becomes empty; the minimum is 100. The callback closes over the initializer's `filters` parameter rather than reading the owner's current `self.filters`. The same callback handles slider and unknown-length changes, so those also use the opening snapshot. Conversely, an opening pick that the user cleared can be restored.
- **Verification:** ran `Slice55AdditionalReviewScratchTests.exactPagesLosesPicksMadeSinceSheetOpened`. It selected Fantasy through the sheet owner, committed through `pagesState`, and asserted the erroneous callback result. Output: `genre after range edit = [], range=...min: Optional(100)...`. Kotlin behavior was checked by source, not by executing Android.
- **Fix direction:** copy the current owner filter state in the range callback. Add a regression that changes another filter after opening the sheet, then edits the range and checks that the other pick survives.

### P2 — Settings tags does not recompute when the host supplies sortings

- **Swift:** `S/tags/LibraryTagsSettingsContent.swift:27,55–66`; `S/tags/LibraryTagsSettingsContent+Views.swift:20–34`.
- **Kotlin:** `K/tags/LibraryTagsSettingsContent.kt:66–81`.
- **Input:** mount Settings tags with a Grimmory book tagged Japan, `sortingBySource == nil`, and no injected store. After loading, the host calls `updateSortings([:])`. Also tested an already computed New entry followed by a saved Japan → Set in / Asia choice.
- **Kotlin result:** `produceState` is keyed by items, source and sorting; the loaded sorting triggers computation. Japan appears under New, then moves to sorted Set in after its saved choice arrives.
- **Swift result:** the mounted page's `model` remains nil after loading. In the already computed case, Japan stays in New. The task is keyed by `taskRevision`, but its backing `revision` is `@ObservationIgnored`; the body does not otherwise read `sortingBySource` in this state. Changing it does not invalidate the view or restart the task. An explicit `recompute()` produces the correct result, which is why the added owner tests pass. `setItems` uses the same non-observable revision and has the same invalidation problem when the page is not reading items for an open tag sheet.
- **Verification:** reran both `settingsInputsDoNotInvalidateTaskKey` and `mountedSettingsDoesNotRefreshAfterHostLoadsSortings` from the saved reproduction in my own scratch file. Observation recorded **zero invalidations**; a mounted `NSHostingView` still had a nil model after the host update. The direct-store path is distinct: `observeStore()` explicitly calls `recompute()`, so a store emission avoids this failure.
- **Fix direction:** make the computation key observable, or have the view observe the actual computation inputs. Test the mounted host-update path without manually calling `recompute()`.

### P2 — Long-pressing a grouped Filters value sorts a nonexistent tag

- **Swift:** `S/LibraryFilterSheet.swift:74–87`, especially the target at line 81; `S/LibraryFilterOverviewSections+Views.swift:112`; `S/tags/LibraryTagSortSheet.swift:40–46,81–90`.
- **Kotlin:** `K/LibraryFilterOverviewSections.kt:243–292` exposes grouped place/time values; `K/tags/LibraryTagSortSheet.kt:79–86,245–252` operates on a real tag/location name. The Kotlin Filters views currently have no sort long press.
- **Binding design requirement:** `../docs/design/system/project/components/LibraryTags/README.md:10–14` requires this long press and says a choice affects every book with the tag.
- **Input:** one Grimmory book has tags `19th century` and `Tokyo`, already classified as ERA and PLACE / ASIA. Filters correctly presents `1800s` in When and `Japan` in Set in. Long-press either grouped value, then choose About.
- **Expected contract:** sorting must address the underlying tag(s), preserving their identity and reporting their actual books. Kotlin's real-tag sheet for `19th century` / `Tokyo` finds one book and edits that tag. There is no Kotlin grouped-value long-press behavior to claim as a direct counterpart.
- **Swift result:** the targets are `.TAG("1800s")` and `.TAG("Japan")`. Both show `New tag · 0 books · Grimmory` and About as their current placement. Choosing About sends a write for the synthetic name. Applying those writes leaves `19th century` classified as ERA and `Tokyo` as PLACE; the intended edit has no effect, and Filter by it is absent because the sheet found no books.
- **Verification:** reran `longPressTargetsSyntheticFacetInsteadOfUnderlyingTag`. It builds the real facets, opens each target, loads its books, captures the writes, and verifies that the original classifications remain unchanged. Kotlin's lookup/write contract was checked by source.
- **Judgment:** adding the long press is justified by the binding design system; removing it merely to match the missing Kotlin gesture would not satisfy the brief. Resolve grouped values to real identities, with an explicit policy for a pile/country representing multiple tags. Do not persist the display label as an unrelated tag choice.

### P2 — The content-height tag sheet has no overflow scrolling

- **Swift:** `S/tags/LibraryTagSortSheet+Views.swift:14–17,25–55`; `YabaiKit/Sources/YabaiUI/AppSheet.swift:40,46–52`.
- **Kotlin:** `K/tags/LibraryTagSortSheet.kt:94` and its book/action items at lines 152–193 use a constrained `LazyColumn`.
- **Input:** a Japan tag classified as Set in / Asia, with five books and Filter by it enabled, at a normal compact width of 375 points.
- **Kotlin result:** the tag-sheet body scrolls when the explanation, region chips, books and final action exceed the available height.
- **Swift result:** the actual kit layout plus `LibraryTagSortContent` measures **925 points high** at 375 wide. The `.content` branch forces its intrinsic vertical size and bypasses the kit's `ScrollView`; the feature supplies only a `VStack`. This exceeds a 375 × 667 iPhone's entire screen before safe areas. There is no scrolling path to the overflowing books/final action.
- **Verification:** reran `tagSheetContentExceedsCompactPhoneWithoutScrollContainer` using `NSHostingView.fittingSize` around the actual `AppSheetLayout(height: .content)` and feature content. Measured height: `925.0`. Lack of a scroll container is verified by source. Native iOS detent clamping/clipping was not run; the measurement is a Mac layout reproduction, not a device screenshot.
- **Fix direction:** retain content height for short sheets, cap tall content to available height, and allow its body to scroll while retaining the header. Merely choosing the named `.content` policy is insufficient for this content.

## Instrumentation tests and existing-test changes

The current Kotlin module contains **227 unit tests in 40 files** and **16 instrumentation tests in seven files**. This slice owns exactly the **five** cases in `../feature/library/src/androidTest/java/com/example/unifiedreader/feature/library/LibraryBrowseOptionsSelectorTest.kt`; earlier slices own the other cases.

**Five adapted owner ports, zero missing, zero disabled, zero weakened behavioral outcomes within the brief's permitted owner adaptation.** Native existence, accessibility and gesture assertions are not executed as UI automation; the table distinguishes those from the preserved value assertions.

| Kotlin test / Swift name | Adaptation and assertions |
|---|---|
| `browseMenuShowsAndUpdatesGridCellSize` | `state.open()` replaces clicking Last read to open the menu. Checks Last read, size-control availability, Large, slider identifier constant, position 0 → callback 70 and Tiny. The actual rendered `Cover size` node and SetProgress accessibility action are not driven; source wiring connects the kit slider to the tested setter. |
| `browseMenuShowsIssueCountSortWhenAvailable` | Opens the owner, checks Number of issues in the supplied options, selects its section/option ID, checks the ISSUE_COUNT callback. |
| `browseMenuShowsLockedSortLabel` | Opens the owner, checks Order and Manual order, and retains the unchanged LAST_READ assertion. The original does not attempt to click the locked row. |
| `browseMenuTogglesFadeReadItems` | Opens the owner, checks Last read and Fade read books, invokes the setter and preserves the true callback assertion. Native switch/row tapping is not automated. |
| `genericBrowseMenuSelectsOptionById` | Opens the owner, checks Custom order and Title, selects by IDs and preserves the exact `sort:title` result. |

There are **32 added slice tests**: 12 general owner tests, 14 search/tags/store tests, and six render tests. They all execute. The render tests exercise content children rather than native modal/scroll containers; they cannot establish sheet overflow behavior. The Settings tests explicitly call `recompute()`, and the page-field tests exercise the field owner without the enclosing sheet's stale capture. Those gaps explain findings 1 and 2. The long-press tests use values without checking that the targeted tag exists in the source books, missing finding 3.

`YabaiKit/Tests/YabaiUITests/PartTwoFixRoundOneTest.swift:138–149`: the coder changed `anchoredCardStartsItsOwnEntrance` from a fixed 400 ms wait to an endpoint poll, bounded at two seconds. All three original assertions remain: first width 96, an intermediate width between 96 and 100, final width within 0.2 of 100. No skip, looser geometry tolerance or removed intermediate-frame assertion was introduced. I accept this as a bounded timing-flake correction. It passed in the required YabaiUI run; that does not prove it can never flake under heavier load. I did not edit it.

Existing skips are unchanged: two device-only FeatureLibrary tests and three previously documented FeatureLibraryShelves cases. No scratch test remains.

## Remaining requested checks

| Area | Reviewed result and evidence limits |
|---|---|
| Filters state/effects | Reviewed open section, saved Find/facet query, page/letter stack and Back, request token, Clear all/page, Show/dismiss and Save callbacks. The external `filterPanelRequest` opens the sheet in existing `LibraryScreenState`; the new host forwards request changes and the owner deduplicates a supplied request. Kotlin uses a change-keyed integer, with no request-consumed callback. Added tests exercise these owner transitions. Actual native scroll-to-letter/section was not driven. |
| Section forms and values | Tiles, check rows, top chips, letters, eight series stacks, place rows/share bars/cities, timeline and length tiles call the existing models. Checked selected-value retention, limits, labels/count sources and callback wiring against the listed Kotlin drawing files. Find uses the existing grouped/marked matches; facet pages use selected/letter groups and Set in/When's own form while the query is blank. Exact pages is the authorized internal page mapping; its callback has finding 1. |
| Applied chips / heading | Uses `appliedLibraryFilters` for order, labels, badge count and removal. Tap calls `openFilters(panel)`; removal passes the model's `without`. Empty applied row is omitted. Heading retains its count. The current sort, locked Order/Manual order, issue/page availability and selected-mode exceptions match Kotlin. |
| Sort and view | Half-height kit sheet. Sort selection closes before callback; size/fade/shape controls keep it open. Five size values 70/96/140/176/240 and live callbacks are tested. Grid column behavior belongs to the unchanged slice 54 grid. Generic section/option IDs remain reusable. View-mode callback is exposed; no extra picker absent from Kotlin was invented. |
| Tags | New versus sorted, >10 guess-review threshold, never applying an unaccepted guess, source order, tab/query, folds, region/era groups and location-only region selection were compared with Kotlin. Public owner/content and optional store integration exist. Host updates and grouped long press have findings 2 and 3; sheet height has finding 4. |
| Search query and effects | **The coder's no-debounce claim is correct.** `K/LibrarySearchPanel.kt:89–102` starts suggestions keyed by query/pool/sorting and resets scroll on query; it forwards edits directly. `../app/src/main/java/com/example/unifiedreader/LibrarySearchPanelHost.kt` has no debounce. Kotlin's kit field requests focus in `LaunchedEffect(autoFocus)` (`AppSearchField.kt:83–84`). Swift forwards edits immediately, requests focus from the view task, forwards that to the kit field and uses a revision-keyed suggestion task with stale-result/cancellation checks. No debounce should be added for parity. |
| Search content and outcomes | Hint or tags → Books → final Show all; 50-result cap, total match count, no-match text, snippet/read-state helpers and first result are present. Cancel/Open restore query-at-open; Open then opens the book; Show all keeps the query; tag outcome clears it and applies only a supported panel. Tests check all four outcomes and duplicate close. The default library tag-strip slot forwards the picked chip. Full-screen content uses the kit's bottom field; app routing remains line 46. |
| Phone structure | Filters is `.full`, with header and footer outside its own scrolling content; Show and Save sit beside each other. Facets share that sheet. Sort is `.half`; tag sort is `.content` with the overflow defect above. Settings content is one column. No top-bar search container or docked panel is drawn. Dock rules are pure, including load-vs-user-change and repeated show requests. |
| Strings and drawing | Compared visible strings in the listed views with Kotlin and the authorized phone mappings. Feature drawing uses kit controls, layout/type/color values; no SF Symbols or direct feature `.sheet`/`.alert` calls found. `AppLayoutRuleTest`, `DesignSystemRuleTest`, and `FeatureMaterialImportRuleTest` all pass. The kit's own `.sheet` implementation is the intended platform adapter. |
| Concurrency | No new detached task or owner-created unstructured task found. Computations/store collectors/writes are awaited from view tasks; async computations check cancellation before publishing, and persistence checks cancellation before recording a failure. View-task terminal `try?`/catch handlers end the task; they do not retry or publish fallback data after cancellation. Existing cancellation tests pass. Native disappear/reappear races and every possible store failure were not exhaustively stress-tested. |

### Slice 54 changes and later seams

Only `S/LibraryScreen.swift` changes existing FeatureLibrary screen source: default implementations fill `headingActions`, `appliedFilters`, `searchTagStrip` and `filterSheet`; the empty applied row is guarded to remove its layout footprint. These are necessary slot integration changes. `LibraryScreenState.swift`, existing FeatureLibrary tests and FeatureLibraryShelves sources/tests are unchanged. The slice 54 suites remain passing.

- **Line 46:** `LibrarySearchPanel`, `LibrarySearchPanelState` and `LibrarySearchPanelController` expose query/filter/open/closed callbacks. `LibraryScreenSlots` and `LibraryScreenCallbacks` remain the assembly seam; `libraryTagSorting` supplies sortings, books and persistence callbacks. No route/tab/scaffold was added. The host must create/manage the search presentation and connect tab-icon cancellation.
- **Line 56:** `LibraryBrowseOptionsMenu` / `LibraryBrowseControlsState`, `LibraryBrowseTopBarSearchField`, and public tag-sort view/owner are available. Existing `onFilterByTag`, item selection and book-page callbacks remain. No book/series/See all screen was added as a stand-in.
- **Line 59:** `onSaveFiltersAsList`, sheet `onSaveAsList` and `LibraryFilterListMode` retain the callback boundary. No list persistence or list page was added.
- **Settings:** `LibraryTagsSettingsContent` / `LibraryTagsSettingsState` are public; the enclosing page, scrolling and navigation remain the Settings host's responsibility.

No dependency, package/resource, signing or Android change is in this slice's working-tree diff. New iOS-only API reviewed: `.keyboardType(numeric ? .numberPad : .default)` in `YabaiUI/AppTextField.swift`, guarded by `#if os(iOS)`. Number-pad dismissal/commit needs a phone check.

## Commands and final output

All tests used the prescribed script with automatic resolution disabled. No fetching, simulator build or Android run was attempted. Scratch files were deleted before the three clean target runs.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests.Slice55ReviewScratchTests
✔ Suite Slice55ReviewScratchTests passed after 0.461 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.461 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests.Slice55AdditionalReviewScratchTests
✔ Suite Slice55AdditionalReviewScratchTests passed after 0.001 seconds.
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 2.441 seconds.
✔ Suite LibraryScreenTopContentTest passed after 2.442 seconds.
✔ Test run with 338 tests in 60 suites passed after 2.442 seconds.
Exit 0 — 336 executed, 2 existing skips

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite PartTwoFixRoundOneTest passed after 0.869 seconds.
✔ Suite ComponentRenderTest passed after 0.869 seconds.
✔ Test run with 126 tests in 20 suites passed after 0.869 seconds.
Exit 0 — 126 executed

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test added_current_kotlin_loading_transition() passed after 0.306 seconds.
✔ Suite LibraryShelvesScreensAddedTests passed after 0.306 seconds.
✔ Test run with 53 tests in 11 suites passed after 0.307 seconds.
Exit 0 — 50 executed, 3 existing skips

git diff --check
(no output; exit 0)
```

Scratch tests deliberately assert the observed defects; their passing results confirm reproduction, not correctness. Logs: `/tmp/slice55-review-scratch.log`, `/tmp/slice55-review-additional.log`, `/tmp/slice55-review-library.log`, `/tmp/slice55-review-ui.log`, `/tmp/slice55-review-shelves.log`. Target runs emitted the existing ZIPFoundation watchOS-version manifest deprecation, with no warnings in the changed targets. The copied scratch had an unnecessary `try` warning; it was removed with the scratch file.

## Not checked and handoff

No device/simulator validation: actual sheet detents, nested presentation, keyboard safe areas and number-pad dismissal, focus/VoiceOver, native tap/hold arbitration, physical scroll-to-letter/Back behavior, Dynamic Type and the real cover loader remain unverified. Mac rendering is not a substitute for these. I did not rerun the full package, regenerate Kotlin fixtures, rerun Android tests, or re-review committed slice 61 / all earlier library logic. The coder's previously incomplete full-package gate remains separate from the three successful reviewer runs.

**Files created/changed by this review:** only `ios/reviews/library-screens-2.md` remains. Temporary tests under `YabaiKit/Tests/FeatureLibraryTests` were removed; sources, existing tests and the read-only prior scratch were not changed.

**Kotlin coverage:** all 14 drawing/state files named in the brief, plus the app search controller/host and the five selector instrumentation tests, were compared. The top-bar container, dock drawing, routes, book/series/See all, enclosing Settings screen and list storage remain deliberately outside the phone slice. Earlier model implementations/tests were used as dependencies, not re-ported.

**Plan handoff:** keep line 55 implemented but awaiting fixes/re-review for these four findings, plus the separate full-package/iOS validation gates. Record that all five instrumentation ports and 32 added tests execute, the required target suites pass, and search is immediate in Kotlin. Do not mark phone parity complete. Clarify grouped-value tag sorting and overflow behavior for content-height sheets in the design documentation when fixing them; this review changes neither the plan nor the design system.
