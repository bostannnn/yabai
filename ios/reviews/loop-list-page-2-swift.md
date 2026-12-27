# A list’s page on a landscape iPad

## What changed

A nonempty list uses the Library’s reading pane when the available window admits it and the text scale is below 1.3. The page keeps its fold, front book and hidden setting with the open list. The stacked layout shares the same selection, filters, order sheet, grid, series rows, context actions and dialogs.

- The pile starts at the next available unread book and wraps in list order, including finished books. It uses up to twelve distinct available entries, including series for a server collection. The grid alone responds to narrowing and Hide finished.
- The app supplies catalogue items, display progress, display page counts and the journal sessions used for time estimates. A cancellable view task computes the pile off the main actor. Its key contains the name, unfiltered books and those values. Returning from a narrow window reuses the last applied result. The Library defers changes during a turn.
- The fixed row contains Back, the single-line name and count, the pane toggle, the joined commands and the menu. It shortens the name before moving the commands below. Picking replaces the row, retains its height and dims the inactive pile to 42%. The introduction, description and rules scroll with the books. Hiding the pane immediately gives the sheet the full width under the small continue bar.
- Read resolves the book in the open list. Details uses the item context. The long press offers Book actions and the direct menu, including selection in this list and the existing imported-book confirmation.
- For a visible folder, the page measures the pile before opening. The name stays on the sheet as it enters from the trailing edge. The covers use the pile’s displacement, scale, depth and shade. The drawing suppresses the matching jackets, borders and shadows until landing. Back and interactive Back sample the current pile again. A turned book outside the folder returns to slot zero. A missing folder fades. The rail keeps its clock ground.

## Files

Under `YabaiKit/Sources/` the new files are `FeatureLists/ListPageWide.swift`, `ListPanePlaces.swift` and `ListPileActions.swift`.

- `FeatureLists` also changes `ListPagePile.swift`, `UserListPage+Views.swift`, `UserListPageState.swift`, `UserListPageLayers.swift`, `UserListHeader.swift`, `ListFlight.swift`, `ListFlightParts.swift`, `ListFlightPlan.swift`, `ListFlightPose.swift` and `ListFlightStage.swift`.
- `YabaiApp/ListsTab.swift` supplies the input snapshot. `YabaiUI/AppCoverPile.swift` exposes the drawing’s pose and lets a transition temporarily own individual jackets. `YabaiUI/LoopListPageStyle.swift` owns the 26-point face.
- `FeatureLibrary/LibraryPileLayer.swift` only exposes `PileGround`, `PileField`, their initializers and their bodies to the package.
- Under `YabaiKit/Tests/FeatureListsTests/`, added `ListPageWideTests.swift` and `ListPageWideRenderTests.swift`. Updated `ListFlightTests.swift`, `ListFlightRenderTests.swift` and `LoopListPageRenderTests.swift` for the optional name and shared scene builder.

## Android coverage and differences

Covered `ListPageWide.kt`, `ListPanePlaces.kt`, `ListIntroduction` in `UserListHeader.kt`, the asynchronous part of `ListPagePile.kt`, and the corresponding paths in `UserListPage.kt`, `UserListActions.kt`, `ListBooksHeading.kt`, `ListFlight.kt`, `ListFlightPose.kt` and `ListFlightStage.kt`. Phone-only layout and unrelated list editors and storage remain as before.

- The brief sets the cutoff at 1.3. The Swift width helper can return a wider pane at or above that scale, so the page checks the cutoff before using the helper. Below it, the iOS Library determines width and minimum window height.
- As in part 1, the list owns its name and Keep the next 3 downloaded stays in the menu. The iOS Library supplies the byline and preserves a turned front book when it remains in a replacement pile. Android can request a full byline and disable that preservation. The iOS fold has no such options.
- The existing iOS folder window and clock timing are unchanged. The pane uses calculated positions in leading-edge coordinates in place of Compose layout callbacks. The current two-layer list specification takes precedence over the older pushed-page description.
- As in the supplied target fixtures, a hidden, unturned front absent from the folder has no matching return slot. After a turn the first slot is the fallback.

## Verification

The Android lists module contains 100 unit tests. Part 1 already covered all six pile tests and four layer tests, including the pane target cases. The new landscape composable has no additional Android unit tests to port. None of the brief’s cases were skipped. Added three Swift behavior tests and one hosted render test. The tests cover the row’s captions and edit actions, filter counts, pile order and progress changes, Read and Details, selection, the flight endpoints, hiding, rotation, text-scale fallback and grid evaluations.

Ran once from `ios/` under the build lock. The command exited successfully.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|FeatureLibraryTests|YabaiUITests|YabaiAppTests'
```

```text
━ Test run with 260 tests in 46 suites passed after 2.624 seconds with 9 known issues.
✔ Test run with 139 tests in 25 suites passed after 9.880 seconds.
Wide list paper grid evaluations during turn: 0
Wide list graphite grid evaluations during turn: 0
✔ Test run with 209 tests in 41 suites passed after 17.933 seconds.
✔ Test interactions() passed after 17.960 seconds.
✔ Suite FilterInteractionTimingTests passed after 17.964 seconds.
✔ Test closingDuringReversalSavesTheSamePositionAsStayingMounted() passed after 18.760 seconds.
✔ Suite LibraryViewportTests passed after 18.762 seconds.
✔ Test mountedCardStopsWhileCoveredDelaysAgainAndSettles() passed after 19.436 seconds.
✔ Suite LibraryMountedReselectionTests passed after 19.440 seconds.
✔ Test run with 527 tests in 98 suites passed after 19.440 seconds.
```

All 1,135 tests passed across the four targets. The nine known issues are in `AppThemeAddedTests`. The layout, design and component rule suites passed with unchanged baselines. `git diff --check` produced no output.

Inspected all ten `wide-*.png` captures in `YabaiKit/.build/loop-list-page/`. Paper and Graphite each have open, picked, hidden, narrow and right-to-left views. The host reserves the rail’s 92 points and 24 points above the content. The wide window is 1180 × 820 and the narrow one is 800 × 820. Selection keeps the first cover within one point of its position. The hidden pane leaves five columns in place of three. The larger right-to-left example preserves the count while shortening the name. The host simulates the inset and does not draw the system clock or navigation rail.

## Remaining checks and handoff

The run was on macOS. No simulator, device, signing changes or new iOS-only APIs. The page uses the existing iOS font-scale wrapper, pile gesture handling and status-bar host. Still to check on iPad are the live edge swipe and landing during a turn, the tactile and VoiceOver order of the controls, the narrow two-row command layout, High Contrast, Reduce Motion, and actual clock and rail contrast. No live server was used.

For `IOS_PORT_PLAN.md`, record the landscape list pane, hidden continue bar, pile flight and hosted coverage as implemented alongside part 1. Keep the iPad walkthrough and owner visual review open.
