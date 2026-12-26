# Parity checklist: journal, lists, downloads, settings, kit and themes

First pass from a read-only survey of the Android code on 2026-12-06. It may be wrong or incomplete in places:
the slice that ports an area re-reads the owning Kotlin module and corrects this file. Tick a line only when it
is verified on the phone. `(inferred)` marks what the survey did not read directly.

**Stump is removed (2026-12-11, line 63).** The servers are Kavita and Grimmory. Lines below that name Stump are kept as written: read "Kavita/Stump" as Kavita, and a Stump-only line is void. A stored Stump row (catalog, download, shelf, journal, preference) is hidden and kept on disk by the unknown-source guard, with no crash.

Everything here comes from reading the code, KDoc comments and test names. I did not run Gradle and changed nothing.

Path shorthands, all relative to the repo root:
- `J/` = feature/journal/src/main/java/com/example/unifiedreader/feature/journal/
- `L/` = feature/lists/src/main/java/.../feature/lists/
- `D/` = feature/downloads/src/main/java/.../feature/downloads/
- `S/` = feature/settings/src/main/java/.../feature/settings/
- `U/` = feature/updates/src/main/java/.../feature/updates/
- `K/` = core/ui-components/src/main/java/.../ui/components/
- `T/` = core/ui-theme/src/main/java/.../ui/theme/
- `A/` = app/src/main/java/com/example/unifiedreader/
- `M/` = core/model/src/main/kotlin/com/example/unifiedreader/

## Journal
**Recording**
- [ ] Each reader progress save (EPUB, PDF, comic) becomes a journal event: STARTED, CONTINUED or FINISHED, with from/to page and percent and the page count. A comic records only when its page index actually changed, backwards as well as forwards. Files: `A/JournalRecordingAdapters.kt`, `J/JournalStore.kt` (`buildJournalEvent`).
- [ ] Progress smaller than 3 pages or 2% is ignored. On the same local day an unfinished event is updated in place rather than adding a new one. Once a book is finished, a second FINISHED is not recorded. File: `J/JournalStore.kt` (`JournalPosition`).
- [ ] Re-reading a finished book:
  - going back to its first 10% starts a new read (STARTED, which begins at the new position);
  - reading part of it again is CONTINUED;
  - opening it at the end records nothing.
  - Files: `J/JournalStore.kt`, `J/JournalFinishes.kt` (`withFinishesOncePerRead`: a book is "finished again" only after it was started over).
- [ ] Reaching the end and turning back in the same reader visit takes the finish back. It becomes CONTINUED, or STARTED if it was the book's only event. A finish from an earlier visit stays, and so does a finish from a server (has a remote id). Files: `J/JournalStore.kt` (`takeBackVisitFinish`), with the visit start time passed in from `A/JournalRecordingAdapters.kt`.
- [ ] Reading sessions (start, end, active duration, from/to position, media type) are recorded by the reader. Sync state: Grimmory sessions are DIRTY (they get uploaded); Kavita, Stump and Local sessions are CLEAN. File: `A/RemoteAwareJournalReadingSessionRecorder.kt`.
- [ ] When a server marks a book read and the journal has no history for it, a synthetic FINISHED event is created with the id `source:progress:id:time`. File: `M/journal/FinishedProgressJournalEvent.kt`.
- [ ] Sync with servers:
  - dirty ratings and reviews are pushed to Kavita and Grimmory; dirty sessions are pushed to Grimmory only;
  - server data replaces the "clean" cache per source, with many rules for keeping local data (blank incoming review or rating, incomplete events/sessions, rating-only entries).
  - Files: `A/KavitaJournalSessionClientAdapter.kt`, `A/GrimmoryJournalSessionClientAdapter.kt`, `J/JournalStore.kt` (`replaceCleanSourceJournalCache`). The push algorithms live in data modules outside my scope.
- [ ] "Time left" estimate: time spent ÷ share of the book read, using forward-moving sessions only. It needs at least 5 minutes over at least 2% of the book. File: `M/journal/JournalReadingPace.kt`.

**Screen (Month / Year)**
- [ ] Header: period name between previous/next arrows, plus a Month / Year switch. No "Journal" title. On phones the switch gets its own line. File: `J/JournalStatsContent.kt`.
- [ ] Layout: three groups, Time / Books / Taste, on a 12-column grid when the window is wide, one panel per row otherwise. Empty panels drop out and their neighbour widens. Files: `J/JournalLayout.kt`, `J/JournalGridLayouts.kt` (rows end flush).
- [ ] Empty period: "Nothing in your journal yet" or "No reading in X", with a "Go to <latest period with reading>" button. File: `J/JournalStatsContent.kt`.
- [ ] The current day rolls over at local midnight while the screen is open. File: `J/JournalCurrentTime.kt`.
- [ ] Summary panel:
  - reading time, with "About N min on a day you read";
  - days read, with "Every day since…", "Longest run N days, range" or "Of N so far";
  - pages, split "Books x · comics y";
  - finished count (names the one book, or "N waiting for a rating" / "All rated");
  - a books-vs-comics time split bar.
  - Files: `J/JournalStatsDashboard.kt`, `J/JournalReadingModel.kt`.
- [ ] Reading days calendar:
  - Month: day squares shaded in 4 steps by minutes, scaled to the month's busiest day; minutes are written in the square on tablets ("22m", "1h 27", "10h"); today is ringed; a dot marks a day something was finished; future days are faded.
  - Year: 12 mini-months, 4 across on a tablet and 3 on a phone.
  - Legend "None … More".
  - Tapping a day opens that day's sheet.
  - Files: `J/JournalStatsCalendars.kt`, `J/JournalOverviewModel.kt`.
- [ ] When you read (Month only): 24 hourly bars. The label names the shortest stretch of hours holding at least 60% of the time, if that stretch is 6 hours or less ("Mostly 23:00–02:00"); otherwise "Spread across the day". File: `J/JournalStatsDashboard.kt`.
- [ ] Pages per day (Month) or per month (Year), busiest bar highlighted. Reading time by month (Year). Same file.
- [ ] What you read (Month): longest time first, with days and a bar; "Show all N"; items opened only briefly fold into "Opened for a minute or two: …"; finished items show Rate; skeleton rows while loading. File: `J/JournalWhatYouRead.kt`.
- [ ] Finished shelf and Needs-rating shelf: rows of covers, up to 12 with "See all". File: `J/JournalFinishedShelves.kt`.
- [ ] Ratings panel: distribution for books and comics separately; half stars count toward the star below; average such as "3.9 ★". File: `J/JournalStatsSections.kt`.
- [ ] Most read: Authors, Genres, Writers, Artists, Tags, top 3 each with "See all"; counted from finished books only. Genres and tags merge books and comics. Files: `J/JournalStatsSections.kt`, `J/JournalStateComputer.kt` (facets).
- [ ] Lists finished in the period. File: `J/JournalFinishedLists.kt`.

**Side sheet** (bottom sheet on phones; pages stack with Back and ×)
- [ ] Pages: a day's books (finished first, with "Finished 20:05 · 6 pages · 4 min"); a name's books; a kind's full name list; finished books or only "Waiting for a rating". File: `J/JournalSheet.kt`.
- [ ] Item journal page:
  - cover, title, "Open in library";
  - "Your rating": 5 stars on a 10-point scale with half stars; a tap saves immediately; tapping the current value clears it;
  - "Review", placeholder "Only you can see this", saved when the field loses focus; a draft survives the sheet closing;
  - Sessions list by day;
  - "Remove from journal", with a confirm dialog: "Ratings and reviews on your server stay"; then a toast.
  - Files: `J/JournalSheet.kt`, `J/JournalRatingEditor.kt`, `J/JournalReviewState.kt`, `J/JournalScreen.kt`.

**Finished screen** (end of a book)
- [ ] Tinted with the cover's colours. Layout: a 640 dp card with a cover band on tablets, a 440 dp card on narrow windows, a sheet on phones. File: `J/JournalFinishedScreen.kt`.
- [ ] Contents:
  - "Finished", title and subtitle;
  - star rating, with hint "Tap to rate", "Selecting x" or "Rated x";
  - "Add a private note" pill that expands into a field, saved on close;
  - next item strip, "Up next in …";
  - buttons "Back to library" (or "Back to the list") and "Read next".
- [ ] Star rating editor details: half-star hit-testing, slots shrink when space is narrow, stars pop in one by one, accessibility labels. File: `J/JournalRatingEditor.kt`.

**Calculation rules**
- [ ] Pages read:
  - only from a known start (the first open's saved position is not counted);
  - capped by plausible pace: 4 pages/min for books, 30/min for comics, +3 slack;
  - when events and sessions describe the same reading, the larger counts, not the sum;
  - a session crossing midnight splits its pages and time between days.
  - Files: `J/JournalPageCounting.kt`, `J/JournalStateComputer.kt`.
- [ ] A period's ratings are those of books read in that period, not by entry timestamps. A book read twice is finished in each period it was finished in. File: `J/JournalStateComputer.kt`.
- [ ] Journal books are matched to the library catalog by id, falling back to normalised titles, to get covers and series names. File: `J/JournalStateComputer.kt`.
- [ ] The snapshot is warmed 1.5 s after the library loads so the tab opens ready. File: `A/AppJournalWarmup.kt`.

- 2026-12-11 (slice 20): the logic of this section is ported into `FeatureJournal` from the Kotlin as it was before
  refactor step 4: recording rules (`buildJournalEvent`, `takeBackVisitFinish`, sessions), finishes once per read,
  page counting and its caps, the snapshot and period overviews (summary, calendars' data, hourly and monthly
  buckets, what you read, ratings, most read, matching to the catalog), the formatting, the layout groups, the
  rating editor's values and labels, `RoomJournalRepository` over the GRDB DAOs; all 85 Kotlin tests faithful.
  Dates follow Java's US calendar in the device zone (Sunday weeks); a session across the autumn clock change is
  bucketed as Java does (the repeated 01:00 resolves to standard time, so hour 00 takes 1.5 h of a 00:30 to 02:30
  session). Not ticked: the step-4 changes (unknown sources hidden, the rail order) are line 62, the reader hooks
  line 29, uploads line 34, the warm-up and screens line 58, and nothing ran on the phone.
- 2026-12-11 (slice 62): the step-4 changes are in: journal rows of an unknown source are left out, the period views
  list sources in the rail order (`JournalSourceOrder`), and the local-write sync state comes from the profile.
  Still not ticked, for the same reasons as above.
- 2026-12-11 (slice 58): the Journal tab, the day sheet, the rating editor and the phone Finished screen are drawn in `FeatureJournal` (no top buttons; the day a half-to-full sheet; What you read six rows then Show all on the iPhone, where the Kotlin shows eight; tablet layouts not drawn). Not ticked: phone.

## Lists
- [ ] Lists tab in the rail and drawer. Place row: All, Your lists, Kavita, Grimmory. Counts exclude hidden lists. An old saved "Smart" key opens All; Back from a place returns to All. Files: `L/ListsScreen.kt`, `L/ListsBrowse.kt`.
- [ ] All (overview):
  - the under-way card ("Reading order · book 3 of 5", Next, Continue);
  - Pinned, in pin order;
  - Your lists in one row with "See all";
  - one sideways row per server: lately opened first, then by name, 12 max, "See all N";
  - "N lists hidden · What Lists shows".
  - Files: `L/ListsBrowse.kt` (`overview`), `L/ListsCells.kt`.
- [ ] Place page:
  - kind tabs with counts (Smart, Reading lists, Collections, Magic shelves, Shelves);
  - Sort: Name (A to Z), Recently opened, Most books, Year (Kavita only);
  - Show as rows or covers, remembered per place;
  - Recent (up to 6);
  - by Name: letter headings, plus a letter strip past 20 lists (non-Latin first letters get their own letters after Z);
  - Read through (every book read) and Hidden folds at the end. The list Finished never folds away.
  - Files: `L/ListsBrowse.kt`, `L/ListsParts.kt`, `L/ListPreferences.kt`.
- [ ] Long-press menu on a list: Pin to the top / Unpin; Hide from Lists / Show again; Select several; Edit (greyed with a reason for Stalled, Finished or someone else's list). Selection bar: Select all, Pin, Hide; Hide's toast has Undo. All of this is device-local. Files: `L/ListsParts.kt`, `A/ListsRoute.kt`.
- [ ] Pinning a hidden list shows it again; hiding a list unpins it. File: `L/ListPreferences.kt`.
- [ ] What Lists shows (side sheet), per server:
  - "Lists other people share" / "Public shelves of other people";
  - Collections;
  - empty lists/shelves;
  - Lists you have read through: At the end / Hide / With the rest;
  - hidden lists, each with Show.
  - File: `L/WhatListsShowsSheet.kt`.
- [ ] Search: list names (match highlighted), plus "Books in your lists" with where each book is ("In X, 2 of 18 · Y"). Files: `L/ListsBrowse.kt` (`search`), `K/AppListRow.kt`.
- [ ] Own lists:
  - Want to read is built in, always first, and cannot be deleted (Delete only empties it);
  - Stalled is computed: in progress by the library's one reading status, not opened for 21 days, every source, shown only while it holds a book;
  - Finished is computed too (2026-12-26): every finished book, the last one first, with your stars; a Kavita series is one entry once all its issues are read, with the average of its rated issues, and a tap opens the series. Last of your own lists in every order, not shown while empty, no greyed covers, checks or Hide finished;
  - user lists (name, description) mix all sources.
  - Files: `L/UserListStore.kt`, `L/UserListBooks.kt`, `L/UserListModels.kt`.
- [ ] Each entry keeps a copy of title and cover, so a book removed from the library still shows, greyed. Files: `L/UserListModels.kt`, `L/UserListPage.kt`.
- [ ] Orders: Your order (numbered; the only order that is a reading order), Date added (newest first), Title, Published (oldest first, undated last; smart lists only). File: `L/UserListBooks.kt`.
- [ ] List page:
  - cover mosaic, name, description, facts "14 books · 6 read";
  - Continue or Read;
  - Change filters / Add books / Edit;
  - Order chip and "Hide finished" chip;
  - per-list Filters panel that only narrows what shows;
  - cover grid with numbers and finished checks, "Next ·" marker;
  - long-press to select;
  - empty-state copy per list kind;
  - the page waits 500 ms before closing a list it can't find.
  - Files: `L/UserListPage.kt`, `A/ListsRoute.kt`.
- [ ] Editor:
  - name and description;
  - order, with a line explaining what Read next does;
  - drag to reorder, or a row menu: Move up, Move down, Move to the top (moving switches the list to Your order);
  - remove books;
  - Delete with confirm;
  - nothing saves until Done; Cancel discards.
  - File: `L/UserListEditor.kt`.
- [ ] Undo after removing books: removed books go back first, then the old order is restored. File: `A/AppListsModule.kt`.
- [ ] Add to list sheet:
  - Want to read, then your lists, then server lists (only when every item belongs to that server);
  - checkbox per list, ticked only if every item is already in it; ticking saves immediately;
  - for one book in an ordered list, shows "Number 7 of 14";
  - New list at the end;
  - Kavita books show the note "Also on Kavita's Want to read".
  - Files: `L/AddToListSheet.kt`, `A/AddToListHost.kt`.
- [ ] New list dialog: name first (focused); "Keep it" choice of On this device / On Kavita (a reading list) / On Grimmory (a shelf), each row with an explanation. The New menu offers List, Smart list, Import a reading order. Files: `L/NewListDialog.kt`, `A/ListsRoute.kt`.
- [ ] Read next follows the list when a book was opened from a Your-order list:
  - picks the next unread book from any source;
  - Finished shows "Up next in X · 7 of 14";
  - opening the book from anywhere else clears the context;
  - the context survives process death if the same book reopens first.
  - Files: `A/ListsRoute.kt`, `A/AppReaderListContextSaver.kt`.
- [ ] Under-way order = the list opened most recently that still has an unread book. Home card follows it: "Next in X · 7 of 14", "Then A, B", but only if the last book read was finished, is in that order, and the next book is from this library. Files: `L/UserListBooks.kt`, `L/HomeReadingOrder.kt`.
- [ ] Keep the next 3 downloaded (switch on own lists and Want to read):
  - queues the first 3 unread server books in list order;
  - runs 1 s after the lists, library or reading change;
  - each book is requested once per app run, with no toast;
  - status line names what is ready and what is on its way;
  - finished books are never deleted.
  - Files: `L/ListDownloads.kt`, `A/AppListDownloads.kt`.
- [ ] List finished: finishing the last unread book of an order opened from it shows a card over Finished:
  - mosaic, dates, figures (books, series, time read, days);
  - "It goes in your journal for <Month>";
  - "Delete the list", Done;
  - shown once per list as it is (same books); kept even after the list is deleted.
  - Files: `L/FinishedLists.kt`, `A/AppListFinished.kt`, `J/JournalFinishedLists.kt`.
- [ ] Smart lists:
  - rules with all/any and groups one level deep;
  - fields: Author, Series, Genre, Tag (grouped Set in / When / About), Mood, Language, Publisher, Pages, Published year, Status, Last read, Added, Format, Grimmory shelf, Downloaded*, Source*, Library (* = device-only);
  - How many: 10 / 25 / 50 / every match; Sort by;
  - live matches beside the form on Expanded windows;
  - per-rule match counts;
  - names the rule that leaves nothing matching.
  - Files: `L/SmartLists.kt`, `L/SmartListEditor.kt`, `L/SmartListEditorParts.kt`, `L/SmartListRuleSheets.kt`; rules in `core/model` `ListRules.kt`.
- [ ] Save as list from library Filters keeps the filter picks plus their rules, so "Change filters" reopens them. Text encoding: rules, then `limit=`, then filter lines. Files: `A/AppSmartListSave.kt`, `A/AppListLibraryModes.kt`.
- [ ] Add books opens the library in "add" mode; picked series expand into their issues. Done adds the picks and removes books that were unpicked. File: `A/AppListLibraryModes.kt`.
- [ ] Server lists (stored in Room `server_lists`; refreshed when Lists or Add to list opens, at most every 5 minutes; failures are silent and keep the cached copy; offline display):
  - Grimmory shelves: no Your order, server-first changes, rename sends icon/public back, error toasts;
  - Grimmory magic shelves: rules converted both ways; unreadable rules show "change them in Grimmory's web app";
  - Kavita reading lists: ordered; reorder around issues the library lacks; owner vs promoted;
  - Kavita collections: series, read-only when promoted by others; removing the last series deletes the collection.
  - Files: `L/ServerShelves.kt`, `A/AppListsModule.kt`, `A/KavitaReadingListClientAdapter.kt`, `L/CollectionSeries.kt`; details in `LISTS_PLAN.md`.
- [ ] Kavita Want to read mirror: adding a book adds its series on Kavita; the series comes off only when none of its books is left in Want to read. One-way (app drives Kavita). File: `L/WantToReadMirror.kt`.
- [ ] `.cbl` import (any file type allowed):
  - matched by normalised series (case, leading "the", year and punctuation ignored) plus issue number ("007" = "7" = "7.0"); an agreeing volume or year breaks ties;
  - unmatched issues stay as placeholders "Not in your library";
  - toast "Imported 22 of 24 issues; 2 aren't…".
  - Files: `L/CblImport.kt`, `A/AppCblImport.kt`.
- [ ] Book page "In your lists": every list holding the book except Stalled and Finished; "Number 6 of 14 · Read next follows this list". File: `L/UserListBooks.kt`, `A/AppBookPageLists.kt`.

- 2026-12-11 (slice 21): the logic of this section is ported into `FeatureLists`: list models and stores, smart lists
  and their rules, reading orders and keep-downloaded, server shelves with the refresh cooldown, the Kavita Want to
  read mirror, CBL import, the browse model and cells; all 60 Kotlin tests. Not ticked: the app-side integration
  (server mirroring, CBL import flow, Add to list host) is line 37, the screens line 59, and nothing ran on the phone.
- 2026-12-11 (slice 59): the screens of this section are drawn in `FeatureLists`: the Lists tab, search, a list's page
  pushed in the tab, the long-press menus and selection, the editors and rule sheets, Add to list, the New list dialog
  and What Lists shows (place pages as tiles; tablet layouts not drawn). Not ticked: the hosts, store writes, toasts and
  Undo are line 37 and 46, and nothing ran on the phone.
- 2026-12-12 (slice 37): the app-side integration is ported into `AppCore` (the `AppListsViewModel` owner with its five
  observed flows, ordered device writes, per-store server writes with Want-to-read mirroring and the failure toasts, the
  library adding and Change-filters modes, smart-list save from filters, list destinations in rail order, CBL import from
  a file URL, keep-downloaded, finished lists, the home reading order, book-page memberships and the reader's list
  context), pure rules into `FeatureLists`. Not ticked: the hosts that mount them are line 46, and nothing ran on the
  phone.

## Downloads
- [ ] Download states: Queued, PausedConnectivity ("Waiting for <server>"), Running, Canceling ("Stopping after this file"), Completed, Failed, Canceled. Only one active entry may track a given item. File: `D/DownloadEntry.kt`.
- [ ] Enqueue rules:
  - a Kavita or Stump series expands to its issues;
  - files already on the device are skipped ("…is already on this device");
  - a batch may not mix sources ("Pick books from one source…");
  - a book already queued is refused;
  - toasts "Downloading X" / "Downloading N files".
  - Files: `D/RemoteDownloadQueueController.kt`, `M/core/model/RemoteDownloadActionItems.kt`.
- [ ] Worker:
  - files download in order; already-completed files are skipped, so a rerun resumes;
  - checks for cancel between files;
  - a system stop puts the entry back to Queued; a user cancel ends Canceled;
  - an error ends Failed with its message;
  - post-download side effects run after each file (progress sync, cover backfill once the reader is idle); a failing side effect does not fail the download.
  - Files: `D/RemoteDownloadWorkerRunner.kt`, `A/RemoteDownloadQueueWorkSupport.kt`, `A/DownloadedRemoteCoverCacheBackfillSideEffect.kt`.
- [ ] Start, pause and resume by server reachability: an entry pauses while its source is offline; on launch the server is checked if its state is unknown; on reconnect the queue is rescheduled. Files: `D/RemoteDownloadQueueController.kt` (`ensureScheduled`), `A/AppRemoteDownloadController.kt`.
- [ ] Downloads button: a progress ring over the current run (active entries plus those completed since the oldest active one was queued); spinning until the first file completes; a dot when something failed and nothing is running. File: `D/DownloadEntry.kt` (`buttonState`).
- [ ] Downloads sheet:
  - summary "1 downloading · 2 waiting";
  - sections Downloading / Waiting / Couldn't download / Finished; finished grouped Today / Yesterday / Earlier;
  - Stop on the running entry;
  - Try again and Remove (deletes the files) on failed or canceled ones;
  - Read on a finished single book; a row opens the book page;
  - "Clear list" keeps the files;
  - empty state.
  - Files: `D/DownloadsSheet.kt`, `D/DownloadsSheetModel.kt`.
- [ ] Completed entries are auto-cleared from the list after a run. Deleting a downloaded file hides it at once, with an Undo toast; the real delete happens when the toast leaves. "Download again" for a broken file. File: `A/AppRemoteDownloadController.kt`.
- [ ] Offline availability: downloaded server comics (CBZ/CBR) read from the local archive. Diagnostics: not connected, file gone, no pages, still loading. Files: `A/DownloadedRemoteComicPageSource.kt`, `A/RemoteDocumentDownloadRepository.kt`.
- 2026-12-09 (slice 24): the logic of this section is ported into `FeatureDownloads` (entry states and the one-active-entry rule, enqueue rules, the worker, `ensureScheduled`, the button state, the sheet model, the download repository and local availability); the 48 Kotlin tests are faithful. iOS differences: WorkManager is an in-process scheduler on the application scope (KEEP, waits for a network, no rerun of a stopped task; downloads run only while the app runs), and a cancel before the worker's first read stores Queued. Not ticked: the sheet is line 57, the app controller (auto-clear, Undo, Download again) and the reconnect wiring are later `AppCore` lines, cover backfill is line 31, and nothing ran on the phone.
- 2026-12-11 (slice 62): refactor step 4e is in: a stored batch with any row from a server this build does not know is
  hidden whole (from the sheet, the button states, scheduling and retries) and kept on disk; local availability
  picks the read cache by the item's source. Not ticked, as above.
- 2026-12-12 (slice 31): the cover backfill side effect is ported into `AppCore` (CBZ, CBR, EPUB, the PDF first page;
  deferred once per book while a reader is open). Settings' cover preload, cancel, retry and clear logic too
  (`AppCoverPreloadController`). Not ticked: nothing is wired until lines 38 and 45.
- 2026-12-12 (slice 57): the Downloads sheet is drawn in `FeatureDownloads` (the kit's half-to-full sheet; summary,
  sections, day groups, Stop, Try again, Remove, Read, Clear list, the empty state; a row opens the book page over it).
  Not ticked: the Downloads button and its ring, the controller's actions and the host are later app lines; nothing ran
  on the phone.

## Settings
- [ ] Hub groups:
  - Appearance › Theme (current label plus a mini-cover preview);
  - Sources › Kavita / Grimmory / Stump (status: Connecting, Syncing, Not connected, Offline, Checking, "Synced 09:12", Connected), then Reading progress sync;
  - Library › Filter chips ("8 in Kavita…"), Tags (when available), Source order;
  - Reading › Translation (when the service exists);
  - About › Version, Check for updates daily, Open-source licenses.
  - Files: `S/SettingsHub.kt`, `S/SourceSettingsEntry.kt`.
- [ ] Layout: Expanded windows keep the hub as a 320 dp side column; narrower windows push the page over the hub with a back arrow and the predictive back gesture. The open page survives process death by key. Files: `S/SettingsScreen.kt`, `S/SettingsLayout.kt`, `S/SettingsPage.kt`.
- [ ] Source page, connected:
  - Server group: address, "account · backup address", Connected/Offline/Checking pill, Edit (form in place);
  - Library group: Sync now (progress bar and step label) with Fast sync in the ••• menu; Cached covers with Preload / Cancel, Remove cached covers in •••; a failed-covers row with Retry and per-cover reasons;
  - Reading defaults per library: direction (LTR/RTL in words) and Paged/Scroll; defaults LTR and Paged; a book or series choice in the reader wins.
  - Files: `S/SourceSettingsPage.kt`, `S/SourceLibraryGroup.kt`, `S/ReadingDefaultsGroup.kt`, `S/direction/`, `S/mode/`, `S/SyncProgressFill.kt` (the bar never goes backwards).
- [ ] Source page, not connected: the sign-in form only. File: `S/SourceSettingsPage.kt`.
- [ ] Sign-in form:
  - fields Name, Server URL, Backup URL (optional; tried when the first doesn't answer), Username, Password (shows "Saved" when a session is stored; Show/Hide);
  - Connect / Reconnect;
  - two columns on wide windows;
  - Connect is enabled only when name, URL and user are filled and there is a password or a stored session.
  - Files: `S/ServerConnectionForm.kt`, `S/SourceSettingsEntry.kt`.
  - Note: the default URLs are hard-coded LAN/VPN addresses in `S/SettingsScreen.kt:38-42`.
- [ ] Reading progress sync page:
  - "Everything is uploaded"; or a pending count "since date", "Last tried", Retry now;
  - per-source rows per book (Progress, N reading sessions, journal entries), Waiting/Failed, last error;
  - "No longer in your library" section with "Keep on this device".
  - File: `S/SyncStatusSettingsPage.kt`.
- [ ] Filter chips page: tab per source; drag to reorder panels; switch to hide; Reset. File: `S/FilterChipsSettingsPage.kt`.
- [ ] Source order page: drawn by `feature/navigation/.../DrawerOrderSettingsGroup.kt`. The Tags page comes from the library and Translation from `feature/translation`; both are outside my scope.
- [ ] Theme page: groups Device (System Dynamic) / Light / Dark; tiles with mini-covers; description of the chosen theme. File: `S/ThemeSettingsPage.kt`.
- [ ] Licenses: parsed from the bundled `THIRD_PARTY_NOTICES.md` (components are `##` headings before the first `---`, license texts after it); a row opens one notice; Back returns to the list. File: `S/LicensesSettingsPage.kt`.
- [ ] Theme persistence: DataStore (migrated from SharedPreferences) plus a synchronous startup SharedPreferences cache so cold start reads the theme. Unknown value → System Dynamic. File: `S/SettingsPreferencesStore.kt`.
- 2026-12-08 (slice 19): the logic of this section is ported into `FeatureSettings`: `ThemeMode`, the preferences store and coordinator, the source and sync-status values and labels, the first-sync states, page keys, the notice parsers, the reading-defaults rows, the default server URLs and the form-layout breakpoints; 49 of the 52 Kotlin tests are faithful, 3 kept by name as disabled. iOS differences: System Dynamic is `system`, labelled System, following the phone's appearance (no dynamic colour); the store has no legacy SharedPreferences and no migration (no older iOS install); `settingsUsesSidePane` is not ported (the phone pushes every page). Not ticked: every screen, the bundled notices file and the theme wiring are line 60, the sync-settings projection line 46, and nothing ran on the phone.

## Updates (in-app updater; almost all of it has no meaning on iOS)
- [ ] Checks GitHub `releases/latest` for `bostannnn/yabai`: unauthenticated, ignores pre-releases, requires an APK asset. Release notes = bullet lines as plain text. Version comparison is dotted, ignoring a `v` prefix and suffixes. Files: `U/GitHubReleaseSource.kt`, `U/AppRelease.kt`. **iOS: replaced by App Store / TestFlight.**
- [ ] Automatic check: 2 s after the library settles; every 20 h after a success, 1 h after a failure; never on debug builds, the first launch, or when switched off. The offer is shown once per version and launch; Later suppresses that version. Files: `U/AppUpdateController.kt`, `U/AppUpdateHost.kt`, `U/AppUpdatePreferencesStore.kt`.
- [ ] Download with progress, SHA-256 check against GitHub's digest, signature, package-name and version-code checks, 2× size free-space check, "Install unknown apps" permission flow, PackageInstaller session, error dialogs. Files: `U/AppUpdateDownloader.kt`, `U/AppUpdatePackageChecks.kt`, `U/AppUpdateInstaller.kt`, `U/AppUpdateCopy.kt`, `U/AppUpdateDialogs.kt`. **Meaningless on iOS.**
- [ ] Possibly worth keeping on iOS:
  - "Updated to X" notice for 6 s after an update, with a "What's new" sheet;
  - Settings › About › Version row;
  - updater dialogs never shown inside readers.
  - Files: `U/AppUpdateHost.kt`, `U/AppUpdateSettingsRows.kt`.
- 2026-12-12 (slice 60): the hub and every page are drawn in `FeatureSettings` (`SettingsScreen`): pushed pages with
  Back and the back swipe, the one-column sign-in form with saved-password content types, the server page connected and
  not, Reading progress sync, Filter chips with tab pills and drag handles, Source order, Theme with all eleven themes
  and System, About with Version (no update check) and an iOS licences list of what the app bundles (11 components).
  iOS differences: no two-pane layout; the pages' sub-state is not restored after a killed process (only the page key).
  Not ticked: line 46 wires the data and actions, and nothing ran on the phone.
- 2026-12-25 (Loop, Settings and sources): the lines above describe the old pages. A server's page now lists its actions as rows, and
  Edit account, Cached covers and Reading defaults are pages over it (`SourceSettingsPage.kt`, `SourceActionRows.kt`,
  `CoverCachePage.kt`, `ReadingDefaultsPage.kt`; `SourceLibraryGroup.kt` and `ReadingDefaultsGroup.kt` are gone). First launch and
  adding a server share one page frame. Built and walked in the simulator; not ticked, because nothing ran on the phone and the Codex
  review is open.

## First launch / onboarding
- [ ] Shown only on a fresh install that has not answered it; an update over an older version never shows it. Stored in SharedPreferences. File: `A/SourceStartRoute.kt` (`firstLaunchPending`).
- [ ] "Where are your books?":
  - servers not yet connected, in source order, with blurbs;
  - "Files on this device" (import EPUB, PDF, CBZ or CBR);
  - "Not now" with "You can connect more servers later in Settings";
  - the same flow is reused for "Add a server" (back arrow) and "Connect" on an empty library (opens straight on that server).
  - File: `S/SourceStartFlow.kt`.
- [ ] Connect page:
  - "Connect X" form without Name and with a full-width Connect; backup-address note;
  - after sign-in, the first sync starts: "Getting your library" with a bar, "The library didn't sync" + Try again, "Your library hasn't synced yet" + Sync now, "Your library is here" (+ warning);
  - Open library, Connect another;
  - the first connected server opens at app start.
  - Files: `S/SourceStartFlow.kt`, `S/SourceStartModel.kt`, `A/SourceStartRoute.kt`.
- 2026-12-12 (slice 60): `SourceStartFlow` (first launch and Add a server) is drawn in `FeatureSettings`: the choices,
  the Connect page with its full-width Connect, the first sync's states into Open library, Not now; Files on this device
  calls the host, which presents `.filesImportPicker(isPresented:onPick:)` (any type, one file) and hands the URL to
  `DataLocal`. Not ticked: the `firstLaunchPending` gate and the routing are line 46; nothing ran on the phone.

## Local file import
- [ ] System file picker (any type), then a persistable read permission. The file is referenced by URI, not copied (inferred). Files: `A/UnifiedReaderRoute.kt` (`importDocumentIntoApp`), `A/AppViewModel.kt` (`onDocumentImported`).
- [ ] Detection order:
  - EPUB checked for `mimetype` and `META-INF/container.xml`; title, author, description and cover come from the OPF;
  - PDF validated, title = file name;
  - CBZ/CBR codec picked by extension first; pages are image entries in natural sort order, skipping `__MACOSX` and dot-files; ComicInfo.xml gives series, issue, volume, number, writer, summary; an archive with no pages is rejected.
  - Files: `A/LocalDocumentImportProbe.kt`, `A/LocalDocumentSupport.kt`.
- [ ] Afterwards: toast "imported" or "unreadable file"; the app opens the Local library on the item. Re-importing the same URI refreshes its cover. Delete an imported item. One-time migration from a legacy prefs store into Room. Files: `A/ImportedItemDeletionService.kt`, `A/ImportedComicArchiveBootstrapper.kt`.

- 2026-12-10 (slice 27): detection, metadata, covers, the store and deletion are ported into `DataLocal`, the
  Kotlin tests faithful. iOS differences: the picked file is copied into the app (Decisions 2026-12-07 and slice 27),
  not referenced by URI; no legacy migration. Not ticked: the picker, the toasts and opening the item are later
  lines (36, 46, 60), and nothing ran on the phone.

## UI component kit (core/ui-components, `K/`)
- AppAnchoredCard: card placed at an on-screen anchor (e.g. a text selection), below or above it, no scrim.
- AppBookRow / AppBookRowNumber / AppBookRowLine: book row with a 40 dp cover, optional number slot, trailing slot.
- AppBookType / AppCoverShape: serif "book face" for book titles (comics stay in the UI font); bound-book cover shape and shadow; comic pile shape.
- AppButton / AppTonalButton: filled primary and quiet tonal pills.
- AppCheckRow / AppCheckBox: multi-select value row with count and share bar; 20 dp box.
- AppChip: 36 dp filter/sort pill, with long-press support.
- AppControls (AppCheckbox, AppSwitch, AppSlider): basic controls; 18 dp pill slider.
- AppCoverStack: series as fanned covers (up to 3) with a name.
- AppDialog / AppDialogConfirmButton / AppDialogDismissButton: card dialog with optional icon; destructive variant.
- AppDivider: hairline.
- AppDrawerItem: drawer destination row with an accent pill badge (e.g. update version).
- AppEmptyState: line drawing of books on a shelf, title, body, action.
- AppFloatingPanel: edge panel / anchored card / bottom sheet depending on window width.
- AppFormRows (AppFormRow, segmented form row): label plus control, adaptive.
- AppGlass: haze blur linking content and chrome.
- AppGround: character theme ground pattern; filled rail selection colour.
- AppIcons: Material Symbols Rounded vector set.
- AppLaunchSplashHold: holds the splash while skeletons show, up to a max.
- AppLayout: gutters 16/24, content top 8, gaps, inset 20, sheet 400, list pane 320.
- AppLetterGrid: A–Z keys grid to jump in long lists.
- AppLetterStrip: side index strip.
- AppListCover: 1–3 books show the first cover whole; 4+ a 2×2 mosaic.
- AppListRow (+ highlighted search text, row divider): list as a row.
- AppMenu / AppMenuItem: popup menu; items may have a supporting line.
- AppNavigationRail: 88 dp rail with pill items and badges.
- AppPanel: the single container (replaces Card/Surface).
- AppPanelHeader: Back / title / Close header for panels and sheets.
- AppPress: press scale; pill-to-square corner morph.
- AppProgress: linear determinate/indeterminate progress; thin pill bar.
- AppRangeSlider / AppHistogram: range on one track with histogram bars.
- AppReorder: drag-to-reorder for a Column.
- AppScreenHost: screen transitions (fade-through, shared axis) and predictive back scrub.
- AppScreenTitle: large title only where the title is content.
- AppSearchField: pill search field; can act as a door that opens search.
- AppSearchPanel: Spotlight-style centred search.
- AppSectionHeading: heading with a count above a grid.
- AppSegmentedRow / AppSegment: single-choice track.
- AppSettingsList (AppSettingsGroup, AppSettingsRow, AppGroupLabel, row divider): grouped settings rows.
- AppSheetLayout: modal bottom sheet, 28 dp corners, handle.
- AppSheetSections (AppSheetLabel, AppSheetDivider): sheet section labels and dividers.
- AppSideSheet: end-docked modal; bottom sheet on Compact.
- AppSkeleton: shared-clock loading pulse.
- AppSnackbar: transient notice.
- AppStatusPill: dot plus word, tones Good / Neutral / Problem.
- AppTabPill (+ count formatting "1,474"): tab as a pill.
- AppTextField: the one text input.
- AppTileGrid: few-choice tiles.
- AppTimeline: vertical timeline of piles and periods.
- AppToast: one toast at a time; icons Done, Unread, Download, Removed, Added, Back, Error; 4 s, or 6 s with an action or for errors; onDismissed drives deferred deletes; the latest host draws it above sheets.
- AppTopBar / AppTopBarCentredRow: floating glass top bar, see-through until content scrolls under it; centred search slot.
- AppWindowInsets: system bar and cutout insets.
- AppWindowSize: width Compact <600 / Medium <840 / Expanded; height Compact <480 / Medium / Expanded ≥900; only the rail uses height.
- 2026-12-08 (slice 47): ported into `YabaiUI` (part 1): AppLayout, AppIcons, AppGround, AppGlass, AppPress, AppDivider, AppSkeleton, AppScreenTitle, AppSectionHeading, AppButtons, AppControls, AppTextField, AppSearchField, AppChip, AppStatusPill, AppProgress, AppBookType, AppPanel, AppPanelHeader, AppSheet, AppSheetSections, AppSideSheet, AppTopBar, AppTopBarCentredRow, AppScreenHost, AppSegmented, AppMenu, AppDialog, `appCount`; plus `AppTabBar` (iPhone only). Not ported: AppNavigationRail, AppDrawerItem, AppWindowSize, AppWindowInsets, AppLaunchSplashHold. The rest is line 48.
- 2026-12-08 (slice 48): the rest ported into `YabaiUI` (part 2): AppSettingsList, AppFormRows, AppCheckRow, AppListRow, AppBookRow, AppListCover, AppCoverStack, AppCoverColors (`core:ui-theme`), AppTileGrid, AppLetterGrid, AppLetterStrip, AppTimeline, AppAnchoredCard, AppRangeSlider, AppReorder, AppEmptyState, the AppTabPill view, AppSearchPanel (whole-screen on the phone), AppFloatingPanel (bottom sheet in portrait, 360 right-edge sheet in landscape), AppToast (4 s, 6 s with an action or for errors; the latest host draws it), AppSnackbar (action colour from the caller until the system has `inverse-primary`). Not checked on a device: gestures, VoiceOver, motion.

## Theme system
- [ ] 12 selectable themes (System Dynamic and eleven named) plus 2 hidden legacy ones (Light → Paper, Dark → Graphite). Storage values must never be renamed. File: `S/ThemeMode.kt`.
  - 2026-12-08 (slice 9): `tokens.json` holds 8 of the 11 concrete themes; Terminal 95, Crimson Court and VHS Night are missing from the system (open question in `IOS_PORT_PLAN.md`). The 8 are generated into `YabaiUI` and their 25 base colours match `UnifiedReaderTheme.kt`.
  - System Dynamic (Android dynamic colour; falls back to Paper/Graphite by device mode);
  - Paper, Graphite, High Contrast, OLED Reader, Sepia Reading, Terminal 95, Crimson Court, Panel Pop, Blueprint, VHS Night, Detective File.
- [ ] Each theme is a Material 3 colour scheme mapped to semantic colours: reader = primary, sync = secondary, source = tertiary, plus surfaces and reader chrome/scrim/canvas; `surfaceCard` is computed at 1.2:1 contrast. Files: `A/ui/theme/UnifiedReaderTheme.kt`, `T/UnifiedReaderThemeTokens.kt`, `T/CardStepColor.kt`.
- [ ] Five "character" themes add a ground pattern (DotGrid, Scanlines, Grid, Grain; Crimson Court has none), an accent label colour, an accent bar edge and a filled rail selection. All others are "quiet". Files: `A/ui/theme/UnifiedReaderTheme.kt`, `T/UnifiedReaderThemeCharacter.kt`, `K/AppGround.kt`.
- [ ] Typography: Manrope variable font (weights 200–800, Cyrillic) for UI chrome; system serif for book titles. Radii: cover 6, control 12, container 20. Files: `A/ui/theme/UnifiedReaderDesignTokens.kt`, `K/AppBookType.kt`.
  - 2026-12-08 (slice 47): Manrope bundled and registered in `YabaiUI` with its weight axis; every text style renders its token line height (tested); system serif for book titles. Not seen on the phone yet.
- [ ] Cover-derived colours: ambient tints, accent with a 4.5:1 contrast fallback, `AppCoverAccentTheme` used by the reading card, book page, reader and Finished screen. Files: `T/AppCoverColors.kt`, `T/ReaderPageColors.kt`.
- [ ] Motion: 3 springs, fade-through and shared-axis timings, predictive-back constants, press scale. File: `T/AppMotion.kt`.
  - 2026-12-08 (slice 47): the springs and press scale are in `AppMotion.swift`; screen transitions and Back are the system's `NavigationStack`.
- [ ] Per-theme launch splash (Android 13+); transparent system bars; window background = theme background. Files: `A/ui/theme/AppLaunchSplashTheme.kt`, `A/ui/theme/AndroidThemeMode.kt`.
  - 2026-12-12 (slice 44): the theme is ported: every `ThemeMode` resolves to a generated theme (`FeatureSettings`,
    `ThemeMode.appTheme(systemIsDark:)`; Terminal 95, Crimson Court and VHS Night fall back to Graphite until the
    tokens have them), `.unifiedReaderTheme(mode)` is the root (ground behind the safe areas, the status bar's scheme
    for fixed modes, System following the phone), `AppTheme.semanticColors` carries the surface and reader roles (sync
    and source wait for their palette roles), and `AppMaterialTypography` / `AppMaterialShapes` carry the Material
    scale. Character themes come from the tokens; `ThemeCharacterTest` is ported. Seven token values differ from the
    Kotlin by a step (Open questions). Not ticked: the theme picker (line 60), the root's wiring (line 46), no splash
    (an iOS static launch screen), and nothing seen on the phone.
  - 2026-12-13 (slice 71): the iOS launch screen is the splash's static resting pose on the device appearance (Paper or Graphite), as Android before 13; the app icon is the Android adaptive icon. Seen on the simulator; not ticked: phone.
- [ ] Icons: Material Symbols Rounded drawables `ic_*.xml`. File: `K/AppIcons.kt`.
  - 2026-12-08 (slice 47): generated into `YabaiUI` by `ios/scripts/gen-icons.py` from the same 60 drawables, drawn by a Swift path parser.

## (a) Android-specific mechanisms needing another approach on iOS
- WorkManager unique work per download, network-connected constraint, expedited, retry on system stop (`A/RemoteDownloadQueueWorkSupport.kt`). Use URLSession background transfers or BGTaskScheduler, and keep the resume-after-completed-files logic.
  - 2026-12-09 (slice 24): for now `TaskDownloadWorkScheduler` (`FeatureDownloads`), in-process, KEEP and a network wait; background execution is open (`IOS_PORT_PLAN.md`, Open questions).
- DataStore + SharedPreferences: theme, startup cache, first-launch flag, updater prefs, legacy migrations. Use UserDefaults. Room tables (lists, list prefs, server lists, journal, download queue) need SwiftData, Core Data or GRDB.
- SAF `OpenDocument` + `takePersistableUriPermission` for import and `.cbl`. Use UIDocumentPicker with security-scoped bookmarks, or copy into the sandbox.
- PackageInstaller, "Install unknown apps", APK signature checks, GitHub APK updater: drop.
- Haze blur (`K/AppGlass.kt`): use SwiftUI materials.
- Material dynamic colour (System Dynamic): no iOS equivalent; map to light/dark by system appearance.
- `AppCompatDelegate` night mode, SplashScreen API keep-on-screen condition, per-theme splash styles: iOS has a static launch screen, so the theme-coloured splash and skeleton hold need a custom first view.
- Predictive back gesture, `rememberSaveable` / process-death restore, Hilt/ViewModels, `ContentResolver` archive reading (CBR needs a RAR library), BitmapFactory formats (AVIF/HEIC).

## (b) Non-obvious rules found only in tests or comments
- A finish counts again only after the book was started over from its first 10%. A "look" or re-reading the last chapters does not finish it twice. A finish undone on the same visit reverts to STARTED if it was the only event.
- The first open's saved position is not pages read. Page jumps are capped by session time (4 pages/min for books, 30/min for comics). Event and session pages are not double-counted. Calendar weight is minutes, at least 1 for a day with any reading.
- The longest run keeps the earliest of a tie and can cross a month end. The Year run is named by its dates.
- Most read uses finished items only; rating-only entries are excluded; the catalog is matched even when the journal item id is stale.
- Downloads:
  - clearing the list keeps the files, even of a partially completed canceled batch;
  - Remove keeps the entry if a file can't be deleted;
  - a cancel saved after load but before running is honoured;
  - Completed is never overwritten by Canceled or the other way round;
  - side-effect failure still means Completed;
  - the button keeps its fraction while waiting for the server.
- Lists:
  - shelves keep the order and Hide finished chosen locally across refreshes;
  - a book goes on a shelf only after the server accepts it;
  - a new shelf is kept even if adding its books failed;
  - a Kavita reorder moves around issues the library doesn't hold;
  - a promoted Kavita list with no owner name counts as someone else's;
  - a Grimmory magic shelf always counts as yours;
  - a magic shelf can't use Source or Downloaded rules;
  - picking a series in Add books adds its issues in issue order;
  - Recently opened keeps Want to read and Stalled first, and Finished last;
  - a previously saved "rows" choice for Your lists reads as covers.
- Settings: a source with no sync time (installs before 0.17.0) says what Sync does rather than "never synced"; a sync that saved the library but couldn't upload shows a warning, not a failure; System Dynamic gets its own group.
  iOS (2026-12-08, slice 28): the warning text (`progressPushWarningMessage`), the sync time store and the connect and refresh preparation (saved-session reuse, the HTTP warning) are in `AppCore`; the page and the coordinators come later (lines 40 to 42, 46, 60).
- Kit and design: the hard-coded design-system rules are enforced by tests:
  - no raw Material components in features;
  - no new literal dp paddings or corner radii (baselines may only shrink);
  - AppScreenTitle only for content titles;
  - a character theme's ground has OKLab chroma ≥0.04, differs ≥0.045 from every other ground, and its label accent is ≥4.5:1.

## (c) Could not determine
- The server push/merge algorithms for journal entries and sessions (Kavita/Grimmory data modules) and the full `replaceCleanSourceJournalCache` DAO semantics.
- The `ListRules` field operators in detail (`core/model` `ListRules.kt` not read), and the Tags, Source order and Translation settings page contents (other modules).
- Whether imported files are copied or referenced (inferred: referenced by persisted URI, with a zip cache for archives).
- Exact colour values of each scheme (in `UnifiedReaderTheme.kt` and `docs/design/system/project/tokens.json`; not transcribed here).
- `UI_POLISH_PLAN.md`, `UI_REDESIGN_PLAN.md` and `APP_REVIEW.md` were not read in full. `LISTS_PLAN.md`, `THEME_CUSTOMIZATION_GUIDE.md` and the design-system README were.
