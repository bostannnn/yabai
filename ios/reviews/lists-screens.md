# Slice 59 review — Lists screens

Reviewed 2026-12-11 against the working tree, including untracked files, `git diff HEAD`, the coder's report, the eleven named Kotlin files, and the iPhone decisions. **Changes requested.** No production source or existing test was edited.

Paths below: `S/` = `ios/YabaiKit/Sources/FeatureLists/`; `K/` = `feature/lists/src/main/java/com/example/unifiedreader/feature/lists/`; `A/` = `app/src/main/java/com/example/unifiedreader/`. Kotlin outcomes below are traced from source; Kotlin/Gradle was not executed.

## Findings

### 1. [P2] Pin and Hide drop selected lists outside the current place

- **Swift:** `S/ListsScreenState.swift:188–197`, especially `catalog.listsOf(shown)` in `selectedLists`.
- **Kotlin:** `K/ListsScreen.kt:137–142` retains/toggles the supplied selection independently of the place; its place-chip callback does not clear selection. `A/ListsRoute.kt:774–799` applies Pin/Hide to the selected IDs, not only those belonging to the current place.
- **Input:** select your own list on All, switch to Kavita while selecting, select a Kavita reading list, then Hide. Both place chips and selection remain usable in this state.
- **Expected:** both selected lists are passed to Hide. **Actual:** the selection contains two IDs, but `onHide` receives only the Kavita list; selection then closes. The same narrowing affects Pin. In the existing browse fixture, expected IDs were `list:a` and `kavita:shelf:1`; actual payload contained only `kavita:shelf:1`.
- **Verification:** ran scratch owner test `selectionAcrossPlacesMustApplyToEverySelectedList`; its callback assertion failed. No store write was performed.
- Resolve selected IDs against the complete catalog when constructing the action payload. The current place should determine Select all, not discard already selected IDs.

### 2. [P2] Collection rows treat ordinary books as series when choosing their caption

- **Swift:** `S/UserListPageState.swift:240–243` chooses `seriesRowLine()` solely because the list is a collection; `S/UserListPage+Views.swift:144–151` displays that result.
- **Kotlin:** `K/UserListPage.kt:315` checks whether the actual item is a Kavita series container; `K/UserListPage.kt:558` chooses the caption using that result. A book-series collection entry can resolve to its first ordinary book, as covered by the existing `CollectionSeriesTest`.
- **Input:** the existing realistic collection fixture containing the Saga comic series and Dune as an EPUB book, with no reading progress.
- **Expected:** Dune uses the normal book caption, `EPUB` for this fixture. **Actual:** it uses the series caption, `Series`, losing its book metadata/format line. The issue also affects partially read books whose normal caption includes their page position.
- **Verification:** ran scratch owner test `collectionNovelMustUseBookCaption` using `CollectionSeriesTest` and the existing pure caption helpers; the equality assertion failed. The fixture explicitly verifies that Dune is not a series container.
- Retain the per-item series-container decision in the page presentation model; drawing the collection as rows does not require changing the meaning of its captions.

### 3. [P2] An empty smart list saved from Filters loses its Filters chip and count

- **Swift:** `S/UserListPage+Views.swift:113–117` requires a nonempty `listItems` array for every Filters chip.
- **Kotlin:** `K/UserListPage.kt:253–266` first handles editable device smart lists with saved Filter picks, independently of whether they currently contain any books. Only the ordinary narrowing chip requires books.
- **Input:** an editable device smart list saved from Grimmory's Not started filter, with valid generated rules, Date added order, and zero current matches.
- **Expected:** the Filters chip remains visible with count 1 and opens Change filters. **Actual:** the owner computes `filtersCount == 1`, but the view omits the chip. The separate Change filters button still exists; this is a missing control and count, not a complete inability to edit the list.
- **Verification:** ran scratch test `emptySavedFiltersPageKeepsFiltersChip`, drove the real owner, rendered production `pageContent` at 393 points, and inspected the image. The test also compared the exact Swift and Kotlin visibility predicates and failed (`false` versus `true`). Native tapping was not exercised.
- Preserve the Kotlin saved-picks branch when deriving chip visibility.

### 4. [P2] List and search captions are still derived during drawing

- **Swift:** `S/ListsScreen+Views.swift:134`, `:145`, and `:168` call `tileCaption`, `cell.lineOf`, and `book.whereLine()` from the view's drawing builders. `YabaiKit/Sources/FeatureLists/ListsBrowse.swift:346–369` scans entries for read counts; `:382–388` sorts each containing list to produce a search book's position.
- **Kotlin:** corresponding computations are `K/ListsScreen.kt:248,256`, `K/ListsParts.kt:393`, and `K/ListsBrowse.kt:278–284`. The Swift-specific requirement in the brief, How it maps §1 and review priorities §1–2, explicitly requires retained derived models and views that do not recompute model logic.
- **Input:** an ordinary search result for a book belonging to reading orders, or a place page containing reading lists; redraw it without changing the catalog, progress, query, or choices (for example during selection).
- **Expected for this port:** render retained captions until their input keys change. **Actual:** the drawing path sorts/scans entries again to derive those captions. Text parity is not disputed; this is the specified ownership/caching rule, not a measured frame-rate claim.
- **Verification:** source inspection plus the executed scratch source guard `screenDrawingDoesNotRecomputeModelCaptions`, which failed on all three calls. No runtime performance benchmark was run.
- Store these lines alongside the retained cell/search presentations, with keys covering the relevant catalog/progress/row context.

## Tests and verification

- The Kotlin module contains **60 unit tests in 14 files**. This slice changes none of their existing Swift counterparts. There are **zero Kotlin instrumentation tests** for the requested screens: new UI tests ported faithfully **0**, weakened **0**, missing **0**. No existing test deletion or weakening was introduced by this diff; this review did not re-audit all slice-21 algorithms.
- The slice adds **23 FeatureLists tests** and **2 YabaiUI tests**. The requested FeatureLists run contains **95 tests** (72 existing + 23 added). Added owner tests exercise mutations, callbacks, snapshots, rule matching, cancellation and sheets rather than only construction. The three render tests are smoke checks, not interaction tests.
- Gaps exposed here: selection tests never switch places during a selection; page tests do not cover a collection's ordinary EPUB entry or an empty saved-Filter list. The Pin/Hide test derives its expected payload from `state.selectedLists`, so it cannot detect that helper dropping selected IDs.
- Five temporary scratch tests were added in `YabaiKit/Tests/FeatureListsTests/Slice59ReviewScratchTest.swift`: three behavior reproductions above, one source guard, and one positive drag test. The drag test drives two `AppReorderState.onDrag` moves before a view update and verifies successive drafts `[b,a,c]`, `[b,c,a]`, with order changed to Custom. All scratch source was deleted after execution.
- Visually inspected the three generated 393-point smoke images (Lists top, list page, Add to list) and the empty saved-Filters page reproduction. These render production child views outside native scroll containers.
- `Package.swift` adds exactly the direct `FeatureLists → YabaiUI` edge. No added Stump-specific code, fixtures, or strings were found in the new Swift files or diff additions. Existing Stump code was left untouched.
- The YabaiUI source-rule tests passed. No added SF Symbols, direct `.sheet`/`.alert`, detached tasks, force-try, or unchecked Sendable declarations were found in FeatureLists. Smart-rule analysis uses `@concurrent`, is invoked by `.task(id: analysisRevision)`, and checks cancellation/revision before publishing. The existing added cancellation test passed.
- Source review confirmed the toolbar/selection views and callbacks for host placement; kit content/half-to-full sheets and dialog cards; a single-column editor; the cover-loader and library item-menu seams. App routing, store writes and Undo remain explicitly outside this slice.

## Commands and final output

All SwiftPM commands used the existing offline `.build` resolution. No full-suite or simulator run was attempted.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Suite SmartListEditorOwnersAddedTest passed after 4.246 seconds.
✔ Test run with 95 tests in 19 suites passed after 4.247 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 17.162 seconds.
✔ Test run with 129 tests in 22 suites passed after 17.166 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 5.288 seconds.
✔ Test run with 367 tests in 68 suites passed after 5.288 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter Slice59ReviewScratchTest
✔ Test severalDragMovesReadLatestDraft() passed after 1.211 seconds.
✘ Suite Slice59ReviewScratchTest failed after 1.212 seconds with 6 issues.
✘ Test run with 5 tests in 1 suite failed after 1.212 seconds with 6 issues.

git diff HEAD --check
(no output; exit 0)
```

All three requested filtered commands exited 0. The scratch command exited 1 intentionally: three behavior assertions and three source-guard assertions reproduce the four findings; the drag test passed. FeatureLibrary ran after the scratch source was deleted. The full suite was not run.

The logs are `/tmp/slice59-featurelists.log`, `/tmp/slice59-yabaiui.log`, `/tmp/slice59-scratch.log` and `/tmp/slice59-featurelibrary.log`. The dependency manifest emits ZIPFoundation's existing watchOS deployment-target deprecation warning; no warnings in the changed targets were observed.

## Scope and limits

Read and compared all eleven requested Kotlin files: `ListsScreen`, `ListsParts`, `ListsRouteState`, `UserListPage`, `UserListEditor`, `SmartListEditor`, `SmartListEditorParts`, `SmartListRuleSheets`, `AddToListSheet`, `NewListDialog`, and `WhatListsShowsSheet`. Read the relevant app-side menu/selection code only to check the host-facing contracts. No named screen file was omitted. The deliberate tablet-only omissions are outside this phone review.

Not verified on a device: actual toolbar glass grouping; native menu supporting text; focus/keyboard handoff; sheet detent transitions; native drag gestures; full scroll geometry, restoration and letter-strip gestures; safe-area/tab-bar integration; Dynamic Type. Owner snapshot and scroll-report tests do not establish native scroll restoration. No iOS-only code path or live server write was executed. No independent Kotlin fixture generation was performed.

## Files and plan

The only retained review change is `ios/reviews/lists-screens.md`; source and existing tests are unchanged. Temporary scratch source is deleted; test/build outputs remain under `.build` and `/tmp`.

`../IOS_PORT_PLAN.md` should leave line 59 awaiting fixes for these findings, followed by the focused tests and Claude's outside-sandbox/device validation. Do not mark the native scrolling, sheets, navigation, or lines 37/46 integration complete from these Mac results. No plan or design-system file was edited, and these findings require no new design decision.
