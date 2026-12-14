# Slice 65 · Lists phone hosts · Fix round 1

All six regressions reproduced on macOS and passed after the fixes. The app suite now has 81 cases, including 21 in AppListsHostsTests. Native iPhone presentation still needs verification.

## Files and scope

Changed these files relative to YabaiKit/Sources in the existing uncommitted slice.

- YabaiApp — ListsRoute.swift, ListsTab.swift, UnifiedReaderScaffold.swift, LibraryScreenBinding.swift
- FeatureLists — UserListPageState.swift, UserListPage+Views.swift, ListsScreenState.swift, ListsScreen+Views.swift
- FeatureLibrary — LibraryScreenState.swift
- Tests — YabaiKit/Tests/YabaiAppTests/AppListsHostsTests.swift
- Created this report at reviews/app-lists-hosts-round-1-swift.md.

No changes to the Xcode project, signing, dependencies, Android, docs or port plan. No commit.

## 1. Confirm imported book removal

**Cause.** The list page dispatched the Library menu action straight to the owner's delete callback. The first tap removed the imported CBZ and its three pages. Android LibraryBookPage.kt lines 227–255 requires confirmation. ListsRoute.kt lines 679–695 covers the separate list membership action.

**Fix.** UserListPageState stages the item and callback. UserListPage presents LibraryDeleteImportedItemDialog on the pushed page. Cancel and outside dismissal drop the request. Confirmation checks the item ID and consumes the request before calling the owner. Changing lists clears pending removal. Membership removal and Undo are unchanged.

**Test.** `listCoverRemovalRequiresConfirmation` uses the real cover menu and an imported three-page book. The pre-fix probe waited for the deletion and failed the three-page and catalog checks. The final test counts calls while forwarding to the owner. Cancel leaves zero requests, three pages and a catalog entry. A second tap and confirmation issue one request and the document store and catalog both lose the book.

**Left.** Check native dialog placement and outside dismissal on iPhone. The Mac test drives the menu and dialog callbacks.

## 2. Preserve active list drafts

**Cause.** Search could replace an editor with a fresh call to openList, which clears both draft types. Android ListsRoute.kt lines 211–260 and 418–499 exposes editor actions while editing and Search on the overview.

**Fix.** Both editor destinations hide the iOS tab bar while editing. PhoneFrame declines Search while either draft is active. ListHosts ignores late Open and Edit results during editing. Its shared open-by-ID path returns to the current editor without resetting the same list.

**Test.** `searchCannotReplaceAnActiveEditor` opens First for editing from Search, renames it Draft, attempts Search, delivers a late same-list tap and an Edit for Second, then returns via the shared host. Both the original search transition and a separate pre-fix check of the shared return lost the editor. The fixed path retains editor identity and the draft name.

**Left.** Verify native tab-bar hiding and reappearance after Done, Cancel and swipe Back. The iOS-only API used here is `toolbar(.hidden, for: .tabBar)`.

## 3. Keep overview selection visible

**Cause.** ListsScreenState wrote selection before the host left Search. With First pushed, Second was selected behind the page and Back cleared it first. See ListsRoute.kt lines 295–326 and 418–422 and ListsRouteState.kt lines 91–114.

**Fix.** The overview menu omits Select several when a list is pushed. Its selection owner also rejects stale selection starts while retaining the ability to clear selection. Search stays available on an ordinary pushed page.

**Test.** `searchSelectionBelongsToTheVisibleOverview` checks the pushed-page result menu, invokes a previously captured selection action, and verifies that one Back pops First. From root Search the action selects Second, exits Search and shows the selectingLists bar. The pre-fix checks caught the hidden selection and extra Back.

**Left.** Mac exercises route Back. Native edge-swipe behavior remains an iPhone check.

## 4. Persist Clear during Add books

**Cause.** Clear was treated like an incremental filter change, so the saved LOCAL preference still held PDF after cancellation. UnifiedReaderScaffold.kt lines 476–477 routes Clear separately, AppLibraryBrowseController.kt lines 69–88 persists empty filters and AppListLibraryModes.kt lines 70–80 leaves Add books filters alone on exit.

**Fix.** LibraryScreenBinding sends Clear to owner.clearLibraryFilters. Incremental picks still use the existing persistence condition in LibraryRoute.applyFilters.

**Test.** `clearingFiltersWhileAddingPersistsOnlyTheClear` imports a CBZ and persists PDF. The temporary EPUB pick changes the live filters while the stored filter stays PDF, verified after a later sort write on the same queue. Clear and Cancel leave the live and stored filters empty. The stored-value check timed out before the fix.

**Left.** None for the callback and persistence behavior.

## 5. Reset the smart-list filter target

**Cause.** The retained Library screen carried the dismissed Pages chip target into New smart list. LibraryScreen.kt lines 213–221 and 941–952 starts with an empty target on fresh composition. LibraryFilterSheet.kt lines 205–214 and 246–247 gives an explicit panel precedence.

**Fix.** LibraryScreenState clears the chip target on an incoming list-mode filter request, on initialization or a new request during update. Ordinary chip opens and subsequent updates retain explicit navigation.

**Test.** `newSmartListStartsAtOverviewAfterPagesChip` opens the 1–10 Pages chip, updates and dismisses it, visits Lists and starts a LOCAL smart list. The sheet state built from the retained screen's panel and mode previously opened Pages. It now has no facet page and is titled New smart list.

**Left.** None for the state transition. The test checks the sheet owner rather than presenting a native sheet.

## 6. Restore the Compact gutter

**Cause.** Like LibraryHost, ListsTab delegates content spacing to the screen. LibraryScreen applies its gutter to the grid content. ListsScreen already subtracted two gutters for column sizing and padded its lazy stack, but the mounted Want to read cover landed at x = 0. Android ListsScreen.kt lines 123–126 and 181–185 uses the gutter inside the grid. The phone frame requires 16 points.

**Fix.** Moved the existing horizontal appGutter() padding inside each ListsScreen scroll target. This covers chips, headings, tiles, place rows and ListsSearchResults. Column sizing, the server strip's trailing overhang and the letter strip stay unchanged. No host padding was added.

**Test.** `listsOverviewCoverStartsAtCompactGutter` mounts the real ListsScreen and ListsSearchResults in NSHostingView at 393 points with an imported book in Want to read. A geometry probe in the cover slot measured x = 0 before and x = 16 after. The search cover includes the additional AppListRow panel inset. The list page, manual editor and smart editor each already apply appGutter() to their own VStack inside ScrollView, matching UserListPage.kt, UserListEditor.kt and SmartListEditor.kt.

**Left.** The page and editors were checked in source. Confirm their alignment and the chips and heading on the iPhone 17 simulator. The Mac measurement covers the overview and search covers.

## Kotlin coverage, tests and questions

The Kotlin references above cover the affected paths in app, feature/lists and feature/library. This fix round adds no new Kotlin port. The other slice 65 hosts are unchanged because the six findings do not affect them. The six Kotlin unit cases in scope were already ported in slice 37, four in AppListLibraryModesTest and two in AppListsCatalogDataTest. None skipped, weakened or duplicated. Added six Swift regressions using withFrame, the real graph, isolated stores and the production screen owners.

The phone keeps the Library cover menu and bottom Search on an ordinary list page. Android exposes list search on the overview. The phone hides the tab bar for the duration of editing, as it does for selection. No open behavior questions or design-system changes.

## Commands and final output

Inspected git status, git diff HEAD, untracked sources, reviews, plan, architecture, design and Kotlin references with git, rg, cat and sed. The initial focused run after compiling the probes ended with the following result.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppListsHostsTests
✘ Test run with 21 tests in 1 suite failed after 10.336 seconds with 13 issues.
```

All issues were in the six new cases. Also isolated the geometry and shared return with filters listsOverviewCoverStartsAtCompactGutter and searchCannotReplaceAnActiveEditor. The final four commands exited 0.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.070 seconds.
✔ Suite AppListsHostsTests passed after 4.187 seconds.
✔ Test run with 81 tests in 13 suites passed after 4.187 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Test "stored STUMP list entries and source choices are ignored and retained" passed after 0.663 seconds.
✔ Suite FeatureListsAddedTests passed after 0.664 seconds.
✔ Test run with 106 tests in 21 suites passed after 0.664 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 3.387 seconds.
✔ Suite LibraryScreenTopContentTest passed after 3.390 seconds.
✔ Test run with 366 tests in 68 suites passed after 3.391 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
✔ Test "no literal corner radii in screen code" passed after 0.377 seconds.
✔ Suite DesignSystemRuleTest passed after 0.377 seconds.
✔ Test run with 9 tests in 3 suites passed after 0.377 seconds.
```

FeatureLibrary skipped its two existing device-only tests for lazy-grid loading and delayed grid movement. No warnings in project code. SwiftPM emitted the existing ZIPFoundation/Package.swift:24:58 dependency warning about deprecated watchOS .v4. No warning suppression or dependency changes.

`git diff --check HEAD` and the following iOS syntax check exited 0 without diagnostics.

```sh
xcrun --sdk iphoneos swiftc -frontend -parse -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios26.0 YabaiKit/Sources/YabaiApp/ListsTab.swift
```

No full suite, app build, simulator, device or Android run. The syntax check does not type-check iOS-only code.

## Proposed IOS_PORT_PLAN.md update

Record line 65 round 1 as fixed for the five review findings and the simulator gutter issue. Six new regressions bring the list host suite to 21. Link this report. Keep full-suite, app build and iPhone acceptance pending Claude's checks. Leave phone parity boxes open until verified.
