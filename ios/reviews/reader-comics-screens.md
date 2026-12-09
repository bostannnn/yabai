# Slice 50 review — comics reader screens

Reviewed the working tree against HEAD on 2026-12-09. **Changes requested: five P2 findings and one P3 finding.** No P1 finding established. Production sources and existing tests were not changed.

Paths below use these prefixes, relative to `ios/`:

- **K**: `../feature/reader-comics/src/main/java/com/example/unifiedreader/feature/reader/comics/`
- **KC**: `../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/`
- **KT**: `../feature/reader-comics/src/androidTest/java/com/example/unifiedreader/feature/reader/comics/`
- **S**: `YabaiKit/Sources/FeatureReaderComics/`
- **T**: `YabaiKit/Tests/FeatureReaderComicsTests/`

All reported runtime reproductions ran against Swift on the Mac. Kotlin expectations come from the cited source; Android instrumentation was not executed. Temporary tests asserted the observed differences, so their passing result does **not** mean parity passed.

## Findings

### 1. P2 — An unsuccessful opening starts and records a reading session

**Kotlin:** `K/ComicsReaderEntry.kt:68–80,126–130,352–378`. An empty page list returns after reporting the opening/failure status, before constructing the tracker or installing the reader lifecycle.

**Swift:** `S/ComicsReaderEntry+Views.swift:25–32`; `S/ComicsReaderScreenState.swift:58,187–198`. The lifecycle wraps even the empty-page branch, and its start/leave callbacks unconditionally start and flush the tracker.

**Input:** Open an item with a journal recorder and a page source returning no pages; leave while it still has no pages. The reproduction called appear, waited 20 ms, and closed, with `reader == nil` throughout.

**Kotlin result:** No reading session is started or submitted by the comics screen.

**Swift result:** One `recordReadingSession` call, with `pageCount = 0`, no page, and zero progress. Thus time spent on a failed opening can enter the reading journal. A delayed successful opening also starts its timer earlier than Kotlin.

**Verification:** Ran `noPagesStillRecordsReadingSession`; observed `records=1 pageCount=Optional(0)`. Gate the reader lifecycle/tracker at the same nonempty-page boundary as Kotlin.

### 2. P2 — Settling a curl cancels a second swipe that is still held

**Kotlin:** `K/ComicPageCurlPagerBox.kt:181–199`; `KC/curl/PageCurlDragGesture.kt:53–60,104–125`. Page navigation updates callbacks, not the lifetime of the queued gesture. Current page is deliberately absent from the gesture keys.

**Swift:** `S/ComicsPagedReaderSurface.swift:50–70,84–89`; `S/ComicsReaderGestures+Views.swift:100–102`. Settling onto another spread calls `bindTouch()`, which calls `touch.cancel()`. That calls the shared curl recognizer's `cancel()`, cancelling its current unreleased request.

**Input:** Three single pages, Curl. Swipe page 0 forward while the adjacent image is loading and release. Start a second forward swipe and hold it at x=105 in a 300-point viewport. Allow the image to load and the first turn to settle; then release the second swipe.

**Kotlin result:** The first turn settles on page index 1; the held second request survives and, after release, turns to index 2.

**Swift result:** The first settle replaces the touch controller and cancels the second request. Final page index is 1, with no pending turn.

**Verification:** Ran `boundSurfaceCancelsSecondHeldCurl` and `unchangedCurlOwnerKeepsSecondHeldSwipe`: bound surface ended at 1; the unchanged-owner control ended at 2. This sandbox exposes no Metal device, so the bound test attached a `ComicPageCurlController` with `shaderSupported: true` to the real surface touch controller and pager, preserving the production `onSettled → bindTouch → cancel` path. It did not render Metal. Preserve the outer curl gesture lifetime when replacing a spread's zoom/tap bindings.

### 3. P2 — Metadata-only updates cancel an in-progress curl

**Kotlin:** `K/ComicPageCurlPagerBox.kt:149–175,199`. Metadata updates restart prewarming, but the drag keys contain `spreads.map { it.id }`, not all spread metadata.

**Swift:** `S/ComicPageCurlPagerBox+Views.swift:40–47`; `S/ComicsPagedReaderSurface.swift:127–139`. The view configuration observes whole spreads, and the curl controller disposes its drag jobs whenever whole spreads differ.

**Input:** In Single/Curl mode, hold a forward drag from x=270 to x=105. Background planning supplies ordinary 32×48 metadata for page 0. Spread IDs, size, direction, fit, and turn availability remain unchanged.

**Kotlin result:** The held turn continues; releasing past the commit threshold turns to index 1.

**Swift result:** `configure` cancels the turn; the interaction disappears and page index remains 0. This can happen when planning finishes during a user's swipe.

**Verification:** Ran `metadataUpdateCancelsHeldCurlDespiteStableIDs`, explicitly asserting identical old/new spread IDs. Observed `page=0 interaction=false`. Match the Kotlin gesture keys; updating metadata/prewarming does not itself require disposing the drag controller.

### 4. P2 — Scroll-end navigation uses cumulative overscroll instead of the current unconsumed delta

**Kotlin:** `K/ContinuousComicEndNavigation.kt:13–22,32–45`. The threshold applies to `onPostScroll`'s current `available.y`, with user-input source and forward scrolling unavailable.

**Swift:** `S/ComicsContinuousReaderSurface+Views.swift:38–43`. The bridge passes `contentOffset − maximumOffset` as `availableY`. This is the accumulated displacement beyond the end, not the delta for that scroll event.

**Input:** At a 600-point maximum offset (content height 1000, viewport 400), continue a user drag with three 10-point unconsumed movements. Geometry updates are 610, 620, 630.

**Kotlin result:** Each event has `available.y = -10`; none exceeds 24, so no past-end callback.

**Swift result:** The third geometry update passes -30 and invokes the callback once. This can open completion during a slow pull that does not trigger Kotlin's end gesture.

**Verification:** Ran `continuousSmallDeltasAccumulateIntoCompletion`: Swift callback count 1 versus Kotlin predicate count 0. This establishes the bridge's input mismatch, not the exact rubber-band motion of a physical iPhone. Pass the corresponding user-produced unconsumed delta rather than cumulative geometry displacement.

### 5. P2 — Three metadata instrumentation ports weaken the initial visible-spread assertion

**Kotlin:** `KT/ComicsReaderRestoreSmokeTest.kt:142–167,171–197,201–227`. Each case restores progress to page index 2 in Double mode and asserts the composed `spread-1` gesture surface exists before checking retries.

**Swift:** `T/ComicsReaderRestoreSmokeTest.swift:69–93`. The shared helper only builds every spread and checks `before.contains { $0.id == "spread-1" }`; it never creates or selects a reader/pager for this assertion.

**Input:** Four pages, Double, initially empty metadata; incorrectly select the cover instead of the restored spread.

**Kotlin result:** The requested initial `spread-1` surface is absent, so the assertion detects this wrong initial selection.

**Swift result:** The list still contains `spread-1`, so the adapted assertion passes even with `spread-cover` selected. Retry-count and degradation assertions survive, but the initial-position assertion does not.

**Verification:** Ran `metadataTestDoesNotRequireSelectedSpread`: the exact membership assertion passed while the selected spread was `spread-cover`. Restore the assertion over the observable bound reader/pager's visible spread; no native pixel test is needed for it.

### 6. P3 — Auto preview thumbnails inherit the main reader's spread plan

**Kotlin:** `K/ComicPagePreviewStrip.kt:103–127`. The strip computes `shouldUseDoublePageSpreads` using its own constraints and then builds its own spreads. With Auto, a wide, short strip pairs ordinary pages even in portrait.

**Swift:** `S/ComicsReaderEntry+Views.swift:52–55,70`; `S/ComicsReaderChrome+Views.swift:34–36`; `S/ComicPagePreviewStrip+Views.swift:45–56`. The strip receives the main page surface's spreads unchanged.

**Input:** Six ordinary pages, Auto, portrait 393×852; a 353×92 strip (70-point thumbnails plus labels/gap), no wide-page metadata.

**Kotlin result:** Zero-based strip groups `[[0], [1,2], [3,4], [5]]`, with paired labels and a paired click target.

**Swift result:** `[[0], [1], [2], [3], [4], [5]]`. The main surface correctly stays single in portrait; the discrepancy is the strip's pairing, labels, ring grouping and selection target.

**Verification:** Ran `autoStripUsesDifferentSpreads` using the existing spread-policy and builder functions with each implementation's dimensions. No visual-layout judgment. Build the strip plan from its own dimensions, retaining Single in scroll mode.

## Instrumentation test audit

The five Kotlin files contain **30 tests**. All 30 names are present in Swift: **0 unchanged instrumentation tests, 28 Mac adaptations, 2 explicitly disabled, 0 missing**. Of the 28 adaptations, **25 preserve the asserted behavior and 3 weaken an assertion** (finding 5). “Adapted” below means Compose UI interaction/semantics were replaced by observable state, pointer samples, callbacks and injected time; it does not establish native view integration.

| Kotlin file / test name | Classification and assertion audit |
|---|---|
| `ComicPagesStateTest.observed_pages_rebuild_when_item_metadata_changes` | Adapted; preserves page counts 3 → 5 by updating the observed item and restarting observation explicitly. |
| `ComicPagesStateTest.observed_pages_rebuild_when_source_pages_change_for_same_item` | Adapted; preserves 5 → 2 and exactly one `getPages` call. Compose recomposition nonce has no Mac equivalent. |
| `ComicsReaderPageCountRetentionTest.curlWaitsForAdjacentImageAndAcceptsSwipesFromTheMargin` | Adapted; preserves wait at page 0, release of the image gate, and turns to 1 then 2, using the curl controller and margin coordinates. Bypasses the bound screen touch controller. |
| `ComicsReaderPageCountRetentionTest.reader_preserves_current_page_when_observed_page_count_changes` | Adapted; preserves pages 0 → 1 → 2 and retention at 2 after count 6 → 4, including not resetting to 0. Observation/install/count synchronization is driven explicitly. |
| `PageCurlGestureTest.dragMovesCurlAndRevealsNextPageBeforeFingerRelease` | Disabled; original includes live native Metal pixels during a held touch. Sound reason. Separate `addedHeldCurlState` preserves the non-pixel assertions, not the pixel assertion. |
| `PageCurlGestureTest.longPressWithoutSelectionDoesNotDisableNextSwipe` | Adapted; 800 ms hold then swipe, one start and one committed turn retained. |
| `PageCurlGestureTest.selectionHandlesKeepTheirGestureAndCurlsResumeWhenSelectionEnds` | Adapted; selecting flag prevents a start, clearing it permits one committed turn. Native selection-handle hit testing is not covered. |
| `PageCurlGestureTest.twoQuickSwipesWhileFirstPageLoadsBothTurnExactlyOnce` | Adapted; retained one start/no commits before readiness and two starts/two commits afterwards. Both swipes are released, so it does not cover finding 2. |
| `PageCurlGestureTest.reversingHeldDragReturnsToOriginalPage` | Adapted; held drag/reversal preserves `[false]` commit result. |
| `PageCurlGestureTest.changingModeDuringAHeldTurnCancelsWithoutChangingPage` | Adapted; explicit disable/cancel/dispose preserves `[false]`; automatic SwiftUI effect wiring is not exercised. |
| `PageCurlGestureTest.systemCancelDoesNotCommitAHeldTurn` | Adapted; direct machine cancellation preserves `[false]`; native cancellation delivery is not exercised. |
| `ComicsReaderGestureModifierTest.singleFingerSwipeMovesPagerPage` | Adapted; pointer swipes preserve 0 → 1 → 0. |
| `ComicsReaderGestureModifierTest.centerTapTogglesOverlayState` | Adapted; hidden → visible → hidden preserved. |
| `ComicsReaderGestureModifierTest.hiddenOverlayEdgeTapsNavigateInLtr` | Adapted; previous/next callback counts and unchanged hidden overlay preserved. |
| `ComicsReaderGestureModifierTest.visibleOverlayEdgeTapsNavigateInLtr` | Adapted; next/previous callback counts and unchanged visible overlay preserved. |
| `ComicsReaderGestureModifierTest.edgeTapsMirrorNavigationInRtl` | Adapted; reversed callback counts preserved. |
| `ComicsReaderGestureModifierTest.edgeTapsUseUpdatedReadingDirection` | Adapted; direction change and subsequent callback counts preserved by explicit reconfiguration. |
| `ComicsReaderGestureModifierTest.twoFingerGestureActivatesZoomState` | Adapted; two-pointer samples preserve idle → zoomed. Native left-edge handling is outside this test. |
| `ComicsReaderGestureModifierTest.doubleTapZoomsTowardTappedSide` | Adapted; zoom activation and positive horizontal offset preserved. |
| `ComicsReaderGestureModifierTest.zoomedPanAtPreviousEdgeDoesNotMovePager` | Adapted; page 1 remains selected. |
| `ComicsReaderGestureModifierTest.zoomedPanAtNextEdgeDoesNotMovePager` | Adapted; page 0 remains selected. |
| `ComicsReaderGestureModifierTest.zoomedEdgeTapsDoNotNavigatePages` | Adapted; navigation count remains zero after zoom and both edge taps. Kotlin itself does not assert overlay changes in this case. |
| `ComicsReaderRestoreSmokeTest.reader_restores_latest_page_after_close_and_reopen` | Adapted; restores 1, navigates to 2, saves during close/disposal and reopens at 2. New state objects replace the Compose reopen action. |
| `ComicsReaderRestoreSmokeTest.reader_persists_latest_page_before_back_callback_closes_reader` | Adapted; page 2 is checked inside the Back callback as well as after it. |
| `ComicsReaderRestoreSmokeTest.reader_persists_latest_page_when_activity_stops` | Disabled; actual activity/scene transition requires native lifecycle delivery. Sound reason. Separate `addedBackgroundCallbacks` checks explicit background/foreground calls. |
| `ComicsReaderRestoreSmokeTest.reader_retries_required_metadata_until_spread_is_ready` | Adapted, weakened; retry count 3, no further attempts and successful metadata retained; composed initial-spread assertion reduced to membership (finding 5). |
| `ComicsReaderRestoreSmokeTest.reader_falls_back_after_permanent_required_metadata_failures` | Adapted, weakened; retries stop at 3 and degraded state checked; same lost initial-spread assertion. |
| `ComicsReaderRestoreSmokeTest.reader_does_not_reclassify_after_temporary_fallback_threshold` | Adapted, weakened; retries stop at 3 despite possible later success; same lost initial-spread assertion. |
| `ComicsReaderRestoreSmokeTest.reader_does_not_persist_resume_anchor_before_preferences_hydrate` | Adapted; no pre-hydration saves, first anchor 1, never anchor 2 preserved. Persistence methods are called explicitly. |
| `ComicsReaderRestoreSmokeTest.reader_start_from_beginning_ignores_saved_progress_for_auto_next_open` | Adapted; initial page 0 despite saved/restored page 2 preserved. |

The 130 Kotlin unit tests belong to slice 14; their existing 149 Swift tests were not edited or re-audited case by case. They ran in the final suite. Slice 50 adds 30 instrumentation names and 20 added tests, giving **199 registered comics tests, 197 active and 2 disabled**. The added render tests include parameterized LTR/RTL and three fit modes.

## Other checks and scope

Read the 16 composable source files named in the brief, plus the gesture bindings in `ComicsReaderGestures.kt` and `ComicTerminalSwipeNavigation.kt`, all five instrumentation files, the corresponding Swift files, the coder's report, prior logic/frame reports, plan decisions, architecture rules, phone layout and `parity/readers.md` sections 1–2. No requested Kotlin screen file was intentionally excluded.

Checked the effect keys and methods for page observation, hydration/restore, 250 ms saving, on-leave saving, 6 s opening cap, 2.5 s preview arming, metadata retries, completion, mode/direction changes, page-count surface identity and cache clearing. Apart from the findings above, no additional concrete mismatch was established. This is a source/state review, not proof of every SwiftUI scheduling interleaving.

The pager's constants match the supplied brief: release velocity strictly above 400, distance strictly beyond half a page, one adjacent page maximum for a drag/fling, stiffness 400 for settling and 1500 for programmatic animation. Additional scratch samples used width 393, distances 196.4/196.6, velocities 400/401/8000, both directions, a 1500-point drag, disabled scrolling, instant seeking and the left-edge yield. All expectations passed. Existing tests also exercised programmatic backward animation, zoom locks and the two-page render window.

The cache is an instance on the curl controller; layout configuration reuses it, unavailable curl clears it, and disposal clears it. Existing lifecycle tests passed. Findings 2–3 concern gesture cancellation, not a second cache owner.

Read the phone title/strip branches, safe-area use (only the canvas ignores safe areas), ReaderPanel/phone-resolver path, six settings rows with three disabled in Scroll, Pages grid/initial scroll/footer/dismiss callback, preview loading/version/retry/prefetch logic, and the live spread/raster placements. The phone functions return portrait title=2 lines/strip shown/scroll width=393, landscape title=1 line/no strip/scroll width=420 for 393×852 and 852×393. Auto/Single/Spread rules and LTR/RTL render assertions passed. The strip's separate plan is finding 6.

`git diff HEAD` contains only the two manifest dependency additions and the separate phone-width helper in pre-existing source files. Slice 14 logic and slice 49 source behavior were not edited by this candidate. `YabaiUITests` passed its source rules; the targeted source scan found no `try!`, `fatalError`, `@unchecked Sendable`, precondition calls or SF Symbols in `FeatureReaderComics`. No new iOS-only block is introduced by this slice; native touch, window and Metal APIs remain in the guarded shared frame implementation.

## What was not checked

- No Android runtime, JVM fixture generation, iOS/simulator build or physical phone run.
- No judgment of feel, animation timing, native hit testing, actual system Back/scene transitions or layout by eye.
- No live Metal rendering: the sandbox has no Metal device, and the two shared GPU tests skipped explicitly. Curl scratch tests force shader availability for state-machine testing only.
- Actual lazy-scroll landing after asynchronous image-height changes, rubber-band geometry and Dynamic Island clearance still need the phone. The existing restore test verifies measured scroll commands, not native landing.
- No exhaustive rereview of slice 14 codecs/cache internals or slice 49's renderer. Their tests ran; their source behavior was not changed here.

## Files, commands and evidence

Only `reviews/reader-comics-screens.md` was retained as a reviewer change. Temporary `T/ReviewSlice50ScratchTest.swift` was created, run and deleted; no fixtures, production files or existing tests were edited. The coder's pre-existing untracked files/report remain untouched. No commit, branch, dependency fetch, signing or Android/design-system/plan change was made.

Commands included `git status --short`, `git diff HEAD`, scoped source reads/scans, and:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter ReviewSlice50ScratchTest
```

Three successful scratch batches exercised eight tests in total. Their final lines:

```text
✔ Test run with 5 tests in 1 suite passed after 0.018 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.028 seconds.
✔ Test run with 1 test in 1 suite passed after 0.007 seconds.
```

The first exploratory batch hit the expected environment limitation (`surface.curl == nil` without a Metal device); the subsequent bound test used the explicit shader-support injection described in finding 2. This was not counted as a product failure.

Final full command, after deleting the scratch file:

```text
scripts/kit-test.sh --disable-automatic-resolution
```

Exit status **0**, no build warnings. Relevant target summaries:

```text
✔ Test run with 125 tests in 19 suites passed after 0.870 seconds.
✔ Test run with 199 tests in 28 suites passed after 0.204 seconds.
```

Last eight output lines (the runner reports each target separately; 44 is the final AppCore target, not the package total):

```text
✔ Test addedSyncTimeNeverSyncedIsNil() passed after 0.002 seconds.
✔ Test addedSyncTimeStoredZeroIsNil() passed after 0.004 seconds.
✔ Test addedSyncTimeMarkedThenRead() passed after 0.004 seconds.
✔ Test addedSecondSyncTimeStoreReadsFirstWrite() passed after 0.005 seconds.
✔ Test addedSyncTimeDefaultUsesEpochMillisecondsAndRejectsNegative() passed after 0.005 seconds.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.006 seconds.
✔ Suite SourceContractsAddedTest passed after 0.006 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.006 seconds.
```

## Required plan follow-up

`../IOS_PORT_PLAN.md` should record slice 50 as **implemented, review changes requested** with five behavioral differences/test gaps at P2 and the P3 strip-plan mismatch above; do not mark it accepted yet. After fixes, restore the three weakened assertions, rerun offline tests and perform the separate iOS/phone checks. No change to the decided phone mapping or design-system rules is required by these findings; preserve the coder's separately documented kit/design-system documentation follow-up. The plan was not edited.
