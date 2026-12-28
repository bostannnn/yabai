# iPhone review after build 34

Started on 27 December 2026, on the owner's word: a review of the iPhone app (`ios/`) for performance, races, errors, visual
inconsistencies and refactor candidates. Phase 1 (this list) changes no code. Phase 2 fixes only what the owner chooses.

## Where this stands

**28 December 2026: two rounds of fixes and the fix round of the whole-range review are on local `main` and, as build 36, on the phone.** Round 1 (28 December): the four groups
the owner chose. Round 2 (the night after): the high and medium bugs of sections 2 and 3, and four performance rows. What
is fixed, what was taken out again and what is left is in "Phase 2 log" at the end. The tables below are the list as it
was written on 27 December.

- Read from local `main` at `4903bc01`.
- Seven Codex readers (gpt-6.3-astra, read only), one per area: the Library screens; covers and the app's derived state; sync,
  sources and network; downloads, progress and the database; the readers; Lists, Journal and Settings; the kit and the app
  shell. Three Opus readers: races and lifecycle, the hottest performance paths, and the visual pass on the simulator.
- Their reports are in `/tmp/yabai-ios-review/reports/` and the 91 pictures in `/tmp/yabai-ios-review/visual/` on the Mac
  (local, gone after a restart). This file holds what counts.
- Nothing was measured. Every cost below is read from the code. A performance fix still needs its proof (a count or a
  measurement in the package's tests, or the complexity shown in the code) before it is merged; speed is judged on the
  owner's iPhone.
- `docs/plans/ANDROID_REVIEW_PLAN.md` was not committed anywhere on this day. The readers got a copy of the uncommitted file
  from the Android review's worktree; the Android ids below (R1, E3, ...) are that file's.

**How to read the tables.** "Seen by": C = a Codex reader, O = an Opus reader; two or more independent readers put a finding
higher. **✔ = the orchestrator read the code (for a picture: looked at it) and it holds.** Without ✔ the finding is a
reader's word with file and line, and is checked before anyone fixes it. Size: S under 50 lines, M one type or screen,
L several targets. "Android": **both** = also in the Kotlin (with Android's id where its review has one), **iPhone** =
iPhone only, **?** = not checked on Android. Paths are under `ios/YabaiKit/Sources/`.

**Not reported again:** what `ios/reviews/` records as found, fixed or accepted, and what `IOS_PORT_PLAN.md` leaves on
purpose (each cover's own file check at a fresh start, `computeQuick` on the main actor, search without a pause, downloads
that stop when iOS suspends the app, the Journal's moving light).

## Android's findings in the Swift

| Android | Verdict on the iPhone |
|---|---|
| R1 a returned book saves no progress | **There ✔.** See R1. |
| R2 positions cleared before the catalog is committed | **There ✔.** See R2. |
| R3 a review edited during its upload is marked sent | **There ✔.** See R3. |
| R5 change of server or account | **There, and wider.** See R4 and R5. |
| E3 one page of 10,000 taken as the whole catalog | **There ✔** (client side; the server's paging is not checked). See E1. |
| E10 covers | The replaced Kavita cover: the same as Android, known. The rest is there too: see E5 and E10. |
| Fault 1, cover clean-up after a sync | **Not there.** One pass (`AppCore/RemoteCoverController.swift:302-330`). What is left: P13. |
| Fault 2, a file check per remote book | **Not there.** The folder is read once (`FeatureDownloads/RemoteDocumentDownloadRepository.swift:79-86`). |
| Fault 3, Settings counts all tags at every opening | **Not there.** The result is kept (`YabaiApp/SettingsRoute.swift:131-136`). |
| Fault 4, Search from Lists | **Not there** since build 34. |
| Fault 5, the Journal's cards | The panels stack since build 34; months that slide sideways are not built. |
| Fault 6, a replaced Kavita cover | **There,** the same as Android. Known, needs one answer for both. |
| Also checked | R4 (download left at "Waiting") and R6 (two writers of one file) are **not there**. R8, R9, R12, R13, R14, R15, R16, R17 are there: see the races. |

## 1 · Performance

Ranked by what the owner would feel. P1 to P4 are the candidates for "still loads at start".

| # | What | Where | Why it matters | Seen by | Sure | Size | Android |
|---|---|---|---|---|---|---|---|
| P1 | **Covers of one server download one at a time.** The download and the thumbnail run inside the lock for the whole cover folder, so the "four at a time" limit has no effect, and a cover already on disk can wait behind the network. Covers scrolled past keep their place in the queue ahead of the ones on screen. | `FeatureLibraryCovers/RemoteCoverCacheResolver.swift:80-100,134-148`, `PersistentRemoteCoverStore.swift:95-99,227-235`, `AppCore/RemoteCoverController.swift:154-174,206-230` | A cold grid fills cover by cover; after a long fling the visible ones come last. | C, O ✔ | High | M: a lock per file | both (P1) |
| P2 | **The whole catalog is read and mapped twice at a cold start,** and "loading" ends only after the second read. | `DataRepository/RemoteCatalogRepositories.swift:79-84,91-113` | Every cold start. Counts, the pile and badges settle later than they could. | C, O ✔ | High | S | both (P15) |
| P3 | **The first frame waits until the comic archive cache is deleted.** Nothing is drawn before it; the catalog, lists and tags start only after it. | `YabaiApp/YabaiAppGraph.swift:84-92`, `YabaiRoot.swift:99-116`, `FeatureReaderComics/ComicArchiveCodecs.swift:120-131` | A blank start after reading solid RAR comics (hundreds of files to delete). Nothing when no such comic was read. | C, O ✔ | High for the order, medium for the feel | S-M | iPhone |
| P4 | **A start produces up to about eight full catalog snapshots, none dropped,** and each restarts the full compute. A snapshot renews the catalog's identity also when no book changed, and a theme change is a snapshot too. Each costs set merges and equality passes over all books on the main actor, three state updates, and for Grimmory and Local the compute itself. | `AppCore/ObserveAppCatalogSnapshotsUseCase.swift:48-98,111-155`, `AppCatalogStateCoordinator.swift:94-114`, `AppCatalogSnapshotMerge.swift:47-88`, `AppLibraryPendingRecompute.swift:40-52` | The full state arrives late at a start; a hitch at the end of a sync, a download or an import. | C, O | High for the path, medium for the number | S to drop stale ones, M for the rest | both in part (P3) |
| P5 | **A tap on Sort or a filter can wait for a background compute that is still running.** Both take the same lock, and the full compute holds it for its whole run, with no check for being cancelled. | `FeatureLibrary/LibraryDerivedStateComputer.swift:125-157`, `AppCore/AppLibraryStateRecomputeCoordinator.swift:108-123` | The screen freezes for the rest of a whole-library compute: right after a start or a sync, or on two quick taps. | C, O ✔ | High for the path, medium for how long | M | iPhone |
| P6 | **A new sort or filter rebuilds the whole projection on the main actor,** though statuses, page counts, ratings and series progress do not depend on the sort. | `FeatureLibrary/LibraryDerivedStateComputer.swift:161-179,246-289` | What is left of `computeQuick` that no cache cuts. | O | High | M | ? |
| P7 | **Grimmory parses the whole catalog twice,** once into a tree and once into its types; the tree parser makes a new decoder for every string and number. History pages are parsed three times. | `DataGrimmory/GrimmoryDtos.swift:1799-1866`, `GrimmoryApi.swift:433-437,497-506` | Every Grimmory sync, over every field of every book. | C ✔ | High | M | iPhone |
| P8 | **Search builds its index anew at every opening,** sorts the whole source for the empty field and throws that away, and a letter typed before still runs its whole scan. Suggestions start over when only the cover size or fading changes. | `YabaiApp/LibrarySearchPanelHost.swift:13,94-126`, `CoreModel/LibrarySearchIndex.swift:21-42`, `FeatureLibrary/LibraryScreenState.swift:400-409,687-703` | The first results after opening Search; fast typing. | C, O | High | S-M | iPhone |
| P9 | **Selecting is quadratic.** Every card looks itself up in the list of picked ids; every tap rebuilds the selectable lists; Select all on 5,000 books is 12.5 million comparisons. | `FeatureLibrary/LibraryGridCoverCard.swift:97`, `LibraryScreenState.swift:329-340,521-535` | Select all and scrolling while selecting in a large library. | C ✔ | High | S: keep a set | iPhone |
| P10 | **The paged grid does work that grows with what is loaded.** Each slot searches the loaded pages from the first one ✔; Last read and Date added copy the whole growing window at every page; badges are resolved again for everything loaded at every page. | `FeatureLibrary/LibraryScreen.swift:223-233,434-440`, `LibraryGridPagingWindow.swift:82-110,295-322`, `LibraryWindowBadges.swift:64-73` | Stutters that grow the further you scroll. | C, O ✔ (the search) | High | S, M, M | iPhone |
| P11 | **Downloads looks every row's book up by scanning the catalog** on the main actor, for the whole history at every change. | `YabaiApp/DownloadsHost.swift:34`, `FeatureDownloads/DownloadsSheet.swift:30-64`, `DownloadEntryDisplay.swift:7-20` | 100 rows over 20,000 books are 2 million comparisons per update while Downloads is open. | C, C ✔ | High | S: an index by id | iPhone |
| P12 | **The letter rail goes over all books twice whenever its page is redrawn,** and scans again for each letter touched. Only without database paging: Grimmory, Local, and Kavita filtered or reversed. | `FeatureLibrary/LibraryScreenState.swift:341-350,658-667`, `LibraryFoldList.swift:173-176` | Scrolling or opening such a library. | C, O | High | S | iPhone |
| P13 | **After every sync all visible covers are checked again,** also when nothing changed. | `AppCore/RemoteCoverController.swift:286-291,353-356`, `RemoteSourceConnectionController.swift:201-205` | What is left of build 34's fix: the files stay, the look-up repeats. | O ✔ | High that it runs, low for the feel | S | both (worse there) |
| P14 | **Covers are decoded larger than drawn:** about twice the pixels at the default size and at Small, four times at Tiny, 38 times for the small jackets in Filters. A very tall cover is decoded whole for a thumbnail. Once the decoded cache is full, every insert sorts all its entries under the lock the main actor's look-up takes. | `FeatureLibrary/LibraryCoverImageRequests.swift:26-52`, `LibraryFilterCovers.swift:99-123`, `FeatureLibraryCovers/LibraryCoverThumbnailGenerator.swift:26-43`, `DecodedCoverCache.swift:43-63,107-115` | About 110 default covers fit in the memory budget where twice as many could. | C, C, O | High for the sizes | S each | both (P21); the sort is iPhone |
| P15 | **A book's page rebuilds its pool of related books several times per update** and parses the description twice to draw its footer. | `YabaiApp/LibraryBookPageHost.swift:45-58,80-82`, `FeatureLibrary/LibraryBookPage.swift:161-197`, `LibraryBookPageModel.swift:134-139` | Opening a book's page in a large library. | C | High | M, S | iPhone |
| P16 | **Filters and sorts.** A filter on one thing still expands every book's tags for place and time ✔; natural sorting compiles its pattern inside every comparison; sorting by author or series rebuilds a book's whole metadata per comparison; while Filters is open, an unrelated change (the connection) starts the counts again. | `CoreModel/LibraryFilters.swift:245-259,282-302`, `FeatureLibrary/LibraryBrowseItems.swift:30-58`, `LibraryFilterSheetHost.swift:26-41` | Every filtered or sorted view that is not paged. | C, C ✔ (the first) | High | S each, M | iPhone, the sort by author both |
| P17 | **The first import of progress copies the whole map once per book** and starts two writes per book (20,000 positions: about 200 million entry copies, 40,000 writes). Retiring a backlog of writes is quadratic too ✔. | `DataRepository/RemoteCatalogSyncSupport.swift:202-219`, `AppCore/RoomReaderSessionStore.swift:143-158,199-209,247-256` | A slow first sync and bulk "mark read". | C, C ✔ (the second) | High | L, S | both (P14); the second iPhone |
| P18 | **Downloads.** Opening a book that is not on the phone waits for an unrelated download of the same server ✔; a batch of N files encodes N² ids, and the whole queue is decoded on the main actor at every change; "Select all, Download" does two reads per series and scans all issues once per series; clearing history is one transaction per row. | `FeatureDownloads/RemoteDocumentDownloadRepository.swift:59-76`, `RemoteDownloadWorkerRunner.swift:61-89`, `DownloadQueueStore.swift:87-101`, `AppCore/AppRemoteDownloadController.swift:58-63,243-252` | A book that "hangs" on opening during a download; slow browsing during a large batch. | C ✔ (the first) | High | S, L, L, M | both (R6, P11, P12) |
| P19 | **The database.** One changed book rewrites its whole library's grid tables on the connection that also saves pages; the paged sorts have no index; the journal merge compares every local session with every incoming one inside the write. | `CoreDatabase/RemoteCatalogTransactions.swift:35-55,105-134`, `UnifiedReaderDatabase.swift:35-42`, `JournalCacheMerge.swift:20-31` | A small sync ends like a full one; page saves wait meanwhile. Low at 3,000 series. | C, C, O | High for the schema, low to medium for the feel | M, with the same change on Android | both (P13, P23d) |
| P20 | **Sync, on the network.** Kavita's quick refresh asks for the metadata of every series before it knows what changed, then rewrites every fingerprint; a full sync asks for details one series at a time and replaces an unchanged catalog; the journal's history is one more serial chain; Grimmory exports the review notebook once per waiting rating and repeats up to 256 enrichment requests every refresh. | `AppKavita/KavitaCatalogSyncService.swift:156-225,339-354`, `KavitaSeriesMetadataFetch.swift:17-33`, `DataKavita/KavitaJournalSyncSupport.swift:49-64`, `DataGrimmory/GrimmoryJournalSyncSupport.swift:167-194`, `AppGrimmory/GrimmoryCatalogMetadataEnrichment.swift:11-29` | Long syncs, network and battery. | C | High | M to L | both (P7, P23) |
| P21 | **Readers.** (a) Opening an EPUB prepares every position and the whole contents on the main actor ✔. (b) Every animation frame makes a new display link and throws it away ✔. (c) Deciding whether two comic pages are one picture copies both decoded pages (48 MB for two 2,000 x 3,000 pages) to look at 24 pixels. (d) The comic's spread list is rebuilt for all pages at every layout pass, in Scroll too. (e) An EPUB curl takes two full-screen snapshots and uploads four textures on the main actor. (f) Every preview written lists and sorts the whole preview folder. (g) A PDF is opened again for every page and thumbnail. (h) The comic caches search and shift arrays under a lock. (i) Leaving a comic saves everything twice. (j) Back waits for the archive cache to be deleted. (k) A memory warning leaves PDF thumbnails and curl composites in memory. | `FeatureReaderEPUB/ReadiumEpubAdapter.swift:15-31`, `FeatureReaderCore/ReaderDisplayLinkFrameClock.swift:10-39`, `FeatureReaderComics/ComicStitchedSpreadDetection.swift:10-46`, `ComicsReaderSpreadLayout.swift:123-156`, `FeatureReaderEPUB/EpubPageCurlHost.swift:111-128`, `FeatureReaderComics/PersistentComicPagePreviewStore.swift:26-72`, `FeatureReaderPDF/PdfReaderEntry.swift:71-108`, `FeatureReaderComics/ComicSizedLRU.swift:14-41` | A long EPUB opens late; page turns and the page picker in long books. | C ✔ (a, b) | High | S to M each | (a), (b), (h) iPhone; the rest both (P22) |
| P22 | **Lists.** (a) Moving a book to the end of a Kavita list is one server move per book in between, each fetching and rewriting the whole list. (b) The editor builds every row and rebuilds them, and re-encodes the draft, at every letter of the name. (c) An open list sorts its books again at every update although a cache holds them. (d) The smart-list preview filters and sorts the whole library on the main actor. (e) The rule picker lays out every value at once (3,000 series). (f) Add to list scans each list per book. (g) A cold opening of Lists can compute everything on the main actor. (h) List search sorts all matches per letter and uses whole lists as row identity. | `FeatureLists/ServerShelves.swift:288-301`, `UserListEditor+Views.swift:21-78`, `YabaiApp/ListsRoute.swift:103-104,140-171`, `FeatureLists/SmartListEditorState.swift:270-281`, `SmartListRuleSheets+Views.swift:56-79`, `AddToListSheet.swift:8-64`, `AppCore/AppListsCatalogData.swift:58-116`, `FeatureLists/ListsBrowse.swift:115-127` | Long lists and large libraries. | C | High | M each, (a) L | (c), (e) iPhone; the rest both (P17) |
| P23 | **Journal and Settings.** Changing the Journal's period computes the whole period on the main actor; the pile of cards searches from the first card several times per card per scroll step (few cards, small). Settings counts the whole catalog again at every progress step of a cover preload to show three covers, and formats the whole waiting-upload queue to show one line. | `FeatureJournal/JournalStatsContent.swift:69-112`, `YabaiUI/AppCardPile.swift:32-55,146-159`, `FeatureSettings/CoverCachePage.swift:37-51`, `YabaiApp/SettingsRoute.swift:102-121` | Journal opens late with a long history; Settings is slow during a preload. | C, C | High | M, S, M, M | both (P16, P19); the pile and the cover sample iPhone |
| P24 | **Smaller, each on a path that runs often.** (a) The app's route compares the whole state twice more per update. (b) The shelf badge list is rebuilt at every redraw of the frame, on every tab. (c) Scrolling inside a sheet that stands still restarts six animations of the page behind it when the finger lifts. (d) Font descriptors are made anew for every piece of text; the book heading lays out all its lines to learn if there are more than ten; the letter strip builds its set once per letter. (e) "Preload all covers" makes one task per target at once (up to 100,000), and its queue shifts an array for each one ✔; it builds its list and reports every step on the main actor. (f) Local covers list the whole cover folder for each book without one, for PDFs at every start. (g) The start-up order maps every id to keep 240. (h) The cover and Journal warm-ups run beside the first frame. (i) Two observers read, map and sort the journal's three tables for every saved page; a page turn copies the progress map on the main actor. (j) A snapshot that an import overtook is repaired in quadratic time. | `YabaiApp/UnifiedReaderRoute.swift:121-129`, `UnifiedReaderScaffold.swift:238-246`, `YabaiUI/SheetPanGesture.swift:38-46,107-115`, `UnifiedReaderThemeTokens.swift:65-119`, `AppCore/RemoteCoverPreloader.swift:94-130,171-189`, `FeatureReaderComics/ComicAsyncSemaphore.swift:36-40`, `DataLocal/LocalCoverCache.swift:33-115`, `AppCore/AppColdStartLibraryViewCoordinator.swift:42-126`, `YabaiApp/AppCoverWarmup.swift:59-158`, `AppCore/AppPendingProgressFlushCoordinator.swift:65-68`, `AppCatalogSnapshotMerge.swift:33-43` | Each is small; together they are the background of every update. | C, O ✔ (e, the queue) | High | S to M each | (a) to (d), (j) iPhone; (e) to (i) both |

## 2 · Races and lifecycle faults

Ranked by what the user can lose.

| # | What | Where | Why it matters | Seen by | Sure | Size | Android |
|---|---|---|---|---|---|---|---|
| R1 | **A book that leaves the catalog and comes back saves no progress until the app restarts.** Removal marks its id as gone; only a local import clears the mark. | `AppCore/RoomReaderSessionStore.swift:130-138,227-236`, `YabaiApp/AppModule.swift:114`, `DataRepository/RemoteCatalogSyncSupport.swift:222-238` | Every page read in that book is dropped, silently; a position pulled from the server is refused too. | C×4, O ✔ | High | S | both (R1) |
| R2 | **A full sync clears the positions of removed books before the new catalog is committed.** If the commit fails or the sync is cancelled, the books stay and their positions, also unsent ones, are gone, and R1 then applies to books that never left. | `DataRepository/RemoteCatalogSyncSupport.swift:86-92,229-238` | Lost reading positions after a failed sync. | C×3, O ✔ | High | S: clear after the commit | both (R2) |
| R3 | **A rating or review edited while its upload runs is marked sent,** then replaced by the server's older text at the next pull. The settle is by book id only. | `CoreDatabase/JournalDao.swift:472-481`, `DataGrimmory/GrimmoryJournalSyncSupport.swift:168-223`, `DataKavita/KavitaJournalSyncSupport.swift:116-162` | The newer review or rating is lost, on the phone too. | C×3, O ✔ | High | S-M | both (R3) |
| R4 | **A request of the old account can overwrite the new sign-in.** Grimmory's server check and progress push save the whole session they started with; any request that finishes after the sign-in writes the old address onto the new account, so the new token goes to the old server. | `AppGrimmory/GrimmoryRemoteSourceHealthCheck.swift:20-30`, `GrimmoryProgressSyncService.swift:54-65`, `DataRepository/RemoteServerAddressFailover.swift:49-56`, `RemoteAccessSessionSupport.swift:47-67` | The new sign-in is gone, or points at the wrong server. | C, O | High for the code, medium for how often | M: save only if it is still this account | both (R5a) |
| R5 | **A book's id holds no server.** After a change of server or account, unsent progress and ratings of the old one go to the books with the same numbers on the new one; downloaded files, descriptions and cached server lists are taken over the same way. | `CoreModel/DomainModels.swift:152-160`, `AppKavita/KavitaProgressSyncService.swift:49-63`, `FeatureLibrary/BookDescriptionRepository.swift:50-79`, `FeatureLists/ServerShelves.swift:239-260` | A wrong book's position on the new server; a wrong description; a list command sent to another account's list. | C×4, O | High for the code; it needs a real change of server | L. **The owner decides** what happens to unsent progress when the server changes | both (R5b) |
| R6 | **Going to the home screen during an upload can leave a reachable server at "Offline"** and the last position unsent. The app asks iOS for no time to finish; the request fails when the app comes back, and nothing checks the server again. | `YabaiApp/UnifiedReaderRoute.swift:133-135`, `AppCore/AppOwnerReader.swift:48-53`, `AppPendingProgressFlushCoordinator.swift:167` (no `beginBackgroundTask` anywhere ✔) | The other device does not see the position; covers, downloads and books not on the phone wait until a retry or a new network. | O | Medium: iOS's timing is not tried | S-M | iPhone |
| R7 | **A server can stay at "Checking" or "Offline" though it is there.** Leaving the "can't open" page during its check cancels the check after it set "Checking" ✔; an older check can land after a newer one; a new network during a running check is ignored. | `AppCore/RemoteSourceConnectivityStartupCoordinator.swift:101-141`, `YabaiApp/PhonePages.swift:113-118`, `AppCore/AppOwnerSync.swift:50-56` | Uploads, covers and downloads stop until a sync or another retry. | C, O ✔ (the first) | High | S-M | both (R14); the page is iPhone |
| R8 | **A comic's own reading direction or mode can be erased at start.** The stores publish empty preferences first, and the clean-up can run against them before the saved ones have loaded. | `FeatureReaderPreferences/ComicReadingDirectionPreferencesStore.swift:14-30`, `AppCore/AppComicPreferenceObservation.swift:35-47`, `AppComicReadingDirectionController.swift:43-55` and the mode twins | A manga set to left-to-right flips back. | C ✔ (the empty start) | High | M | both (R9) |
| R9 | **Kavita's quick sync can delete the progress of a chapter that only moved** to another group, and R1 then keeps the incoming position out. | `AppKavita/KavitaCatalogFetch.swift:53-79,109-111`, `KavitaCatalogSyncService.swift:220-232` | A lost position after a series was reorganised on the server. | C | Medium | S | both |
| R10 | **"On this device" marks can be wrong after a sync.** A finished download can replace a newer catalog's check with the older list; a check whose result arrives after a change is dropped and its "refreshing" flag stays. | `AppCore/AppCatalogStateCoordinator.swift:95-130`, `AppCatalogAvailabilityRefresh.swift:30-66`, `AppOwnerSync.swift:15-17` | Wrong marks until the next refresh. | C, O | High for the order | M | both (R12) |
| R11 | **"Download again" can delete the copy and never replace it.** While the book's batch is still running, the file is deleted first, the new request answers "already queued", and the batch has already passed this book. | `AppCore/AppRemoteDownloadController.swift:72-104`, `FeatureDownloads/RemoteDownloadQueueController.swift:67-75,142-145` | A damaged download that cannot be repaired during its batch. | C | High | M | iPhone |
| R12 | **A book reset to unread can come back as read.** A pull that began before the reset finishes after the reset was uploaded and finds nothing to compare with. | `AppCore/ReaderSessionProgressStoreAdapter.swift:14-23,46-54`, `RoomReaderSessionStore.swift:147-168` | "Mark unread" quietly undone during a sync. | C | High | M | iPhone (the Kotlin tracks clears) |
| R13 | **"Remove download" deletes the file only when its Undo message goes away.** Ask for the book again meanwhile and the app says it is on the phone, then deletes it; close the app and it is never deleted. | `AppCore/AppRemoteDownloadController.swift:175-203` | A book believed to be on the phone is gone when offline. | C | High | M. **The owner decides** how it should behave | both (R7) |
| R14 | **Journal writes can land in the wrong order.** Each rating tap, leaving the note field and closing the sheet start their own save, read first and write later; a save can bring back a deleted entry; a page event that arrives late can turn a finish back into "started". | `AppCore/AppOwnerLibrary.swift:53-64`, `FeatureJournal/JournalStore.swift:155-167,187-205,411-425`, `AppCore/JournalRecordingAdapters.swift:92-110` | The last rating or the last words of a note are replaced by earlier ones. | C×3, O | High for the race, medium for how often | S: one queue, read and write in one transaction | both (R17); more likely on the iPhone |
| R15 | **Renewed tokens can be lost.** Each kind of request renews under its own lock; a change of address reads the session, a renewal saves, and the change writes the old tokens back; Grimmory keeps renewed tokens in memory until the whole sync ends; a cancel after the Keychain write leaves memory with the old pair. | `DataRepository/RemoteAccessSessionSupport.swift:16,47-67`, `AppCore/RemoteServerAddressPreference.swift:17-19`, `DataRepository/TokenRefresh.swift:40-44`, `KeychainSourceSessionStore.swift:103-131` | A new sign-in, if the server gives each refresh token once. | C, O | High for the code, low for the effect | M, shares R4's fix | both (R15) |
| R16 | **A sync and the background upload can send the same reading session or first review twice.** | `DataGrimmory/GrimmoryJournalSyncSupport.swift:190-242`, `AppGrimmory/GrimmoryCatalogSyncUploads.swift:69-77` | Doubled reading time or two notes, if the server keeps both. | C, O | Medium | S: one lock per server | both (R13) |
| R17 | **Dragging an EPUB page's corner saves the next page before the turn is done.** The real navigator moves to take its picture. | `FeatureReaderEPUB/EpubPageCurlHost.swift:98-135`, `EpubReaderScreenState.swift:210-237` | Leaving or a kill during the drag keeps the wrong page; on the last page the book counts as finished. | C | High | M | both |
| R18 | **Back during "Read next" can still open a reader,** over a newer book too. | `YabaiApp/ReaderFinishedHost.swift:99-109`, `AppCore/AppReaderCoordinator.swift:89-104,160-169` | A reader appears after leaving. | C | High for the path, low for how often | S | both (R16) |
| R19 | **Lists.** A refresh that began earlier overwrites an edit the server accepted; replacing one issue by another of the same series in Want to read can remove the series on Kavita; two quick switches in "What Lists shows" can undo the first; after a kill, "Add books" comes back as a plain selection with the bulk actions and without its list; a series' download question can still send the issues of before a sync. | `AppCore/AppServerLists.swift:20-73`, `FeatureLists/ServerShelves.swift:239-286,357-365`, `WhatListsShowsSheet.swift:47-109`, `YabaiApp/LibrarySceneStorage.swift:22-81`, `FeatureLibrary/LibrarySeriesDownloads.swift:62-157` | An edit quietly undone. | C, C | High; the switches medium | M each | the first three both (R18); the last two iPhone |
| R20 | **The automatic refresh takes the "can't open this book" page for the Library** ✔ and syncs under it; it also uses up the 15-minute pause. | `YabaiApp/UnifiedReaderRoute.swift:16-20,125-157`, `AppCore/AppLibraryAutoRefreshCoordinator.swift:18-31` | A sync at the wrong moment, none at the right one. | C ✔ | High | S | iPhone |
| R21 | **An import that finishes late opens its book over the one you opened meanwhile;** a file that can't be read closes the reader you are in. | `YabaiApp/LibraryImportSheet.swift:6-26`, `AppCore/AppOwnerBooks.swift:13-55` | A reader replaced or closed while reading. | C | High | M | both |
| R22 | **Smaller.** Returning to a view kept in memory can show books a sync removed, for a moment. Clearing the cover cache and indexing a thumbnail folder use different locks, so a deleted cover can be offered once. Preview tiles give their slot back while the page still downloads, so fast scrolling in the picker starts more than two downloads. Opening an EPUB copies it over the same cache file each time, with no lock. A download resumed at start can pull a position before the saved ones are loaded. A replaced comic archive can keep its old page names. A worker killed between "file saved" and its follow-up never extracts the cover or pulls progress. A manual retry of waiting uploads restarts running downloads from zero. A page turn right after opening a downloaded comic beats a newer position from another device. Cancelling a cover preload leaves "Cancelling". An old DeepL usage answer can overwrite a new key's usage. | `AppCore/AppLibraryRetainedPresentations.swift:57-85`, `FeatureLibraryCovers/PersistentRemoteCoverStore.swift:200-214`, `FeatureReaderComics/RemoteComicPageSource.swift:99-111,243-258`, `FeatureReaderEPUB/ImportedEpubFile.swift:5-24`, `AppCore/DownloadedComicRecords.swift:70-121`, `FeatureDownloads/RemoteDownloadWorkerRunner.swift:67-105`, `AppCore/AppOwnerSync.swift:34-66`, `AppReaderOpening.swift:100-111`, `AppCoverPreloadController.swift:52-61,140-168`, `FeatureTranslation/DeepLAccount.swift:81-117` | Short wrong states; one lost position; one restart of a large download. | C, O | High to medium | S to M each | most both (R8, R19, R20); the cover locks iPhone; two not checked |

## 3 · Errors

| # | What | Where | Why it matters | Seen by | Sure | Size | Android |
|---|---|---|---|---|---|---|---|
| E1 | **Kavita: one page of 10,000 series is taken as the whole catalog,** the recently updated list and the reading history too. If the server returns fewer, the rest counts as removed (and R2 clears their positions). | `DataKavita/KavitaApi.swift:366-381,465-470` | Books and positions removed on a very large or capped server. | C ✔ | Medium: the server's paging is not checked | M | both (E3) |
| E2 | **A start that fails once shows "close the app" for good.** A folder or database that could not be opened leaves the failure page; coming back to the app waits for the same failed task. | `YabaiApp/YabaiRoot.swift:7-16,57-70,99-101` | Only closing the app from the app switcher helps. | C | High | M | iPhone |
| E3 | **A new smart list that fails to save leaves its editor with Save and Discard switched off.** The local path reports only success ✔. An existing list has the opposite fault: the editor closes before the write, and a failure loses the draft. | `AppCore/ListsTopBar.swift:53-68`, `AppListDrafts.swift:41-45,69-71,95-102` | A stuck editor, or a lost edit. | C ✔ (the path) | High | M | iPhone for the stuck editor |
| E4 | **Kavita: a failed upload at the end restarts the whole sync on the backup address** and reports failure though the catalog was saved. Grimmory already separates the two. | `AppKavita/KavitaCatalogSyncService.swift:145-240,290-304` | A sync twice as long, then "failed". | C | High | M | both (E9) |
| E5 | **A Grimmory cover change, or another server address, renames the downloaded book's file,** so the book looks not downloaded. | `AppGrimmory/GrimmoryCacheHelpers.swift:5-9`, `GrimmoryContentRepository.swift:28`, `DataRepository/RemoteCacheNames.swift:61-68` | A download that seems lost when offline. | C×3 | High | M | both (E10) |
| E6 | **A failed write stops something for the whole run.** A failed save of the library cache after a good sync leaves Kavita at "connecting"; one failed session save ends the watch for network changes; a failed shelves query blocks the same recompute until an input changes; a failed tag observation leaves Settings › Tags empty. | `AppCore/RemoteSourceConnectionController.swift:94-116,219-260`, `AppNetworkChangeCoordinator.swift:11-15,53-63`, `AppLibraryPendingRecompute.swift:45-80`, `YabaiApp/YabaiAppGraph.swift:95-103` | A stuck state after a full disk or a database error. | C, C | High | S each | both; the tags in part |
| E7 | **A failed watch of the database stops the grid from loading more,** with no message and no retry. | `FeatureLibrary/LibraryGridPagingWindow.swift:161-207,323-330`, `LibraryScreen.swift:206-208` | A grid that ends early. | C | Medium | M | iPhone |
| E8 | **The Journal says "Removed from your journal" before anything is removed,** and removing is three separate writes. A failed journal write in the middle of "mark read" for many books stops the rest with no message. | `FeatureJournal/JournalScreen.swift:41-45`, `JournalStore.swift:201-205`, `AppCore/AppOwnerBooks.swift:81-88` | A half-deleted journal; a half-applied bulk action. | C, C | High | M | both (E1). No crash on the iPhone |
| E9 | **Downloads.** "Keep the next 3 downloaded" fails silently when the lists mix servers or one book is already downloading, and the books count as asked; the history shows a deleted file as "Available offline" with a Read button that does nothing. | `AppCore/AppListDownloads.swift:49-75`, `FeatureDownloads/DownloadsSheet.swift:165-172,360-362` | You leave for offline and the books are not there. | C | High | M each | both (E4, E5) |
| E10 | **Covers.** A damaged cover file stays a "hit" for good; an offline retry of a preload reports success and empties the retry list; "Cover cache removed" is said also when deleting failed. | `FeatureLibraryCovers/RemoteCoverCacheResolver.swift:74-89,140-147`, `AppCore/RemoteCoverPreloader.swift:52-54,134-140`, `FeatureLibraryCovers/PersistentRemoteCoverStore.swift:204-222` | A cover that never comes; a false "done". | C | High | M, S, S | both (E10) |
| E11 | **EPUB.** Trying a failed EPUB again after reading on can bring back the place it was opened at and save it over the newer one; in Scroll, a damaged chapter that is not on screen replaces the readable one with the error page; chapters in one file all show the last one's name; the time spent waiting for an opening that fails counts as reading. | `FeatureReaderEPUB/EpubReaderScreenState.swift:136-239`, `EpubContinuousController+Readium.swift:157-179,286-289,368-380`, `EpubTableOfContentsModel.swift:25-52`, `EpubReaderEntry+Views.swift:29-74` | A lost place; a book that will not show; a wrong chapter name. | C | High | M, M, M, S | the first two iPhone; the others both (E14) |
| E12 | **Lists and Journal.** A smart list's preview is narrowed by the Library's last search, and starting one can drop the filters set aside; a Kavita reorder reports success when the book is gone on the server; finishing a changed reading order of the same length is ignored; Stalled and "in the last N days" do not move with time alone; the Journal shows "Your first page awaits" while a history loads and can lose the month it was on; a CBL with a repeated issue reports more than it saves; saving the Library's filters as a smart list changes which books match (unknown lengths, a country found by a comic's location); a new Kavita review cannot be removed before the next pull; an open book's page keeps an old description after a sync. | `AppCore/AppListLibraryModes.swift:32-105`, `AppKavita/KavitaReadingListClientAdapter.swift:92-106`, `FeatureLists/FinishedLists.swift:79-86`, `AppCore/AppListsCatalogData.swift:33-116`, `YabaiApp/AppJournalWarmup.swift:33-87`, `FeatureLists/CblImport.swift:65-160`, `CoreModel/ListRules.swift:252-281,483-511`, `DataKavita/KavitaJournalSyncSupport.swift:135-162`, `FeatureLibrary/LibraryBookDescription+Views.swift:20-47` | Small wrong states; a preview or a saved list that lies. | C, C, C | High | S to M each, the saved filters L | both (E11, E12, E14) |
| E13 | **DeepL key.** A failed removal closes the dialog and leaves the key in use; a Keychain read that fails once looks like "No key saved" for the rest of the run. | `FeatureTranslation/DeepLKeyDialog.swift:63-67`, `DeepLKeyStore.swift:29-40` | A key believed removed; translation falls back to the phone. | C | High | S each | both |

## 4 · Visual inconsistencies

### Seen on the simulator

iOS 27.2, a debug build of `4903bc01`, the made-up library (`-YabaiSeedSyntheticLibrary 48`) and three walks with the pretend
server; Paper and Graphite; an iPhone 17 (402 pt wide), an iPhone SE (375 pt) and an iPhone 18 Pro Max; large text
("accessibility large"). **✔ = the orchestrator looked at the picture.** Loop's scenes were not opened beside them: "differs"
means from another screen, or from `layout.md` and `titles.md`.
**Not seen:** Filters, Sort, a book's page, Downloads with files, a list with books, the Journal's year and day sheet, the
Library while it loads from a server, Settings' pages in Paper, landscape, the iPad, VoiceOver.

| # | What | Picture | Likely place | Sure | Size | Kind |
|---|---|---|---|---|---|---|
| V1 ✔ | **On a 375 pt iPhone the grid shows one giant cover per row,** on a series' page too. Large is only relaxed to 168 pt, and two of those need 352 where the SE has 343. | `se-views`, `se-series` | `FeatureLibrary/LibraryGridConfiguration.swift:116-118` ✔ | High | S | Fix |
| V2 ✔ | **The scrolled Settings hub runs its rows under the clock,** faded and blurred. Pages with a title cut off cleanly below the bar. Against "nothing under the status bar". The Journal has the same soft edge (not seen scrolled). | `settings-2` beside `themes-2` | `YabaiUI/AppTopBar.swift:17`, `FeatureSettings/SettingsLayout+Views.swift:47`, `FeatureJournal/JournalScreen.swift:31` | High | S | Kit |
| V3 ✔ | **With large text the reader's "Aa" breaks into "A" over "a" and hangs out of the bar** (SE); on the largest phone it stands against the bar's edge. | `se-ax-epub`, `max-ax-epub` | `YabaiUI/LoopReaderControls.swift:84-90` ✔: scaling text in a fixed 44 pt frame | High | S | Kit |
| V4 ✔ | **The EPUB reader shows no clock or battery while its bars are up;** comic and PDF do. `layout.md`: "the status bar returns with the bars". Seen on a book restored at start, in both themes and on three sizes. | `reader-epub-light`, `reader-epub-dark` beside `reader-cbz-light` | Not located; start at `FeatureReaderCore/ReaderHost+Views.swift:129-135` | High for a restored book, medium for one opened by hand | S | Fix |
| V5 (fixed 28 December) | **With "Follow device" and a PDF open, switching the phone between light and dark changes nothing** until the app is started again. | `reader-pdf-light` and `reader-pdf-dark` are the same picture | `FeatureSettings/UnifiedReaderTheme.swift:39`, `YabaiApp/ScreenAppearance.swift:28` | High for the effect, medium for the cause | M | Fix |
| V6 ✔ | **The four top-level headings have three looks.** Lists is the largest and stands highest, Settings is smaller, the Journal's month smaller again, the Library has its source button; their middles differ by about 6 pt. | `lib-home-dark`, `lists-dark`, `journal-dark`, `settings-dark` | `YabaiApp/ListsTab.swift:114`, `FeatureSettings/SettingsHub+Views.swift:200` | High | S | Kit: one scale |
| V7 ✔ | **"⋯" and the header buttons:** glass circles in the Library, a bare "⋯" beside a filled "+" in Lists, tinted circles in the Journal; Lists' stand about 4 pt higher. On the SE, Lists' "+" almost touches the status bar. | the same pictures, `se-lists` | `YabaiApp/ListsTab.swift:109-121`, `YabaiUI/LoopLibraryControls.swift:27` | High | S | Kit |
| V8 | **Back has three forms:** the system's circle on Settings pages, a smaller outlined circle on a series, and on an opened list in Paper a pale circle that is almost invisible (its "+" and "⋯" too). Close differs as well: a bare X in search, an X in a circle on Downloads; in search, close and clear are the same X one above the other. | `account`, `series-dark`, `search-from-lists-opened` | `YabaiUI/AppPageBar.swift`, `YabaiApp/LibraryTopBar.swift:102`, `FeatureLists/UserListHeader.swift:101`, `YabaiUI/AppPanelHeader.swift` | High | M | Kit |
| V9 | **Four empty states, four designs:** Library (sans headline, wide button), Downloads (icon, serif headline), Journal (a card of moving light, a small white pill), an opened list (a plain line at the left, ghost covers). With large text the Journal's card does not grow at all. | `empty-library-*`, `downloads-medium`, `empty-journal-*`, `search-from-lists-opened`, `ax-empty-journal-dark` | `FeatureLibrary/LibraryEmptyState+Views.swift:57`, `FeatureDownloads/EmptyDownloads.swift:22`, `FeatureJournal/JournalPanels.swift:55-64` | High | M | Design; the same on Android (S3) |
| V10 | **Large text.** The Journal's month stays small while "Month / Year" under it grows; the front book's title is cut after two lines, and on the SE the pile's covers shrink to single letters with room left over. | `ax-journal-dark`, `ax-kavita-dark`, `se-ax-library` | `FeatureJournal/JournalScreen.swift`, `FeatureLibrary/LibraryPileWords.swift:105` | High | S, M | Fix |
| V11 | **The Library's left edge moves:** the source's name starts about 21 pt in with a pile and about 17 without, while "All titles" stays at the gutter. An opened list's header is about 4 pt further in than its covers. | `lib-home-dark` beside `empty-library-dark`, `search-from-lists-opened` | `YabaiApp/LibraryTopBar.swift`, `FeatureLibrary/LibraryFoldBar.swift`, `FeatureLists/UserListHeader.swift` | High, the list medium | S | Fix |
| V12 | **Filter and Sort stand at full strength over an empty library** and over "Kavita isn't connected". | `empty-library-*`, `empty-kavita-dark` | Not located | High | S | Design |
| V13 | **Colours.** The Library's Filter and Sort icons are orange (rust in Paper) where filter, order and row icons elsewhere are lilac (slate); perhaps `layout.md`'s action pair. In Paper the Library's round buttons are a yellower cream than the Filter and Sort pill below them. | `lib-home-dark`, `empty-library-light` | `YabaiUI/LoopCatalogControls.swift`, `LoopLibraryControls.swift:27` | Medium | S | Design |
| V14 | **Settings against itself.** Two segmented controls (the Journal's full pill, Reading defaults' squarer outlined one); two ways to reorder (Filter chips: handle first; Source order: number, arrows, handle last); "Add a source" has a smaller name beside Back than every other page; the hub has no lines between rows, its pages do. | `journal-dark`, `defaults`, `chips`, `order`, `connected-ready` | `FeatureSettings/ReadingDefaultsPage+Views.swift:74`, `FilterChipsSettingsPage.swift`, `SourceStartFlow+Views.swift:272-331`, `YabaiUI/AppSettingsList.swift` | High; the lines medium | S to M | Kit and design |
| V15 | **After scrolling the hub, a page opened from it starts with the tab bar already shrunk** to two circles that lie over the text. | `licenses`, `notice` | `YabaiUI/AppTabBar.swift` (the system's shrinking bar) | Medium | S | Fix |
| V16 | **To check by hand:** in one walk the Downloads sheet did not go from half to full height when its handle was dragged. One run; it may be the test's drag. | `downloads-medium`, `ios/YabaiUITests/LoopAccessibilityTests.swift:292` | `FeatureDownloads/DownloadsSheet.swift`, `YabaiUI/AppSheet.swift` | Low | ? | Check first |

**Looked at and found consistent:** no surface stays light in Graphite or dark in Paper by mistake (V5 aside); all of
Settings' pages share one Back, title place and gutter ("Add a source" aside); the four tabs are the same on the iPhone 17 and
the 18 Pro Max; a start shows the mark, an empty page, then the finished screen, with no row that moves; at 402 pt, Lists,
Settings and the empty Library take large text without overlaps; placeholder covers are the same in the pile, the grid,
search and a series.

### From the code

| # | What | Where | Seen by | Sure | Size | Kind | Android |
|---|---|---|---|---|---|---|---|
| V17 | **The letter rail's 44 pt touch strip lies over the last column of covers:** the grid keeps 16 pt for it, the strip takes a touch from 44. A tap near a cover's right edge jumps by letter. | `YabaiUI/AppLetterStrip.swift:54-65` ✔, `FeatureLibrary/LibraryFoldList.swift:146-178` | C ✔ | High | S | Fix | iPhone |
| V18 | **A comic's page is soft while it curls:** the curl's picture is made at the size in points, not in pixels (375 wide where the screen has 750 or 1,125). | `FeatureReaderComics/ComicPageCurlCompositeCache.swift:178-182`, `ComicsPagedReaderSurface.swift:160-171` | C | High | M | Fix | iPhone |
| V19 | **Messages at the bottom can cover each other.** The frame's own message with Dismiss and a toast stand at the same place; on a phone the system's tab bar tells the toasts no height, so Undo and Retry may lie on the bar (to confirm on a device). | `YabaiApp/UnifiedReaderRoute.swift:81-111`, `YabaiUI/AppSnackbar.swift:29-34`, `AppToast.swift:89-99`, `AppTabBar.swift:100-156` | C | High, the bar medium | S, M | Fix | iPhone |
| V20 | **Larger text is ignored in places.** The kit's dialogs (Save or Discard) and the frame's error message keep their size where toasts grow; the text that fits itself to a title's room compares grown text with an ungrown height and so picks its smallest size; lists' and the Journal's rows keep a book's title to one line where the Library's search allows two; "Most read" cuts a name in its full list that its card shows whole. | `YabaiUI/AppDialog.swift:17-77`, `AppSnackbar.swift:29-34`, `AppAutoSizedText.swift:16-40`, `AppBookRow.swift:20-38`, `FeatureJournal/JournalMostRead.swift:19-53` | C, C | High | S to M | Kit | the one-line rows both; the rest iPhone |
| V21 | **The line that moves while a book opens keeps moving with Reduce Motion on** ✔; the kit's other progress line stands still then. | `YabaiUI/AppMovingLine.swift:18-37`, `FeatureReaderCore/ReaderOpeningLayer.swift:161-166` | C ✔ | High | S | Fix | iPhone |
| V22 (fixed 28 December) | **The first background can have the wrong theme:** before the stores are open the page follows the phone, so a fixed dark theme on a light phone starts light. | `YabaiApp/YabaiRoot.swift:14-16,111-115` | C | High; how long is not known | S | Fix | iPhone |
| V23 (fixed 28 December) | **Downloads: the ring shows the current file's percent, then the batch's,** so it runs to 100, drops and starts again. | `FeatureDownloads/DownloadsSheet.swift:399-437` | C | High | S | Fix | both (V12) |

## 5 · Refactor and reuse candidates

Candidates only. None is started without the owner's choice, none rides inside a bug fix, and each changes no behaviour: the
tests pass unchanged, and a missing test is written before the move. A new kit piece goes into `docs/design/system/` first.

| # | The places | The shared piece | What it saves | What it risks | Size | Android |
|---|---|---|---|---|---|---|
| F1 | Comic reading direction and reader mode: two controllers and two normalisers of the same shape (`AppCore/AppComicReadingDirectionController.swift`, `AppComicReaderModeController.swift` and their twins) | One typed reconciliation | R8 and the double catalog walk fixed once | Stored keys and "explicit against inherited" stay per setting | L | both (F1) |
| F2 | Saving a session: read, change, save in five places (`RemoteServerAddressPreference`, `RemoteServerAddressFailover`, `RemoteCoordinatorSupport`, `KavitaSessionSaving`, Grimmory's health check and push) | One `update { current in ... }` in the session store that also checks "still this account" | R4 and R15 fixed in one place | A renewal must never be refused | M | both |
| F3 | Reader state: one write per book and per field (`AppCore/RoomReaderSessionStore.swift`) | A bulk change that builds each map once and writes in bounded transactions; pending jobs kept by key | P17 | Local edits during a pull, recovery of failed writes | L | both |
| F4 | The download queue: every reader of it decodes whole entries (`FeatureDownloads/DownloadQueueStore.swift`, `DownloadsSheet.swift`, `AppCore/AppStatePublication.swift`) | A light summary for the bar, the marks and the history; full entries on demand | P11, most of P18 | Who owns an overlap; the status comparisons | L | both |
| F5 | Both sync services' progress relay (`AppKavita/KavitaCatalogSyncService.swift:120-143`, `AppGrimmory/GrimmoryCatalogSyncService.swift:119-139`) | One helper | Two copies of ordering and cancellation | The last progress step, the caller's actor | M | both (F3) |
| F6 | Journal and Lists each carry their own map and combine over streams (`FeatureLists/ListsFlows.swift:3-69`, `FeatureJournal/JournalStore.swift:282-348`) | One implementation beside `ModelFlow` in `CoreModel` | Duplicate task groups and termination handling | Cancellation, the order of first values, error forwarding | L | iPhone (Kotlin uses Flow's own) |
| F7 | Grid "Extra large" and "Detail" thumbnails are the same 960 x 1,440 file, stored twice (`FeatureLibraryCovers/LibraryCoverVariant.swift:7-37`) | One stored file for both | A fifth of all preload work and disk | Installs that have only one of them | M | both (F13) |
| F8 | Next in series and the pile each group and sort the same series; a series' pile and its grid each work out "unread first" (`FeatureLibraryShelves/LibraryShelvesStateComputer.swift`, `FeatureLibrary/LibrarySeriesContinuationResolver.swift`, `LibrarySeriesPile.swift`) | One ordered series index per computation | Repeated grouping and sorting | Different seeds and tie rules | M | both (F11) |
| F9 | Comic pages: the image source is made up to three times and the bounds read twice per miss (`FeatureReaderComics/LocalComicPageLoader.swift`, `RemoteComicPageSource.swift`, `ComicPageImageDecoders.swift`) | One decoder per request that returns bounds and picture | Repeated parsing | Orientation, the sampling limits | M | both |
| F10 | `AppTextField` and `LoopNameField` both implement secure and plain entry, keyboards, autofill, focus and the underline (`YabaiUI/`) | One single-line editor | Keyboard and focus fixes made twice | The reading title's type, numbers, validation | M | both |
| F11 | The source picker builds its three overlapping covers by hand (`FeatureNavigation/SourceNavigationMenu.swift:111-129`); the sheet's dim colour is written four times (`YabaiUI/AppSheetUnderlays.swift`, `AppSheetSurface.swift`, `LoopColors.swift`) | `LoopJackets`; one colour token | Small copies | The stacking direction; the colour space | S each | the picker both |
| F12 | The kit pieces behind V6 to V9 and V14: top-level headings, header buttons, Back and Close, empty states, segmented controls, reorder rows | One of each in `YabaiUI`, in `docs/design/system/` first | Screens that drift apart again | Each needs the owner's look; the empty state is shared with Android (K1) | M each | both in part |

## What I suggest

Not a decision; the owner chooses.

1. **The start, because the owner said it:** P2, P3 and the cheap half of P4 (drop stale snapshots; keep the catalog's identity
   when no book changed). Three small pieces. Before them, the recording of a fresh start that the port plan still asks for,
   so that there is a before and an after.
2. **Lost data, small and safe, a failing test each:** R1, R2, R3, then R7, R14, R20, R6. R1 to R3 are the same faults as on
   Android: decide once, fix both.
3. **What a finger feels:** P1 (covers), P5 (the tap that waits), P9, P10 (the page search) and P11 (index instead of scan),
   P21a and P21b (EPUB opening, the display link). All iPhone only except P1.
4. **Plain visual fixes that need no decision:** V1, V2, V3, V4, V10, V11, V17, V21.
5. **Decisions only the owner can make:** R5 (what happens to unsent progress when the server changes), R13 (how "Remove
   download" should behave), V6 to V9 and V14 (one heading scale, one set of header buttons, one Back, one empty state),
   V12, V13.
6. **Refactors:** F2 before R4 and R15 would fix them once; F1 before R8; F12 after the decisions of point 5.

## For the other sessions

Sent on 27 December 2026 with this list:

- **The iPhone's orchestrator** (`IOS_PORT_PLAN.md`, `docs/plans/LOOP_NATIVE_PLAN.md`): that this file exists; that three of
  Android's six loading faults are gone on the iPhone and two are known; the candidates for "still loads at start" (P2, P3,
  P4). Before a writer touches `ios/`, it is asked which files are free.
- **The Android orchestrator:** what this review found in logic the Kotlin shares and its own list does not have: R9, R17,
  R21, E11 (chapter names, reading time), E13, the unread reset the Kotlin guards (R12, for information), and that R4 and R6
  of its list are not on the iPhone because of one lock per file and a kept reschedule.

## Phase 2 log

**28 December 2026, round 1.** The owner chose: the start, lost data, what a finger feels, the plain visual fixes. Codex
(gpt-6.3-astra) wrote, two at a time on two branches; three Opus reviews, one per pair of pieces; each review's findings
went back in one fix round. Joined on `claude/ios-review-all`, merged with `main`. The whole package: 4,498 tests in 28
targets pass. The app builds for the simulator. Nothing was measured, nothing is on the phone, no app test or server walk
was run (they run once before the next version).

| Row | State | Proof | Kotlin |
|---|---|---|---|
| P2 | Fixed: one catalog read at a cold start | a count: 2 reads and 2 maps before, 1 each now; loading also ends when a read fails or the observer is cancelled | the same sharing in `RemoteCatalogRepositories.kt:184-213` |
| P3 | Fixed: the start no longer waits for the archive cache; opening a comic (CBZ too) waits for it | tests with the clean-up held open | iPhone only |
| P4, cheap half | Fixed: a waiting snapshot is replaced by a newer one; a snapshot without changes keeps the identities, so the Library and Lists do not recompute. Hydration of the selected source always renews the identity (review: without it the Library could stay cut to the saved start window) | counts: 4 full computes for a burst before, 1 now; a theme change 1 before, 0 now | conflate, and reuse equal lists |
| P1, the lock | Fixed: a lock per cover, no network inside the folder lock; unfinished downloads go to one staging folder that is swept at the start | two downloads in flight at once; one download for two requests; clear during a download leaves nothing | Android has its own (10efc842) |
| P5 | Fixed: the lock guards only the caches; the full compute checks for cancellation; a cancelled one keeps the index it built. The quick compute stays on the main actor (Android's lesson) | a quick compute returns while a full one is held; two quick filter taps apply in order | add cancellation checks |
| P9 | Fixed: hashed membership beside the ordered list | 5,000 books: one pass | none |
| P10, page search | Fixed: arithmetic, binary search as fallback | tests for loads, appends, gaps | none |
| P11 | Fixed: an index by id per catalog revision | 5,100 reads for 5,000 books and 200 look-ups | `UnifiedReaderScaffold.kt:775` |
| P21b | Fixed: one display link, paused when nobody waits | 60 links for 60 frames before, 1 now. The real link's rate is not checked on a device | none |
| P21a | **Taken out again.** Written (`bc0c5867` on `claude/ios-review-reader`), then reverted: the review traced four ways it lost reading state (a page turned while the book prepares, the stored chapter blanked by a quick open and close, a turn not written when preparation ends in the background, a note opened during loading). In Paged, Readium still scans its positions before the book shows, so the gain was small. To do it again: first record on the phone what opening an EPUB waits for | | none |
| R1 | Fixed: a book that returns through a sync (full, delta, Kavita's quick one) saves and takes progress again | failed before | Android 53571303 |
| R2 | Fixed: positions are cleared only after the catalog is committed | a failed and a cancelled commit keep every position | `finalizeRemoteCatalogSync` |
| R3 | Fixed: only what was uploaded is marked sent; the server's new note id is kept when the entry was edited meanwhile | edit during an upload that creates, and one that deletes, a note | Android 53571303, a8ea7a54 |
| R7 | Fixed: a cancelled check restores the state it found; only the newest result is published; a cancelled newer check lets the older running one publish; a network change during a check gives one more; "Try again" gets the real answer | five tests, each failed before | track who owns a check |
| R14 | Fixed: journal writes of one book run in the order asked, each in one transaction; Mark read and unread and the reader's session flush go through the same order | saves, delete, late page, read then unread, session against delete | the same ordering |
| R20 | Fixed: no automatic refresh under the "can't open this book" page, and the pause is not used up | the test copies the route's guard | iPhone only |
| V1 | Fixed: Large and below give two columns from 375 pt; Huge is one cover per row as before | seen on an iPhone SE simulator, dark, light and large text | `LibraryGridConfiguration.kt:77-80` |
| V2, V3, V4, V11, V17, V21 | Fixed in code, with unit or render tests. **Not seen on a simulator:** each needs taps | | V3 and V11 have Kotlin twins |
| V10 | Partly: the pile's title takes a third line; the Journal's month follows the text size. Open: the pile's covers still shrink to letters on a small phone with large text (seen) | | |

**Left open by this round**
- R3 on Kavita: a review cleared before its first pull is not deleted on the server and can come back. Older than this
  work. Needs to know whether Kavita accepts deleting a review that is not there.
- P5: on Kavita's root, while the shelves are uncommitted after a sync, a tap schedules the full compute and shows nothing
  until it ends (it no longer freezes). Existing limit.
- P2: "loading" now ends with the database's observation, which reads on the writer; a long write that gets in first
  delays it. Keep in mind if a start after an update feels slow.
- `ListFlightRenderTests.graphiteStageFromDrawerToGrid` failed once in a whole-package run and passed four times since,
  alone and in a second whole run. Cause under load not found.
- Files that earlier builds left in the root of Application Support from unfinished cover downloads are not removed.
- Not chosen and untouched: the other half of P1 (queue order) and of P4, R6, and everything else in the tables.

**28 to 29 December 2026, round 2.** The owner: go on overnight, high and medium bugs only, skip low; the device check
comes after. Same way of working: Codex wrote in two lanes, five Opus reviews (one per pair of pieces), each review's
findings went back in one fix round; every review found real faults in the first version. Joined on
`claude/ios-review2-all`, merged with `main`. The whole package: 4,589 tests in 28 targets; one failed in the whole run
(`ListFlightRenderTests.graphiteStageFromDrawerToGrid`, the known one under load) and its target passed alone, 230 of 230.
The app builds for the simulator. Nothing was measured, nothing is on the phone, no app test or server walk was run.

| Row | State | Proof | Kotlin |
|---|---|---|---|
| R4, R15 | Fixed: a request of the old account cannot write its session over a new sign-in (the whole session is compared, also for the same account signed in again); renewed tokens are saved at once and survive a cancel and an address change; no lock is held across the network | tests per path, each failed before | the same compare-before-save; Android holds its sign-in piece back |
| R8 | Fixed: a comic's own direction and mode are cleaned up only after the saved ones were really read | failed before | a successful-read gate |
| R9 | Fixed: Kavita's quick sync does not delete the progress of a chapter it has just fetched under another group | failed before | exclude fetched ids |
| R10 | Fixed: "On this device" is checked against the catalog it was asked for; a check that arrives late is run again, and "refreshing" ends | failed before | `AppCatalogStateCoordinator.kt:242,279` |
| R11 | Fixed: "Download again" deletes the copy only when a new download really runs; offline it says the server is out of reach and keeps the copy | failed before | reserve before deleting |
| R12 | Fixed: a pull that began before "Mark unread" cannot bring "read" back | failed before | the same |
| R16 | Fixed: one lock per server for sessions and first reviews; what was sent is marked sent even if the task is cancelled after the server answered | failed before | lock, and a settlement that cannot be cancelled |
| R17 | Fixed: dragging a corner saves nothing until the turn is done; a turn that was committed is saved on leaving, backgrounding and closing; the book is not finished while a curl is open | failed before; reviewed twice | `EpubPageCurlLayer.kt`, `ReadiumEpubNavigatorHost.kt` |
| R18, R21 | Fixed: leaving stops a "Read next" or a late import from opening a reader over what you opened meanwhile; a file that cannot be read no longer closes the reader you are in | failed before | an opening counter |
| E2 | Fixed: a start that failed is tried again when you come back to the app or tap Try again | failed before | iPhone only |
| E3 | Fixed: a smart list that fails to save keeps its editor usable and its draft; the server copy follows the local save | failed before | callbacks carry the failure |
| E4 | Fixed: Kavita's failed upload at the end no longer restarts the sync on the backup address or reports the saved catalog as failed | failed before | separate the two, as Grimmory |
| E5 | Fixed: a Grimmory download's file name no longer depends on the cover or the address; files under the old names are found, and removed with the book | failed before; two old files and a restart | stable names and the same clean-up |
| E6 | Fixed: the four writes and watches that stopped for the whole run after one failure are tried again | failed before | b, c, d have twins |
| E7 | Fixed: a failed watch of the database shows in the grid and loads again around where you are | failed before | iPhone only |
| E8 | Fixed: "Removed from your journal" follows the removal (one transaction); "mark read" for many books goes on after a failure and says how many failed | failed before | the same |
| E9 | Fixed: "Keep the next N downloaded" asks each server for its own books, reports a failure and tries again; Downloads shows "Not on this device" (or "1 of 10 not on this device") with Download | failed before | failure report; `DownloadsSheet.kt:211` |
| E10 | Fixed: a damaged or cut-off cover is fetched again once per run; one the server always sends cut off is still shown; clearing the cover cache forgets bad downloads; an offline preload keeps and counts only missing covers; a failed clear is reported | failed before; a JPEG cut at 60 % | completeness check before the thumbnail |
| E11 | Fixed: trying a failed EPUB again keeps the newer place; in Scroll a damaged chapter off screen no longer replaces the readable one | failed before | |
| P18, first part | Fixed: opening a book does not wait for a queued download of the same server. Queued downloads still run one at a time (the review: without that, eight at once ran into Kavita's 120 s limit per file) | a count: a reader's open ends while two queued transfers are held | Android 5618df47; check that its queue is still limited |
| P13 | Fixed: a sync that changed nothing looks up no cover again; only covers still missing are tried | counts: 0 look-ups after an unchanged sync, 1 for a revised Grimmory cover, 1 for a new book | replace the reset of the whole source |
| P12 | Fixed: the letter rail reads the list once per list and sort | a count: 6 books read 6 times over four redraws and jumps | Android has it |
| P8 | Fixed: the search index is kept between openings (released on sign-out, source change and low memory); a search you typed past stops; no sort for the empty field | counts: three openings, one build; cancellation after the second book | Android b600c066 |

**Left open by round 2**
- R5 and R13 wait for the owner's decision; R6 and E1 need the device or the server. Not started.
- R17: a tap turn undone by a touch the system cancels within 380 ms, as in build 34; a crash during the animation loses
  that one turn.
- E11: in Scroll, blank space where a failed chapter is off screen. The other two parts of E11 (one name for all chapters
  of a file, the waiting time) are not done.
- E2: the old start is cancelled but not awaited (needs `CoreCommon/TaskScope.swift`). Low.
- Grimmory's health check answers "online" when the account changed during it. Low.
- P13: a cover replaced on Kavita keeps its address, so the old picture stays until the cover cache is cleared. As before
  this work, and as on Android.
- P8: suggestions still start over when only the cover size or fading changes. P18: the rest of the row (N² ids, decoding
  on the main actor, Select all) is untouched.
- E9: the accepted ids are read from the committed queue entry; if the history is cleared before that read, those books
  are asked again.
- Not seen on a simulator or the phone: everything in this round. Each needs a server, a failure or a drag.

**Build 34's fresh start, recorded 28 December 2026** on the owner's iPhone 16 Pro Max (Time Profiler over the whole
phone, 25 s, the app closed by the owner and opened by the script; one run). Yabai's processor time per half second from
its first sample: 1,570, 1,499, 1,129, 757 ms on all threads, then under 60: the app is busy for about 2 seconds and quiet
after. The main thread: 316, 229, 5, 72 ms; 660 ms over the whole recording. Off the main thread the time goes to reading
the catalog from the database (`DatabaseCursor.forEach`, `decodeMetadataValues`, `distinctBy`, `encodeMetadataValues`),
cover decoding and the covers' file checks (`isNonemptyRegularFile`). The trace is `/tmp/yabai-ios-review/b34/fresh1.trace`
on the Mac (gone after a restart); read it with `/tmp/kavita/rev/prof5.py`. The next build is recorded the same way
(`/tmp/kavita/rev/fresh.sh 25s <out>`) and compared with these numbers.

**28 December 2026, before the version: the whole-range review and its fix round.** One fresh Codex session read
everything since build 34 (`4cdc7b68`) and found ten things, three of them serious; two of those came from round 2's own
sign-in fix and were missed by the reviews of single pieces. All ten were real and are fixed, each with a test that failed
before (three Codex writers, one after another):

| Finding | Fix | Kotlin |
|---|---|---|
| Kavita's Reconnect showed success and dropped an edited backup address or name | the saved session is the one compared against (`AppKavitaCoordinator.swift:84`) | Android keeps the edits |
| A network change during a token renewal dropped the new tokens (Kavita and Grimmory) | the renewal is written keeping the address that is current; other differences are still refused (`KeychainSourceSessionStore.swift`) | needs the same compare and merge |
| A journal pull that began before an edit put the old text back over the uploaded note (both servers) | decided at the commit: entries changed, uploaded or deleted since the pull began are kept (`CoreModel/JournalPull.swift`, `JournalCacheMerge.swift`); the upload lock is not held across the pull | both `JournalSyncSupport.kt` and `JournalDao.kt:161` |
| Downloads hid Read for a book that left the server's catalog | Read stays for a book outside the catalog | Android checks the files |
| Removing one book could mark another as not downloaded | removal goes through the same refresh generation as the other checks | fixed there |
| A database watch that broke while the grid stood still went unnoticed | Retry is offered, the place is kept | iPhone only |
| Missing covers were not tried again after an unchanged sync | the cheap re-arm runs after every successful sync | selective retry |
| "Keep the next N downloaded" stalled after a failed queue insert | one retry, and the failed input is not remembered as done | bounded retry |
| The first Grimmory open could list old-name files on the main actor | the look-up runs off the main actor | none |
| A large "Mark unread" could erase a page read meanwhile | a book whose progress changed after the request is skipped | Android applies at once |

**Checked on the final code (`d96f2c70`):** 4,605 unit tests in 28 targets, none failed. Every walk with the pretend server,
23 of 23 in 27 minutes. App tests on one simulator: `testLibraryViewsAndFinished`, `testALetterLandsBelowTheHeading`,
`testTheListComesUpAndTheFrontBookStaysInTheBar`, `testCatalogAlphabet`, `testSearchFromLists`, `testJournalOverview`,
`testListActions`, `testSmartListDraft`, `test1FirstLaunchAndLocalLibrary`, `testEPUBTurnsAndReopen` and
`testContinuousScrollAndCustomSizeSurviveReopen` pass. What did not count:
- `testContinuousScrollAndCustomSizeSurviveReopen` failed twice on the new code and passed on build 34's: right after the
  start XCTest asked whether the pile can be tapped while it was still arriving. `foldLibraryList` in `WalkSupport.swift`
  now waits a second first; with that it passes. Both builds show the same Library for that seed.
- `test9SelectedBooks` fails on build 34's code too; `test9SearchLocalBooks` needs "Field Notes.pdf" put into the app by
  hand (known). `testJournalPile` and `testImportingAFile` skip themselves on a simulator without reading history and
  without `Long.cbz`. So bulk selection, the Journal's pile and the import sheet were not walked.
- A simulator that ran the walks keeps the pretend server's sign-in in its keychain over an uninstall: reset it
  (`xcrun simctl keychain <id> reset`) before a first-launch test.

**Build 35's fresh start, recorded 28 December 2026, 13:24** (the same way, one run, about an hour after the install; it
is not known whether the app had been opened since). **It is not faster than build 34's, and the main thread does more.**
- Processor time per half second, all threads: 876, 1,400, 920, 384, 111, 64 ms, then a second burst at 3.5 s (671, 328).
  About 4.9 s in the first five seconds against build 34's 5.1 s.
- Main thread in the first five seconds: 1,369 ms against 659. Of that, 188 ms is `computeQuick` called from
  `AppCatalogStateCoordinator.observeCatalog`, with `LibrarySourceIndex.build` (122 ms) and `deriveSeriesGrouping` inside
  it; build 34's recording has no `computeQuick` sample at all. **Candidate regression of round 1** (P4 or P5: the quick
  compute now builds the index on the main actor at the start). Not verified in the code yet.
- The covers' file index at the start (`PersistentRemoteCoverStore.indexFiles`, off the main thread) took 680 ms of file
  checks against 127. The code is the same; a cold file cache after the install is the likely cause, unproven.
- From second 9 to 22 a Kavita sync ran (none ran in build 34's recording, so this part does not compare): the main
  thread was 35 to 60 % busy all that time, and off it 694 ms of cover decoding and 523 ms in the new
  `decodesCompletely` check of E10, which reads every cover file once per run.
- The trace is `/tmp/yabai-ios-review/b35/fresh1.trace`. A second recording of build 35, with the app opened before and no
  sync due, is needed before any of this is taken as the build's real start.

**Build 35's second fresh start, 13:32 the same day** (opened before, no sync in it; this is the run to compare).
- All threads, per half second: 1,136, 1,278, 730, 148 ms, then quiet: about 1.8 s of work against build 34's 2 s, and
  3.3 s of processor time against 5.1 s. The background part of the start became about a third cheaper.
- Main thread: 877 ms against 659. The difference is the quick compute again: 188 ms in `computeQuick` from
  `observeCatalog`, 118 of it `LibrarySourceIndex.build`. Seen in both runs of build 35 and in none of build 34:
  **a regression of round 1 on the main thread at the start, to fix.**
- `PersistentRemoteCoverStore.indexFiles` again spends 690 ms in file checks (build 34: 127), so the first run's number
  was not a cold cache. **Second candidate regression,** off the main thread; cards wait for this index before they stop
  asking for their own file. Cause not read yet.
- `decodesCompletely` cost 59 ms in this start.

**Both slower spots fixed after build 35, 28 December 2026 (on local `main`, not on the phone).**
- The index: P4 keeps the items' identity when only the libraries change, so the shelves could be current while the source
  index was stale, and the quick compute then rebuilt it on the main actor. The catalog observer now prepares the index off
  the main actor before the snapshot is published (`LibraryDerivedStateComputer.prepareSourceIndex`,
  `AppCatalogStateCoordinator.observeCatalog`); filter taps stay synchronous. A count: index builds on the main thread at
  a cold start with a saved catalog, 1 before, 0 after, the same first Library state. Whether this is the order of events
  on the phone is not proven. Kotlin: prepare the index before `computeQuick`.
- The covers' index: each of the seven folders was already read once per start and no change adds entries, so why the
  phone's file checks took five times longer is **not explained**. The index now takes name, kind and size from the folder
  listing in one pass (`nonemptyRegularFileNames` in `StoredFile.swift`), with no `lstat` per file; a test keeps the
  result the same for a file, an empty file, a folder and a link. Kotlin still checks each entry.
- The whole package with `main`'s reader change (chapter marks, `5067cf61`): 4,616 tests in 28 targets, none failed.
- **Owed before the next build goes on the phone:** `W12ReaderFixesTests/testEPUBTurnsAndReopen` for the reader change, the
  walks, and a recording of its fresh start to see whether the main thread is back near 660 ms and the index near 130 ms.

**Build 36 is on the owner's iPhone** since 28 December 2026, 14:50, over build 35 with its data, on the owner's word in
chat, from local `main` at `99becbfa` for everything under `ios/` (the two start fixes and the reader's chapter marks of
`5067cf61`). Checked on that code: 4,616 unit tests in 28 targets, none failed; every walk, 23 of 23 in 28 minutes; app
tests `testEPUBTurnsAndReopen`, `testContinuousScrollAndCustomSizeSurviveReopen`, `testALetterLandsBelowTheHeading`,
`testLibraryViewsAndFinished`, 4 of 4. Not pushed. The signing still ends on 2 January 2027, 22:47.

**Fresh start, the three builds** (Time Profiler on the phone, one comparable run each: opened before, no sync in it):

| | Build 34 | Build 35 | Build 36 |
|---|---|---|---|
| Processor time, all threads, first 5 s | 5.1 s | 3.3 s | 2.7 s |
| Main thread, first 5 s | 659 ms | 877 ms | 729 ms |
| Quiet after about | 2.0 s | 1.8 s | 1.6 s |

Build 36's first start after the install (the other run): 4.1 s on all threads, 1,173 ms on the main thread with a second
burst near 4 s; in it `indexFiles` took 191 ms (build 35: 690), the index was built off the main thread (122 ms) and
`computeQuick` on the main thread took 62 ms (build 35: 188). The second run's trace carries no function names, so its
split is not known. The main thread is still about 70 ms above build 34's; one run each, so that difference proves
nothing. Traces: `/tmp/yabai-ios-review/b34`, `b35`, `b36` on the Mac (gone after a restart).

**After build 36, 28 December 2026 (on local `main`, not on the phone, not pushed).** The owner looked at build 36:
"pretty much okay". Then:

- **R13, the owner's decision: delete at once.** Remove download deletes the file immediately; nothing waits for the
  toast any more. Download, Download again, batches, opening a finished queue entry and opening the book from the Library
  wait for a running removal of the same book before they look at storage (`waitForRemovals` in
  `AppRemoteDownloadController`, used by `AppReaderOpening`). Undo queues an ordinary download; offline it says "Can't
  reach" and the server's name. Tests that failed before: the removal with a download on its heels, and
  `openFromLibraryDuringRemoval` (online no replacement came, offline the reader opened the file being deleted). Kotlin
  still defers the deletion until the toast leaves (`AppRemoteDownloadController.kt:228`); the Android orchestrator knows.
- **R5, the owner's decision: try to send, then drop.** Before a source is signed in to another server or account, try
  once to send the unsent progress and ratings to the old server; what cannot be sent is dropped and never reaches the
  new one. The same server at a new address keeps everything. Not built: a read-only Codex reader is scoping it
  (`/tmp/yabai-ios-review/r5/reader.report.md`).
- **What a sync costs, traced.** In build 35's first recording the main thread was busy 5.2 s of the 14 s a Kavita sync
  took: about 2 s of SwiftUI graph updates, 0.95 s of layer redisplay (0.56 s of it gradients drawn in software), 0.94 s
  of display-link animation. The cause in code: each progress report of a sync (about 100 and then 24 for Kavita, no
  throttle) changes the connection's fraction and label, the whole state is published again, and `LibraryRoute.update`
  replaced the Library's input and raised its revision every time. Covers are not checked again by a sync. Options, in
  order of gain: 1 skip hand-offs in which only the sync's progress changed; 2 the refresh ring's `TimelineView`
  (`AppProgress.swift:56-98`) redraws at the display's rate while a sync runs; 3 the pile's gradient canvas
  (`LoopCoverField.swift`) is drawn in software; 4 the cover prefetch restarts on keys that are wider than needed.
- **Option 1 is built (the owner chose it alone).** `AppUiState.hasSameLibraryPresentation(as:)`
  (`AppCore/AppLibraryRouteProjection.swift`) and one line in `UnifiedReaderScaffold.update`. A count
  (`LibraryObservationTests`): for 100 progress reports the Library's revisions, input replacements and pile assignments
  went from 100 each to 0; sync boundaries, errors, catalogs, shelves, filters, sorting, cover resets, download marks
  and source changes still get through. Settings and the first-sync screen read the owner's state directly, so their
  progress line still moves. Proof on the phone is owed: a recording of an ordinary sync on a build that has it.
- Checked on `bb58f6dc`: 4,624 unit tests in 28 targets, none failed. No app tests, no walks, no install.

**R5 scoped, 28 December 2026 (a read-only Codex reader, nothing built).** It is larger than the list said.
- **Nothing stored tells one server or account from another.** The keychain holds the name, the addresses, the entered
  user name and the tokens; no table but `remote_library_cache_entries` carries more than the source type. Today's
  `matchesServerIdentity` (`SourceSessionContracts.swift:28-37`) is "same user name and any shared address": a new
  server at the old address passes, a moved server with no shared address fails. Kavita's login gives a numeric user id
  and `/api/Account`; Grimmory has `/api/v1/users/me`. Neither client reads a server installation id; whether the
  owner's server versions give one is not checked.
- **The decision belongs after the candidate signed in and before its session is published.** Today `executeConnect`
  returns with the credentials already saved, so sign-in and commit must be split first
  (`RemoteSourceConnectionController.finishConnect`, about line 106; Kavita saves through `KavitaSessionSaving`, not the
  shared helper). There is no sign-out or "forget server" in the app, and no source-wide reset.
- **What would carry over** (all keyed by source type and remote id only): progress and reader state, read marks, journal
  events, sessions and entries with their unsent edits, server lists, the source's entries in the owner's own lists and
  in Finished, the download queue and the downloaded files (an existing file wins before the session is asked), covers on
  disk and in memory, comic page previews, descriptions, the catalog and its index, saved routes and drafts. Work in
  flight (uploads, list writes, downloads, cover preloads, a sync) has no generation to check a late result against.
- **The ordinary flush cannot be the "send once".** It skips journal uploads after a failed progress push
  (`RemoteArtifactSync.swift:58-81`) and sends ratings together with reviews, deletions and Grimmory's reading sessions.
- **Order proposed:** sign the candidate in, identify, confirm with the owner, freeze and drain the source's work, one
  send to the old server, retire the old data, publish the new session, full sync. Seven pieces for two writers: identity
  (first, alone), the connection split, the database reset, files and saved UI, the barrier for work in flight, the final
  send, recovery after an interruption.
- **Kotlin has the same fault** (`SourceSessionContracts.kt:32-48`, both progress and journal sync services select by
  source type). Not yet told to the Android orchestrator as work, only as a note.
- **The owner must decide before a writer starts:** what happens to downloads (the reader suggests showing count and size
  and asking), to the journal and Finished history of the old server (keep as read-only history or drop), to the old
  server's books in the owner's own lists, to unsent reviews, and what to do when the old install has no stored identity
  (ask "is this the same server and account?").

**R5 is postponed (the owner, 28 December 2026).** With one server and one account per source it cannot happen: it needs a
sign-in to another server, another user, or a server installed anew. A changed address, a renewed token and Reconnect are
already safe. It is the largest item left (seven pieces through sign-in, the database, files and all background work).
**Do it before BookOrbit, and before anyone else uses the app or a second account is likely.** Until then: when a source
is moved to another server or account, reinstall the app's data for it first. Start from the scope above and its five
questions for the owner; the reader's full report was only in `/tmp` and is gone after a restart of the Mac.

**E1 has a fix to port (the Android orchestrator, 28 December 2026).** The Kotlin now reads every page Kavita's
`Pagination` header announces for series, recently updated and reading history; a short answer, a failed later page or
a full page without the header fails the sync and nothing is marked removed (`data/kavita` `KavitaPagination.kt`,
`78856423` on `claude/magical-bose-f39566`, not in `main` yet). The Swift still asks for page zero only
(`DataKavita/KavitaApi.swift:371`, `380`, `470`; `KavitaListsApi.swift:413`). So E1 no longer waits for a look at the
owner's server: port the Kotlin once it is in `main`, with fixtures from it. Not started: the iPhone's orchestrating
session asked for no writer in `ios/` until build 37 is installed.

**From the Android orchestrator, 28 December 2026, evening (nothing built on the iPhone; each needs the owner's ask).**
- **The pile only on the Library's front page, on both platforms** (the owner: "Let's go with A"). The iPhone still shows
  the series' own pile of 12; under the rule it goes (Android: a Read pill over the dock on the phone). On the iPad: no
  pile beside a filter, a search or In progress, and none on a list's page. A design change: the system and
  `LOOP_NATIVE_PLAN.md` first, by the iPhone's orchestrating session.
- **The Journal's moving light** costs about 20 ms a frame on the owner's Android tablet for as long as the Journal is
  open. It uses the iPhone's values, so the iPhone may pay the same: one look in Instruments with the Journal open and
  standing still. This is the same kind of cost as sync options 2 and 3 above.
- Journal on a wide tablet is two piles on Android (the iPad shows rows); Remove download deletes at once on Android too.

**Candidates from Android's review before its next version (28 December 2026, late; read by its Codex, not run).**
Details: `ANDROID_REVIEW_PLAN.md`, "Before the version after 0.60.0". My look at the Swift on `main`:
- **The Journal's light:** Android made it cheap with the look unchanged (`22baac7a`): glows 8 redraws a second, the time
  panel's beam 16, bars 25 only while they move, one shared clock, no frames between the chart's shimmers. The Swift's
  `AppJournalLight.swift` and `AppJournalBarChart.swift` run a 24-a-second `TimelineView` each; not measured on the phone.
- **Kavita's catalogue:** E1 above; Android also fails the sync when a page repeats ids.
- **Undo after Remove download and the connection:** the Swift asks the source's reachability before it queues
  (`AppRemoteDownloadController.swift:238`) and says "Can't reach"; whether that also covers the device being offline
  with the server last seen online is not checked.
- **Undo for a series with one issue already queued:** the Swift filters with `notYetDownloading(copies)` before one
  batch; probably covered, no test names this case.
- **A removed journal entry's events and sessions can come back during a pull:** likely real.
  `JournalCacheMerge.swift:55` protects the entry removed during the pull, but events and sessions are protected only
  when dirty or local.
- **A finished server check can publish Offline after a sync marked the source Online:** not looked at.

**Open:** R5 (postponed, see above); a next build with R13 and the sync fix needs the owner's word, the walks, the app
tests of the changed screens (Downloads, the Library's Remove download) and a recording of a sync; sync options 2 to 4;
R6 needs a try on the phone and E1 needs to know whether the owner's Kavita caps or pages the series answer; the visual
fixes that need taps were never seen on a simulator.
