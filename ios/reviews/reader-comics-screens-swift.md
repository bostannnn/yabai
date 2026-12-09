# Slice 50 — FeatureReaderComics iPhone screens

## 1. Files created or changed

Implemented the comics screen and immersive factory in the existing target, using the slice 49 frame, panel resolver, touch/zoom/curl machinery, frame clock and lifecycle. The screen supports paged slide/curl, scroll mode, zoom, page selection, six reading settings, restore/persistence, preview and metadata effects, and completion callbacks.

Changed existing files:

- `YabaiKit/Package.swift`: added only `YabaiUI` to the comics target and its test target.
- `YabaiKit/Sources/FeatureReaderComics/ComicPagePrefetchWindow.swift`: added `continuousReaderPhoneContentWidth`; the Android-compatible function is unchanged.
- This report, `reviews/reader-comics-screens-swift.md`, is new.

New Swift files (paths relative to `ios/`):

- `YabaiKit/Sources/FeatureReaderComics/ComicPageCurlPagerBox+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicPagePreviewStrip+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicPageViewportState+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicPagerState.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicPagesPanel+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicPagesState+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicSpreadPlanState+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsContinuousReaderSurface+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsPagedReaderSurface.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderChrome+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderEntry+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderFactory.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderGestures+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderPreferencesSheet+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderScreenState.swift`
- `YabaiKit/Sources/FeatureReaderComics/ComicsReaderSpreadLayout+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ContinuousComicEndNavigation+Views.swift`
- `YabaiKit/Sources/FeatureReaderComics/ContinuousComicPageItem.swift`
- `YabaiKit/Sources/FeatureReaderComics/RememberComicsReaderState.swift`
- `YabaiKit/Sources/YabaiUI/AppReaderPageContent.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/AddedComicsEffectsTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/AddedComicsScreensTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/ComicPagesStateTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/ComicsReaderGestureModifierTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/ComicsReaderPageCountRetentionTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/ComicsReaderRestoreSmokeTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/ComicsScreensTestSupport.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/PageCurlGestureTest.swift`

No existing member needed a visibility change. Slice 14 logic and slice 49 implementations were reused without behavior edits. The only addition to an existing logic file is the separately named phone width function. `AppReaderThumbnail` is a kit primitive; no raw button/control was added to the feature. No new dependency package, Android/design-system/plan change, app-shell change, commit, branch or signing change was made.

## 2. Kotlin coverage and declaration destinations

Covered the 16 composable files specified in the brief, plus the two gesture bindings. The table enumerates all 38 declarations marked for line 50 in slice 14, including the unused private property and folded helpers. Source-file line numbers are those recorded in the slice 14 report. Unless qualified, Swift destinations are under `YabaiKit/Sources/FeatureReaderComics/`.

| Kotlin declaration | Swift destination / adaptation |
|---|---|
| `ComicPageCurlPagerBox.kt:33` — `ComicPageCurlPagerBox` | `ComicPageCurlPagerBox+Views.swift`: view plus `ComicPageCurlController` (cache, preparation, tap/drag and disposal). |
| `ComicPagePreviewStrip.kt:48` — `PreviewSelectedEdge` | `ComicPagePreviewStrip+Views.swift`: `ComicPreviewLayout.selectedEdge` (2 points). |
| `ComicPagePreviewStrip.kt:69` — `ComicPagePreviewStrip` | `ComicPagePreviewStrip+Views.swift`: `ComicPagePreviewStrip` (portrait branch only). |
| `ComicPagePreviewStrip.kt:163` — `ComicSpreadPreviewItem` | `ComicPagePreviewStrip+Views.swift`: `ComicSpreadPreviewItem` and observable `ComicPreviewState`. |
| `ComicPagePreviewStrip.kt:307` — `ComicPagePreviewImage` | `ComicPagePreviewStrip+Views.swift`: `ComicPagePreviewImage`. |
| `ComicPagePreviewStrip.kt:393` — `PreviewLoadStateKey` | `ComicPagePreviewStrip+Views.swift`: `PreviewLoadStateKey`; the screen owns its fixed source. |
| `ComicPageViewportState.kt:245` — `rememberComicPageViewportState` | `ComicPageViewportState+Views.swift`: `ComicPageViewportStore.make/save`; existing viewport state and saved representation, keyed by literal spread ID. |
| `ComicPagesPanel.kt:55` — `ComicPagesPanel` | `ComicPagesPanel+Views.swift`: `ComicPagesPanel` through `ReaderPanel` and the phone resolver. |
| `ComicPagesPanel.kt:118` — `ComicPagesGridItem` | `ComicPagesPanel+Views.swift`: `ComicPagesGridItem`; shared observable preview loader. |
| `ComicPagesPanel.kt:218` — `PagesSelectedRing` | `ComicPagesPanel+Views.swift`: `ComicPagesGridItem.selectedRing` (2.5 points). |
| `ComicPagesState.kt:18` — `rememberObservedComicPages` | `ComicPagesState+Views.swift`: `ObservedComicPages` initial snapshot, metadata changes and flow collector. |
| `ComicPagesState.kt:34` — `rememberComicPagesUnavailableDiagnostic` | `ComicPagesState+Views.swift`: `ObservedComicPages.diagnostic`, retry and diagnostic collector. |
| `ComicPagesState.kt:66` — `comicReaderPageColors` | `ComicPagesState+Views.swift`: wrapper; palette lives in `YabaiUI/AppReaderPageContent.swift`. |
| `ComicPagesState.kt:78` — `ComicReaderText` | `YabaiUI/AppReaderPageContent.swift`: light text role in `AppTheme.comicReaderPageColors`. |
| `ComicSpreadPlanState.kt:24` — `rememberComicSpreadPlanState` | `ComicSpreadPlanState+Views.swift`: `ComicSpreadPlanController`; ordered concurrent loads, failures, degradation and injected 750 ms retries. |
| `ComicTerminalSwipeNavigation.kt:16` — `Modifier.comicTerminalSwipeNavigation` | `ComicsReaderGestures+Views.swift`: terminal observer in `ComicReaderTouchController.receive`, using the existing `ComicTerminalSwipeGesture`. Folded into the single pointer path, rather than attaching a second recognizer. |
| `ComicsContinuousReaderSurface.kt:28` — `ComicsContinuousReaderSurface` | `ComicsContinuousReaderSurface+Views.swift`: view and `ComicsContinuousSurfaceState`. |
| `ComicsContinuousReaderSurface.kt:190` — `androidx.compose.foundation.lazy.LazyListState.currentVisiblePosition` | `ComicsContinuousReaderSurface+Views.swift`: measured frames/scroll geometry become `ContinuousVisiblePage` inputs for the existing position function. |
| `ComicsPagedReaderSurface.kt:20` — `ComicsPagedReaderSurface` | `ComicsPagedReaderSurface.swift`: view and observable `ComicsPagedSurfaceState`; `ComicPagerState.swift` owns horizontal position and springs. |
| `ComicsReaderChrome.kt:33` — `ComicsReaderChrome` | `ComicsReaderChrome+Views.swift`: `ComicsReaderChrome`, panel state, pure phone-layout rules; slice 49 top bar, dock and progress control. |
| `ComicsReaderEntry.kt:43` — `ComicsReaderScreen` | `ComicsReaderEntry+Views.swift`: `ComicsReaderScreen`; `ComicsReaderScreenState.swift` owns session, restore, persistence, opening, previews and completion effects. |
| `ComicsReaderFactory.kt:13` — `comicsReaderFactory` | `ComicsReaderFactory.swift`: `ComicsReaderFactory: ReaderScreenFactory` and the function wrapper, immersive chrome, CBZ/CBR. |
| `ComicsReaderGestures.kt:23` — `Modifier.comicGestureModifier` | `ComicsReaderGestures+Views.swift`: view modifier and touch controller. Existing controller/zoom machine supply tap, pinch, double-tap, zoomed pan and accessibility actions; `ComicSpreadSurface` binds scale/offset. |
| `ComicsReaderGestures.kt:168` — `ReaderZoomNestedScrollConnection` | `ComicsReaderGestures+Views.swift`: no separate consumer for Kotlin’s empty nested-scroll connection; yielded one-finger input reaches the pager only while unzoomed. |
| `ComicsReaderPreferencesSheet.kt:26` — `ComicsReaderPreferencesSheet` | `ComicsReaderPreferencesSheet+Views.swift`: six kit rows, three disabled in scroll mode, inside `ReaderPanel`. |
| `ComicsReaderSpreadLayout.kt:56` — `ComicSpreadPager` | `ComicsPagedReaderSurface.swift`: `pagerContent`, current/neighbor window and touch binding; `ComicPagerState.swift` replaces HorizontalPager. |
| `ComicsReaderSpreadLayout.kt:114` — `ComicSpreadSurface` | `ComicsReaderSpreadLayout+Views.swift`: `ComicSpreadSurface` and observable `ComicSpreadSurfaceState`. |
| `ComicsReaderSpreadLayout.kt:220` — `SpreadContent` | `ComicsReaderSpreadLayout+Views.swift`: `ComicSpreadContent`, using the existing rasterizer’s placements for live page textures. |
| `ComicsReaderSpreadLayout.kt:285` — `FitSpreadContent` | `ComicsReaderSpreadLayout+Views.swift`: fit-spread branch folded into `ComicSpreadContent` via the same weighted/stitched layout used by the existing rasterizer. |
| `ComicsReaderSpreadLayout.kt:364` — `PageResultContent` | `ComicsReaderSpreadLayout+Views.swift`: result branches in `ComicSpreadContent` (bitmap, loading and failure). |
| `ComicsReaderSpreadLayout.kt:382` — `ComicPageBitmap` | `ComicsReaderSpreadLayout+Views.swift`: `ComicPageBitmap`, source-window alignment and clipping in Canvas. |
| `ComicsReaderSpreadLayout.kt:423` — `ReaderPageMessage` | `ComicsReaderSpreadLayout+Views.swift`: `ReaderPageMessage` with kit progress and text styling. |
| `ComicsReaderSpreadLayout.kt:630` — `ComicPageSpread.isSoloCover` | Not emitted: private `isSoloCover` has no caller in the Kotlin file. Cover layout remains in the existing spread builder/rasterizer. |
| `ComicsReaderSpreadLayout.kt:633` — `Map<String, ComicPageLoadResult?>.successImageSizesByPageId` | `ComicsReaderSpreadLayout+Views.swift`: `ModelStringMap<ComicPageLoadResult>.successImageSizesByPageId`. |
| `ComicsReaderSpreadLayout.kt:639` — `Map<String, ImageBitmap?>.imageSizesByPageId` | Folded into the preceding ordered result-to-size conversion; the live renderer needs no second map of nullable images. |
| `ContinuousComicEndNavigation.kt:25` — `rememberContinuousEndNavigationModifier` | `ContinuousComicEndNavigation+Views.swift`: observable once-only `ContinuousComicEndNavigation`, fed by scroll geometry and user-drag phase. |
| `ContinuousComicPageItem.kt:22` — `ContinuousComicPageItem` | `ContinuousComicPageItem.swift`: view and observable metadata/image state, load window, placeholders and tap callback. |
| `RememberComicsReaderState.kt:11` — `rememberComicsReaderState` | `RememberComicsReaderState.swift`: construction with initial-position policy; screen `@State` retains it, and `installPages` calls existing `syncPageCount` without reconstructing the reader. |

The four files with no pre-existing logic half retain their Kotlin filenames: `ComicsPagedReaderSurface`, `ComicsReaderFactory`, `ContinuousComicPageItem`, `RememberComicsReaderState`. Other screen files use `+Views`. The terminal-swipe binding is deliberately in the shared touch controller so zoom, curl, slide and terminal navigation observe one sequence.

### State, time and ownership

- Main-actor observable owners carry page observation, spread planning, screen/session state, pager state, curl state, previews, continuous layout and panel state. Views bind these owners and run keyed `.task` collectors. Gesture/journal work uses the supplied `TaskScope`; no detached tasks are started.
- Injected sleep covers opening 6,000 ms, initial previews 2,500 ms, preview retry 300 ms, curl preparation 5,000 ms, save debounce 250 ms and metadata retry 750 ms. Pager/zoom/curl animations use the supplied frame clock. Cancellation is checked before publishing async results; ordered results are reassembled after task groups.
- The pager uses logical current/settled page and fractional position. It renders one page at rest and at most two during movement. Drags are bounded to one neighbor. Release chooses a neighbor above 400 points/s or beyond half a page, then uses a critically damped stiffness-400 spring; programmatic animation uses 1500, and direct seeking is instant. These are the values specified in the brief.
- `ComicsPagedSurfaceState` owns one curl controller/cache for its screen configuration (fixed item/source and canvas). Layout/fit/direction updates reuse that cache and its existing keys/pruning. Changing the canvas or leaving curl mode disposes it; unavailable curl (including zoom) clears it; surface disposal cancels work and clears/releases it. A new screen configuration owns a new cache. The existing key omission of overlap/metadata is preserved, not repaired in this slice.
- Leave dispatch uses literal static signpost names `ComicsReader.close`, `ComicsReader.lifecycleStop`, `ComicsReader.dispose`. Preference and flush scheduling also use their existing literal trace names.

### Continuous position and restore

A named scroll coordinate space measures each composed page’s `minY` and height. Scroll geometry supplies offset, content height and viewport height. Visible pages are filtered and sorted by page index; the existing `continuousReaderVisiblePosition` chooses the page at the viewport top or the end sentinel. The existing `ContinuousPositionReporter` receives scrolling phase, so placeholder/image-height changes alone do not save a new position. Programmatic restoration is explicitly excluded from reporting.

Restore first requests the saved page ID at `.top`, waits a frame, then requests the measured absolute offset `contentOffset + page.minY + round(page.height × savedRatio)`, and waits another frame. It does not sum estimated preceding heights. The existing final-page/end correction remains. This calculation and command sequence are tested on the Mac; actual lazy-scroll landing with network images still needs a phone check.

## 3. Tests

The module has 130 Kotlin unit tests, already ported in slice 14; their Swift files were not edited. All 149 pre-existing Swift tests remain passing. This slice registers all 30 instrumentation names: **28 active Mac adaptations and 2 explicitly disabled device-only cases**. It adds 20 tests, including separate state/callback tests alongside those two disabled cases. The comics suite reports **199 registered tests in 28 suites** (197 active, 2 disabled). Parameterized render tests include two direction cases and three fit cases.

| Instrumentation source | Kotlin tests | Active Mac adaptations | Disabled |
|---|---:|---:|---:|
| `ComicPagesStateTest` | 2 | 2 | 0 |
| `ComicsReaderPageCountRetentionTest` | 2 | 2 | 0 |
| `PageCurlGestureTest` | 7 | 6 | 1 |
| `ComicsReaderGestureModifierTest` | 11 | 11 | 0 |
| `ComicsReaderRestoreSmokeTest` | 8 | 7 | 1 |
| Total | 30 | 28 | 2 |

Instrumentation cases retained by name:

- `ComicPagesStateTest`: `observed_pages_rebuild_when_item_metadata_changes`, `observed_pages_rebuild_when_source_pages_change_for_same_item`.
- `ComicsReaderPageCountRetentionTest`: `curlWaitsForAdjacentImageAndAcceptsSwipesFromTheMargin`, `reader_preserves_current_page_when_observed_page_count_changes`.
- `PageCurlGestureTest`: `longPressWithoutSelectionDoesNotDisableNextSwipe`, `selectionHandlesKeepTheirGestureAndCurlsResumeWhenSelectionEnds`, `twoQuickSwipesWhileFirstPageLoadsBothTurnExactlyOnce`, `reversingHeldDragReturnsToOriginalPage`, `changingModeDuringAHeldTurnCancelsWithoutChangingPage`, `systemCancelDoesNotCommitAHeldTurn`.
- `ComicsReaderGestureModifierTest`: `singleFingerSwipeMovesPagerPage`, `centerTapTogglesOverlayState`, `hiddenOverlayEdgeTapsNavigateInLtr`, `visibleOverlayEdgeTapsNavigateInLtr`, `edgeTapsMirrorNavigationInRtl`, `edgeTapsUseUpdatedReadingDirection`, `twoFingerGestureActivatesZoomState`, `doubleTapZoomsTowardTappedSide`, `zoomedPanAtPreviousEdgeDoesNotMovePager`, `zoomedPanAtNextEdgeDoesNotMovePager`, `zoomedEdgeTapsDoNotNavigatePages`.
- `ComicsReaderRestoreSmokeTest`: `reader_restores_latest_page_after_close_and_reopen`, `reader_persists_latest_page_before_back_callback_closes_reader`, `reader_retries_required_metadata_until_spread_is_ready`, `reader_falls_back_after_permanent_required_metadata_failures`, `reader_does_not_reclassify_after_temporary_fallback_threshold`, `reader_does_not_persist_resume_anchor_before_preferences_hydrate`, `reader_start_from_beginning_ignores_saved_progress_for_auto_next_open`.

The active adaptations preserve page/overlay/navigation/zoom, retry count, saved-progress and restore assertions. Compose semantics queries become assertions on the state which supplies those semantics, and touch actions become timestamped pointer samples. The metadata tests retain the initial spread identity and three-attempt/no-further-retry assertions. Time is driven with `ComicManualClock` and injected sleep. These adaptations do not prove native hit testing or presentation.

Disabled original names and reasons:

- `dragMovesCurlAndRevealsNextPageBeforeFingerRelease`: native live Metal capture during a held touch cannot be asserted through Mac `ImageRenderer`. `addedHeldCurlState` separately checks held edge movement, no premature commit and release commit; it does not replace the missing pixel assertion.
- `reader_persists_latest_page_when_activity_stops`: requires an actual scene/activity stop. `addedBackgroundCallbacks` separately checks Stop persistence and foreground retention through the reused lifecycle owner.

Added coverage:

- Pager below/past half, fast short fling, no two-page fling, RTL, zoom lock, left-edge yield plus edge tap, backwards programmatic jump and the bound paged-surface controller.
- iPhone 16 portrait/landscape (393×852 / 852×393): strip and title line count, widths 393 / 420, unchanged Auto/Single/Spread rules.
- Cache reuse across layout, clear while unavailable and on disposal, separate replacement ownership.
- Continuous top-page reporting, no layout-only save, measured fractional restore and user-drag-only end overscroll; terminal pager swipe.
- Opening/preview/save deadlines, one preview retry and five-second curl preparation timeout.
- Five `ImageRenderer` cases: LTR and RTL red/green page-side pixels, plus destination rectangles and rendered page/background pixels for FitPage, FitWidth and FitHeight.

No Kotlin fixture runner was supplied for this UI slice and Android was not changed. No new independently executed Kotlin JSON oracle is claimed. The 130 existing unit ports, the instrumentation expectations and the native render/state tests are the verification evidence here.

## 4. Adaptations, questions and platform limits

The decided iPhone changes are implemented: shared immersive frame/panels; two-line portrait title and one-line landscape title; portrait-only strip with 70-point thumbnails; unchanged spread-selection rule; scroll content width without Android’s 32-point margin. Settings keep six rows and disable Pages, Page turn and Fit while scrolling. Pages keeps its three-column grid and footer. Slide remains the default.

Page content respects SwiftUI safe-area layout; only the canvas fills beyond it. The shared native touch source reserves the physical window’s 20-point left edge. Production comics routing relies on that source (so it does not incorrectly reserve another 20 points inside a landscape safe inset). Its pure test controller can reserve the edge itself to test equivalent pointer sequences. The screen does not install a competing SwiftUI drag recognizer.

Palette and component mapping follow the kit: comics canvas derives from the generated dark lowest-surface/light scrim roles, forced opaque; comics light text/page-number/raised colors live in YabaiUI. Existing reader shape and spacing tokens are reused. The Kotlin unavailable-preview `labelLarge` uses the kit’s available `labelMedium` style; page-number labels retain the Kotlin 12-point adaptation. No icon glyphs or raw feature controls were introduced.

Questions retained from Kotlin: the curl cache key omits overlap and metadata (ownership/clear behavior above); metadata degraded at the retry limit remains degraded; legacy split/segment values continue through existing sanitization. No change to those behaviors is proposed here.

### iOS-only APIs relied on

This slice introduces **no direct iOS-only API** and needs no new conditional native branch. It relies on these unchanged slice 49 branches, already guarded by `#if os(iOS)`, which the simulator reviewer should exercise with the new screen:

| Existing owner | APIs relied on |
|---|---|
| `ReaderTouchSource` | `UIGestureRecognizerRepresentable`, coordinate converter, `UIGestureRecognizer` touch overrides/delegate/state, `UIScreenEdgePanGestureRecognizer`, `UITouch`, `UIEvent` |
| `ReaderDisplayLinkFrameClock` | `CADisplayLink`, timestamps, common-run-loop scheduling and invalidation |
| `PageCurlSurface` | iOS `UIViewRepresentable` wrapping `MTKView` (Mac has its existing counterpart) |
| `ReaderHost` / `ReaderWindowEffect` | status/system overlays and navigation/tab toolbar hiding; `UIViewControllerRepresentable` and `UINavigationController` pop-gesture guard |

New SwiftUI scroll APIs (`ScrollPosition`, `.scrollPosition`, `.scrollTargetLayout`, `.onScrollGeometryChange`, `.onScrollPhaseChange`), Canvas, Observation and ImageRenderer compile on macOS 26 and iOS 26 under the existing package minimums.

Not checked without a phone: native-branch compilation (no simulator build was run), Dynamic Island clearance and rotation on hardware, live Metal curl pixels, system Back including cancellation, real pinch/pager arbitration, actual lazy-scroll offset landing after remote-image layout, scene background delivery, VoiceOver interaction, frame pacing, memory pressure and source/network performance. The two disabled cases remain explicit follow-up checks. Full-package Metal tests also skip because this sandbox exposes no Metal device.

### What the design system should now say

The reviewer owns changes outside `ios/`; no design-system document was edited.

- Record the implemented comics iPhone contract: portrait title/subtitle and 70-point thumbnails, single-row landscape dock with no strip composition/loading, Auto spreads unchanged, shared bottom/right-edge panels and safe-area page canvas.
- Add `AppReaderThumbnail` to the kit contract: plain selectable cover-shaped action, cover radius, reader accent, selected padding/ring of 2 points in the strip and 2.5 in the grid, selected accessibility trait.
- Add the comics `ReaderPageColors` palette and the unavailable-preview typography mapping to the reader-content contract.
- Record the phone scroll-width formula and measured ID-then-offset restore, plus native Back-edge ownership in the single reader touch path.

## 5. Commands and final output

All final commands ran from `ios/`, offline using the existing `.build` resolution. Final exit statuses are 0. No warning/error appears in the final logs, including either changed target. Earlier compile/test iterations found and corrected a test-only unowned-lifetime crash and an offset-command assertion that needed a two-axis `ScrollPosition` point; they are not outstanding failures.

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests`

```text
✔ Suite ComicsReaderRestoreSmokeTest passed after 0.205 seconds.
✔ Test "added: finished loads leave no load bookkeeping after pruning and clear" passed after 0.208 seconds.
✔ Suite ComicPageCurlCompositeCacheTest passed after 0.210 seconds.
✔ Test run with 199 tests in 28 suites passed after 0.210 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests`

```text
✔ Test panelTransitionUsesPanelSizedOffsetsAndSeparateSprings() passed after 0.009 seconds.
✔ Suite PartTwoFixRoundOneTest passed after 0.763 seconds.
✔ Suite ComponentRenderTest passed after 0.763 seconds.
✔ Test run with 125 tests in 19 suites passed after 0.763 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution`

16 target runs passed: 1,335 registered tests, 228 suites; 11 skips across the package, including the two comics cases above. The final target’s last lines:

```text
✔ Test addedSyncTimeMarkedThenRead() passed after 0.005 seconds.
✔ Test addedSyncTimeDefaultUsesEpochMillisecondsAndRejectsNegative() passed after 0.006 seconds.
✔ Test addedSecondSyncTimeStoreReadsFirstWrite() passed after 0.006 seconds.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.007 seconds.
✔ Suite SourceContractsAddedTest passed after 0.007 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.007 seconds.
```

Read-only checks included `git status --short`, `git diff --stat`, the two existing-file diffs, and comparison of the 30 Kotlin test names with the Swift ports. Tool/source discovery used scoped `grep`/`find` because `rg` is unavailable. Memory recall returned no enabled memory context; it supplied no implementation evidence.

## 6. What `../IOS_PORT_PLAN.md` should now say

Mark line 50 **implemented, awaiting review and iOS/native validation**. Record the new immersive comics factory/screens and observable owners; unchanged slice 14 logic; single touch path for the spring pager, zoom and curl; portrait/landscape phone mappings; continuous measured restoration; cache lifetime and static leave traces. Record 30 instrumentation names (28 Mac adaptations, 2 disabled native cases), 20 added tests, 199 comics tests, 125 UI tests and the passing full offline suite. Keep the two device checks, native build, performance/memory evaluation and the design-system additions above as follow-up work. Do not mark the iPhone run or simulator build as verified.

## Fix round 1

Fixed all six findings from `reader-comics-screens.md`. Only the comics screen sources, their tests and this report changed in this round. The original slice's other working-tree changes are retained. No Android, shared reader-core, dependency, generated token, design-system, plan, signing or Git history change was made.

### Findings, files and fail-first evidence

All paths below are relative to `ios/`. Source filenames are under `YabaiKit/Sources/FeatureReaderComics/`; test filenames are under `YabaiKit/Tests/FeatureReaderComicsTests/`.

1. **Empty opening/session boundary.** Changed `ComicsReaderEntry+Views.swift` and `ComicsReaderScreenState.swift`. The lifecycle effect is inside the nonempty reader branch. The tracker is constructed when nonempty pages install the reader; start/leave callbacks cannot record an empty opening or schedule its pending-write flush. This follows `ComicsReaderEntry.kt:68–80,126–130,352–378`.
   - Added `fixRound1EmptyOpeningDoesNotRecordSession` and `fixRound1DelayedOpeningStartsSessionWhenPagesArrive` in `FixRound1ComicsScreensTest.swift`.
   - **Saw both fail first:** the empty opening recorded a zero-page session and requested two flushes; the delayed opening recorded two sessions, including one starting before pages arrived. Both now pass: zero records for an empty opening, exactly one session starting after pages arrive for delayed success.

2. **Held second curl survives settlement.** Changed `ComicsPagedReaderSurface.swift` and `ComicsReaderGestures+Views.swift`. Spread binding updates the existing touch controller's zoom/tap bindings without cancelling its outer curl request or losing its pointer history. Replacing the curl owner still cancels the previous recognizer; disposal and the controller's layout/mode keys retain cancellation. Current page is not a curl lifetime key, matching `ComicPageCurlPagerBox.kt:181–199` and `reader-core/curl/PageCurlDragGesture.kt:53–60,104–125`.
   - Added `fixRound1SettlingPreservesSecondHeldCurl` in `FixRound1ComicsScreensTest.swift`.
   - **Saw it fail first:** the queued held request disappeared at first settlement and final page was 1 instead of 2. It now survives settlement, the view's anchor-keyed configuration pass, and the image-size binding pass; release reaches page 2.
   - Added an internal optional shader-support injection to `ComicsPagedSurfaceState`, forwarding the existing availability override. Its default retains production detection. The test drives the actual bound surface/pager/touch/controller path with shader support enabled; no Metal rendering is claimed.

3. **Metadata does not dispose a held curl.** Changed `ComicPageCurlPagerBox+Views.swift`. Drag reconfiguration compares ordered literal spread IDs, container size, fit, direction and availability; item, pager, state, scope and turner are fixed by their owner. Full spreads remain in the view's prewarm task key, so metadata still restarts prewarming. This follows `ComicPageCurlPagerBox.kt:149–175,199`.
   - Added `fixRound1MetadataKeepsHeldCurlWithStableSpreadIDs` in `FixRound1ComicsScreensTest.swift`.
   - **Saw it fail first:** adding page-0 metadata (32×48) with unchanged IDs removed the held request and left page 0 selected. The test now retains the request through configuration/prewarming and settles on page 1 after release.

4. **Continuous end uses the event delta.** Changed `ComicsContinuousReaderSurface+Views.swift`. The bridge subtracts the previous geometry's nonnegative overscroll from the new geometry's nonnegative overscroll. It forwards that delta only as user input during an active drag and outside restoration, matching `ContinuousComicEndNavigation.kt:13–22,32–45`.
   - Added `fixRound1ContinuousEndUsesEachUserDelta` in `FixRound1ComicsScreensTest.swift`.
   - **Saw it fail first:** offsets 610, 620, 630 at a maximum of 600 invoked completion. They now do not; unchanged geometry, a delta of exactly 24, and a non-user update do not invoke it either. A user delta of 25 invokes completion exactly once.
   - Updated the input of the existing continuous-position test in `AddedComicsScreensTest.swift`: after its non-user offset 1230, the user update is 1260 instead of another identical 1230. Its zero-before/one-after assertions are retained; the final event now supplies the intended 30-point unconsumed delta.

5. **Restore the visible-spread assertions.** Changed `ComicsReaderRestoreSmokeTest.swift`. Each of the three named metadata ports now constructs the bound screen and paged surface with saved page 2/Double mode and checks `spread-1` through the pager's visible indices before awaiting metadata retries. The retry/degradation assertions and instrumentation names are unchanged. This follows `ComicsReaderRestoreSmokeTest.kt:142–227`.
   - Added parameterized `fixRound1MetadataAssertionRejectsCover` in `FixRound1ComicsScreensTest.swift`, covering failure counts 2, `Int.max`, and 3.
   - **Saw it fail first:** the extracted original membership predicate accepted the cover in all three cases. The predicate now checks the bound pager's visible spreads and rejects the cover.
   - Also temporarily inserted `surface.pager.scrollToPage(0)` immediately before the initial assertion in the shared metadata helper. Ran all three original instrumentation ports: **each failed at that assertion**. Removed the mutation before the final test runs.

6. **Preview strip owns its spread plan.** Changed `ComicPagePreviewStrip+Views.swift`, `ComicsReaderChrome+Views.swift` and `ComicsReaderEntry+Views.swift`. Removed the main-surface spread input from the chrome/strip. The strip measures its own geometry, applies `shouldUseDoublePageSpreads`, and calls `buildComicPageSpreads` with its pages, direction and metadata. Labels, ring selection, scroll target and click resume page all consume those spreads; scroll mode forces Single, as in `ComicPagePreviewStrip.kt:103–127` and the entry's `stripSpreadMode` wiring.
   - Added `fixRound1AutoPreviewUsesStripSize` in `FixRound1ComicsScreensTest.swift`.
   - **Saw it fail first:** the strip returned six singleton groups, singleton labels and page 2 as its selected click target. Before the fix, the `spreads(in:)` test seam returned the existing supplied main plan unchanged. After the fix, that method is the plan used by the geometry-bound view (the obsolete constructor argument was removed from the test too).
   - Now Auto at main size 393×852 remains `[[0],[1],[2],[3],[4],[5]]`, while the 353×92 strip is `[[0],[1,2],[3,4],[5]]`, labels are `1`, `2–3`, `4–5`, `6`, page 2 selects the `[1,2]` ring/click target and clicking resumes at 1. Switching to Scroll verifies singleton strip groups again.

### Scope, counts and limitations

Eight production source files changed, two existing test files changed, and `FixRound1ComicsScreensTest.swift` was added; this report was appended. No additional Kotlin files were ported or omitted in this fix scope. The Kotlin counterparts covered are identified per finding above. The existing 130 Kotlin unit tests (149 Swift tests) and all 30 instrumentation names remain: 28 active Mac adaptations and the same two device-only disabled cases. The three weakened adaptations now assert visible selection. Seven new `fixRound1…` tests cover the six findings, with three arguments in the wrong-cover regression. Comics now registers **206 tests in 29 suites**, with the same two disabled tests.

No new intentional Kotlin behavior deviation or open question was introduced. The preserved Kotlin quirks and device limitations in section 4 remain. No new iOS-only API is used. No Android runtime, simulator/phone build or native touch/Metal validation was run; the bound Mac tests establish state/callback behavior.

### Commands and final output

Every test command used `--disable-automatic-resolution`; nothing was fetched. Initial test compilation needed a testable import for the internal readiness signal and a missing `try` in the additional mode-switch assertion; those are corrected. The fail-first evidence below is from compiled, executing tests, not compiler errors.

Fail-first command, before behavior fixes:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1ComicsScreensTest
✘ Suite FixRound1ComicsScreensTest failed after 0.077 seconds with 21 issues.
✘ Test run with 7 tests in 1 suite failed after 0.077 seconds with 21 issues.
```

First fixed regression run:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1ComicsScreensTest
✔ Test run with 7 tests in 1 suite passed after 0.074 seconds.
```

Temporary wrong-cover mutation (removed afterwards):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'ComicsReaderRestoreSmokeTest.reader_(retries_required_metadata_until_spread_is_ready|falls_back_after_permanent_required_metadata_failures|does_not_reclassify_after_temporary_fallback_threshold)'
✘ Test reader_falls_back_after_permanent_required_metadata_failures() failed after 0.009 seconds with 1 issue.
✘ Test reader_does_not_reclassify_after_temporary_fallback_threshold() failed after 0.009 seconds with 1 issue.
✘ Test reader_retries_required_metadata_until_spread_is_ready() failed after 0.009 seconds with 1 issue.
✘ Suite ComicsReaderRestoreSmokeTest failed after 0.009 seconds with 3 issues.
✘ Test run with 3 tests in 1 suite failed after 0.009 seconds with 3 issues.
```

Final required targeted command, exit **0**, no warnings:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test "added: finished loads leave no load bookkeeping after pruning and clear" passed after 0.338 seconds.
✔ Suite ComicPageCurlCompositeCacheTest passed after 0.340 seconds.
✔ Test fixRound1DelayedOpeningStartsSessionWhenPagesArrive() passed after 0.357 seconds.
✔ Suite FixRound1ComicsScreensTest passed after 0.358 seconds.
✔ Test run with 206 tests in 29 suites passed after 0.358 seconds.
```

Final required full command, exit **0**, no warnings (including changed targets). All 16 target runs passed: **1,342 registered tests in 229 suites**, with the same 11 skips. The full run includes 206 comics tests and 125 YabaiUI tests/source rules. Its final lines:

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Test addedSyncTimeNeverSyncedIsNil() passed after 0.004 seconds.
✔ Test addedSyncTimeMarkedThenRead() passed after 0.005 seconds.
✔ Test addedSyncTimeStoredZeroIsNil() passed after 0.005 seconds.
✔ Test addedSecondSyncTimeStoreReadsFirstWrite() passed after 0.006 seconds.
✔ Test addedSyncTimeDefaultUsesEpochMillisecondsAndRejectsNegative() passed after 0.006 seconds.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.007 seconds.
✔ Suite SourceContractsAddedTest passed after 0.007 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.007 seconds.
```

Read-only verification included `git status --short`, `git diff HEAD`, before/after source comparisons, scoped source/test reads and checking the final logs for warnings/errors. Logs are `/tmp/yabai-slice50-red.log`, `/tmp/yabai-slice50-green.log`, `/tmp/yabai-slice50-cover-mutation.log`, `/tmp/yabai-slice50-targeted.log` and `/tmp/yabai-slice50-full.log`.

### Required plan follow-up

`../IOS_PORT_PLAN.md` should say: **slice 50 fix round 1 implemented; all six review findings addressed, awaiting reviewer acceptance and native validation**. Record the fail-first regressions, restored three metadata assertions, 206 comics tests, and passing offline full suite. Retain the existing two device checks, simulator/iPhone validation and section 4 design-system follow-ups. This session did not edit the plan or design system.
