# Slice 54 review — library screens, part 1

Reviewed 2026-12-11. **Changes requested:** five reproduced behavioral differences and one instrumentation-coverage finding. The three required offline test commands pass; that does not cover the lifecycle failures below.

References below are relative to `ios/`:

- **FL**: `YabaiKit/Sources/FeatureLibrary/`
- **FS**: `YabaiKit/Sources/FeatureLibraryShelves/`
- **LT**: `YabaiKit/Tests/FeatureLibraryTests/`
- **ST**: `YabaiKit/Tests/FeatureLibraryShelvesTests/`
- **K**: `../feature/library/src/main/java/com/example/unifiedreader/feature/library/`
- **KS**: `../feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/`
- **KA**, **KSA**: the corresponding modules' `src/androidTest/java/…/library/` and `…/library/shelves/` directories.

## Findings, most severe first

### 1. P1 — A rail jump can leave the destination as unloaded placeholders

**Swift:** FL/LibraryGridPagingWindow.swift:148–176, 191–215; FL/LibraryScreen.swift:195–205. **Kotlin:** K/LibraryScreen.kt:211, 818–825, 868–875 (LazyPagingItems access and rail scrolling).

`access` discards every request received while `isLoading`. The outstanding request belongs to a tile's `.task`, so removing that tile can cancel the load. Cancellation neither advances `revision` nor retains the destination access. The newly visible tiles have already completed their tasks, whose only key is `revision`; clearing `isLoading` does not restart them.

**Input:** a 3,000-root Title-sorted library, initial roots 0–179 loaded; start a slow append from access 120; move the viewport to 2,000 and access its 15 visible placeholders while the append is pending; cancel the old tile's task.

**Expected:** the new viewport eventually requests its window, centered near 1,910, and displays root 2,000. **Actual:** `item(at: 2000) == nil`, `revision == 1`, `isLoading == false`, with no outstanding work. Another access/recreation is needed to recover. Paging's load work belongs to the paging generation, rather than a disappearing tile; see the primary [PageFetcherSnapshot implementation](https://raw.githubusercontent.com/androidx/androidx/androidx-main/paging/paging-common/src/commonMain/kotlin/androidx/paging/PageFetcherSnapshot.kt).

**Verification:** ran scratch test `railJumpDuringCancelledCellLoadMustStillReachRequestedWindow`; two assertions failed. This reproduces the owner/task sequence, not a native rail gesture. Retain the latest viewport demand or otherwise ensure cancellation of an old cell cannot strand the new viewport.

### 2. P1 — Invalidation observation does not recover when the screen's task restarts

**Swift:** FL/LibraryGridPagingWindow.swift:105–109, 130–155; FL/LibraryScreen.swift:92. **Kotlin:** K/LibraryScreen.kt:211 and its `collectAsLazyPagingItems` lifecycle; the refresh-key contract in the brief.

The window stores one `AsyncThrowingStream` and reuses it on subsequent `observe()` calls. Cancelling an iterator terminates that stream. When a retained owner is shown again, `observe()` sees existing pages/source, skips `refresh()`, iterates the terminated stream and returns. Later catalog invalidations do nothing.

**Input:** load a 3,000-root Title library; run its observer; cancel it as the screen leaves; start a new observer on the same window; set first-visible root to 1,000; invalidate the source.

**Expected:** a new source generation and refresh at `max(0, 1000 - 180 / 2) == 910`. **Actual:** factory calls remain 1, loaded start remains 0. The catalog can remain stale after returning from a reader.

A second route has the same missing-observer outcome: an initial source-factory failure makes `observe()` return with `sourceEvents == nil`. A later `access(0)` successfully creates and loads a source but does not restart observation. An invalidation at anchor 1,000 then leaves loaded start 0 and factory calls 2, instead of refreshing at 910 with a third call.

**Verification:** ran `observationMustResumeAfterReturningFromReader` and `retryAfterFactoryFailureMustKeepObservingInvalidation`; both failed their generation and refresh-offset assertions. Re-establish a live subscription after cancellation and successful recovery. The tests exercise retained-owner lifecycle directly; app navigation is not implemented in this slice.

### 3. P2 — Top-menu Select remains active when a non-paged library has no selectable books

**Swift:** FL/LibraryScreenState.swift:227–239; FL/LibraryScreen.swift:132–139. **Kotlin:** K/LibraryScreen.kt:537–550.

Kotlin's sanitizing effect includes `isDownloadSelectionMode` in its keys and immediately leaves selection when the non-paged selectable set is empty. Swift sanitizes on input/window updates, but `startSelection()` changes neither of the relevant task keys and does not sanitize itself.

**Input:** a non-paged local library containing one imported/local item, with no downloadable/selectable IDs; invoke the top menu's Select action.

**Expected:** selection closes and the tab bar remains visible. **Actual:** `selectionMode` and `hideTabBar` both remain true until another update or explicit Close, although no item can be selected.

**Verification:** ran `nonpagedSelectionWithNoSelectableBooksMustExit`; both assertions failed. Include the selection-mode transition in sanitation, preserving Kotlin's paged-path exception.

### 4. P2 — Reading-card titles truncate before trying a smaller fitting size

**Swift:** FL/LibraryReadingCardText.swift:19–27. **Kotlin:** K/LibraryReadingCardText.kt:64–83.

Each `ViewThatFits` candidate already has `lineLimit(2)`. A large candidate therefore fits vertically by truncating, and smaller candidates are not tried to retain the complete title. Kotlin's `TextAutoSize.StepBased` instead fits the text through 26, 24, 22 and 20 before ellipsizing.

**Input:** EPUB titled `Harry Potter and the Goblet of Fire`, 361-point-wide Compact reading card, ordinary progress and no cover image.

**Expected:** attempt the smaller sizes; the complete title fits this native title slot in two lines at 20 points. **Actual:** the rendered card shows `Harry Potter` / `and the Goblet…` at the larger size. A reference render using the same kit book style, 197-point title width and 20-point size fits the unrestricted complete text in 46 points, i.e. two 23-point lines.

**Verification:** ran and visually inspected `readingCardLongTitleRender`; the reference-height assertion passed. Images were written to `/tmp/slice54-long-title.png` and `/tmp/slice54-title-20.png`. Kotlin's sizing algorithm was read, not rendered on Android. Choose a size using untruncated text measurements rather than a candidate that has already discarded text.

### 5. P2 — Four named instrumentation ports no longer test their original screen/effect contract

**Swift:** LT/LibraryScreenInstrumentationTests.swift:10–27, 112–119, 123–159. **Kotlin:** KA/LibraryScreenTopContentTest.kt:32–84; KA/LibraryLoadingStateTest.kt:18–32; KA/LibraryCoverPrefetchSmokeTest.kt:26–108.

- **Top content:** Kotlin mounts a real top slot, asserts its presence and removal, then compares the grid position across a delay on that screen. Swift never supplies `slots.topContent`, renders only after the update to ready/empty, and compares two fresh renderers. An unrelated advancing clock does not exercise a delayed transition in a mounted view. The `leadingCount` assertions survive; the actual slot/transition assertion does not.
- **Loading:** Kotlin checks the skeleton inside `LibraryScreen`. Swift checks an owner boolean and tag constant, then renders `LoadingLibraryState` directly. Removing the screen's skeleton branch would not fail this test.
- **Both prefetch cases:** Kotlin changes catalog inputs or the cover-generation environment while the screen remains mounted, then waits for the next visible pass. Swift explicitly calls `prefetch.run` twice with changed keys. It retains the target/deduplication result but bypasses the trigger under test. Removing the view's generation task key would leave the generation test passing; the owner's `generation` argument is not used to schedule a pass.

Owner-based adaptation is allowed, but these tests need to exercise the state/effect boundary responsible for the original assertion, or retain an explicitly disabled device case alongside the narrower unit test.

**Verification:** source comparison; ran all four existing tests in the passing library suite. No mutation test or additional scratch test was used for this test-coverage finding.

### 6. P3 — Scroll-report deduplication leaks between browse contexts

**Swift:** FL/LibraryScreenState.swift:181–199, 298–300. **Kotlin:** K/LibraryScreen.kt:509–518.

`lastReportedPosition` survives a context change. Kotlin recreates the `snapshotFlow` collector and its `distinctUntilChanged` state for each `browseContextKey`/grid state.

**Input:** report `(index: 12, offset: 9)` for context `root`; update the same owner to context `series` with that saved position; complete restoration and report `(12, 9)` again.

**Expected:** two callbacks, one for each context. **Actual:** one callback; the new context's first report is suppressed. A host maintaining per-context scroll state does not receive the new context's position until it changes.

**Verification:** ran `scrollReportsRestartForNewContext`; expected count 2, actual 1. Reset the deduplication state with the context/grid identity.

## Instrumentation audit

Of the **16 requested cases: 9 faithfully adapted at the owner/render level, 4 weakened, 3 explicitly disabled, 0 missing by name**. “Faithful” here means the behavioral assertions survived the permitted owner adaptation; it does not mean native gestures were tested.

| Kotlin case | Result and adaptation |
|---|---|
| `readyEmptyTopContentContractDoesNotLeaveDelayedGridShift` | Weakened; finding 5. |
| `long_title_marquee_settles_after_its_pass` | Adapted: manual-clock owner offsets; moving pixels differ, subsequent settled snapshots remain equal. Does not drive the native view task. |
| `gridMoreActionsOpensTheBookPage` | Adapted: long-press menu's first Book page entry invokes the same callback; title/progress assertions retained. |
| `gridModeShowsSeriesIssueCountUnderTheTitle` | Adapted: card's displayed title and `12 issues` metadata. |
| `alphabetNavigationHiddenDuringSearch` | Adapted: owner's visibility predicate. |
| `alphabetNavigationShownWhenSearchIsBlank` | Adapted: visibility plus B/C section letters. |
| `grid_library_loading_state_uses_grid_skeleton` | Weakened; finding 5. |
| `changed_prefetch_key_is_fetched_again_on_the_next_visible_pass` | Weakened; target assertions survive but automatic pass does not, finding 5. |
| `cover_generation_change_fetches_visible_covers_again_without_an_item_change` | Weakened; generation-trigger assertion bypassed, finding 5. |
| `loading_top_slot_keeps_placeholder_stable` | Adapted: placeholder presentation and rendered footprint remain stable. |
| `reading_card_shows_issue_title_and_page` | Disabled: stale exact Android text assertions; replacement described below. |
| `loading_state_with_content_shows_placeholder_instead_of_ready_shelves` | Adapted: loading wins over stale content in the top-slot owner. |
| `empty_ready_top_slot_does_not_move_grid_content_after_delay` | Adapted: absent presentation immediately, rendered slot/grid composition stays equal. |
| `loading_transition_does_not_show_stale_shelves_for_new_browse_context` | Disabled: stale initial exact-text assertions; active replacement covers the transition. |
| `readingCardDetailsOpensTheBookPage` | Disabled: stale uppercase overline assertion; active replacement checks the details callback. |
| `shelfTabsSwitchTheStrip` | Adapted: selecting Finished replaces the in-progress strip with finished items and excludes the old items. |

The three disabled reasons are supported by the current Kotlin, rather than a device limitation. `LibraryReadingCard.kt`/`LibraryReadingCardModel.kt` produce primary `Akira` and combined `Chapter 7 · Page 3 of 10`; `LibraryReadingCardText.kt` renders the sentence-case headline verbatim. The original tests expect separate exact Chapter/Page nodes or `CONTINUE READING`. Active `added_current_kotlin_reading_card_text_and_details` and `added_current_kotlin_loading_transition` preserve the current text, 30% label, details callback, no duplicated card tab and loading/context transition assertions. These are sound source-discrepancy explanations, but are not three unchanged passing instrumentation cases.

The three See all cases were correctly left out: `shelfItemsBrowserMoreActionsOpensTheBookPage`, `seeAllOpensBrowserAndBackReturnsToShelves`, and `shelfItemsBrowserExternalSearchFiltersWithoutEmbeddedSearch`.

The slice adds 17 other cases (13 library, four shelves), covering paging/config, menus, selection, refresh, rail/grid geometry, cover generation, image state, scroll/restore, badges and render smoke checks. Earlier unit tests were not edited. This review did not re-audit the previous slices' entire Kotlin unit-test inventory; the assigned new Android inventory is the 16 cases above.

## Scope checked and remaining seams

Read `AGENTS.md`, the architecture/plan decisions, previous slice reports, the coder's report, relevant design-system/parity documents, `git status` and `git diff HEAD`, and the new untracked implementation/tests. The comparison covered:

| Kotlin files | Review coverage |
|---|---|
| `LibraryScreen.kt` | Remember/saveable state; filter/tag state and effect keys; leading rows; empty/loading choices; selection; scroll/report/restore; date-added/top requests; badge overlay; both alphabet paths; visible-prefetch scheduling. Native scrolling remains unverified. |
| `LibraryWindowBadges.kt`, `LibraryVisibleCoverPrefetcher.kt` | Early and resolved badge passes, base/window merge precedence, paged resolver, viewport targets, delay/cancellation and generation keys. |
| `LibraryCover.kt`, `VisibleResolvedLibraryCover.kt`, `LibraryCoverImageRequests.kt`, `LibraryCoverPalette.kt`, `LibraryCoverPlaceholder.kt` | Loader/environment boundary, request size/decode values, retained image/placeholder state, printed-aspect handling, palette/drawing/measurement. No real loader or cross-platform pixel-parity claim. |
| `LibraryCoverActionCard.kt`, `LibraryGridCoverCard.kt`, `LibraryGridPlaceholderCard.kt`, `LibraryLoadingPlaceholders.kt`, `LibrarySeriesStack.kt`, `LibraryProgress.kt`, `LibraryRatingBadge.kt`, `LibraryReadStatusBadge.kt` | Tile metadata, marquee, selection rendering, placeholders, cover layers and indicators; kit/tokens and render checks. |
| `LibraryNavigationControls.kt`, `LibraryEmptyState.kt`, `LibraryHeader.kt` | Rail/back-to-top rules, empty-reason priority/text/actions and header/heading. |
| `LibraryReadingCard.kt`, `LibraryReadingCardText.kt` | Compact layout, details/continue actions, reading-order override, title fitting and progress text. Finding 4 applies. |
| `LibraryTopBarControls.kt`, `menu/LibraryItemMenuButton.kt`, `LibraryItemPageButton.kt`, `LibraryDeleteImportedItemDialog.kt` | Menu order/conditions/strings, selection controls, top slots, refresh wait and dialog callback. |
| KS/`LibraryShelvesZone.kt`, `LibraryShelvesTopSlot.kt`, `LibraryShelvesSections.kt`, `LibraryShelvesCards.kt`, `LibraryShelvesPlaceholders.kt`, `LibraryShelvesPreviewCoverPrefetcher.kt` | Loading precedence, ready-empty slot, context/tab transition, selected strip, reading-card actions, Small covers, placeholder spacing, prefetch keys/cancellation. `ShelfListRow` correctly excluded. |

The six paging config fields match `DataRepository/RemoteCatalogPaging.swift`: rail sorts use page 60, prefetch 60, placeholders, initial 180, max 360 and jump 180; other sorts disable placeholders and have no max/jump. Existing added tests pass for sequential access, placeholder indexing, page dropping, jump refresh, invalidation refresh key and a failed page load retried on another access. Findings 1–2 cover lifecycle sequences absent from those tests. I did not establish complete Paging 3 equivalence for every interleaving/drop boundary. The repository pins Paging 3.3.6 and Room 2.6.1; the linked upstream implementation is a reference, not execution of those pinned versions.

The inspected phone mappings are present: no under-tile dots; native context menu in kit; item-kind conditions and phone action order; bottom selection controls and `hideTabBar`; source/top-bar slots, connection pill and refresh indicator; server-only pull refresh; Title/Author/Series rail; three-column Small grid at 393 points; 96-point shelf strip with limit 12; 20-point placeholder inset, 14-point cover/text gap and 16-point grid gap. The Android-only selection-tip text is retained but not shown. No additional finding was established for these mappings.

- **Line 55:** `LibraryScreenSlots.headingActions`, `appliedFilters`, `searchTagStrip`, `filterSheet`, `dockedPanel`; owner `saved`, `openFilters`, `dismissFilters`, `filterPanelRequest`, `updateSuggestions`/`tagSuggestions`. Empty slots retain the heading/count. Compact does not draw the docked panel.
- **Line 56:** `LibraryItemActionContext.onOpenItemPage`, `LibraryShelvesZoneState.onBrowseShelf`/`seeAll`, and `onItemSelected` for book/series navigation. No book/series page, shelf browser or `ShelfListRow` stand-in.
- **Line 46:** screen/owners, `topContent`, `LibraryPhoneTopBar` leading builder and connection status, downloads/import/retry callbacks, `LibrarySelectionTopBar`, `LibrarySelectionBottomBar`, `hideTabBar`, saved values and refresh-state input. No route/tab/scaffold.
- **Line 45:** feature-owned paging protocol/config, `badgeResolver`, `alphabetProvider`, loader/environment contracts; no repository adapter or dependency in FeatureLibrary. Add to list remains a callback for line 59.

Only visibility changed in the two existing cover logic files; Package.swift adds kit/test dependencies without a package dependency or resources. New kit wrappers are in `AppCoverControls.swift`; text measurement is in `AppTextMeasurement.swift`. Rule tests pass, including `AppLayoutRuleTest`, `FeatureMaterialImportRuleTest` and `DesignSystemRuleTest`; no new SF Symbols, feature `.sheet`/`.alert`, or detached work was found. Async owners check cancellation before publishing/fallback; the cell-load cancellation ownership problem is finding 1.

## What was not checked / open questions

- No iOS simulator/device build, Android instrumentation execution, real server/Room session, real cover loader, app host, or end-to-end gesture test. Owner sequencing and Mac renders cannot prove native rail placement, lazy-grid retention/rotation/back restoration, context-menu presentation, tab replacement, refresh gestures, safe areas, VoiceOver or Dynamic Type.
- No full-package rerun or separate FeatureLibraryCovers rerun in this review. The requested three filters were run. The coder's reported full-suite sandbox preference failure is not independently revalidated here.
- CoreText emits native serif-name fallback diagnostics during Mac renders. Font measurement parity across iOS/macOS was not established. The title finding uses a native render/reference, not the questionable CoreText line-count helper.
- The coder already reports the rating-color gap: the kit lacks the Android secondary/onSecondary pair and the badge uses secondaryContainer/onSecondaryContainer. This remains a design-system mapping question; I did not invent or approve a replacement token.
- UIKit font APIs (`UIFont.systemFont`, `UIFontDescriptor.withDesign`, `UIFont(descriptor:size:)`) are guarded by `#if os(iOS)` in the kit measurement helper; that branch was not compiled here. Shared SwiftUI scrolling/context-menu/refresh APIs were compiled on macOS only.
- Expanded-only drawing, `LibraryScreenContentTypes`, `isLibraryCompactWindow`, line 55 controls and line 56 pages/browser were intentionally excluded as the brief requires. No changes to those plans or design documents were made.

## Commands and evidence

All package commands used `scripts/kit-test.sh` with `--disable-automatic-resolution`; no dependency fetch was allowed. Final required results (exit 0):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryBrowsePreferencesStoreTest passed after 1.029 seconds.
✔ Test run with 288 tests in 52 suites passed after 1.029 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Suite LibraryShelvesScreensAddedTests passed after 2.512 seconds.
✔ Test run with 53 tests in 11 suites passed after 2.513 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 5.908 seconds.
✔ Test run with 126 tests in 20 suites passed after 5.909 seconds.
```

Shelves has 53 registered cases: 50 ran and three were explicitly skipped. Library's final run was after scratch-test deletion. Logs: `/tmp/slice54-library-final.log`, `/tmp/slice54-shelves.log`, `/tmp/slice54-ui.log`. No compiler warning in changed targets was observed; the initial run reported the dependency's existing deprecated watchOS `.v4` manifest declaration.

Six temporary scratch cases were run in `LT/Slice54ReviewScratchTests.swift`. Five failed as expected, proving findings 1–3 and 6 (two cases cover finding 2); the reading-card render/reference case passed and provided visual evidence for finding 4. Final scratch run (exit 1):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice54ReviewScratchTests
✘ Suite Slice54ReviewScratchTests failed after 0.255 seconds with 9 issues.
✘ Test run with 6 tests in 1 suite failed after 0.255 seconds with 9 issues.
Note: Some test targets reported failures:
  - FeatureLibraryTests (Swift Testing)
```

The scratch source was deleted. Its final log is `/tmp/slice54-scratch-final.log`; render artifacts are in `/tmp`. No production source or existing test was edited. Other commands were scoped reads/searches, `git status`, `git diff HEAD`, image inspection and final diff checks.

## Files changed and plan handoff

The only retained review change is **`reviews/library-screens-1.md`**. Existing coder changes remain untouched; temporary scratch tests were removed. No commit, branch, signing, Android, plan or design-system edit was made.

`../IOS_PORT_PLAN.md` should say: **slice 54 reviewed; changes requested for paging demand/cancellation and observer recovery, selection entry sanitation, reading-card title fitting, context-scoped scroll reporting and four weakened instrumentation ports. Required Mac filters pass, with three explicitly skipped stale Android assertions and active current-source replacements. Native iPhone validation and the rating-color mapping remain open.** Keep lines 45, 46, 55, 56 and 59 as the existing seams; do not mark slice 54 complete yet.
