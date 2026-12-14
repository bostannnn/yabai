# Slice 74 · Phone walkthrough 2, reader findings 1, 2 and 5

## 1. Files

Paths are relative to ios/. Swift sources and kit tests are under YabaiKit/Sources and YabaiKit/Tests.

- YabaiKit/Package.swift links the existing FeatureReaderPDF target to YabaiAppTests. YabaiApp/{SyntheticLibrarySeeder,SyntheticReaderBooks}.swift and YabaiAppTests/SyntheticLibrarySeederTests.swift extend the guarded local seed.
- FeatureReaderPDF/{PdfReaderScreenState,PdfReaderEntry+Views}.swift and new FeatureReaderPDFTests/PdfPortraitOpenTests.swift cover the first fit and tap routing.
- FeatureReaderEPUB/{EpubNavigatorSurface+Readium,EpubReaderScreenState,EpubReaderScreenEffects,EpubReaderEntry+Views,EpubReaderChrome+Views}.swift, new EpubPagination.swift, FeatureReaderEPUBTests/EpubScreenTestSupport.swift and new EpubPaginationTests.swift cover pagination, navigation and accessibility.
- FeatureReaderCore/{ImmersiveReaderOverlay+Views,ReaderChrome}.swift and FeatureReaderCoreTests/ReaderAccessibilityTests.swift cover the common reader controls. Comics uses these directly.
- New YabaiUITests/W12ReaderFixesTests.swift and this report. No changes to the Xcode project, signing, AppCore, FeatureLibrary, sheets, panel components, library chip, Android, design system or plan.

## 2. Kotlin comparison and findings

Line references for the old Swift behavior refer to the slice base.

### 1 · PDF portrait

PdfReaderEntry+Views.swift 69–74 measures on geometry changes, including the initial layout. If that happens before the image arrives, PdfReaderScreenState.swift 189–197 fits a missing bitmap. PdfReaderEntry.swift 39 correctly returns .Empty, which also has a zero viewport. The bug was feeding that derived zero size back to configureViewport at PdfReaderScreenState.swift 157 for every render. It overwrote pager.width, left the actual bitmap frame at zero inside the full-size accessibility region, prevented the resolution task from starting and gave tap classification a width of zero. Rotation supplied another measurement. Neither stale landscape pan nor a missing zoom object was required.

PdfReaderScreenState.swift 160, 193 and 222 now retain the measurement independently and use it for both fitting and touch width. PdfReaderEntry.kt 390–430 measures the box separately, fits the bitmap to it and taps against the box width. Lines 506–519 center and transform the fitted image. PdfReaderChrome.kt supplies independent previews. The iPhone still uses the shared pager, phone landscape fit and 12-point padding.

A zero width maps every delivered tap to Middle (ReaderTapSide.swift 9). That explains a failed side turn. It does not by itself explain the phone's missing centre tap. W11 also taps the centre again inside pageValue if Back disappears. UIKit delivery remains a device question.

### 2 · EPUB page and saved place

ReadiumEpubNavigatorHost.kt 201–207 and 274–332 uses one PaginationListener callback with a locator, page index and count. It cancels obsolete end checks and tests a blank column only on the last spread. Padding runs on page load. EpubReaderEntry.kt 495–550 takes the position from that locator, then reading order, then resource page. It adds the reading-order index, locks the first restore without saving it, and saves after user movement, except at notes. Lines 272–300 flush that same place on exit. EpubPageNumbers.kt, EpubProgressLabels.kt, EpubReaderProgressFlush.kt and EpubRestoredLocator.kt are already mirrored. A saved CFI keeps its continuous resource progression. The displayed integer alone cannot restore the page.

On iOS the host observes the driver's stream. EpubNavigatorSurface+Readium.swift 98–122 used to take one callback's locator, mutate padding and text scale, then query the current WebView separately for its page. Cancellation only superseded work if another locator arrived in time. EpubReaderScreenState.swift accepted every event, including a resource start, for the slider, save and curl readiness. EpubNavigatorSurface+Readium.swift 126–154 and 190–238 installs the style at document end, including preloads, and observes both the viewport and locator. The driver tracks loaded WebViews weakly and refreshes them together when font scale or orientation changes. A revision check covers a change during loading. See EPUBNavigatorViewModel.swift 212–238 for preferences that leave existing spreads loaded. It reads them together on the main actor. EpubPagination.swift 12–42 uses the width of the reported range for one paginated screen. It ignores unmeasured ranges, duplicate events and an early start on a backward chapter crossing or mid-resource restore. Explicit jumps are separate from sequential turns. The rendered screen index is available separately in the accessibility tree. The slider still speaks the publication position.

Pinned Readium Swift 3.11.1, revision 9a8c094b72245fd27043c9d298005e5c78b32a01, under YabaiKit/.build/checkouts/swift-toolkit/Sources/Navigator/

- EPUB/EPUBNavigatorViewController.swift 139–145, 681–725 assigns currentLocation and viewport together while idle. The viewport and locator notifications are independently deduplicated. A real first screen can have the same locator as the initial 0…0 range.
- EPUB/EPUBReflowableSpreadView.swift 137–165, 229–248, 293–335 and 375–412 supplies the placeholder, delays the initial scroll, prioritizes highlighted text and fragments over progression, then coalesces scroll changes for 0.3 s. EPUB/Scripts/src/utils.js 92–130, 181–205 and 279–294 computes the range from scrollX and innerWidth divided by scrollWidth and snaps a restored progression to a window.
- EPUB/EPUBViewportAndLocationCalculator.swift 40–114 derives the locator from the leading edge and uses ceil(progression × (position count − 1)). Positions come from archive byte lengths, typically 1 KiB each (Streamer/Parser/EPUB/Services/EPUBPositionsService.swift 34–56). Consecutive screens may repeat a number or skip an integer.
- EPUB/EPUBReflowableSpreadView.swift 168–219 moves a window within a resource. EPUB/EPUBNavigatorViewController.swift 512–542 and Toolkit/PaginationView.swift 214–248, 327–390 and 460–478 use the next resource's start or the previous one's end for taps and native swipes. The move can return before asynchronous loading finishes.
- ReadiumEpubNavigatorHost.kt 359–381 and EpubTapAction.kt dispatch slides immediately and use a mutex for curls (reader-core/curl/PageCurlDragGesture.kt 149–159). The iOS slide path drops overlap, matching the native moving-state rejection in EPUBNavigatorViewController.swift 185–214. Android's host has no slide queue. Its toolkit internals were not run. Curls queue in order on the shared tap/drag turner. EpubPageCurlLayer.kt 113–152 and 236–263 waits for a new page and paint within two seconds, restoring the origin on cancellation. The Swift deadline and following frame are unchanged.

### 5 · VoiceOver order

ImmersiveReaderOverlay+Views.swift 74–79 placed content before the visual overlay. Drawing order alone did not establish reading order. ReaderChrome.swift 48–63 used a separate title stack and actions, and the frame and dock each grouped their descendants. ReaderChrome.swift 62–70 and 136 and ImmersiveReaderOverlay+Views.swift 41–45 and 82 establish the new priorities. The title now combines both lines. The top bar groups Back, title and actions in priority order. The dock button, page group and slider can now be ordered independently under the reader. Layout and hit regions are unchanged. Compared ReaderChrome.kt, ImmersiveReaderOverlay.kt, EpubReaderChrome.kt 55/65, ComicsReaderChrome.kt 85/111 and PdfReaderChrome.kt 88/94. The settings labels remain “Reader preferences” and “Reading settings”.

Off-screen chapter text remains accessible. EPUB/EPUBNavigatorViewModel.swift 411–428 forces scrolling when VoiceOver runs. Hiding the WebView, or marking nodes outside today's rectangle aria-hidden, risks losing continuous reading, links and paragraphs spanning screen edges. No DOM filtering was introduced. The actual focus sequence needs iOS verification.

## 3. Tests and evidence

This is a fixes slice. The existing Kotlin reference modules have 3 PDF, 110 EPUB, 52 core and 133 comics unit tests, plus 6 EPUB and 30 comics instrumentation tests. No new Kotlin files or tests were assigned for porting, so zero new ports and zero skipped ports. The synthetic launch path is iOS-only. I did not rerun Android tests or audit the entire historical port count.

- PDF adds one regression with real PDF inspection, rendering and SwiftUI ImageRenderer at 440 × 860. It measures before a document exists, checks the fit, pager and pan, sends right, centre and left down/up pairs through PdfReaderTouchController, checks the page and bar state, then samples the red centre pixel. The taps precede ImageRenderer because mounting another view can supply a fresh measurement.
- EPUB adds five test functions, including both tap and swipe arguments. The fake navigator feeds chapter starts and ends, duplicates, empty viewports, an explicit chapter jump, a mid-resource reopen, a curl waiting for the actual last screen, an overlapping slide and serialized curls. The swipe case supplies the navigator events a native swipe should produce. It cannot reproduce UIKit gestures. The fake checks exact saved locator JSON as well as the displayed position.
- Core adds one test for the common priorities and combined title identifier. Comics consumes the same components. The Mac can inspect the SwiftUI modifiers but cannot establish focus order.
- App tests extend the existing seed, interruption and relaunch cases. The tests check that the app imports Channel Markers.pdf into Documents, keeps Signal Flags first, opens the PDF at index 0 and renders Letter, tall and landscape pages through FeatureReaderPDF. There are 30 numbered pages, tall on 2, 12 and 22, landscape on 3 and 23.
- W12 adds three simulator cases. Each logs MEASURE lines. The first retains the portrait screenshot through WalkSupport.attachScreen. The second checks chapter, screen, count and the publication label on reciprocal taps and swipes, full boundary round trips, quick bursts and a reopen away from the original place. The third inspects the order of the reader root's descendants, including the slider after the page.

## 4. Deviations, assumptions and questions

- The first seed attempt with a PAGE bookmark at index zero failed the In progress check. LibrarySupport.swift 72–74 classifies page 1 as “Just started” and LibraryShelvesStateComputer.swift 53–58 excludes it. The seed uses a PERCENT locator at 1/30. initialPdfPageIndex starts that locator at zero. After a reader turn the regular PAGE saves take over. Returning to page 1 then removes the PDF from the shelf, so W12 also looks in All books on a repeat run. No library behavior changed.
- Finding 1 is a concrete Swift state bug. The relationship to the phone's missing centre tap is an inference. The Mac can exercise the controller after delivery. W12 must check the actual gesture region and screenshot, including the tall and landscape pages in portrait.
- Finding 2 is based on reading the pinned Swift implementation and modelling its events. The original book and live delegate sequence were unavailable. For paginated reflowable resources the filter expects a measured range after the placeholder, a last screen on entry from the next chapter and a first screen in the other direction. It assumes the same font and window on reopen. A changed layout can legitimately repaginate. The native slide rejection window and the Android host's direct dispatch are the basis for dropping overlapping slides. The Android SDK's internal timing is unverified.
- Finding 5 is based on SwiftUI hierarchy and sort priorities. Actual VoiceOver traversal, especially across a UIKit container, is unverified. The EPUB overlay identifier now marks its grouped top bar. The dynamic page identifier records zero-based resource and window indices plus window count, independent of spoken labels. No changes to the title strings or button labels.
- W12 assumes an erased simulator app for the first seed, Local selected, English labels, portrait iPhone, default single-page slide, unchanged typography, VoiceOver off for the paginated checks, a visible in-progress shelf and space to reach its first three covers. The synchronized YabaiUITests group is already in the UI target (project.pbxproj 31–34 and 133). Launch with -YabaiSeedSyntheticLibrary 20000. Old installations deliberately do not backfill the PDF. The EPUB oracle assumes the eight equal-size uncompressed seed chapters and Readium 3.11.1's position formula. XCTest adds input and idle overhead to each 0.2 s inter-gesture pause. Bursts check movement and return after settling, without assuming three accepted inputs. The order test inspects the accessibility tree. A spoken walkthrough with VoiceOver enabled and a rotation on the original book are still needed.
- iOS-only paths not run here include SwiftUI's UIGestureRecognizerRepresentable and coordinate converter, UIKit touch phases, edge-pan arbitration and safe-area geometry, UIViewControllerRepresentable, ReadiumNavigator's EPUBNavigatorViewController, settings, viewport, location and user-script delegate callbacks, go/forward/backward, native swipes and spread preloading, WebKit WKUserContentController, WKUserScript at document end, WKScriptMessage frameInfo and webView, WKWebView JavaScript, UIKit snapshots with UIGraphicsImageRenderer and drawHierarchy, UIAccessibility VoiceOver behavior and iOS accessibility sorting. W12's XCUIDevice orientation setter, XCUIApplication launch, XCUICoordinate gestures, accessibility queries, frames and screenshot attachment require simulator execution. Core Graphics, Core Text and PDFKit have Mac implementations.

## 5. Commands and final output

The five requested filters passed on the Mac (716 tests). The three kit source-rule suites passed separately (9 tests). No full suite, simulator or Android build was run.

The original 36 PDF tests passed before the fix. With the new regression and the original PdfReaderScreenState the fit was unready, the pager had lost the width and both fitted dimensions were zero. The first run verified those failures. I then moved the renderer after the tap checks and added the return tap and colour check.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter PdfPortraitOpenTests
✘ Test run with 1 test in 1 suite failed after 1.303 seconds with 4 issues.
Note: Some test targets reported failures:
  - FeatureReaderPDFTests (Swift Testing)

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderPDFTests
✔ Suite FixRound1PdfTest passed after 28.071 seconds.
✔ Test run with 37 tests in 7 suites passed after 28.072 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubPaginationTests passed after 3.565 seconds.
✔ Test run with 165 tests in 29 suites passed after 3.566 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Suite ReaderPagerStateTest passed after 3.552 seconds.
✔ Test run with 123 tests in 23 suites passed after 3.552 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Suite ComicPageCurlCompositeCacheTest passed after 3.289 seconds.
✔ Test run with 296 tests in 43 suites passed after 3.290 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Suite SyntheticLibrarySeederTests passed after 20.097 seconds.
✔ Test run with 95 tests in 16 suites passed after 20.098 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
✔ Suite DesignSystemRuleTest passed after 2.863 seconds.
✔ Test run with 9 tests in 3 suites passed after 2.864 seconds.

git diff --check
(no output)
```

The first app run exposed the shelf issue described above. After correcting the seed, all seed cases passed. One run timed out at the unrelated AppListsHostsTests.swift 632 while waiting for the list catalog to update. The complete app target passed on rerun without edits to Lists or its timeout.

Read-only checks used git status, git diff, rg, sed and the pinned checkout. Additional checks used xcrun swiftc -typecheck -warnings-as-errors -swift-version 6 against the Mac SDK for the new kit test code with support files, and for WalkSupport plus W12 with its outer simulator guard removed in a build-directory copy. The orientation branch stays iOS-only. The extracted WebKit callback subset type-checked with a stub host. xcrun swiftc -frontend -parse also parsed the Readium driver and W12 with outer guards removed. These checks do not type-check the complete iOS driver.

```text
W12 and WalkSupport type-check passed
Readium driver and W12 parsed
WebKit callback subset type-checked with stub host
```

A further parallel app rerun to check for warnings passed the seed tests but hit six five-second graph shutdown timeouts at YabaiAppTests.swift 82. They affected graph release, concurrent roots, Cyrillic search, restored series, reselection and marquee visibility. The machine was heavily loaded. A timing issue is plausible, but I did not establish its cause. Repeating the entire target serially passed with the same test timeouts.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests --no-parallel
✔ Suite YabaiAppTests passed after 6.742 seconds.
✔ Test run with 95 tests in 16 suites passed after 118.164 seconds.
```

No compiler warning came from a changed file. A completely warning-free build remains unverified. SwiftPM printed a pre-existing deprecation warning in the pinned ZIPFoundation 3.0.2 Package.swift 24 for watchOS .v4, including on the final app run. The cold build also reported unnecessary try and await in DataGrimmoryTests/GrimmoryMagicShelfRulesTest.swift 129 and GrimmoryJournalSyncSupportTest.swift 518. I left the dependency and unrelated tests alone.

## 6. Suggested IOS_PORT_PLAN.md update

Mark line 74 implemented with Mac regressions passing and simulator verification pending. The existing empty-library seed now imports a 30-page PDF through local import with the comic still most recent. PDF fitting preserves the measured window. Reflowable EPUB uses a matched Readium locator and viewport for page labels, curl readiness and persistence. Shared reader accessibility puts navigation before the page and groups title with subtitle. Run W12 on a clean portrait simulator, inspect the retained PDF screenshot and MEASURE logs, then repeat the original chapter, rotation, centre-tap and spoken VoiceOver checks on the phone. Keep findings 1, 2 and 5 open for that verification.
