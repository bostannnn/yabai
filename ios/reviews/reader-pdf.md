# Slice 51 review — FeatureReaderPDF

Four findings: three P2 and one P3. No production source or existing test was changed. The scratch tests were executed in `YabaiKit/Tests/FeatureReaderPDFTests/ReviewScratchTest.swift` and deleted afterwards.

Paths below are relative to `ios/`. Kotlin `pdf/` means `../feature/reader-pdf/src/main/java/com/example/unifiedreader/feature/reader/pdf/`; Kotlin `core/` means the corresponding `../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/` directory. Swift `PDF/` means `YabaiKit/Sources/FeatureReaderPDF/`.

## Findings

### 1. P2 — The renderer displays the media box instead of the cropped page

- **Kotlin:** `pdf/PdfReaderEntry.kt:613–621`, using `PdfRenderer.Page` dimensions and its default display transform.
- **Swift:** `PDF/PdfReaderEntry.swift:87–95,103–105`, explicitly selecting `.mediaBox` for both dimensions and drawing transform.
- **Input:** a valid page with media box `(0,0,600,800)` and crop box `(100,200,400,400)`, green content within the crop, red content outside it; requested long edge 2200. Cropped scans and PDFs exported with trimmed margins are ordinary examples of unequal boxes.
- **Kotlin result:** a square 2200×2200 image showing the cropped green page. PDFium determines the displayed page bounds from the crop box intersected with the media box; its page matrix translates those bounds to the origin. See the [PDFium page implementation](https://pdfium.googlesource.com/pdfium/+/fbe978d91f39b39fd0e5b44b1aaedbe621a4c938/core/fpdfapi/page/cpdf_page.cpp).
- **Swift result:** 1650×2200, including the red material outside the crop; the scratch test's corner pixel was `[255,38,0,255]`. Both page shape and displayed content differ. The same renderer supplies thumbnails.
- **Evidence:** **ran** `cropBoxIsTheDisplayedPage`; both crop-size and corner-color assertions failed. The test generated the PDF through Core Graphics and verified the stored crop box with PDFKit. Android's result is derived from the Kotlin and native renderer source, not an Android execution.

Use the effective displayed box for geometry and drawing; merely changing the output dimensions would still leave the wrong content/translation.

### 2. P2 — A page-count shrink becomes a user navigation and overwrites restored progress

- **Kotlin:** `pdf/PdfReaderEntry.kt:145–166,219–232,291,298–305,685–689`. Only actual navigation sets `userNavigated`; the safe display index is clamped separately.
- **Swift:** `PDF/PdfReaderScreenState.swift:69,102–108,148–155`; `YabaiKit/Sources/FeatureReaderCore/ReaderPagerState.swift:41–43,74–81`.
- **Input:** restore saved zero-based page 5 in a six-page document, make no navigation, then install a new page count of 3 for the same document. This tests the requested under-reader page-count transition through the observable state, rather than a phone reload UI.
- **Kotlin result:** `userNavigated` remains false and no progress is saved. Its safe display index becomes 2; its remembered index remains 5.
- **Swift result:** `syncPageCount(3)` calls `scrollToPage(2)`, which calls `onSettled`, wired directly to `navigateToPage`. The screen changes its index to 2, sets `userNavigated = true`, and writes page 2 at 100%, despite no user navigation. For a remote item that write would be DIRTY.
- **Evidence:** **ran** `countShrinkIsNotUserNavigation`; both assertions failed. Observed `index=2, navigated=true, writes=1`, versus zero writes before the count change. Kotlin's effect trace was checked by reading.

The pager's unchanged callback behavior needs to be distinguished from user navigation by its new PDF owner. Do not change the shared pager's behavior to fix this binding.

### 3. P2 — A page-count increase does not run the progress-saving effect

- **Kotlin:** `pdf/PdfReaderEntry.kt:219–232,656–682`: `pageCount` is an explicit key of the progress-save effect.
- **Swift:** `PDF/PdfReaderScreenState.swift:102–108,115–116,165–167`: installing info only attempts restore; after the first restore that method returns before `persist()`.
- **Input:** finish restore with four pages, navigate to zero-based page 1, then install an eight-page count for the same document while keeping the page selected. As in finding 2, this is a directly driven count transition.
- **Kotlin result:** saves again with page 1, percent 0.25, and page count 8.
- **Swift result:** the displayed progress becomes 0.25, but the store still has the preceding 0.5; only one write has occurred. It stays stale until another navigation or leave calls `persist()`.
- **Evidence:** **ran** `countGrowthPersistsNewPercent`; the 0.25 saved-percent assertion failed. Observed `writes=1, saved=Optional(0.5), screen=0.25`. Kotlin's keyed effect was checked by reading.

Keep the save effect's page-count trigger independently of the one-shot restore guard.

### 4. P3 — Fractional page dimensions change the short-edge rounding

- **Kotlin:** `pdf/PdfReaderEntry.kt:614–617`, scales integer `PdfRenderer.Page.width/height` using Float and then rounds the bitmap dimensions.
- **Swift:** `PDF/PdfReaderEntry.swift:90–95`, scales the fractional Core Graphics box dimensions directly using CGFloat.
- **Input:** a normal A4-size PDF media box of 595.276×841.89 points, requested long edge 4096.
- **Kotlin result:** page dimensions 595×841 points produce a 2898×4096 bitmap. Android's native [Page::Width/Height](https://android.googlesource.com/platform/packages/providers/MediaProvider/+/refs/heads/main/pdf/framework/libs/pdfClient/page.cc) return PDFium's dimensions as integers, truncating the fractional part before Kotlin's calculation.
- **Swift result:** 2896×4096. The long edge is correct, but the short edge differs by two pixels.
- **Evidence:** **ran** `fractionalA4RoundsLikeAndroidPageIntegers`; the width assertion failed. The test generated the fractional-size PDF and rendered it with the production Swift renderer; the expected dimension used the Kotlin Float calculation with the native integer page sizes. No Android execution is claimed.

This is a small parity discrepancy, independent of the crop-box issue: the fixture has no distinct crop box.

## Test accounting

`feature:reader-pdf` has **3 Kotlin tests**, all in `PdfZoomLayoutTest.kt`, and no instrumentation tests. All **3 are faithfully ported**, with the same names, inputs and assertions; **0 adapted, 0 weakened, 0 missing, 0 skipped**:

- `page layout fits inside padded viewport`
- `invalid page layout remains unavailable`
- `render resolution increases in bounded buckets`

The submitted PDF target also contains **28 added tests**, for **31 total**. The pager move adds **4 core tests**. Existing comics tests were not changed by the implementation or this review.

This review temporarily added six tests. Four reproduced the findings above (six failed assertions). Two additional pointer tests passed: landscape horizontal lock despite subsequent vertical motion, vertical lock/clamping despite subsequent horizontal motion, top landing after a swipe, zoomed pan without paging, below-threshold terminal swipe versus committed terminal swipe, edge drag yield and edge tap navigation. Both ran the actual touch controller and pager with the injected frame clock. All six were deleted; none became a permanent test.

## Other checks and limits

- Read all three Kotlin PDF source files, all Kotlin PDF tests, all new Swift PDF files/tests, the shared frame/gesture/document/lifecycle/tracker paths they use, the previous pager, both prior slice reports, the relevant plan decisions, layout rules and reader parity sections 1 and 3.
- Restore hydration/count guards, PAGE-only restoration, finished/StartFromBeginning behavior, same-page no-op navigation, save percent/sync state, final Next's immediate save/flush/completion order, leave order, opening-status precedence, retry's provider call, render debounce/grow-only/reset and failed same-page re-render retention match on the inspected ordinary paths. The original tests exercise these paths; the page-count exceptions are above.
- `firstPageShown` intentionally remains true across document replacement/retry for the same item, as Kotlin does. Document replacement resets the index, restore/navigation flags, render bucket and preview owner. Async inspection/render publication checks document/render keys and cancellation. The preserved Kotlin leave write can clear a previously written finished flag; it is not reported as a new port defect.
- The pager is **byte-for-byte identical** to `git show HEAD:ios/YabaiKit/Sources/FeatureReaderComics/ComicPagerState.swift` after removing `import FeatureReaderCore` and renaming `ComicPagerState` to `ReaderPagerState`. The comics file contains the requested alias. Other existing slice 49/50 source files are unchanged. `ReaderTaskScope` is an alias, not a new task implementation.
- Factory format/chrome, title/primary author, Previous availability, dock labels/slider mapping, hidden-chrome page pill, portrait-only strip, 70-point thumbnails, 420-pixel preview requests, 0.73 width ratio, 64-entry LRU, selected ring, fallback and verbatim strings were checked in source. The 70 points refers to the thumbnail; the strip also includes its labels/gap, as in comics/Kotlin.
- Rendering uses per-call local PDFDocument/PDFPage objects in `@concurrent` functions; only immutable image/results return to the main actor. No unsafe PDFKit object sharing was found. Existing native tests cover ordinary pixel buckets, white fill, a 90-degree rotation, colors, missing/corrupt/locked files and cancellation. Geometry exceptions are above.
- Production dependencies are exactly YabaiUI, CoreModel, FeatureReaderCore and FeatureReaderPreferences. Package changes are limited to the requested product/target/test target. No SF Symbols, prohibited control/presentation, force unwrap, `try!`, `fatalError`, precondition or unchecked Sendable was found in the changed production files. UI rule tests automatically include the new target.
- No direct new iOS-only API was added. Existing UIKit touch, display-link and host navigation/system-bar adapters remain under their existing `#if os(iOS)` guards.

**Not checked:** Android execution or Kotlin-generated fixtures; simulator build; device layout/feel/animation timing, native edge-pop arbitration, Dynamic Island clearance, VoiceOver behavior, real scene transitions, memory/performance on large PDFs. No screenshot/layout-by-eye judgment was made. No native zero-page PDF fixture was executed. The count-transition findings use injected `installInfo` updates, not a demonstrated automatic same-URL reload in the current SwiftUI screen. End-to-end SwiftUI task coalescing on retry and in-place parameter changes was not exercised. The full package suite was not run; the documented CoreCommon synchronization sandbox failure is not a result of this review.

## Commands and results

All test commands used the repository script and `--disable-automatic-resolution`; no dependency fetch was permitted. Read-only checks included `git status --short`, `git diff HEAD`, the original pager via `git show`, scoped source reads and before/after hashes of Package.swift, sources and existing tests. The hashes were unchanged; no scratch file remains.

`scripts/kit-test.sh --disable-automatic-resolution --filter ReviewScratchTest` — exit 1, expected reproductions:

```text
REVIEW crop raster=1650x2200, corner=[255, 38, 0, 255]
REVIEW count-growth writes=1, saved=Optional(0.5), screen=0.25
REVIEW count-shrink index=2, navigated=true, writes=1
REVIEW fractional A4 raster=2896x4096, Kotlin integer-page width=2898
✘ Suite ReviewScratchTest failed after 0.216 seconds with 6 issues.
✘ Test run with 4 tests in 1 suite failed after 0.216 seconds with 6 issues.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter 'ReviewScratchTest.pointer'` — exit 0:

```text
✔ Test pointerLandscapeAndZoomControls() passed after 0.026 seconds.
✔ Test pointerTerminalAndEdgeControls() passed after 0.052 seconds.
✔ Suite ReviewScratchTest passed after 0.052 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.053 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter 'FeatureReaderCoreTests|YabaiUITests'` — exit 1. Core passed (114 tests, two existing Metal-device skips); UI had one failure in unchanged `PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance`, at line 142, its animation-width assertion after a fixed wait:

```text
✘ Test run with 125 tests in 19 suites failed after 10.498 seconds with 1 issue.
✔ Test run with 114 tests in 21 suites passed after 5.267 seconds.
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)
```

Rechecked that failure and all three source-rule suites with `scripts/kit-test.sh --disable-automatic-resolution --filter 'PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'` — exit 0:

```text
✔ Test anchoredCardStartsItsOwnEntrance() passed after 0.674 seconds.
✔ Suite FeatureMaterialImportRuleTest passed after 0.725 seconds.
✔ Suite DesignSystemRuleTest passed after 0.775 seconds.
✔ Test run with 10 tests in 4 suites passed after 0.775 seconds.
```

The failed full UI run remains recorded; a passing isolated rerun does not make that run green. No changed source is implicated by the failure, and no UI test was edited.

After deleting the scratch file, ran the two required final target commands:

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderPDFTests` — exit 0:

```text
✔ Test "Added: cancelled render propagates cancellation" passed after 1.399 seconds.
✔ Test "Added: unrepresentable or invalid raster dimensions fail without a Swift integer trap" passed after 1.403 seconds.
✔ Test "Added: PDFKit page count, bucket pixels, aspect, rotation and centre colours" passed after 1.437 seconds.
✔ Suite AddedPdfRenderingTest passed after 1.438 seconds.
✔ Test run with 31 tests in 5 suites passed after 1.439 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests` — exit 0, with its two existing native-only skips:

```text
✔ Test "Added: fast short fling turns one page, never two" passed after 0.889 seconds.
✔ Suite AddedComicsScreensTest passed after 0.890 seconds.
✔ Test "added: finished loads leave no load bookkeeping after pruning and clear" passed after 0.904 seconds.
✔ Suite ComicPageCurlCompositeCacheTest passed after 0.905 seconds.
✔ Test run with 206 tests in 29 suites passed after 0.905 seconds.
```

No compiler warnings appeared in the review logs. The malformed-PDF tests emit expected native parser diagnostics.

Logs: `/tmp/slice51-review-scratch.log`, `/tmp/slice51-review-pointer.log`, `/tmp/slice51-review-core-ui.log`, `/tmp/slice51-review-ui-recheck.log`, `/tmp/slice51-review-pdf-final.log`, `/tmp/slice51-review-comics-final.log`.

## Handoff

1. **Files created/changed by this review:** only `reviews/reader-pdf.md`. Temporary scratch tests were deleted; sources and existing tests remain unchanged.
2. **Kotlin coverage:** PdfReaderEntry.kt, PdfReaderChrome.kt, PdfReaderFactory.kt and PdfZoomLayoutTest.kt reviewed in full; none of the PDF module was deliberately left out. Relevant shared frame code was inspected, not independently re-reviewed in full.
3. **Tests:** 3/3 Kotlin tests faithful, 0 adapted/weakened/missing; 28 implementation-added PDF tests and 4 implementation-added core pager tests. Six temporary review tests executed and removed; results above.
4. **Deviations/questions:** four findings above. The approved swipe and landscape additions are not parity defects. The current media-box comment/report claim should be corrected along with the renderer.
5. **Commands:** offline script invocations and final lines above; retain the UI timing failure/recheck distinction.
6. **Plan:** `../IOS_PORT_PLAN.md` should say slice 51 is reviewed with four findings awaiting fixes, not complete. Record the unchanged pager move, 3/3 faithful Kotlin tests, and native/device checks still pending. Do not tick phone parity or record a fully green UI/package run. No plan or design-system file was edited.
