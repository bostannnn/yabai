# Library slice 5, part 3 — sections 2 and 3

## Download what is left

- **FeatureLibrary** — `LibrarySeriesPage` computes the batch off the main actor from the whole series. `LibrarySeriesDownloads` owns the question, optional size, dismissal, two-second handoff and queue action. `LibraryFoldBar` keeps Downloads alongside the command on wide layouts. A phone has only the series command. Offline disables it. A completed series shows a noninteractive check.
- **YabaiApp** — `LibraryRoute` and `LibraryTopBar` pass the queue and actions. `RemoteSourceContributionsModule` and `KavitaSourceModule` register the size provider only for Kavita. **AppCore** — `AppUiStateSelection` waits for hydration and either global or library-specific file knowledge.
- **AppKavita** — `KavitaSeriesDownloadSize` shares four permits, a six-second deadline per estimate and successful sizes keyed by server, account and item. It queries all chapters through 60 and samples 24 above that. At least half the sample must answer. It uses the download session runner for address failover and renewal. **DataKavita** — `KavitaApi` sends the download credentials to the chapter-size endpoint. Errors discard the response body and URL metadata, retaining 401 and retryable network codes. No request or error logging was added.

## Android review, one line per correction

| Change | iPhone disposition |
| --- | --- |
| e0c2d0d0 · single issue or volume | Taken over in `LibraryPileModel`. The only issue or volume gets its own wording and no “of 1”. |
| a466543a · volume counts | Taken over in `ComicVolumeNames` and `SeriesGrouping`. `LibraryGridCoverCard`, `LibraryPageSort`, `LibraryScreenState`, `LibraryBookPageModel`, `UserListPage`, `LibraryCoverActionCard`, `LibraryCover+Views` and `LoopLibraryControls` share the label. Issue totals in reading lists stay unchanged. |
| f556b89b · pile from issues | Taken over in `LibraryPileEntries` and `LibraryShelvesStateComputer`. Resolve progress-bearing series independently of shelf membership before the cutoff. |
| f556b89b · hasContent, allItems, retained presentations | No additional change needed. Swift already includes the pile in both helpers and checks allItems before reuse. Added a removal test. |
| f556b89b · download batch | Taken over. Offer only unrequested items until all missing files are queued or active. |
| f556b89b · jacket identity | Taken over in `LibraryCoverActionCard`, `LibraryCover+Views` and `LibraryCoverImageRequests+Views`. Only the initial front can inherit the root image. |
| f556b89b · compact words | Taken over in `LibraryFoldMetrics` and `LibraryPileWords`. Keep one title line, progress and three facts. |
| f556b89b · offline badge | No additional change needed. `FoldName` already disables hit testing and hides the whole folded heading from accessibility. |
| f556b89b · member lookups | Taken over in `AppRemoteDownloadController`. Only containers trigger lookups, once per distinct ID. |
| f556b89b · series scroll position | Taken over in `AppUiStateSelection`, `AppOwnerLibrary`, `LibraryScreenBinding` and `LibraryScreenState`. Changing order elsewhere could restore a saved row in the old order. |
| f556b89b · genre spellings | Taken over in `LibraryFilters`, `LibraryFilteredGridRootsQuery`, `RemoteCatalogStore` and `RemoteCatalogRepositories`. Both Swift paths used exact matching. Paging resolves actual stored names with the same comparison as Select all. |
| f556b89b · rotation | Not needed on iPhone. SwiftUI keeps the existing page and pile through a size change. Android recreates its activity. |
| 24b7364f · RTL details | Taken over in `LibraryBookPage+Views`. The cover uses the grid’s series direction. |
| 24b7364f · film and sheet holds | Not needed on iPhone. There is no shared lifted flag or Swift SheetCoverFlight. |
| 24b7364f · departing book | No additional change needed. `LibraryPileLayer` captures the items and bounds-checks both shape and cover access. There is no indexed spread-alpha callback. |

## Tests and limits

All 23 download-related Kotlin cases are represented. The size suites account for 11 estimator, 4 routing and formatting, and 3 HTTP cases. The other five cover missing issues, partial queues, file availability and two membership cases. Swift adds error redaction, dialog dismissal, immediate submission, retry timing, wording, offline behavior and filtering during a series visit. The four new suites are `KavitaSeriesDownloadSizeTest`, `KavitaChapterSizeTest`, `AppLibrarySeriesDownloadsTest` and `LibrarySeriesDownloadsTest`.

Extended `LibraryFoldMetricsTest` and `LibrarySeriesFixtureTest` to compare compact layout in 308 windows and three batches in each of 201 series. Both passed. No generated file was edited. Added or updated coverage in `SeriesGroupingTest`, `LibraryPileEntriesTest`, `LibraryPileModelTest`, `LibraryPageSortTest`, `LibrarySeriesPileTest`, `LibrarySeriesStacksTest`, `LibrarySeriesRenderTest`, `LoopListPageTests`, `LoopLibraryControlTests` and `RemoteCatalogGridPagingTest`. Adapted SQL callers in `MapperAndOpenTests`, `RemoteCatalogSourceGuardTest`, `SQLiteParityTests` and the store fake in `RemoteCatalogRepositoriesTest`. The latter compiled outside the filter. Android activity restoration and film-hold tests have no corresponding iOS mechanism.

**One completed run, exit 1.** All 11 targets ran, 2,337 tests in total. The four new suites and the stationary bar render passed. Nine known theme issues remain. Two targets failed.

- **CoreModelTests** — The older Kotlin output in `DomainModels.json` has nine series cases differing only in the noun “issues” versus “volumes”. In `LibraryFilters.json`, filters 11 and 16 pick “Tokyo” and “tokyo” with old case-sensitive results across three functions, six mismatches. These two fixtures need regeneration from current Kotlin. Kept their comparisons intact.
- **CoreDatabaseTests** — Five assertions in the new genre case got empty results. I had given `bookGenresJson` a JSON array string. The mapper separates raw names with U+001F. I corrected the sample to the single raw name used by Kotlin. I also switched the HTTP test’s simulated failing URL to the current Foundation key with a random marker. These test-only edits came after the one permitted run and remain unverified.

No simulator, device or live server check. Verify the dialog, VoiceOver, offline appearance and bar placement on hardware. The app uses the two-pane or wide layout for the extra icon. No new iOS-only API. No open product questions.

## Verification

The first attempt stopped at `RemoteCatalogRepositories.swift:185` because `RemoteCatalogStore` lacked the query builder. Moved filtered paging behind the store protocol and retried with the identical filter. The build finished and tests ran. The diff check was silent.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|CoreModelTests|CoreDatabaseTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureListsTests|AppCoreTests|YabaiAppTests|DataKavitaTests|AppKavitaTests|FeatureNavigationTests'
git diff --check
```

```text
━ Test run with 260 tests in 46 suites passed after 12.441 seconds with 9 known issues.
✔ Test run with 148 tests in 26 suites passed after 17.942 seconds.
✔ Test run with 25 tests in 7 suites passed after 0.081 seconds.
✔ Test run with 191 tests in 37 suites passed after 18.061 seconds.
✔ Test run with 561 tests in 102 suites passed after 24.838 seconds.
✔ Test run with 26 tests in 4 suites passed after 0.026 seconds.
✔ Test run with 108 tests in 13 suites passed after 1.232 seconds.
✘ Test run with 192 tests in 62 suites failed after 5.591 seconds with 15 issues.
✘ Test run with 71 tests in 12 suites failed after 0.836 seconds with 5 issues.
✔ Test run with 160 tests in 15 suites passed after 0.628 seconds.
✔ Test run with 595 tests in 97 suites passed after 10.179 seconds.
Note: Some test targets reported failures:
  - CoreModelTests (Swift Testing)
  - CoreDatabaseTests (Swift Testing)
```

Suggested `IOS_PORT_PLAN.md` entry — Library slice 5, part 3, sections 2 and 3 implemented. Download and Library fixtures passed on Mac. Regenerate the two CoreModel fixtures, verify the corrected genre and HTTP test setup, then check on device.
