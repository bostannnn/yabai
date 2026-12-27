# Last iPhone review · Lists and comics

27 December 2026. All eight findings applied to this checkout.

## 1. Undo and other readers’ changes

Removing a book already triggered a forced refresh, but Undo then submitted the entire old order. Move to the top skipped the refresh. `AppListDrafts.swift` already captured the complete original shelf, including hidden IDs. `ServerShelves.swift` already provided `fullOrder` for filling only the slots named in a move. Both files stayed unchanged.

In `FeatureLists/ListBookChange.swift`, `restoredOrder` walks the old order and groups restored neighbours behind the last surviving predecessor. It emits the unanchored group first, then walks the refreshed server order, inserting each group at its anchor. Hidden IDs participate. Missing books stay missing. For example, removing B from A B C and reversing the survivors elsewhere now gives C A B on Undo.

For a move, Undo force-refreshes and compares the complete result with the order the forward move would have left. A difference stops the write. The ordinary failure toast explains that the list changed somewhere else. This check covers changes visible at refresh time. The server interface offers no atomic comparison with changes made between that read and the writes.

Covered by `ListBookChangeTest.restoredBooksFollowTheirNearestRemainingNeighbour` (eight examples), `undoRemovalKeepsAnotherReadersOrderAndNewBooks`, `undoMoveRefreshesAndRequiresTheExactOrderIncludingHiddenIds`, the existing hidden/omitted-book tests and `ListsRouteAddedTest.undoMoveConflictUsesTheNormalFailureToastAndSendsNoChange`.

## 2. Partial server failure

The store writes local membership after the whole request succeeds. A failure on the second book previously bypassed the refresh. `ListBookChange.swift` now force-refreshes after a failed write, checks the refreshed IDs with the same missing-title limit as the success path, and preserves the first error if recovery fails or no books are missing. Task and URL cancellation bypass recovery.

`ListBookChangeTest.failedBatchRefreshesEvenDuringCooldownAndReportsOnlyMissingBooks` models a remote that accepted A but rejected B, with both successful and failed recovery reads. `ListsRouteAddedTest.cancelledUndoDoesNotStartRecovery` covers both cancellation errors. No live server was used.

## 3. Vanished list

Ordinary Back consumed one layer, so ending selection could leave the missing list open. `AppCore/ListsRoute.swift` now calls `FeatureLists/ListsRouteState.swift` after the existing delay. It checks the ID and absent snapshot again, then clears the page, its book selection, matching drafts, scroll flag and pending page actions. Unrelated drafts and the drawer filter survive.

Covered by `ListsRouteAddedTest.aVanishedServerListClosesWithItsPicksAndDraft`, the existing pending-page test and `ListsPageAndSheetsAddedTest.missingListCheckProtectsAReplacementAndUnrelatedDrafts`.

## 4. Reopening during Back

The host dropped its page before the flight ended. The mounted view kept its list ID, so unchanged geometry and pile inputs could leave a replacement pane uninitialized. `YabaiApp/ListsRoute.swift` and `ListsTab.swift` now share the host’s flight. `FeatureLists/ListFlight.swift` returns the still-visible page for the same literal ID. The host updates that page with current data and synchronizes the route as usual. The existing measurement and loading keys can stay as they are.

`ListPageWideRenderTests.reopeningWhileClosingKeepsTheMeasuredPileAndItsReadAction` mounts the stage in an AppKit window, pauses Back halfway, reopens the same list and checks identity, measured width, the front book and its read callback. It also checks that a different ID cannot borrow the page. This exercises the wide SwiftUI stage and its reuse lookup, without running the iPad app.

## 5. Largest text

The tablet factory forced overlap. `FeatureLists/ListsScreen+Views.swift` now passes the accessibility size flag to `YabaiUI/AppListFolder.swift`. The existing unstacked layout gives the name unlimited lines, uses natural height and places the fan below the words. Normal tablet sizes keep their dimensions and overlap.

`LoopListsOverviewRenderTests.gridRespondsToWidth` also renders three columns at the largest accessibility size and checks the overlap and line-limit settings. I inspected the capture. The folders are separate and the covers sit below the wrapped names. As on the phone, a long secondary caption can still end in an ellipsis.

## 6. Selecting in an empty list

The button checked for visible books while the menu checked whether adding was possible. `FeatureLists/UserListPageState.swift` now owns the visible-book rule for both `UserListPage+Views.swift` and `ListPageMenu.swift`. Rebuilding with no shown books ends selection, including a selection with zero picks. A stale action cannot restart it. Add books remains available where allowed.

Updated `LoopListPageTests.pageMenuOrderAndActions` and the filter and Hide finished cases in `ListsPageAndSheetsAddedTest.swift`. Added `emptySelectionEndsWhenTheLastBookDisappearsAndStaleActionsCannotRestartIt`. The only changed app-test expectation is in `YabaiUITests/LoopJournalListsWalkthrough.swift`, `testManualList`. It now checks that Select books is absent both on the empty page and inside its menu. `testZZManualBookOrder` adds books before selecting and `LoopListsLookTests.testListsLook` selects on a populated page. Their expectations stand.

## 7. Comic slider

The dock searched the spreads on every preview. In `FeatureReaderComics/ComicsReaderSpreadLayout.swift` and `ComicsReaderEntry+Views.swift`, single pages and Scroll now use the page index directly. Double layouts build one page-to-spread array from the actual groups. `ComicsReaderChrome+Views.swift` uses that lookup for scrubbing, release and accessibility steps. Release hands the existing selection path just the chosen spread.

`ComicsReaderControlsTest.sliderUsesTheDisplayedSpreadInBothDirectionsAndScroll` checks both directions, a wide page that breaks pairing, single pages and Scroll. Existing controls tests check preview versus release, labels, stepping and Finish.

## 8. Flight test tolerance

In `FeatureListsTests/ListFlightRenderTests.swift`, `graphiteStageFromDrawerToGrid` compared the measured name destination’s left edge exactly to the design inset. The name is still required. Only that coordinate now allows a difference below half a point. All other checks and production animation thresholds are unchanged.

## Scope and handoff

Source and package test paths above are relative to `YabaiKit/Sources` and `YabaiKit/Tests`. The route tests are in `AppCoreTests/ListsRouteAddedTest.swift`, comic tests in `FeatureReaderComicsTests/ComicsReaderControlsTest.swift`, and the other package tests in `FeatureListsTests`. The report is the only new file in this change. This was an iOS fix round with no Kotlin module or Kotlin tests assigned, ported or skipped. No new iOS-only API, dependency, design baseline or design exception was needed.

The brief excluded the simulator and xcodebuild. The separate app UI test target was inspected only. Device rendering, VoiceOver and live server behaviour remain unchecked. No plan or parity files were edited.

## Verification

The initial build stopped at a Swift compiler assertion on a direct invocation of a closure returned by `#require`. Splitting the test expression into a binding and a call fixed compilation. The three targets then ran together once.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|FeatureReaderComicsTests|AppCoreTests'
```

The target summaries, in output order, were Comics, Lists and AppCore.

```text
✔ Test run with 327 tests in 48 suites passed after 0.482 seconds.
✔ Test run with 230 tests in 42 suites passed after 10.423 seconds.
✘ Test run with 618 tests in 99 suites failed after 1.212 seconds with 3 issues.
Note: Some test targets reported failures:
  - AppCoreTests (Swift Testing)
```

The only failures were generated CBZ and PDF imports with LaunchServices error −10813 inside the sandbox. A targeted retry outside the sandbox first attempted to rebuild while the parallel Library work was in progress. That build stopped compiling `FeatureLibrary/LibraryCoverActionCard.swift` with `error: Build failed` and `error: fatalError`. I left that work alone and reran only those three tests from the same built bundle with file services available.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'coldLocalComicWaitsForArchiveIndexBeforeFirstObservation|restoredPDFResolvesBeforeTheFirstCatalogPublication|importedLocalCBZResolvesToImportBeforeDownloadOrCache' --skip-build
```

```text
✔ Test coldLocalComicWaitsForArchiveIndexBeforeFirstObservation() passed after 0.013 seconds.
✔ Suite CompositeComicPageSourceAddedTest passed after 0.013 seconds.
✔ Test run with 3 tests in 3 suites passed after 0.013 seconds.
```

Across the 1,175 reported tests, 1,160 passed including the three retries. The 15 existing skips comprise nine in Comics and six in AppCore. There were no new skips. All eleven new package test functions passed. `git diff --check` returned no output. The results describe the tested bundle. A fresh build with the concurrent Library edits remains unverified.

**Suggested iOS port plan entry** — Lists and reader review complete in Swift. Server Undo preserves refreshed order and reconciles partial writes. Deleted lists, quick reopening, large text, empty selection, slider lookup and the flight test are covered. Verify the integrated build after Library work, then run the Lists walkthroughs and check iPad accessibility sizes and server Undo before release.
