# Stage 2 · iPhone Search and empty pages

26 December 2026 · Brief 3 of 3

## Changes and parity

- **Search.** Ported `LibrarySearchPanel.kt`, `LibrarySearchPanelParts.kt`, `LibrarySearchResults.kt`, `RecentSearchCovers.kt` and `LibrarySearchPanelHost.kt` across `LibrarySearchPanel+Views`, `LibrarySearchPanelState`, both `LibrarySearchResults` files, new `RecentSearchCovers` and `LibrarySearchPanelHost`. The iPhone keeps its page, top field and pinned footer. Six recent books switch from three columns to rows at 1.4×. Picking books keeps check rows. Search shows up to three jacket rows and 50 books, with the full count in Show all. The grid retains its separate chip strip.
- **Covers.** `LibraryFilterCovers` shares the library’s index for the same pool. Different pools get their own index. Comparison and preparation run off the main actor independently of suggestions. Visible books and jackets request missing covers, including in `LibrarySeriesPage`.
- **Empty pages.** `LibraryEmptyState+Views` follows `LibraryEmptyState.kt`, including `emptyViewCopy`, Show all titles, Clear search and the source actions. Search and long sections use `LoopEmptyMessage`. `LibraryFilterSections+Views` identifies the long section’s Clear search for walks.
- **Lists.** Neither the checkout nor `3cb10d36` uses `LoopEmptyMessage` in Lists. Matched the four Kotlin files in their Swift `+Views` counterparts. `ListsScreen` and `SmartListRuleSheets` use muted text. `UserListPage` and `SmartListEditorParts` use a settings row in a panel. Kept Android’s existing ways back.
- **Kit.** Updated `AppSearchPanel`, `AppMarkedText`, `LoopLibraryControls`, `LoopBookControls`, `AppJournalMetrics` and `UnifiedReaderThemeTokens`. Used Loop typography and the brief 1 book row. Mac renders opt into simulated phone text scaling. iPhone uses native Dynamic Type.

## Remaining AppEmptyState calls

| File | Calls | Why they stay |
|---|---:|---|
| LibraryShelfItemsSheet+Views | 1 | Kotlin’s ShelfBrowserEmptyState keeps the drawing and Clear search or Back to library. |
| JournalPanels | 2 | JournalEmpty.kt keeps the waiting-hours drawing with or without an action. |
| LibraryPagingRecovery | 2 | iOS page read and refresh failures offer Try again. |
| YabaiRoot | 1 | App startup failure gives restart instructions. |
| SourceStartRoute | 1 | Import progress offers Cancel. |
| KitGalleryPartTwo | 1 | Gallery specimen for the component. |

## Verification

Of 269 Library Kotlin unit tests, this slice changes one. Ported 1/1 in `LibrarySearchReadStateTest`, none skipped. `LibraryFilterOverviewFixtureTest` checks all 15 read states. Updated `LibraryCardAccessibilityTests`, `LibraryScreens2SearchTagsAddedTests` and `LoopCatalogTests`. New `LibrarySearchRenderTests` checks suggestion order, index reuse and replacement, single visible cover requests and lazy loading. All 32 renders are in `YabaiKit/.build/search-renders/` (four states, Graphite and Paper, large and accessibility3, 375 and 402 pt). Covers use test providers.

Updated existing walks in `LoopAcceptanceTests`, `LoopCatalogWalkthroughTests`, `LoopJournalListsWalkthrough`, `W1LibraryTests`, `W6MeasureTests`, `W12ReaderSheetsTests` and `WalkSupport`. No new walks. No simulator or iOS build. Verify keyboard avoidance and drag dismissal (`.scrollDismissesKeyboard(.immediately)` is the new iOS-only call), real covers, VoiceOver, Dynamic Type and sheet dismissal on iPhone.

The sandbox stalled in LaunchServices during import. The serial group and full package ran outside the sandbox. Across 4,118 tests in 28 targets, one height check failed. Moved the catalogue inset into the first layout pass and reran both affected targets with the assertion unchanged. Nine existing theme issues remain.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'SetupImportNavigationTests' --no-parallel
✔ Test run with 3 tests in 1 suite passed after 0.277 seconds.

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh
✘ Test run with 476 tests in 90 suites failed after 17.577 seconds with 1 issue.
…
✔ Test run with 587 tests in 95 suites passed after 1.029 seconds.
Note: Some test targets reported failures:
  - FeatureLibraryTests (Swift Testing)

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests'
━ Test run with 226 tests in 39 suites passed after 1.616 seconds with 9 known issues.
✔ Test run with 476 tests in 90 suites passed after 14.387 seconds.
```

**Suggested IOS_PORT_PLAN.md update.** Stage 2 shared kit, Sort, Filters, Search and empty pages implemented and checked on Mac. iPhone walks and device checks pending.
