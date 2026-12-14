# Slice 37 — Lists integration, fix round 1

Findings 1–5 and the owner size limit are addressed. The six new AppCore tests passed in all three target runs. Two of those runs failed only at the existing slice 36 RAR cache assertion. FeatureLists and AppKavita passed. Finding 6 remains the accepted timing difference.

## 1. Files changed in this round

Paths are relative to `ios/YabaiKit/` except for this report. The initial slice was already in the working tree, including untracked files.

| Area | Files |
|---|---|
| AppCore | `Sources/AppCore/ListsRoute.swift`, `ListsPresentation.swift`, `AppServerLists.swift`, `AppListsModule.swift`, `AppCblImport.swift`, `AppHomeReadingOrder.swift` |
| FeatureLists | `Sources/FeatureLists/ListsRouteState.swift`, `ListsScreenState.swift`, `ServerShelves.swift`, `UserListPageState.swift` |
| AppKavita | `Sources/AppKavita/KavitaReadingListClientAdapter.swift` contains the shared request method used by both list adapters. No other AppKavita file changed. |
| New tests | `Tests/AppCoreTests/AppListsRound1Test.swift`, `Tests/AppKavitaTests/KavitaListsRound1Test.swift` |
| New report | `ios/reviews/app-lists-round-1.md` |

No changes to the manifest, original reports, Android, plan, parity files, design system or signing. No new iOS-only APIs.

## 2. Kotlin coverage and regression evidence

The first focused run preceded the production edits. It failed on each requested finding and the size check. The tests use the review's data. The final versions also exercise both update orders and callbacks captured before the ownership change.

1. **Disconnected filter.** `ListsRoute.kt:144–145,771–774,796–809`, `ListsScreen.kt:103–106`, `ListsBrowse.kt:84–90`. `ListsRouteState.updateSelectableIds` derives IDs from the stored filter. The route supplies its catalog. A retained screen cannot overwrite those IDs when its displayed chip falls back to All. A standalone or restored screen uses the same calculation on Select all. In `disconnectedFilterSelectAllThenHideWritesNothing` the route-first case previously selected unrelated lists and produced a write and toast. Both orders now leave Want to read, magic shelf 9 and shelf 10 visible, with zero selected IDs, preference writes or toasts.
2. **Cancelled refresh.** `ServerShelves.kt:238–244,344–345,367`, `SuspendCatching.kt:14–22`, `AppListsModule.kt:237–242,358–366`, `AppSmartListSave.kt:55–68`. The only catch in `ServerShelves.swift` uses `isCancellation` and retains the surrounding task check for other errors. `cancelledRefreshLeavesTitleOrderWithoutSaveToastOrOpen` saves In progress on Grimmory through a real `RoomServerShelfStore` over in-memory GRDB. Fetching shelf 9 throws `URLError(.cancelled)` with the task still active. Previously it wrote DateAdded and either toasted or opened. The inserted row now stays in Title order, with no toast and no open in either callback configuration.
3. **Server refusal.** `KavitaListsApi.kt:103–110`, `KavitaApi.kt:709–729`, `KavitaReadingListClientAdapter.kt`, `KavitaCollectionClientAdapter.kt`, `AppListsModule.kt:278–279,358–366`, `ServerShelves.kt:339–341`. The shared `withLists` maps a `KavitaError` from the request to `ListsError.illegalState(error.message)` after session handling. Transport errors propagate unchanged. `responseFromKavitaMapsReal403ForReadingListsAndCollections` uses a local URL protocol with the real KtorKavitaApi. It checks the raw 403 error, reading-list create and collection delete, plus offline requests for both adapters. Both refusal assertions failed before the fix. `responseFromKavitaPreservesRefusalThroughOwnerAndKeepsTransportGeneric` supplies the mapped error at AppCore's client boundary and exercises the real store, owner and toast. This contract test already passed before the fix. The adapter test catches the original defect. The owner shows “Kavita didn't save that: Kavita request failed (403 Forbidden): Read only” or “Couldn't reach Kavita, so nothing changed.” Neither error inserts or opens a list.
4. **Retained page.** `AppListLibraryModes.kt:187–194`, `ListsRoute.kt:276–279`, `UserListPage.kt:319–324`. The page reevaluates the supplied `takesBooksByHand` rule against its current list, including Add books in the empty-state cache key. Selection and Add books callbacks check current eligibility. `pageAfterOwnershipRefreshUpdatesAddBooksAndSelection` updates the same two-issue Akira row in GRDB, synchronizes the retained page and checks the library book menu. Previously Select remained available and selected issue 1. After ownership loss the actions disappear and old callbacks cannot select or open the library. Restoring ownership enables selection again.
5. **Independent stores.** `AppListsModule.kt:271–280,358–367`. Each store has a serial writer keyed by source and list kind, the routing key used by `ServerListStores`. Order and Hide finished use that same writer. `independentStoresFinishDuneWhileAkiraWaitsAndKeepSameStoreOrder` previously timed out waiting for Dune. With Kavita's Akira request held at the client, the preference write and Grimmory's Dune creation complete. A second Kavita creation waits until Akira is released with cancellation. No failure toast appears.
6. **Owner size.** `AppCblImport.kt`, `AppHomeReadingOrder.kt`, `ListsRoute.kt` and `AppListsModule.kt`. Private `AppCblImport` and `AppHomeReadingOrder` types now handle import and reading-order actions. The generic observation loop is a file-private helper. The public owner methods still forward the same inputs. `listsCoordinatorStaysUnder250LinesIncludingExtensions` failed before extraction. Across the class and six extensions the count fell from 269 to **223** excluding blank and comment-only lines, or 299 to **248** physical lines. Existing CBL and home-card tests also passed.

No new Kotlin file was due for porting. Other slice 37 behavior and the line 46 host work remain outside this round.

## 3. Test accounting

The four Kotlin suites have 15 cases. The original slice covers all 11 due here, including two completed partial ports. Three connection cases were already complete. The last SourceListOrderTest case awaits line 46's sync-settings mapping. This round adds seven Swift tests, six in AppCore and one in AppKavita. No Kotlin test was skipped or weakened by the changes.

AppCore reported the same three existing Android content-URI cache skips on each run, covering clear-all trim, non-clear trim and downloaded comic invalidation. The ZIPFoundation manifest emitted its watchOS v4 warning. No full-suite, Android, simulator, device or live-server run.

## 4. Deviations and questions

Review finding 6 is accepted. An immediate missing-session failure still reaches the callback one turn after the call returns. Same-store writes remain ordered as requested. The RAR failure below also appears in the original coder report. Its cause was not verified and no archive file was changed. No open lists question.

## 5. Commands and result lines

From `ios/`. Inspected `git status --short` and `git diff HEAD`, including a separate read of the untracked slice sources and both original reports.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter ListsRound1Test
Before production edits
✘ Test run with 1 test in 1 suite failed after 0.012 seconds with 2 issues.
✘ Test run with 6 tests in 1 suite failed after 0.837 seconds with 14 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter ListsRound1Test
After production edits
✔ Test run with 1 test in 1 suite passed after 0.011 seconds.
✔ Test run with 6 tests in 1 suite passed after 0.057 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
Run 1
✔ Suite AppListsRound1Test passed after 0.281 seconds.
✔ Suite ListsRouteAddedTest passed after 0.781 seconds.
✔ Test run with 489 tests in 76 suites passed after 0.782 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
Run 2
✔ Suite AppListsRound1Test passed after 0.266 seconds.
✘ Test addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload() recorded an issue at DownloadedRemoteComicPageSourceTest.swift:170:5: Expectation failed: current != old
✔ Suite ListsRouteAddedTest passed after 0.766 seconds.
✘ Test run with 489 tests in 76 suites failed after 0.766 seconds with 1 issue.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
Run 3
✔ Suite AppListsRound1Test passed after 0.254 seconds.
✘ Test addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload() recorded an issue at DownloadedRemoteComicPageSourceTest.swift:170:5: Expectation failed: current != old
✔ Suite ListsRouteAddedTest passed after 0.754 seconds.
✘ Test run with 489 tests in 76 suites failed after 0.754 seconds with 1 issue.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Suite FeatureListsAddedTests passed after 0.487 seconds.
✔ Test run with 106 tests in 21 suites passed after 0.487 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests
✔ Suite KavitaCatalogSyncServiceTest passed after 0.047 seconds.
✔ Test run with 143 tests in 14 suites passed after 0.047 seconds.

git diff --check
(no output)
```

## 6. Suggested port-plan entry

Line 37 is ready for re-review with findings 1–5 fixed and finding 6 accepted. Record the per-store write ordering, the shared request cancellation rule and the ownership check for retained pages. Keep the existing line 46 host checklist and the separate slice 36 RAR follow-up.

**Line 41** — In both GrimmoryShelfClientAdapter and GrimmoryMagicShelfClientAdapter, map Grimmory HTTP state failures to `ListsError.illegalState` with the source message intact. Preserve the Kotlin magic-shelf rule refusal message as well (`GrimmoryMagicShelfClientAdapter.kt:87–91`). Keep transport failures generic, preserve the unauthorized/session renewal path and propagate cancellation. Test a refusal with detail and a transport failure through both adapters.
