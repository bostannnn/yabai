# Slice 74 · Reader fixes · Round 1

The opening layer now has a deadline, and an untouched reopen preserves the original progress. W12 still needs the combined build on the simulator. The published SwiftPM manifest of the pinned ZIPFoundation dependency still emits one deprecation warning.

## 1. Files changed

Paths below are relative to ios/. Source basenames in the findings refer to YabaiKit/Sources and test basenames to YabaiKit/Tests.

- FeatureReaderEPUB — EpubPagination.swift, EpubNavigatorDriving.swift, EpubNavigatorSurface+Readium.swift, ReadiumEpubNavigatorHost.swift, EpubReaderScreenState.swift, EpubReaderScreenEffects.swift, EpubReaderEntry+Views.swift, EpubReaderChrome+Views.swift.
- FeatureReaderCore — ImmersiveReaderOverlay+Views.swift and ReaderChrome.swift.
- YabaiApp — SyntheticLibrarySeeder.swift.
- FeatureReaderEPUBTests — EpubPaginationTests.swift and EpubScreenTestSupport.swift. FeatureReaderCoreTests — ReaderAccessibilityTests.swift.
- YabaiUITests/W12ReaderFixesTests.swift and this new report.

Round baseline was HEAD 24b65f77. During the work ios-port advanced from the reviewed base 0bfdd450 to include slice 76. Its new differences in a two-way diff are outside this round. No edits to AppCore, FeatureLibrary, PDF, Comics, the project, panel components, sheet headers, settings labels, Android, docs or signing. The supplied untracked review is untouched.

## 2. Findings and Kotlin coverage

### P1 · Reopening the EPUB

EpubPagination.swift 5–19, 40–112 and 115–162 keeps the latest measured pair. A plain progression that missed the intended window gets 350 ms for the coalesced scroll to settle, then at most one nonanimated jump to a temporary midpoint. For 0.25 at four windows this is 0.375. A wrong nonzero window also qualifies. Fragments and quoted text take precedence. The screen count comes from the current span. The offset is in reading order, including RTL. The saved locator and its total progression never become the temporary target in storage.

A matched report opens immediately. At 1.5 s from a mismatched measurement or a pending blank-column probe, the navigator samples the latest pair and falls back to the last candidate. Neither duplicate callbacks nor the jump extend the timer. A separate 10 s limit from navigator attachment samples again if nothing opened. Without a usable measurement it shows the existing Unknown failure with Try Again and Back. NotReadable has no retry action for a local book. Disposal, an accepted superseding navigation and relayout cancel stale work. The hard limit covers the navigator stage, not document fetching or publication opening.

EpubNavigatorSurface+Readium.swift 113–169 observes both callbacks, rechecks effective mode and guards asynchronous results by layout generation. Optional script errors fall back after checking cancellation. ReadiumEpubNavigatorHost.swift 9–13 no longer starts a second delivery task. EpubReaderScreenState.swift 173–199 accepts the settled pair synchronously with the original first-location lock. A late correction or probe after fallback cannot finish the untouched book. This follows EpubReaderEntry.kt 258–298 and 497–550, EpubReaderProgressFlush.kt 6–20, EpubRestoredLocator.kt 21–33 and ReadiumEpubNavigatorHost.kt 274–316. The retry and deadlines address Swift Readium timing.

**Why it landed early.** I ran the pinned toolkit's actual scrollToPosition, scrollTo and snapOffset in Node with mocked dimensions (Scripts/src/utils.js 181–203 and 269–283). With cached width 440 and document width 1760, both 0.25 and 0.24999999999999997 snapped to 440. At document widths 1320 and 1755 both snapped to 0, as they did at 1760 with cached width 443. The midpoint snapped one window forward in each case. Zero cached width gave NaN. This confirms that a shorter layout or stale width can reproduce the symptom and rules out ordinary rounding in the exact four-window example. I could not confirm the phone's dimensions, font readiness, or a later reflow. Publication positions can legitimately skip numbers under EPUBViewportAndLocationCalculator.swift 40–114.

### P2 · Lost chapter edge and overlapping jumps

EpubNavigatorDriving.swift 9–37, EpubPagination.swift 136–203 and EpubNavigatorSurface+Readium.swift 61–76 track successful requests in issue order. A refusal preserves the previous target. A callback inside an await is reconsidered on acceptance. A native swipe can start a pending crossing from the first report of an adjacent resource. A missing edge or mismatched seek waits at most 650 ms before resampling or accepting the latest candidate. EpubReaderScreenEffects.swift 9–29, 66–71 and 204–214 invalidates obsolete layouts and reconciles before the journal and progress flush. Curl readiness follows the accepted pair. Kotlin references are ReadiumEpubNavigatorHost.kt 274–316 and 437–466 and EpubReaderEntry.kt 497–544 and 599–625.

### Slides and end of book

EpubReaderScreenEffects.swift 98–107 forwards both slide taps. Only curls use the shared turner, as in ReadiumEpubNavigatorHost.kt 359–379, EpubTapAction.kt 13–21 and PageCurlDragGesture.kt 149–159. Readium may refuse an overlapping move. EpubPagination.swift 6–18 adds a trailing-edge check to EpubNavigatorSurface.kt 165–175. One viewport width in points approximates window.innerWidth in CSS pixels. A rounded last index at 0.88…0.98 cannot complete the book. EpubReaderScreenEffects.swift 49–60 also guards the exit write against a premature finished flag.

### P1 · Accessibility

Restored the original unwrapped content in ImmersiveReaderOverlay+Views.swift 73–78 and EpubReaderEntry+Views.swift 45–51. ReaderChrome.swift 30–69, 234–235 and 290 combines the title and subtitle, restores the chrome and surface groups and gives only the existing chrome group a priority. EpubReaderChrome+Views.swift 9–22 puts the overlay identifier back on the frame and the zero-based window tuple on the combined title. The slider retains its spoken page value. No WebKit text is hidden. Compared ReaderChrome.kt 75–136 and 207–266, ImmersiveReaderOverlay.kt 119–150, EpubReaderChrome.kt 55/65 and ComicsReaderChrome.kt 85/111. The simulator must establish hittability and traversal. If ordering still conflicts with hit testing, prefer the original order.

### P3 · W12 startup and reopen

SyntheticLibrarySeeder.swift 13–46 accepts 1 through 100,000. The existing SyntheticLibrarySeederTests.swift 110–139 checks count 9 and all three local IDs and files. The simulator posts a Darwin notification after seeding or the nonempty guard. W12ReaderFixesTests.swift 8–63 registers before launch, waits for completion, checks for a restored reader, and uses the hittable Back control before opening a cover. Lines 114–156 and 186–239 compare a visible, hittable WebKit Watch paragraph across reopens, including a leave with no intervening page gesture. Lines 241–276 check the combined label and controls after toggling the bars, open Contents, and allow the slider on either side of the page in traversal.

### P2 · Landscape, test only

W12ReaderFixesTests.swift 278–327 rotates EPUB then comic, logs both button frames, overlay and window, retains screenshots, checks hittability and opens and closes Settings by identifier. Covered controls are recorded as failures so the second rotation can still run. No geometry changes. The 424-point width on a 956-point window predates 74. My first suspect is the spanning accessibility group in ReaderChrome.swift 202–235 retaining the union of the portrait bars (440 minus two 8-point insets). If the screenshot also shows narrow bars, trace the safe proposal from ReaderHost+Views.swift 100–123 and 148–154 into the geometry readers in EpubReaderEntry+Views.swift 32 and ComicsReaderEntry+Views.swift 50–71. The cause remains unverified.

The review found no new PDF defect. PdfReaderEntry.kt 387–430 and the already fixed portrait path required no further port. No new Kotlin file was assigned or omitted.

## 3. Tests

Kotlin unit test counts are 110 EPUB, 52 core, 133 comics and 3 PDF. Instrumentation counts are 6 EPUB and 30 comics. This fixes round assigned zero new ports and skipped zero. I did not rerun Android or recount historical Swift ports.

- EpubScreenTestSupport.swift 46–68 and 98–129 supplies a manual clock, jump hook and viewport sample. EpubPaginationTests.swift 22–82, 113–236 and 238–333 exercise the original serialized CFI, position and progression, missing and late reports, wrong nonzero landing, success and fallback, suspended retry and probe, recovery, cancellation, anchors, duplicates, both crossing directions, exit reconciliation, 0.25 seek, overlapping accepted and refused jumps, and actual end. Lines 334–398 test curl snapshots, two forwarded slides with one refusal and queued curls. Eleven new test functions. The fake reproduces callback sequences, not physical swipes.
- ReaderAccessibilityTests.swift 42–55 checks the title identifier. The previous constants could pass with a covered button. Actual control and combined-label checks live in W12. W12 adds the untouched reopen and landscape cases.
- An initial Core assertion tried to find rendered text in a bounded SwiftUI dump. I moved the label check to W12. One EPUB test advanced the manual clock before the new jump deadline registered. It now waits for the specific timer.

## 4. Assumptions and outstanding checks

- W12 assumes an English, portrait, rotation-enabled iPhone simulator with the existing UI target and bundle ID, a clean first installation or the complete current seed, Local selected, and one app/test runner pair receiving the simulator Darwin notification. A partial seed or an older two-book installation will not backfill. The nonempty guard and catalog-before-local-import ordering are unchanged.
- Launch restoration must expose a viewport, opening layer or Back while the test waits, with no unrelated modal. Bars start visible or respond to the centre tap. The three IDs must remain stable and reachable on the shelf or in All books for the page-one PDF. PDF starts on page 1. A previously interrupted PDF run on another page requires a clean seed for that assertion.
- EPUB assumes Harbour Lights, its eight equal-size uncompressed chapters, numbered Watch paragraphs, chapter titles, default typography, single-page LTR slides, stable layout on reopen, VoiceOver off and enough pages in both directions. The slider formula assumes Readium 3.11.1's position mapping. The first hittable paragraph with centre in the window must have a stable WebKit static-text label. Burst pauses include XCTest overhead. The test checks movement and return, without assuming all three moves succeed. W12 observes the rendered marker, title tuple and slider. Exact stored JSON and zero writes are checked by the Mac fake store.
- The accessibility tree must expose the combined title, controls, slider and WebView or reader surface. Comics has no overlay ID, so the test looks for an existing Other group containing Back and Pages. Rotation assumes a 2 s settle, landscapeLeft, and the slice 75 Close IDs. Real spoken order and hit regions still need iOS. The original phone books and live WebKit callback sequence were unavailable.
- iOS-only paths include UIKit controller containment, geometry, gestures, safe insets and accessibility, SwiftUI controller representables, Readium controller settings, viewport, locator, navigation and delegate callbacks, WKWebView scripts and probes, simulator Darwin delivery, XCUIApplication launch, XCUIDevice orientation, XCUIElement queries, gestures, frames, screenshots and hit testing. No simulator, phone, full suite or Android build was run.

## 5. Commands and final output

All five requested filters passed, 733 tests total, plus 9 source-rule tests. No warnings in the changed files. Every invocation still printed the pre-existing warning in .build/checkouts/ZIPFoundation/Package.swift 24:58 about the deprecated watchOS v4 deployment target. I left the pinned dependency unchanged. The overall output is therefore not warning-free.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubPaginationTests passed after 2.668 seconds.
✔ Test run with 178 tests in 30 suites passed after 2.669 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Suite ReaderPagerStateTest passed after 1.395 seconds.
✔ Test run with 125 tests in 24 suites passed after 1.395 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderPDFTests
✔ Suite FixRound1PdfTest passed after 7.239 seconds.
✔ Test run with 37 tests in 7 suites passed after 7.239 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Suite ComicPageCurlCompositeCacheTest passed after 1.619 seconds.
✔ Test run with 298 tests in 44 suites passed after 1.620 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Suite AppListsHostsTests passed after 12.783 seconds.
✔ Test run with 95 tests in 16 suites passed after 12.784 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
✔ Suite DesignSystemRuleTest passed after 0.823 seconds.
✔ Test run with 9 tests in 3 suites passed after 0.824 seconds.

git diff --check
git diff --check ios-port -- .
(no output)
```

Also checked git status, the diff against HEAD and 0bfdd450, git show ios-port:ios/<path>, the Kotlin references and the pinned Swift toolkit. The Node snap replay is recorded above. The XCTest type-check used the Mac SDK and XCTest Swift overlay with the simulator guard and device orientation assignments removed in a build-directory copy. The driver parse used a copy with the outer Readium import guard removed. These checks do not type-check the complete iOS driver. The Core Foundation notification call separately passed a Mac Swift 6 type-check.

```text
xcrun swiftc -typecheck -warnings-as-errors -swift-version 6 … WalkSupport.swift 74-round-W12.swift
W12 and WalkSupport type-check passed
xcrun swiftc -frontend -parse YabaiKit/.build/74-round-Readium.swift
Readium driver parsed
```

## 6. Suggested IOS_PORT_PLAN.md update

Keep line 74 open for Claude's combined W12 simulator pass and the phone walkthrough. Round 1 has bounded EPUB restore and crossing reconciliation, direct slides, trailing-edge completion and the restored chrome hierarchy with a combined title. The five Mac filters and UI rules pass. Verify PDF portrait, reciprocal turns and visible Watch markers after both reopens, Back and Settings hit testing, Contents and spoken order. If the older landscape issue reproduces, open a separate line with both readers' frames and screenshots. No plan or parity files edited.

## Claude's changes after the round

Checked on the simulator (`yabai-lane-b-74`, iPhone 16 Pro Max, release build) with `W12ReaderFixesTests`:

- `FeatureReaderCore/ReaderChrome.swift`: removed the round's `.accessibilitySortPriority(1)` on `ReaderChromeFrame`.
  With it the PDF's bars came first in the tree but `reader-back` was never hittable (the same failure as the first
  version's wrappers); without it `testPDFPortrait` passes. The order stays the old one: the page, then the bars.
- `FeatureReaderEPUB/EpubNavigatorSurface+Readium.swift`, `measuredLocation()`: a sample counts only when its locator
  has a position. Readium Swift sets `currentLocation = initialLocation` at init
  (`EPUBNavigatorViewController.swift:334`), so the deadline's sample could open the book on the seed's own locator
  (no position): the label read "Page 13" on chapter 3's first screen where Readium's position is 15.
- `YabaiUITests/W12ReaderFixesTests.swift`: `open()` falls back to the All books card for every format (the In progress
  strip is lazy and did not always have the EPUB in its tree); `testEPUBOrder` logs where the page comes in the order
  instead of asserting bars first, and still checks the combined title and that Back, settings and contents are hittable.

- `YabaiAppTests`: `eventually` takes an optional timeout; the seed's shelf wait uses 30 s (the 5 s default failed once in
  four runs under load once the seed also drew the PDF).

Result: PDF portrait, EPUB turns and reopen, untouched reopen and order pass; landscape fails on the older overlay bug
(queue line 77). An intermittent 60 s main-thread stall after opening a reader showed in 3 of 7 full runs while other
lanes were building and was not sampled (`IOS_PORT_PLAN.md`, Open questions).
