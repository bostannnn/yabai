# Library slice 5, part 1 — next issue and comic stacks

All six requested targets passed on macOS. The 201 series cases and 572 issue-number cases matched Kotlin. The title and DTO fixtures passed too. No fixture edits or unresolved differences in the supplied cases.

## Changes by file

Swift names below are relative to their modules in `YabaiKit/Sources`.

- **FeatureLibrary** — `LibrarySeriesNext`, `LibrarySeriesPile`, `LibrarySeriesDownloads`, `LibraryHeader` and `LibrarySupport` share the rules for next issue, front, grid order, missing issues, volume labels and headings. Opening alone does not start a series.
- **FeatureLibrary** — `LibraryPileModel`, `LibraryPileWindow`, `LibraryPileWords`, `LibraryFoldPage`, `LibraryFoldBar` and `LibraryFoldList` handle finishing the front book, rereading, facts, grouped counts and overall progress when segments would be narrower than seven points. **FeatureLibraryShelves** — `LibraryPileEntries` groups series before the 12-book cutoff.
- **DataKavita** — `KavitaChapterTitleSupport` and `KavitaDtos` use the volume name for an unnumbered chapter such as `-100000`.
- **AppCore** — `AppSeriesStackResolver` batches membership and full records per source off the main actor, orders members and resolves singletons. `AppStateServices`, `AppUiState` and **YabaiApp** files `AppStateAssembly`, `AppHostBindings`, `LibraryScreenBinding` supply the resolver and progress changes.
- **FeatureLibrary** — `LibraryScreen`, `LibraryScreenState` and `LibrarySeriesStacks` reuse viewport reports and the prefetch delay, look one screen ahead, retain up to 256 entries and reject stale replies. Each tile observes only its own entry.
- **FeatureLibrary** — `LibraryGridCoverCard`, `LibraryCoverActionCard`, `LibraryCover+Views`, `LibraryCoverImageRequests+Views`, `LibrarySeriesStack` and **YabaiUI** `AppBookType` show the front and two sized previews, preserve the picture during replacement and keep actions on the series. VoiceOver announces the next issue. `LibrarySearchPanel+Views`, `LibrarySearchPanelState` and `LibrarySearchResults+Views` share the grid's label suppression.

## Parity and scope

The corresponding Kotlin files in the brief are covered. Existing `LibraryItemCards` helpers already handled item actions. Only the missing-issue helper from `LibrarySeriesDownloads.kt` belongs here. The series page and download workflow remain for parts 2 and 3.

Swift returns `nil` for the front of an empty list to avoid trapping. SwiftUI mirrors layout offsets, so the code reverses only for manga. The existing book-edge modifier has a private name to leave `LibrarySeriesStack` for the model. No new iOS-only APIs or design exceptions. No simulator or device check. No open questions.

## Tests

The seven Kotlin suites contain 78 tests — SeriesPile 7, SeriesStacks 12, ItemCards 12, PileModel 9, Header 4, PileEntries 5 and KavitaDtos 29. Added 26 ports alongside existing coverage. No case skipped. Swift checks array values in place of JVM reference identity and has no nullable browse-option order field to assert.

Added 11 Swift-specific tests across `LibrarySeriesFixtureTest`, `KavitaIssueNumbersTest`, `LibrarySeriesPileTest`, `LibrarySeriesStacksTest`, `LibrarySeriesRenderTest` and `AppSeriesStackResolverTest`. They cover the fixtures, progress threshold, database batching, fling, eviction, stale/error replies, one redraw in 60 tiles, image retention and six renders in `YabaiKit/.build/slice59-renders/series-*.png`. Updated the related port suites, `LibraryScreens3AddedTests`, `LoopLibraryGalleryTests`, `AppOwnerHarness` and `AppViewModelTestSupport`. The integration harness compiled outside the selected test suites.

## Verification

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|DataKavitaTests|AppCoreTests|YabaiAppTests'
git diff --check
```

Five attempts, each retry after failure. The first run exposed an outdated gallery expectation and sandboxed file access failures, then stalled and was stopped. Runs 2–4 ended with `- FeatureLibraryTests (Swift Testing)` on the mounted window snapshot check. The final tests check retained image identity and mounted requests directly, with separate pixel checks on rendered tiles. The last combined run exited 0 with 1,675 tests and nine known issues in `AppThemeAddedTests`. The diff check printed nothing.

```text
━ Test run with 260 tests in 46 suites passed after 2.749 seconds with 9 known issues.
✔ Test run with 139 tests in 25 suites passed after 9.868 seconds.
✔ Test run with 560 tests in 102 suites passed after 18.790 seconds.
✔ Test run with 23 tests in 4 suites passed after 0.012 seconds.
✔ Test run with 104 tests in 12 suites passed after 1.234 seconds.
✔ Test run with 589 tests in 96 suites passed after 10.574 seconds.
```

Suggested `IOS_PORT_PLAN.md` update — Library slice 5 part 1 passed on Mac. Next comes the series page and ordering, followed by library changes and downloads. Phone verification remains pending.
