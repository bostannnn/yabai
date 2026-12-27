# A list’s page on iPhone and upright iPad

## What changed

- One scroll view holds the header and the books. The header scrolls only its excess height, then holds still and fades over three fifths of the remaining travel. The hidden header leaves hit testing and accessibility. The fixed bar takes its name when the header fades out or a tall title scrolls away.
- The sheet has a rounded top and fills the viewport even with one row. The books and selection tools share the section heading. At a text scale of 1.3 and above the heading scrolls with the covers. A hand-picked empty list gets a single drawing of fading cover outlines. Automatic lists keep their explanation.
- The first book’s colour stays behind the bar. Beside a rail it starts below the clock. High Contrast keeps the theme ground. The status bar follows the presented flight window in both directions, including a swipe and the halfway crossing for a fade.
- Opening a list disables the retained drawer’s search field and clears its focus. Re-enabling it leaves focus alone and preserves the query.
- The list pile starts with the next available unread book, wraps in list order and takes at most twelve distinct available books. Issue positions and progress come from the full catalogue. The header and both row captions use the Library’s reading status.

## Sources and differences

Covered the phone path in `UserListPage.kt`, `ListPagePhone.kt`, `ListPageSheet.kt`, `ListEmptyPlaces.kt`, `UserListHeader.kt` and `ListBooksHeading.kt`. Also covered `ListPagePile.kt`’s pure functions, `paneTargets` in `ListPanePlaces.kt` and the clock crossing in `ListFlight.kt`. The landscape pane, its live pile and its flight are part 2.

- The iOS Library decides pane width, including its short-window guard and wider large-type pane. On Android the window thresholds differ.
- The current Swift `LibraryPile` carries books and loading state. The list page owns the name. There are no pile fields for Android’s description, keep-front policy or full byline. No Library changes were made. Check these differences when connecting the landscape pane.
- The iOS bar keeps its existing actions. Edit and Keep the next 3 downloaded stay in the menu. The shorter “Continue · page N” and expandable description remain. The brief’s reading-status rule also applies to the two captions where `UserListBookTile.kt` still checks for a positive fraction.
- The iOS sheet uses the viewport and measured heading for its minimum height in place of a separate tail item. This follows the current two-layer Loop design over the older iPhone paragraph describing a pushed page with a small cover.

## Files

Under `YabaiKit/`:

- `Package.swift` copies the supplied `Tests/FeatureListsTests/Fixtures/ListPage.json`.
- `Sources/FeatureLists/` adds `ListPagePile.swift` and `ListHeaderPose.swift`. Changes are in `UserListBooks.swift`, `UserListPage.swift`, `UserListPage+Views.swift`, `UserListPageLayers.swift`, `UserListHeader.swift`, `ListFlight.swift`, `ListFlightParts.swift`, `ListFlightStage.swift` and `ListsScreen+Views.swift`.
- `Sources/YabaiUI/AppSearchField.swift` clears focus on disable.
- `Tests/FeatureListsTests/` adds `ListPagePileTest.swift` and updates `ListFlightTests.swift`, `LoopListPageRenderTests.swift` and `LoopListsOverviewRenderTests.swift`.

## Verification

The Android module has 100 unit tests. This slice covers all six in `ListPagePileTest` and all four in `ListPageLayersTest`. Eight cases port directly. Two adapt the name owner and pane widths to iOS. None of the ten were skipped. Added checks cover 60 pile fixtures, 204 header poses, 144 target sets, reading status, both clock paths and a hosted scroll with a body counter.

Ran from `ios/`:

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|YabaiUITests'
```

The first attempt compiled, then stalled before test discovery finished. Two samples showed the same helper waiting in the system temporary-file service. I stopped that helper and retried the same command outside the sandbox. The retry exited successfully. The nine known issues are existing theme expectations in `AppThemeAddedTests`. The layout, design and component rule suites passed without baseline changes.

```text
━ Test run with 260 tests in 46 suites passed after 2.731 seconds with 9 known issues.
✔ Test graphiteStageFromDrawerToGrid() passed after 9.790 seconds.
✔ Suite ListFlightRenderTests passed after 9.791 seconds.
✔ Test twoLayersScrollWithoutRebuildingThePage() passed after 10.781 seconds.
✔ Test drawers() passed after 11.131 seconds.
✔ Suite LoopListsOverviewRenderTests passed after 11.133 seconds.
✔ Test pages() passed after 14.926 seconds.
✔ Suite LoopListPageRenderTests passed after 14.927 seconds.
✔ Test run with 205 tests in 39 suites passed after 14.928 seconds.
```

I inspected all 14 captures in `YabaiKit/.build/loop-list-page/` at 393 × 852 points. Paper and Graphite each have open, half, up, pinned, empty, short and short-up views. In both themes the header stays put at half travel, the bar keeps its colour, the sheet meets it even with two books, and the jackets disappear beneath the controls without covering the rounded corners. I also checked the existing selection, accessibility-size and mid-flight renders. The hosted test checks that scrolling leaves the page body count unchanged and selecting keeps the first cover in place. The existing 500-book test checks lazy loading. `git diff --check` produced no output.

## Remaining checks and handoff

The tests run on macOS. No simulator, device, signing change or new iOS-only API. The phone uses the existing `LibraryFoldFontScale` and the existing status bar host. Still to verify on iOS are native keyboard dismissal and Back, touch and VoiceOver behaviour, clock contrast beside the rail, live Dynamic Type changes and performance with 5,000 books. No upright iPad capture was made.

For `IOS_PORT_PLAN.md`, record the phone and upright tablet list layers, shared pile calculations, clock timing and hosted checks as implemented. Leave the landscape pane, its flight and the on-device review open.
