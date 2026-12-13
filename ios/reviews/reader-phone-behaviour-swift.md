# Slice 69 — iPhone reader behaviour

Implemented findings 3, 4 and 9 from phone walkthrough 1. All four requested Mac filters passed. The two-page portrait turn did **not** reproduce before the changes. The turn step, settlement and pager code are unchanged. Hardware verification remains open.

## 1. Files

All paths below are relative to `ios/`.

| Path | Change |
| --- | --- |
| `YabaiKit/Sources/FeatureReaderComics/ComicsReaderEntry+Views.swift` | Extracted the reader-sized spread calculation into `ComicReaderSpreadLayout`. |
| `YabaiKit/Sources/FeatureReaderComics/ComicsReaderChrome+Views.swift` | Passed the layout through the dock. |
| `YabaiKit/Sources/FeatureReaderComics/ComicPagePreviewStrip+Views.swift` | Removed the strip's geometry measurement and second spread calculation. |
| `YabaiKit/Sources/FeatureReaderComics/ComicsReaderGestures+Views.swift` | Reused the shared edge definition in the standalone input controller. |
| `YabaiKit/Sources/FeatureReaderCore/ReaderHost+Views.swift` | Applied one visibility decision to status bar and home indicator. Moved the pop guard out. |
| `YabaiKit/Sources/FeatureReaderCore/ImmersiveReaderOverlay+Views.swift` | Kept a default preference from overriding hidden bars. |
| `YabaiKit/Sources/FeatureReaderCore/ReaderPopGestureGuard.swift` | New file with the shared edge rule, native Back priority and fallback. |
| `YabaiKit/Sources/FeatureReaderCore/ReaderTouchSource.swift` | Routed window-coordinate samples through the edge rule before giving them to page gestures. |
| `YabaiKit/Tests/FeatureReaderComicsTests/FixRound1ComicsScreensTest.swift` | Replaced the old strip-size expectation. |
| `YabaiKit/Tests/FeatureReaderComicsTests/ComicPhoneTurnTest.swift` | New turn and direction tests. |
| `YabaiKit/Tests/FeatureReaderCoreTests/ReaderPhoneBehaviourTest.swift` | New edge, visibility and preference tests. |
| `YabaiKit/Tests/FeatureReaderEPUBTests/EpubPhoneEdgeTest.swift` | New navigator tap and curl tests. |
| `reviews/reader-phone-behaviour-swift.md` | This report. |

No changes to Android, docs, the Xcode project, dependencies, app wiring, AppCore or FeatureLibrary.

## 2. Kotlin coverage and findings

### 3. Comic Auto and the reported skip

`ComicsReaderEntry.kt:385–412,504` chooses the reader mode for the plan, forces Single in vertical scroll and uses the reader's constraints for the pager. `ComicsReaderChrome.kt:94–105` passes that mode and spread metadata to `ComicPagePreviewStrip.kt:69–120`. The Kotlin strip reads its own Compose maximum constraints. It does not get explicit window dimensions. `ComicsReaderSpreadLayout.kt:457` accepts a landscape shape for Auto.

On iPhone the old `ComicPagePreviewStrip+Views.swift:46–56` measured its short, wide frame. Even in portrait the strip looked landscape to Auto. `ComicsReaderEntry+Views.swift:52,101` now builds the spreads once from the reader geometry, direction, mode and metadata. The pager and `ComicsReaderChrome+Views.swift:20–22` use the same array. The strip takes it at `ComicPagePreviewStrip+Views.swift:44`. This keeps the cover, wide pages and selected anchor consistent. The phone still omits the strip in landscape.

**Before any production edit**, the test restored index 77 of 100 pages, loaded 32×48 portrait metadata through `ComicSpreadPlanController.load`, ran the entry's spread calculation and configured `ComicsPagedSurfaceState`. Down/up at 90% width, then 10%, drove the actual tap delay, `ComicReaderGestureController.onTap`, navigation callbacks, Slide spring or Curl turner, pager settlement and reader position. A manual clock drove the animations. The test reconfigured the surface after each settlement. Both styles passed in both orientations.

| Auto reader | Initially | Right tap | Left tap |
| --- | --- | --- | --- |
| 402×874 | 78 | 79 | 78 |
| 874×402 | 78–79 | 80–81 | 78–79 |

The strip previously built a separate array. It could display the wrong pair and select its first page on a thumbnail tap. There is no demonstrated route from that array to a right-zone turn. The retained test now uses the extracted production layout. The turn implementation still follows `ComicsReaderGestures.kt`, `ComicsPagedReaderSurface.kt` and `ComicReaderCompletion.kt`.

### 4. Physical left edge

`ReaderHost.kt`, `PageCurlDragGesture.kt`, `ComicsReaderGestures.kt`, `ComicsContinuousReaderSurface.kt` and `EpubReaderEntry.kt` inform the reader and page gestures. Android supplies system Back. No Kotlin rule moves the iPhone exit edge with reading direction. The iPhone rule in `layout.md` explicitly names the left edge.

`AppScreenHost.swift` relies on NavigationStack. The old pop guard disabled the full-content pop, and the pointer recognizer yielded its own drags. Neither gave Back priority over independent scroll pans. `EpubNavigatorContainer` embeds Readium's navigator, whose `PaginationView` and web views use scroll views. The continuous comic also has a scroll view. These pans can compete independently of the shared curl recognizer. The walkthrough demonstrates the EPUB symptom. The precise UIKit winner was not traced on a device.

`ReaderPopGestureGuard.swift` uses the existing 20-point kit strip, inclusive, in window coordinates. On appearance the guard disables full-content pop and adds a one-finger pan restricted to that strip. Dynamic failure requirements put UIKit's interactive edge pop first, the fallback second and scroll-view pans after them. This covers replacement chapters without traversing Readium views or replacing their delegates. If the native recognizer declines, a completed rightward, predominantly horizontal pan past the existing 8-point slop dismisses the pushed reader. A tap does not dismiss. Disappearance removes the fallback and restores the prior full-content setting. The existing session disappearance path handles the leave.

`ReaderTouchSource.route` checks the same window edge on every sample, including a release without a move. It cancels the page stream past slop before the comic slide, zoom or either curl can process the drag. Page-local x remains available for taps and inside gestures. RTL reverses page navigation only. Continuous reading keeps its existing vertical scrolling and tap behaviour.

### 9. Status bar and home indicator

`ReaderHost.kt:64–87,134–146` ties system bars to immersive chrome and leaving the reader. Swift previously gated the status bar on immersive and permanently requested hidden persistent overlays. All current iPhone factories already choose `.Immersive`, so that condition alone cannot explain the EPUB screenshot. The old last-value preference reducer could also replace a hidden report with the default `true`. The regression test demonstrates that reduction case. Which values UIKit received on the phone remains unverified.

`ImmersiveReaderOverlay+Views.swift:22–26` now treats the default as neutral. `ReaderHost+Views.swift:117–123,141–154` requests both overlays hidden only while reading with the bars hidden and visible when the bars return, including opening and error states. The navigation and tab bars stay hidden. Immersive still lets a format draw its own chrome. Standard still adds the host's top bar. There is no separate user-facing immersive switch in these iPhone factories.

## 3. Tests

This slice changes existing ports. No new Android module, Kotlin fixture or Kotlin test was required. The Kotlin test inventory under the three reader modules is as follows.

| Module | Kotlin cases | Existing representation |
| --- | ---: | --- |
| reader-comics | 133 unit + 30 instrumentation | 133 unit ports, 28 active instrumentation adaptations and two device-only names disabled for held Metal pixels and scene backgrounding. |
| reader-core | 52 | 51 original cases and one platform-adapted shader gate. |
| reader-epub | 110 unit + 6 instrumentation | 109 unit cases represented with platform adaptations, including five iOS-only cases, plus six instrumentation adaptations. Android FragmentActivity restoration stays disabled. |

The only direct Kotlin Auto decision test, `ComicsReaderInteractionTest.kt:354` (“auto spread mode prefers large or landscape layouts”), already has all three inputs in Swift `ComicsReaderInteractionTest.swift:261`. No missing Kotlin strip-decision test was found. Other Kotlin files remain under the previous slices. No existing Kotlin test was weakened or newly skipped.

Seven new Swift tests plus one updated Swift-only test cover the four turn cases, edge release through the live comic controller, both reading directions, window-edge boundaries, tap jitter, vertical movement, EPUB tap and curl with a fake navigator, all four chrome/visibility combinations, preference reduction, strip labels, selected page, anchor and continuous Single. Landscape strip data is tested independently of its visibility.

The final runs registered 291 comics, 117 core, 158 EPUB and 143 UI tests. Existing skips were nine comics (the two device cases, six Android content-URI cache cases and one AppCore summary case), two core GPU checks with no sandbox Metal device, and one EPUB fragment case. The three UI source-rule suites passed. Nine existing known issues came from `AppThemeAddedTests` surface aliases and alpha values.

## 4. Deviations, questions and phone checks

- The iPhone shares the computed reader spreads instead of measuring Compose-style constraints again. Its physical Back edge and system bars follow the 2026-12-13 decision. No change to Android is proposed.
- On a phone, repeat the original Goodbye, Eri tap at page 78 with the dock open and closed, inspect the highlighted thumbnail, then rotate. Check Slide and Curl, including real touches, timing and live metadata.
- Verify native and cancelled Back transitions, including a newly loaded Readium chapter, scroll mode, continuous comics, both directions, safe-area insets in landscape and a page swipe just inside the boundary. Check that leaving preserves position once and restores normal navigation. Verify edge taps, zoom, selection and scrolling remain usable.
- Confirm actual clock, battery and home-indicator hiding and return on device, including opening, error, and return to the library. macOS cannot establish UIKit arbitration or system appearance.

**iOS-only APIs relied on.** SwiftUI `statusBarHidden`, `persistentSystemOverlays`, toolbar visibility for navigation and tab bars, the navigation destination's environment dismiss action, `UIViewControllerRepresentable` update/dismantle, `UIViewController` appearance callbacks, `UINavigationController.interactivePopGestureRecognizer` and `interactiveContentPopGestureRecognizer`, `UIView.addGestureRecognizer` / `removeGestureRecognizer`, `UIGestureRecognizer.isEnabled`, `UIPanGestureRecognizer` target/action, touch limit, translation, velocity, state and view, `UIScrollView.panGestureRecognizer`, `UIGestureRecognizerDelegate` touch filtering, begin, simultaneous recognition and both dynamic failure methods, the existing `UIScreenEdgePanGestureRecognizer` type check, `UIGestureRecognizerRepresentable` and its coordinate converter, recognizer init, touch overrides, reset, cancellation and delay settings, `UITouch` window, location, timestamp, phase and `UIEvent`. Readium's existing `EPUBNavigatorViewController`, `VisualNavigator.didTapAt` delegate path and underlying web/scroll views are unchanged. No Readium-specific pan hook or new dependency was introduced.

## 5. Commands and final output

```text
scripts/kit-test.sh --disable-automatic-resolution --filter ComicPhoneTurnTest
✔ Test autoTapTurnsOneSpreadFromPage78(style:landscape:) with 4 test cases passed after 0.020 seconds.
✔ Suite ComicPhoneTurnTest passed after 0.021 seconds.
✔ Test run with 1 test in 1 suite passed after 0.021 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'ComicPhoneTurnTest|autoPreviewUsesReaderSize|ReaderPhoneBehaviourTest|EpubPhoneEdgeTest'
✔ Test run with 2 tests in 1 suite passed after 0.012 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.001 seconds.
✔ Test run with 3 tests in 2 suites passed after 0.020 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test "fix round 1: a genuinely empty ZIP name is valid UTF-8" passed after 0.002 seconds.
✔ Suite FixRound1ArchiveTests passed after 0.334 seconds.
✔ Test run with 291 tests in 42 suites passed after 0.334 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Test "Added: shared pager flings at most one page even after a huge drag" passed after 1.192 seconds.
✔ Suite ReaderPagerStateTest passed after 1.194 seconds.
✔ Test run with 117 tests in 22 suites passed after 1.194 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Test heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation() passed after 0.272 seconds.
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.273 seconds.
✔ Test run with 158 tests in 28 suites passed after 0.273 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.012 seconds.
✔ Suite ComponentRenderTest passed after 1.251 seconds.
━ Test run with 143 tests in 26 suites passed after 1.251 seconds with 9 known issues.
```

All four requested commands exited 0. No warning came from project code. SwiftPM printed the pre-existing ZIPFoundation manifest warning at `Package.swift:24` about deprecated watchOS `.v4` in the comics run. The dependency checkout was left intact. The first combined focus build needed a qualified direction type in the Swift Testing macro, fixed before the successful runs.

`swiftc -frontend -parse` with the iPhoneOS SDK and target `arm64-apple-ios26.0` passed on the four edited Core files. A separate device SDK check used the guard plus the exact extracted ReaderOffset, ReaderPointerSample, ReaderTouchSource and ReaderWindowEffect declarations in ignored build output.

```text
swiftc -typecheck -warnings-as-errors -swift-version 6 -package-name YabaiKit -sdk "$sdk" -target arm64-apple-ios26.0 -module-cache-path .build/module-cache .build/s69-check.swift Sources/FeatureReaderCore/ReaderPopGestureGuard.swift
Reader gesture and window types passed iPhoneOS SDK type-check.
git diff --check
(no output)
```

No simulator build or full-suite run.

## 6. Suggested plan update

Line 69 implemented, pending iPhone walkthrough. The comic strip shares the reader's spread plan. Slide and Curl each turned one spread in both directions before the fix, so the reported portrait skip remains unconfirmed. The reader reserves the physical left edge ahead of scroll pans and follows reader-bar visibility for both system overlays. All four filtered Mac targets passed. Retain the native gesture, real-book turn and system-bar checks above.

## Round 1

All three requested regressions reproduced on the Mac before the production edits. The four new Swift tests now pass. Paths below are relative to `YabaiKit/`.

### P1 · Rotation and switching to Double

Shrinking the pager first settled spread 101 of the new plan. That synchronous callback replaced the resume anchor with page 202 and the progress store received index 201 with `isFinished = true`.

`Sources/FeatureReaderComics/ComicsPagedReaderSurface.swift` captures the anchor and segment before changing the count. It keeps a matching spread or resolves the new index, following `ComicsPagedReaderSurface.kt:37–63`. `Sources/FeatureReaderCore/ReaderPagerState.swift` now accepts the count and target together and settles directly at the target. The existing count-only call still clamps to the available range. The last-spread completion rule in `ComicReaderCompletion.kt:9–26` is unchanged.

`Tests/FeatureReaderComicsTests/ComicPhoneTurnTest.swift` adds `lateSpreadRemapPreservesSavedPageAndCompletion`. It starts at page 150 of 202, loads metadata and checks portrait Auto → landscape → portrait and Single → Double in both Slide and Curl. Each change emits only the expected pager settlement. Spread 75 contains pages 150–151. After each 250 ms debounce the hydrated store saves index 149, anchor 149 and an unfinished book. Completion is never requested. `Tests/FeatureReaderComicsTests/ComicsScreensTestSupport.swift` now records the finished flag passed to the store.

### P2 · A delayed tap during metadata loading

Every gesture rebind cancelled the 300 ms tap timer. `Sources/FeatureReaderComics/ComicsPagedReaderSurface.swift` now compares the active spread ID by UTF-16 units, container size, image size, reading direction and fit. `Sources/FeatureReaderComics/ComicsReaderGestures+Views.swift` cancels the pending tap on rebind only when that key changes. This follows `ComicsReaderSpreadLayout.kt:194–206` and `ComicsReaderGestures.kt:39–60`.

In `ComicPhoneTurnTest.swift`, `rightTapSurvivesLateWidePageMetadata` taps at x = 400 of 440 on page 78 in portrait Auto. Wide page 79 metadata arrives 100 ms into the delay. Both Slide and Curl reach page 79 on that tap. `changedGestureInputCancelsPendingTap` changes each of the five inputs separately and checks that the timer is cancelled before its deadline.

### P3 · Short rightward edge swipe

The page router measured total distance while the fallback measured horizontal distance alone. `Sources/FeatureReaderCore/ReaderPopGestureGuard.swift` now uses one distance check for both the existing `ReaderTouchSource.route` call and the fallback. Back requires a predominantly rightward displacement longer than 8 points. The existing native gesture priority and vertical movement policy are unchanged.

`Tests/FeatureReaderCoreTests/ReaderPhoneBehaviourTest.swift` adds `edgeReleaseAndBackUseTheSameDistanceThreshold`. It routes a down and release 50 ms apart with no move between them. The page receives releases below and at 8 points. Both (7, 4) and the reported (12, 340) → (20, 346) displacement of (8, 6) yield the page gesture and qualify for Back. Vertical and equal-axis motion do not qualify. Android delegates Back to the system. The iPhone rule is in `layout.md:26`.

### Verification and scope

Kotlin coverage remains as recorded in section 3 above, with 133 unit and 30 instrumentation tests in comics and 52 core tests. This fix round ports no new module or Kotlin cases and adds no skips. The four requested final filters exited 0 with no warnings. The nine known UI issues are the existing `AppThemeAddedTests` cases. The additional PDF check covers the count-only pager caller. SwiftPM printed the pre-existing ZIPFoundation manifest warning about watchOS `.v4` during that build and earlier builds. No dependency was edited.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test run with 294 tests in 42 suites passed after 0.241 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Test run with 118 tests in 22 suites passed after 0.367 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Test run with 158 tests in 28 suites passed after 0.204 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
━ Test run with 143 tests in 26 suites passed after 0.803 seconds with 9 known issues.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderPDFTests
✔ Test run with 35 tests in 6 suites passed after 2.904 seconds.
```

The focused filter `'ComicPhoneTurnTest|ReaderPhoneBehaviourTest'` failed on all three findings before the fixes and passed afterward. The iPhoneOS SDK type-check from section 5 passed again with warnings as errors using the same extracted declarations. No new iOS-only API. `git diff HEAD --check` produced no output. No full suite, simulator or phone run.

**Suggested plan update.** Record the three fixes on line 69. Keep the separate in-flight tap curl during rotation (review P1 #2) open. Verify actual UIKit dismissal, including short edge swipes and cancelled native transitions, and repeat the real-book and system-bar checks on the phone.
