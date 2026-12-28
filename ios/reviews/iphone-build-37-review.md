# Review before iPhone build 37

One fresh Codex session (gpt-6.3-astra, high, read only), 28 December 2026, over `99becbfa..95dbb92a`. Its [brief](iphone-build-37-review-brief.md).
Every finding was read again in the code. What was done with it:

| # | Answer |
|---|---|
| 1 | Fixed: Undo asks only for the issues that are not on their way yet (`undoBringsBackTheIssuesThatAreNotOnTheirWayYet`) |
| 2 | Fixed: Undo waits for a check of the server that is running (`undoWaitsForARunningCheckOfTheServer`) |
| 3 | Fixed: an Undo that can't be queued says "Couldn’t download … again" (`undoThatCannotBeQueuedSaysSo`) |
| 4 | Left: a deletion that fails halfway through a selection takes a disk error. The app says it couldn't remove the download; Undo brings nothing back |
| 5 | Left: it takes Remove within the two seconds a downloaded PDF or EPUB waits for the server's page. The reader then shows its error page, and nothing is lost |
| 6 | Left: two removals and one Undo while the server is being checked |
| 7 | Fixed: a list's order that is the same array is not compared book by book (`AppReaderListContext`) |

## The report

**No P1. I found nothing that blocks build 37.** Five P2 findings and two P3 findings.

Static review of all 13 changed files against build 36 and their callers. No code changes, builds or tests. Paths below are relative to `ios/YabaiKit/Sources/`.

## P2

**1. Undo can leave most of a series missing — High confidence**  
`AppCore/AppRemoteDownloadController.swift:230–244`, `FeatureDownloads/RemoteDownloadQueueController.swift:142–151`  
Download issues 1 and 2 manually. Put only issue 1 in a list with “Keep the next 3 downloaded” enabled. Remove the series. Wait for Lists to start downloading issue 1, then tap Undo during the transfer.  
The queue rejects the entire batch because one issue is already downloading. Issue 2 never comes back.  
**Fix:** Retry individual issues on overlap, as `AppListDownloads.swift:127–128` already does.

**2. Undo gives up on a reachable server — High confidence**  
`AppCore/AppRemoteDownloadController.swift:151–157,235–240`, `DataRepository/RemoteSourceConnectivityPolicy.swift:8–16`  
Remove a book while Kavita is offline. Rejoin Wi-Fi and tap Undo while the automatic connection check is running.  
“Can't reach Kavita” appears and nothing is queued, even if the check succeeds a moment later.  
**Fix:** Wait for the running check to settle before reporting that the server is unreachable.

**3. Undo can fail silently — High confidence**  
`AppCore/AppRemoteDownloadController.swift:232–245`, `FeatureDownloads/DownloadQueueStore.swift:114–124`  
Remove a book online and tap Undo when the queue database cannot insert the row, for example on a full device.  
The toast disappears, the copy is gone and Downloads has no new job. The thrown error has no observer.  
**Fix:** Catch submission errors in the Undo task and show a failure if no result was delivered.

**4. One failed removal disables Undo for the entire series — High confidence**  
`AppCore/LibraryItemActions.swift:58–66`, `AppCore/AppRemoteDownloadController.swift:218–234,289–292`  
Remove two downloaded issues together and immediately tap Undo. Let the first deletion succeed and the second fail.  
“Couldn’t remove the download” appears. The first issue stays missing because the shared `failed` flag suppresses Undo.  
**Fix:** Restore the successfully removed files and report the partial failure separately.

**5. A book being opened can lose its file — Medium confidence, timing dependent**  
`AppCore/AppReaderOpening.swift:78–90,128–144,249–265`, `AppCore/ReaderDocumentResolver.swift:33–36`  
Tap a downloaded Kavita PDF while its progress request is slow. Before the two-second wait ends, long-press its cover and choose Remove download.  
The pending open can still enter the reader and show “Server unavailable” even though Kavita answered. Immediate deletion makes this race worse.  
**Fix:** Invalidate a pending open of the same book when removal starts.

## P3

**6. A late reply can take away the next Undo button — Medium confidence**  
`AppCore/AppRemoteDownloadController.swift:231–244`, `AppCore/AppStatePublication.swift:90–96`, `YabaiUI/AppToast.swift:29–32`  
Remove a book and tap Undo while its server status is unknown. Remove another book while the connection check runs.  
The first book’s “Downloading” notice can replace the second book’s Undo button.  
**Fix:** Defer the older download notice while a newer Undo is visible.

**7. A long reading order adds work to every sync step — High confidence in the count, impact unmeasured**  
`AppCore/AppLibraryRouteProjection.swift:36`, `AppCore/AppUiState.swift:304`, `AppCore/AppReaderState.swift:29–31`  
Open a book from a 5,000-entry custom reading order, go back and sync. The retained order adds 500,000 ID comparisons on the main actor per 100 progress updates, potentially slowing scrolling.  
**Fix:** Check for shared array storage before comparing IDs individually. A 5,000-book catalog alone does not trigger this walk.

## Other checks

- Finished, failed and cancelled removals release their entries through `defer`. Cancellation propagates to existing waiters.
- A removal that never returns holds matching requests indefinitely. I found no concrete permanent stall in production code.
- Backgrounding alone does not cancel the owner scope.
- Refused single deletions preserve both marks. Successful changes reach Downloads and open book and list pages.
- An active issue normally hides Remove on its series. Duplicate Undo requests cannot enqueue two simultaneous copies.
- Switching Library sources preserves the original download source. There is no sign-out action.
- I found no separate removal path from a fully open reader.
- Sync boundaries, header, ring, loading, empty and error changes pass through alongside progress. “Getting your library” reads live state.
