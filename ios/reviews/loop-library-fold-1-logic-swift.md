# Library fold · iPhone logic

**Port plan** — Slice 3, part 1 complete. The app still looks the same. Part 2 can build the header and bar.

## Files

Swift files follow the corresponding Kotlin names unless noted.

- `FeatureLibrary/LibraryFoldMetrics.swift` computes the header, cover path, hit regions, pane choice and snap thresholds. `LibraryFoldState.swift` owns the scroll position, reduced motion and snap behavior.
- `LibraryFoldList.swift` ports the In progress toggle and start row. `LibraryFoldPage.swift` keeps the last update until the pile rests, preserves the chosen book, routes taps and holds the open height during selection.
- `LibraryPileModel.swift` builds the reading order and labels. `LibraryReadingCardModel.swift` shares `shortPlace`. `LibrarySeriesContinuationResolver.swift` returns the complete ordered series for each requested issue.
- `FeatureLibraryShelves/LibraryPileEntries.swift` merges both shelves in insertion order. Keeping the top 12 and inserting after ties gives a stable, linear pass. `LibraryShelvesState.swift` and `LibraryShelvesStateComputer.swift` carry and fill the pile.
- `YabaiUI/AppCoverPilePose.swift`, `AppCoverPileState.swift` and `AppMotion.swift` expose the ramp, restock and critically damped spring. Android uses `LoopIcons.PileN` directly. `scripts/gen-icons.py` adds it to Swift's `Generated/AppIconPaths.swift` at 1.9. Updated the inventory in `scripts/test-gen-icons.py` and `IconParserTest.swift`.

## Platform choices

SwiftUI handles deceleration and edge bounce. The snap replaces Android's fling and delayed settling. The projected stop decides a slow snap, as in the trial. A downward pull adds space above the books without advancing the fold. Body scale caps at 2. Pane choice uses `LoopReadingLayout` with large text from 1.3. Pass the page size below the status bar to `measure`, which adds the inset for the window calculation. No iOS-only APIs or new views. No open questions.

## Checks

All 20 requested Kotlin tests ported, none skipped. `LibraryFoldMetricsTest` (8), `LibraryPileModelTest` (7), `LibraryPileEntriesTest` (4) and `LibrarySeriesContinuationResolverTest` (1 new). 17 additional Swift checks in the first three suites and `LibraryFoldStateTest`, `LibraryFoldPageTest`, `LibraryFoldListTest`, `AppCoverPileStateTest` and `LoopGlyphTests` cover the fixture, panes, label boundaries, literal IDs, ties, scrolling, restocking, taps, restoration and the glyph.

`LibraryFold.json` covered 252 windows and 1,386 cover positions. Maximum absolute differences were 0.00004602 pt (limit 0.01) and 0.000000135 in scale. All flags, 4,032 touches and 25 goals matched.

`python3 scripts/gen-icons.py` printed `Generated AppIconPaths.swift.` The supplied glyph and fixture are unchanged. `git diff --check` was silent.

One combined run passed all 869 tests. The nine known issues are in `AppThemeAddedTests`. The separate Python inventory tests were outside the requested run.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests'
Build complete! (111,38 secs)
━ Test run with 266 tests in 45 suites passed after 7.815 seconds with 9 known issues.
LibraryFold.json maximum errors 4.6018409705084196e-05 pt, 1.3440017698762574e-07 scale
✔ Test run with 513 tests in 96 suites passed after 23.439 seconds.
✔ Test added_prefetch_delays_direction_dedupe_generation_and_variant() passed after 0.598 seconds.
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 0.598 seconds.
✔ Test nextShelfAndLayout() passed after 1.186 seconds.
✔ Suite LoopLibraryShelvesReviewTests passed after 1.187 seconds.
✔ Test run with 90 tests in 18 suites passed after 1.187 seconds.
```
