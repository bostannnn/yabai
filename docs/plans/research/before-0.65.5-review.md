**I would hold 0.65.5.** I found three release blockers involving server status, saved positions and journal history.

Reviewed `fce03803..bd8ec0a4`, excluding `docs/design/sketches`, along with the project rules and implementation reports. This was a static, read-only review. I did not run Gradle, access the network or change files.

## BLOCKER

1. **Grimmory can undo a newer pause or drop from another device.**  
   `GrimmoryProgressSyncSupport.kt:38–47,64–70` · `RemoteProgressSyncPolicy.kt:52–66`

   The upload checks whether the server’s *position* is newer. A subsequent PAUSED or ABANDONED status alone is enough to trigger a `READING` request, even when the book was active at the time of the local save.

   **Reproduce** — Turn a page offline, pause the book on the server, reconnect and flush pending progress.

   **Smallest fix** — Resume only when the save happened while the book was set aside and the server still has that same status. Preserve the server decision when ordering cannot be established.

2. **Grimmory catalogue enrichment can erase a saved position.**  
   `GrimmoryCatalogMetadataEnrichment.kt:33–38` · `GrimmoryDtos.kt:356–360` · `RemoteProgressSyncPolicy.kt:34–42`

   Enrichment copies the detail response’s status but retains the original catalogue entry’s `isExplicitUnreadReset` and progress. A book can consequently become both On hold and explicitly reset. Sync then clears its clean local position.

   **Reproduce** — Start with a synced book at 40%, return a rated catalogue entry without genres, status or progress, then return genres and PAUSED from its detail request.

   **Smallest fix** — Recompute the reset flag after merging the responses. Never interpret missing progress on a set-aside book as an unread reset. Use detail progress when the catalogue omitted it.

3. **BookOrbit can lose a journal start when a book is put on hold or dropped.**  
   `BookOrbitJournalPull.kt:94–110,130–137` · `BookOrbitJournalMerge.kt:37–56` · `BookOrbitJournalStore.kt:157–160`

   The pull preserves a locally acknowledged start without a server start date only for `reading` and `rereading`. A hold or drop removes that protection. A complete journal refresh then deletes the clean start event.

   **Reproduce** — Start a BookOrbit book whose server response omits the start date, let the start receive its `status` receipt, put it on hold and refresh.

   **Smallest fix** — Extend the existing `retainStart` condition to set-aside statuses when no replacement start was returned.

## SHOULD FIX

4. **Not started and Finished can report success while the book remains On hold.**  
   `AppLibraryReadStatusController.kt:31–39,59–74` · `ApplyReadStatusChangeUseCase.kt:31–56` · `AppProgressSummaries.kt:23–24,48–55`

   These choices immediately overwrite local progress and update the journal through the old path. The set-aside prefix remains until upload succeeds. Offline, the user can lose their local place, receive a success message and still see On hold.

   **Reproduce** — Disconnect with a held book at 40%, then choose Not started.

   **Smallest fix** — For transitions out of a server-managed hold or drop, require server acceptance before committing the reset or finish and reporting success. Preserve the existing Kavita and local paths.

5. **The picker prevents resetting small amounts of real progress.**  
   `LibraryStatusScope.kt:27,38–44` · `LibrarySupport.kt:58–60` · `ReadingStatusPicker.kt:72–76`

   A saved position below 1% or on the first page is classified as Not started. The picker therefore disables the reset. The old book-page action accepted a positive fraction. Multi-select silently skips these books too.

   **Reproduce** — Save an EPUB at 0.5%, open its status picker and try to clear the position.

   **Smallest fix** — Determine reset eligibility from the saved place, independently of the displayed status. Use the same predicate for counts and targets.

6. **In progress can immediately revert to Not started or Finished.**  
   `LibraryStatusScope.kt:38–44` · `SetReadingStatusUseCase.kt:13–16,49–52` · `LibraryProgress.kt:16–22`

   Explicit selection permits setting aside an unopened or completed book. Resume then sends `READING` and removes the prefix, exposing the unchanged underlying progress. The selected status does not stick locally.

   **Reproduce** — Put an unopened book on hold, then select In progress.

   **Smallest fix** — Enable Resume only for set-aside books with an actual started, unfinished position. Reuse the series eligibility check.

7. **A BookOrbit series change can partially succeed without telling the user.**  
   `BookOrbitReadingStatusWriter.kt:18–20` · `SetReadingStatusUseCase.kt:47–53` · `AppReadingStatus.kt:30–45`

   BookOrbit sends individual PATCH requests. If the second fails, the first book has already changed remotely, but every local book remains unchanged and the message reports failure. The first change unexpectedly appears on the next sync. `BookOrbitReadingStatusTest.kt:53–67` explicitly exercises this case.

   **Reproduce** — Drop two started issues and fail the second PATCH.

   **Smallest fix** — Reuse `applyBooks` for BookOrbit, publishing each acknowledged change and reporting the successful count. Keep Grimmory’s batch request.

8. **A catalogue refresh can overwrite a successful status change.**  
   `GrimmoryCatalogSyncService.kt:162–166,183–196` · `RemoteCatalogSyncSupport.kt:74–86` · `RemoteCatalogRefreshPlan.kt:19–20,33–35`

   The catalogue is fetched before metadata enrichment, but the stored rows are read afterwards. A successful manual change during that interval makes the older catalogue look like a legitimate update. Its old prefix is persisted again.

   **Reproduce** — Start a slow Grimmory refresh, put a book on hold after the list arrives, then let enrichment and catalogue saving finish.

   **Smallest fix** — Serialize manual status writes with catalogue publication, or preserve status changes made since the fetch began.

9. **BookOrbit respects a newer server hold but can leave the local pile wrong.**  
   `BookOrbitProgressUploads.kt:184–195,259–268` · `BookOrbitProgressSyncService.kt:65–75`

   The timestamp guard correctly avoids sending `reading` over a newer hold. It returns without storing the observed hold or drop. A pending-progress flush alone can therefore leave the book in the active pile.

   **Reproduce** — Save progress offline on an active book, drop it on the server, then flush pending progress without a catalogue refresh.

   **Smallest fix** — Persist the newer observed set-aside status before returning.

10. **BookOrbit’s Want to read list can retain a book after its status changes.**  
    `BookOrbitReadingStatusWriter.kt:13–20` · `BookOrbitWantToRead.kt:114–135`

    Want to read and On hold occupy the same BookOrbit status field. The manual writer replaces that field without updating the local list, although the progress uploader already reconciles it.

    **Reproduce** — Put a BookOrbit book from Want to read on hold, then reopen the list before refreshing.

    **Smallest fix** — Call the existing Want to read reconciliation after a confirmed manual status change.

## LATER

11. **Search can show Not started for an active or held series.**  
    `LibrarySearchPanelHost.kt:86` · `LibrarySearchPanel.kt:94–98` · `StatusByline.kt:16–25` · `LibraryDerivedStateComputer.kt:343–356,372–387`

    Search derives status from the progress summary. Synthetic series roots receive such a summary only when every issue is complete. The separate aggregate status used by the library is lost.

    **Reproduce** — Put the first of two issues on hold, leave the second unopened and search for the series title.

    **Smallest fix** — Pass the existing aggregate reading-status map into search and use it for series rows.

12. **Two architecture hotspots grew slightly.**  
    `GrimmoryApi.kt:105–106,418–419` · `UnifiedReaderDatabase.kt:16,82`

    The files grew by six and two lines respectively. There is no direct user-visible regression.

    **Reproduce** — Compare their line counts against `fce03803`.

    **Smallest fix** — Keep the implementation outside these files as it already is. Recover the few added lines during the next related cleanup.

## Suspicions that did not hold

- **`remoteFileType` prefix leakage.** I found no remaining Android Kotlin or SQL consumer that would mistake the prefix for a format. The Room projections strip it, series regrouping preserves it, and format filtering uses the separate format field. I found no resulting download, reader-selection or cover regression.
- **Kavita and local books.** They retain their two choices and existing marking paths, subject to the early-position reset regression above.
- **Pile, filters and smart lists.** The normal status calculation excludes held and dropped books correctly. Status filters leave the DB-paged path and use the shared filtering logic. I found no independent count or smart-list defect.
- **Automatic resume loops.** Successful position uploads become clean. A failed resume waits for another save. I found no continuous retry loop.
- **Ratings, crashes and Compose rules.** I found no direct rating mutation, newly swallowed cancellation, unguarded empty-series write, main-thread Room operation, new forbidden Material control, literal-dp violation or title-under-status-bar regression.

The Grimmory status request is covered by a mocked contract. Its acceptance by a real server remains unverified under the offline review constraint.

**Release decision — Do not release 0.65.5 until the three blockers are fixed.**