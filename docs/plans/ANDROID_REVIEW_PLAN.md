# Android review after 0.57.0

Started on 27 December 2026, on the owner's word: a review of the Android app for performance, races, errors, visual
inconsistencies and refactor candidates. Phase 1 (this list) changes no code. Phase 2 fixes only what the owner chooses.

## Where this stands

**28 December 2026, night: round 4, the cheaper Journal light and the fix round of the review before the version are merged into local `main`; the check before the version passed (58 app tests, 16 walks). Nothing is pushed or released.** Before that, 28 December 2026, evening: the owner resumed fixes ("Do all A, B, C, D"). Round 4 is on the review's branch, not in `main`, not released: see "Round 4" at the end of the Phase 2 log.** Before that: the owner paused review fixes after 0.59.0. Rounds 1 and 2 shipped in 0.58.0.
Round 3 shipped six pieces and the queue limit in 0.59.0. The pre-version check passed (24 app tests,
16 walks). The [tablet polish](ANDROID_POLISH_PLAN.md) followed in 0.60.0 and passed its own check.

- When the owner resumes fixes, redo sign-in (R5a, R14, R15). Piece 15 stayed out. Check the four candidates
  from the iPhone's pre-version review at the end of the Phase 2 log. Older checks are under [Carried over](#carried-over).
- On the tablet, measure P1, P3–6 and P8–9 with `LibraryPerf`. The rest of P2, G-B and the design choices
  in “What I suggest” wait for the owner.
- The owner answered R7 and the question about unsent progress and ratings in R5b. See the iPhone
  session's two decisions below. Neither change is built on Android. What else to keep across accounts is still open.

The tables record the original findings. The Phase 2 log says what shipped.

- Read from local `main` at `4903bc01` (0.57.0 plus docs).
- Seven Codex readers (gpt-6.3-astra, read only), one per area: the Library screen; covers and derived state; sync, sources
  and network; downloads, progress and the database; the readers; Lists, Journal, Settings, updater and navigation; the kit
  and the app shell. Three Opus readers: races and lifecycle, the hottest performance paths, and the visual pass on the PC
  emulator.
- Their reports are in `/tmp/yabai-android-review/reports/` on the Mac (local, gone after a restart). This file holds
  what counts.
- Phase 1 measured nothing. Its costs came from reading the code. A performance fix still needs its proof (a count in a JVM
  test, or `LibraryPerf` on the tablet) before it is merged.

**How to read the tables.** "Seen by": C = a Codex reader, O = an Opus reader; two or more independent readers put a finding
higher. **✔ = the orchestrator read the code and it holds.** Without ✔ the finding is one or two readers' word with file
and line, and is checked before anyone fixes it. Size: S under 50 lines, M one class or screen, L several modules.
Paths are shortened: `app/…` is `app/src/main/java/com/example/unifiedreader/`.

**Not reported again:** what `ANDROID_POLISH_PLAN.md` lists as fixed or left on purpose, the three movements on trial,
[the October review](../archive/APP_REVIEW.md)'s settled items, and `CODE_PRACTICES_PLAN.md` steps 1 to 5. Two items below extend an open step and say so.

## The six loading faults from the polish plan

| # | Fault | Verdict |
|---|---|---|
| 1 | Cover clean-up after a sync on the main thread | **Confirmed ✔, with a correction.** Quadratic in the covers asked for in this process, not in the whole catalog. P6 (done, see round 1, piece 3, 0.58.0). |
| 2 | A file check per remote book at every catalog update | **Confirmed ✔, and wider.** Also after every finished download, every return from the reader and every resume. It runs on IO, not on the main thread. P5 (done, see round 2, piece 9, 0.58.0). |
| 3 | Settings counts all tags at every opening | **Confirmed ✔, small.** It runs off the main thread; the result is thrown away when Settings closes. See P19. |
| 4 | Search from Lists on a phone | **Confirmed ✔.** The dock's Search always switches to the Library first. V1 (done, see round 1, piece 5, 0.58.0). |
| 5 | The Journal's cards do not stack | **Confirmed from the code:** month navigation replaces one overview; there is no deck. V2 stays open. The light and hourly bars shipped in 0.60.0. The two-column deck needs a mockup. |
| 6 | A replaced Kavita cover is never fetched again | **Confirmed.** The file name has no revision; a sync clears only memory. See E10. |

## 1 · Performance

Ranked by what the owner would feel on the tablet with a large library.

| # | What | Where | Why it matters | Seen by | Sure | Size |
|---|---|---|---|---|---|---|
| P1 | **Covers of one server download one at a time.** The download and the thumbnail run inside a lock that covers the whole cover folder; the "four at a time" limit has no effect, and covers already on disk queue behind the network too. | `RemoteCoverCacheResolver.kt:118-173`, `PersistentRemoteCoverStore.kt:100-105,231-233`, `RemoteCoverController.kt:59,174-176` | A cold grid fills card by card. | C, O ✔ | High | S-M: lock per file |
| P2 | **The Library is recomputed on the main thread first.** Grimmory and Local: at every change. Kavita: at every sort, filter, search and download mark. A new filter runs 14 passes over the list for the facets; the full compute then repeats most of it off the main thread. | `app/…/AppLibraryStateRecomputeCoordinator.kt:205-216`, `LibraryDerivedStateComputer.kt:68-135,237-261`, `core/model/…/LibraryFilters.kt:257-330` | A tap on Sort or a filter, or a finished download, freezes the screen it should answer. | C, C, O ✔ | High | M-L |
| P3 | **Every catalog snapshot does about a dozen whole-catalog passes on the main thread, also when the books did not change.** The snapshot flow also fires for settings (a theme change) and three start-up flags; it builds a new list each time, so the recompute starts again. | `app/…/ObserveAppCatalogSnapshotsUseCase.kt:23-62`, `AppCatalogStateCoordinator.kt:66-161`, `AppLibraryStateAssembler.kt:92-105`, `RemoteItemLocalStateCache.kt:132-143` | A hitch at the first frame and at the end of every sync. | C, O | High | M |
| P4 | **Every loaded page rebuilds the selection lists while nothing is being selected.** The screen filters its window, the scaffold merges it with the whole view and builds id sets. Last read and Date added keep every loaded page. | `feature/library/…/LibraryScreen.kt:344-357`, `app/…/UnifiedReaderScaffold.kt:204-236` | Stutters that grow the further you scroll (about N²/60 over a full scroll). | C, C, O ✔ | High | S: only while selecting |
| P5 | **Every remote book's file is checked one by one** (fault 2): at every catalog snapshot, every finished download, every return from the reader, every resume. Ten finished downloads in a 20,000-book library are 200,000 file checks. | `source/core/…/RemoteDocumentDownloadRepository.kt:30-39,79-85`, `app/…/AppLibraryStateAssembler.kt:56-68`, `AppCatalogStateCoordinator.kt:155-160`, `AppViewModel.kt:1001-1010` | Download marks settle late; the disk is busy while covers and books load. | C×4, O ✔ | High | S: list the folder once, add one id after a download. L: a kept index |
| P6 | **Cover clean-up after a sync is quadratic, on the main thread** (fault 1). One registry scan per book; Kavita's full sync does it after every success, changed or not. | `app/…/RemoteCoverController.kt:279-316`, `feature/library-covers/…/VisibleLibraryCoverRegistry.kt:79-87` | A freeze at the end of a sync after long browsing. | C×2, O ✔ | High | S: remove a set in one pass |
| P7 | **Kavita's fast refresh asks the server for metadata of every series,** before it knows what changed: 3,000 series are 3,000 requests each time the 15-minute refresh is due. A failed metadata request also changes the fingerprint and causes a needless refresh of that series. | `source/kavita/…/KavitaCatalogSyncService.kt:234-262`, `KavitaSeriesMetadataFetch.kt:20-43` | A slow "quick" sync, network and battery. | C ✔ | High | M |
| P8 | **Search rescans the whole source for every letter,** with no pause and no way to stop the scan of the letter before; about 20 strings are normalised per book each time. Opening the empty panel sorts every recently read title to show six. | `app/…/LibrarySearchPanelHost.kt:73-125`, `feature/library/…/LibrarySearchPanel.kt:88,143-169`, `core/model/…/LibraryFilters.kt:148-175` | Results trail the typing. | C, O | High | M |
| P9 | **A cover lookup does file checks during composition,** for every card without a picture yet; before the index is warm it tries three names. | `app/…/RemoteCoverController.kt:72-86,121-158`, `PersistentRemoteCoverStore.kt:34-88` | Part of the hitch when a new row scrolls in, worst right after start. | C, O | High | S-M |
| P10 | **While you read, each saved page makes the main thread walk the catalog.** The pending-upload observer rebuilds its keys and scans the catalog before its 1.5 s pause, and the Journal's write state is mapped and sorted twice on the main thread by two collectors. | `app/…/AppPendingProgressFlushCoordinator.kt:47-125`, `AppViewModel.kt:956-966,1013-1018`, `JournalStore.kt:60-70` | Small stalls while turning pages in a large library. | C×3 ✔ | High | M-L |
| P11 | **The download queue is decoded whole on the main thread at every change,** Downloads open or not, and the worker reads and decodes the whole batch again for every file (quadratic in the batch). | `feature/downloads/…/DownloadQueueStore.kt:61-62`, `RemoteDownloadWorkerRunner.kt:59-81`, `app/…/AppViewModel.kt:989-1010` | A large batch slows browsing for as long as it runs. | C×2 ✔ | High | M-L |
| P12 | **"Select all → Download" expands on the main thread:** two queries per series, then the whole issue list is filtered once per series. | `app/…/AppRemoteDownloadController.kt:71-77`, `feature/downloads/…/RemoteDownloadQueueController.kt:107-129` | The app can freeze before the first download starts. | C×2 ✔ | High | M-L |
| P13 | **One changed book rewrites its whole library's grid tables;** the roots table has no index for that deletion, and none for the paged sorts, so each page sorts the source again. | `core/database/…/RemoteCatalogDao.kt:157-221,405-429,459-498`, `Entities.kt:179-184` | A small sync ends like a full one; late pages and letter jumps arrive late. | C×2, O ✔ (indexes) | High for the schema, medium for the effect | M, with a migration |
| P14 | **The first import of progress copies the whole map once per book** and starts one database write per book (20,000 positions: about 200 million entry copies, 40,000 writes). Marking many books read does the same on the main thread. | `app/…/RoomReaderSessionStore.kt:132-149`, `data/repository/…/RemoteCatalogSyncSupport.kt:170-197` | A slow first sync and a slow bulk "mark read". | C×2 ✔ | High | L |
| P15 | **Cold start:** the catalog is read and mapped twice (✔ `RemoteCatalogRepositories.kt:177-212`, S); the early pile is computed on the main thread (`AppLibraryStateRecomputeCoordinator.kt:81-90`, M); several preference files and the stored credentials are read and decrypted on the starting thread (M-L, effect unmeasured). | see left | A later first frame. | C×3, O | High for the calls, medium for the effect | S to L |
| P16 | **Journal: opening it and changing the month compute the whole period on the main thread,** and the cards compute their models a second time. | `feature/journal/…/JournalStatsContent.kt:66-80`, `JournalPage.kt:31-48`, `JournalStateComputer.kt:19-56` | Journal opens late with a long history. | C | High | M |
| P17 | **Lists.** (a) A cold opening computes Finished, Stalled, smart lists and server shelves in composition (`AppListsCatalogData.kt:50-74`, M). (b) Add to list checks membership by scanning each list per book ✔ (`AddToListSheet.kt:104-116`, `UserListModels.kt:119`, M). (c) The editor composes every row and asks for every cover at once ✔ (`UserListEditor.kt:158,201`, M). (d) Saving a list rebuilds a set once per book ✔ (`UserListDao.kt:70`, S). (e) List search sorts all matches per letter (M). (f) Reordering a Kavita list fetches and rewrites the whole list once per moved book (L). (g) The smart-list preview filters and sorts the whole library on the main thread (M). | see left | Long lists and large selections get slow. | C×2 | High | S to L |
| P18 | **Filters.** Searching inside a filter sorts the whole vocabulary again for every letter ✔ (`LibraryFilterFacetPage.kt:56-70`, M). Changing sort, filters or display writes a second copy of the preferences with a blocking commit on the main thread (`LibraryBrowsePreferencesStore.kt:90-211`, M). | see left | Typing an author's name lags. | C | High | M |
| P19 | **Settings.** Tags are counted again at every opening (fault 3, off the main thread, ✔ `app/…/AppLibraryTags.kt:96-114`, M). The hub formats the whole pending-upload queue in composition though it shows one line (`UnifiedReaderScaffold.kt:832-906`, M). | see left | Small; grows after long offline reading. | C×3 | High | M |
| P20 | **Small, high in the tree.** (a) Every state change scans the whole catalog for a reader that is not open ✔ (`app/…/AppUiState.kt:169-172`, `UnifiedReaderRoute.kt:168`, S). (b) Fixed themes still build the wallpaper colour scheme and drop it ✔ (`ui/theme/UnifiedReaderTheme.kt:509`, S). (c) Each comic pile card reads the whole app state ✔ (`AppViewModel.kt:340-345`, S). (d) The card's action context is rebuilt at every pass (`LibraryScreen.kt:290-307`, S, medium). (e) A paged grid builds an alphabet it never shows ✔ (`LibraryScreen.kt:311-317`, S). (f) Downloads looks each row's book up by scanning the catalog at every byte sample (`UnifiedReaderScaffold.kt:768-779`, S), and the toolbar badge walks the whole history (M). (g) The cold-start order maps every id to keep 240 (S). | see left | Each is small; together they are the background noise of every update. | C×3, O | High (d: medium) | S each |
| P21 | **Covers and memory.** (a) The default grid size decodes about four times the pixels it draws ✔ (`LibraryCoverImageRequests.kt:45-77`: 720x1080 for a 360x540 cell on the tablet, S; effect to be judged on the tablet). (b) A very tall or wide cover is decoded almost whole for a small thumbnail ✔ (`LibraryCoverThumbnailGenerator.kt:31-57`, S). (c) The cover registry and the aspect-ratio map only grow, and every scroll stop walks the registry (S-L). (d) Preload starts five jobs per book up front and reports each cover to the UI (M). (e) Early download marks rescan the window's members once per series (`RemoteDownloadActionAvailability.kt:15-55`, S, C×2). (f) Local covers scan the cover folder at every import and removal (M). | see left | Fewer covers fit in memory; a long session keeps more and more. | C×2, O | High | S to L |
| P22 | **Readers.** (a) Comic mode and direction each walk the whole catalog on the main thread at every change of a reading session ✔ (`AppComicReadingDirectionController.kt:42-60` and its twin, L). (b) Page cache keys ask the document provider during composition and page turns (L). (c) Every preview written lists and sorts the whole preview folder ✔ (`PersistentComicPagePreviewStore.kt:54-66`, M). (d) Preview version maps grow across books and copy themselves at every update (L). (e) Remote prefetch builds every page's description to ask for a few (S). (f) Back and backgrounding delete archive caches on the main thread and can wait for a running extraction (M; extends the [October review](../archive/APP_REVIEW.md)'s RAR item). (g) EPUB curl draws two full-screen bitmaps on the main thread per turn (M). (h) PDF opens the document again for every page and thumbnail (M). (i) Spread planning rebuilds the whole book as metadata arrives (M). | see left | Page turns and the page picker in long books. | C | High | S to L |
| P23 | **Sync, on the network.** (a) A full Kavita sync is two requests per series in a serial chain and rewrites the catalog even if nothing changed (L). (b) Grimmory exports the whole review notebook again for each waiting rating (M). (c) Grimmory repeats its enrichment requests every refresh and can replace a description with none (M). (d) The journal merge compares every local session with every incoming one inside the write transaction ✔ (`JournalDao.kt:136-145`, M). | see left | Long syncs; other writes wait. | C×2 | High | M to L |

## 2 · Races and lifecycle faults

Ranked by what the user can lose.

| # | What | Where | Why it matters | Seen by | Sure | Size |
|---|---|---|---|---|---|---|
| R1 | **A book that leaves the catalog and comes back no longer saves progress until the app restarts.** Removal marks its id as gone; only a local import ever clears that mark. | `app/…/RoomReaderSessionStore.kt:132-140,293-328`, `AppModule.kt:373`, `data/repository/…/RemoteCatalogSyncSupport.kt:199-220` | Every page read in that book is dropped, silently. | C×2, O ✔ | High | S |
| R2 | **A full Kavita sync clears the positions of removed books before the new catalog is committed.** If the commit fails or the sync is cancelled, the old books stay and their positions, also unsent ones, are gone. | `data/repository/…/RemoteCatalogSyncSupport.kt:77-92`, `KavitaCatalogSyncService.kt:162-180` | Lost reading positions after a failed sync. | C×2 ✔ | High | M-L |
| R3 | **A rating or review edited while its upload runs is marked sent,** then replaced by the server's older text at the next pull. The settle is by book id only; progress already guards against this. | `core/database/…/JournalDao.kt:114-118`, `GrimmoryJournalSyncSupport.kt:237-294`, `KavitaJournalSyncSupport.kt:168-223` | The newer review or rating is lost. | C×2, O ✔ | High | S-M |
| R4 | **A short loss of the server leaves a running download at "Waiting".** The new schedule is ignored while the old worker lives; the old worker then sees "paused" and ends. | `feature/downloads/…/RemoteDownloadWorkerRunner.kt:59-63,94-104`, `app/…/RemoteDownloadQueueWorkSupport.kt:26` | A batch stops after one file though the server is back. | C, O ✔ | High | S |
| R5 | **After a change of server or account:** (a) a request that began before the sign-in writes the old address onto the new account, so the new token goes to the old server ✔ (`RemoteServerAddressFailover.kt:69-72`, S); Grimmory's progress push can restore the whole old account. (b) Unsent progress, downloads and descriptions of the old server are used for the new one, because a book's id holds no server (`core/model/…/DomainModels.kt:118-124`, M-L). | see left | A wrong server, a wrong book's position. (b) Unsent progress and ratings decided, see “Two decisions” below. | C, O ✔ (a) | High | S (a), M-L (b) |
| R6 | **Two downloads of one file.** Kavita's download repository is not a singleton, so the reader and the download worker each have their own lock and write the same temporary file ✔. Grimmory has one lock per server, so opening a book waits for another book's whole download. | `source/kavita/…/KavitaContentRepository.kt:12`, `KavitaSourceModule.kt:54-57`, `source/core/…/RemoteDocumentDownloadRepository.kt:24,58-71` | A broken download, or "opening" that hangs. | C, O, O ✔ | High | S: singleton and a lock per book |
| R7 | **"Remove download" deletes the file only when its Undo message goes away.** Ask for the book again meanwhile and the app says "already on this device", then deletes it; open it and the file goes under the reader; close the app and it is never deleted. A message that is leaving can still run its Undo (medium). | `app/…/AppRemoteDownloadController.kt:179-211`, `AppToasts.kt:38-48`, `core/ui-components/…/AppToast.kt:118-134` | A book believed to be on the device is gone when offline. | O, C ✔ | High | Original options superseded, see R7 under “Two decisions” |
| R8 | **Cancelling a cover preload leaves Settings at "Cancelling" for good.** The branch that should finish it can never run. | `app/…/AppCoverPreloadController.kt:79-97,162,204-242` | No preload for that server until the app restarts. | C, O ✔ | High | S |
| R9 | **Reading direction and reader mode set for one comic can be erased at start.** The clean-up runs against empty preferences before the real ones have loaded and removes "redundant" choices. | `feature/reader-preferences/…/ComicReadingDirectionPreferencesStore.kt:47-63`, `app/…/AppComicReadingDirectionController.kt:42-71` and the mode twins | A manga set to left-to-right flips back. | C ✔ | High | M-L |
| R10 | **Quick switching between two servers can show the other server's books.** Going A → B → A before B's recompute ends copies B's presentation under A. | `app/…/AppLibraryStateRecomputeCoordinator.kt:116-169`, `AppLibraryRetainedPresentations.kt:40-65` | The chosen server and the books shown disagree. | C (✔ read, consistent) | High by the reader, not reproduced | M |
| R11 | **Cancelled and running recomputes share caches without a lock,** used from the main thread and a background thread at once. | `feature/library/…/LibraryDerivedStateComputer.kt:18-46,216-260`, `LibraryShelvesStateComputer.kt:17-41` | Stale filters or shelves after quick changes; an unsafe map. | C×2, O | High for the access, medium for how often | L |
| R12 | **A finished download can replace a newer catalog's check of what is on the device** with the older list. | `app/…/AppViewModel.kt:989-1009`, `AppCatalogStateCoordinator.kt:134-160,180-234` | Wrong "on this device" marks after a sync. | C | High for the order | M |
| R13 | **A sync and the background upload can send the same reading session or first review twice** (no shared lock for the journal). | `GrimmoryCatalogSyncUploads.kt:70-84`, `RemoteArtifactSync.kt:67-90` | Doubled reading time or a duplicate note, if the server keeps both. | C, O | Medium | S-M |
| R14 | **A server check that is cancelled leaves the server at "Checking";** an older check can overwrite a newer result. | `app/…/RemoteSourceConnectivityStartupCoordinator.kt:46-95` | Remote books don't open and downloads wait until a manual retry. | C, O | Medium-high | S-M |
| R15 | **Saving a session is not atomic:** a renewal and an address change can overwrite each other, and a cancel between disk and memory splits them. Grimmory keeps renewed tokens in memory until the sync ends. | `data/repository/…/EncryptedSourceSessionStore.kt:24-46`, `GrimmoryCatalogSyncService.kt:144-169` | An extra sign-in, if the server rotates tokens. | C, O | Medium | S-M |
| R16 | **Back during "Read next" or at the end of a book can still open a reader or an old Finished screen.** | `app/…/AppReaderCoordinator.kt:300-324,434-449` | A reader appears after leaving. | C, O ✔ | High for the path, low for how often | S |
| R17 | **Journal writes.** A rating tap, leaving the review field and closing the sheet each start their own save; an older one can land last, and a late save can bring back a deleted entry. Progress events can arrive out of order and turn a finish back into "started". | `app/…/AppViewModel.kt:754-772`, `JournalRecordingAdapters.kt:37-116`, `JournalStore.kt:127-159` | The latest rating or review is replaced by an earlier one. | C×2 | High for the race, medium for how often | M |
| R18 | **Lists.** Replacing one issue by another of the same series in Want to read can remove the whole series on Kavita (`AppListLibraryModes.kt:139-176`, M). A list refresh can overwrite an edit the server already accepted (`ServerShelves.kt:163-295`, M). Two quick tag choices can be saved in the wrong order (`AppLibraryTags.kt:54-68`, M). | see left | An edit quietly undone. | C×2 | High | M each |
| R19 | **Downloads.** Retry and "Clear history" can act on the same row, so a retried download disappears (M). The comic archive's entry cache can publish old names after it was invalidated ✔ (`DownloadedRemoteComicEntryCacheCoordinator.kt:37-48`, S). A download's progress pull can overwrite a newer position that was not yet loaded from disk (M, medium). | see left | A vanished retry; wrong pages after a replaced archive. | C | High / medium | S to M |
| R20 | **Readers.** EPUB opening copies the book over the same file each time, with no lock, so two quick openings overlap ✔ (`ImportedEpubFile.kt:12-25`, M). Continuous EPUB loses the last scroll on a quick exit (M). A cancelled comic prefetch removes its replacement from tracking ✔ (`ComicPagePrefetchJobs.kt:40-51`, S). A preview tile frees its slot while its work still runs, so fast scrolling starts more loads than allowed (L). A Readium publication opened just before a cancel is never closed (M, medium). | see left | A book that fails to open; a lost place; extra load. | C | High | S to L |
| R21 | **Updater.** Cancel and start again can delete the new file (S). A background check that ends during a download replaces its state: the transfer goes on without progress or Cancel (S). | `feature/updates/…/AppUpdateController.kt:154-232,310-355` | A stuck or failed update. | C ✔ (second) | High | S each |
| R22 | **Smaller, in the Library.** Show All sets filters aside in memory that a rotation loses (M). After a server change the pile can briefly show the old server's reading-order card with a working Read (S, medium). Book results and tag suggestions can belong to different queries (M). The Library still counts as visible behind "Add a server", so a refresh or an update offer can appear over the form (S). | `app/…/LibrarySearchPanelHost.kt`, `AppHomeReadingOrder.kt:25-45`, `UnifiedReaderRoute.kt:165-166` | Short wrong states. | C×2 | High / medium | S to M |

## 3 · Errors

| # | What | Where | Why it matters | Seen by | Sure | Size |
|---|---|---|---|---|---|---|
| E1 | **A failed Journal save or delete is not caught** and can end the app; deleting a book's journal is three separate writes. | `app/…/AppViewModel.kt:754-772`, `feature/journal/…/JournalStore.kt:127-159` | A crash while closing the review sheet; a half-deleted journal. | C ✔ | High | M |
| E2 | **Other uncaught failures in background work.** The deferred cover extraction after a download ✔ (`app/…/DownloadedRemoteCoverCacheBackfillSideEffect.kt:68-86`, S). The cache write after a successful sign-in (`RemoteSourceConnectionController.kt:184-241`, S). The updater's start ✔ (`AppUpdateController.kt:65-75`, S; it also refuses a second start). A failed preview-cache write in the comic reader (`PersistentComicPagePreviewStore.kt:24-43`, S). DeepL key checking (M). | see left | An optional job can end the app. | C×4 | High | S each |
| E3 | **Kavita: one page of 10,000 series is taken as the whole catalog,** the recently updated list and the reading history too. If the server returns fewer, the rest counts as removed. | `data/kavita/…/KavitaApi.kt:345-385,588-601` | Books and positions removed on a very large or capped server. | C ✔ (client side) | Medium: the server's paging is not checked | M |
| E4 | **"Keep the next 3 downloaded" fails silently** when the lists mix servers or one book is already downloading: the whole batch is refused and the books are marked as asked. | `app/…/AppListDownloads.kt:25-42`, `feature/downloads/…/RemoteDownloadQueueController.kt:136-174` | You leave for offline and the books are not there. | C ✔ | High | M |
| E5 | **Downloads history shows a deleted file as "Available offline"** with a Read button that does nothing. | `feature/downloads/…/DownloadsSheet.kt:98-105,201-220` | A wrong promise and a dead button. | C | High | M |
| E6 | **Local imports: a book's id is a 32-bit hash of its address.** Two files with the same hash: the second replaces the first, with its progress. | `app/…/LocalDocumentImportProbe.kt:192` | Rare, but a book disappears. | C ✔ | High | M |
| E7 | **After a restart with a local PDF or EPUB open, the reader can say the file is gone,** because it asks before the imports are loaded (comics wait). A PDF opened through "Read next" returns to page one after rotation ✔ (`PdfReaderPosition.kt:33-42`). | `app/…/AppReaderModule.kt:59-93`, `LocalDocumentRepository.kt:76-82` | A false "deleted"; a lost place. | C | High | S each |
| E8 | **A failed page load looks like an empty library** ("No books yet", "Sync now"); a failed next page has no retry. The sort menu offers Pages or Issues only if a loaded page happens to have them. | `feature/library/…/LibraryScreen.kt:308-341,768-811`, `LibraryEmptyState.kt:44-105` | Looks like lost books; a sort you may never find. | C | High | M, S |
| E9 | **Kavita: a failed upload at the end restarts the whole sync on the backup address** and reports failure though the catalog was saved. Grimmory already separates the two. | `source/kavita/…/KavitaCatalogSyncService.kt:129-217` | A sync twice as long, then "failed". | C | High | M |
| E10 | **Covers.** A Kavita cover replaced under the same address is never fetched again (fault 6; M-L, also on the iPhone). A Grimmory cover change renames the downloaded book's file, so the book looks not downloaded (`GrimmoryCacheHelpers.kt:5-13`, M). A damaged cover file stays a "hit" for good (M). An offline preload reports success and empties the retry list (S). | `source/core/…/RemoteCacheNames.kt:46-78`, `RemoteCoverCacheResolver.kt:92-104`, `app/…/AppCoverPreloadController.kt:188-202` | Old or missing covers; a download that seems lost. | C×3, O | High | S to L |
| E11 | **A smart list's preview is narrowed by the Library's last search,** which is not part of the rule: the count shown differs from the saved list. | `app/…/AppListLibraryModes.kt:47-74,123-131` | The preview lies. | C | High | M |
| E12 | **Lists and Journal.** Finishing a changed reading order of the same length is ignored ✔ (`FinishedLists.kt:65-66` compares only the count, S). Stalled and "in the last N days" rules do not move with time alone (M). Journal's finished-list covers can stay old after a catalog update (S). Journal shows "Your first page awaits" while an existing history loads (S). A CBL with a repeated issue reports all imported but saves fewer (M). | see left | Small wrong states. | C | High | S to M |
| E13 | **Updater.** A withdrawn release comes back as "Available" after a restart ✔ (`AppUpdateController.kt:336` keeps the old one, S). Installer answers are lost if the app is restarted meanwhile (M). | see left | An offer that cannot be installed. | C | High | S, M |
| E14 | **Readers, smaller.** Translation stays unavailable for the whole run after one failed start, DeepL too (M). EPUB chapters in one file always mark the last entry of the contents (M). A new Kavita review cannot be removed before the next pull (S). | `feature/translation/…/TranslationService.kt:19-37`, `EpubTableOfContentsModel.kt:53-156`, `KavitaJournalSyncSupport.kt:183-290` | A missing card; a wrong chapter name; a review that returns. | C×2 | High | S to M |
| E15 | **Large saved state.** "Select all" and a long reading order are written whole into the activity's saved state; at about 20,000 ids that can exceed Android's limit when the app goes to the background. | `app/…/UnifiedReaderScaffold.kt:133-136`, `AppReaderListContextSaver.kt:19-45` | A crash on backgrounding with a huge selection. | C×2 | Medium: not measured | M |
| E16 | **Low or legacy.** A series with more issues than SQLite's parameter limit fails to queue, and a partial journal refresh can fail the same way (M, medium). An interrupted legacy reader migration discards the rest (M, old upgrades only). | `app/…/RemoteCatalogRepositories.kt:417-432`, `ReaderStateBootstrapper.kt:36-105` | Rare. | C×2 ✔ (first) | Medium | M |

**Extends `CODE_PRACTICES_PLAN.md` step 7 (open):** the Kavita API key is not only in request URLs. It is stored inside cover
addresses in catalog rows, grid roots, journal events and queued downloads, and an old key stays there after it is renewed
(`KavitaDtos.kt:603-629`, `DownloadEntryEntityMapper.kt:30-76`). Size L, with a migration.

## 4 · Visual inconsistencies

### From the code

| # | What | Where | Seen by | Sure | Size | Kind |
|---|---|---|---|---|---|---|
| V1 | **The phone dock's Search leaves Lists** and opens the Library's search (fault 4). Lists has its own search for list names and books in lists. | `app/…/LibraryDock.kt:40-43`, `UnifiedReaderScaffold.kt:426-435` | C×3, O ✔ | High | S | Fix |
| V2 | **Journal has no deck of month cards** (fault 5): changing the month replaces one overview. | `feature/journal/…/JournalStatsContent.kt:66-187`, `JournalLayout.kt:25-54` | C | High | M, after P16 | Design |
| V3 | **Tablet portrait is the phone's layout.** At 800 dp: the fold with a cover capped at 200 dp in a header up to 540 dp high, a dock 420 dp wide over the covers, exactly four columns of 176 dp, 193 dp kept for "Nothing in progress". From 840 dp the rail appears but the fold stays. | `core/ui-components/…/AppWindowSize.kt:22-53`, `feature/library/…/LibraryFoldMetrics.kt:122-229`, `LibraryViewport.kt:29-46` | C, O (emulator, below) | High | L | Design: its own pass, mockups first |
| V4 | **The grid has three row heights:** the first loading rows, a page that is still loading, and a real card. Rows can jump when a page arrives; more at large text. | `feature/library/…/LibraryGridPlaceholderCard.kt:30-59`, `LibraryCatalogCaption.kt:63-137` | C | High for the code, medium for what is seen | M | Fix |
| V5 | **Tiny cards:** the three dots stand about 5 dp lower on a book with a progress bar than on one without. | `feature/library/…/LibraryCatalogCaption.kt:123-131` | C | High | S | Fix |
| V6 | **A series' Read pill can keep a placeholder** while the same book has its cover elsewhere: the pill never asks for its cover. | `feature/library/…/LibraryReadPill.kt:68-72` | C | High, medium for how often | S | Fix |
| V7 | **The same book has a one-line 18 sp title in Lists and two lines in the Library.** | `feature/lists/…/UserListBookTile.kt:83-101` | C | High | M | Design |
| V8 | **A list of two or three books is drawn as overlapping jackets in Lists and as one jacket in Journal.** | `feature/lists/…/ListJackets.kt:20-53`, `core/ui-components/…/AppListCover.kt:19-52` | C | High | M | Kit |
| V9 | **High Contrast: the top bars are still see-through glass;** the dock, the reader's bars and sheets are solid. | `core/ui-components/…/AppTopBar.kt:89-102` | C | High for the code | S | Fix |
| V10 | **The last visible filter's checkbox cannot be unticked but looks active.** | `feature/settings/…/FilterChipsSettingsPage.kt:118-185`, `LoopChoiceControls.kt:49-69` | C | High | S | Kit |
| V11 | **Side sheets have four widths:** 400 in the rule and its test, 440 by default, 474 for Downloads, 540 for Journal, the book and Filters; margins are 16 where the system says 12. The rule test compares two constants and cannot see this. | `core/ui-components/…/AppSideSheet.kt:30-67`, `AppLayoutRuleTest.kt:22-25`, `docs/design/system/project/layout.md:87` | C | High | M | Design: name the widths, then fix the test |
| V12 | **Downloads: the ring shows the current file's percent, then the batch's,** so it runs to 100, drops to 10 and starts at 0. | `feature/downloads/…/DownloadsSheet.kt:292-339` | C | High | S | Fix |
| V13 | **A downloaded book's row changes when history is cleared:** 40 dp cover and two title lines before, 56 dp and one line after. | `feature/downloads/…/DownloadsSheet.kt:345-403`, `EmptyDownloads.kt:80-98` | C | High | S | Fix |
| V14 | **In a short wide window the page picker shows neither the dock's position nor its own footer.** | `feature/reader-core/…/ReaderControlsFrame.kt:44-70`, `ReaderPagesPanel.kt:51-79` | C | High | S | Fix |
| V15 | **Settings rows with a switch do not tell TalkBack whether they are on.** The kit's menu switch does it right. | `core/ui-components/…/AppSettingsList.kt:119-148`, `LoopToggle.kt:26-44` | C | High | M | Kit |

### Seen on the PC emulator

The 0.57.0 code as a debug build with the pretend Kavita (45 series, four cover colours, long titles), Paper and Graphite:
the tablet in landscape, the tablet upright (800 dp wide) and a phone's size (the tablet's image resized to 1080x2340, not a
phone image). 122 pictures in `output/captures/android-review/` (local, not in git), named device-orientation-theme-screen.
The emulator shows Android's 60 dp taskbar; the owner's tablet may not. **✔ = the orchestrator looked at the picture.**
Not walked: the other themes, High Contrast, large text, right to left, EPUB and PDF, Grimmory, Local with files, movement.

**The gap in the coloured card: two candidates. The owner says which.**

| | What | Picture | Cause | Size | Kind |
|---|---|---|---|---|---|
| G-A | **On an opened list (tablet landscape, both themes):** the outline of the sheet underneath shows through the coloured pane: a 28 dp corner arc beside the rail, a 1 px line along the top and one down the side. The polish plan has "a thin arc at the top left" as older and left; it is more than an arc. | `tablet-land-light-list-page.png`, `tablet-land-dark-list-page.png` (top left) | The list page paints its colour over the Lists sheet, whose own edge is drawn just outside the clip (`feature/library/…/LibraryPane.kt:77-84`, `core/ui-components/…/AppSheetHost.kt`) | S-M | Fix |
| G-B ✔ | **While any side sheet or menu is open:** the whole page steps back, so the coloured layer leaves a grey strip of 18 dp on top and about 58 dp on the right, and still touches the left edge. The clock's ground turns from the colour to grey. | `tablet-land-light-details.png`, `-filters`, `-downloads-item`, `-more-menu` | `SheetStepBack.kt` (`pageShrinkSide` 0.045, origin at the left), applied to the root at `app/…/UnifiedReaderRoute.kt:183`. It predates the back layer that "fills the window from edge to edge". | S | The owner's decision: keep the step back or not |

No gap was found on the Library at any of the four widths, or on Lists, Journal and Settings at rest, in both themes.

| # | What | Where, picture | Likely place | Sure | Size | Kind |
|---|---|---|---|---|---|---|
| S1 ✔ | **Journal and Settings are cut off in a hard line about 6 dp above the dock.** Library and Lists run behind the glass, as `layout.md` says. | Phone and upright tablet: `phone-light-journal`, `phone-light-settings-theme`, `tablet-port-light-journal` | Lists adds the dock's inset itself (`ListsBrowseRoute.kt:76`); Journal's and Settings' place not located | High | M | Fix |
| S2 | **"Back to top" sinks under the system bar:** 12 of its 48 dp show. | Tablet landscape: `tablet-land-light-library-scrolled` | `feature/library/…/LibraryGridOverlays.kt:130` adds the dock's inset but not the navigation bar's | High (less with a gesture bar) | S | Fix |
| S3 | **Four empty states, four designs:** Library (sans title, wide button with an arrow), Downloads (icon, serif title), Journal (colour card, small white pill), an empty list (left-aligned over faint ghost covers). | `tablet-land-light-empty`, `-downloads-empty`, `-journal-empty`, `-list-empty` | `LibraryEmptyState.kt`, `EmptyDownloads.kt:66`, `JournalEmpty.kt:30`; see K1 | High | M | Design |
| S4 | **The four top-level headings have four sizes and heights:** text box 35 / 44 / 50 / 66 dp for Library / Lists / Journal / Settings. Lists' heading starts 8 dp right of the gutter and of its own search field. "Settings" stands about 6 dp lower than the page name beside it. | Tablet landscape | `SettingsHub.kt:57`, `JournalHeader.kt:72`; Lists' not located | High for the numbers | S-M | The scale: design. The 8 dp: fix |
| S5 ✔ | **An opened list is built differently from an opened series:** covers with about 8 dp corners against about 2 dp elsewhere, the caption closer to the cover, no "…" per book. The tile's rounded clip cuts the "N" of "Next · …" and the cover's shadow, on the phone too. | `tablet-land-light-list-page` beside `-series` | `feature/lists/…/UserListBookTile.kt:78`; see V7 | High | S | Fix |
| S6 | **Lists' folders have a heavy shadow that goes upwards and stops in a hard line** 22 dp above the card, behind the group's name (Paper). | `tablet-land-light-lists`, `tablet-port-light-lists` | `FolderCast`, `core/ui-components/…/AppListFolder.kt:263` | High | S | Fix |
| S7 | **Loading jumps:** the skeleton rows leave no room for captions, so the second row starts about 73 dp higher than the real one. On the phone the empty skeleton also says "Nothing in progress. Open anything below to start". | `tablet-land-light-loading` beside `-library-noprogress`, `phone-light-loading` | `LibraryLoadingPlaceholders.kt:26-45`; the same fault as V4 | High | S | Fix |
| S8 | **A failed "Refresh library" says nothing:** with the server off, the sheet closes and no message came in six pictures over six seconds. | `tablet-land-light-options-after-offline` | Not located | Medium | S-M | Fix, after a second look |
| S9 | **Library options against the toolbar:** "Hide reading pane" has a book icon where the toolbar uses the pane icon; actions such as "Refresh library" carry a chevron, "Sync now" in Settings has none. | Tablet landscape | `LibraryTopBarControls.kt`, `LibraryOptionRows` | High / medium | S | Fix |
| S10 | **Command row colours (Paper):** the round buttons are peach, the Filter and Sort pair greyer; the pane button turns pale blue while the pane is hidden, a tint used nowhere else. | `tablet-land-light-library-strip` | Not located | Medium | S | Design |
| S11 | **Button shapes:** Back is a circle on series and settings pages and a bare arrow on a phone's list page; "⋯" has a circle in the Library and none on Lists; in landscape the 38 dp circles sit 5 dp inside the covers' edge. | `tablet-land-light-library-pane` and others | Not located | Medium | S | Fix |
| S12 | **Phone, empty library: two gutters:** the source's name and "⋯" at about 25 dp, the heading and Filter at 16. | `phone-light-local-empty` | Not located | High | S | Fix |
| S13 | **Upright tablet, comic: two pages side by side** with about 340 dp of black above and below; one page would fill the screen. "Auto" gives two pages from 700 dp of width, upright too. The comic's settings sheet covers the right page there; in landscape and on the phone the page shrinks to stay visible. | `tablet-port-light-reader-bars`, `-reader-settings` | `feature/reader-comics/…/ComicsReaderSpreadLayout.kt:53,453` | High | S, M | The spread rule: the owner's decision. The covered page: fix |
| S14 | **Smaller.** The strip says 50% over a bar filled to about a sixth (one counts the issue, the other the series; design). A series repeats itself: "Issue 1 - Arrival" over "Arrival" (may depend on the server's titles). Placeholder covers use the system's serif (`LibraryCoverPlaceholder.kt:211`), not the captions' face. "Download 3 issues?" dims the page much more than a sheet and its card is greyer. Journal: "Reading time" stands 16 dp lower than "By hour" in the same card, and a day says "1m" where the total says "12sec". Details: content inset 24 dp, its header 21; Filters opens 4 dp lower than Details. | various | see left | Medium to high | S each | Fix or design |

**Tablet upright, screen by screen (V3) ✔.** Library with books in progress: the colour takes 518 of 1280 dp; the front cover
is 200 dp and the pile about 460, so about 170 dp stay empty on each side; title and bar are phone-sized; below are four
columns of 176 dp, the second row under the dock. Nothing in progress: a slate block of 218 dp for two lines. Scrolled: the
small bar keeps its phone size at the left and the rest of the row is empty. A series of three issues leaves about 60% of
the page empty. An opened list: a coloured header of about 375 dp with a phone-sized Continue card at the left. Lists: two
columns, the best use of the width. Journal: full-width cards, works apart from S1. Settings: one column with rows 750 dp
wide, the chevron far from its words, no list and page side by side. Side sheets of 540 cover two thirds and fit.
A plain first step is S1 and S13; the Library, an opened list and Settings need mockups.

**Looked at and found consistent:** first launch and "Add a source", "Can't connect", sync progress, the dark clock on
"Your library is here", the room for two-line captions, Continue's fixed place, the full window's band behind the clock,
the Sort menu, the search panel, reader bars with strip and picker, the rail and its glass mark, the selection bar on the
list, the settings pages walked, and Graphite against Paper on every screen walked in both.

## 5 · Refactor and reuse candidates

Candidates only. None is started without the owner's choice, none rides inside a bug fix, and each changes no behaviour.
A new kit piece goes into `docs/design/system/` first.

### Logic written twice

| # | The places | The shared piece | What it saves | What it risks | Size |
|---|---|---|---|---|---|
| F1 | Comic reader mode and reading direction: two controllers, two normalisers, two stores with the same shape (`AppComicReaderModeController.kt`, `AppComicReadingDirectionController.kt` and their twins) | One typed reconciliation in `feature:reader-preferences` | Two copies of the code behind P22a and R9: fixed once | Stored keys and "explicit against inherited" must stay per setting | L |
| F2 | Kavita and Grimmory coordinators: form restore, success and failure results, password clearing, warnings (`AppKavitaCoordinator.kt`, `AppGrimmoryCoordinator.kt`) | Result builders and a session-saving adapter in `source:core` | Large repeated branches; one place for R5 and R15 | Could overwrite a token renewal | L |
| F3 | Both sync services' progress relay (channel, child collector, dispatcher switch) | A helper in `source:core` | Two copies of cancellation and ordering | The last progress step could be reordered | M-L |
| F4 | Cover folder and file-name rules, declared twice per source: for display and for the backfill after a download | One cover-storage descriptor per source | Four sets of declarations; a backfill can no longer write where the reader does not look | Any change of a legacy name strands files | M |
| F5 | EPUB and PDF resolve their document with the same chain (`AppReaderModule.kt:59-93`) | One document resolver that waits for local imports | Fixes E7 in one place | Local "missing" must stay different from remote "unavailable" | M |
| F6 | Start-up and running upload retries list waiting progress, entries and sessions separately | One extractor of waiting uploads | Start-up and running retries cannot disagree | The retry identity must stay as it is | S |
| F7 | The grid-table rebuild for a source and for a library (`RemoteCatalogDao.kt:389-429`) | One projection writer | The base for P13 | Mixing the two delete scopes | S |
| F8 | Lists: seven places sort a list's entries and find positions on their own | One ordered projection per list revision | Repeated sorts (P17); one meaning of "position" | Some need server ids or missing-book placeholders | M |
| F9 | Journal: the page decides which cards exist, then each card computes the same model again | One period presentation | Half of P16; a card and its contents cannot disagree | Computing drill-downs too early | M |
| F10 | Filters and Search each build the same cover index for the same source | One index per source and catalog revision | A repeated sort of the source | Keeping an index of a stale catalog | M |
| F11 | Next in series and the pile each find, group and sort the same series | One ordered series index per computation | Duplicate scans; pile and "next" cannot diverge | Different seed rules | M |
| F12 | Local import and downloaded-book backfill both extract a cover from EPUB and comic archives | One document-cover extractor | One place for malformed archives | Imported books already know their page order | M |
| F13 | Grid Extra large and Detail thumbnails are the same 960x1440 file, stored twice | One stored file for both | A fifth of all preload work and disk | Existing installs may have only one of them | M-L |

### UI that the kit has or should have

| # | The places | The kit piece | What it saves | What it risks | Size |
|---|---|---|---|---|---|
| K1 | Empty states: `AppEmptyState`, `LoopEmptyMessage`, Journal's own, the Library's, the search panel's "No matches" (three copies), Lists' empty panel | One empty state with illustrated, centred and inline forms | Two kit components for one role; three local copies | Journal's illustration; small messages turning into full pages | M-L |
| K2 | Checked rows in two menu families (`AppMenu`, `LoopMenu`) and their users | One selectable menu row | Two sets of selection drawing and semantics | The Sort menu's approved placement | M |
| K3 | Sheet section headings built by hand in Downloads and Journal; Search already uses `AppSheetLabel` | `AppSheetLabel` with a compact form and a count | Literal paddings in `DownloadsSheet.kt` (8 in the baseline) and `JournalSheet.kt` (5) | Row density in the queue | M |
| K4 | Three progress bars (`AppProgressBar`, `LoopReadingProgressBar`, `LoopProgress`); the updater uses two for one transfer | One determinate progress with thin, standard and marker forms | Duplicate clamping, right-to-left and semantics | The marker's look | M |
| K5 | Settings rows with a switch, repeated in five features | A switch row with one toggle and its state (fixes V15) | Five hand-made patterns | Little | M |
| K6 | Lists' two own "Done" buttons; Journal and the rule editor use `LoopPrimaryAction` | `LoopPrimaryAction` | Two local buttons | Footer geometry | S |
| K7 | Journal's finished-list row built by hand; Lists uses `AppListRow` | A history form of `AppListRow`, with the short-list jackets (fixes V8) | A duplicated row | Journal's rows are history and must get no edit commands | M |
| K8 | Downloads: two downloaded-book rows with different sizes | One downloads row over `AppBookRow` (fixes V13) | Duplicate cover requests | The queue row has failure icons and actions | S-M |
| K9 | Comic and PDF page docks: scrub preview, picker visibility, dock height, Finish placement, written twice | A page dock in `feature:reader-core` with a per-format position model | Two interaction implementations (fixes V14 once) | Spreads, right-to-left and webtoon positions differ | L |
| K10 | Grid loading: three different placeholders (V4) | One grid-card skeleton that measures like the real card | The row jumps | Little | M |
| K11 | Side-sheet widths as named roles in `tokens.json` and the kit (V11) | Named sizes and a rule test that reads the real defaults | Four unexplained widths | A new token group: the iPhone's orchestrator is told first | M |

## What I suggest

The suggestions before round 1. See the Phase 2 log for the owner's choices and the two answers on R5b and R7.

1. **A first round of small, safe fixes with a test each:** R1, R3, R4, R6, R8, R16, R21, E2, E4, P4, P6, P17d, P20a-c and e,
   V1. Almost all are S and none touches a design.
2. **Then the performance pieces that need a measurement on the tablet:** P1, P2, P3, P5, P8, P9, in that order, each with its
   count in a JVM test before and after, and a look at `LibraryPerf` on the tablet.
3. **Decisions only the owner can make:** which gap is meant, G-A or G-B, and whether the page keeps stepping back behind
   a sheet, V3 (tablet portrait, its own design pass), V2 (the Journal deck), S3, S4, S13, V7, V11.
   R5b (unsent progress) and R7 (how "Remove download" should behave) now have answers. See “Two decisions” below.
4. **Plain visual fixes that need no decision:** S1, S2, S5, S6, S7, S9, S12, G-A, V5, V6, V9, V12, V13.
5. **Refactors:** F1 before R9 and P22a would fix them once; K1, K3 and K5 are the kit pieces with the most copies.

## For the iPhone's orchestrator

To be sent when a fix is chosen, not before: R1, R2, R3, R5, E3 and E10 are in logic the iPhone port mirrors and may apply
there too. K11 would add a group to `tokens.json`.

## Phase 2 log

**27 December 2026, the owner's choice:** the small safe fixes (R1, R3, R4, R6, R8, R16, R21, E2 without DeepL, E4, P4, P6,
P17d, P20a-c and e, V1), of the performance pieces only P1 and P2, and the plain visual fixes (S1, S2, S5, S6, S7, S9, S12,
G-A, V5, V6, V9, V12, V13). Codex astra writes, two writers at a time, each piece on its own branch; the orchestrator reads
every diff and runs the tests; an Opus reader reviews the pieces with races and P1, P2.

Pieces, by files so that no two writers meet. Each is a branch `review-fix/<piece>`, merged into
`claude/magical-bose-f39566`. Every race and error fix has a unit test that was run against the old code and failed there
(R4 and E4 by reading: their tests need the new functions).

| Piece | Findings | State |
|---|---|---|
| 1 Progress and journal data | R1, R3, P17d | Fixed (`53571303`, `a8ea7a54`). Opus review found that an edit made during an upload lost the server's note id; fixed with a test. |
| 2 Downloads | R4, R6, E4, E2 (cover backfill) | Fixed (`148ae3f3`, `5618df47`). |
| 3 Covers | P1, P6, R8 | Fixed (`10efc842`). Opus review: no defect. Proof for P1: a test with two covers downloading at once. P6: one pass, shown in the code. |
| 4 Library state | P2 | **Half.** Filters are counted in one pass, not fourteen (`b8fd9261`), with a test against the per-panel results. The rest was written and thrown away: see below. |
| 5 Shell and Library screen | P4, P20a-c and e, V1, R16 | Fixed (`9f1af160`). `LoopNavigationTest.phoneTabsAndSearch` (an app test) was changed to the new Search rule and compiles; not run. |
| 6 Updater and small errors | R21, E2 (updater start, sign-in cache write, preview store) | Fixed (`c5a9b936`). |
| 7 Visual: Library | S2, S7, S9, S12, V5, V6, V9, G-A | Fixed (`98d225ac` merge), seen on the emulator. **G-A in part:** the lines along the top and the side are gone; the 28 dp corner arc just inside the pane's rounded corner beside the rail is still there (the sheet beneath shows at the corner's smoothed edge). (Done for the settled sheet, see round 2, piece 10.) |
| 8 Visual: Lists, Journal, Settings, Downloads | S1, S5, S6, V12, V13 | Fixed (`729cf67e`, `4d13db4a`), seen on the emulator. |

All unit tests, detekt, lint and the debug build passed on the PC over the eight together (27 December, after `4d13db4a`).
Nothing was measured on the tablet: P1, P4 and P6 are to be judged there with `LibraryPerf`.

**The look on the PC emulator (28 December 2026).** The debug build of the merged code with the pretend Kavita (60 series),
tablet landscape, tablet upright and a phone's size; pictures in `output/captures/android-review-after/` (local). Twelve of
the thirteen visual fixes hold; G-A in part (above). Nearby and working: the dock on Library and Lists, two long-presses
keep both books selected, the dock's Search on Lists opens Lists' own field, Back to top stands clear of the rail.
Old faults seen on the way, the same on the old build (first three done, see round 2, piece 10):

- **The selection bar has no ground when the Library's sheet has its handle** ("All comics" over the pile; phone and upright
  tablet): covers and captions show behind "Add to list", the download button and "⋯". Without the handle the list ends
  above the bar.
- **Tablet landscape: a message sits under the system bar** ("Downloading …" shows only its top edge).
- **Tablet landscape: the alphabet rail runs under the system bar;** Y and Z are hidden.
- Smaller: at Tiny, "3 issues" wraps and its badge is cut; Select all skips downloaded books though they show an empty
  circle; S8 again: a refresh with the server off said nothing.

**P2, what is left and why.** The writer moved every recompute off the main thread. The Opus review showed what the
owner would see: two quick filter taps lose the first (the sheet builds the next filters from the published state, which
now lags), a chip shows no reaction until the result lands, leaving the reader or Settings keeps the old screen up after
a theme change, an import or a sync, and a changed sort can reopen at an old scroll position. The quick compute on the
main thread is what answers a tap in the same frame today. Doing it properly means the controls answer at once from the
requested state while the books follow, which touches the coherence rule of `ARCHITECTURE_RULES.md`: the owner's decision,
size L. R11 (the computers' caches without a lock) is untouched.

**Seen by the writers and reviewers, not fixed (new, out of scope):** `KeepUploadsOnDeviceUseCase` settles journal entries by
id (harmless: the state it sets is the intended one). A new Kavita review gets no server id when it is settled, so clearing
it before the next pull leaves it on the server (E14, confirmed). The cover backfill and the thumbnail repair still take
the folder-wide cover lock, so they pause new cover downloads while they run. Manual selections that mix servers are still
refused. The alphabet rail still used the dock's inset alone (done, see round 2, piece 10).

**For the iPhone's orchestrator** (the writers' shallow look at the Swift): likely there too: R1, R3, P1, R8, part of R6
(a repository-wide download lock), E4, V1, R16, P2, E2 (sign-in cache write, preview write), S7, S9, V5, V12, V13. Likely
not: P6, P17d, R4, P4, P20. The note is sent when main has moved.

**From the iPhone review (its session's note, 27 December 2026).** Its list is `docs/plans/IOS_REVIEW_PLAN.md`. Confirmed in
the Swift too, so one decision can serve both apps: R1, R2, R3, R5 (a and b), R7, R9, R12 to R18, E3, E4, E5, E9, E10, P1.
Kavita's quick sync could delete the progress of a chapter that only moved to
another group (done, see round 3, piece 14). Other candidates to check in Kotlin: dragging an EPUB page's corner in curl saves the
next page before the turn is done; an import that finishes late opens its book over the one opened meanwhile, and a file
that cannot be read closes the reader in use; time spent waiting for an opening that fails counts as reading; a failed
removal of the DeepL key closes the dialog and leaves the key in use. (Already here: E14's chapter names, P7, P23a.)

### Round 2 (28 December 2026)

**The owner's choice:** finish the four visual leftovers of round 1, and the next performance pieces P3, P5, P8 and P9, each
with a count before and after. The rest of P2 waits for the owner.

| Piece | Findings | State |
|---|---|---|
| 9 Catalog snapshots | P3, P5 | Fixed (`9369a47f`). A snapshot whose books are the same objects (a theme, a setting, a server that became ready) keeps the list, its scopes and the download sets; the download check lists each server's folder once. Proof: `AppCatalogSnapshotWorkTest` counts the reads of the list (fails on the old code), `RemoteDocumentDownloadRepositoryTest` counts the folder reads (needs the new seam, so "before" is the old code: one or two `File` checks per book). Opus review: no blocking defect; see below. |
| 10 Leftovers | G-A's corner, the selection bar's ground, the alphabet rail, the message | Fixed (`c76023a6`). A pane no longer draws its paper and outline under itself; the fold's list is clipped at the selection bar; the rail and the message stand above the system bar. Emulator: see below. |
| 11 Search | P8 (and R22's mismatch of books and tags) | Fixed (`b600c066`). The panel keeps each book's normalised words and the tag counts per list, stops a scan when the next letter comes, and publishes books and tags together. Proof: `LibrarySearchIndexTest` (each field normalised once over several queries; results equal to the old order), `LibraryPanelSearchTest` (superseded scans stop). No debounce. The six recent titles are picked in one pass, still on the main thread: the writer had made them arrive a frame late, which the orchestrator took back. |
| 12 Cover lookup | P9 | Fixed (`54efe14e`). A card reads its cover from the list in memory, with no `File` check on the main thread; a miss goes to the usual request, which looks on the disk off the main thread, also offline. The folders are listed as the ViewModel is made. Proof: `RemoteCoverLookupTest` counts the file checks (0 on the main thread). **Taken out by the orchestrator:** the writer also held the launch screen until the listing was done; that changes the start and was not asked for. Without it a first grid that beats the listing shows its covers a moment later. |

All unit tests, detekt, lint, the debug build and the app tests' compile passed on the PC over the four together (28 December).
`LoopCatalogTest` was adapted to the search change (done, see “App tests and walks” before 0.59.0).

**The look on the PC emulator (28 December 2026, one Opus pass, phone and tablet landscape, pretend Kavita).** Pictures in
`output/captures/android-review-round2/` (local). All four leftovers hold on the settled screens: Filters, Downloads and an
opened list have one clean corner in light and Graphite; the phone's selection bar has its ground in the fold and in the
plain grid; the alphabet ends above the dock and the taskbar and Z can be tapped; a message stands above both.
**One thing left:** while a list is opening on the tablet the old corner still shows, a strip of paper between the rail and
the coloured pane that narrows to nothing, with a faint arc, gone when the page lands. It is drawn on purpose during the
flight (the drawer under it is still visible then, `ListFlightStage`); taking it out changes the movement, so it is the
owner's to look at. Seen in passing, not looked into: on the phone a message covers the alphabet's last letters while it
shows; "Mark finished" on a selected series showed no message with the pretend server.

**Left from the Opus review of piece 9, on purpose:** a snapshot that is reused carries the download sets it was built with,
which is only stale if an import lands while a settings snapshot is on its way; and a download that completes while the same
book is being deleted can put it back into the cache until the next scan. Both are narrow and repair themselves on the next
snapshot with new books.

**To judge on the tablet with `LibraryPerf`:** P1, P4, P6 (round 1), P3, P5, P8, P9 (round 2). The emulator says nothing
about speed.

**For the iPhone's orchestrator, round 2:** P3 is likely the same in the Swift (every settings snapshot rebuilds the
catalog); P8: the Swift has a search index, its recent titles still sort the whole list; P9: warm hits are in memory, a cold
lookup can still touch the disk. Interfaces that changed: `RemoteCoverDataSource.indexedCover` and
`warmCacheIndexes(onIndexed)`, `RemoteDocumentDownloadRepository`'s `RemoteDocumentFiles`, `LibrarySearchIndex` in
`core:model`, `LibraryPanelSearch` in `feature:library`; `LibrarySearchPanelController` has its own file in `app`.

**Released as 0.58.0 (28 December 2026), on the owner's word, without the pre-version check:** no fresh Codex review, no app
tests, no server walks. Unit tests, detekt, lint and the emulator look above covered that release. The owner was to
try it on the devices. The check fell due before the next release (done, see “App tests and walks” before 0.59.0).

**From the iPhone's round 1 (its session's note, 28 December 2026), not checked or fixed in the Kotlin.** The table is in
`docs/plans/IOS_REVIEW_PLAN.md`, "Phase 2 log", column "Kotlin" (its numbers, not this file's). New to this list: a
cancelled newer server check must let the older one publish, and "Try again" must get the real answer; Mark read then Mark
unread and the reader's session flush need the same per-book order as journal saves; `UnifiedReaderScaffold.kt:775` finds
each Downloads row's book by scanning the catalog; `LibraryGridConfiguration.kt:77-80` gives one column at Large on a
375 dp phone. Already here: R2, P15 (the catalog read twice at a cold start). Its lesson: opening an EPUB before its
positions are ready lost reading state in four ways there and was taken out.

### Round 3 (night of 27 to 28 December 2026): written overnight, tested and merged in the morning

**The owner's choice:** go on overnight with the high and medium bugs only, in step with the iPhone review session; skip
the low ones and everything that needs a decision.

**The PC was off (exit 75) from the first test run on.** By the owner's rule nothing was built on the Mac. So: Codex astra
wrote each piece in its own worktree, a second Codex session reviewed each diff (read only), the writer got up to three
rounds, and the orchestrator read the reports and the first diffs. **The PC runs followed in the morning** (done for
all but piece 15, see “Tested and merged” below). Each piece started as one "WIP, untested" commit on `review-fix/<piece>`. Briefs, reports and reviews
are in `/tmp/yabai-android-review/fix/` on the Mac.

| Piece (branch `review-fix/…`) | Findings | Rounds | State of the last review |
|---|---|---|---|
| `13-journal` (`c5c137a0`, 26 files) | E1, R17 | 3 | One ordered write queue per book, reserved before any launch; the delete is one transaction; failures are caught and shown; a visit that began before a delete can no longer write. Second review: sound, two narrower sequences, fixed in round 3; **round 3 not reviewed again.** Wide: it reaches the position paths of all three readers. |
| `14-kavita-sync` (`ef0c9147`, 6 files) | R2, E9, and the moved chapter of the iPhone review | 1 + the orchestrator's fix | Positions are cleared only after the catalog is saved, in one step that cannot be cancelled in between; a failed upload no longer restarts the sync or fails the saved catalog. Review: E9 correct, one gap (closed by hand). The smallest and safest piece. |
| `15-sessions` (`6f010d60`, 32 files) | R5a, R14, R15 | 2 | **Not ready. Held back on purpose.** Each review found seven new sequences, the second three blocking (a failed save of a renewed token reported as a good sync; a late sign-in reporting success while the earlier account stays stored). The iPhone's three traps (`15-ios-traps.txt`) were not checked against it. To be redone with the owner awake, perhaps smaller: R14 alone, then the session store. |
| `16-uploads-reader-prefs` (`f6b92510`, 29 files) | R13, R9 | 3 | One lock per source for the sync's upload and the background upload; the clean-up of reader choices waits for loaded preferences, and progress is saved even if they cannot be read. Round 3 not reviewed again. |
| `17-device-marks` (`2e7f9fc2`, 9 files) | R12, R10 | 3 | Completions join the running scan and are kept until published; deletion refreshes through the same coordinator; a server's presentation is stored only under that server. Round 2 had introduced two faults, closed in round 3; **round 3 not reviewed again.** No computation moved between threads. |
| `18-lists` (`7bc35332`, 16 files) | R18a-c, E11, E12 first part | 2 | All five fixed, and four neighbouring gaps the review found. **Open:** a smart list's preview counts series tiles, the saved list counts issues. |
| `19-downloads-readers` (`a58be56a`, 26 files) | R19a-b, R20a and c, E5, E7a-b, E13a | 2 | All fixed; the review's two blocking points (a present file shown as removed; old page names after a replaced archive) closed in round 2, **not reviewed again.** |

**The overnight plan** (see “Tested and merged” for the actual runs). The order was 14, 18, 17, 16, 19, 13,
with 15 last or redone. For each piece, merge `main` into the branch, run
its unit tests and detekt on the PC, run the new tests against `main` to see them fail there, read the diff once more,
squash to one commit with a subject for people, merge into `claude/magical-bose-f39566`. Then all unit tests, detekt and
lint once, and local `main` with `--ff-only`. **Conflicts expected at the time:** 14 and 16 both change
`KavitaCatalogSyncService.kt`; 13 and 16 both change `ComicsReaderEntry.kt` and `ComicsReaderState.kt`; 13, 15 and 17 touch
`AppViewModel.kt`; 17 builds on round 2's catalog coordinator.

**For the iPhone's orchestrator, round 3 (the writers' shallow look):** likely in the Swift too: E9 (uploads inside the
catalog failover), R13, R9, the moved chapter in the quick sync. Not there: E1, R17 (the Swift journal already orders its
writes). Its own notes to this session are above and in `15-ios-traps.txt`.

**Tested and merged on 28 December 2026, with the PC on.** Each piece was merged with the ones before it, its modules'
unit tests and detekt run, its new tests run against the old code, then squashed into one commit:

| Piece | Commit | On the old code | What the build found |
|---|---|---|---|
| 20 download queue | `a7a689e6` | its test fails | nothing |
| 14 Kavita sync | `271832b9` | six tests fail | one test compared the failure by identity; the commit's own context hands back a copy |
| 18 lists | `a84dd086` | twelve tests fail | detekt: `LibrarySearchPanelHost` too complex; the restoring effect moved to its own function |
| 17 device marks | `7bd1f670` | the tests do not compile (new seams) | detekt: the refresh loop split out of `refreshDownloadedRemoteItemIdsAsync`, two helpers out of the two classes; no behaviour change |
| 16 uploads, reader settings | `1c0d8eef` | nine tests fail, two modules do not compile | two new reader tests made a bitmap the test runtime cannot make; one test of piece 14 adapted to `CatalogJournal` |
| 19 downloads, readers | `517d5a5c` | the tests do not compile (new seams) | a merge conflict with 17 in `AppRemoteDownloadController.deleteRemoteLocalFile` (kept 17's refresh and 19's counter); detekt: `rememberQueuedFiles` moved to `DownloadQueuedFiles.kt` with `rememberUpdatedState` |
| 13 journal saves | `190ed0ec` | the tests do not compile (new seams) | **it did not compile:** Room's generated override clashed with the two `@Transaction` methods that take a function; `@JvmSuppressWildcards` on the parameter |

Then once, on everything together: all unit tests, the four JVM modules, detekt, lint, the debug app and the app tests'
compilation: BUILD SUCCESSFUL, 0 failures. **App tests followed in the pre-version check** (done, see “App tests and walks”
below). No emulator inspection or separate review of the last writer rounds then. In the first full run an old test hung for twelve minutes with an
idle processor (`SourceNavigationPreferencesStoreTest`, "data store persists source order for startup cache reads", in
`feature:navigation`, which no piece touches); it passed in the next run. It is the hang `CLAUDE.md` describes and
is worth a fix of its own. `15-sessions` stays on its branch, unmerged.

**The pre-version check, begun 28 December 2026 (the owner's word: review, one fix round, app tests and walks, no
release yet).** A fresh Codex session read everything since 0.58.0 (read only; its report is
`/tmp/yabai-android-review/reports/preversion2.md` on the Mac). Six findings, each checked in the code:

| Finding | Verdict | Done |
|---|---|---|
| PDF: after Android closes the app in the background, the page kept in saved state came back as a new turn and was saved with a new time, over a later position from another device (new in piece 19's `PdfPositionSaver`) | true, the review's one blocker | `419e069c`: a turn already stored comes back as the page to show, not as a turn; test in `PdfReaderProgressTest` |
| Device marks: a scan whose marks change underneath is dropped and nothing reads again; since piece 17 a deletion goes through that scan, so Undo of another removal could leave a series marked and the state "refreshing" | true, narrow | `2b956693`: Undo starts a scan; the test fails without it. Reading again after every dropped scan was tried and is wrong: while the Undo message is up the file is still on disk and the mark would come back |
| Updater: a withdrawal answered with the release before it, and the write fails: the withdrawn offer returns | true, rare | `26ea8ed5`, with a test |
| Bulk "mark read" now updates every selected book's progress in one go on the main thread (piece 13 reserves the journal order at the tap) | true; cost not measured, each update copies the progress map | **left**: a performance change needs its proof and a batch write in the store |
| A smart list's preview: "Show all" in search closes the panel and does nothing (piece 18 stops it writing the query) | true, minor | **left**: what it should do there is a design decision |
| Two queued books both say "Downloading" while the second waits for the queue's lock (piece 20) | true, minor; it was so before 0.57 too | **left** |

After the three fixes: all unit tests, the four JVM modules, detekt, lint, the debug app and its test package: BUILD
SUCCESSFUL.

**App tests and walks, 28 December 2026, on the final code (`26ea8ed5`), the PC's tablet emulator, a fresh install:**
`LoopJournalTest` (3), `LoopListsOverviewTest` (2), `LoopListEditorTest` (4), `LoopCatalogTest` (8),
`LoopReaderCompletionTest` (5), `LoopIssuesTest` (2): 24 run, 24 passed. All 16 walks pass (`compact`, `grid`,
`recovery`, `progress`, `pending`, `write`, `defaults`, `seriesEnd`, `archive`, `reader`, `stopping`, `disconnected`,
`transfer`, `resume`, `outage`, `catalog`), `pm clear` between them; their pictures are in
`output/captures/android-review-round3/run2/` (local) and were not compared one by one. **The pre-version check is
complete. Released as 0.59.0 (versionCode 66) on the owner's word, 28 December 2026.** The emulator had not started at first: the PC's display socket was named
`/tmp/.X11-unix/X0_` (since 27 December, 21:55, cause unknown); renamed back to `X0` on the owner's word. For the next
one who runs the walks: `run_server_walk.py` makes its own output folder and fails if it exists.

**A fault of round 1, found by the iPhone review and confirmed in Kotlin. It shipped in 0.58.0 and was fixed in 0.59.0.**
`148ae3f3` replaced the one download lock per server by one per file, so that opening a book no longer waits behind the
queue. That lock was also the only limit on the queue: each queue entry is its own WorkManager job
(`WorkManagerDownloadScheduler`, a unique work per entry). Queued entries could all transfer at once and hit Kavita's
120 s limit per file on a slow link. Piece **`20-download-queue`** (`c46bacf2`, two files, by the orchestrator)
added a lock per server on the worker's path only (`downloadToLocalStorage`). `prepareDocumentForReading` stays free,
as on the iPhone. The test "the queue transfers one file at a time" failed on the old code (done, see “Tested and merged”,
`a7a689e6`, first in the morning).

**The iPhone's round 2 (`57571b92`, `IOS_REVIEW_PLAN.md`, "Phase 2 log"), using its numbers.** Compared with
Android round 3, these look covered — R8 (piece 16), R16 (16), R10 (17), E4 (14), the
journal removal of E8 (13); R9 (moved chapter) done in 14 (`KavitaCatalogFetch.kt:86-95`). To check: R11 against
19 (reserve the new download before deleting the copy), E3 against 18. For R21/R18 check late imports separately.
"Read next" already checks `readerSelectionRequestId` (`AppReaderCoordinator.kt:357-367`). Other candidates: R12 (a pull begun before "Mark unread"), R17 (page curl: save nothing during a
corner drag), E5 (Grimmory file names), E6b-d, the bulk "mark read" of E8, E9 (`DownloadsSheet.kt:211`), E10 (a cut-off
JPEG), P13 (per-cover identity in place of the reset after a sync). The remaining comparisons are candidates for the next choice.

**From the iPhone's review before its version (28 December 2026), candidates only, not verified in the Kotlin; the
owner paused Android fixes after 0.59.0:** (1) Journal: a pull that began before an edit puts the old text back over a
note uploaded meanwhile, on both servers (the `JournalSyncSupport.kt` clients, `JournalDao.kt:161`); the iPhone decides at
the commit and keeps entries changed, uploaded or deleted since the pull began. (2) Tokens: a network change that clears
the active address during a renewal makes the whole-session comparison refuse the new tokens; for the held-back sign-in
piece. (3) Missing covers are not tried again after an unchanged sync or Kavita's quick sync. (4) "Keep the next N
downloaded": after a failed queue insert the same input counts as done. Files: `IOS_REVIEW_PLAN.md`, "Phase 2 log", the
section of 28 December before the version.

The four numbered candidates above still need Kotlin checks. The rest of P2, G-B and the visual choices in
"What I suggest", point 3, wait for the owner. For R5b and R7 see the note below.

### Round 4 (28 December 2026, after 0.60.0): three risks to reading data, and the first numbers from the tablet

The owner: "Do all A, B, C, D" (finish the polish, protect data, measure speed, tidy the docs). Each piece was written by its own
Codex session in its own checkout, then tested together on the PC. On `claude/magical-bose-f39566`; not in `main`, not released.

| Piece | What | Commit | State |
|---|---|---|---|
| R14 alone | A check that is cancelled gives the server back its last state instead of "Checking"; each check has its own turn per server, and only the latest one may publish. Sign-in, token renewal and the address change (R5a, R15) are untouched | `22f94099` | Seven new tests pass. The iPhone already guards both |
| Journal pull (the iPhone's candidate 1) | **Confirmed in the Kotlin, on both servers:** an upload made the edited entry clean before an older pull committed, and a deletion removed the only row that protected it. The pull now takes a snapshot when it starts and compares inside the write transaction: an entry changed, settled or deleted since is kept. No schema change | `639751ae` | `JournalPullTest` (Room in memory, both real clients). The iPhone already guards it |
| E3, Kavita's pages | Series, recently updated and reading history read every page the `Pagination` header announces; a short answer, a failed later page or a full page without a header fails the sync, and nothing is marked removed | `78856423` | `KavitaCatalogPagingTest`, seven cases; the `catalog` walk passes. **The iPhone has the same fault** (`KavitaApi.swift` reads page zero only): its session is told |

- **Build fixes** (`a26de528`): Room's processor fails on a function type in a `@Transaction` method ("unexpected jvm signature V"),
  so the pull's write is a `fun interface`; one test compared a copy of an exception (awaiting a failed `Deferred` throws a copy).
- **Checks:** all unit tests, the four JVM modules, detekt and lint pass on the PC (one run, then the two fixes rerun alone).
  No app tests yet: they belong to the check before the next version.
- **Still open from the review's data risks:** the sign-in store (R5a, R15) on its held branch; data crossing between accounts (waits
  for R5b); offline copies on Remove and Download again (waits for R7); `KavitaListsApi.kt` also asks for one page of 10,000 reading
  lists; a later pull can bring back a note deleted only on this device.

**Speed, first reading from the owner's tablet (0.60.0, release build, 28 December):**

- The screen runs at 120 Hz (8.3 ms a frame). Over 8,140 frames of ordinary use Android counts 52.6% as late; the usual frame takes
  14 to 15 ms (90th percentile 18, 99th 38), 163 slow on the UI thread, 717 slow in drawing. So the app draws at about half the
  screen's rate. Which screen costs most is not known: the counter is for the whole run. Next: one measured walk, a counter reset
  before each screen (`dumpsys gfxinfo … reset`), with the owner's leave to drive the tablet or with them doing the steps.
- `LibraryPerf` after a start: Kavita with 18,868 roots computes in 43 ms and Grimmory (2,190) in 22 ms; the heavy line is
  `seriesStacks`, 170 to 230 ms for some 50 series (about 1,000 issues read in full to choose three covers), four times in
  three seconds, twice for the same 56 series. It runs off the UI thread, so it delays the stacked covers, not the scroll.
- The iPhone found that every progress report of a sync rebuilt its Library (about 100 per Kavita sync). Not checked on Android.

**R7, confirmed by the owner for Android (28 December 2026, evening: "the same, yes") and built** (`47c32642`): Remove download
deletes at once; the toast's Undo queues an ordinary download again and says so when the server can't be reached; Download,
Download again, batches, a finished queue entry and opening from the Library wait for a running removal of the same book
(`DownloadRemovals.kt`, per book); Download again reserves the new download before it deletes the old copy. Unit tests pass
(`AppRemoteDownloadControllerRemovalTest`, `ReplacementDownloadTest` and three changed classes). Not seen running; the `transfer`
and `archive` walks belong to the check before the next version. **R5b is postponed with the iPhone's R5,** until BookOrbit or a
second account.

**Speed, measured per screen on the owner's tablet (0.60.0, 28 December, the orchestrator drove it; counters reset before each):**

| Screen | Frames | Late | Usual frame | Worst 1% |
|---|---|---|---|---|
| Library, scrolling | 910 | 3.4% | 13 ms | 34 ms |
| Library, fast flings | 813 | 10.3% | 13 ms | 42 ms |
| Opening a series | 103 | 5.8% | 9 ms | 125 ms (one frame) |
| Opening a comic | 181 | 2.8% | 9 ms | 34 ms |
| Comic, eight page turns | 633 | 3.6% | 7 ms | 30 ms |
| Journal, scrolling | 994 | 5.2% | 10 ms | 18 ms |
| **Journal, standing still** | 150 in 6 s | **96.7%** | **20 ms** | 23 ms |
| Opening Lists | 58 | 22.4% | 19 ms | 85 ms |
| Lists, scrolling | 953 | 0.8% | 13 ms | 17 ms |
| Library, standing still (after it settled) | 0 | | | |

So scrolling and reading are sound, and the morning's "52.6% late" was mostly the Journal standing open: its moving light draws
25 frames a second and each takes about 20 ms, all counted as slow drawing. That is the one proven cost. Measured with `top` on
the tablet (0.60.0): the app uses **61 to 62% of one core while the Journal stands still** (RenderThread 32%, the main thread 11 to
14%, two hwuiTask threads 13%), the same at the top, the middle and the bottom of the page, against 0 to 9% standing on Lists. (An
earlier line here said "half a core"; that was a guess from the frame counter.) Two smaller ones: the first frame of Lists (85 ms)
and of a series (125 ms), not fixed.

**The light made cheap** (`22baac7a`, the owner: "Make the Journal's light cheap"). The look, colours, travel and periods are
unchanged. What changed: a panel's glows redraw 8 times a second and the time panel's beam 16 (they were 24), the bars keep 25
while they move; every panel ticks on one shared clock (120, 60 and 40 ms, whole frames at 120 Hz), so the panels of one rate
redraw in the same display frame; the light is drawn in a layer of its own behind the panel's content, so a tick no longer
re-records the panel's texts and charts; the beam's 24 curves are computed once; the By hour chart asks for no frame between
shimmers (88 frames in 8 s where there were 200) and stops for good with one hour. Unit tests: `JournalMotionTest`,
`JournalChartFrameTest`. **Not proven on the tablet:** it takes a signed build; measure the same way after the next version
(`top -p <pid>` and `dumpsys gfxinfo` with the Journal standing still; before: 61%, 150 frames in 6 s). The iPhone draws the
same light at 24 a second and its chart has no gaps either (its session is told).

**The light measured on the tablet with 0.61.0 (28 December, night): 40 to 46% of one core with the Journal standing still**
(it was 61 to 62%), and still about 22 frames a second, each slow in drawing. Better, not cheap. A drawing trace (`atrace gfx
view`, 4 s, 87 frames) says why: (1) the bars ticked every 40 ms and the beam every 60, which share no grid, so together they
asked for up to 33 frames a second; (2) every beam tick rasterised the beam's 24 stroked curves in software ("Threaded SW Mask
Render", 67 times, about 6 ms each on a worker thread); (3) each frame redraws the whole window (about 11 ms on RenderThread
and 10 ms of GPU). **Second round, built, not measured:** the bars tick with the beam (60 ms; at most 16.7 frames a second
with the time panel in view, 8.3 otherwise) and the beam is drawn as hairlines, one device pixel each, as many as a dp is
wide, which stay on the GPU. Whether the hairlines look the same and what the Journal costs now needs the next signed build:
measure as before (`top -p <pid>`, `dumpsys gfxinfo`, `atrace -t 4 gfx view`). If it is still dear, what is left is the
whole-window redraw: fewer ticks, or a light that settles after a while (a design choice for the owner).

**The second round measured (0.63.0 on the tablet, 28 December, late; the light's code is 0.62.0's): 22 to 25% of one core**
with the Journal standing still on Month (`top`, six samples), about 17 frames a second (101 and 102 frames in 6 s), no software
mask render in the trace any more. Before: 61 to 62%, then 40 to 46% with 0.61.0. The tablet stood upright this time (one
column, three panels in view); the earlier numbers were taken lying (two columns), so the two are not strictly the same picture.
gfxinfo calls each of these frames slow ("issue draw commands", about 20 ms): a frame still redraws the window. The beam looks
the same on a screenshot. Left open: the lying tablet, and whether 17 frames a second of light is worth a quarter of a core.

### Before the version after 0.60.0 (28 December 2026, night)

One review by a fresh Codex session of `0.60.0..HEAD` (`reports/preversion4`, read, not run): one blocker and eight smaller
findings. One fix round, three writers:

| # | Finding | Done |
|---|---|---|
| 1 | **Blocker.** A Kavita server that moves its page header on but repeats a page's contents fills the total; the missing series then count as removed and their saved positions are cleared | A repeated id fails the whole sync (`KavitaPagination.kt`); test in `KavitaCatalogPagingTest` |
| 2 | Undo after Remove download with Wi-Fi gone but the server still marked Online: the entry waits in the queue, nothing is said | Undo looks at the device's connection and says "Can't reach …"; nothing is queued |
| 3 | Undo for a series while "Keep the next 3" has queued one of its issues: the whole batch is refused silently | The other issues are queued one by one |
| 4 | Download again, the app closed while the catalogue refreshes after the old file is deleted: neither copy nor a queued download is left | The reservation is committed right after the deletion |
| 5 | Removing a book from the Journal during a pull: its rating stays removed, its reading events and sessions come back | The pull leaves out incoming history of entries removed since it began |
| 6 | A slow start-up probe shows Offline after a manual sync has succeeded | A probe publishes only while the source is still Checking, and a change of server or account ends it (`RemoteSourceConnectivityPolicy`) |
| 7 | Phone: the dock covers the bottom rows of a tall piled Journal card before the next card covers it | The pile's viewport leaves out the dock |
| 8 | Rotating a tablet halfway down the Journal, or a panel appearing above, lands on another panel | Fixed after the round, on the owner's word ("Fix rotation first"): `AppCardPile` takes an anchor (`AppCardPileAnchor.kt`) that remembers the leading card and the way to the next, saved with the screen; after a new layout the Journal scrolls back to it. Unit tests in `AppCardPileMetricsTest`; seen on the emulator turned to portrait and back, with the pretend month's four panels only |
| 9 | Light theme: the clock stays white during a drag to Full until release | The colour follows the drag, as in the Library |

The iPhone has 1 (it reads one page of 10,000), 2, 3, 5 and 6 in its own code; 4 not. Its session is told.

**Checks on the final code (`claude/magical-bose-f39566` with `main` merged in):** all unit tests, the four JVM modules, detekt
and lint pass on the PC. App tests on the PC's tablet emulator, each class named: `LoopJournalReviewTest` (9), `LoopJournalTest`
(3), `LoopListEditorTest` (5), `LoopListsReviewTest` (7), `LoopLibraryPileTest` (23), `LoopIssuesTest` (3), `LoopCatalogTest` (8):
58 pass. One test was changed: `LoopJournalReviewTest.scoreGroups` looks for the score in the dialog, because two piles now show
a book's score beside it. All 16 walks with the pretend server pass. (A first run of the walks failed at the first-launch
question: it shows only on an app that was never updated, and the build had been installed twice on that emulator. Install
clean before the walks.) The Journal's light was seen on the emulator: inside the panel's shape, behind its content.
**Released as 0.61.0 on 28 December 2026** (versionCode 68, `yabai-0.61.0.apk` on GitHub; the first release build failed because the runner could not fetch Robolectric's Android image from Maven, the rerun passed). Not yet on the tablet. Open from this round: the light's cost on the tablet. After the rotation fix: all unit tests, detekt and lint again, `LoopJournalTest` and `LoopJournalReviewTest` pass; the walks were not repeated (only the Journal's pile changed).

### Two decisions reported by the iPhone's review session (28 December 2026)

The iPhone session passed on the owner's words from its chat. Neither change is built on Android. The owner has not repeated them here.

- **R7, Remove download:** the file is deleted at once. Undo downloads the book again through the ordinary queue; when the server cannot
  be reached, Undo says so. No deferred deletion.
- **R5b, change of server or account:** try once to send unsent progress and ratings to the old server, then drop what could not be
  sent; it never goes to the new server.

## Carried over

28 December 2026. Checked against 0.60.0. These are checks and choices, not a new round of fixes.
The numbers in parentheses refer to the [October review](../archive/APP_REVIEW.md).

### Readers and imports

1. **EPUB (#26).** Turn a page in a fixed-layout book, leave and reopen. Check both a normal exit and a stop.
   `ReadiumEpubNavigatorHost` reads the last locator on disposal even if no page change came.
   Try Read next and Start from beginning with an old position. `EpubReaderFactory` passes no open mode.
2. **Import (#32).** Try an illustrated EPUB with a bad mimetype. `LocalDocumentImportProbe` still tries
   the comic codecs when EPUB validation fails.
3. **Tall comics (#27, #38).** Check sharpness and the starting position at Fit width. The long edge still
   stops at 4,096 px (`ComicPageImageDecoders`).
4. **Page controls (#38).** Tap the thumb near both ends of a long comic and PDF. `ReaderSlider` draws the
   thumb inside the track but takes taps over its full width. Try a failed page and look for Retry after opening.
   On Android 9–12 check the Curl choice against the slide the reader can actually show.
5. **RAR (#38, P22f).** Trim memory with an archive open. Check whether the next turn extracts it again.
   `ArchiveComicPageSource` still clears the RAR cache.

### Servers and reading data

6. **Slow links (#28).** Try a large catalog on both servers and a slow Kavita download. The socket default is
   5 s (`NetworkModule`). Kavita allows 120 s for a file even with the queue limit back.
7. **Background downloads (#31).** Stop the process between files. Try a cold worker with reachability still
   Unknown. Also try expedited work on Android 9–11 (`RemoteDownloadQueueWorkSupport`).
8. **Sign-in (#29, R5a, R15).** Fail the request just after renewal, then try two renewals together.
   `TokenRefresh` returns the new session only after the retry succeeds.
9. **Grimmory (#30, #39, E10).** Switch between the two addresses, then change a cover. Check the offline
   file both times. `GrimmoryContentRepository` uses the cover in the file name. The cover lookup has its own fallback.
   Check the account status after a rejected refresh (`SourceSettingsPage`).
10. **Read state (#11, #20, #33, #39, #43).** On both servers reset a half-read book and refresh. Check a
    newer position on a second device, a partial Journal upload and Kavita's quick refresh. On Grimmory check
    the “100” sent for Mark finished and the finish date after a reread (`GrimmoryProgressSyncSupport`).
    Check Kavita's library types against a live server (`KavitaDtos.kt:593-600,679-684`).
11. **Journal (#33).** Mark a half-read book finished. Check how many pages that adds when the previous
    position is known and there is no timed session (`JournalPageCounting`, `ApplyReadStatusChangeUseCase`).

### Screens and cleanup

12. **Settings (#34, #36).** Hide a filter chip and drag the last visible one. Check for stale row bounds (`AppReorder`).
    Check which syncs should leave Settings. `RemoteSourceConnectionForm.afterSync` still opens the Library
    for a full sync there unless asked to stay.
13. **Notices (#35).** Check the reader fonts, Readium, junrar and the other bundled libraries.
    Settings takes its notices from `THIRD_PARTY_NOTICES.md`, which lists only Manrope.
14. **[Lists and Journal](../archive/UI_POLISH_PLAN.md).** On the tablet try both editors, list filters,
    picking a series and Undo. Save a magic shelf on a real Grimmory. Check a busy month with finished books
    and lists in both orientations (`JournalPage`).
15. **[Library and readers](../archive/UI_REDESIGN_PLAN.md).** Include cold start, rail jumps, cover colours,
    scrolling and open reader panels in the tablet measurements. Try Details, Finished and refresh with real
    covers on both servers. Run the current pile tests in `LibraryShelvesTopSlotTest` and `LibraryShelvesZoneActionsTest`.
16. **Filters.** The November choice was inline Library and Language chips with counts up to eight values,
    then a page. Location stayed separate. Loop shows six Library choices plus any others picked. Language opens on a page
    (`LibraryFilterOverviewModel`, `LibraryFilterSectionsModel`). Ask the owner whether to bring back that rule, group long tag lists
    and include comic writers in Author (`ItemMetadata`, `LibraryFilters`).
17. **Kit.** Compare the remaining local rows and titles with the kit (K3, K5). Start with `FilterPanelRow`,
    `SourceStartChoice`, reading defaults and Journal headings. Keep the actions each row needs.
18. **[Server cleanup](../archive/SOURCE_REFACTOR_PLAN.md).** Consider moving `RemoteSourceConnectionUiState`
    below Settings so `source:core` can drop that dependency. Generalise `CollectionSeries` only if BookOrbit
    uses Kavita's model.

### Already fixed or replaced

- Journal history, first-page inflation and rereads — `ApplyReadStatusChangeUseCase`, `JournalPageCounting`, `JournalFinishes`.
- Full-month averages on screen — `JournalHourlyPlot` uses totals and `JournalReadingModel` uses reading days.
- Byte progress and queue messages — `DownloadsSheet`, `AppViewModel.showDownloadResult`.
- Filter spelling in memory and SQL — `LibraryFilters.holdsName`, `LibraryFilteredGridRootsQuery`.
- Settings copy, theme grouping, splash and Back — `SettingsHub`, `ReadingDefaultsPage`, `ThemeSettingsPage`, `AppLaunchSplashTheme`, `TopLevelScreens`.
- Comic archive cancellation, skipped image types and pinches ending a book — `ComicArchiveCodecs`, `LocalDocumentSupport`, `ComicEndSwipe`.
- PDF exit and locked-file errors — `PdfReaderSession`, `ReaderActiveSessionTracker`, `ReaderOpening`.
- Drag-only reordering — `DrawerOrderSettingsGroup` has arrows and `FilterChipsSettingsPage` has a Move menu.
- EPUB slider direction — `EpubReaderEntry` and `ReaderSlider`.
- Grimmory comic progress and deleted books in a full Journal push — `GrimmoryProgressParsing`, `GrimmoryJournalSyncSupport`.
- Kavita list editing, saved lists and key renewal — `KavitaListsApi`, `ServerShelves`, `KavitaSessionRenewal`.
- New list and both editors — `NewListDialog`, `SmartListEditor`, `UserListEditor`.
- Journal grid, shared headings and empty facet results — `JournalLayout`, `AppSectionHeading`, `LibraryFilterFacetPage`.
- Compose upgrade, type, icons, cover colours and reader menus — `libs.versions.toml`, `LoopType`, `LoopIcons`, `AppCoverColors`, `ReaderSettingsPanel`.

Stump and Browse are gone. Startup probes are off by design (`RemoteSourceConnectivityStartupCoordinator`).
Paging stays in the [paging plan](LIBRARY_DB_PAGING_PLAN.md). Feature ideas are in the [roadmap](../../ROADMAP.md).

## The first tap on a library after a cold start (28 December 2026, late)

The owner: closed app, it starts on Journal, a tap on Kavita or Grimmory "will take a second or so to load".

**Measured on the tablet (0.63.0, atrace with the app's sections):** Grimmory, 2,190 books: the touch-up handler ran 1,050 ms on
the main thread (running, not waiting; eight garbage collections). Kavita, 1,013 series: the tab opened after `recompute.async
total` 1,038 ms (derived 926 ms). Launch to the first frame is 0.4 s. Warm, the same computations take 20 to 30 ms. The JIT's
names in the trace say what ran cold: `seriesGroupKey`, `buildSeriesContainer`, `aggregateFacetMetadata`, `comicVolumeNumber`,
`deriveSeries…`, `kavitaSeriesCoverUrl`, then `buildContextualLibraryFacets`.

**Cause:** nothing was computed for a library while another tab was on screen, and at the tap Grimmory and Local computed on the
main thread (`libraryRecomputeOffMain == false`). The app shipped no baseline profile of its own.

**Built (on local `main`, not released, so not measured on the tablet yet):**
- `AppLibraryPresentationWarmup` (new): after the first draw, every connected, hydrated library the user has not looked at is
  computed off the main thread, the selected one first, 250 ms apart, with its saved sort and filters, and kept as a prepared
  presentation checked against both signatures. A reader pauses it; a change of catalog, progress or view drops it.
- Opening a view never computes the catalog on the main thread: a prepared or retained presentation is shown at once, otherwise
  the view waits for the background result as Kavita's did. The quick main-thread path stays for updates inside an open view,
  and only when the computers are free (`AppLibraryPendingRecompute` guards their caches with a mutex).
- `app/src/main/baseline-prof.txt`: the library's code, the app's state classes, the kit and Kotlin's collections and text, by
  package. Android applies it while the device idles on the charger; `cmd package compile -m speed-profile -f` applies it at once.
- Checks: all unit tests (seven new in `AppLibraryPresentationWarmupTest`), the JVM modules, detekt, lint; 15 server walks and
  `LoopInstalledCatalogWalkthrough` (17) on the PC tablet emulator (`grid` failed once in the row and passed alone).
- **Open, to see on the tablet:** a tap before the preparation has finished (the first second or two after launch) no longer
  freezes, but the tab changes only when the computation lands, with nothing to show for the tap meanwhile. If that is felt:
  switch the tab at once and show the first page or a loading state. The same has always been true for Kavita.
- For the iPhone: the same structure (`AppLibraryStateRecomputeCoordinator.swift`), no slowness seen by the owner; Swift is
  compiled ahead. Its session is told what was added.

## To check: eight faults the iPhone's review found (its note of 28 December 2026; read in Android's code there, not run)

None is confirmed on Android yet. One reading pass, then fixes for what holds.

1. Kavita paging: `readKavitaPages` notices a repeated page only where the caller gives an item id. Do reading history and
   recently updated series pass one? If not, a repeated page with a matching total loses rows.
2. A journal removed during a sync comes back: `beginJournalPull` runs inside the pull, after the book list has loaded and again
   when a 401 repeats the block. The iPhone reads the known ids once when the sync begins.
3. Connection check: cancelling a newer check that joined a running one puts the source back to Unknown, and `finishChecking`
   then drops the older check's answer.
4. Lists' search, Select several started from a result: the picker and Select all must use the found lists.
5. Lists' search: the keyboard's Search key opens the first result, a list before a book.
6. Lists' search: an issue of an imported order that is not in the library has no page; the iPhone says "Not in your library"
   and opens the list that names it (now in `AppSearchPanel`'s rules).
7. Lists' search: a found book shows its author and is found by it.
8. "Search Kavita for …" right after a cold start on Lists: the words must wait until the Library is there.

## The Journal after turning months and years (reported 29 December 2026 on 0.64.1, fixed the same day)

- **Seen by the owner on the tablet:** after going through several months and years, April 2026 showed its cards in the wrong
  places: the first card of the left column was missing from the top and lay under the third one, and the second card of the
  right column stood too low. The other cards stood where an unscrolled page puts them.
- **Cause:** each card's place in `AppCardPile` was a derived state that read the scroll and the end of the pile through two
  more derived states. After a period was turned and the page jumped back to its remembered card (`KeepCardPilePlace`), the
  cards kept from the period before no longer heard of the scroll: their place was computed right, but their layer was not
  run again, so they stayed where they were drawn last. Measured with a check in the pile: computed and derived place agreed,
  the applied one was stale, 28 times in one run. It needs taps or swipes while the page still moves; with a pause after every
  tap it never showed.
- **Fix:** a card's place reads the scroll and the measurements themselves, in one step. Same run after it: no stale place.
- **Test:** `LoopJournalPeriodsTest` (two walks through eighteen months, one with pauses and one quick). The quick one fails on
  the old code ("The first cards are not level: 1007 and 187") and passes on the new. Also run on the PC's tablet emulator:
  `LoopJournalReviewTest` 10, `LoopJournalTest` 3, `LoopListsOverviewTest` 2, `LoopListsReviewTest` 7; all unit tests, detekt
  and lint pass. Also passes at phone size. In 0.64.2; not seen on the owner's tablet yet.
- **Why exactly Compose 1.12.1 drops the update is not known.** 0.62.0 had a fault of the same family. If a third one shows,
  look for other places that read one derived state inside another and then in a layer.
- **The dates (looked at on the owner's tablet, 29 December 2026, 0.64.1):** April 2026 holds 25 days and 17 h 39 min.
  - 1, 2, 5, 6 and 7 April are sessions of one book, Tropic of Cancer, with a time of day and a length (1 April: 10 pages,
    13 min). They are real sessions. The first commit of yabai (7 April, 114 files) was already a working app, so they can be
    its own; a server's reader could have written them too. The day's sheet does not name the source.
  - 10 April: three whole books (930 pages) finished at 13:03 and 13:04 with no reading time. 25 April: three Chainsaw Man
    volumes finished at 11:23. That is marking as read (or progress arriving from elsewhere), shown as "finished" on the day
    the server changed it. The Journal cannot tell it from reading: a finish without a session takes the day its progress
    last changed (`toFinishedProgressJournalEvent` in both sources).
  - 14 April: five volumes of one series finished in two to six minutes each. Skimming or testing, with real sessions.
  - Nothing found that puts a real session on a wrong day. Server times are read as UTC and shown in the tablet's zone.
- **Two small things seen there, not fixed:** a day's cell rounds minutes up and its sheet rounds them down (1 April: "14m" and
  "13 min"; 6 April: "18m" and "17 min"); a session that runs past midnight shows as "Read 23:59" on its first day.
- **The owner's choice (29 December 2026):** a finish with no reading time is not a day read. In 0.64.2 a day that holds
  nothing but finishes and no time weighs 0 (`JournalActivityDay.heatValue`): no square on the calendar, no star, not in
  "days read" or in a run. Its books stay under Finished and in the counts of finished books. A day with reading time keeps
  its star, also when some of its finishes were only marked. Not changed: the pages of such a finish still count in Pages.
  The iPhone's session is told.

## Open: what the Journal calls finished (the owner, 29 December 2026)

- **Seen:** Ведьма (Надежда Тэффи) stands under Finished on 1 November 2026, and the owner did not read it. Its sheet on the
  tablet: two sessions, 26 October 01:01 (4 pages, 12 sec) and 1 November 18:12 (16 sec), 28 seconds in all.
- **Cause:** finished means "the last page was on screen", nothing more. In the EPUB reader `EpubReaderProgress.record` saves
  `isFinished = isAtBookEnd` as soon as the last screen shows after a touch (the comics and PDF readers do the same with their
  last page), and `buildJournalEvent` turns that into a FINISHED event. A Grimmory session that ends at 99.5 % or more does
  the same on the way in, and a book marked as read on a server arrives as a finish too. Time spent is never asked.
- **Same family, seen on 29 December:** three whole books finished within a minute (10 April), five volumes in two to six
  minutes each (14 April), the pages of marked books counted in Pages.
- **Proposed, not built, the owner chooses:** (A) a finish counts in the Journal only when the book's reading time is plausible
  for its length, otherwise the book shows as opened and its sheet offers "Mark as finished"; this also settles marked books
  and their pages. (B) the readers finish a book only on the turn past its last page. (C) "Not finished" in a book's sheet, so
  one finish can be taken back without removing the sessions.
- **Counted on the owner's tablet (29 December 2026, the year's Finished list, 165 books):** 134 rated, 31 not. Reading time
  of 1 minute or less: 33 books, of them 26 rated (single issues of comics the owner did read and rate). So time alone is a
  bad judge: a time rule would drop books that were read. Not rated: 31, of them 19 with 9 to 49 minutes (Chainsaw Man
  volumes, read and never rated) and 12 with 5 minutes or less: The Secret History, Normal People, Carmilla, Ведьма, Lust,
  Caution, Chainsaw Man 21 to 23 and four chapters of one series. Those 12 are the doubtful ones.
- **Proposed after the count:** a rated finish always counts; an unrated one counts when it has more than a few minutes of
  reading; the rest wait under "Did you finish these?" with Yes and No, next to "Waiting for a rating". "Not finished" in a
  book's sheet in every case. The owner has not chosen yet.
- **Found on the way, not looked into:** 26 books the owner rated carry a minute of reading or none, so reading time is
  missing for many comic issues and the year's 75 hours are too low.
- **Why rated comics carry no time (looked at on 29 December 2026):** for Kavita the Journal shows Kavita's own reading
  history, not yabai's stopwatch. Kavita measures a session from the progress calls it receives; when they arrive in a burst
  it has almost nothing to measure. 25 June on the tablet: one issue "Finished 23:58, 28 pages, 20 min", the next "Finished
  00:21, 26 pages" with no time, the next "Finished 00:20, 10 pages, 1 min". yabai does time Kavita reading on the device
  (`RemoteAwareJournalReadingSessionRecorder`, kept as `local:` sessions), but `replaceCleanSourceJournalCache` in `JournalDao`
  drops such a session as soon as any server session of the same book overlaps it, however short the server's is, and another
  device never gets it at all. Not proven on the owner's data (a release build's database cannot be read); the code path is
  certain, which of the two losses made these 26 is not.
- **Withdrawn:** "on an overlap keep the longer of the two sessions". The owner's rule (29 December 2026): **the server is
  the source of truth, yabai is a client that pushes and pulls; a new device must be able to rebuild everything from the
  server.** A fix that prefers what only this device knows is the wrong direction.
- **What each server can hold (read in Kavita's code, branch `develop`, and in yabai's upload code):**
  - Grimmory takes whole sessions from the client (`GrimmoryReadingSessionRequestDto`: start, end, seconds, progress), so
    reading without a connection arrives later with its real times. A new device gets it back.
  - Kavita takes no session and no time. `POST /api/Reader/progress` carries a page only; `ReadingSessionService.UpdateProgress`
    stamps it with the server's clock. A chapter's time is the span between the first and the last progress call that reach
    the server within 10 minutes of each other. One call gives a chapter no time. So reading without a connection, pushed
    afterwards in one call per chapter, is stored with the upload's date and no time, and nothing yabai sends later can
    correct it. The only other source is `mark-*-read` with `generateReadingSession`, which writes an estimate (from the
    chapter's length, ending at the moment of the call, `IsGenerated = true`).
  - yabai's `local:` sessions for Kavita exist only on the device: there is no call to send them with.
- **Where Kavita loses time, three cases:** (1) reading without a connection (one call per chapter afterwards); (2) mark as
  read; (3) reading online: yabai sends nothing when a book opens (`pushDirtyKavitaProgress` uploads only a changed page),
  then at most one call per 15 s (`AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS`), and the call at a book's end waits until the
  reader is left (`heldAtBookEnd`), so the first page and much of a short issue are not counted. The owner's bursts (10 April:
  three books finished at 13:03 to 13:04; 25 April: three volumes at 11:23) fit case 1 or 2; which one is not known.
- **Paused here by the owner (29 December 2026). Nothing built. To pick up:**
  1. Ask the owner first: do they read downloaded Kavita comics while the server is out of reach, or mark them read? That
     decides which case to work on.
  2. Suggested for reading online: a progress call when a book opens and a steady one while it is open, so Kavita's clock
     covers the sitting. Small. The iPhone mirrors this rule: tell its orchestrator when it changes.
  3. Reading without a connection on Kavita, the owner chooses: accept "finished, no time"; or report the finish with
     `mark-chapter-read` and `generateReadingSession`, so Kavita stores an estimate dated at the upload; or ask Kavita's
     authors for a session upload like Grimmory's.
  4. Suggested: the Journal shows only what the server holds, so every device agrees; then decide what becomes of the
     `local:` sessions for Kavita.
  5. Still undecided: what counts as finished (options above). Time is too unreliable to judge by.

## Open: the Journal's server tabs are slow to switch (the owner, 31 December 2026, on 0.65.2)

The owner: "Switching between different journal sources is very choppy and slow." Added to the plan on the owner's word;
not started. The study is `docs/plans/research/0.65.2-tablet-findings.md`, section 6 (read in the code, nothing timed).

What a tab switch does today: it filters the records for that server and then rebuilds the whole history from scratch
(`JournalDisplayStore`, `JournalStateComputer`), counts reading twice (`countedReading` in the snapshot and again in
`JournalHistory`), works out this month and this year before the period that is shown, keeps no result for a tab that
was just left, shows loading panels in between, and then lays out every Overview card again (each column's pile is one
list item). A catalogue lookup by title is rebuilt for every switch if one journal book is not found by its id.

Order of work (a performance change needs measured proof, and only the owner's tablet counts):
1. **Measure.** A `JournalPerf` log line per switch, after the pattern of `LibraryPerfLog`: lookup, history, overview,
   days, publish, first correct frame, cache hit or miss; no titles or addresses. The owner runs All → Kavita → Grimmory →
   BookOrbit → This device → All on the tablet, in Overview and in Days, and the lines are read with `adb logcat -d`.
2. **Reuse the work,** by what the numbers say: one catalogue lookup per catalogue change, reading counted once, a small
   cache of finished results per server and period, the latest tap cancelling the work of an earlier one. The figures
   must equal those of the present code (a test compares both).
3. **Only if frames are still dropped:** the loading panels and the layout of the card piles. Anything that changes the
   look is shown to the owner first.

Also seen there: Days can keep the scroll position of the tab that was left (`JournalStatsContent.kt`), while Overview
resets it.
