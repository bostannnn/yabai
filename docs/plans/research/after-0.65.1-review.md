1. **BLOCKER** — `DiscardUnsentReadingUseCase.kt:31–39`, `JournalDao.kt:134–148`. Reconnect Grimmory to account B while account A has pending reading sessions. B’s catalogue can make A’s sessions eligible for deletion because the check identifies only the source type and book ID. Bind pending records and removal confirmation to the originating server and account. Disable discard when ownership cannot be established.

2. **BLOCKER** — `AppPendingRemoteSync.kt:104–108,146–148`, `RemoteCatalogRepositories.kt:190–212`, `JournalDao.kt:134–148`. A temporarily incomplete catalogue containing another book from the same source qualifies as proof of removal, even offline or during a refresh. Local hydration even completes after a failed catalogue read. Require confirmed removal from a successful, complete sync of the relevant library scope before offering or executing discard.

3. **BLOCKER** — `DiscardUnsentReadingUseCase.kt:34–47`, `RemoteCatalogSyncSupport.kt:97–104`. A refresh can restore the book after the Journal transaction checks its absence but before progress is deleted. The progress comparison checks only the saved revision. Serialize catalogue replacement and discard through the final progress deletion.

4. **BLOCKER** — `RemoteCatalogSyncSupport.kt:81–104,217–234`, `RoomReaderSessionStore.kt:293–310`, `KavitaCatalogSyncService.kt:263`. The existing catalogue removal path clears progress unconditionally, including dirty, failed and local-only positions. A normal refresh can therefore destroy the reading position before the new Keep or Discard choice appears. Preserve pending and local-only positions during catalogue cleanup.

5. **BLOCKER** — `GrimmoryJournalSyncSupport.kt:242–249`, `KavitaJournalSyncSupport.kt:173–180`. A full sync marks an absent book’s unsent Journal entry `CLEAN` without uploading it. Its rating or review disappears from the queue, and Settings can report successful synchronization. Leave these entries pending for the new resolution flow.

6. **BLOCKER** — `JournalDao.kt:156–157`, `JournalLocalEdits.kt:12–19`, `JournalSheet.kt:345–348`. Changing only the rating makes the entire previously synced review row dirty. Discard then deletes the unchanged review along with the unsent rating. Restore the last acknowledged fields, or withhold destructive discard for mixed rows until those fields can be distinguished.

7. **SHOULD-FIX** — `OrbitHighlightWrites.kt:137–153`, `OrbitHighlightSync.kt:94–102`. A create response carrying an ID already linked to another identical highlight passes the receipt checks. Both local UUIDs can then address the same server annotation, so deleting either affects the other. Require a positive ID and reject a receipt already assigned to another row of the same owner inside the write transaction.

8. **SHOULD-FIX** — `AppPendingRemoteSync.kt:113–117,161`, `SyncStatusSettingsPage.kt:124–128,162–165`. Pending progress for a missing Grimmory or Kavita book disappears from the summary when the source has no other catalogue entries or is still loading. With no other uploads, Settings displays “Everything is uploaded.” Keep unresolved progress in the waiting group and reserve the green check for a completed check.

9. **SHOULD-FIX** — `AppViewModel.kt:579–580`, `KeepUploadsOnDeviceUseCase.kt:23–38`. Keep operates on live book IDs and subsequently reads every pending revision for those books. An edit arriving after the displayed snapshot can silently stop uploading. Pass the displayed revisions through Keep and apply the same conditional updates and membership checks as Discard.

10. **SHOULD-FIX** — `ServerShelves.kt:186–201,369–373`. If shelf metadata reports one book and the subsequent membership request returns an empty list after its removal, the full refresh retains the stale count of one. Conversely, partial membership replaces a larger server count with the smaller resolved ID count. Distinguish unknown, partial and complete membership and persist the authoritative count during the same transaction.

11. **SHOULD-FIX** — `ListsBrowse.kt:293–305`, `ListsSearchResults.kt:94`, `WhatListsShowsSheet.kt:90`, `UserListBooks.kt:182`. A server shelf with two unresolved members shows “2 books” on its folder, “No books yet” in search and contributes to the empty-shelf setting. Use the same `folderCount` for server totals throughout these views.

12. **SHOULD-FIX** — `ListsBrowse.kt:102–108,192–215,235`. With finished lists hidden, the server count excludes finished lists while the kind tabs still include them. A kind containing only finished lists can advertise a positive count and open an empty page. Apply one visibility predicate before calculating both counts and constructing the displayed groups, including the pinned-list exception.

13. **SHOULD-FIX** — `AppProgressSummaries.kt:28–30,68,101–111`, `LibraryReadingCardModel.kt:58,76–79`. The Kavita example in `AppProgressSummariesTest.kt:96–101,115–119` pulls spine index 4 at 40% with a cached 73-page EPUB. The card now falls back to “Page 5 of 73” and roughly 7%. Use the supplied percentage for pulled EPUB spine positions and omit the page label until a reader page is known.

14. **SHOULD-FIX** — `LibraryPileRoute.kt:83–92`, `LibraryPileOrder.kt:7–27`, `LibraryRoute.kt:187–191`, `JournalReadingPace.kt:20`. A rating edit or progress update rebuilds the pile during composition, scans the complete Journal and sorts every card. Resolving each new card’s remaining time scans sessions again. Compute recency and per-book reading pace once off the main thread, keyed to relevant history changes.

15. **SHOULD-FIX** — `LibraryPileLayer.kt:146–151,163`, `LibraryGround.kt:112`, `LibraryStripColumn.kt:65,141`. Moving the front card allocates and maps colour lists sized to the entire pile despite loading seven covers. The tablet strip also sorts every index to put one book first. Pass a bounded colour window and calculate strip indices directly.

16. **SHOULD-FIX** — `LibraryFoldPage.kt:187–205`. Select a book beyond the first twelve, then let a Journal refresh move it to index zero. A subsequent refresh moving another book ahead loses the selected cover because selection is inferred from `index > 0`. Keep the explicitly selected book ID independently of its current index.

17. **SHOULD-FIX** — `LibraryPileOrder.kt:9–12`, `LibraryPileEntries.kt:25–28`. A series with an old session for issue one and newer saved progress but no session for issue two is ordered by the old session. Apply the saved-progress fallback per issue before taking the series maximum.

18. **SHOULD-FIX** — `LibraryPileModel.kt:52,87–96`, `LibraryFoldBar.kt:163–166`, `LibraryView.kt:69`. An unopened reading-order successor and one genuinely active book produce a “2 in progress” chip. Pressing it applies the ordinary in-progress filter, which excludes the unopened successor. Make the chip open the same deduplicated membership it counts.

19. **SHOULD-FIX** — `app/src/androidTest/java/com/example/unifiedreader/LoopInstalledCatalogWalkthrough.kt:93–100,128–130`, `LibraryStripColumn.kt:69–70`, `ParallelLibraryBody.kt:124–130`. **`LoopInstalledCatalogWalkthrough.longTitle()`** can fail on a landscape tablet with a populated pile. After hiding the pane, the first scroll-to-index node is the new lazy cover strip, which cannot scroll to a grid card. Restrict the test matcher to the library grid.

20. **LATER** — `ListFolders.kt:92–95`, `ServerFolderCountTest.kt:57–65`, `docs/design/system/project/components/AppListFolder/README.md:9`. Even after explicitly removing the last member, the folder suppresses “Empty,” contrary to the design-system page. Represent an unknown count separately from a confirmed zero and restore the documented empty state.

21. **LATER** — `git log`, commit `392e71c07`, message line 3, and the other six non-merge commits. All seven contain a public bot email address in their co-author trailers. Omit those trailers from the release commit if the no-email requirement is literal.