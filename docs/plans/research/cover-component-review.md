## C1 review — no BLOCKER, 4 SHOULD-FIX, 3 LATER

I reviewed all 116 changed paths against HEAD, including the moved files, and checked cache compatibility against `0.65.2`. No additional untracked files. I made no edits and ran no Gradle commands.

**I would fix the first four findings before shipping to the tablet.** Two are existing problems that the new shared component still leaves unresolved.

## SHOULD-FIX

### 1. Series search can leave visible issues without covers

**Scenario:** Open a long comic series → enter search without typing → scroll down through uncached issues → their jackets remain placeholders.

`LibraryScreen` passes its normal grid viewport into the search sheet's cards. The search sheet creates a separate `LazyVerticalGrid` with its own scroll state. The original grid is no longer composed, so its viewport cannot admit newly visible search results. `BookCover` disables its own visibility observer whenever a viewport is supplied.

- `LibraryScreen.kt:501–509,528,644–646`
- `LibrarySearchSheet.kt:44–54`
- `BookCover.kt:85–101`

**Fix:** Give the search grid its own viewport with zero leading items, or pass `viewport = null` to its cards. Add a test that scrolls the empty-query series search beyond the original viewport.

This gap existed in HEAD's grid prefetching and survives C1.

### 2. Old Journal covers can bypass the new catalogue resolution

**Scenario:** Version 0.65.2 cached a Journal jacket under an incomplete record without its file identity → the catalogue now contains a different edition or updated artwork → open that history entry while its full catalogue record is unavailable to the screen → the old thumbnail can win before the catalogue lookup runs.

The controller treats only records without `remoteId` as snapshots during indexed lookup. Journal and Settings reconstruct `remoteId`, so an existing thumbnail under the incomplete key short-circuits the new resolution. With a cold index, the same request can instead resolve the complete record and download another original.

- `RemoteCoverController.kt:88–93,138–146,223–239`
- `BookCoverPolicy.kt:24–27,43`
- `JournalCoverArt.kt:18–35`
- `SyncQueueRow.kt:35–39`

**Fix:** Apply the same incomplete-reference classification before indexed lookup and before fetching. Resolve the canonical identity first, with a compatible legacy-file fallback for existing 0.65.2 artwork. Test both cold and warm indexes with actual old files.

### 3. Long scrolling can leave a backlog of obsolete requests

**Scenario:** On a slow home server, scroll rapidly through several hundred uncached list entries → stop on a book you want to open → its cover waits behind requests for books already far off-screen.

Outside the Library grid, a cover needs only 1% visibility and one frame to schedule work. That work then belongs to `viewModelScope`. Leaving composition cancels the visibility effect, but the submitted controller job survives.

The four-permit semaphore limits active work. The queue of distinct waiting jobs has no bound or visibility-based cancellation.

- `BookCover.kt:84–105`
- `AppViewModel.kt:428–438`
- `RemoteCoverController.kt:149–178,207–212`

**Fix:** Track active consumers per request, discard queued requests without visible consumers, and prioritize the current viewport. Preserve shared transfers already serving another screen. Add a delayed fake-server test that scrolls through hundreds of items.

HEAD also retained submitted jobs. C1 improves admission for off-screen compositions, but the backlog remains possible.

### 4. Every uncached Kavita series can incur an unnecessary Room lookup

**Scenario:** Browse a cold library containing many comic series → each newly admitted series root performs an additional database query before its cover request → fewer useful requests get through the four available slots.

Kavita's synthetic series containers deliberately have neither file field. The new `hasCoverFileIdentity()` therefore classifies them as incomplete history references. These synthetic roots are derived from issues, so looking them up in `readable_items` does not recover a missing edition.

- `SeriesGrouping.kt:23–28,47–56`
- `BookCoverPolicy.kt:43`
- `RemoteCoverController.kt:157–161,235–239`
- `RemoteCatalogRepositories.kt:413–417`

**Fix:** Exempt complete synthetic series containers from catalogue resolution. Restrict resolution to genuinely incomplete references.

This is a new cost relative to HEAD. The query is an indexed single-row lookup on IO, so it is much cheaper than scanning 15,821 books, but it is unnecessary and has no separate result cache.

## LATER

### 5. Failed covers are requested again on every grid revisit

**Scenario:** Scroll past BookOrbit books with no artwork → scroll back → failed thumbnail requests run again, consuming bandwidth and delaying available covers.

The new viewport forgets departed admissions. HEAD retained signalled keys for the browse context. Successful files are protected by cache lookup, but failures have no cooldown. BookOrbit can explicitly report `hasCover == false`.

- `LibraryVisibleCoverPrefetcher.kt:34–41`
- `BookCoverPolicy.kt:24–27`
- `BookOrbitMapping.kt:117–119`
- `BookOrbitCovers.kt:25–32`

**Fix:** Keep a bounded negative-result cache keyed by source, artwork revision and variant. Invalidate it on refresh or connectivity recovery. Avoid remote requests when the source explicitly reports no artwork.

### 6. Pile and folder colours can stay on the generated placeholder colour

**Scenario:** Open a cold pile or list folder → its actual jacket loads successfully → the background can retain the generated jacket's colour until another recomposition or reopening.

Palette sampling watches `Grid`. Piles request `GridLarge`, and folders request `ShelfRow`. Registry updates are variant-specific, so the arriving artwork does not necessarily invalidate the palette observer.

- `BookCoverPolicy.kt:30–31`
- `LibraryCoverPalette.kt:62–71`
- `LibraryPileLayer.kt:152–156,172–176`
- `ListPageRoute.kt:98–107`

**Fix:** Observe artwork availability across variants for the same canonical book, or sample the actual displayed variant. No additional network request is needed.

This behaviour predates C1.

### 7. Clearing covers can immediately repopulate the cache

**Scenario:** Open Cached covers while online → tap Remove cached covers → see “Cover cache removed” while the live file count starts increasing again.

The page itself displays three preview covers. Clearing bumps the cover generation, which makes these visible covers eligible to fetch again immediately.

- `CoverCachePage.kt:68–81,119–129`
- `RemoteCoverController.kt:269–285`
- `BookCover.kt:87–97`
- `AppCoverPreloadController.kt:115–121`

**Fix:** Keep the preview in cache-only mode after removal until the user leaves the page or explicitly starts preloading.

The new count makes this existing behaviour particularly confusing.

## What checked out

| Area | Result |
|---|---|
| Drawing and accessibility | No regression found in RTL piles, series fronts, marks, fade, printed proportions, placeholder palettes, image sizes, content descriptions or test tags. |
| Motion | No lost recorded jacket, shared-element modifier, opening-film variant, folder flight or spread rendering found. |
| Local and downloaded books | Local file handling and downloaded-cover backfill remain intact. |
| Authentication | All three server repositories retain their authenticated download paths. No new direct HTTP image-loading route found. |
| Offline and hidden sources | No new connectivity or source-selection regression found beyond the incomplete-reference issue above. |
| Cache compatibility | Original filenames, thumbnail directories and v3 variant keys remain unchanged. No general cache eviction or forced redownload on upgrade found. |
| Concurrency | Four simultaneous original transfers are enforced by the singleton resolver, shared by browsing and preload. ShelfRow and ShelfPreview now also share their in-flight asset key. |
| Recomposition | No ordinary request-per-recomposition loop or new per-frame bitmap decoding found. |
| Lifecycle | No new policy lifetime leak or unsafe missing-provider crash found. |
| Architecture | No named hotspot grew. `AppViewModel` shrank by six lines. No Hilt provider side effects or incorrect feature dependency found. |

**Server artwork changes:** Versioned URLs still produce new cache identities. Kavita artwork replaced at an unchanged URL can remain stale after sync, as in HEAD. C1 does not introduce a freshness mechanism for that case.

## Settings counts

The two numbers measure different things. With 100 books, a successful five-variant preload can display:

- **500 of 500** cover images loaded in the last run.
- **Removing 600 cached cover files** keeps downloaded books and reading progress.

The additional 100 files are originals. The arithmetic is correct, and browsing can add more files independently. I would label the second number **“600 files on device, including originals and thumbnails”** to make the distinction explicit.

## Tests

I checked all **20 changed instrumentation fixtures**. No removed assertions or meaningful loss of their existing coverage found.

The new component tests genuinely exercise visibility, recomposition and generation changes. The transfer-limit test exercises the semaphore. The architecture rule catches the previous low-level drawing APIs.

The important remaining blind spots are the separate series-search viewport, old incomplete-key files on disk, queued requests after scrolling away, and synthetic-series lookup counts. The new history test uses a fake whose cache always misses, so it cannot detect finding 2.

This was a static review. I did not independently verify frame times, network traffic or rendering on the tablet.