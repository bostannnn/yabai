# Stage 2 · iPhone Filters, Sort and smart lists

26 December 2026 · Brief 2 of 3

## Changes

- **FeatureLibrary.** Added `LibraryFilterControls`, `LibraryFilterCovers` and `LibraryFilterFoot`. Updated the `LibraryFilterSheet*`, `LibraryFilterOverview*`, `LibraryFilterSections*` and `LibraryFilterFacetPage*` models and views, `LibraryFacetButtons`, `LibraryPagesFilterSection+Views`, `LibrarySavedListSummary`, `LibraryBrowseControls+Views` and `LibraryTopBarControls+Views`. The overview remembers its top section. The rail keeps a letter when its only value moves to Selected. Length commits on release, focus loss or Done.
- **Covers.** `LibraryScreenState` caches one index per library pool. Indexing runs off the main actor. Rows reserve jacket space. Visible groups request missing covers through `VisibleResolvedLibraryCover` without read badges. Counts, progress and the three header books follow the current selection.
- **Lists and kit.** Updated `NewListDialog`, `SmartListEditor`, `UserListEditor` and `UserListPage` to use the reading serif for names. Updated `LoopNameField`, `AppCheckRow`, `AppTimeline`, `LoopCatalogControls`, `LoopFacetButton`, `LoopJackets` and `AppLetterStrip`. Removed `AppCoverStack`, `AppTileGrid`, `AppLetterGrid`, `AppFacetValueRow` and their obsolete tests.

## Parity

Compared `93b07d8a..3cb10d36` and the current Kotlin files named in the brief, including `SavedFilterSummary.kt` and `LibraryBrowseControls.kt`. Long rows use the requested three covers. Kotlin currently defaults to two. The genre grid uses two. Kept the iPhone close labels, hidden picks, In progress semantics, tag long press, docked layout and shelf ordering behaviour. Loop governs styling. The English fixture uses its own number locale. The app keeps device formatting for page ranges.

All **17** behaviours in the four requested Kotlin suites are covered. Three cover cases, eleven overview cases and two group cases are in the matching Swift tests. The existing `LibraryWindowBadgesResolveTest` covers the remaining case. Its Kotlin change drains the Android main looper during teardown. Swift has no corresponding step. The two separate `LibraryFilterBackTest` cases exercise Android's back dispatcher and were skipped. Swift checks page navigation and returning to the overview.

`LibraryFilterOverviewFixtureTest` checks all 269 requested outputs from the unchanged fixture, including 32 cover lookups over seven books. `readState` stays with brief 3. Added cache, visibility, rail and focused-number checks. `LibraryFilterRenderTests` mounts six scenes in Graphite and Paper at 375 and 402 points, default and accessibility 3. The 48 PNGs go to `YabaiKit/.build/filter-renders/`. Updated the screen, Loop catalog, facet and kit component tests.

## Verification

The four Mac targets passed with 975 tests and nine existing theme issues. The sandboxed app import tests stalled reading file metadata, so the final run used the same command outside the sandbox. In `LoopCatalogRenderTests` the timeline edge now has to match an isolated dot, with at most 1/255 alpha at the edge and zero in the adjacent gap. The Mac renderers differed by one alpha unit there. The timeline geometry is unchanged.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureListsTests|YabaiAppTests'
━ Test run with 226 tests in 39 suites passed after 1.793 seconds with 9 known issues.
✔ Test run with 133 tests in 23 suites passed after 10.602 seconds.
✔ Test run with 144 tests in 29 suites passed after 3.786 seconds.
✔ Test run with 472 tests in 89 suites passed after 16.274 seconds.
```

`git diff --check` passed. Updated the iPhone walks in `LoopAcceptanceTests`, `LoopCatalogWalkthroughTests`, `W1LibraryTests` and `W6MeasureTests` for renamed controls, Series, Set in, When, Length and the page Done identifier. No simulator or iOS build. No new iOS-only APIs. Check the existing number pad toolbar and keyboard avoidance, VoiceOver, actual cover downloads, rail and scroll position during picks, and docked presentation on device. The Mac renders use a stub cover provider and verify visibility callbacks.

**Suggested IOS_PORT_PLAN.md update.** Brief 2 implemented and checked on Mac. Device checks remain. Search, empty pages and the fixture’s `readState` belong to brief 3.
