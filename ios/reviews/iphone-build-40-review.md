# Review before the version after iPhone build 40

One fresh Codex session (gpt-6.3-astra, high, read only), 28 December 2026, over `e5aa09f3..ca9a2a38` (builds 38, 39 and 40). Its [brief](iphone-build-40-review-brief.md).
Every finding was read again in the code, and all eight are real. All are fixed, none is left:

| # | Answer |
|---|---|
| 1 | Fixed: a page of history or recent updates that repeats a row of an earlier page fails the sync, and nothing is replaced. These rows have no number of their own (one session can hold two series), so they are compared whole (`repeatedHistoryOrUpdatesAreAFailureAndASharedSessionIsNot`) |
| 2 | Fixed for Kavita and Grimmory: the sync remembers which books the journal knew before it asks for the book list, and keeps that over a renewed sign-in and another address (`syncRefreshesSavedTokenWhenJournalPullIsUnauthorized` in both suites). A later sync still brings back history the server has, as before |
| 3 | Fixed: the words wait until the Library is on the screen. Another tab, a list's page or Cancel gives them up (`listsSearchWaitsForALibraryThatOpensForTheFirstTime`) |
| 4 | Fixed: picking that starts from a search shows and selects the found lists only (`aSearchPicksAmongItsResultsWhereverTheyAre`) |
| 5 | Fixed: a cancelled check leaves everything as it found it. If it had joined a running check, the server stays "checking" until that one answers; it never puts Online over a newer failure (`cancellingNewerRetryLetsRunningCheckPublish`, `aCancelledCheckLeavesANewerFailureOfASyncAlone`, `anOlderFailureCannotUndoASyncBehindACancelledCheck`) |
| 6 | Fixed: the Search key opens the first list, or the first book when no list matches (`theSearchKeyOpensTheFirstResultAndAMissingIssueItsList`, app test `testListSearch`) |
| 7 | Fixed: such an issue says "Not in your library" and opens the list that names it (same test) |
| 8 | Fixed: a book shows its author and is found by it, a comic its series (same test) |

## The report

## 1. Blocks the version — A repeated Kavita history page silently removes cached history

`DataKavita/KavitaPagination.swift:43–56` · `DataKavita/KavitaApi.swift:466–468` · `CoreDatabase/JournalCacheMerge.swift:91–126`

**Reproduce.** The Journal contains synced reading sessions A and B. Kavita announces two pages containing two sessions in total. It returns A on both pages, advancing the pagination header correctly.

The history request supplies no row identity to the pagination helper. Both rows count towards the total, so the response passes validation. The journal merge deletes the existing clean history and inserts A twice under the same database key. B disappears from the device until a subsequent successful pull. The server copy survives.

Recent series updates have the same missing duplicate check at `KavitaApi.swift:377–378`.

**Smallest fix.** Check cross-page overlap using a stable identity appropriate to each endpoint. Reject incomplete history before replacing the cache.

**Test.** Extend `KavitaPaginationTest` with advancing headers and repeated history and recent-update rows. Seed the journal database with A and B and verify that both survive the failed history pull.

**Evidence.** Proven by reading every caller through the database replacement and conflict handling.

## 2. Should be fixed — A journal deletion can be undone by the same sync

`DataKavita/KavitaJournalSyncSupport.swift:11–13,35–41` · `AppKavita/KavitaCatalogSyncService.swift:342–348` · `AppKavita/KavitaAuthHelpers.swift:26–37` · `CoreDatabase/JournalCacheMerge.swift:38–40`

**Reproduce.** Start a Kavita sync, wait until reading history is requested, then remove a book from the Journal. Have the history request return 401, followed by successful token renewal and a successful retry containing that book's history.

The retry takes a fresh snapshot of known journal IDs. The removed book is already absent, so the merge treats the incoming history as new and restores it despite the successful removal confirmation.

There is also an earlier window during catalog fetching, before the first journal snapshot. Grimmory has the same snapshot placement in `DataGrimmory/GrimmoryJournalSyncSupport.swift:22–23`.

**Smallest fix.** Capture the known journal IDs once at the beginning of the logical sync and preserve them across token and address retries.

**Test.** Gate the history request, delete the book, return 401, renew and retry. Assert that its review, events and sessions remain absent. Repeat with deletion during catalog fetching.

**Evidence.** Proven through the Kavita deletion, renewal and merge callers. The Grimmory snapshot placement is confirmed by reading.

## 3. Should be fixed — Lists loses the search when Kavita shelves are still loading

`YabaiApp/LibrarySearchPanelHost.swift:10–13,65–72` · `AppCore/AppLibraryStateRecomputeCoordinator.swift:96–110` · `YabaiApp/ListsRoute.swift:91–99`

**Reproduce.** Cold-start on a restored Lists tab with Kavita selected. Let the catalog hydrate while Lists remains open, before visiting Library. Search for `moon` and press **Search Kavita for “moon”**.

Opening the source can schedule shelf computation and return before publishing the Library route. The immediately following `openSearch` still sees Lists and returns. When Library finally appears, it shows the ordinary page. Leaving Lists also clears the original query.

**Smallest fix.** Retain a pending source and query until the matching Library root is published. Consume it once and discard it if another navigation supersedes it. The existing pending book-page request provides a precedent.

**Test.** Extend `AppListsHostsTests.swift:78` with a cold Lists launch and a gated Kavita shelf resolver. Verify the query opens exactly once after release, and never opens after switching elsewhere.

**Evidence.** Proven by tracing route restoration, hydration, presentation retention, asynchronous recomputation and the search handoff.

## 4. Should be fixed — Selecting a search result can put an invisible list into a bulk action

`FeatureLists/ListsScreenState.swift:241–248,293–295,316–323` · `FeatureLists/ListsOverviewControls.swift:46–53` · `FeatureLists/ListsRouteState.swift:52–54` · `AppCore/ListsTopBar.swift:99–114`

**Reproduce.** Open **Your lists**, search for a name belonging only to a Kavita list, then long-press that result and choose **Select several**.

The header says “1 selected”, but the picker contains only Your lists. The selected Kavita list cannot be seen or individually deselected. Hide still acts on it. Pressing Select all replaces the selection with lists from the original place, including unrelated results.

**Smallest fix.** Make the picker and Select all use the same search-result collection when selection begins from search.

**Test.** Extend `AppListsHostsTests.swift:161` with lists from two places. Check the visible selection, deselection, Select all and the exact IDs passed to Hide.

**Evidence.** Proven by reading the complete search, menu, picker and bulk-action paths.

## 5. Should be fixed — Cancelling an overlapping connectivity check can strand a reachable server

`AppCore/RemoteSourceConnectivityStartupCoordinator.swift:169–190` · `DataRepository/RemoteSourceConnectivityPolicy.swift:29–36`

**Reproduce.** Start with unknown connectivity. A missing cover starts a slow server check. Start a second retry, cancel it, then let the original check return Online.

Cancellation restores the original unknown state while the first check is still running. Its successful answer subsequently fails the `finishChecking` guard. The server remains Unknown, covers and downloads remain blocked, and the screen's one-time probe has already been consumed.

The related rollback path can also restore a previous Online over a newer sync failure because it shares the exception intended for a successful server response.

**Smallest fix.** Keep Checking while an older valid probe remains outstanding. Separate cancellation rollback from successful completion so that only a real successful response can override Offline.

**Test.** Run the existing `cancellingNewerRetryLetsRunningCheckPublish` case with an initially unknown source. Add the inverse case where a sync marks the server unavailable before an Online-originating retry is cancelled.

**Evidence.** Proven by reading the probe registration, cancellation, completion and cover-request callers. The existing overlapping-retry test starts Offline, which masks the first failure.

## 6. Should be fixed — The Lists keyboard Search key does nothing

`FeatureLists/ListsScreen+Views.swift:68–70` · `YabaiUI/AppSearchField.swift:49` · `YabaiUITests/LoopJournalListsWalkthrough.swift:289–298`

**Reproduce.** Search Lists for `wan` with “Want to read” first in the results. Press the keyboard's Search key.

Only the keyboard closes. The component specification requires opening the first current result. The same failure occurs when only books match.

**Smallest fix.** Submit through the existing list or book opening actions using the first result for the current query.

**Test.** Restore keyboard submission coverage for a matching list, a books-only query and an empty result. The previous Lists search test exercised `panel.submit()`. Its replacement explicitly taps the result, leaving submission untested.

**Evidence.** Proven by reading the field, its sole Lists submission callback and the changed tests.

## 7. Should be fixed — Missing imported comics lead to an unrelated Library page

`FeatureLists/ListsSearch.swift:16–32,109–124` · `FeatureLists/CblImport.swift:154–160` · `YabaiApp/LibraryBookPageHost.swift:20–44`

**Reproduce.** Import a `.cbl` reading order containing an issue absent from the library, for example `Salt #7`. Search Lists for that issue and tap its result.

The result has a normal opening action and chevron. It passes a synthetic `cbl:` item to the book-page request, which switches to Local and waits for an ID that the catalog does not contain. No book page or explanation appears.

**Smallest fix.** Present unresolved imported issues as unavailable, or open their containing list where the missing issue is already represented.

**Test.** Import a partially matched reading order, find an unmatched issue and verify that tapping it cannot switch to an unrelated library or leave a pending book request.

**Evidence.** Proven through import, persistence, search and book-page resolution. The rewritten search retains this earlier limitation.

## 8. Can wait — Lists omits book authors from results and matching

`FeatureLists/ListsSearch.swift:16–19,109–122` · `FeatureLists/UserListModels.swift:239–244` · `CoreModel/DomainModels.swift:169–174`

**Reproduce.** Add two EPUBs with the same title and different authors to a list. Search by title, then by either author's surname.

The rows omit the authors, making the books difficult to distinguish. Searching by author finds neither. For books, `primaryText` repeats the title and `secondaryText` contains the author. The search implementation ignores the latter.

**Smallest fix.** Use the book's author and the comic's series as the supporting and searchable text, with the stored entry as fallback.

**Test.** Check two identically titled books with different authors, including a catalog that has not finished loading.

**Evidence.** Proven by reading the entry creation, index and row-rendering callers.

## What I did not check

- I found **no older-state overwrite, lost pending computation or stale route/stream write** in the requested synchronous re-entry trace. The new observation test reads during notification but does not perform a nested update. Actual SwiftUI re-entry remains unverified.
- I did not verify scroll restoration under keyboard and rotation changes, VoiceOver navigation, accessibility text sizes, PDF appearance transitions, animation timing, memory usage or transfer progress on a running device.
- I did not inspect real Kavita pagination responses or establish how frequently the repeated-page condition occurs.
- This was a static review of `e5aa09f3..HEAD`. I changed no files and ran no builds, tests, Xcode, simulator or Gradle commands.
