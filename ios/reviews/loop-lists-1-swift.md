# Lists 1 · The drawer

## What changed

- New YabaiUI files AppFolderDrawerPose and AppListFolder implement the sliding stack,
  Manrope labels, fanned jackets, quiet outlines, contrast treatment and press lift.
  AppListFolderSize exposes cover(_:width:) and name(width:) for the opening transition.
- In FeatureLists, ListsBrowse, ListsCells, ListsCellPresentation, ListsScreenState and
  ListPreviews now prepare uncapped places, headings, blanks, words and book snapshots.
  New ListFolders, ListsDrawer, ListsPile, ListsScroll and ListFolderTones support the
  changes in ListsScreen+Views and ListsParts+Views. Search and folds still use rows.
- YabaiApp ListsTab and ListsRoute supply the opaque header and ShelfRow art. The
  3× request is 360 × 540 for a jacket of at most 240 × 360 pixels.
- AppMovingLine.swift is the existing component from the repository's AppReaderProgressTrack.
  That file was already staged for deletion. ReaderOpeningLayer still needs the line at 161.
  The staged deletion and the reader edits are unchanged. Keep one definition at integration.

## Android and Loop

- Covered AppFolderDrawerPose.kt, AppListFolder.kt, ListsBrowse.kt, ListsCells.kt,
  ListsDrawer.kt, ListFolders.kt, LibraryCoverTones.kt and the drawer in ListsScreen.kt.
  ListFlight, ListFlightPose and ListFlightStage belong to brief 3.
- Android takes precedence over the prototype for two-line names and four sliding edges.
  The phone keeps Reading order before places. Short landscape uses the smaller dimensions.
  Accessibility text on phone uses independent lazy lines with the fan below the words.
- Each overlapping band has one lazy row. Only the visible range plus its small buffer
  builds art. Visual effects handle motion. Scroll bookkeeping retains line index and
  offset separately from the front folder used by the letter strip.
- Library's placeholder helper is internal. Lists matches its seed and swatches locally
  with a parity test. A shared package-visible helper would remove that duplication.
- The existing Finished builder already supplies newest-first DateAdded entries.
  As in Android, a series changes the unit from books to titles.

## Verification

- FeatureListsTests adds AppFolderDrawerPoseTest and ListsDrawerTests. Updated
  ListsBrowseTest, FeatureListsAddedTests, ListsScreenOwnersAddedTest, ListsScreensRound2Test,
  ListsScreenRendersAddedTest, LoopListsReviewTests and LoopListsOverviewRenderTests.
- All 7 Kotlin pose tests ported. All 11 Kotlin browse tests retained, including the
  updated uncapped overview. No skips in those ports. Added range sweep, large catalogs,
  cover requests, columns, position, letter jumps, text, contrast, palette and geometry cases.
- Ran `scripts/kit-test.sh --filter 'FeatureListsTests|YabaiUITests'` under the required
  shared lock. Final summaries from the Mac run follow.

```text
✘ Test run with 252 tests in 44 suites failed after 2.879 seconds with 10 issues (including 9 known issues).
✔ Test run with 163 tests in 31 suites passed after 5.758 seconds.
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)
```

- FeatureListsTests passed. The one unexpected YabaiUITests failure is
  DesignTokensTests.sourceProvenanceMatchesIncludingUsageAndSchema. Verified with
  git show and shasum that HEAD already has the mismatch (tokens.json a5eb4271,
  generated cb6efbc2). Both files are outside this brief. Nine theme issues are marked
  known. ZIPFoundation also warns about an old watchOS deployment version.
- Inspected all eight Graphite and Paper PNGs in YabaiKit/.build/loop-lists-overview.
  At 393 × 730, few shows the empty outlines and Finished, middle restores list 101
  with four edges above, and accessibility puts jackets below text. At 1080 × 730
  the three places align in columns. Hosted tests also limit art requests to the window.
- git diff --check passed. No simulator, xcodebuild or commits.

## On the simulator

- Check safe-area clipping under the opaque header, landscape rotation, letter dragging,
  return from a list, tapping exposed edges and reordering after pin, sort or creation.
- Verify VoiceOver actions and the iOS-only contextMenuPreview shape, press lift,
  Reduce Motion, live cover loading and fast scrolling with Instruments.
- IOS_PORT_PLAN can record Lists drawer implemented, Mac renders inspected and phone
  checks pending. The list page and the opening transition remain for briefs 2 and 3.
