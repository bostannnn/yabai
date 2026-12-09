# Slice 51 — PDF reader

Implemented `FeatureReaderPDF` on the existing immersive reader frame, with PDFKit/Core Graphics rasterization, the shared pager, and the two selected iPhone additions. The four requested targeted suites pass. The full offline suite has only the documented `CoreCommonTests` startup-preferences commit failure in this sandbox; it is not reported as a successful full run. No simulator or phone validation was performed.

## 1. Files created or changed

Paths are relative to `ios/`.

| Files | Change |
|---|---|
| `YabaiKit/Package.swift` | Added only the `FeatureReaderPDF` product, target, and test target. Production dependencies are exactly `YabaiUI`, `CoreModel`, `FeatureReaderCore`, `FeatureReaderPreferences`. |
| `YabaiKit/Sources/FeatureReaderPDF/PdfReaderFactory.swift` | PDF-only immersive `FormatReaderFactory`, forwarding session store, caller scope, optional recorder, URL provider, page-number preferences, open mode, Back and completion. |
| `…/PdfReaderEntry.swift` | Document/page states, PDFKit inspection, rasterization, Kotlin layout/buckets, phone layout, progress/restore/opening helpers. |
| `…/PdfReaderEntry+Views.swift` | Screen, viewport, neighbour preview and status binding; shared opening, lifecycle, overlay and touch source. |
| `…/PdfReaderScreenState.swift` | Observable state/effects, restore/save/start/leave, provider retry, render publication and debounce, viewport reconciliation. Extracted from the large Kotlin entry file to keep the view declarative. |
| `…/PdfReaderTouchController.swift` | PDF-specific binding of the existing zoom machine to the shared pager, tap/double-tap arbitration and terminal swipe. |
| `…/PdfReaderChrome.swift` | Preview constants, portrait-strip rule, synchronized 64-entry LRU, observable preview loading owners. |
| `…/PdfReaderChrome+Views.swift` | Shared top bar/dock/progress, portrait-only strip, kit thumbnail controls and fallback. |
| `YabaiKit/Sources/FeatureReaderCore/ReaderPagerState.swift` | Moved pager implementation, renamed from `ComicPagerState`. |
| `YabaiKit/Sources/FeatureReaderCore/ReaderTaskScope.swift` | `public typealias ReaderTaskScope = TaskScope`, exposing the existing caller-supplied scope through reader-core without a fifth PDF dependency. |
| `YabaiKit/Sources/FeatureReaderComics/ComicPagerState.swift` | Replaced implementation with `public typealias ComicPagerState = ReaderPagerState`. |
| `YabaiKit/Tests/FeatureReaderPDFTests/` | Six files: `PdfZoomLayoutTest.swift`, `PdfTestSupport.swift`, `AddedPdfRenderingTest.swift`, `AddedPdfScreenStateTest.swift`, `AddedPdfPhoneTest.swift`, `AddedPdfIntegrationTest.swift`. |
| `YabaiKit/Tests/FeatureReaderCoreTests/ReaderPagerStateTest.swift` | Four added tests of the moved pager. |
| `reviews/reader-pdf-swift.md` | This report. |

No Android, external Markdown/design-system, generated token/icon, app, signing, branch, commit or dependency changes. No existing comics test was edited. `UISourceRules` discovers new feature targets automatically: PDF is covered by all three requested source-rule suites without a list change.

### Pager move and visibility

The moved file compares byte-for-byte equal to the original after removing `import FeatureReaderCore` and replacing `ComicPagerState` with `ReaderPagerState`. Its drag bounds, velocity precedence, strict thresholds, spring constants, page window, callbacks, cancellation and programmatic animation remain unchanged.

No existing member had its visibility widened. The two new shared public names are `ReaderPagerState` (the renamed already-public class, with its already-public members) and the scope alias `ReaderTaskScope`. Comics retains its public name through the alias. All other new public declarations belong to the new PDF target; no other reader-core behavior changed and no YabaiUI member changed.

## 2. Kotlin coverage and declaration map

Read all three main Kotlin files and the one test file. No instrumentation tests exist in this module. The table covers every top-level declaration, including private helpers and constants; type rows include their members unless separately listed.

| Kotlin file / declaration | Swift destination / treatment |
|---|---|
| `PdfReaderFactory.kt`: `pdfReaderFactory` | `PdfReaderFactory.swift`; `FormatReaderFactory<PdfReaderScreen>` conforms to the existing `ReaderScreenFactory`. |
| `PdfReaderEntry.kt`: `PdfReaderScreen` | `PdfReaderEntry+Views.swift` plus `PdfReaderScreenState.swift`. Document/provider loading calls the existing `readerDocument` producer, the same producer used by `ReaderDocumentLoader`. |
| Screen's `produceState` document info / page render | `inspect`, `render`, `acceptRender`; keyed view tasks plus cancellation checks and publication-key checks. PDFDocument remains local to each concurrent function. |
| Screen's restore effect | `restoreIfReady`, hydration/progress collectors, `installInfo`; once per document, waits for hydration and positive count, skips saved progress after user navigation. |
| Screen's first-page/opening effect | `acceptRender`, `openingStatus`, `ReportReaderOpening`; first successful full render marks shown, not inspection or preview loading. |
| Screen's tracker/start/save/leave effects | `start`, `persist`, `leave`, `flushTracker`, shared `ReaderSessionLifecycle`; the same count/restore/navigation guards. |
| Screen's `navigateToPage`, `navigatePrevious`, `navigateNext` | Same named state methods, clamps, changed-page navigation guard, explicit final-page save/flush/completion. |
| `PdfPageViewport` | Entry view plus `configureViewport`, `requestRender` and `PdfReaderTouchController`. Shared `ReaderZoomViewportState(maximumScale: 5)`, `ReaderZoomGestureMachine`, `ReaderTouchSource`. |
| `pdfPageZoomLayout` | `PdfReaderEntry.swift`, unchanged padded whole-page formula. The separate `pdfPhonePageZoomLayout` supplies the decided width-fit behavior. |
| `pdfRenderLongEdgeBucket` | Same file; 2200 / 3200 / 4096 unchanged. `pdfRequiredRenderBucket` adds injected point-to-pixel display scale. |
| `IntSize.center` | Existing public `ReaderIntSize.center`, reused. |
| `PdfStatus` | Entry view; original messages, kit typography and theme. |
| `inspectPdfDocument` | Entry logic; PDFKit opens the URL, checks `isLocked` and page count. Missing/unreadable file access maps through `readerOpenFailureOf`; PDFKit refusal maps to `.PdfUnreadable`. |
| `renderPdfPage` | Entry logic; one local PDFDocument/PDFPage, crop-box ∩ media-box page reference, intrinsic rotation, opaque white sRGB CGImage, requested pixel long edge. |
| `initialPdfPageIndex` | Entry logic, same PAGE-only, not-finished and StartFromBeginning rules. |
| `ReaderSessionStore.savePdfProgress` | Entry extension; same clamping, `(page + 1) / N`, LOCAL CLEAN / remote DIRTY and finished argument. |
| `shouldPersistPdfProgress` | Entry logic, unchanged three guards. |
| `pdfProgressLabel` | Entry logic, original `Page n of N` / `Preparing PDF`; retained although unused by the Kotlin screen too. |
| `pdfOpenStatus` | Entry logic; info failure takes priority, first shown page opens, first render error is unreadable, otherwise document opening step. |
| `PdfDocumentInfoState` | Entry enum: Loading / Ready(count) / Error(failure). |
| `PdfPageRenderState`, nested cases, `cacheKey`, `contentDescription` | Entry enum and `PdfReadyPage`; bitmap identity equality/hash, immutable CGImage. Same keys and `PDF page n` description. |
| `PdfPreviewBitmapCache`, `get`, `put`, `clear`, `removeEldestEntry` | `PdfReaderChrome.swift`; Mutex-protected access-ordered cache, replacement touches LRU order, 64 entries, close-and-clear semantics. |
| `PdfPageRenderState.Ready.recycle` | ARC reference release on eviction/replacement/clear; no manual bitmap recycling API on CGImage. |
| `PDF_RENDER_LONG_EDGE_PX`, `PDF_RENDER_MEDIUM_LONG_EDGE_PX`, `PDF_RENDER_MAX_LONG_EDGE_PX`, `PDF_RENDER_REQUEST_DEBOUNCE_MILLIS` | `PdfRenderDefaults`: 2200, 3200, 4096, 180 ms. Content padding remains the named 12-point constant. |
| `PdfReaderChrome.kt`: `PdfReaderChrome` | Chrome view, title/primary author, Previous/Next, shared frame/dock/progress; no panels/settings. |
| `PdfPagePreviewStrip` | Chrome view and observable preview owners; lazy cells, document/page key, scroll to `max(0, current - 2)`. Portrait branch only. |
| `PdfPagePreviewItem` | Chrome view / `PdfPreviewItemState.load`; 420-pixel render or shared cache hit, loading indicator, fallback, selected ring and label. |
| `PdfPreviewFallback` | Chrome view, original page-number text; same kit labelMedium mapping used by comics for Kotlin labelLarge. |
| `PdfPreviewWidthRatio`, `PdfPagePreviewStripTag`, `PDF_PREVIEW_CACHE_MAX_ENTRIES`, `PDF_PREVIEW_RENDER_LONG_EDGE_PX` | `PdfPreviewDefaults`: 0.73, `pdf-page-preview-strip`, 64, 420. |

Android Context/Uri/PdfRenderer/Bitmap, Compose pointer/effect runtime and Dispatchers.IO are platform mechanisms replaced by URL, PDFKit/Core Graphics, explicit observable owners and Swift concurrency; no PDF behavior branch was intentionally omitted.

## 3. Tests

**3 Kotlin tests, all 3 faithfully ported with the same names and cases; none weakened, missing or skipped:**

- `page layout fits inside padded viewport`
- `invalid page layout remains unavailable`
- `render resolution increases in bounded buckets`

**28 added PDF tests**, each named `Added: …`, plus **4 added reader-core tests**:

| Suite | Added tests | Evidence |
|---|---:|---|
| `AddedPdfRenderingTest` | 5 | Test-built CGPDFContext fixtures: three solid-colour pages, landscape and rotated page, counts, 2200/3200/4096 pixels, aspect, centre colours and rotated corner; 420 preview; missing/corrupt/encrypted locked files; opaque white blank page; cancellation; invalid/unrepresentable sizes cannot trap. |
| `AddedPdfScreenStateTest` | 9 | Restore variants and once-only behavior; hydration/count/user-navigation guards; real store collectors and page-number preferences; save percentages/clamps/sync state; final Next; journal/lifecycle leave; first-page opening and retained image; provider retry; 180 ms request/grow-only/reset rules. |
| `AddedPdfPhoneTest` | 9 | Phone strip and display-scale bucket; A4 width-fit geometry and end clamps/top on forward/back; vertical axis lock; tap zones; swipe versus zoomed pan; terminal velocity/distance precedence; edge cancel versus edge tap; actual neighbour preview owner/cache; 64-entry LRU and closed-cache behavior. |
| `AddedPdfIntegrationTest` | 5 | Actual async same-page render failure retention; cancelled debounce; format factory; double-tap 1×/2× and pinch cap 5×; ImageRenderer pixels of the actual portrait and landscape viewport, including the 12-point top padding. |
| `ReaderPagerStateTest` | 4 | Settle back/forward, one-page fling bound, RTL translation, shared touch-source cancellation leaves settled page unchanged. The last case invokes the native source's cancellation callback; Mac cannot execute UIKit edge detection itself. |

PDF: **31 registered/executed**, no skips. Comics: **206 registered**, existing native-only skips retained and all tests untouched. Reader-core: **114 registered**, existing unavailable-native checks retained. YabaiUI: **125 passed**, including automatic PDF source scanning. See the command evidence below for the full run.

These are the original Kotlin cases and additional native/state tests, not Kotlin-generated JSON oracles. This UI brief supplied no Kotlin fixture-runner route, and Android was not changed. The raster fixtures are built by the Swift tests themselves, as requested.

During verification, the corner-pixel test caught Core Graphics' drawing transform scaling down but not up. The renderer now explicitly scales to pixels before applying natural-size rotation/translation. Another failing test exposed center landing when entering landscape at 1×; it now lands on top. A final view review corrected new-page error presentation so it shows the original error text rather than a preview fallback. Test fixture corrections included explicit sRGB colours and recognizing that a Quartz PDF context with no drawn content writes a blank page, not a zero-page document. `.NoPdfPages` remains covered through screen-state failure handling; no successful native zero-page fixture is claimed.

## 4. Adaptations, rules and questions

### Rendering and ownership

PDFKit replaces PdfRenderer; PDFView is never used. Both native entry points are `@concurrent`, guaranteeing generic-executor work rather than main-actor rendering. Every call opens its own document and keeps the PDFPage/CGPDFPageRef local. Only the immutable CGImage/result returns to the screen. The raster is 8-bit premultiplied sRGB, opaque white, crop box intersected with the media box (crop defaults to media), translated to the origin with intrinsic PDF rotation. PDFium integer page dimensions are matched by truncating the rotated effective box before Float scaling and rounding; drawing fills the entire raster using the fractional effective box. Integer dimensions are checked rather than force-converted. The long edge equals the requested pixels; the other dimension rounds as Kotlin does.

A re-render error for the same page retains its previous image. A failed different page displays the original error/status. Stale/cancelled tasks cannot publish. Render requests wait 180 ms on injected sleep, use `max(page content size) × zoom × displayScale`, and only increase the bucket for the current page; turning resets it to 2200.

### Last-page swipe rule

The pager itself is unchanged and clamps at the last page. PDF tracks an equivalent virtual forward distance for that boundary, limited to one page, using the same yielded horizontal deltas that feed the pager. On release:

1. If absolute logical velocity is **strictly greater than 400 points/s**, velocity wins; only forward velocity commits completion.
2. Otherwise, only a forward distance **strictly greater than half a page** commits completion.
3. Exactly 400 and exactly half a page do not satisfy their strict tests; a high backward velocity cancels even after a long forward drag.
4. It must be an unzoomed, one-pointer, horizontal pager drag that started on the last page. Pinch/multiple pointers and edge-cancelled input never complete.
5. The pager settles without wrapping; after successful settlement the reader calls the same `navigateNext` as the Next button: saves finished, requests the store flush, flushes the tracker and requests completion. An insufficient swipe settles back with no completion.

Actual turns, including swipe/tap, set `userNavigated`; attempts to navigate to the already-current page preserve Kotlin's no-op guard. No ordinary first-open save occurs.

### Landscape axis and top landing

At the shared 8-point touch slop, horizontal wins an equal-axis tie. Axis stays selected until all pointers release. At 1× in landscape, vertical intent is consumed by the existing zoom state because content exceeds the viewport; horizontal intent yields to the pager. A zoomed gesture remains with zoom/pan even at its bounds; it does not turn a page. A second pointer cancels any in-progress pager drag.

Confirmed directly in `ReaderZoomViewportState`: `canPan` depends on `layout.maxOffsets`, not `isZoomed`, and `onPan` clamps to those bounds. No shared zoom-state change was necessary. The PDF phone layout fits the page to width minus 24 points. A separate pan canvas includes the two 12-point end paddings; actual page dimensions still determine raster resolution. Initial landscape/entry from portrait at 1× and every forward/back page turn land at the padded top. Rotation while zoomed retains the shared normalized-position behavior. Taps still use the shared left/middle/right zones at landscape 1×.

### Frame, previews and strings

Only the background ignores safe areas. Page and touch layout occupy the safe content region, inheriting Dynamic Island clearance and landscape side insets from the host. The dock uses the comics arrangement: **70-point thumbnails** plus the existing label/gap row in portrait, no strip view or strip tasks in landscape. A neighbour visible during dragging/settling uses the same cache and 420-pixel render, or its page-number fallback. A current page awaiting its full render may keep that preview; full rendering uses the settled page.

The preview cache is shared between strip and pager so their images are reusable, including in landscape where no strip exists. This expands its lifetime from the Android strip to the PDF screen; it closes on document replacement/disposal and is recreated on reappearance. Image eviction releases ownership instead of recycling mutable Android bitmaps.

Status/failure texts, PDF descriptions, Previous/Next, percentage/position labels and the three zoom accessibility actions are retained verbatim. Preview typography uses the same existing kit mapping as comics (Kotlin labelLarge fallback → kit labelMedium). No SF Symbols, raw controls, settings, panels or third-party dependency were added.

### Preserved Kotlin questions

- `savePdfProgress` defaults `isFinished` to false. An explicit final Next writes finished, but a subsequent ordinary leave persist uses that default, just as the Kotlin code does. This slice does not change it.
- `firstPageShown` persists for the item across a retry, matching Kotlin. A later page-render failure does not bring back the opening layer, though an info failure still takes priority.
- The inherited zoom fling's zero-time first-frame behavior remains unchanged (the slice-49 report already records it). Device feel is not claimed verified.

### iOS-only APIs relied on

This slice introduces **no direct iOS-only API** and needs no new conditional native branch. PDFKit, Core Graphics, Observation, SwiftUI Image/GeometryReader and displayScale build on both supported platforms. The following existing dependencies are already guarded by `#if os(iOS)` and require the reviewer's simulator/phone check with this reader:

| Existing owner | APIs relied on |
|---|---|
| `ReaderTouchSource` | `UIGestureRecognizerRepresentable`, coordinate converter, `UIGestureRecognizer` overrides/delegate/state, `UIScreenEdgePanGestureRecognizer`, `UITouch`, `UIEvent`; physical-window 20-point edge reservation. PDF's production controller does not reserve a second edge inside the safe area. |
| `ReaderDisplayLinkFrameClock` | `CADisplayLink`, timestamps, common-run-loop scheduling/invalidation. |
| `ReaderHost` / `ReaderWindowEffect` | status bar/system overlay and navigation/tab toolbar visibility, `UIViewControllerRepresentable`, `UINavigationController` pop-gesture guard. |

Not checked without a phone: native-branch compilation, Dynamic Island clearance on hardware, real edge Back and cancelled Back, rotation/system orientation policy, pinch/scroll/page-turn feel, VoiceOver actions, physical display scale, frame pacing, memory pressure and large real-world PDF performance. The host/app wiring and simulator build remain the reviewer's responsibility; no delivery to an iPhone is claimed.

### What the design system should now say

The reviewer owns the files outside `ios/`; they were not edited.

- PDF is a single rasterized page in the shared safe-area immersive frame, never a PDFView scroll view.
- Portrait fits the whole page with 12-point padding; landscape fits width, scrolls vertically at 1×, preserves 12-point end padding, and every forward/back turn lands on top.
- The shared 8-point slop selects and locks the landscape axis. The physical leftmost 20 points belong to system Back for drags, while taps there still turn.
- Use the unchanged shared pager and the explicit terminal completion threshold above. Taps/buttons/strip/slider remain available.
- Document the 70-point portrait thumbnails, 0.73 ratio, no landscape strip, 420-pixel previews, shared 64-entry LRU, and pixel resolution buckets driven by display scale.
- Record the existing comics-style fallback typography mapping; no new token was required.

## 5. Commands and final output

All commands ran from `ios/`, through `scripts/kit-test.sh` with `--disable-automatic-resolution`. No package fetch was allowed. Final logs have no compiler warnings, including changed targets. Expected malformed-PDF diagnostics from Core Graphics in the failure-fixture test are runtime diagnostics, not compiler warnings.

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderPDFTests` — exit **0**.

```text
✔ Test "Added: unrepresentable or invalid raster dimensions fail without a Swift integer trap" passed after 0.198 seconds.
✔ Test "Added: PDFKit page count, bucket pixels, aspect, rotation and centre colours" passed after 0.221 seconds.
✔ Suite AddedPdfRenderingTest passed after 0.222 seconds.
✔ Test run with 31 tests in 5 suites passed after 0.222 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests` — exit **0**.

```text
✔ Test fixRound1EmptyOpeningDoesNotRecordSession() passed after 0.230 seconds.
✔ Test fixRound1DelayedOpeningStartsSessionWhenPagesArrive() passed after 0.260 seconds.
✔ Suite FixRound1ComicsScreensTest passed after 0.261 seconds.
✔ Test run with 206 tests in 29 suites passed after 0.261 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests` — exit **0**.

```text
✔ Test "Added: shared pager settles back below halfway and forward above halfway" passed after 0.649 seconds.
✔ Test "Added: shared pager flings at most one page even after a huge drag" passed after 0.649 seconds.
✔ Suite ReaderPagerStateTest passed after 0.651 seconds.
✔ Test run with 114 tests in 21 suites passed after 0.652 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests` — exit **0**.

```text
◇ Test nativeNavigationFrame() started.
✔ Test nativeNavigationFrame() passed after 0.028 seconds.
✔ Suite ComponentRenderTest passed after 3.492 seconds.
✔ Test run with 125 tests in 19 suites passed after 3.493 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution` — exit **1**, solely the documented sandbox failure. **18 target runs, 1649 registered tests, 281 suites, 10 existing skips.** Seventeen targets pass. The sole failed expectation is `LibraryPreferencesAdditionsTest.swift:66`, `startup.commit(StartupPreferencesEdit(...))`, because `UserDefaults.synchronize()` returns false in the sandbox. No change was made to that test or production preferences code.

```text
✘ Test "Added: startup batch applies changes in order and preserves unrelated values" recorded an issue at LibraryPreferencesAdditionsTest.swift:66:5: Expectation failed: startup.commit(StartupPreferencesEdit([
✘ Test "Added: startup batch applies changes in order and preserves unrelated values" failed after 0.038 seconds with 1 issue.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.018 seconds.
✔ Suite SourceContractsAddedTest passed after 0.018 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.019 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

Read-only checks included `git status --short`, `git diff --check`, the exact normalized pager-file comparison, scoped Kotlin/Swift/report/design reads, local CoreGraphics SDK header inspection, and final-log warning/error scans. `rg` is unavailable; scoped Python/find/grep were used. Logs are `/tmp/yabai51-pdf-final.log`, `/tmp/yabai51-comics.log`, `/tmp/yabai51-core.log`, `/tmp/yabai51-ui-final.log` and `/tmp/yabai51-full-final.log`.

## 6. What `../IOS_PORT_PLAN.md` should now say

Mark slice 51 **implemented, awaiting review and simulator/phone validation**. Record the new PDF-only immersive factory, observable document/render/session effects, per-render PDFKit ownership, sRGB pixel buckets, preserved restore/save/failure semantics, and the two selected iPhone additions. Record the unchanged pager move into reader-core with the comics alias and the scope alias; no existing public member was widened.

Record **3/3 Kotlin tests ported, 28 added PDF tests, 4 added core pager tests; PDF 31, comics 206, core 114, UI 125**. Record the full offline run's 1649 registered tests and the single known sandbox preference-commit failure, with the 10 existing native/opt-in skips. Do not mark the full run green or the iPhone parity checklist verified. Retain the native API/device checks and design-system follow-ups above, plus the preserved Kotlin finished-save/fling questions.


## Fix round 1

All four review findings are fixed. Four permanent regression tests were added in
`YabaiKit/Tests/FeatureReaderPDFTests/FixRound1PdfTest.swift`, each named `Fix round 1: …`.
All four were executed and failed before any production change. Each then passed after its
fix; the final PDF, comics and reader-core suites pass with no compiler warnings and automatic
dependency resolution disabled throughout. Nothing was fetched.

### Findings, regressions and fixes

1. **P2 — Crop box.** Test: `Fix round 1: crop intersected with media sizes and draws only the cropped page`
   (`cropBox`). Before: the review fixture (media 600×800, crop 100,200,400,400) rendered
   1650×2200 and included red outside the crop. After: 2200×2200, green corner/centre pixels,
   zero red pixels across the entire raster. Geometry and the drawing transform now both use
   crop ∩ media, translated to the origin with the existing intrinsic rotation. The test also
   exercises 0/90/180/270 degrees and a crop extending beyond the media box (effective 500×600).
   The renderer comment and this report's media-box claims have been corrected.
2. **P2 — Count shrink is not navigation.** Test: `Fix round 1: count shrink is display clamping, not user navigation`
   (`countShrink`). Before: restoring page 5 of 6, then installing 3 pages changed the remembered
   index to 2, set `userNavigated`, and saved without a gesture. After: remembered index stays 5,
   displayed index is 2, progress is 1, and no navigation or write occurs. `safePageIndex` now
   supplies display labels, selected previews, active full-page rendering and viewport geometry.
   Same-safe-page render failure retains its successful image. Growth back to 6 pages displays
   remembered page 5 again. PDF no longer binds every pager `onSettled` to navigation: only the
   touch controller's successfully completed user drag commits a changed settled page; programmatic
   synchronization and cancellation do not. Count/document changes cancel pending touch settlement.
   The regression also verifies cancellation, shrink/grow restoration and a real backward swipe
   saving page 4 exactly once. `ReaderPagerState` is unchanged.
3. **P2 — Count changes rerun saving.** Test: `Fix round 1: a new count reruns guarded saving after restore`
   (`countGrowth`). Before: restore with 4 pages, navigate to page 1, install 8 pages; the sole save
   stayed at 0.5 and count 4 while display progress became 0.25. After: the second save has page 1,
   percent 0.25 and page count 8. `installInfo` runs `persist()` after checking restore when count or
   restore completion changes. The restore helper suppresses its own save on that path to avoid
   duplicate writes, while hydration-driven restore still saves through its original path and guards.
   The test store now records the page-count argument as well as progress snapshots. The shrink
   regression verifies the no-user-navigation guard still prevents a count-triggered write.
4. **P3 — Short-edge rounding.** Test: `Fix round 1: fractional page sizes truncate before Float raster rounding`
   (`shortEdgeRounding`). Before: fractional A4 595.276×841.89 at 4096 rendered 2896×4096.
   After: truncate the rotated effective dimensions to checked Int32 values (595×841), scale in
   Float and round, producing 2898×4096. The test also checks 90-degree rotation (4096×2898).
   The drawing transform retains the fractional dimensions and fills the full raster; corner
   pixels verify it does not leave an unpainted strip.

### Files changed in this round

- `YabaiKit/Sources/FeatureReaderPDF/PdfReaderEntry.swift`: effective crop and raster calculation.
- `YabaiKit/Sources/FeatureReaderPDF/PdfReaderScreenState.swift`: safe display index, count synchronization,
  restore/save triggers and safe-page render handling.
- `YabaiKit/Sources/FeatureReaderPDF/PdfReaderTouchController.swift`: user-drag navigation ownership.
- `YabaiKit/Sources/FeatureReaderPDF/PdfReaderEntry+Views.swift`: clamped indicator and active viewport page.
- `YabaiKit/Sources/FeatureReaderPDF/PdfReaderChrome+Views.swift`: clamped dock label and preview selection.
- `YabaiKit/Tests/FeatureReaderPDFTests/FixRound1PdfTest.swift`: new four-test regression suite.
- `YabaiKit/Tests/FeatureReaderPDFTests/PdfTestSupport.swift`: capture save page counts.
- `reviews/reader-pdf-swift.md`: corrected renderer claims and this section.

Before/after SHA-256 checks confirm all other existing Swift source/test files, `Package.swift` and
`reviews/reader-pdf.md` are unchanged. No shared pager/comics changes, dependencies, Android changes,
signing changes, commits or branches. No new iOS-only API.

### Kotlin coverage, test accounting and limits

The fixes cover `PdfReaderEntry.kt` (rendering, remembered/safe index, restore and save effects) and
its `PdfReaderChrome.kt` display binding. All three Kotlin source files and `PdfZoomLayoutTest.kt`
were read; no additional Kotlin behavior was intentionally omitted. `PdfReaderFactory.kt` needs no
change. The original **3/3 Kotlin tests remain faithful; 0 weakened, missing or skipped**. This round
adds **4 tests**, retaining all 28 earlier additions: **35 PDF tests in 6 suites**. Comics remains
206 tests and reader-core 114, with their existing native-only skips. No new deviations or questions.

The regression fixtures are native test-built PDFs, and expected values come from the supplied
review/brief and Kotlin calculation. No Android/Kotlin execution, simulator build, phone validation,
full-package or YabaiUI run is claimed for this fix round. Earlier reported limitations and Kotlin
questions remain as recorded above.

### Commands and final output

Every test command used `scripts/kit-test.sh --disable-automatic-resolution`. Logs are
`/tmp/slice51-fix1-*.log`. The initial failing run was intentional, exit **1**:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1PdfTest
✘ Suite FixRound1PdfTest failed after 8.244 seconds with 43 issues.
✘ Test run with 4 tests in 1 suite failed after 8.244 seconds with 43 issues.
Note: Some test targets reported failures:
  - FeatureReaderPDFTests (Swift Testing)
```

Individual post-fix checks, each exit **0**:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1PdfTest.cropBox
✔ Test run with 1 test in 1 suite passed after 6.856 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1PdfTest.countShrink
✔ Test run with 1 test in 1 suite passed after 0.008 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1PdfTest.countGrowth
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
```

After the final save-effect arrangement and rounding fix, all four regressions passed, exit **0**:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1PdfTest
✔ Test "Fix round 1: fractional page sizes truncate before Float raster rounding" passed after 0.190 seconds.
✔ Test "Fix round 1: crop intersected with media sizes and draws only the cropped page" passed after 6.052 seconds.
✔ Suite FixRound1PdfTest passed after 6.053 seconds.
✔ Test run with 4 tests in 1 suite passed after 6.053 seconds.
```

Required final commands, all exit **0**, no compiler warnings:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderPDFTests
✔ Test "Fix round 1: crop intersected with media sizes and draws only the cropped page" passed after 6.001 seconds.
✔ Suite FixRound1PdfTest passed after 6.002 seconds.
✔ Test run with 35 tests in 6 suites passed after 6.002 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test fixRound1DelayedOpeningStartsSessionWhenPagesArrive() passed after 0.372 seconds.
✔ Suite FixRound1ComicsScreensTest passed after 0.373 seconds.
✔ Test run with 206 tests in 29 suites passed after 0.373 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Test "Added: shared pager flings at most one page even after a huge drag" passed after 0.983 seconds.
✔ Suite ReaderPagerStateTest passed after 0.984 seconds.
✔ Test run with 114 tests in 21 suites passed after 0.984 seconds.
```

`git diff --check` exits **0**, no output. Scoped source/report reads, source/test hash comparisons,
and log warning scans also completed. Expected native diagnostics from existing malformed-PDF tests
are unchanged; there are no compiler warnings in any fix-round test log.

### What the port plan should now say

Slice 51's **four review findings are fixed in round 1**, each reproduced before its fix and then
passing. Record PDF **35**, comics **206**, reader-core **114**, all required offline suites passing
without compiler warnings; 3/3 original Kotlin tests retained plus four fix-round regressions.
Keep simulator/phone validation and the earlier full-suite/UI limitations pending. Do not mark the
phone parity checklist complete. `../IOS_PORT_PLAN.md` and the design system were not edited.
