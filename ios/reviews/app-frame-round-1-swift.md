# Slice 46 · App frame · Fix round 1

I addressed all eight review findings and both simulator findings. I used the Mac package tests, a mounted grid and Journal subscriber, and a constrained-width render of the source menu. The simulator build, outside-sandbox suite and phone acceptance remain with Claude.

## 1. Files changed this round

Paths are relative to `ios/`. Each name under Sources or Tests denotes a Swift file. This list excludes the predecessor's unchanged work.

| Directory | Files |
| --- | --- |
| YabaiKit/Sources/YabaiApp | AppJournalWarmup, LibraryRoute, LibrarySceneStorage, LibraryScreenBinding, LibrarySearchPanelHost, LibraryTopBar, ReaderDestination, ReaderFinishedHost, UnifiedReaderRoute, UnifiedReaderScaffold |
| YabaiKit/Sources/FeatureLibrary | LibraryScreen, LibraryScreenState, LibrarySeriesPage |
| YabaiKit/Sources/FeatureLibraryShelves | LibraryShelvesZone |
| YabaiKit/Sources/FeatureJournal | JournalFinishedScreen |
| YabaiKit/Sources/FeatureNavigation | SourceNavigationMenu |
| YabaiKit/Sources/YabaiUI | AppTabBar |
| YabaiKit/Tests/YabaiAppTests | AppFrameTests shared the graph and CBZ helpers. Added AppFrameRoundOneTests. |
| YabaiKit/Tests/FeatureNavigationTests | Added SourceMenuLabelTests. |
| YabaiKit/Tests/YabaiUITests | Added AppTabBarTintTests. |
| reviews | Added app-frame-round-1-swift.md. |

No change to the thin entry point in `Yabai/Sources/`, Xcode project, signing, dependencies, Android, docs or plan. No commit. The entry point already delegates to the shared root.

## 2. Kotlin coverage and fixes

Kotlin basenames refer to the Android app package unless a module is named. I reproduced each original failure before applying its fix. The series and tint checks first exposed the existing page construction and colour choice to the tests without changing their behaviour. I then strengthened the graph and mounted-view checks.

### 1 · Search from Journal and Settings

**Cause.** `LibrarySearchPanelHost.kt:57–83` consumes the active Library projection. The iPhone panel can open on two other destinations, where AppCore suspends that projection. The panel was receiving the last Library rows for every query.

**Fix.** `LibrarySearchPanelHost.swift` uses FeatureLibrary's `LibraryDerivedStateComputer.computeQuick` on the live source catalog, with the current filters, sort and progress. Cross-tab search clears the series scope and paging shortcut in its own input. It cancels superseded work in the graph's owner scope and clears obsolete results before Submit can use them. Cancel restores the opening query and leaves the original destination and series intact. Show all, tag and open outcomes enter the source library. Library's own series search stays scoped to the series.

**Tests.** `sourceSearchAndCancel` uses the real Grimmory catalog and both origin tabs. It checks one Cyrillic result, a rapid Submit on a miss, the completed empty result and Cancel. `settingsSearchIgnoresHiddenSeriesAndTracksCatalogChanges` checks a retained Kavita series, opening query, live catalog replacement and Show all.

**Remaining.** Native keyboard focus and the search-role tab animation need iOS.

### 2 · Completion after Back

**Cause.** `AppReaderCoordinator.kt:361–389` can publish after Back. `UnifiedReaderRoute.kt:263–278` still mounts Finished there. Swift discarded its presenter and the refresh gate stayed closed.

**Fix.** Moved the sheet above both destinations in `UnifiedReaderRoute`. The frame reconciles Finished by item ID, using the catalog or retained book. The root owns the saved draft and the host loads the book's colours from the shared palette cache. Back closes an open reader or dismisses a late completion directly if the reader has already closed. Swipe dismissal clears completion too.

**Test.** `lateCompletionHasADismissalPath` installs a Kavita CBZ, waits for hydration, stages a reader and stored-session flag on the graph's publication, requests completion, calls Back synchronously and awaits the real coordinator lookup. It checks refresh eligibility before lookup, the blocked state with a live presenter and eligibility again after the sheet's Back and dismissal callbacks. An early in-memory-only fixture raced catalog hydration, so the retained test writes the book to the real catalog first.

**Remaining.** Verify interactive Back and presentation timing on a phone. Like `ReaderFinishedHost.kt:30–36`, the host requires a resolvable current book.

### 3 · Live Read next

**Cause.** `ReaderFinishedHost.kt:33–42,106–125` resolves the next item independently of the current review. Swift stored it once in the retained sheet.

**Fix.** The next item is observable with a package setter. The frame refreshes it and the journal entry separately on each update. The sheet keeps its draft, focus and identity. If the target disappears during dismissal, the close callback clears completion.

**Test.** `finishedRefreshesNextWithoutLosingDraft` removes B while A has an unfinished private note, then restores B with a new title. It checks buttons, title, note text, open editor and object identity.

**Remaining.** Native sheet resizing after removal needs iOS.

### 4 · Paging, Filters and the results row

**Cause.** Swift treated window identity as screen identity. `UnifiedReaderScaffold.kt:423–440` changes the paging flow independently of `LibraryRoute.kt:417–426`'s screen key. Replacing the screen lost both the filter owner and the previous picks used in `feature:library/LibraryScreen.kt:368–389`.

**Fix.** The route updates the existing screen with its new input and window. Window changes reset the old top ID and alphabet sections. Paging observation and alphabet collection follow the window. The same filter overlay retains its facet and query as in `LibraryFilterSheet.kt:204–215`.

**Test.** `filterWindowChangeRetainsFacetAndScroll` mounts the real grid and filter host. It opens Genre, enters Fan, ticks Fantasy, changes the browse key, waits for the replacement window to load and checks the results command at index 1. It also checks the switch to an unpaged query.

**Remaining.** Verify the final native scroll offset and sheet animation on iPhone.

### 5 · Select outside the loaded page

**Cause.** The shelf menu used download availability and entry into selection checked only rendered books. `UnifiedReaderScaffold.kt:206–234,315–324` combines the loaded window and downloadable view items for paged grids.

**Fix.** The zone uses the home screen's eligibility callback. Both menu and action now check the same union by literal ID. Unpaged screens keep their rendered set. The callback avoids building the full deduplicated catalog for every shelf tile.

**Test.** `selectFromShelfBeyondLoadedPage` loads 180 of 220 real Kavita catalog items, invokes the enabled Recently Finished menu action on an eligible off-page book and checks its selected ID. Removing it from the view removes the enabled action.

**Remaining.** The native long press is specific to the iPhone.

### 6 · Journal lifetime

**Cause.** `AppJournalWarmup.kt:25–40` lives inside the shell in `UnifiedReaderRoute.kt:185–218`. The Swift modifier lived across pushes and started its delay or subscriber inside a reader.

**Fix.** Shell visibility gates both tasks. Leaving the shell cancels their work and clears local warmth and snapshot. Journal still subscribes immediately on return, and backgrounding pauses collection. The shared producer's existing grace period is unchanged.

**Test.** `journalDoesNotWarmOrSubscribeDuringReading` imports a real three-page CBZ, mounts the modifier and waits past 1.5 seconds. It checks cold state, returns to Journal for a full snapshot and reopens the book to verify that the active subscription's local state clears.

**Remaining.** No CPU or memory measurements.

### 7 · Series connectivity

**Cause.** Only home received the control from `LibraryTopBar.kt:147–159,188–215`. Kotlin uses it for series too in `UnifiedReaderScaffold.kt:636–650`.

**Fix.** Home and series use one route-provided badge. Offline calls the owner's Retry, Checking is passive, and Local, Online, Unknown and nonempty search omit the badge. The series page has a defaulted connectivity slot alongside Downloads and More, hidden during selection. The pending series also gets the badge.

**Test.** `seriesHasTheLibraryConnectionControl` checks the page constructed for a cached Salt issue, Offline and Checking slots, retry availability and suppression for query and Online.

**Remaining.** No network call or native toolbar tap.

### 8 · Independent home shelf selection

**Cause.** The scene saved only the browser. The browser also forwarded its kind into the home zone. `feature:library-shelves/LibraryShelvesZone.kt:61–62,132–136` saves a separate home choice per browse key. `LibraryRoute.kt:199–205` and `UnifiedReaderScaffold.kt:139–141,490–494` update the browser independently.

**Fix.** `LibraryScene` stores the zone's saved form separately as an optional field for older scenes. Matching context restores it even before the shelves populate. The browser no longer changes it.

**Test.** `homeShelfRestoresIndependentlyOfBrowser` selects Finished, changes See all to In progress, closes it and decodes the scene into a fresh frame. It checks both choices and reset on context change.

**Remaining.** OS-driven scene recreation needs iOS.

### 9 · Selected tab tint

**Cause.** The tab tint paints the selected icon and label. The old token is the selection background. On Paper that was pale blue on a light ground.

**Fix.** `AppTabBar` takes `navigationSelectedContentToken`, which resolves to **onPrimaryContainer** for ordinary themes (Paper `#09232D`, semantic `onSurfaceSelected`) and **onPrimary** for character themes. This follows `project/tokens.json`, the AppNavigationRail component and `core:ui-components/AppGround.kt`'s `appNavigationSelectedColors` as used by `AppNavigationRail.kt:113–120`.

**Test.** `tintUsesSelectedNavigationContent` checks the tint used by the tab bar across all 11 generated themes.

**Remaining.** The AppTabBar component guide still names the indicator fill. The design-system owner should update its iPhone tint sentence to the selected content roles. Check native glass in Paper and character themes.

### 10 · Stray mark on the source button

**Cause.** The narrow button wrapped and clipped the source name between the icons. A Mac render of the old Local button at 90 points showed the vertical stroke of the L and a fragment of the o below. At 100 points it showed L over an ellipsis.

**Fix.** The kit text button uses zero extra horizontal inset in this toolbar. The source name keeps its intrinsic width on one line, preserving the icon, name and chevron required by LibraryHome and AppTabBar.

**Test.** `narrowToolbarKeepsTheWholeSourceLabel` renders the real menu for every source and compares narrow and ideal dimensions. A temporary side-by-side render at seven widths from 90 to 141 points showed the complete revised Local label in every row. Removed the scratch test.

**Remaining.** Confirm the system toolbar allocation with Offline and Downloads on iPhone. The phone control has no Android counterpart.

## 3. Test accounting

The slice assignment remains 17 Kotlin cases. Of 11 unit cases in SourceStartRequestRestoreTest, SourceListOrderTest, LibraryRouteHeaderTest and LibraryScreenTransitionTest, two SourceListOrder cases belong to an earlier slice. The other nine have faithful ports. Six of eight instrumentation cases have partial Mac coverage in UnifiedReaderAppFlowTest and LibraryTopBarSearchTest. The new graph tests strengthen search coverage. Native gestures, focus, rendering and persistence through gesture Back still require device tests. The two omissions remain the obsolete detailed-card mode switch and LaunchSplashDrawableTest's Android vector inflation and eye opacity. No Kotlin case was removed, skipped or newly ported in this fix round.

Added **11 Swift tests** across three test targets, including a two-origin parameterized test. Nine are in YabaiAppTests, one in FeatureNavigationTests and one in YabaiUITests. No new skip or expected issue. The existing FeatureLibrary skips cover two iPhone-only lazy-grid probes. The three existing FeatureLibraryShelves skips have outdated Kotlin text expectations. YabaiUI still reports nine known issues in AppThemeAddedTests for Blueprint, Detective File and surface aliases.

## 4. Deviations and questions

The phone keeps its origin tab while searching and uses a separate invocation of the same Library projection for that panel. The root dismisses a late completion directly when Back has already removed the reader, avoiding a second navigation pop. A disappearing next target during sheet dismissal also clears completion. No new iOS-only API. The existing system toolbar, TabView, navigation destinations, SceneStorage and native sheets need the simulator and phone checks above. No new behaviour for Lists, no live servers, no Android execution and no changes requested to the plan beyond the status below. The one documentation question is the AppTabBar tint wording in item 9.

## 5. Commands and final output

Inspected `git status --short`, `git diff HEAD`, the untracked files, Kotlin, design references and previous reports. Formatted edited app hosts and new app and navigation tests with `xcrun swift-format format --in-place`. `git diff --check HEAD -- .` exited 0 without output.

The original seven graph checks failed with 16 issues. The separate pre-fix series, tint and source-label checks also failed. The temporary SourceLabelProbe passed after rendering both versions. The final focused run of AppFrameRoundOneTests passed all nine tests. Earlier SwiftPM invocations, including that focused run, emitted the existing ZIPFoundation Package.swift watchOS v4 deprecation. The dependency was left untouched. All six final target commands below exited 0 with no warnings. No unfiltered suite or simulator build was run.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test journalDoesNotWarmOrSubscribeDuringReading() passed after 2.595 seconds.
✔ Suite AppFrameRoundOneTests passed after 2.595 seconds.
✔ Test run with 60 tests in 12 suites passed after 2.595 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 2.382 seconds.
✔ Suite LibraryScreenTopContentTest passed after 2.385 seconds.
✔ Test run with 366 tests in 68 suites passed after 2.386 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test added_prefetch_delays_direction_dedupe_generation_and_variant() passed after 0.399 seconds.
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 0.400 seconds.
✔ Test run with 68 tests in 15 suites passed after 0.400 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test addedReadingAndShelfRenders() passed after 1.237 seconds.
✔ Suite JournalScreenRendersAddedTest passed after 1.238 seconds.
✔ Test run with 137 tests in 15 suites passed after 1.238 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureNavigationTests
✔ Test narrowToolbarKeepsTheWholeSourceLabel() passed after 0.110 seconds.
✔ Suite SourceMenuLabelTests passed after 0.110 seconds.
✔ Test run with 23 tests in 7 suites passed after 0.110 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.011 seconds.
✔ Suite ComponentRenderTest passed after 1.288 seconds.
━ Test run with 141 tests in 25 suites passed after 1.288 seconds with 9 known issues.

```

## 6. Proposed IOS_PORT_PLAN.md entry

Line 46 fix round 1 implemented all eight review corrections plus selected tab tint and source button layout. Eleven new Swift regressions. All six affected target filters passed on Mac. Keep line 46 open for Claude's outside-sandbox suite, simulator build and phone acceptance, especially cross-tab search, delayed Finished, paging and Filters, the active reader's Journal lifetime, shelf restoration and the native bars. Keep §31 Lists hosts on line 64.
