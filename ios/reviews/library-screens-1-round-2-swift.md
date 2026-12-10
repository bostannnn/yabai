# Slice 54 — fix round 2

2026-12-11. Fixed the six findings in `library-screens-1.md`. Changes remain uncommitted. No Android, dependency, signing, design-system, plan, app-shell or FeatureLibraryShelves source changes.

Paths below are relative to `ios/`. `FL` = `YabaiKit/Sources/FeatureLibrary`, `LT` = `YabaiKit/Tests/FeatureLibraryTests`.

## Findings and regression evidence

### 1. Paging demand and cancellation

- **Regressions:** `LT/LibraryScreenFixTests.swift:56`, `fix_paging_demand_survives_tile_cancellation`; line 104, `fix_observer_end_cancels_window_load`.
- **Saw fail before fixing:** the slow append was cancelled by the old tile; root 2,000 remained absent and no jump request followed. Cancelling the observer left the append running. Both tests failed in `/tmp/slice54-round2-red-state.log` (the initial six-test run failed with 14 issues).
- **Fix:** `FL/LibraryGridPagingWindow.swift:100,206,230` owns the current load task, serializes loads, retains the latest demand while work runs, and drains that demand after completion. Superseding a generation cancels and joins its previous task. `FL/LibraryScreen.swift:196` sends synchronous `demand` hints on tile appearance and revision changes; tiles no longer run loads in `.task`. `FL/LibraryGridPagingObservation.swift:15` links cancellation to the observer; `FL/LibraryGridPagingWindow.swift:195` cancels and joins work before observation returns. Calls to the screen hint entry after observation ends start no work.
- **Additional check:** `fix_latest_demand_uses_jump_rule_and_stops_with_observer` submits all 15 destination hints while the append is pending. The exact request sequence is `[nil, 180, 1924]`: initial load, append, then refresh around the latest demanded index, 2,014. Root 2,000 is inside that window.
- **Green:** all three tests pass in the final library command below.

### 2. Invalidation subscriptions and observer recovery

- **Regressions:** `LT/LibraryScreenFixTests.swift:120`, `fix_invalidations_resubscribe_after_observer_restart`; line 170, `fix_invalidations_follow_source_created_by_retry`.
- **Saw fail before fixing:** after cancellation/re-entry, factory count stayed 1 instead of 2; after the failed initial factory and successful access retry, it stayed 2 instead of 3. Neither invalidation refreshed at 910. Both failures are in `/tmp/slice54-round2-red-state.log`.
- **Fix:** `FL/LibraryGridPagingWindow.swift:154` consumes each source stream once and subscribes afresh on re-entry. Observation stays alive when the initial factory fails; a successful source creation through `access` wakes it. Source creation still registers invalidations before loading. Invalidation refresh continues to use `max(0, anchor - initialLoadSize / 2)`.
- **Restart handoff:** added `fix_observer_restart_waits_for_cancelled_load_cleanup` at line 141. It holds a cancelled append in cleanup and starts the replacement observer before the old observer returns. This exposed a second restart race: the replacement returned early. Saw it fail in `/tmp/slice54-round2-red-restart-handoff.log` (one test, one issue), then pass after adding the cancellation-safe completion subscription in `FL/LibraryGridPagingObservation.swift:25`. A replacement observer now waits for the old owner to finish before subscribing. Completion and cancellation callbacks run outside the mutex; cancelled waiters unregister themselves.
- **Green:** the focused eight-test owner suite passed, including all three recovery cases; all pass in the final library command.

### 3. Select with no selectable items

- **Regression:** `LT/LibraryScreenFixTests.swift:190`, `fix_select_without_selectable_items_exits_only_nonpaged_mode`.
- **Saw fail before fixing:** a local imported item with no selectable ID left `selectionMode` and `hideTabBar` true; the closing callback was missing. Recorded in `/tmp/slice54-round2-red-state.log`.
- **Fix:** `FL/LibraryScreenState.swift:242` runs the existing sanitation when selection starts, matching Kotlin's effect key on selection mode. The test also asserts that an empty paged window keeps selection mode.
- **Green:** passes in the focused owner suite and final library command.

### 4. Reading-card title fitting

- **Regression:** `LT/LibraryReadingTitleFixTests.swift:7`, `fix_reading_title_measures_full_text_before_truncating`.
- **Saw fail before fixing:** the original, already-truncated `ViewThatFits` candidates differed from the complete native-text reference. Initial red evidence: `/tmp/slice54-round2-red-title.log`. After checking the actual native sizes, restored the original `ViewThatFits` implementation temporarily and saw the corrected regression fail again in `/tmp/slice54-round2-mutations.log`; restored the fix afterward.
- **Fix:** `FL/LibraryReadingCardText.swift:19,48` supplies the exact Kotlin steps: Compact 26/24/22/20, two lines; tall 28/26/24/22, four lines. `YabaiKit/Sources/YabaiUI/AppAutoSizedText.swift:14,30` measures unrestricted native text at the proposed width and selects the largest fitting step, allowing the native layout's upward height rounding. Only the smallest fallback has a line limit and ellipsis. Measurement-only candidates are placed outside the clipped bounds and exposed as one accessibility label.
- **Measured result:** at width 197, the review's title has native heights 90, 56, 51 and 46 at the four Compact sizes. **24 points is the largest fitting size on this Mac.** The review's 20-point example also fits, but does not imply that 24 must be rejected. The regression checks the complete 24-point render and rejects the three-line 26-point layout.
- **Additional check:** `fix_reading_title_preserves_tall_steps_and_smallest_ellipsis` verifies short titles at the largest Compact/tall sizes and long titles at the smallest sizes with two/four lines. This test also failed against the temporary original implementation.
- **Green:** both title regressions pass in the final library command.

### 5. Four weakened instrumentation ports

- **Regression:** `LT/LibraryInstrumentationBoundaryFixTests.swift:5`, `fix_instrumentation_ports_exercise_screen_boundaries`. This finding concerns test coverage, not an established production failure. The regression audits the named tests' boundary: supplying the top slot, mounting the screen, avoiding the old standalone loading subject/direct prefetch calls, and retaining the loading branch's wiring into the screen.
- **Saw fail before fixing:** four boundary assertions failed against the original instrumentation tests in `/tmp/slice54-round2-red-instrumentation.log`. No production behavior failure is claimed for that red run.
- **Fixes in `LT/LibraryScreenInstrumentationTests.swift`:**
  - Line 11, `readyEmptyTopContentContractDoesNotLeaveDelayedGridShift`: supplies `slots.topContent`, keeps one `NSHostingView` graph mounted, observes actual slot appearance/removal, commits the ready/empty transition after a clock frame, and compares the heading/grid boundary and the same host's pixels after one second. The leading-count assertions remain.
  - Line 144, `grid_library_loading_state_uses_grid_skeleton`: renders `LibraryScreen.emptyGridContent` with the screen's state, compares it with the skeleton in a single render transaction (one pulse-clock sample), then updates the same owner to ready and verifies the branch changes. `FL/LibraryScreen.swift:178,226` uses this exact branch in the grid. The loading boolean and tag assertions remain.
  - Lines 171 and 191, both `LibraryCoverPrefetchSmokeTest` cases: mount the actual screen, change catalog input or its cover-generation environment, and await the next callbacks. Neither test calls `prefetch.run` or reports a fake viewport. Native geometry and the screen's task key trigger the pass; the generation is part of that key at `FL/LibraryScreen.swift:117`. Original target/order assertions remain.
- **Behavioral mutation checks:** temporarily removed top-slot drawing, replaced the loading branch, and fixed the prefetch generation key at zero. The top-slot, loading and generation cases each failed; the generation case emitted one callback instead of two. `/tmp/slice54-round2-mutations.log` records these failures. All mutations were restored before final validation.
- **Device companions:** added disabled `readyEmptyTopContentContractDoesNotLeaveDelayedGridShift_device` and `grid_library_loading_state_uses_grid_skeleton_device`, with explicit reasons. The active tests retain the mounted Mac slot/geometry and screen-owned loading assertions; they do not claim iPhone lazy-grid bounds or accessibility automation. macOS hides the skeleton children from accessibility. The two prefetch cases execute the real mounted effect boundary on the Mac.
- **Green:** the boundary regression and all four active instrumentation cases pass in the final library command.

### 6. Scroll reporting across contexts

- **Regression:** `LT/LibraryScreenFixTests.swift:206`, `fix_scroll_reports_restart_for_context_and_grid_identity`.
- **Saw fail before fixing:** reporting `(12, 9)`, changing context, restoring and reporting again produced one position callback instead of three across the initial context, replacement context and replacement grid. The scrolled-state callback was likewise suppressed. Recorded in `/tmp/slice54-round2-red-state.log`.
- **Fix:** `FL/LibraryScreenState.swift:188` resets position/scrolled deduplication, visible indices, direction, scrolling state and the previous position when either context or grid identity changes. Repeated reports within one context remain deduplicated.
- **Green:** passes in the focused owner suite and final library command.

## Files created or changed in this round

Changed:

- `FL/LibraryGridPagingWindow.swift`
- `FL/LibraryScreen.swift`
- `FL/LibraryScreenState.swift`
- `FL/LibraryReadingCardText.swift`
- `LT/LibraryScreenInstrumentationTests.swift`
- `LT/LibraryScreensTestSupport.swift`

Created:

- `FL/LibraryGridPagingObservation.swift`
- `YabaiKit/Sources/YabaiUI/AppAutoSizedText.swift`
- `LT/LibraryScreenFixTests.swift`
- `LT/LibraryReadingTitleFixTests.swift`
- `LT/LibraryInstrumentationBoundaryFixTests.swift`
- This report.

The cancellation/completion mechanism is separated from the window; paging decisions remain in FeatureLibrary. The reusable native text-layout primitive belongs in YabaiUI; the Kotlin size/line choices remain in FeatureLibrary. The pre-existing Package.swift and cover-visibility changes were not edited in this round.

## Kotlin coverage and test inventory

The behavioral references were `LibraryScreen.kt` (paging access, selection effect, scroll collectors, top content/loading and prefetch wiring), `LibraryVisibleCoverPrefetcher.kt` (effect keys and visible passes), and `LibraryReadingCardText.kt` (full-text autosizing and line limits). Instrumentation references were `LibraryScreenTopContentTest.kt`, `LibraryLoadingStateTest.kt` and both cases of `LibraryCoverPrefetchSmokeTest.kt`. No new Kotlin file was ported; unrelated screen declarations, See all/browser work and the existing app/repository seams remain outside this fix round.

The source inventory has 224 library unit tests and 16 library Android instrumentation tests; shelves has 30 unit tests and 10 instrumentation tests. Slice 54's assigned subset remains **16 instrumentation cases: 13 active adaptations and three disabled stale assertions**. All existing tests are retained. The three disabled shelves cases were not edited. This round adds **11 `fix_…` regressions** and **two explicitly disabled device companions**, with no new Kotlin skips. No new Kotlin fixtures or Android execution was introduced.

No intentional Kotlin behavior deviation was added. Native font metrics choose the fitting step on each platform; no Android/iOS pixel equality is claimed. New production APIs are shared SwiftUI `Layout`/text/accessibility APIs, with no new iOS-only API. The mounted test support uses AppKit only under `#if os(macOS)`. No simulator/device build was run. Existing native-iPhone validation and rating-color questions remain with the reviewing session.

## Validation

All package commands used `scripts/kit-test.sh --disable-automatic-resolution`; no dependency fetch. Red runs and mutation failures above were expected. The final commands and output follow.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 3.828 seconds.
✔ Test run with 301 tests in 55 suites passed after 3.828 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Suite LibraryShelvesScreensAddedTests passed after 0.343 seconds.
✔ Test run with 53 tests in 11 suites passed after 0.344 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 2.582 seconds.
✔ Test run with 126 tests in 20 suites passed after 2.583 seconds.
```

All three exited **0**. Library registers 301 cases (299 active, two disabled device companions); shelves registers 53 (50 active, the same three stale assertions disabled). No compiler warnings in the changed targets. The library invocation printed the dependency's existing ZIPFoundation watchOS `.v4` manifest deprecation; Mac cover renders also emit the previously observed CoreText serif-name diagnostics. Neither was introduced or altered by this round.

Final logs:

- `/tmp/slice54-round2-FeatureLibraryTests-final.log`
- `/tmp/slice54-round2-FeatureLibraryShelvesTests-final.log`
- `/tmp/slice54-round2-YabaiUITests-final.log`

Focused verification used the same script/offline flag with filters `LibraryScreenFixTests`, `LibraryGridPagingWindowAddedTests`, `LibraryReadingTitleFixTests`, `LibraryInstrumentationBoundaryFixTests`, and the four instrumentation cases' suites. The initial six owner regressions failed before their fixes; the eight-case final owner run ended:

```text
✔ Test fix_observer_restart_waits_for_cancelled_load_cleanup() passed after 0.053 seconds.
✔ Suite LibraryScreenFixTests passed after 0.053 seconds.
✔ Test run with 8 tests in 1 suite passed after 0.053 seconds.
```

The corrected title regression was rechecked against the original implementation, not merely against an incorrect 20-point expectation. The instrumentation boundary audit failed before rewriting the ports; subsequent production mutations proved that the strengthened tests detect removal of the slot/loading branch and generation trigger. Temporary mutations were restored. `git diff --check` produced no output. Other commands were scoped file reads/searches, Kotlin test-annotation inventory, `git status`, `git diff HEAD`, and render inspection.

## Plan handoff

`../IOS_PORT_PLAN.md` should say: **slice 54 fix round 2 completed; all six review findings addressed, including cancellation during a rail jump, fresh invalidation observation after recovery/re-entry and overlapping observer cleanup, selection entry sanitation, measured title fitting, four strengthened instrumentation ports, and context/grid-scoped scroll reporting. The required offline Mac filters pass: library 301, shelves 53, YabaiUI 126. Three original stale-assertion cases remain disabled; two explicit device companions document the remaining iPhone grid-bounds/accessibility checks. Ready for re-review and native iPhone validation.** Preserve the existing lines 45/46/55/56/59 seams and rating-color question. No plan or design-system file was edited.
