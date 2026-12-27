# iPhone review 2 · Lists, readers and Journal

All seven changes are in the iOS working tree. The combined run found two comic failures and three import failures. All five passed on recheck. The last list run passed all 222 tests. No iPhone run was attempted.

## 1. Undo preserves membership, order and dates

`ListBookChange` captures the draft and full removed entries at the tap. It uses `changingBooks` for the resulting draft. The local store shares the entry conversion with list persistence. One database transaction restores original positions including gaps, places later additions behind them with wrapping Int32 arithmetic, and leaves a deleted list alone. Moving books back restores the previous order.

Server Undo restores membership by saved ID, forces a refresh, applies the shelf order or its original sequence including hidden IDs, then checks the result. The existing failure toast carries the missing titles. The serial writers keep Undo behind the write in flight. Want to read uses the catalog at the tap for mirroring. The catalog argument and draft reconstruction path are gone.

Kotlin references were `ListBookChange.kt` and `UserListDao.kt`. Covered all three `ListBookChangeTest` cases in two Swift tests with success and partial acceptance as arguments, plus the new DAO case. Added a four-title failure check and gated the removal in `ListsRouteAddedTest` to verify the exact write sequence when Undo is tapped before completion.

## 2. Last-page progress

Following `AppProgressSummaries.kt`, an unfinished CBZ or CBR with a PAGE locator tops out at 0.99. An explicit Finish or an exact server percentage of 1.0 finishes a comic across PAGE, PERCENT and CFI. Swift adjusts a local snapshot copy. PDF and EPUB retain their previous rules.

Covered all three new `AppProgressSummariesTest` scenarios, including both comic formats, non-comics and values just below and above 1.0. Checked the list read count, Finished grouping, Hide finished, pile front, next issue, unread download queue and reading-status filtering before and after Finish. The Swift checkout lacks Android's `librarySeriesFront` and `librarySeriesMissing` functions. The test uses `listPagePile`, `librarySeriesNextIssue` and `nextToKeepDownloaded` on the same pair of issues. The separate library targets were left untouched.

No checked list, download or filter consumer compares a saved page directly with the page count. `libraryAppliedFilterCount` counts active filters. Item status goes through the summary. The existing library `readingStatus()` also treats a fraction of at least 0.999 as complete. This still matters for PERCENT and CFI, whose fractions Kotlin leaves uncapped. The tests distinguish the summary's explicit flag from this derived status. Reader-side checks remain in `isComicProgressFinished`, the convenience `savePage` overload without an explicit flag, and PDF end navigation. The comic screen supplies the explicit flag.

## 3. Finish and the Journal

Ported the changes in `ComicsReaderState.kt`, `ComicReaderCompletion.kt`, `ComicsReaderEntry.kt`, `ComicsReaderSessionAdapter.kt` and `JournalRecordingAdapters.kt`. Finish saves progress and the resume anchor, segment and strip end before opening the completion page. A same-page save retains completion and its timestamp. Moving to a different page can clear it. Saved value 22 uses the existing Swift integer representation for a boolean. Older payloads remain readable. The picker, strip and slider settle the displayed spread with its own anchor.

The Journal checks the underlying store for an existing Finish and records a page change or the transition to finished once. Covered both new state cases, including reselecting either page of the last pair in both directions, one adapter case and one Journal case. A separate screen test uses a tall final page and a real session store, leaves, reopens and checks the single Journal entry.

## 4. Reading time and book replacement

As in `PdfReadingPosition.next`, Finish leaves the timed visit running. Comic, PDF and EPUB tests each finish, turn back and leave, checking one complete interval and the final position. `ReaderActiveSessionTracker` now captures its entire input before scheduling. The tracker case checks 100–200 on pages 1→2 and 250–400 on pages 2→3. Only the tracker portion of the Android foreground reversal case was requested. Android lifecycle dispatch was omitted.

The `ReaderBookSessionTest` port hosts SwiftUI's real `ReaderHost` in a macOS window with a test factory, lifecycle effect, session store, tracker and recording sink. It refreshes the first title, then replaces CBZ → CBZ → EPUB → EPUB. The three outgoing IDs each retain their own place, settings and times. The fourth remains active. Existing `VisitKey` behavior passed without a production host change. The probe tests replacement separately from the format-specific reader tests.

## 5. Percent labels and VoiceOver

Moved the shared dock fraction and page label to `ReaderSlider.swift` following `ReaderSlider.kt`. EPUB, comic dock and picker, and PDF now share the helpers. Removed the comic-only formatter. The comic spread and PDF cases assert 99% at 199/200 and 100% at 200/200. Two-page controls advance and retreat in one accessibility action. These are handler tests. VoiceOver speech and gestures on hardware remain unchecked.

## 6. Folder flight

Followed `ListFlight.kt`, `ListFlightFolders.kt` and `ListFlightStage.kt`. The folder supplies its drawn IDs separately from geometry so scrolling only updates coordinates. A tap captures both. The page supplies its first three covers in order, compared with literal text equality. A mismatch fades. The plan freezes the name, ink choice, item, number, finished mark and pile placement. A changed ID sequence drops the plan while retaining the spring and its current position. The overlay observes the plan separately from the page and drawer.

Reopening the same list through a different folder starts at zero using the retained page measurements and the new tap. **Corrected by the reviewer:** this held for the state, not for the picture. SwiftUI merged the reset with the new spring, and the window went on from its old place. The spring now waits until the window has been drawn at the folder; `ListFlightRenderTests` follows the drawn values. The original folder reverses in place. Tests cover the four applicable `ListFlightBooksTest` cases, the new `ListFlightTest` reopening case, mismatched origins, refreshed titles and marks, reordering, reused name and cover positions, and interrupted motion. The Swift prefix test checks that a fourth book has no effect on a materialized array. It does not instrument Android lazy list reads. The writing-direction case was excluded by the brief. Existing Reduce Motion, swipe, phone and wide rendering checks passed. Both wide themes reported zero grid evaluations during the turn.

## 7. Visible selection and downloads

The page owns selectable IDs and Select all availability, following `ListsRouteState.updateSelectableBooks` and `ListNarrowing.selectableIds`. Filters and refreshes prune hidden picks. A closing page cannot change the next list's selection. Hide finished alone shows the denominator, even at zero visible books. An explicit filter still shows the total when every book matches. Per `ListDownloads.kt`, an empty eligible list with automatic downloads enabled keeps the switch.

Covered the four selection and count scenarios in `ListNarrowingTest`, including the stale page callback in AppCore, and the empty-list case in `ListDownloadsTest`. The separate clock-color case lies outside those three changes. Existing flight and rendered page tests cover clock, selection and empty states. The `ListsDrawerTest` adaptation verifies the correct subtitle twice with zero tile recomputations after initialization. Swift prepares list previews on catalog refresh, so this does not assert the Android map's exact lazy read count.

## Verification

The scope is the review delta. No new test was disabled. The seven requested targets ran together once under the build lock. Swift Testing reported 1,676 tests including 18 existing skips.

| Target | Reported | Combined result |
| --- | ---: | --- |
| CoreDatabaseTests | 71 | Passed |
| FeatureListsTests | 220 | Passed |
| FeatureReaderCoreTests | 151 | Passed |
| FeatureReaderComicsTests | 326 | Two failing tests, three assertions |
| FeatureReaderPDFTests | 67 | Passed |
| FeatureReaderEPUBTests | 247 | Passed |
| AppCoreTests | 594 | Three import failures |

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'CoreDatabaseTests|FeatureListsTests|FeatureReaderCoreTests|FeatureReaderComicsTests|FeatureReaderPDFTests|FeatureReaderEPUBTests|AppCoreTests'
```
```text
✘ Test run with 594 tests in 96 suites failed after 1.067 seconds with 3 issues.
Note: Some test targets reported failures:
  - FeatureReaderComicsTests (Swift Testing)
  - AppCoreTests (Swift Testing)
```

The first comic failure exposed a guard that deferred an explicit Finish until initial observations arrived. Explicit Finish now writes immediately. Routine saves still wait for hydration. The second was an old `ComicsReaderControlsTest.stripAndPicker` expectation. Switching to strip after choosing the final pair now keeps index 4. Scrolling back to 3 is checked separately. The three CBZ/PDF imports hit macOS file services error −10813 inside the sandbox. The targeted rerun outside the sandbox passed all three without import code changes.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderComicsTests|FeatureListsTests|AppProgressSummariesTest|ReaderDocumentResolverTest|ColdLocalReaderTests|CompositeComicPageSourceAddedTest|JournalRecordingAdaptersTest|AppListsHostsTests.bookPageAddMembershipRemoveAndUndo|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
```
```text
✔ Suite CompositeComicPageSourceAddedTest passed after 0.124 seconds.
✔ Test run with 28 tests in 5 suites passed after 0.124 seconds.
```

This recheck also passed the comic target (326 reported, nine existing skips), list target (221 including the drawer case), one app host test and nine UI rule tests. After isolating the flight overlay and adding the missing-title limit case, the final focused run passed the nine rules and the list target.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureListsTests|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
```
```text
✔ Suite LoopListPageRenderTests passed after 10.462 seconds.
✔ Test run with 222 tests in 42 suites passed after 10.463 seconds.
```

`git diff --check` produced no output. Existing skips concern Android activity/URI behavior, live scene and Metal capture or availability, a summary test owned by AppCore, and opt-in performance tests. No full second seven-target run was made.

No iPhone UI test expectation changed. The package's `AppListsHostsTests.bookPageAddMembershipRemoveAndUndo` dropped the obsolete catalog argument and passed. Package UI rules compiled and passed. The separate iPhone `YabaiUITests` sources were inspected only. Their build and walks, including manual ordering and comic Finish, remain unverified under the prohibition on Xcode and simulator use. No new iOS-only API was used. No live server was contacted. No design baseline, token, dependency, signing setting, library file, Android source, parity file or plan was changed.

## Suggested IOS_PORT_PLAN entry

Record review 2 for Lists, reader completion, Journal, timing, shared slider labels and list flights as implemented. Record the combined run and successful focused rechecks separately. Leave iPhone compilation and device checks pending, including VoiceOver, flight interruption and Finish followed by the next issue. Keep the library's existing 0.999 derived-status threshold visible for the library reviewer.

## Changed files

- `YabaiKit/Sources/AppCore/` — `AppListDrafts.swift`, `AppListLibraryModes.swift`, `AppListsModule.swift`, `AppProgressSummaries.swift`, `JournalRecordingAdapters.swift`, `ListsTopBar.swift`
- `YabaiKit/Sources/CoreDatabase/` — `UserListDao.swift`
- `YabaiKit/Sources/FeatureLists/` — `ListBookChange.swift`, `ListDownloads.swift`, `ListFlight.swift`, `ListFlightParts.swift`, `ListFlightPlan.swift`, `ListFlightPose.swift`, `ListFlightStage.swift`, `ListPageMenu.swift`, `ListPanePlaces.swift`, `ListsPile.swift`, `ListsScreen+Views.swift`, `UserListPageControls.swift`, `UserListPageState.swift`, `UserListStore.swift`
- `YabaiKit/Sources/FeatureReaderComics/` — `ComicDockPosition.swift`, `ComicPagePreviewStrip+Views.swift`, `ComicPagesPanel+Views.swift`, `ComicPagesPanel.swift`, `ComicReaderCompletion.swift`, `ComicsReaderChrome+Views.swift`, `ComicsReaderScreenState.swift`, `ComicsReaderSessionAdapter.swift`, `ComicsReaderState.swift`
- `YabaiKit/Sources/FeatureReaderCore/` — `ReaderActiveSessionTracker.swift`, `ReaderSlider.swift`
- `YabaiKit/Sources/FeatureReaderEPUB/` — `EpubProgressLabels.swift`
- `YabaiKit/Sources/FeatureReaderPDF/` — `PdfReaderChrome.swift`, `PdfReaderScreenState.swift`
- `YabaiKit/Sources/YabaiApp/` — `ListsTab.swift`
- `YabaiKit/Tests/AppCoreTests/` — `AppListsTestSupport.swift`, `AppProgressSummariesTest.swift`, `JournalRecordingAdaptersTest.swift`, `ListsRouteAddedTest.swift`, `ReaderBookSessionTest.swift`
- `YabaiKit/Tests/CoreDatabaseTests/` — `UserListDaoTest.swift`
- `YabaiKit/Tests/FeatureListsTests/` — `ListBookChangeTest.swift`, `ListDownloadsTest.swift`, `ListFlightPoseTests.swift`, `ListFlightTests.swift`, `ListPageWideRenderTests.swift`, `ListPageWideTests.swift`, `ListsDrawerTests.swift`, `ListsPageAndSheetsAddedTest.swift`
- `YabaiKit/Tests/FeatureReaderComicsTests/` — `AddedComicsParityTests.swift`, `ComicsReaderChromeLabelsTest.swift`, `ComicsReaderControlsTest.swift`, `ComicsReaderSessionAdapterTest.swift`, `ComicsReaderStateTest.swift`, `ComicsSliderTests.swift`, `FixRound1ComicsScreensTest.swift`
- `YabaiKit/Tests/FeatureReaderCoreTests/` — `ReaderActiveSessionTrackerTest.swift`
- `YabaiKit/Tests/FeatureReaderEPUBTests/` — `EpubCompletionPersistenceTests.swift`, `EpubScreenTestSupport.swift`
- `YabaiKit/Tests/FeatureReaderPDFTests/` — `AddedPdfScreenStateTest.swift`, `PdfSliderTests.swift`
- `YabaiKit/Tests/YabaiAppTests/` — `AppListsHostsTests.swift`
- `reviews/` — `iphone-review-2-swift.md`
