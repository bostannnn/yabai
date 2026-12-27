# Library fold, part 3 · the page

The Library home now uses the pile on phones and upright iPads, with a separate reading pane in wide landscape windows. The old reading card, strips, shelf menus and shelf browser have no entrance from home. Their code, the trial files and the chosen swipe remain in place. Only the side pane has a shelf toggle.

## Files

Under `YabaiKit/Sources`, all names below end in `.swift`.

- `FeatureLibrary/LibraryScreen`, `LibraryFoldPane`, `LibraryFoldList` and `LibraryFoldHeading` share the catalog across layouts. The list starts under the bar. Its minimum height lets a short catalog fold fully. The window measurement includes the bottom inset exactly once.
- `LibraryFoldMoves`, `LibraryFoldState`, `LibraryViewportTracker`, `LibraryScrollRestore` and `LibraryScreenState` handle direct movement, settling, held lists, saved rows, letters and the dock. Only heading height is observed. Refresh uses the resting top inset.
- `LibraryFoldBar`, `LibraryPileLayer` and `LibraryTopBarControls+Views` handle the tools, selection, pane art and reduced motion.
- `YabaiApp/LibraryPileRoute`, `LibraryRoute` and `LibraryTopBar` connect source homes, reading order, details, reader exit, connection status and downloads. `LibraryStatusBar` and `YabaiUI/AppSheetBackdrop` limit white status text to the visible pile. `YabaiUI/LoopReadingChrome` gives the tools a solid face and ink edge in high contrast.

## Parity and checks

Covered `LibraryScreen.kt`, `LibraryFoldList.kt`, `LibraryFoldState.kt`, `LibraryGridOverlays.kt`, `LibraryPileRoute.kt` and `LibraryFoldTopBar.kt` for this slice. Loop takes precedence over the old shelf layout. iOS keeps Search in its dock, uses its existing cover menu for long press and starts vertical scrolling below the bar. No swipe or fixture changes.

- `YabaiKit/Tests/YabaiAppTests/LibraryPileRouteTests.swift` ports all three Kotlin route tests and adds two for source lifetime, search, tabs and reader exit.
- `YabaiKit/Tests/FeatureLibraryTests/LibraryFoldViewportTests.swift` adds ten Mac tests, including the scroll-work check. They cover the held and interrupted scroll cases from two of the three `LibraryFoldTest` walks. The hard throw still needs frame-by-frame recording.
- `YabaiUITests/LoopLibraryPileTests.swift` adds 16 counterparts to the 22 `LoopLibraryPileTest` questions plus a landscape iPad test. The series case checks absence of the pile. The six remaining questions cover loading, a remote reorder, keyboard input, offline retry, dot compression and low windows. The synthetic fixture cannot force all these states. No existing app test changed.

| Slice 3 situation | Coverage | Still to check on device |
| --- | --- | --- |
| Nothing in progress, one book, few books | Mac and XCTest | Short header and empty space |
| Loading | Mac | Skeleton to books |
| Offline and checking | Connection and layout tests | Retry, pill and dot at large sizes |
| Disconnected, empty, error | Route tests, series XCTest | Existing plain pages |
| Results, picking, adding | Mac, results and picking XCTest | Tall selection bar and held pull |
| Android search replacement | Android only | iOS dock |
| Letters and back to top | Mac and XCTest | Pinned edge, clock tap and dock clearance |
| Large text | Metrics and XCTest | Text clipping and button spacing |
| Low window | Mac | Pull in split screen |
| Portrait tablet and side pane | Mac and XCTest | Rotation, pane fade, scrolling and filters |
| Keyboard | Existing key handling | Focus, arrows, Return and dock |
| VoiceOver | XCTest checks the element and value | Adjustable actions, Read, Details and Continue |
| Reduce Motion | Mac | Halfway fade and book change |

iOS-only review covers the hidden navigation toolbar, `UIViewRepresentable`, scene-bound non-key `UIWindow`, hit testing, `UIViewController.preferredStatusBarStyle` and XCTest gestures. Check Paper, high contrast, sheets, reader and tab changes, plus the refresh wheel and fast throws. No iOS build, simulator walk or picture comparison in this part.

## Verification

The combined run had three wait failures in one hosted search and selection test. I changed the snap policy to read the current held state, deferred automatic moves until the policy is installed and let the test observe the native pull before checking its return. The one serial retry passed all 1,610 tests across five targets, including the grid and pile body counts and `LibraryObservationTests`. The nine known issues are in `AppThemeAddedTests`.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|AppCoreTests|YabaiAppTests'
✔ Test run with 587 tests in 95 suites passed after 1.009 seconds.
Note: Some test targets reported failures:
  - FeatureLibraryTests (Swift Testing)

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|AppCoreTests|YabaiAppTests' --no-parallel
━ Test run with 267 tests in 46 suites passed after 4.751 seconds with 9 known issues.
✔ Test run with 139 tests in 25 suites passed after 20.408 seconds.
✔ Test run with 527 tests in 98 suites passed after 35.939 seconds.
✔ Test run with 90 tests in 18 suites passed after 1.531 seconds.
✔ Test resetWhileWaitingCancelsRetryAndLeavesNoCooldown() passed after 0.001 seconds.
✔ Suite VisibleCoverRetryTests passed after 0.026 seconds.
✔ Test run with 587 tests in 95 suites passed after 3.756 seconds.
```

`git diff --check` was silent. All seven capped files stayed within their original line counts. No open questions.

Suggested `IOS_PORT_PLAN.md` entry — Library fold part 3 is wired for phone and iPad. Mac checks passed. Device proof remains pending. Part 4 owns removal of the old shelves and trials.

## After the look on simulators (27 December 2026)

Looked at on an iPhone in Paper and High Contrast and at three large text sizes, and on an 11-inch iPad upright and on its side. Changed in that round:

- "In progress", when it is on, was a white button with a cream number in the light themes. `LoopColors.onCoverInk` is near-black there. Android's `InProgressButton` has the same fault.
- With large text the selection bar needs two rows; the shade above the list now ends where the list begins.
- On an iPad with the rail the white clock lay on the rail's pale ground. The colour now starts below the clock with a rounded corner, and the clock keeps the theme's ink (`loopRailVisible`).
- The filters beside the list have the list's rounded corners, and the bar with "Add to list" covers the whole width.
- `testResultsAndPickingBringTheListUp` expected results after Return, which opens the first book found. It uses "Show all" now.

A drag of 60, 90 or 140 points, held still, falls back; 190 of 377 folds.
