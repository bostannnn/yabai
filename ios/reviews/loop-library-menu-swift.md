# Library views and Finished on iPhone

## Changes

- CoreModel and FeatureLibrary. Added `LibraryView.swift` and `LibraryViewMenu.swift`. The heading reads and writes existing filters. Its choice stays out of chips and the badge. Search, list editing and an empty catalogue keep plain headings. The shared reading status feeds the grid, Filters, shelves, saved lists and Stalled. A first-screen opening leaves the cover blank. The book page keeps its own start rule.
- YabaiUI. Added `LoopMenu.swift`, shared the popover with `AppMenu` and added the button variant of `AppSectionHeading`. One presenter survives heading reflow.
- FeatureLists and AppCore. Added `FinishedBooks.swift`, catalogue lookup, sorting, fold handling, book and series lines, and ratings cached for the open page. The two automatic lists stay out of book membership and manual edits. No new persisted view or list.
- YabaiApp and CoreDatabase. The seed transaction accepts multiple libraries. The debug-only Loop QA walk uses an isolated folder and recent progress so old sample dates do not populate Stalled. The ordinary seed is unchanged. Added `YabaiUITests/LoopLibraryViewTests.swift`. No other walk depended on the Library heading being static text.

## Parity and tests

Covered all 34 changed Kotlin unit cases across `LibraryViewTest` (5), `LibraryGridHeadingTest` (9), `LibraryProgressTest` (2), `LibraryTileProgressTest` (3), `LibraryBrowseStateCoordinatorTest` (1), `LibraryDerivedStateComputerTest` (1), `FinishedBooksTest` (3), `LibraryCountsAgreeTest` (2), `ListsBrowseTest` (2), `SmartListsTest` (2), `UserListBooksTest` (3) and `AppListsCatalogDataTest` (1). The two Kotlin fixture writers stay on Android. Swift reads 123 LibraryView, 383 LibraryFilters and 110 LibraryReadingStatus cases. Added literal ID, cache, empty catalogue, open-page rating, series navigation and render checks. The new walk covers the Android menu interaction. The Compose search test's wait is platform-specific.

The iPhone uses a SwiftUI popover with compact adaptation, system placement and an arrow. VoiceOver gets selected or disabled buttons. Counts use the kit's Manrope caption weight (560) for Android’s SemiBold. The Android docked Filters button and detekt files are omitted. The sort helper move has no effect on Swift. No known behavioural differences or open questions.

The Mac renders check 375-point margins at normal and accessibility scale, with the kit scale supplied explicitly on macOS. Check real Dynamic Type, popover scrolling and dismissal, VoiceOver, theme switching and the seeded series transition on a Loop QA simulator. The simulator-only seed path and XCTest walk have not been built or run here. The walk requests eight attachments from `home` through `large-menu`.

## Verification

The sandbox blocked macOS file-type lookup during generated EPUB import (−10813). Repeated with file services available. The eight changed targets passed with 1,878 tests reported, including 15 existing skips. The follow-up passed 26 checks after the extra cache and rating assertions. The full package passed across 28 test runs with 4,087 tests reported, 34 existing skips and nine known theme issues. No new skips or unexpected failures. Each command below shows the last target’s result.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'CoreModelTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureListsTests|YabaiUITests|AppCoreTests|YabaiAppTests|CoreDatabaseTests' --no-parallel
✔ Test run with 587 tests in 95 suites passed after 3.765 seconds.
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'LibraryGridHeadingTest|AppListsCatalogDataTest|SyntheticLibrarySeeder|LibraryHeadingRenderAddedTests|LoopMenuRenderTest' --no-parallel
✔ Test run with 4 tests in 1 suite passed after 0.011 seconds.
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh
✔ Suite ListsRouteAddedTest passed after 1.430 seconds.
✔ Test run with 587 tests in 95 suites passed after 1.431 seconds.
```

**Suggested IOS_PORT_PLAN.md update** — Library slice 1 implemented and Mac package verified. Independent review and the eight-screen iPhone walkthrough remain.

## Fix round

26 December 2026. Compared with Kotlin `a1710b63..1fa7a460`. The 34 changed unit cases in the 12 suites above remain ported. No new Kotlin cases or fixture changes. The two fixture writers and Compose-specific tests stay on Android. The extra Swift checks cover the review findings and iPhone layout.

| # | Change | Regression evidence |
| --- | --- | --- |
| 1 | `LoopCatalogCommand.swift` places both children with the proposal used for measurement. Inline placement keeps the ideal proposal. Stacked placement keeps the available width and leading anchor. | `LibraryHeadingRenderAddedTests` draws 396 pairs across four widths and three type sizes. It checks first ink and height against separate renders. The 370-point placement probe caught a 154-point reproposal when I restored the old placement. The Mac did not reproduce the full 20-point iPhone shift. |
| 2 | `LoopMenu.swift` and `AppMenu.swift` put the ground in the popover background. Removed the top strip, nested rounded panel and shadow. Black and High Contrast keep an edge. | `LoopMenuRenderTest` checks the four corners and edge in four themes. A clear background failed the corner checks. Only the system arrow may remain glass. |
| 3 | The name and count share their first baseline. The check stays vertically centered. | `countAndNameShareTheirFirstBaseline` compares glyph bottoms on a two-line row. Restoring center alignment failed. |
| 4 | The widest row sets the width within 214–320 points. The vertical fallback still scrolls. | `menuFitsItsLongestRow` caught the old 320-point width for short and medium names. It also checks a long name and a height-limited menu. |
| 5 | `LoopJournalListsWalkthrough.openWinterComic` expands Read through. The shelf still says Finished. | The walk then requires Winter reading and Signal Flags. The old selector enters the automatic list. Checked by inspection only. |
| 6 | `LibraryView.swift` counts statuses and downloads in integers before building the ordered view map. | `LibraryViewTest.viewMapIsBuiltAfterTheCatalogPass` flagged all three old per-item view subscripts. The Kotlin fixtures check values and order. |
| 7 | `UserListPage+Views.swift` aligns the three grid columns at the top. | `ListsScreenRendersAddedTest` measured the three tops at 236, 247, 236 with centered columns and 236, 237, 236 with top alignment. The 1× render allows one pixel of rounding. The walk also compares the two rated books with Star Courier. |
| 8 | `LoopLibraryViewTests.launch` uses the Library tab label at large type. Grimmory still starts in its own store. | The walk waits for the tab to be hittable. The old identifier was missing in the reported large-type run. Checked by inspection only. |
| 9 | `LibraryAppliedFilters.swift`, `LibraryFilterRow.swift` and `LibraryFilterSheet.swift` include hidden picks after visible panels. Only the heading pick is excluded from chips and badge. A hidden chip opens the overview. Save as list uses the complete rule sequence. | `LibraryGridHeadingTest.displacedHiddenLibraryIsRemovableAndNamedInSavedRules` failed before the fix on Clear all, chip, count, rule order, tap and removal. Updated the older `LibraryAppliedFiltersTest` expectation that omitted a hidden tag. It now also checks removal. |
| 10 | `YabaiApp/ListsRoute.swift`, `AppViewModel.swift` and `AppStatePublication.swift` set aside the source filters in memory for a series opened from Lists. Leaving the series restores them unless the reader changed them. The grid path is unchanged. | New `YabaiAppTests/LibraryListSeriesTests.swift` taps the actual Finished page through the route. Before the fix it got zero issues. It checks four issue IDs, saved preferences, Back, another source, another tab’s series, an edit and a grid open. The walk now goes from In progress 8 to Lists, checks four issues and expects In progress 8 on Back. |
| 11 | `LibraryGridHeading.swift` withholds row counts and zero-based disabling while the heading count is unknown. | `partialCountsAndEmptySelectedLibrary` supplied a nonempty partial count map. The old menu exposed partial totals and disabled In progress. |
| 12 | A selected library stays checked at zero even if its record disappears. The row and heading fall back to Library. | The same test lost the checked row and displayed the ID on the old code. It also checks removal after switching to All. |
| 13 | `ListsPresentation.swift` and `YabaiApp/ListsRoute.swift` reuse books by list ID, immutable catalog identity and progress identity before sorting. The open sheet tracks the page revision, tag sorting and library titles. | The real route test counted three book projections and three facet computations before the fix, zero of each after. A narrowing change refreshes facets and a replacement catalog refreshes books. |
| 14 | `ListsCellPresentation.swift` gives the unlettered Finished tile its own section after the letters. | `ListsScreenOwnersAddedTest.finishedStartsItsOwnCoverRowAfterW` previously packed Want to read, Winter fiction and Finished into one row. |

The shared changes in 9–12 follow this brief ahead of Android. List search remains alphabetical, and equal library names retain their existing tie order. No Android, design-system, port-plan or signing changes. No simulator or iPhone build in this round. The two XCTest walks, real popover edges, scroll interaction and Dynamic Type still need device verification. No new iOS-only production API.

### Mac checks

The initial sandbox run hit repeated file-import failures. I stopped its app test helper after repeated 30-second waits in the same import setup. With macOS file services available, all six changed targets passed with 1,736 tests reported, 15 existing skips and nine known theme issues. The temporary layout reversals and diagnostic print were removed.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'CoreModelTests|FeatureLibraryTests|FeatureListsTests|YabaiUITests|AppCoreTests|YabaiAppTests' --no-parallel
✔ Suite VisibleCoverRetryTests passed after 0.026 seconds.
✔ Test run with 587 tests in 95 suites passed after 3.979 seconds.
```

The full package passed in one run. All 28 targets passed with 4,098 tests reported, 34 existing skips, nine known theme issues and no unexpected failures. The counts in the last lines are for the last target only.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh
✔ Suite ListsRouteAddedTest passed after 1.461 seconds.
✔ Test run with 587 tests in 95 suites passed after 1.461 seconds.
git diff --check HEAD -- .
(no output)
```

**Suggested IOS_PORT_PLAN.md update** — Library slice 1 fix round implemented and Mac package verified. Keep the two iPhone walks open for simulator verification, including the 402-point heading, popover and return from Finished. Track Android follow-up for 9–12 separately.

## After the fix round

Two things were seen only on the simulator, after the round, and changed by the session that ran it:

- **Item 1 was not fixed.** "In progress 8" still stood on two lines, 20 points to the right. The Mac does not show it, also not at three
  pixels to a point. The most likely cause is `ViewThatFits` inside a frame: the frame offers a rounded width that is a hair less than
  the line that was measured. `AppSectionHeading` now measures and places with one rule of its own (`HeadingLine`, one point to
  spare). `LoopLibraryViewTests` looks at the screenshot and checks that the letters start at the margin.
- **The menu's edge** in black and High Contrast was a plain rectangle that the popover's round corners cut. It is a
  `ConcentricRectangle` now and follows them.

`W12ReaderSheetsTests.testLibraryHeadingRow` opens the Library tab first, because the app starts on the tab the last test left.
