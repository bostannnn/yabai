# Search, Filters and Sort · iPhone fix round · 26 December

## Changes and checks

| Brief | Change | Mac check |
|---|---|---|
| 1, 9 | Both Length handles advance one stop, including from typed values between stops. They announce pages or “Any”. Cancellation restores applied text and positions. | `LibraryScreens2AddedTests` calls the slider adjustment both ways on both bounds and cancels previews. `ControlsAccessibilityTests` covers key direction. |
| 2, 3 | `LibraryScreenState` owns one filter session across sheet and dock. Each chip tap opens its page, Filters toggles, and the session retains both queries, page and edited name. Removed the unused `LibraryFilterDock.swift`. | `dockReopensTheSameChipAndSharesDraftWithSheet` switches hosts and checks a fresh session after closing. |
| 4, 5 | Search and the grid apply hidden picks, exclude shelves before limiting, and check the displayed suggestion generation and membership. Search retires rows when the host starts a refresh. | `LibrarySearchRenderTests`, `LibraryPartTwoAddedTest` and `LibraryScreens2SearchTagsAddedTests` cover chip/count, replacement pool, changed sorting and stale taps. |
| 12, 13 | `LibraryFilterTagIndex` caches direct and unambiguous grouped targets by books, source and sorting. `LibraryFacetIndex` prepares sorted values, Find ranks, groups and row IDs off the main actor. A dictionary maps first row to letter. | Timing below, grouped target tests in `LibraryScreens2Round2Tests`, prepared rows versus model across queries, picks and catalogue changes. Kotlin fixtures unchanged. |
| 14 | One native toggle represents the whole unknown-length row, including its enabled state, value and unknown count. | Length tests check count, toggles and disabled behaviour. |
| 15 | Shared rail keeps its 18 pt face at the trailing edge of a 44 pt target. Short rails thin the marks and retain every touch slot. | `PartTwoRenderTest` checks both directions, four heights and all 26 letters. |
| 17, C–E | Filters applies Dynamic Type to section names. Search text, prompts and field height scale together. Shorter prompts appear only when needed. Stacked “All” aligns with Genre. | `LibraryFilterRenderTests` sets phone preview scale, measures growth and scrolls to Genre at AX3. Inspected 375/402 pt Mac renders. |
| A, B | Length uses one row or two equal columns. Both picked-chip rows share a 40 pt edged pill at default type, 12 pt close glyph and separate 44 pt targets. Compared with Loop’s refined Fantasy scene in `Yabai.html`. | Measured one row at 600 pt, two at 402, chip height and glyph size. Inspected picked and Length renders. |
| F | While either number field has focus the count moves into the fixed foot above Done. | `lengthCountMovesIntoTheFixedFootWhileTyping` checks both fields and blur. |

## Timing

Mac debug build, medians of three isolated runs in ms with 10,000 books, 5,000 authors and 100 tags. Ran `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FilterInteractionTimingTests'` before edits and after. The original measurements timed synchronous work on the main actor. Afterward the test records main-thread CPU and elapsed time including the worker. Parallel tests also use that thread, so only isolated runs count. These measure model and row preparation, excluding drawing, sync and server work.

| Interaction | Before, synchronous | After, main CPU | After, elapsed |
|---|---:|---:|---:|
| Open Author cold | 49.90 | 0.022 | 58.59 |
| Type “a” in Author | 52.21 | 0.015 | 15.20 |
| Type “a” in Find | 19.16 | 0.011 | 16.25 |
| First visible row near Z | 0.803 | 0.001 | 0.002 |
| Pick one author, refresh context and rows | 123.69 | 2.255 | 15.80 |
| Initial tag inventory, separate from opening Author | 71.62 | 0.011 | 73.44 |

All main-thread medians are below 8 ms. First-time sorting and indexing still take longer than a frame and now finish asynchronously. The pick reuses the inventory.

## Scope

Compared the dock with `LibraryScreen.kt`, `LibraryFilterDock.kt` and `LibraryFilterSheet.kt`. No new Kotlin port or skipped fixture cases. Hidden suggestions intentionally apply on iPhone. Left 6–8 for both apps, 16 as designed, 10–11 and sheet motion to the other changes, and 18–19 outside this brief. No simulator or device checks. Native rotation timing, spoken VoiceOver, gesture interruption and keyboard clearance still need an iPhone. AX3 can wrap short header titles mid-word at these widths, outside the requested fixes.

Suggested port-plan entry — Search and Filters fix round implemented and Mac-tested, awaiting iPhone checks. No new iOS-only APIs.

## Verification

The sandbox blocked import tests in LaunchServices. I stopped that helper and reran outside the sandbox. Updated `AppFrameRoundOneTests.filterWindowChangeRetainsFacetAndScroll` to check the shared owner directly after the host change, replacing reflection on removed local state. All six targets passed, 1,765 tests with nine existing theme issues. `git diff --check -- .` passed.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureListsTests|YabaiAppTests|AppCoreTests|CoreModelTests'
━ Test run with 228 tests in 39 suites passed after 1.737 seconds with 9 known issues.
✔ Test run with 133 tests in 23 suites passed after 9.531 seconds.
✔ Test run with 144 tests in 29 suites passed after 3.295 seconds.
✔ Test run with 483 tests in 91 suites passed after 17.095 seconds.
✔ Test run with 190 tests in 62 suites passed after 3.147 seconds.
✔ Test run with 587 tests in 95 suites passed after 1.084 seconds.
```

## Afterwards, by Claude

The fix brief left out findings 18 and 19 of the review by mistake.

- **18.** The scan for suggestions checks for cancellation at every book (`LibrarySearchMatches.swift`, test `cancelledScanStops`). The cover index still finishes once it has begun: one build per library, and the next opening uses it.
- **19.** A presentation that ends after its sheet was asked for again no longer closes the new one (`AppSheet.swift`). Double taps that close and reopen Sort behaved the same before and after on a simulator, so this is a precaution. It has no test: the path exists only in a native presentation.
- The rows of a sheet fade in with the system's own offset and opacity (`AppSheetMotion.swift`).
