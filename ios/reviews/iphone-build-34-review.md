# iPhone build 34 review

I found no demonstrated P1. The first two P2s can hide valid books or keep removed books on screen. Both are in the existing paging window that build 34 retains. I would address them before relying on the cached grid after a sync.

Paths below are relative to `ios/YabaiKit/Sources/` unless otherwise marked. **Ran** means a scratch test reproduced the stated result in Swift. **Read only** means I traced the code without running that scenario.

## P2 · Wrong or missing results

### 1. A smaller Kavita library can look empty after a sync — Ran

`FeatureLibrary/LibraryGridPagingWindow.swift:134–141,286–312` · `CoreDatabase/LibraryGridPagingSource.swift:20–35` · `AppCore/LibraryGridPagingCache.swift:30–31`

Sort 500 roots by date added, scroll to index 150, then sync down to 20 roots. The refresh starts at 150 − 90 = 60. The database uses that offset verbatim and an empty result has no previous or next key. The window accepts it as a successful refresh. In `smallerCatalog` the requested offsets were 0 and 60, the resulting count was zero, and there was no failure or further page to load. There is no tile left to trigger a load.

An out-of-range refresh should retry from a valid offset and show the 20 remaining roots. This predates build 34.

### 2. Leaving during a refresh can keep the previous catalog indefinitely — Ran

`FeatureLibrary/LibraryGridPagingWindow.swift:155–167,185–193,273–288,313–315` · `AppCore/LibraryGridPagingCache.swift:58–69,85–93` · `FeatureLibrary/LibraryScreen.swift:89–92,205–208`

Open 500 Kavita roots by title. Sync down to 20. Leave the grid after the replacement source subscribes but before its first load completes, then return with the same sort and filters. The window installs the new source before replacing the old pages. Cancellation leaves both in place. On return the window sees a source and nonempty pages, skips refresh, and waits for another write. The replacement subscription already includes the sync in its initial state.

In `cancelledReplacement` the returning observer subscribed again, but the load count stayed at two and the old 500 remained with no refresh or error. Keep the invalidation outstanding until the replacement pages are committed. This also predates build 34.

**Scope of the paging change.** Only Kavita currently reaches the database pager (`CoreModel/SourceProfiles.swift:167,200,226`, `AppCore/LibraryPagingFeature.swift:5`, `YabaiApp/LibraryRoute.swift:128–132`). The added test calls the cache directly for Grimmory (`ios/YabaiKit/Tests/AppCoreTests/LibraryGridPagingCacheTest.swift:145–173`). In the app that switch already left the single Kavita window intact in build 33. The test therefore gives no evidence that switching libraries on the phone now avoids an empty first frame.

### 3. Kavita can keep a replaced or deleted cover across syncs and restarts — Read only

`AppCore/RemoteCoverController.swift:85–102,206–218,286–290` · `DataKavita/KavitaDtos.swift:1320–1326,1436–1439` · `DataRepository/RemoteCacheNames.swift:13–27,61–68` · `FeatureLibraryCovers/RemoteCoverCacheResolver.swift:39–42,64–74`

Cache a chapter thumbnail, replace or remove the server artwork without changing the series or chapter ID, then run a full sync. The chapter URL contains the chapter ID and optional API key. The cache strips the key and has no artwork revision. The registry keeps the same address, and even an explicit lookup accepts the old persistent thumbnail and stops before contacting Kavita. Reopening the app can hit the same file.

The disk limitation predates this change. Retaining addresses assumes an identity change that Kavita does not guarantee. Use a cover revision or revalidate unversioned artwork so a replacement appears and a confirmed deletion retires the saved picture.

### 4. A mounted tile can keep superseded artwork even with a new cover identity — Read only

`FeatureLibrary/LibraryCoverImageRequests+Views.swift:93–105` · `FeatureLibrary/LibraryCover+Views.swift:49,83–84,107–110` · `AppGrimmory/GrimmoryCoverRepository.swift:10–11`

Keep a Grimmory book visible with its first cover loaded. Sync a new cover version for the same book with no local thumbnail, then let the replacement fail or remain unavailable offline. Grimmory has no remote display fallback. The provider can return nil, and the new nil-request path keeps the picture indefinitely because the jacket ID is still the book ID. A freshly mounted copy of the same book shows a placeholder.

Keep the picture through a temporary lookup for the same artwork. Retire it when the artwork identity changes or the cover is confirmed gone. I found no equivalent leak between distinct book IDs.

### 5. A tap can open a list from the previous search — Ran

`FeatureLibrary/LibrarySearchPanel+Views.swift:66–70` · `FeatureLibrary/LibrarySearchPanelState.swift:99–104,148–162,206–207,224–226`

Search Lists for “day”, change the query to “night”, then tap the outgoing “Daylight” row before the new results arrive. Query changes mark results unready but leave `foundLists` in place. The tap checks only membership and closing state. In `staleList` the panel closed and called the opener for the old list.

Require current results and the row's displayed query, as the book and tag actions already do. Return already checks readiness.

### 6. Search can miss a newly loaded shelf or keep a deleted one — Read only

`YabaiApp/ListsRoute.swift:235–245` · `FeatureLibrary/LibrarySearchPanelState.swift:108–111,163–174` · `YabaiApp/LibrarySearchPanelHost.swift:103–114,134` · `YabaiApp/AppListEffects.swift:101–106,119–122`

Open Lists and type a shelf name while shelves are still refreshing. Let the server add, rename or delete a shelf without changing any books. The drawer updates, but the search panel captured names and presentations during its last book-results update. The host compares only library inputs, tag sorting and filter panels. It can skip the update entirely. The same query can keep showing no matches, and Return can open a book even though a matching list now exists.

Refresh the list section and its first-match action when the list catalog or visibility changes, independently of book computation.

### 7. A displaced search can still navigate to its queued list — Read only

`FeatureLibrary/LibrarySearchPanelState.swift:99–103,214–222,240–242` · `YabaiApp/LibrarySearchPanelHost.swift:17–20,47–51,73–86` · `YabaiApp/ListsRoute.swift:65–72,245`

Tap a list result, then change the underlying route before dismissal finishes. For example, select Settings through the owner and let the frame update. The host detaches and cancels the displaced panel. Its pending list ID survives, and `finishClosing()` calls the list opener after the host has rejected the stale close. The opener changes the open list and selects Lists again.

Apply the same current-panel, origin, source and reader checks to the queued list action as to other navigation outcomes. Displacing a search should discard its pending navigation.

### 8. Lists still decodes warmed folders again on 3× phones — Ran

`YabaiApp/AppCoverWarmup.swift:34,83–85` · `YabaiApp/ListsRoute.swift:265–267` · `FeatureLibrary/LibraryCover+Views.swift:58–60` · `FeatureLibrary/LibraryCoverImageRequests.swift:44–51` · `FeatureLibraryCovers/DecodedCoverCache.swift:10–14`

Start with saved folder artwork on a 3× phone, let preparation finish, then open Lists. The variant now matches, but preparation uses the default density and the folder uses the display scale. In `shelfKeys` the same ShelfRow file requested **320 × 480** during preparation and **360 × 540** for display. Width and height are both part of the decoded cache key. The first decode cannot satisfy the second request and both entries can occupy memory.

Use the same effective display scale for preparation and rendering. The minimum size masks the mismatch at 2×.

### 9. Startup can finish before server folders arrive or wait after leaving — Read only

`YabaiApp/AppCoverWarmup.swift:114–127` · `AppCore/AppListsCatalogData.swift:62–65,75–92` · `YabaiApp/AppListEffects.swift:71–73,119–122`

Start with saved shelves. Let source hydration finish while the catalog is still rebuilding or before the shelf store publishes. The second pass observes only `lists.catalogData`, checks hydration separately and accepts any non-nil snapshot. A previous snapshot can contain zero shelves because unready shelves become an empty array. Preparation returns and misses the later, complete snapshot.

Conversely, open a reader or switch to Journal before hydration completes. The catalog producer stops there. Hydration alone cannot wake this observer, so the application-scope task can stay parked until a return or teardown. Observe readiness and route together, require a snapshot matching current inputs with shelf loading complete, and end the startup pass when its screen is no longer relevant.

## P3 · Smaller issues

### 10. A queued cover promotion can cross the sync boundary — Read only

`FeatureLibraryCovers/VisibleLibraryCoverRegistry.swift:62–83,91–98` · `AppCore/RemoteCoverController.swift:212–236,286–290` · `AppGrimmory/GrimmoryCacheHelpers.swift:8–9`

Start with a resolved local original. While scrolling, let a generated thumbnail queue for idle promotion, sync, then stop scrolling before fresh validation. The saved-file early return preserves the whole entry, including its pending URI. Idle promotion publishes that pre-sync URI without checking the new source version. This matters when the file key changes while the display URL stays the same, for example a changed Grimmory remote file ID. Keep the resolved address but clear or revalidate queued promotions from the previous generation.

### 11. The first 24 prepared folders can exclude the first visible one — Read only

`YabaiApp/AppCoverWarmup.swift:72–80` · `FeatureLists/ListsDrawer.swift:11–20` · `FeatureLists/ListsBrowse.swift:235–256`

Pin a never-opened server shelf with distinct artwork after opening 24 personal lists. The compact drawer puts the pin first. Preparation sorts the raw lists by last-opened time and takes 24 before applying visibility or pin preferences. Even hidden folders can spend the allowance. Take the first visible folders in drawer order.

### 12. Background and memory-warning trims can be partly undone by running decodes — Read only

`FeatureLibraryCovers/DecodedCoverCache.swift:48–50,62–66,80,94–111` · `YabaiApp/UnifiedReaderRoute.swift:134–145`

Let a decode start with the cache near its trim target, then background the app or deliver a memory warning before it finishes. Trimming evicts existing entries once and leaves the generation unchanged. The earlier decode can insert immediately against the full budget, and startup preparation can continue filling it. The full cap still holds. Invalidate pre-trim insertions and pause speculative work under pressure so it does not immediately reclaim the released memory.

### 13. Cold thumbnail misses perform synchronous disk work during drawing — Read only

`AppCore/RemoteCoverController.swift:39,91–112` · `AppCore/RemoteCoverDataSource.swift:20–23` · `FeatureLibraryCovers/PersistentRemoteCoverStore.swift:61–65,78–86` · `DataRepository/StoredFile.swift:6–10`

Open a cold library with missing thumbnails and redraw before the index finishes. Each unresolved display hint can now reach `lstat` on the main actor. The once-per-entry guard only gates the asynchronous lookup. Keep the immediate hint memory-only and use the existing off-main lookup for individual files. I did not measure a stall.

### 14. Covered Journal controls remain eligible for interaction — Read only

`YabaiUI/AppCardPile.swift:94–98,126–145` · `FeatureJournal/JournalStatsCalendars+Views.swift:61–72`

In a compact Year view with reading activity, scroll a shorter card over the calendar. The page-coloured extension paints over the lower months but explicitly ignores touches and accessibility. The underlying month buttons remain enabled and exposed in the view tree while their card is still one of the visible edges. The pile has no interaction or accessibility boundary for the covered area. Limit activation and focus to exposed content, or use ordinary scrolling with VoiceOver. Actual touch dispatch and focus order need a device check.

## What looked right

- **Saved covers.** Changed URL identities select separate entries. Source resets detach active requests before cancellation, and nonce and version checks reject late fetch completions. A fresh prefetch key allows another attempt.
- **Decoded covers.** The budget is 1/24 of physical memory bounded to 64–384 MiB. Cost uses row bytes × height. A full clear invalidates in-flight insertions and a changed file revision rejects stale decoded data.
- **Library.** A changed sort or filter replaces that source's window and cancels its lifetime. Different jacket IDs suppress old images immediately, and request tickets guard late completions.
- **Downloads.** Each repository enumerates its directory once per call and checks matching files for support, regular-file type and nonzero size.
- **Startup.** Preparation uses local files, runs the decode work off the main actor and checks cancellation between books.
- **Search.** Lists uses the shared panel. Current list matches precede tags and books. Cancel leaves the Library query and filters alone. The Lists edit guard protects a draft. The drawer updates its query directly and still saves it in scene state.
- **Journal.** Single cards and accessibility type sizes scroll normally. Wide columns bypass the pile. Tall cards expose their ends before pinning, the last card keeps its natural layout space, and height measurements follow slot IDs. Reduce Motion and High Contrast suppress sinking and dimming.
- **Settings.** The summary key covers items and per-source sorting choices. Cancellation is checked before publishing the count and its key.

## Verification and limits

Reviewed `git diff cb8f0aa9 -- .`, the new files, tests and owner feedback in `../IOS_PORT_PLAN.md:23–46`. `git diff --check cb8f0aa9 -- .` produced no diagnostics. The only retained review file is `ios/reviews/iphone-build-34-review.md`. This round has no Kotlin counterpart or ported tests.

One run of `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'Build34ReviewScratch'` used a controlled paging source matching the database offset behavior, panel state and request sizes. The assertions describe the faults, so passing means each was reproduced. I removed the scratch file after the run.

```text
✔ Test staleList() passed after 0.001 seconds.
✔ Test shelfKeys() passed after 0.001 seconds.
✔ Test smallerCatalog() passed after 0.006 seconds.
✔ Test cancelledReplacement() passed after 0.116 seconds.
✔ Suite Build34ReviewScratch passed after 0.116 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.116 seconds.
```

I did not run the full suite, app walks, simulator or device builds. I did not exercise live servers, production database timing, sign-out or clearing during a load, actual memory pressure, cold-start timings, Back and edge swipes, iPad or landscape transitions, VoiceOver, or changing and removing Journal cards mid-scroll. The paging tests isolate window behavior. They do not measure how frequently the timing occurs on a phone.

For the port plan, keep the build 34 changes pending phone verification, particularly library switching, 3× folder reuse and Journal interaction. I left the plan unchanged.
