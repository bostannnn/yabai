# Slice 68 — Library scrolling, shelf titles and tab reselection

## 1. Files

- `YabaiKit/Sources/FeatureLibrary/LibraryCoverActionCard.swift` owns the title's measurement, visibility and single pass.
- `YabaiKit/Sources/FeatureLibrary/LibraryScreen.swift` isolates the scroll binding, viewport, overlays, tasks and lazy grid. `LibraryScreenState.swift` owns the sort and count caches, observable scroll summaries, selection eligibility and the scroll request.
- Three other FeatureLibrary files contain the existing implementations needed for this change. `LibraryFilterRow.swift` owned the uncached sort calculation and owns the Sort and view presentation. `LibraryGridCoverCard.swift` owns the tile inputs. `LibraryItemContextMenu.swift` exposes the existing menu-entry mapping so the grid can bind a current item at action time without duplicating menu rules.
- `YabaiKit/Sources/YabaiUI/AppTabBar.swift` handles Library reselection. `YabaiKit/Sources/YabaiApp/UnifiedReaderScaffold.swift` supplies the current page and presentation state.
- Updated `YabaiKit/Tests/FeatureLibraryTests/LibraryScreenInstrumentationTests.swift`, `YabaiKit/Tests/YabaiAppTests/AppFrameTests.swift` and `YabaiUITests/W9SimulatorMeasureTests.swift`. Created this report.
- No changes to AppCore, LibrarySourceIndex, project settings, the seeder, Android, the design system or the port plan.

## 2. Kotlin coverage and causes

### Finding 13 — shelf title

`LibraryCoverActionCard.kt` uses one basicMarquee iteration for a title of at least 32 UTF-16 units. The Swift task incremented an observed elapsed time every 16 ms. The card repeatedly measured the text and could continue behind another tab or sheet.

The title now caches the last literal title, style and slot width per mounted view. Short titles skip measurement. A fitting title never starts a pass. A wider title shows the strip for the 1.2 s delay, then only its offset uses an animation timeline. It travels at 30 points/s over the measured text width plus one third of the slot. The task removes the timeline and restores the one-line label at the end. No timer publishes to the card.

The title intersects its bounds with both the horizontal strip and the vertical page. An inactive scene or a covered page removes the pass. The scaffold supplies the active tab and page, reader, completion, file picker, book, downloads and list presentations. The library handles Filters, Sort and view, and its delete dialog. Re-entry starts a new delay.

### Finding 18 — All books

Compared `LibraryScreen.kt`, `LibraryGridCoverCard.kt`, `LibraryFilterRow.kt`, `LibraryGridHeading.kt`, `LibraryNavigationControls.kt` and the existing prefetch and restore contracts. The top-level view read changing viewport state in overlays and effect keys. The badge key also flattened the paging window and carried every item into equality. Each sort lookup could scan that window again. The heading recreated number formatters and the grid passed full items through identity lookups.

The scroll modifier owns native ScrollPosition and pending restoration. Callback-only geometry lives in a non-observable buffer. The rail observes the first index, the top bar observes the scrolled flag and the back-to-top child observes the precise position. A separate child owns prefetch keys. Badge and restore tasks use page and input revisions. The grid retains the same target IDs, demand callbacks and native scroll view.

Sort availability is cached until the input list, selected sort, page-count map, window or page revision changes. Heading formatting is keyed by kind, search/filter state, counts and locale. Page-length labels use a bounded cache of 512 combinations of page count, issue count and locale. Tiles compare their displayed values, generated jacket inputs and menu entries. The existing artwork renderer gets the item from a one-row slice of shared page storage. Actions re-read the current row by index and verify its literal ID. The grid overlays the badge context once and uses the existing per-item selection predicate without filtering the entire window for each menu.

**Remaining scroll work.** SwiftUI still lays out lazy views and reports row frames. The viewport callback filters and sorts those frames, publishes changed positions, updates the paging anchor and reports saved positions. Back-to-top can run per offset. The rail can run on a row change and prefetch on a visible-set, direction or phase change. New cells still resolve URLs, menus and artwork. Page loads, badge changes and input replacements can rebuild tiles. The screen still checks grid emptiness, so publishing new pages can also run the enclosing content. Native tab minimisation stays enabled. Only simulator profiling can establish the cost of these paths.

### Finding 14 — Library tab

Android `UnifiedReaderScaffold.kt` sends a source pick to `AppViewModel.openLibrarySource`. `AppReaderCoordinator.onLibrarySourceSelected` resets the reader and series while retaining the per-context scroll cache. On iOS the tab binding forwarded every tap as a selection. It now distinguishes a repeated Library value. The frame sends the visible LibraryScreenState an animated zero-position command through the same handler used by an increased scroll-to-top request. Reselection cancels a pending saved restore. It leaves the global AppCore counter and the sort action's instant scroll unchanged. Other tab selections follow their existing paths.

## 3. Tests

The current Android feature/library tree contains 240 @Test annotations, 224 local and 16 instrumentation. This is a revision of an existing port. No new Kotlin files or tests were assigned for porting, and none were skipped in this slice. The existing marquee pixel comparison still samples motion at 3 and 3.5 seconds and checks six settled samples after another minute.

Six new FeatureLibrary tests cover the UTF-16 cutoff, delay, velocity and end, width cache invalidation, offset-only observation, paging, sort and heading reuse over 100 reports, and tile equality. Two YabaiApp tests cover sheet/tab visibility and the tab selection binding through to repeated animated scroll commands. W9 now requires both first tiles to have left the screen and both to return. Its MEASURE output remains before the assertions.

## 4. Differences and questions

The deliberate iPhone difference is animated Library reselection, including beyond the back-to-top button's 80-row animation cutoff. The shelf browser has its own navigation and no LibraryScreenState. No hidden home page receives a scroll command while that browser is in front.

No new iOS-only production API. Existing iOS code uses SwiftUI `.tabBarMinimizeBehavior(.onScrollDown)` and `.toolbar(.hidden, for: .tabBar)`. The title uses cross-platform SwiftUI and the existing CoreText helper, which uses UIFont and UIFontDescriptor on iOS. W9 remains simulator-only and uses XCUIApplication, XCUIElement queries, selected and hittable states, velocity swipes, taps and waits. The new assertions use XCTAssertTrue.

No simulator build or run here. On the same Release simulator as the baseline, run the four W9 cases with 20,000 items per `library-speed-seed-swift.md`. Compare Library and Journal idle process CPU, scroll CPU and scrolling/deceleration signposts. Check main-thread time separately in Time Profiler. Verify horizontal and vertical exits, sheet and push dismissal, foreground return, the minimised tab tap, paging, restoration, selection and rail jumps. Use a phone size that shows both first grid tiles at the top. On a shorter viewport a correct return to the reading card can leave those tiles below the fold.

## 5. Commands and final output

The final three filtered commands exited 0. No changed source produced warnings. SwiftPM still reports the existing ZIPFoundation Package.swift watchOS v4 deprecation. Two pre-existing device-only library checks for lazy-grid bounds and skeleton accessibility were skipped on macOS. Their mounted or rendered Mac companions passed. The nine known issues are explicitly marked in AppThemeAddedTests for surface-card aliases and alpha values. AppLayoutRuleTest, FeatureMaterialImportRuleTest and DesignSystemRuleTest all passed. No full-suite run.

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests`

```text
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 3.765 seconds.
✔ Suite LibraryScreenTopContentTest passed after 3.917 seconds.
✔ Test run with 372 tests in 69 suites passed after 3.918 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests`

```text
✔ Test nativeNavigationFrame() passed after 0.012 seconds.
✔ Suite ComponentRenderTest passed after 1.488 seconds.
━ Test run with 141 tests in 25 suites passed after 1.489 seconds with 9 known issues.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests`

```text
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.089 seconds.
✔ Suite AppListsHostsTests passed after 7.943 seconds.
✔ Test run with 88 tests in 14 suites passed after 7.944 seconds.
```

The first in-progress build compiled the new tests against an earlier version of LibraryScreenState and ended in `error: fatalError`. Both subsequent FeatureLibrary runs passed. An extra standalone `swiftc -typecheck` attempt first lacked the GRDBSQLite module search path. With that path supplied, the sandbox prevented the Observation macro plug-in from starting and the escalation request failed. The project script compiled the targets successfully.

`swiftc -frontend -parse` over the changed Swift files and `git diff --check` returned no diagnostics. A temporary copy of W9 under YabaiKit/.build with the simulator guard removed passed `swiftc -typecheck -warnings-as-errors -swift-version 6` using the macOS XCTest framework and overlay. This only checks signatures.

## 6. Proposed IOS_PORT_PLAN.md update

Line 68 has the title-only marquee, viewport isolation, caches, equatable tiles, animated Library reselect and an asserting W9 probe. Mac filters pass. Keep the measurement step open until the reviewer records W9 before and after on the same simulator and checks the phone interactions above. In Decisions, record that tapping the already selected Library tab scrolls the active Library page to the top with animation. Ordinary tab switches retain position. No design-system token changes are needed.

## Round 1

This section supersedes the earlier animated reselect, browser exclusion and first-tile return check.

### Changes and regression coverage

1. **P1 — pending reader open.** In `YabaiUI/AppTabBar.swift` the binding remembers the previous tab, forwards selection once and only then calls the Library reselect action. This keeps `PhoneFrame.select` and the existing reader request invalidation. In the new `YabaiAppTests/LibraryReselectionTests.swift`, `reselectInvalidatesPendingRemoteOpenBeforeSendingScroll` uses the real graph's reader coordinator and a local URLProtocol holding a Grimmory EPUB progress pull. It checks selection count and order, releases the successful response, awaits the opening job and checks both the closed reader and the instant command.
2. **P1 — native tap and scroll.** The new `YabaiUI/LibraryTabReselection.swift` attaches a delegate to the Library tab's enclosing controller. A repeated selection goes through the same binding explicitly, before UIKit's default action can pop See all. Other choices and optional methods go to SwiftUI's delegate. The bar still minimises on scroll. A simultaneous non-cancelling tap recogniser covers an expansion that sends no selection. It waits one main queue turn. A native selection or binding write disarms the fallback. The new `YabaiUITests/LibraryTabTapTests.swift` in the kit checks expansion, duplicate suppression and tab switches.

   `FeatureLibrary/LibraryScreenState.swift` cancels a saved restore even though reselect is now instant. `LibraryScreen.swift` clears the native restore and jumps to the actual top edge including the padding. Sort, rail, back-to-top and saved-position commands retain their existing paths. `YabaiAppTests/AppFrameTests.swift` checks repeated instant commands and ordinary switches. The new `FeatureLibraryTests/LibraryMountedReselectionTests.swift` checks a pending restore and compares the native clip offset before scrolling 1,800 points into the grid and after reselect. The same mounted lazy screen must return within one point and report row zero at offset zero.

   Filter the simulator debug stream by subsystem `com.example.unifiedreader` and category `library`. `Library reselect detected` comes from `YabaiApp/UnifiedReaderScaffold.swift`. The view then logs `Library handling scroll to top` or `Shelf handling scroll to top` when it consumes the request.
3. **P2 — covered titles.** The scaffold includes the strip's own deletion dialog and gives shelf search its own active-tab check with the same modal exclusions. Both browser instances combine the inherited value with their options and deletion state in `FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift` and `LibraryShelfItemsSheet+Views.swift`. The existing title gate removes the pass when false. `FeatureLibraryShelvesTests/LibraryShelfItemsBrowserTests.swift` checks options, deletion and overlapping presentations. The frame test below covers the strip, shelf search and Downloads. The mounted test checks the fresh delay.
4. **P2 — See all.** The scaffold calls the browser's existing `resetScroll()` when pushed. The browser observes `scrollReset` and jumps to its top. `reselectResetsPushedShelfOnlyAndSearchReturnKeepsOffset` uses 30 books and offset 1,200. Returning from search preserves the offset. Reselect resets the shelf once and leaves both its route and the home command untouched.
5. **P3 — W9.** `YabaiUITests/W9SimulatorMeasureTests.swift` records the hittable Continue button's vertical midpoint before revealing the grid. The two initial tiles still establish setup. Five fast swipes must take Continue off screen. After one tap it must be hittable within three points of the initial midpoint within five seconds.
6. **Mounted marquee.** `FeatureLibrary/LibraryCoverActionCard.swift` exposes an optional observer of the actual animation timeline appearing and disappearing. There is no per-frame notification. `mountedCardStopsWhileCoveredDelaysAgainAndSettles` mounts the real card in nested scroll views, observes its pass start and stop on coverage, verifies a delay on return and checks that the new pass ends and stays ended beyond the repeat delay. The arithmetic and pixel checks remain.

### Scope and iOS verification

The Android references are `UnifiedReaderScaffold.kt`, `AppReaderCoordinator.kt`, `LibraryScreen.kt`, `LibraryShelfItemsSheet.kt`, `LibraryShelvesZone.kt`, `LibraryCoverActionCard.kt` and `LibraryCoverActionCardMarqueeTest.kt`. This round corrects the existing port. Of 240 Android library tests (224 local, 16 instrumentation), zero new ports were assigned or skipped. The weakened mounted check is restored. The phone-specific action preserves the pushed page and last source. No changes to Android, AppCore, LibrarySourceIndex, project settings or design files.

The bridge uses iOS-only `UIViewControllerRepresentable`, `UIViewController.tabBarController`, `UITabBarController`, `UITabBarControllerDelegate` (both `shouldSelectTab` with `UITab` and `shouldSelect` with `UIViewController`), `UITabBar`, `UITapGestureRecognizer`, `UIGestureRecognizerDelegate` and `UITouch`. It restores the prior delegate on dismantle. The existing `.tabBarMinimizeBehavior(.onScrollDown)` and reader/search toolbar hiding remain. W9 uses simulator XCUIAutomation including `XCUIElement.frame`. No simulator build, run, full suite or performance measurement here.

### Verification

Eight new Mac tests and an updated frame test passed. Both new tab fallback tests ran in the kit. No changed source or test emitted a warning on the final runs. SwiftPM still reports the pre-existing ZIPFoundation manifest warning for watchOS v4. The two existing device-only library checks and three shelf checks with stale Kotlin text expectations remained skipped. The nine known issues are the existing theme alpha and surface alias checks in `AppThemeAddedTests`.

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests`

```text
✔ Test mountedCardStopsWhileCoveredDelaysAgainAndSettles() passed after 11.286 seconds.
✔ Suite LibraryMountedReselectionTests passed after 11.289 seconds.
✔ Test run with 375 tests in 70 suites passed after 11.289 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests`

```text
✔ Test added_prefetch_delays_direction_dedupe_generation_and_variant() passed after 0.840 seconds.
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 0.841 seconds.
✔ Test run with 69 tests in 15 suites passed after 0.842 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests`

```text
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.148 seconds.
✔ Suite AppListsHostsTests passed after 10.707 seconds.
✔ Test run with 90 tests in 15 suites passed after 10.707 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests`

```text
✔ Test nativeNavigationFrame() passed after 0.067 seconds.
✔ Suite ComponentRenderTest passed after 9.371 seconds.
━ Test run with 143 tests in 26 suites passed after 9.375 seconds with 9 known issues.
```

The initial targeted app build failed when Swift Testing expanded a closure-taking call inside `#require`. The test now obtains the optional job first. The first mounted return check timed out while combining a programmatic row jump with a lazy slot geometry callback. The passing check drives the native clip view and independently verifies displacement, return and visible row. The initial environment closure warning was resolved by giving the timeline observer a protocol.

`git diff --check HEAD` and `swiftc -frontend -parse` on the round's Swift files produced no diagnostics. `swiftc -typecheck -warnings-as-errors -swift-version 6` passed on the isolated UIKit bridge with an AppTab stub targeting arm64 iOS 26, and on a simulator-guard-free copy of W9 against macOS XCTest. A separate attempt to include the tab call site in the standalone device type check hit the sandbox's SwiftUI macro restriction. The escalation request failed. The complete iOS integration still needs the simulator check.

### Proposed IOS_PORT_PLAN.md update

Keep line 68 open for the Release simulator and performance measurements. Record the instant jump on reselection of the active Library page, including See all, after normal selection invalidates pending opens. Ordinary tab switches preserve position. Mac regressions pass. On iOS 26 confirm a single tap with the bar expanded and minimised, verify See all remains pushed, and compare the W9 metrics on the same seeded simulator. The fallback assumes a tap on a bar subview with Library still selected and no selection callback was an expansion. Verify that tapping gaps between items does not trigger a reset. No design-system change is proposed.
