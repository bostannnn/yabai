# Brief 2 of 3: Filters, a long section, Length, Sort and a saved filter (iPhone)

For a fresh Codex session, 26 December 2026. Brief 1 (`loop-search-1-kit-brief.md`, report `loop-search-1-kit-swift.md`) is built: read the report, use its pieces.

**Rules** as in brief 1: a personal project; no skills from your global instructions, no work tools, nothing outside this repository; read `AGENTS.md`; write only under
`ios/`; no commits, no stash, no simulator, no `xcodebuild`; builds and tests through `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '…'`; leave `YabaiUITests/ZDriverScratch.swift` alone.

**The specification** is the Kotlin, tests included:

```bash
git diff 93b07d8a..3cb10d36 -- ../feature/library ../app/src
```

then `../docs/design/system/project/components/LibraryFilters/README.md` and `AppRangeSlider`, and "Search, filters and sort" in `../docs/design/loop-system/implementation/STATUS.md`.
Read the whole current Kotlin file, not only the diff, for `LibraryFilterSheet`, `LibraryFilterControls`, `LibraryFilterOverviewModel`, `LibraryFilterOverviewSections`, `LibraryFilterSections`,
`LibraryFilterFacetPage`, `LibraryPagesFilterSection`, `LibraryFilterFoot`, `LibraryFilterCovers`, `SavedFilterSummary`, `LibraryBrowseControls`. Port words, order and counts exactly.

## What to build

**1. The logic.** `libraryFilterOverviewOrder`, `opensInPlace`, `sectionLabel`, `libraryFilterRowPicks`, `libraryFilterSectionOptions`, `libraryFilterSeriesLine`, `libraryFacetLetterStarts`,
`OpenValueLimit`, `RankedOncePanels`, and `LibraryCoverIndex` with `LibraryFilterCovers`, in place of `LibraryFilterSeriesCovers`. `LibraryFilterTiles`, `libraryFilterTiles`, `libraryFilterLetters`,
the group captions and everything else the Kotlin dropped go, with their tests.
- The index is worked out once per library away from the main actor and never holds up the sheet: rows come first and keep the covers' room.
- A cover that the grid has not shown yet is fetched when its group comes into view: `VisibleResolvedLibraryCover` with `LibraryScreenState.onCoverVisible`. Today Filters shows letters for them. That is a fault to fix.
- Only the rows in sight build covers: long sections are lazy.

**2. The overview.** Reading status as `LoopCountBands`, Genre as two columns of `LoopJacketChoice` with "All 19", Library, Format and Location as `LoopFacetButton`s, then a row for each longer section with what is
picked in it or how many values it has ("None", "Any"). A section or value that was there when Filters opened keeps its place (`LibraryFilterOffered`). Find's matches as `AppCheckRow`s with covers and marked letters.
What is picked stands in one row under the find field with "Clear all". Three covers of the books that are left beside the title, not at accessibility sizes. The foot: "Save as list" beside "Show 36 books", stacked at large text.

**3. A long section.** Rows with three covers and "8 books", series with "12 of 41 read"; Selected pinned on top; letters and the Library's own rail (`AlphabetNavigationRail`) from more than 20 values; Set in by size with share bars;
When as the timeline; "No matches" with the quiet Clear search. The search field asks "Find a genre". Done in the foot, Clear in the header.
The rail, the first row and the picked rows must not jump when a value is picked or dropped.

**4. Length** as one page: the four lengths, two large numbers, bars, slider, scale, how many books are left, the switch for unknown lengths. It applies when a handle is let go or a number is entered; Done closes. The number keyboard must not cover the field or the foot.

**5. Sort and display** (`LibraryBrowseControls.kt`) and **6. a saved filter** (`SavedFilterSummary.kt`): name in the reading serif, "8 match now · 8 before", what it asks for line by line, Change filters, Discard and Save changes in the foot.
A new list's Filters and "Save as list" too. Look at who else draws these parts (`FeatureLists`) and keep them right.

**7. What must stay on the iPhone.** A pick in a hidden section has its chip and is counted, and "In progress" has one meaning (`git log --oneline -3 -- Sources/FeatureLibrary/LibraryGridHeading.swift` and their tests). The long press on a tag that opens tag sort
(`openTagSort`). The docked panel of wide windows builds and behaves as before, with the new parts. The sheet keeps its place in the overview when a section closes.

**8. Clean up.** Delete `AppTileGrid`, `AppCoverStack`, `AppLetterGrid` and their tests once nothing uses them. No literal sizes in FeatureLibrary (`AppLayoutRuleTest`, `DesignSystemRuleTest`).

VoiceOver: a value is a button with its name as label, its count as value, selected or dimmed; a row that opens a page says what is picked. Keep the accessibility identifiers the UI tests use; where a test in `YabaiUITests` looks for something that is gone,
correct it (you can't run it) and say so in the report.

## Fixtures and tests

- `FeatureLibraryTests/Fixtures/LibraryFilterOverview.json` was just written by the Kotlin (`IosFilterFixtureTest.kt`). Never edit it. Test every function in it, all cases: `overviewOrder`, `panel`, `sectionOptions`, `rowPicks`, `seriesLine`, `coverBooks` (from `books`). `readState` belongs to brief 3.
- Port the changed Kotlin tests: `LibraryFilterCoversTest`, `LibraryFilterOverviewModelTest`, `LibraryFilterGroupsTest`, `LibraryWindowBadgesResolveTest`.
- Render tests: the overview, with a pick, a long section, Length, Sort, a saved filter; Graphite and Paper, default and accessibility size, 375 and 402 wide.
- `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureListsTests|YabaiAppTests'` before you finish.

**Report** in `reviews/loop-search-2-filters-swift.md`, short, as in brief 1, with the Kotlin tests ported and skipped and the reason.
