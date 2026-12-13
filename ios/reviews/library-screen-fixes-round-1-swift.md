# Slice 72 — Library and screen fixes, round 1

## 1. Files changed

Paths are relative to `ios/`. This inventory covers the round against the incoming uncommitted slice.

| Directory | Files |
| --- | --- |
| `YabaiKit/Sources/FeatureLibraryShelves/` | `LibraryShelvesStateComputer.swift` (restored), `LibraryShelvesZone.swift` |
| `YabaiKit/Sources/FeatureLibrary/` | `LibraryFilterSectionsModel.swift` (restored), `LibraryCover+Views.swift` |
| `YabaiKit/Sources/YabaiUI/` | `AppSheet.swift` (restored) |
| `YabaiKit/Tests/FeatureLibraryShelvesTests/` | `LibraryShelfBrowserTabsTest.swift` (restored), `LibraryShelfTabCountsTest.swift`, `LibraryShelvesScreensTests.swift` |
| `reviews/` | `library-screen-fixes-round-1-swift.md` (new) |

Restored files match `HEAD`. The round leaves the existing tab counts in `LibraryShelvesSections.swift` and the top edges in `AppTopBar.swift` and `JournalScreen.swift` in place.

## 2. Kotlin coverage

- `LibraryShelvesStateComputer.kt:68–86` and `LibrarySupport.kt:49–56` exclude complete and just-started books. Swift again applies both checks before sorting. `LibraryProgress.kt` and `LibraryFilterSectionsModel.kt:187–191` count positive unfinished progress in Filters. The Swift filter helper is internal again.
- `LibraryShelvesZone.kt:52–58`, `LibraryShelvesSections.kt:57–65,133–135,221` and `LibraryShelfItemsSheet.kt:113–125` cover card selection, the tab, the strip and See all. The iPhone differences below affect only presentation.
- `LibraryShelvesCards.kt:47–81` and `LibraryCover.kt:214–218` define the 2:3 slot and crop. Swift uses the original clipped, scaled-to-fill Image inside GeometryReader. Only the decorative image is hidden from accessibility. The labelled cover button remains.
- No new Kotlin files were assigned or omitted. Removing the sheet edge modifier is an iOS-only reversal.

## 3. Tests

Kotlin unit and Android UI test counts are 30 + 10 for library-shelves, 224 + 16 for library, 36 + 0 for ui-components and 88 + 5 for journal. No new ports or skips this round.

- Restored the name and assertion from `LibraryShelfBrowserTabsTest.kt` for “just started books stay out of In progress”. Restored the name from `LibraryShelfTabCountsTest.kt` for “In progress hides when the reading card holds its only book” and kept the dated iPhone exception in the test.
- Adapted the nine-book test to make a 0.5% sample the most recently opened book. Filters counts 9. The tab, strip and See all have 8. The card and Continue select the newest eligible book.
- Added `addedReadingOrderCardBeyondStripLimit`. With book 1 on the card, the strip shows books 13 through 3 followed by 1. The count and full shelf retain all 13.
- Replaced the Canvas test with `addedSmallShelfCoverSlotIs96By144`. It renders the shared cover card at the Small shelf width with metadata hidden to isolate the cover slot.

## 4. Deviations and questions

The user's 2026-12-13 choice keeps In progress visible for every nonempty shelf and includes the card's book in shelf order. When a reading-order override belongs to the shelf but falls beyond the first twelve, it takes the last slot after the first eleven. An override absent from the shelf never enters the strip.

**Question for the user** — Should Filters continue to count just-started books that the shelf skips? The test reproduces 8 versus 9. The original ninth book on the phone has not been identified. No change to Filters or series grouping.

No new iOS-only API this round. The existing `scrollEdgeEffectStyle(.soft, for: .top)` remains in AppTopBar and JournalScreen only. The Mac render checks dimensions. The iPhone accessibility tree and scroll edges still need device or simulator verification. No scroll benchmark was run in this lane.

## 5. Commands and final output

All four filters exited 0 with automatic resolution disabled. All 11 checkouts matched the pinned revisions. No package fetch and no warnings in the changed targets. The cached ZIPFoundation manifest emitted its existing watchOS v4 deprecation warning. The three stale shelf text checks and two device-only library checks remain skipped. The nine known issues in AppThemeAddedTests cover six surface aliases and three alpha comparisons. I did not run the full suite, Android or an iOS build.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test added_prefetch_delays_direction_dedupe_generation_and_variant() passed after 1.991 seconds.
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 2.011 seconds.
✔ Test run with 71 tests in 15 suites passed after 2.013 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 4.791 seconds.
✔ Suite LibraryScreenTopContentTest passed after 4.796 seconds.
✔ Test run with 370 tests in 68 suites passed after 4.797 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.017 seconds.
✔ Suite ComponentRenderTest passed after 2.066 seconds.
━ Test run with 141 tests in 25 suites passed after 2.067 seconds with 9 known issues.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test addedReadingAndShelfRenders() passed after 2.531 seconds.
✔ Suite JournalScreenRendersAddedTest passed after 2.532 seconds.
✔ Test run with 137 tests in 15 suites passed after 2.533 seconds.

git diff --check
(no output, exit 0)
```

Source checks used `git status --short`, `git diff HEAD`, `git diff --exit-code HEAD` for the four restored files, `rg`, `cat` and `sed`. A local Python check compared Package.resolved with the SwiftPM workspace state and checkout directories.

## 6. Proposed IOS_PORT_PLAN.md update

Record the slice 72 round 1 Mac results and retain Kotlin shelf eligibility. Document the iPhone single-book tab and card-inclusive strip, including the final slot for an eligible reading-order override, in Decisions and the Library home guideline. Keep the Filters question open. Finding 12 retains the original crop and hides the image's oversized accessibility frame. The soft top edge stays on AppTopBar and JournalScreen, with sheets unchanged. Leave phone parity pending iOS verification.
