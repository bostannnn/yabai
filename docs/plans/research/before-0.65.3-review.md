**Verdict — one known BLOCKER remains. I found no new blocker, but I would fix the scoped-series mismatch and the remaining progress races before releasing 0.65.3.**

The S2 fix round closes the ordinary cases, but findings 4 and 5 still have narrower failure paths. The four targeted C1 fixes hold.

## BLOCKER

### 1. Retained reading can reach another account — known S2 #1

`DomainModels.kt:125–134`, `KavitaProgressSyncSupport.kt:24–34`, `GrimmoryProgressSyncSupport.kt:20–36`, `GrimmoryJournalSyncSupport.kt:242–255`

- **Scenario:** Server A removes book 42 with an unsent position and private review → connect to server B of the same type, where 42 is another book → sync can send A’s reading and review to B.
- **Fix:** Bind pending records to their originating connection and account. With Room 39, quarantine retained uploads when that identity changes.

This is the previously acknowledged risk. It remains relevant to Kavita and Grimmory.

## SHOULD-FIX

### 2. A scoped pile can lose a book you're actively reading

`LibraryPileEntries.kt:21–30`, `LibrarySeriesNext.kt:21–24`, `LibraryPileModel.kt:101–115`, `LibraryFilters.kt:130–133`

- **Scenario:** A grouped BookOrbit series has a half-read issue in Comics and a more recently read issue in Manga. Two unrelated Comics are also in progress → select Comics → its pile and chip show two cards, but tapping the chip opens three titles, including the missing series.
- **Cause:** The pile selects one issue per series across the whole source before applying library scope. The grid recognizes every library represented by the series.
- **Fix:** Select the most recent eligible in-progress issue within the chosen library before deduplicating the series. Preserve global reading order when determining an unopened successor.

This is separate from the deliberately accepted unopened reading-order card discrepancy.

### 3. A queued upload can miss removal coordination — residual S2 #4

`ProgressPushPlan.kt:33–51`, `ProgressUploadLock.kt:17–26,45–55`, `ReaderSessionProgressStoreAdapter.kt:86–88`, `KavitaProgressSyncSupport.kt:24–34`

- **Scenario:** An upload batch contains A and B → A is slow, and a concurrent refresh removes B → B remains individually reachable when its turn arrives, so its upload succeeds → B becomes CLEAN without cleanup. Its old position can reappear when the book returns.
- **Cause:** Only the currently executing upload remembers removal. The remaining batch still holds its earlier catalogue snapshot.
- **Fix:** Track queued uploads through settlement, or recheck committed catalogue membership before each send and settlement. Cancel removal cleanup if the book genuinely returns.

The ordinary race involving an already active upload is fixed.

### 4. Closing a PDF can resurrect an older position — residual S2 #5

`PdfReaderSession.kt:47–54,76–80,132–136`, `PendingProgressPush.kt:63–75`, `RoomReaderSessionStore.kt:134–162,303–308`

- **Scenario:** An open PDF has saved page 3 → sync accepts another device’s sufficiently newer page 30, then catalogue cleanup removes the book → close the PDF without turning another page → its cached page 3 is saved again as DIRTY.
- **Cause:** The tombstone knows page 30. It interprets the different page 3 as fresh navigation.
- **Fix:** Skip persistence of an already stored navigation revision on leave. Apply the same rule to other reader lifecycle callbacks.

Identical-location replay is correctly rejected now.

### 5. Keep from one server can stop another server’s uploads

`SettingsScreen.kt:95–100,126`, `SyncStatusSettingsPage.kt:144–149,184–210`, `AppViewModel.kt:569–570`

- **Scenario:** Kavita and Grimmory each have a removed book with unsent reading → follow Kavita’s “1 book needs your choice” link and press Keep → uploads for both servers stop.
- **Fix:** Scope the linked page and Keep action to the originating server, or explicitly label the action with the total number of books and affected servers. Pass the displayed IDs into the action.

The shared page identifies the servers in its rows, but the action has broader consequences than the originating link suggests.

### 6. Removing the last library loses its recovery action after restart — known S2 #6

`RemoteCatalogRepositories.kt:183–189,492,506`, `PendingUploadCatalog.kt:21–25`, `RemoteCatalogSyncSupport.kt:83–89`

- **Scenario:** The last library disappears with unsent reading → restart before choosing Keep → Settings reports ordinary waiting uploads that Retry cannot deliver.
- **Fix:** Persist evidence of a successful empty catalogue per connection. Also publish success for unchanged empty refreshes.

### 7. Rapid scrolling still delays newly visible covers — known C1 #3

`BookCover.kt:84–105`, `RemoteCoverController.kt:150–178`

- **Scenario:** Scroll through hundreds of uncached books against a slow server → stop on a desired book → its cover waits behind requests for books already far off-screen.
- **Fix:** Drop queued requests without visible consumers and prioritize the current viewport while preserving shared transfers.

## LATER

| Finding | Scenario and fix |
|---|---|
| **8. Selected cover resets across scopes** — `LibraryScreen.kt:211`, `LibraryFoldPage.kt:155–168,190–212` | Swipe to the fifth book → select its library, where it remains eligible → the first card replaces it. Retain the manually selected ID outside the scope key and restore it when eligible. |
| **9. Position can be clipped in a very short split window** — `LibraryFoldMetrics.kt:141–164`, `LibraryPileLayer.kt:118–120`, `LibraryPileHint.kt:19–34` | Expand a multi-card pile in a 240 dp-high window with enlarged text → the minimum cover and rendered words can exceed the remaining height, obscuring the position. Reserve the position first and reduce the facts or move the position into the toolbar at this extreme. |
| **10. Decimal volume numbers lose their action label** — `ComicVolumeNames.kt:8–25`, `LibraryPileModel.kt:157,202–208` | Open a series whose successor is `v4.5` → the card can say “Volume 4.5” while the action says “Read”. Preserve the recognized display number separately from the integer used for ordinal comparisons. |
| **11. BookOrbit series roots still take the slow cover path** — `RemoteSeries.kt:11–16`, `SeriesGrouping.kt:47–56`, `BookCoverPolicy.kt:47–51`, `RemoteCoverController.kt:88,138–160` | Open a grouped BookOrbit library with cached series artwork while other transfers occupy the slots → synthetic roots can show placeholders while waiting for unnecessary catalogue lookups. Exempt complete BookOrbit synthetic roots as already done for Kavita. |
| **12. Missing artwork is requested repeatedly — known C1 #5** — `LibraryVisibleCoverPrefetcher.kt:34–41`, `BookCoverPolicy.kt:24–28` | Scroll away from books without artwork and return → failed downloads repeat. Cache negative results with a cooldown and invalidate them on artwork changes. |
| **13. Background colour can remain stale — known C1 #6** — `BookCoverPolicy.kt:34–35`, `LibraryCoverPalette.kt:62–71` | Open a cold pile or folder → its actual cover arrives while the placeholder colour remains. Observe the displayed artwork variant. |

## Where I found nothing

- **Pile scope and navigation.** No additional defect in All titles, ordinary Kavita libraries, empty phone and tablet piles, chip Back, or saved filter restoration. Grimmory and Local retain their existing source-wide behaviour. The unopened reading-order successor discrepancy is explicitly accepted in `BOOKORBIT_PLAN.md:1336`.
- **Performance.** Scope changes reuse the existing shelf ordering and history indexes. I found no new full 15,821-item catalogue pass attributable to pile scoping.
- **Pile wording.** Ordinary integer volumes, numbered issues, unknown numbers and reading-order overrides look correct. No additional issue identified for normal phone or tablet dimensions.
- **Settings.** Per-server waiting, failed and choice counts reconcile, including mixed states and multiple artifacts for a removed book. Back returns to the originating server. BookOrbit does not invent a Full sync timestamp when none exists.
- **S2.** Findings **2 and 3** appear fixed. Finding **7** now has a Keep recovery path while the book is missing. I found no production writer creating the problematic Kavita/Grimmory states during ordinary use.
- **Cold start.** No hydration dependency cycle found. Reader hydration runs independently of catalogue hydration and loads progress and sessions. The wait remains unbounded if hydration never succeeds, but I found no normal execution path demonstrating a hang. Actual latency remains unmeasured.
- **C1.** Findings **1, 2, 4 and 7** are fixed for the reported scenarios, including independent search visibility, incomplete-reference resolution, Kavita synthetic roots and cache-only previews after clearing.
- **Release integrity.** No unexpected manifest, ProGuard, migration, baseline or test-only production changes. Room remains **39**. `app/build.gradle.kts:14–15` still declares **0.65.2 / 76**. Bump that before tagging, since `.github/workflows/release-apk.yml:34–36` checks the version against the tag.

Reviewed `df54f815..68d3819b` and both previous reports. This was a static, read-only review. I made no edits, ran no Gradle commands and did not verify rendering or timing on the tablet.