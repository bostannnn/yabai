# Lists 3 · A folder becomes its page

## Changes

- FeatureLists replaces ListsPageOverlay with ListFlightStage, ListFlight, ListFlightPose,
  ListFlightPlan and ListFlightParts. The drawer stays mounted. The stage retains the
  outgoing page, including its scroll view, until the closing spring finishes.
- ListsPile, ListsScreen+Views and ListFolderTones track the exact section and slot.
  ListFolderImages keeps the decoded pictures with their visible folder. The moving
  jackets use those pictures or the memory cache without starting a download.
- UserListHeader, UserListPageLayers and UserListPage+Views measure the name, sheet
  and grid in stage coordinates. The page uses libraryGridColumns with the saved size.
  ListFolderPlace uses the drawer metrics and scales around the top centre.
- ListsRecency, ListsBrowse, UserListBooks and YabaiApp/ListsRoute keep the ordering
  clocks for one visit. A book or editor leaves them intact. Pin and Hide remain live.
  ListsTab connects Back and the edge gesture. No changes to YabaiRoot or the tab bar.
- ListsParts+Views, ListsScreen+Views and ListsScreenState keep a slim row first.
  It reads “Continue · <list>”, the book title and “Book N of M”. The entire row
  continues reading. This replaces “Reading order · book N of M”, “Next:” and the
  separate “Continue” button. No identifiers changed. The page action remains “Back”.
- Renamed YabaiUI/AppFolderDrawerPose and its FeatureLists test to AppFolderDrawerMetrics.

## Android and Loop

- Covered ListFlight, ListFlightStage, ListFlightPose, ListPageSheet, ListFolders,
  UserListHeader, UserListBookTile, ListPageRoute, ListsRecency, ListsBrowse,
  ListsRoute, UserListBooks and ListsCellContent for this change. The row itself
  comes from ListsParts.kt on the Android branch. Existing drawer logic is retained.
- SwiftUI layout callbacks replace Compose frame waits. The single progress value
  drives the window, jackets, name, sheet and fades. A second list waits for the
  first to close. A fresh Back measures again. Search, links and new lists fade.
  Restoring or returning settles immediately. Reduce Motion waits for swipe commit.
- As requested, the iPhone corner grows from 26 to 46 instead of going square.
  The other ramps and the 60% swipe share follow the refreshed Kotlin reference.

## Verification

- The finished Android Lists branch has 89 unit test annotations. This change ports
  both ListFlightPoseTest cases and the new ListsDrawerTest recency case. No skips.
  The other drawer cases and seven metrics cases were covered in brief 1.
- Added ListFlightPoseTests, ListFlightTests, ListsRecencyTests and ListFlightRenderTests.
  Updated ListsScreensRound2Test, LoopListPageTests, LoopListPageRenderTests and
  LoopListsOverviewRenderTests. The hosted stage uses the real drawer and page.
- Inspected nine Graphite captures in YabaiKit/.build/loop-lists-overview at 0, 1,
  15, 35, 60, 85, 99 and 100 percent, then settled. No lower-edge spill, long
  crossing of a jacket or endpoint position jump in these frames. The Mac window
  has square corners after settlement. The iPhone screen supplies the final rounding.
- Two iPhone drawing choices preserve the handoff. The moving title carries a small
  patch of page ground where it crosses drawer labels. Number and finished badges
  fade onto the moving jackets with the rest of the page, before the grid takes over.
- The live hosted Back test caught a delayed completion and lost lazy grid frames.
  Retained the measurements during travel and used the window's 0.0005 threshold
  alongside SwiftUI completion. The test checks both springs and all three destinations.
- The sandboxed build succeeded but LaunchServices stalled during app fixture imports.
  Stopped that run and repeated outside the sandbox with the same lock and build folder.
  ZIPFoundation warns about an old watchOS deployment version. No new warnings.
- Ran `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|YabaiAppTests'`.
  Final summaries for YabaiAppTests and FeatureListsTests follow. `git diff --check` passed.

```text
✔ Test run with 133 tests in 23 suites passed after 9.062 seconds.
✔ Test run with 188 tests in 37 suites passed after 14.052 seconds.
```

## Phone checks and plan

- No simulator or xcodebuild by request. Check the existing iOS-only edge recognizer
  during reversal, fast re-taps, the editor and reader round trips, VoiceOver focus,
  Dynamic Type, rotation, safe areas and the tab bar. Check live remote and local covers.
  No new UIKit API. The Library branch owns the status-bar ink and shared layers.
- IOS_PORT_PLAN should record the Lists flight and visit sorting, with phone checks
  and Library integration pending. The plan and Android sources are unchanged.

## Changed in review

- The page has the folder's own field (LoopCoverField) behind its bar and header instead of a flat colour. During the
  flight the field grows with the window (FlightPart.field), so the folder doesn't turn dark on its way.
- The moving title lost its patch of ground. ListFlightPose.nameTop keeps it inside the window instead.
