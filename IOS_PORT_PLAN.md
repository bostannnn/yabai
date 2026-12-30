# iOS port plan

The live handoff for the native iOS port of yabai, started 2026-12-06. It holds the decisions, how the work is
run, the order of work, the parity checklist against the Android app, the open questions, and a log of what was
discussed. A new agent reads this file first and can continue from "Status" without the chat history.

## Rule: this file is kept current

Before a session ends it updates this file. That covers:

- **Status:** what was done, what is in progress, what is next.
- **Decisions:** every decision made or changed, with the date and the reason.
- **Discussion log:** what was talked through with the user and where it landed, in a few lines per topic, so
  the next agent does not reopen it. Include options that were rejected and why.
- **Open questions:** added when they come up, removed when answered.
- **Parity checklist** (`ios/parity/`): the lines that moved, and corrections found while porting.

The reviewing session (Claude) edits this file and `ios/parity/`. Codex does not; its report says what should
change, and the reviewer applies it.

## Status

**2026-12-30: on a tablet each column of the Journal and of Lists scrolls on its own; the iPad does not do this yet**

- The owner's decision of 30 December, made with Android and passed on by the BookOrbit session: [`layout.md`, "Columns on a tablet"](docs/design/system/project/layout.md#columns-on-a-tablet). It replaces the shared movement of
  28 December. The period line, the switches and the tabs stay fixed. The iPhone and every one-column layout stay as they are.
- **What the iPad does now:** one scroll moves all columns, on the Journal (`JournalScreen.swift`, rows of panels) and on Lists (`ListsScreen+Views.swift`, one `LazyVStack` with one kept scroll position). So this belongs to the same work
  as "the pile in every column" in ["One look for both apps"](docs/design/README.md#one-look-for-both-apps): build the two together, because a column needs its own scroll and its own kept place to pile at its own pace.
- Nothing under `ios/` changed. The owner's order as that session reports it: Android is finished and judged first, then the iPhone and iPad.

**2026-12-29, 16:10: one page says where the current design stands**

- [`docs/design/README.md`](docs/design/README.md) is the first page for any screen (the owner asked for one current reference; a design session wrote it). `ios/AGENTS.md`, which Codex reads, and `LOOP_NATIVE_PLAN.md` follow it now. The studies
  before Loop moved to `docs/archive/design/`. No design value and nothing else under `ios/` changed.
- Its table ["One look for both apps"](docs/design/README.md#one-look-for-both-apps) lists what the iPhone and the iPad still have to take over from Android: no pile on a series' page or beside a filter, the colour behind the iPad's clock and rail,
  the tablet Library, the pile in every column of Lists and the Journal, and Android's opening movements. Nothing of it is started; each needs the owner's word.

**2026-12-29, afternoon: the iPhone's checks run on the owner's Mac only, no longer on GitHub**

- **The owner's decision.** Of GitHub's last 36 iPhone runs 28 failed, 3 were cancelled and 5 passed, and it seldom has a free Mac. `ios.yml` starts by hand only, and `release-apk.yml` no longer tries to
  build the iPhone app (none of the last eight releases had one attached). Android's checks and releases are unchanged. What to run here before a version: `ios/BUILDING.md`, "GitHub Actions". It includes
  `ios/scripts/test-gen-tokens.py`, which finds design values that Android changed and the iPhone has not taken over.
- **The download test had found a real fault.** A download asked about its server twice when both its steps found the server unknown at the same moment. Looking and asking are one step now
  (`RemoteSourceConnectivityStartupCoordinator.checkIfUnknown`); `manyWhoFindAServerUnknownAskItOnce` fails without it.
- **Fixed and seen passing on GitHub:** the download test; the two Lists tests (`ListFlightRenderTests`, `ListPageWideRenderTests`), which need an animation while that Mac has Reduce Motion on, so they ask for motion themselves now; and
  the first launch, whose simulator starts before the build and gets a second try (`ci-smoke.sh`).
- **Still failing there and left alone:** five scrolling tests (`ReaderLoopControlsTests`, two; `PdfPageThumbnailsTest`; `LibraryFoldViewportTests`, two), only on its macOS 26.7.3 with Swift 6.4.2. They pass on this Mac (26.6.2) and
  on GitHub's macOS 27.0.1. The cause is not known. It is not SwiftUI's scrolling on 26.7.3: a small program with the app's own scroll commands passed there with both Swift compilers. So nothing points to a fault in the app, and the
  owner's iPhone has iOS 27.2.1. Also ruled out: a slow Mac, the order of the tests, the SDK, windows off the screen, the display's resolution, Reduce Motion, scroll bars.
- **Checked here after all this:** all 4,662 Swift tests, the installer's and the design values' tests, and the first launch on a new simulator.
- **For whoever starts the workflow by hand:** the Swift tests have to stay on `macos-26`. On macOS 27.0.1 with Xcode 27.3 Apple's `ImageRenderer` still crashes ("no current update to enqueue action to").
- **The Journal follows Android 0.64.2** (the owner's decision of 29 December, passed on by the Android session): a day with nothing but finishes and no reading time is not a day read. No square, no star, not in a run; its books stay
  under Finished. Seen on both apps and not decided: a day's square rounds minutes up while its sheet rounds them down, and reading past midnight can say "Read 23:59" on its first day.

**2026-12-29, later: build 41 driven and measured on the owner's iPhone. No freezes; the owner sees no big problems and wants to finish**

`YabaiUITests/LoopPhoneSpeedTests.swift` drove the installed app with the owner's library (2,190 books in Grimmory, 1,477 titles in Kavita) while Time Profiler recorded the whole phone. It opened no book, so nothing was added to the Journal. The app on the phone was not replaced.

| What | Measured |
|---|---|
| Start until it answers | 0.66 to 0.80 s (four starts; a fifth read 0.14 s and is not counted) |
| Another library, Kavita and back, twice | 0.07 to 0.12 s at a stretch on the main thread, 0.15 to 0.24 s with the test tool's share; the first after a start is no slower |
| A swipe of the pile | at most 0.05 s at a stretch |
| A letter in the search ("cafe") | at most 0.035 s; it finds "Café" |
| First opening of Lists after a start | about 0.25 s at a stretch, 0.47 s in all; again 0.24 s ten seconds later |
| Back to the Library from another tab | 0.10 s at a stretch |
| Fast scrolling, dropped frames in 2.5 s | Journal 0; Library 2 to 3 (about 40 ms together); Lists 6 to 7 (about 86 ms together) |
| Untouched for 5 s | Library next to nothing; Journal 12 % of a core (its moving light) |
| Memory | 305 MB on the Library, 350 MB on the Journal |

- **Small and known, not started.** Lists: a folder that scrolls into view costs 17 to 28 ms on the main thread, about a seventh of it its gradient, drawn by the processor. The first opening of Lists builds the whole catalog of lists there (`AppListsViewModel.initialCatalog`, 156 ms), and a refresh of what is on the device publishes the state while Lists opens (`AppCatalogAvailabilityRefresh`, 60 ms).
- **Not measured:** the readers, since opening a book writes a reading session.
- **How to repeat it.** Build for testing with `generic/platform=iOS`, take `UITargetAppPath` and Yabai.app out of the `.xctestrun` and set `UseUITargetAppProvidedByTests`: then only the test program goes on the phone. A free Apple account allows three such apps there. The owner agreed to remove "Fold trial" for it, and the test program was removed afterwards. The test tool reads the screen about once a second, which costs the app up to 50 ms each time; those samples are left out above, except in the dropped frames. With them, the first opening of Lists and the first return to the Library count as hangs of 0.35 and 0.40 s for Instruments; without the tool they stay at or below about 0.25 s.
- `XCTHitchMetric` always answers 0 for this app. `XCTOSSignpostMetric.scrollingAndDecelerationMetric` works.
- **GitHub's iPhone tests are still red** (run 52477663784, on `595e079a`): eight tests that pass on this Mac, and the first-launch job was cancelled after 15 minutes. See the entry above.

**2026-12-29: build 41 is on the owner's iPhone (code of `7d3c52e6`): the checks for the version, their eight fixes, and search that ignores accents**

Installed at 10:57 with the app's data; it starts and keeps running, nothing else was looked at there. The checks cover everything since build 37 (`e5aa09f3`). The signing still ends on 2 January 2027, 22:47 MSK; it can be renewed from 31 December, 22:47.

- **The review:** one fresh Codex session, eight findings, all real, all fixed in one round ([review and answers](ios/reviews/iphone-build-40-review.md)). Put back for a moment, the old faults failed the new tests in all five bundles. What an owner could have met:
  - A page of Kavita's history or recent updates that comes twice made the sync drop the reading time the other page held. Now that sync fails and nothing is replaced.
  - A book removed from the Journal during a sync could come back in the same sync.
  - Lists handing its words to the Library lost them while the Library was opening for the first time after a start.
  - Picking lists out of a search showed, and with "Select all" also took, lists that weren't found.
  - A cancelled check of a server could show it as reachable over a newer failure, or stop another check's answer.
  - In the search in Lists: the keyboard's Search key opens the first result, an issue that isn't in the library opens the list that names it, and a book shows and is found by its author, a comic by its series.
- **Unit tests:** all 4,654 in 28 bundles pass on the final code.
- **App tests:** 20 on the iPhone simulator and 4 on an 11-inch iPad pass, one to five for each changed screen (Library, its search, a series, Lists, Journal, Downloads, the reader's theme, the dock, the swipe back). Three needed a correction of the test, none of the app: `test9SearchLocalBooks` has its own library now, `testReadingHeaderWalk` scrolls to the end before it measures the last book, and `LoopEdgeSwipeTests` waits a second after the start.
  - An iPad picture showed an empty page while the test tool already found the Library's buttons. The app is not stuck: it works at full load until it draws, 8 to 11 seconds and longer on a new simulator, because the test build makes up 96 books, and the page comes without a touch (7 of 7 starts). `testTabletLibrary` had passed over that empty page; the iPad tests now wait until it is drawn and fail if it stays empty.
- **Walks with the pretend server:** all 24 passed in one run of 29 minutes, on the final code. `testOfflineQueueAndRetry` now ends with a cold start while the server is out of reach: the Library's search finds its book there, so the iPhone doesn't have Android's fault.
- **Told to Android's review session** (no answer asked for): which of these its code may have too. Nothing of it is ported from there.
- **Search ignores accents, after the checks** (the owner, 29 December: "Accents, then install"), as in Android's 0.64.1: cafe finds Café, елка finds Ёлка, in the Library, on a series' page and in Lists, in titles, names, tags and descriptions.
  - `normalizedSearchText` takes letters apart and drops the marks. `searchKey` does it letter by letter, so the marks of a reason keep their place; Latin, Greek and Cyrillic come from a table made once. The coloured letters of a title (`appListHighlightRanges`) match the same way now; before, they missed even ё.
  - The rules of a smart list keep the old comparison (`ruleKey`), as on Android: a rule for "Cafe" doesn't take in "Café".
  - All 4,661 unit tests pass (`SearchAccentsTest` has Android's cases). With 20,000 books a letter costs about 5 ms, the first one 50 to 66 ms. Run again on this code: the four app tests that search (two now type words with accents) and the walk `testOfflineQueueAndRetry`. The other app tests and walks ran on the code before it, which differs only in this matching.
- **Open, for the owner:**
  - Removing a book from the Journal happens on the device only, in both apps: the server isn't told. A later sync brings the book back when the server still has its history. The question under a removal could say so, or the app could remember what was removed.
  - Whether Kavita's reading history still reaches the Journal after a sync. It needs the owner's phone and data and was not looked at.

**2026-12-28, night: search without a tab is built on the iPhone and the iPad, and build 40 with it is on the owner's iPhone (code of `ca747dc2`)**

Built as the mockups show it, Library and Lists. Compared with them on an iPhone 16 Pro simulator and an 11-inch iPad, upright and on its side, with the keyboard up. On the iPhone simulator also with the made-up Kavita library of 21 titles and on a series' page. On the owner's phone it was only installed and started. All 4,648 unit tests pass on the final code.

- **The Library:** Search is the first button of the joined group (`LibraryFilterRow`), on a series' page too. `LibrarySearchLayer` lays the search over the page, which keeps its place. After "Show all" the words lie above the books (`LibraryAppliedSearch`); pressed, they open the search again.
- **Lists:** one field (`AppSearchBar`), `ListsSearch.swift` holds the index and the rows. The last row hands the words to the Library (`PhoneFrame.searchLibrary`).
- **Both faults of the old Lists search are gone,** and six more that only the running app showed:
  - The white area under the keyboard. The page counted the keyboard's height twice. Lists no longer makes room for the keyboard at all (`ListFlightStage`): only the search field takes it, and a drag on the results puts it away. Counting it once was right on the iPhone, but on an iPad on its side a page opened while the keyboard was leaving kept the room, white.
  - Results start at the top from anywhere in the folders, and Cancel goes back to the same place.
  - A press on the field's icon or edge did nothing, only the words took it. Every search field has this from the kit (`AppSearchField`), and none corrects names any more.
  - The first letters showed the found books as covers, without the match marked: the lazy stack kept the rows it had.
  - On an iPad on its side the rail's lower buttons jumped up with the keyboard.
  - There too the keyboard cut the line under the recent covers. Eight stand in the row now, not seven.
  - Cancel in the Library brought a scrolled list back to its top. SwiftUI repeats the last scroll command when the page's edges change under the keyboard, and a finger's own scrolling is no command. At rest the list now makes its place the command (`LibraryFoldState.keepPlace`).
  - "Show all" sometimes closed the search and left the page as it was, in 1 to 4 starts of 14; once Cancel left the search on the screen. The search closes with an animation and the app's state changes right after it without one. SwiftUI then draws from inside the notice of the second change, before its value is stored, and may not come back. The app's whole state (`AppStatePublication`) and the open search (`PhoneFrame.search`) now store the value first and tell the pages after. It isn't only about search: any page could miss a change this way. The trap is in `ios/AGENTS.md`. 14 of 14 starts since.
- **App tests changed** (run since, see the entry above): `LoopAcceptanceTests` (`test9SearchLocalBooks`, needs the copied fixtures), `LoopAccessibilityTests`, `LoopCatalogWalkthroughTests`, `LoopEdgeSwipeTests`, `LoopLibraryPileTests`, `W11PhoneWalk2Tests`, `W1LibraryTests`, `W6MeasureTests`, `WalkSupport`. Run already on the final code, all eleven passed: `LoopJournalListsWalkthrough` `testListSearch` (rewritten), `testSearchGoesOnInTheLibrary` (replaces `testSearchFromLists`), `testPlace`, `testListsEnd`; `LoopLibraryPileTests` `testCancelKeepsThePlace` and `testSearchInASeries` (both new), `testResultsAndPickingBringTheListUp`; all four of `LoopEdgeSwipeTests`.
- **Android moved ahead in one place this port mirrors, and it is not ported** (28 December, from Android's session; its reasons are in the last section of `docs/plans/ANDROID_REVIEW_PLAN.md`). Android prepares each connected library in the background after the start, and opening one no longer computes it on the main thread. The cause there was code that is cold after a start, which Swift doesn't have, and the owner reports no such wait on the iPhone. `AppLibraryStateRecomputeCoordinator.updateState` here still computes a source's shelves and quick list on the main thread when it is opened, except where the source's profile says otherwise. Not measured on the phone: measure the first tap on the big library with the checks for the version, and port it only if it shows.
- **Lists pile on a tablet too since Android 0.63.0;** here they pile only in one column. That belongs to the owner's yes or no on Android's tablet decisions for the iPad.
- **Android's Search is out too** (0.64.0 and 0.64.1, 28 and 29 December). Two differences:
  - Android's writer gave All a Sort of its own (inside each place, pins first, Recently opened at the start). Here All has no Sort: pinned, Your lists, then each server's, recently opened first. The approved design doesn't have it. Its session reports that the owner keeps it there; about the iPhone nothing is decided.
  - Since 0.64.1 both of Android's searches ignore accents (cafe finds Café, ё reads as е). Its session reports the owner's word for it: "make both forgiving". Here both do too since 29 December (the entry above).
- **Checked since, it finds the book:** the Library's search after a cold start with the server out of reach. On Android it found nothing then (fixed in 0.64.1). The cause there (`uiState.sourceItems` stays empty) isn't in the iPhone's search, which works from the loaded catalog.
- **Next:** the checks for the version are done, see the entry above.

**2026-12-28, late evening: the owner approved the search design. Android's part is with its session**

The owner after build 39: "All looks good. Except search. Search in lists looks broken", and "I don't need a separate tab". On the mockups: "Yes, built it. In the list" (28 December), so on a tablet search lies in the list too, not in a panel over it.

- **The design:** the mockups in `docs/design/loop-system/search/` (`python3 build.py`, then open `search.html`; fourteen working devices in Paper and Graphite), and the rules in `AppSearchPanel`, `AppTabBar`, `LibraryHome` and `ListsScreen` in `docs/design/system/`.
- **What changes, in both apps:**
  - No Search tab and no Search button in the dock: Library, Lists, Journal, Settings.
  - Library: Search stands first in one group with Filter and Sort, in the row that stays. Icons on a phone, words on a wide tablet. It grows into the field, and the list's sheet comes up under it. A series' page has the same three buttons and searches its issues.
  - Lists: only the field at the top. While searching, the title and the places step aside; every list is searched, whichever place is open. An end row takes the same words to the Library.
  - One screen for both: the same field with Cancel, the same matching, the same rows. Tags that match are one line of pills, no longer three rows, so more books fit above the keyboard.
- **Faults fixed with it:**
  - With the keyboard up, Lists is white below its tools. Build 38 has it too. Probable cause, not verified: `ListFlightStage` counts the keyboard's height twice.
  - A search started further down the page leaves its results above the visible part. This came with build 39's tools that stay. Android's code has no jump to the top either; it was read, not run.
- The checks for the version wait until search is settled.

**2026-12-28, 20:02: build 39 is on the owner's iPhone (code of `a8a5ed43`): build 38 and the Lists tools that stay. Its checks ran with build 40's**

Build 38 went on at 19:27 (code of `f2e6b669`), build 39 over it on the owner's word ("Install it").

Both were installed with the app's data. The owner's word for the order: "install latest build on device first, i'll check it myself and after that you can run needed checks". It holds everything under "Build 38 carries" below. The app starts and keeps running on the phone; nothing else was looked at there.

- **New in build 39:** on Lists, Search, the places, Sort and the kinds stay above the folders (the owner while looking at build 38: "in lists lets pin upper menu the same way month/year is pinned in journal").
  - `ListsScreen.tools` stands above the scroll view; the cells no longer hold the places and the kinds (`ListsScreenState.synchronize`). At the accessibility text sizes the tools scroll with the page, as in the Journal.
  - Sort moved to the end of the places, an icon on a phone and a chip with its name from two columns on, and the kinds have a line only where there are any. So "Your lists" without smart lists starts at the same height as "All".
  - The reading order under way comes after the places now, as on Android. Before, the iPhone had it above them (decided 7 December); above tools that stay it would have cost a row of folders.
  - The gap under a row that stays fades out (`appStaysAboveScroll`), in the Journal too: the top card's shadow ended there in a straight edge.
  - Tests: `thePlacesAndToolsStayAboveTheRows`, `testListsEnd`, `testPlace`, `testListSearch`, `testSearchFromLists`, `testTabletListsAndJournal`. Android has not been told.
- **Run on 28 and 29 December (the entry at the top):** one Codex review of everything since `e5aa09f3`, one round of fixes, the app tests of the changed screens (Downloads, Library, Journal, Lists), all walks with `--release`.
- **To look at on the phone:** whether Kavita's reading history still reaches the Journal after a sync (see the first item there). The signing still ends on 2 January 2027, 22:47 MSK.

**2026-12-28, 16:42: build 37 is on the owner's iPhone (code of `e5aa09f3`): Remove download, the quieter sync, Undo**

Installed over build 36 with its data, on the owner's word ("Check and install"). The signing still ends on 2 January 2027, 22:47 MSK.

The owner opened the orchestrating session (`local_98e2f20b`) again and asked it to check the build and install it. It writes in `ios/` and keeps this file; the review session (`local_e0af618d`) knows.

- **New since build 36:** Remove download deletes the file at once and Undo downloads it again (R13); opening the book right after it waits for the removal; the Library no longer rebuilds at every step of a sync (100 progress
  reports: 100 rebuilds before, 0 now).
- **The review before the version:** one fresh Codex session, seven findings, nothing that blocks. Four are fixed: Undo asks only for issues that aren't on their way yet, waits for a server that is just being checked, says when the download can't be queued,
  and a long reading order is no longer compared book by book. Three rare ones are left on purpose. [Report and answers](ios/reviews/iphone-build-37-review.md).
- **New walk:** `testRemoveDownloadAndUndo` (24 walks now). Remove download had no app test before.
- **Seen in it, confirms V19:** the message with Undo lies over the upper half of the tab bar.
- **Checked:** 4,627 unit tests in 28 bundles, none failed; all 24 walks with the pretend server in 30 minutes, without a stall.
- **The start on the phone** (one run, 16:50, opened before, no sync in it): the main thread 641 ms in the first five seconds (builds 34 / 35 / 36: 659 / 877 / 729), quiet after about 2 s. All threads 3.0 s of processor time (build 36: 2.7), of which
  about 0.4 s went into fetching Grimmory's lists off the main thread, which build 36's run did not do.
- **The sync on the phone** (one run, 17:39): opened on the Library, the sync began 3 s after the start and was done after 10 s. From second 3 on the main thread worked 0.8 s in all, 54 to 135 ms in most seconds and 303 ms in the last one;
  the longest pause was 0.24 s, once, when the new catalog reached the screen. Build 35's first run after its install, also with a Kavita sync: 5.6 s of main thread spread over seconds 9 to 22, up to 628 ms in one second, longest pause 0.31 s. One run each, so take the size of
  the difference, not the exact numbers. Traces: `/tmp/kavita/b37/sync3.trace`, `/tmp/yabai-ios-review/b35/fresh1.trace` (gone after a restart).
- **How to record a sync without a tap:** the automatic sync only runs with the Library on screen, so start the app with `xcrun devicectl device process launch --terminate-existing --device <id> -- com.example.unifiedreader -top_level Library`.
  The override lasts for that start only and isn't saved. The `--` matters: without it devicectl reads `-t` as its own option. A sync is due 15 minutes after the last one.

**Next, in this order:**

1. The owner's look at build 39, then its checks. The signing has to be renewed between 31 December, 22:47 and 2 January, 22:47.
2. **Build 38 carries three fixes, four small ones and the piles' new end** (on local `main` since 28 December, evening; the owner's word was "Start the fixes"). Each has a test that failed on the old code first. 4,644 unit tests in 28 bundles, none failed. Its review and walks are still to run.
   - **Kavita's paging (E1),** port of `78856423` and the repeated-page check of `c51d8dc2`: series, recent updates and reading history read every page the `Pagination` header announces (`DataKavita/KavitaPagination.swift`). A short, repeated or failed page, or 10,000 rows without the header,
     fails the sync with "Kavita returned an incomplete list. Try syncing again.", and nothing is removed. **Here and not on Android:** the list of reading lists goes the same way (`KavitaListsApi.kt:75` still asks for page 0 only).
     Not known: whether the owner's server announces a total that matches its rows for reading history. If it doesn't, the Journal stops updating from Kavita: look at that after the install.
   - **A book's journal removed during a sync stays removed.** The pull now remembers every book the journal knew (`JournalPull.items`). A book with nothing left at the end gets neither its review nor its events and sessions back. This also covers a review that was still to be sent, and a book with reading history alone, which Android's fix doesn't.
   - **A slow server check can't say Offline after a sync has reached the server** (`RemoteSourceConnectivityPolicy.finishChecking`). **Here and not on Android:** an answer from the server also ends an Offline that was set while the check was waiting. Left out: Android's part for a changed account during a check, which belongs to R5.
   - **Four small visible faults** (the owner's word on 28 December: "Yes, fix them first"), each with a test:
     - **The Downloads ring (V23)** counts the whole batch, each file one part of it with the bytes of the one on its way (`DownloadEntry.fileProgressFraction(sample:)`, as on Android). A file's last sample now stays until the next file reports or the run ends
       (`LiveTransfers.run`), so neither the ring in the sheet nor the one on the toolbar's button runs back between a file's end and the moment the queue has it as saved.
     - **Titles** have room for two lines at every cover size with a title, scaled with the text size (`appTextRoom`); not at the accessibility sizes, where a title may take as many lines as it needs. Before, only Large and Huge had it.
     - **"Follow device" over an open PDF (V5):** the reader's bars change with the phone. Cause: `preferredColorScheme(.dark)`, there for the white clock, overrides the traits of the whole scene, and the scene then never says that the phone switched. With "Follow device" the
       window is darkened instead (`ScreenAppearance`). The phone's setting is also read again whenever Yabai comes to the front. A comic's bars stay dark in every theme, by design. App test: `testLoopReaderFollowsTheDevice`.
     - **The first moment (V22)** has the theme of the last run instead of the phone's (`AppBootstrap.savedTheme`). The system's own launch picture still follows the phone; an app can't change that.
   - **The piles end with their last card on top, and the Journal's Month / Year row stays** (the owner on 28 December, for Android and iOS: "I should be able to scroll until the very last card is on top of the first one", "so i can [scroll a] card and still see month/year toggler").
     Written in the Android session, whose note reached an archived one; the design rules came to `main` with Android's 0.62.0.
     - Journal: `AppCardPile` keeps the room under its last card (`AppCardPileMetrics.room(below:)`), so the page ends at that card's own stop, in Month and in Year. Lists does the same under a sliding drawer (`ListsDrawingRow.roomBelow`), except during a search.
     - The period, its arrows and Month / Year stand above the scrolling panels (`JournalPeriodRow`), on one line from 600 points on. At the accessibility text sizes the row scrolls with the page: it would take half the screen, and no cards pile up there.
     - A short card at the end lies over longer ones; their shadow showed as two faint lines below it and is now covered.
     - Seen on the simulators: Year and Month to the end, Lists with two folders to the end, the iPad upright and sideways (`testJournalPile`, `testListsEnd`, `testTabletListsAndJournal`). Not seen: a library with many lists, the dark themes.
     - **Different from Android:** a change between Month and Year keeps the scroll distance, not the card in front. On the wide iPad grid the panels still scroll plainly, as the design says for iPhone and iPad.
3. **One look for the screens** (V6 to V9, V12 to V14, V19): page headings, Back, empty screens, the message over the tab bar. Mockups for the owner first.
4. Small faults still open: sync options 2 to 4.
5. **The pile only on the Library's front page** ("Let's go with A", the owner in the Android session on 28 December, for both platforms; passed on by the review session, not said here). On the iPhone the series' own pile
   goes; on the iPad there is none beside a filter, a search or In progress, and none on a list's page. The design system first, and only when the owner asks for it here.
6. The Journal's moving light: about 20 ms a frame on the owner's Android tablet for as long as the Journal is open (measured by the Android session). The iPhone draws the same light and took a fifth of one core in the recordings of 27 December.
7. For the owner to decide: reading progress and checks in Contents, the chapter's name above the page; whether the iPad gets Android's other decisions of 0.56.0 to 0.60.0.

**Postponed by the owner:** R5, another server or account (before BookOrbit or a second account). **Never checked on a device:** queue lines 78 to 81 (a second device, interrupted downloads, very large comics, VoiceOver).

**2026-12-28, 14:50: build 36 is on the owner's iPhone (code of `99becbfa`): the chapter marks and the two start fixes**

Installed over build 35 with its data, on the owner's word in the review session's chat. The signing still ends on 2 January 2027, 22:47 MSK; `ios/scripts/install.sh --renew` works from 31 December, 22:47.

- **Checked on that code:** 4,616 unit tests in 28 bundles, all 23 walks with the pretend server, four app tests (among them `testEPUBTurnsAndReopen`), none failed.
- **The start on the phone,** one comparable run each, builds 34 / 35 / 36: quiet after 2.0 / 1.8 / 1.6 s; processor time in the first five seconds 5.1 / 3.3 / 2.7 s; the main thread 659 / 877 / 729 ms. The cover folders take 191 ms instead of 690. Table and caveats in [IOS_REVIEW_PLAN.md](docs/plans/IOS_REVIEW_PLAN.md).

**2026-12-28, afternoon: the chapter is back in the EPUB reader's progress (in build 36)**

The owner missed two things that went in 0.52.0 without a decision, on both apps: the chapter marks on the slider and the pages left in the chapter. They want them on the iPhone too. The look is written down in [LOOP_NATIVE_PLAN.md](docs/plans/LOOP_NATIVE_PLAN.md) under 3.2 and drawn in the mockup; Android builds the same.

- **Marks on the slider** where chapters start (`LoopReaderProgress.ticks`), thinned in a book with very many. EPUB only.
- **"4 / 10 · 5 left in chapter"** under a page, "End of chapter" on the last one, the book's rest while the chapter isn't measured. Nothing in Scroll.
- **A tap-turn takes page, chapter and count from the page on its way in** (`EpubReaderScreenState.frameLocation`). Before, the number was already the new page's and the chapter still the old one's; the first page of a chapter would have flashed a wrong count.
- Checked: 4,612 unit tests in 28 bundles, none failed; seen in the app on an iPhone simulator: the count goes 5, 4, 3, 2, 1, "End of chapter" through two whole chapters and starts again at 5, Scroll shows no line. Not seen: an iPad, right to left in the app, the owner's own books.
- Not run: an app test in Spread on an iPad.
- Open: on a two-page spread the chapter is counted in spreads (Android keeps it that way too). Also lost in 0.52.0 and not decided: reading progress and checks in Contents, the chapter's name above the page.

**2026-12-28: build 35 is on the owner's iPhone (from `d96f2c70`), with both rounds of the review's fixes and the fixes of the review before the version**

Installed over build 34 with its data, on the owner's word in the review session's chat. The signing still ends on 2 January 2027, 22:47 MSK; `ios/scripts/install.sh --renew` works from 31 December, 22:47.

- **The review before the version** (one fresh Codex session over everything since `4cdc7b68`) found ten things, all real, all fixed with a test that failed before. The three that would have held the install: Kavita's Reconnect said it worked and dropped the edited settings; a network change could lose renewed tokens; a sync that began before an edit put the old text back over the review. The table is in [IOS_REVIEW_PLAN.md](docs/plans/IOS_REVIEW_PLAN.md), "Phase 2 log". Four of them may also be in the Kotlin; they wait in `ANDROID_REVIEW_PLAN.md`.
- **Checked on the final code:** 4,605 unit tests in 28 bundles, none failed; all 23 walks with the pretend server; eleven app tests on one simulator.
- **Not checked by an app test:** bulk selection, the Journal's pile and the import sheet (their tests need a prepared simulator, or failed on build 34's code too). V2, V3, V4, V11, V17 and V21 were never seen on a simulator: they need taps, so the owner's look is the first one.
- **The start:** build 34's fresh start is recorded: the app is busy for about 2 seconds (about 5 seconds of processor time over all threads, 0.6 on the main thread), then quiet. Most of it is reading the catalog, decoding covers and asking the disk about cover files.

**The two rounds of fixes.** Another session ran it: the owner chose, Codex wrote, three Opus reviews with one fix round each. The full table, with the proof for each, is in [IOS_REVIEW_PLAN.md](docs/plans/IOS_REVIEW_PLAN.md), "Phase 2 log".

**Round 2** (the night of 28 December, high and medium bugs only; five Opus reviews, each found real faults in a first version, one fix round each). All of `ios/` is free again. In short:

- **Accounts and uploads:** a request of the old account can't write over a new sign-in, renewed tokens are kept; reading sessions and first reviews are sent once; Kavita's failed upload at the end no longer restarts the whole sync.
- **Progress:** a comic keeps its own direction and mode at a start; a chapter that Kavita moved to another group keeps its progress; Mark unread isn't undone by an older sync; dragging an EPUB page's corner saves nothing until the turn is done.
- **Opening books:** Back during "Read next" and a late import no longer open a reader over what you opened meanwhile; opening a book doesn't wait for the download queue.
- **Downloads and covers:** "Download again" keeps the copy until a new one really comes; a damaged cover is fetched again; "Keep the next ones downloaded" works with mixed servers and says when it fails; Downloads shows "Not on this device" with Download.
  **A Grimmory download has a new file name,** without the cover's revision and the address. Files under the old names are still found, and go when the book is downloaded again or removed.
- **After a failure:** a failed start can be tried again; a list that fails to save keeps its editor; the grid loads again after a failed watch.
- **Speed:** a sync that changed nothing looks up no cover; search keeps its index between openings; the letter rail reads the list once.
- Left for the owner's decision: R5 (unsent progress after a change of server or account) and R13 (how "Remove download" behaves). R6 and E1 need the device or the server.

Round 1 in short:

- **The start:** the catalog is read once instead of twice; the first frame no longer waits for the deletion of the unpacked comics (opening a comic waits instead); a newer snapshot replaces one that is still waiting (4 full computes for a burst before, 1 now).
  Read again in the code for this entry: loading also ends when a read fails, and no comic opens before the deletion is done.
- **Lost data:** R1, R2, R3 (the server's note id is kept), journal saves and Mark read/unread in the order asked, a server that stuck at "Checking", no automatic refresh under the "can't open this book" page.
- **What a finger feels:** covers of one server side by side; a tap on Sort or a filter doesn't wait for a background compute; selection, grid pages and Downloads rows are looked up, not searched; one display link in the reader.
- **Visual:** V1 (two covers per row on a small iPhone; Huge stays at one), V2, V3, V4, V11, V17, V21, part of V10. **Only V1 was seen** on a simulator; the others need taps.
- **Taken out again:** the early opening of an EPUB (`bc0c5867`, reverted in `40ae744a`). It could lose a page turned while the book was preparing.

**Checked on the merged code of both rounds (`f52c4b7a`):** 4,589 unit tests in 28 bundles, none failed. `ListFlightRenderTests.graphiteStageFromDrawerToGrid` had failed in three whole runs, each time over the same rest of 0.0005 of the way (under half a point), which
the app counts as landed; the test now allows it. No fault in the app.
**Open:** a review cleared on Kavita before its first pull can come back; the pile's covers shrink to letters on a small iPhone with large text.

**What Android fixed that the iPhone should follow.** Android's fixes are in 0.58.0 ([ANDROID_REVIEW_PLAN.md](docs/plans/ANDROID_REVIEW_PLAN.md), "Phase 2 log"; the ids here are that list's), released on 28 December on the owner's word:

| Android | What it does | On the iPhone |
|---|---|---|
| R1 `53571303` | A book that returns to the catalog loses its "gone" mark (`ProgressSyncStore.restoreItem`) | Fixed |
| R3 `53571303`, `a8ea7a54` | `settleJournalEntryIfCurrent` replaces `markJournalEntrySyncState` + `updateJournalEntryRemoteReviewNoteId`. If the entry changed during the upload, it stays unsent **but keeps the server's new note id**; the first version lost that id | Fixed |
| P1 `10efc842` | One lock per cover file; the folder lock only for index, repair and reset | Fixed |
| R16 `9f1af160` | Back during "Read next" opens nothing | Fixed |
| E4 `148ae3f3` | "Keep the next 3 downloaded" works when a list mixes servers | Fixed |
| V12 `729cf67e` | The Downloads ring counts the whole batch | Same fault (V23 there), open |
| P2 `b8fd9261` | Filters are counted in one pass (`ContextualFacetTally`), results unchanged | Not compared yet; fixtures should not move |
| R8, E2, S7, S9, V5, V13 | A cancelled cover preload ends; a failed cache write is caught; loading rows keep their height; no chevron on rows that act at once; two smaller visual ones | Likely, by Android's writers; not checked in the Swift |

**Android's second round** (`b00a5581`, "Round 2" in the same list), compared with the Swift:

- P3 `9369a47f`, a snapshot that only carries a setting keeps the books: fixed on the iPhone in its own way (`1a163d80`, `75471801`).
- P8 `b600c066`, search keeps each book's normalised words: the iPhone has its index. Left: the six recent titles sort all dated books first (`LibrarySearchPanelState.recentBooks`). Small.
- P9 `54efe14e`, drawing a card never asks the disk: on the iPhone a card asks for its own file until the folder has been read, about 0.3 s at a start. Known and left on purpose in build 34, so that no empty jacket shows first.
  Android chose the other way (a cover may come a moment later). Decide with the recording of a fresh start.
- Android's structure that changed: `RemoteCoverDataSource.indexedCover` and `warmCacheIndexes(onIndexed)`, `RemoteDocumentFiles`, `LibrarySearchIndex` in `core:model`, `LibraryPanelSearch` in `feature:library`.

**Not to be ported: Android's V1.** There the dock's Search on Lists opens the search of Lists. On the iPhone the owner reported nearly the same thing as a fault ("looped to the same list menu"), and build 34 has one search page for the whole app that finds lists first.
**A warning from Android:** moving every recompute of the Library off the main thread was written and thrown away. Two quick taps on filters lost the first one, and a chip didn't react until the result was there.

**2026-12-27, late evening: a review of the whole iPhone app; nothing is changed, the owner chooses what is fixed**

The owner asked another session for it: speed, races, errors, visual differences and refactor candidates, read from local `main` at `4903bc01` (the code of build 34). Seven Codex readers by area and three Opus readers (races, the
hottest paths, pictures from the simulator). **Nothing was measured.** The list is [IOS_REVIEW_PLAN.md](docs/plans/IOS_REVIEW_PLAN.md); its ids (P2, R1, V1 ...) are used here. That
session starts no writer in `ios/` before it has asked this plan's session which files are free.

- **Candidates for "Still loads at start"** (P2 to P4; read again in the code for this entry, all three hold):
  - the catalog is read and mapped twice, once by `hydrate()` and once by the watch that starts beside it (`DataRepository/RemoteCatalogRepositories.swift`);
  - the first frame waits until the cache of unpacked RAR comics is deleted (`YabaiApp/YabaiAppGraph.swift`, `start()`);
  - every input that settles at a start sends a full catalog snapshot, up to about eight, and none is dropped (`AppCore/ObserveAppCatalogSnapshotsUseCase.swift`).
  Which of them the owner sees is not known. The recording of a fresh start comes first, so that there is a before and an after.
  One more that may look like loading (P1, not read again here): covers of one server are downloaded one at a time.
- **Android's six loading faults:** four are not on the iPhone (the clean-up of covers that grows with the square, the file check per book, the tag count at each opening of Settings, Search from Lists). Months that slide sideways
  are not built, and the replaced Kavita cover is the same on both.
- **Lost data, the same four faults as in Android's review:** a book that left the catalog and came back saves no progress until the app restarts (R1); a full sync clears the positions of removed books before the new catalog is
  saved (R2); a rating or review edited during its upload is marked as sent (R3); a change of server or account mixes old and new (Android's R5, here R4 and R5). They are older than Loop. One answer for both apps.
- **Seen on the simulator:** one giant cover per row on an iPhone 375 points wide (V1); the scrolled Settings runs under the clock (V2); the reader's "Aa" breaks at large text (V3); the EPUB reader shows no clock while its bars
  are up (V4).

**2026-12-27, evening: the owner's first look at build 33 and one round of fixes for build 34**

The owner had build 33 on their phone for an afternoon: "all look pretty much correct". That is a first impression, not an acceptance of any screen. Then five things that were wrong:

1. **"Journal cards are also supposed to stack one on top of the other like lists."** Built. While the Journal scrolls, a card stays under the clock and the next one slides over it; the covered one sinks and darkens. Kit piece
   `AppCardPile` (`docs/design/system/project/components/JournalScreen/README.md`). A card higher than the screen first scrolls to its end. With accessibility text sizes and in the wide layout with columns the page only
   scrolls. **Not built:** months that slide sideways as in the prototype.
2. **"Tapping on search on list menu looped to the same list menu."** The Search button on Lists opened the drawer of Lists again, with a field. Now there is one search page for the whole app; opened from Lists it finds lists
   first and then books. The drawer keeps its own field.
3. **"Search on lists menu is very slow."** Every letter started an animation of all folders and worked out things that do not depend on the words. Both are gone.
4. **"Main page is also slow, everything is still loading and races are happening everywhere."** and 5. **"I expect them to load only if there are changes on the server."** Measured on the owner's phone with two recordings of
   90 seconds. It never froze (one pause of 330 ms), it worked in the background all the time:
   - After every sync, also one without changes, the app forgot where each saved cover lies, and all covers on the screen loaded again. Now it keeps those that are saved on the phone; their file is named after the picture.
   - Decoded covers had 40 MB, about a dozen of the pile's size, so going from one tab to the other and back loaded them again: 79 times, 3.7 s. Now a share of the phone's memory, as on Android (about 340 MB on an 8 GB phone), given
     back in the background and when the system asks.
   - Another library started empty each time it was chosen. Each one keeps its books now.
   - The files of the downloaded books were looked up one by one after every update of the library: 4.5 s. Now the folder is read once.
   - The tags for Settings were counted at every opening of Settings: 1.7 s in five visits. Now only when the library changed.
   - **At a fresh start:** a cover waited until every saved cover of the library was listed, which took more than 2 s on the phone, the full-size originals before the small pictures the screens draw. Now the first covers look for
     their own file, the list is 8 times faster (5,000 covers: 0.25 to 0.42 s before, 0.035 s after, on the Mac) and starts with the small pictures. The covers prepared for Lists had the wrong size since the folders came, so
     none of them was used; now the first 24 folders are prepared, those of the servers too.
   Left as it is: the moving light on the Journal takes about a fifth of one core while the Journal is open and stops on every other page.

New app tests: `LoopJournalListsWalkthrough/testSearchFromLists` and `testJournalPile`. The second needs a simulator named "Loop QA Catalog …" with an empty app; elsewhere the Journal has no reading and it is skipped.

**The review of this round and its fixes.** One fresh Codex session ([brief](ios/reviews/iphone-build-34-review-brief.md), [report](ios/reviews/iphone-build-34-review.md)): 14 findings, no P1. Twelve are fixed, each with a unit test where it can have one:

- The Library: one that became smaller than the place that was open looked empty after a sync; leaving during a refresh kept the old books until the next change on the server. Both are older than build 34.
- Covers: a tile kept the old picture when the server had a new one that wasn't here yet; a cover found before a sync could replace a saved one after a scroll; a decode under way filled the memory again that had just been given back.
- Search from Lists: a list that arrives, is renamed or deleted while its name is searched; a tap on a row of the word before; a search that was put aside could still open its list.
- The start: covers for Lists were prepared for a screen with one pixel in a point, so a phone didn't use them; the first folders are now taken in the drawer's own order (`AppListsViewModel.startDrawer`), and each folder's colour
  is prepared with its covers. Without own lists the start no longer waits for them.
- The Journal: buttons of a card that lies under a shorter one could still be tapped. With VoiceOver or Switch Control the page only scrolls.

**Left, on purpose:** at the start each cover on the screen looks for its own file on the main thread, one short question per cover, until the folder is read (about 0.3 s). Asking elsewhere would show an empty jacket first.

**Left for both apps:** a cover replaced in Kavita under the same address is never fetched again, on Android as on the iPhone; only "Remove cached covers" in Settings helps. It needs one answer for both, for example the server's date of change.

**Checked on the final code of build 34:** 4,441 unit tests in 28 bundles, none failed; the app tests of the changed screens (`testListSearch`, `testSearchFromLists`, `testJournalPile`, `testListActions`,
`testLeavesTheResultsOfASearch`, `testTheListComesUpAndTheFrontBookStaysInTheBar`), 6 of 6, with a look at their pictures; all walks with the pretend server, 23 of 23 in 27 minutes without a stall.
**Build 34 is on the owner's phone** since 27 December 2026, over build 33, with its data, from `4cdc7b68`. The signing still ends on 2 January 2027, 22:47 (this install didn't move it); `install.sh --renew` works from 31 December, 22:47.
**The owner on build 34:** "It feels better, but not perfect", and then: "Still loads at start". **Work stopped here, open:** what a fresh start of build 34 still waits for. It was not recorded: the owner stopped before Yabai
was closed on the phone. Next: record it (Time Profiler over all processes, started before the app is opened), and ask what the loading looks like (empty covers, a spinner, grey folders).
**The same faults on Android** (read from its code, not measured): covers that load again and the looping Search are not there. Shared: the check of downloaded books one by one, the tag count at each opening of Settings, a Journal
without the pile. Only there: the clean-up of covers after a sync grows with the square of the books seen. Given to the Android session as information; the owner has not decided on fixes.
**Not checked:** a fresh start on the owner's phone with build 34 (the simulator with 5,000 books shows the full Library after about 1.3 s, in a debug build); the Journal's pile under their finger; VoiceOver by ear.

**2026-12-27, what Android 0.56.0 decided that the iPhone and iPad don't have yet (nothing of it is started)**

Decided by the owner for Android, with mockups in `docs/design/loop-system/polish/` and the record in [ANDROID_POLISH_PLAN.md](docs/plans/ANDROID_POLISH_PLAN.md). They judge it on their tablet first. Ask before building it here.

1. **The pile only on the plain Library.** "Drop the pile whenever the Library is filtered or searched, and on a series." There the list is the whole page. On the iPad this is the opposite of what `7061e34b` did
   (the pile stays beside a search), so nothing more is built on that; one Kavita library picked in the menu does not count as a filter.
2. **A series has Read:** in its heading on a tablet, as a pill over the dock on a phone, with the line "Issue 5 is next · 7 more after it".
3. **iPad: one back layer** in the colour of the book in front, the rail drawn on it, every screen a sheet with one round corner.
4. **iPad: Filters as a side sheet from the right edge,** 540 points wide, not in the pane's place.

The values are in `docs/design/system/project/tokens.json` (`appFrame`, `librarySheet`, `readPill`; new keys only).

**And what Android 0.57.0 added the same evening (round 2 in that plan; released, the owner judges it on their tablet now). For the iPad, nothing started:**

5. **The list's handle has four widths:** the whole window, the rail, the rail with a strip of covers, the rail with the full pane. One width for the whole app. In the whole window the handle is a button of 48.
6. **In the whole window the status bar is a solid band in the list's own colour,** the clock in the theme's ink. Nothing lies or scrolls under the clock and battery.
7. **The strip shows every book in progress** in one column, 12 and then "+N"; a tap continues the book. With nothing in progress there is no strip and no pane.
8. **In the pane Continue stands at one height:** the title always has the room of two lines.
9. **Sort is a menu that hangs from its button,** 280 wide. The phone keeps its sheet.

The one point that also concerns the iPhone: **under a cover the title always has the room of two lines,** so the line below it stands at one height in a whole row. The design system says "iPhone to follow". Today the iPhone keeps that room only at the two largest cover sizes (`LibraryCoverActionCard`).
Values: `widths`, `strip`, `paneWords` and `commands` inside `librarySheet`.

**2026-12-27, one review of everything since 0.54.0 and its fixes (for the next version)**

- Two fresh Codex sessions read it side by side, one for Lists, the readers and the Journal, one for the Library, series and Kavita: 9 and 8 findings, one of them P1. Two more Codex sessions fixed
  15 of the 17 in one round ([brief](ios/reviews/iphone-last-round-lists-brief.md) and [report](ios/reviews/iphone-last-round-lists-swift.md) for Lists and comics,
  [brief](ios/reviews/iphone-last-round-library-brief.md) and [report](ios/reviews/iphone-last-round-library-swift.md) for the Library). Settings and sources had their review on 26 December.
- **The P1:** Undo on a server's list sent the whole old order and so overwrote one made on another device. Now it reads the list again and puts the removed books behind their old neighbours. Undo after Move to the top
  stops with a sentence when the list was changed elsewhere. An Undo that fails halfway shows what the server has.
- **Also fixed:** a server list deleted while its books are picked; a list reopened on the iPad while it closes; folders at the largest text on the iPad; Select books in an empty list; the comic slider's search on every
  step; filter chips moved during a search; "Known lengths" after a restart; Select all in a series during a refresh; the pile beside a search on a landscape iPad; covers that stayed missing after a late first answer of the
  server; "Downloading 5" without a connection; a second swipe with Reduce Motion.
- **The list that stayed down when In progress was opened:** two ways were found and fixed, with tests: a saved place beyond the end of the shorter list, and a report of the moving screen that dropped the command to come up. Which
  of them the simulator had shown is not known.
- **Found while checking the fixes:** picks in a series would have been lost after a restart (`LibrarySeriesPageTest.restoredPicksWaitForTheirIssues`).
- **Left for both apps, because the rule is one:** (a) in double pages, choosing the last page but one before the last pages have loaded can jump to the last page and finish the comic; (b) a comic's last page counts as read even if
  its picture never came, for instance without a connection. Both need the same answer on Android.
- **Ten faults that only the app tests showed, fixed the same day:**
  1. **The list fell back or jumped while it was pulled up,** in about half of the first pulls after a start. While the list moves SwiftUI writes the row on top into the scroll position; a page that updated in the middle of the
     drag (the dock going away is enough) read it back as a command to scroll to that row. `LibraryFoldState.scrollBinding` now holds commands only. With a forced update in every drag: 2 of 2 wrong before, 0 of 8 after.
  2. **"Back to top" sometimes stopped with the list up** and left the pile closed: it sent two animated commands within ten milliseconds and the second could be lost. Now it is one.
  3. **With one book in progress a sideways swipe opened it.** The observer that should notice the movement was stopped by the button at touch-down (`TapObserver.Observer.canBePrevented`).
  4. **The menu of libraries over the pile hid its last row** with nothing to show that it scrolls. A menu that doesn't fit now fades at the bottom and shows its scroll bar for a moment (`KitMenuContent`).
  5. **Opening a book or a series could freeze the app for almost a minute** on a busy phone. The Library declared the series page and the reader with `navigationDestination(isPresented:)`, one inside the other and both on
     its first page; SwiftUI then spent the whole time inside one screen update, asking itself again and again which page was open. It is the fault of the server form of 26 December, which had been corrected only there. Now
     each tab has one list of open pages: `PhonePage` and `PhoneFrame.pages(_:)`, given to the tab's `NavigationStack(path:)`; Settings and the list editor too. A page that slid off under a finger stays off while the app closes
     it (`PhoneFrame.keep`). On two simulators at once: 52, 52, 52 and 58 seconds before, no pause after. The component rule test refuses `navigationDestination(isPresented:)`.
  6. **"Nothing in progress" had no place on the screen for VoiceOver:** a clear view reports an empty frame. It has a shape of its own now (`LibraryPileWindow`).
  7. **VoiceOver could not read the menu you get by holding a folder in Lists.** Its rows have icons, our icons were marked as decoration, and iOS applies that to the whole row of a context menu, though not of a menu
     opened by a tap. `AppIcons.templateImage()` now gives an ordinary image with an empty name. `testListActions` had stopped there since the folders came; until then the walk used a button.
  8. **"Getting your library" could stay for good after a fast first sync,** while the books were already in. The page got the server's state through SwiftUI's `onChange`. SwiftUI delivers only a few values a frame, drops the
     rest ("tried to update multiple times per frame" in the system log) and never comes back to the last one. A sync against the pretend server takes 60 milliseconds, so three of 23 walks met it; all three have that line at
     the moment they stopped, and no walk stopped that way without it. In a small program without any of our code `onChange` lost the last value in 51 of 200 bursts, `.task(id:)` in 54. The kit has both calls with a second look
     now (`AppLatest.swift`: `onLatest(of:)`, `.task(latest:)`, 0 of 200), used for everything the app changes by itself, covers and the readers' pages included. The component rule test refuses `.task(id:)`.
     The first suspicion, a library computation that never ends, was wrong: 14,500 rounds on a real database file never stopped.
  9. **The bar at the bottom could stay in the way for a whole visit,** and with it "back to top" never came and the place in the list wasn't saved. When a server becomes ready the list can be pulled to refresh, and for that
     SwiftUI builds its scroll view anew. The old one can leave two or three seconds after the new one came, and then it switched off the tracker that both share: that happened in the first run after a cold start on one
     simulator and in the third on the other, twice in a row. The pile had the same fault: a list that left late let go of the finger on the new one. Each scroll view now cancels only its own registration (`LibraryListMount`;
     `aListThatLeavesLateTakesNothingFromTheOneThatReplacedIt` failed before in both ways).
  10. **A short pull down could leave the bar hidden on a busy phone.** Whether it hides is worked out a turn after each movement, and the lifted finger forgot at once where the pull began. When both came in one turn the
      pull was lost. Now the drag ends after its last movement was counted (`LibraryViewportTracker.dragEnded`, `aPullThatEndsInTheSameTurnStillBringsTheDockBack`).
- **For the tests:** Xcode 27.3 can call a control untappable that a finger opens (the small book in the bar) and the other way round (the pile behind the iPad's filters). `isHittable` proves nothing for those; tap the place and
  look at what opens. A held finger keeps its speed in the simulator unless it holds for half a second.
  iOS's own tab bar can lose the identifiers we give it, never the names: look a tab up with `tab("Lists")` in `WalkSupport.swift`, and after a launch with `openTabAfterLaunch`.
- **Checked on the final code:** all 4,422 Swift tests; the bar's app test eight times in a row on two simulators, from a cold start; 15 more app tests of the Library, a series, the pile and swiping back; the three of the iPad; and the 23
  walks with the pretend server. The tests of the readers, Lists, the Journal, Settings and the first launch (12) passed two small fixes earlier, both only in how the Library's list keeps track of itself.
  Three tests needed a correction, not the app: two asked the test tool whether something could be tapped that lay plainly on the screen, and `testLoadingGridPlacement` lost the race with iOS's question about saving the
  password, after which the app rightly said "Can't reach Kavita". It now lets the first try run
  out and measures after Try again, and closes that question until the first book can be tapped (passed twice in a row on one simulator). A walk also says its name to the server again when the answer was lost, which happened on a simulator that had just started.
- **The Mac:** two simulators side by side brought its load to 250-400 and made tests fail on time; one at a time it stayed under 10. The walks use one now and take half an hour.
- **Installed on the owner's iPhone** as build 33 (version 0.55.0) from `6adeff2e` on 27 December, 18:37, in place over build 32. Its signing ends on 2 January 2027, 22:47, like build 32's: `ios/scripts/install.sh --renew` works
  from 31 December, 22:47. Nothing is pushed or tagged for it.
- **Not checked before that:** a real iPhone or iPad, a real server, VoiceOver by ear. The owner's phone is the first; their verdict is still to come.
- **For later, GitHub's iPhone checks are red for two other reasons.** (a) The design values of Android 0.56.0: fixed here, green after the next push. (b) Its slow Mac: on `83c474e8` five Swift tests that wait only a few seconds gave
  up (`PdfPageThumbnailsTest`, `ReaderLoopControlsTests`, `ListFlightRenderTests`, `LibraryFoldViewportTests`), and on `83c474e8` and `71a74d2e` Apple's test runner crashed while it started "First launch and tabs", before the app was opened. The tests should
  wait for what they check, as `AppLatestTests` now does, and the smoke job should try a second time.

**2026-12-27, what Android's reviews changed in the Library and in series (part 1 of the review round, for the next version)**

- In `main` since 27 December (it was `claude/iphone-review-1`). All 14 points with their answers: [the round](ios/reviews/iphone-review-round.md). Six were wrong on the iPhone, one partly, seven
  were the same. Codex fixed them in one round ([brief](ios/reviews/iphone-review-1-brief.md), [report](ios/reviews/iphone-review-1-swift.md)).
- For the reader: a series shows all its issues, however you got there; what you filter or search in it ends with the visit. The button with the number of books
  in progress goes back to the view it was pressed in. A finished sync no longer closes the series or book you opened meanwhile.
- **Decided: the button's way back stays at the pile.** Every other pick brings the list up; this one leaves it where the button was pressed, as on Android
  (`LibraryScreenState.backToPile`). VoiceOver still calls the button "In progress", on or off.
- **How it is built.** `LibraryFiltersAside` runs in `AppStatePublication`, so every way in and out of a series passes it. A filter is saved from inside the change of
  the state, because a search from another tab can leave the series before the Library's own books are computed.
- **Left as on Android:** Filters inside a series offers "Save as list", and the list then holds the filter for the whole library, not for the series.
- **Checked** on an iPhone simulator, with a series of 25 issues: opened from In progress and from a search, a filter picked in it, Back; the button from All titles and from
  Not started, also after Lists and after a series; In progress scrolled down, search, Show all (no covers stay behind).
- **After `main` with part 2 was merged in:** the callers of `AppProgressSummaries` need no change, "finished" is decided in one place (`isComplete`). All Swift unit tests once
  (4,406, the 9 known theme issues) and a build of `YabaiUITests`. Four failed: three counted the app's startup observers, one more since the first sync's fix (corrected, the suite
  passes), and part 2's `graphiteStageFromDrawerToGrid`, by 0.0005 at the start of the flight on a busy Mac; it passed four times after that. Its check could allow such a jitter.
- **Not checked:** a real iPhone and a real server's sync, VoiceOver by ear, an iPad, "See all" in the running app (the test library has no such series; a package test covers it).
- **Seen once, not explained:** in one of ten presses the list stayed down when the button opened In progress. It should come up, and did in all the others.
- **App tests to run before the version** (none ran): `testLibraryViewsAndFinished`, `testSeriesHasItsOwnPileAndBackInPlaceOfTheSource`, `testTheNumberShowsTheBooksInProgress`,
  `testLibraryPileAndGrid`, `testCatalogFoldStaysPut`, `testCatalogBookDetails`, `testCatalogFacets`, `testCatalogZZPageRange`, `testCatalogTags`, `testZZWalkSaveFilters`,
  `testBrowseLibraryFromSeries`, `testConnectRetryDownloadAndAccount`, `testFirstSyncInterrupted`.
- **Next on iPhone:** both parts of the round are done; now one review of everything since the last version, its fixes, the app tests and the walks.

**2026-12-27, Lists, the readers and the Journal compared with Android's two reviews (part 2 of the iPhone's review round, for the next version)**

- In `main` since 27 December (it was `claude/iphone-review-2`). [The round](ios/reviews/iphone-review-round.md), [the brief](ios/reviews/iphone-review-2-brief.md),
  [Codex's report](ios/reviews/iphone-review-2-swift.md). Part 1, the Library and series, is another session's.
- **The eight points:**
  1. Undo in a list: **was wrong, fixed.** It rebuilt the entries from the books it could find. Now the same records, dates and places come back
     (`ListBookChange`, `UserListDao.restoreEntries`); a server's Undo reads the list again and names what is missing.
  2. A comic on its last page stands at 99%: **was wrong, fixed** in the summaries, so the pile, Up next, read counts, filters and downloads follow. In
     Paged the reader calls a comic finished as soon as its last page is shown, as on Android; 99% is for a tall last page seen half, or a place that
     came from elsewhere.
  3. The Journal counts a finished book when the reader says so, once: **was wrong, fixed.** A comic finished on a tall last page was also saved as unfinished again on leaving.
  4. The next issue from a finish page: **same.** Each book has a reader of its own (`ReaderHost.VisitKey`); `ReaderBookSessionTest` proves it now.
  5. Reading on after the finish page: **was wrong in PDF, fixed;** comics and EPUB were right. The reading clock also took its first page too late, fixed.
  6. A list flies only while folder and page show the same books: **was wrong in all three parts, fixed.**
  7. The slider of a two-page book with one VoiceOver swipe: **same,** with tests now.
  8. The page's own order is used for the flight: **same.**
- **Also done,** from the same reviews: Select all and Remove mean the books that are shown; the count says "2 of 3" as soon as anything is left out; only the
  last page says 100%; an empty list that keeps books downloaded still has the switch to turn that off.
- **Found on the simulator, fixed:** with "2 of 3" the chips move to a second line on a phone and then lay almost on the covers.
- Codex wrote it in one round. After it, one fault was found by a test in a real window: a list reopened from its other folder went on from where the old window was.
- Checked: all Swift unit tests once (4,292 in 28 targets, the 9 known theme issues). One failed, the new test of the reopened flight, because it went by
  time; rewritten, it passed three times with all of `FeatureListsTests` and fails without the fix. By eye on an iPhone 17 simulator: a comic and a PDF to the last page, Finish, reading
  on, and a list with Remove, Undo, Hide finished and Select all; the list on an iPad Air too. `YabaiUITests` compiles.
  After `main` with Kavita and 0.55.0 was merged in: all Swift unit tests again (4,368 in 28 targets, no failures) and a build of the app with `YabaiUITests`.
- Not checked: a real iPhone or iPad; VoiceOver by ear; Undo and the 100% of a real server; the reopened flight by eye (the test follows its values).
- App tests to run before the version: `LoopListsLookTests`, `LoopEdgeSwipeTests`, `LoopJournalListsWalkthrough`, `LoopReaderLookTests`, `W3ReaderTests`,
  `LoopFormatTests.test8ComicEndsOnTheNextTurn`, `LoopAcceptanceTests.test9ZFinishedComic`, and the walk `testRejectedListWrite`.
- For Part 1: the Library's `readingStatus()` counts 99.9% as read, as Kotlin does; a finished sync closing what you opened is its point 12.
- **Lesson:** a value set without animation and then with one, before a frame was drawn, is one change for SwiftUI: a running animation goes on from where it
  is. `ListFlight` waits until the window has reported the first value (`restarting`) before it springs. `Task.yield()` is not enough.

**2026-12-27, Kavita: stacks, the page of a series, another library (slice 5 of the Library plan, for the next version)**

- In `main` since 27 December. What was built, what differs from Android and why, what was found and which app tests to run:
  [`LIBRARY_BUILD.md`](docs/design/loop-system/motion/LIBRARY_BUILD.md#slice-5-on-iphone). Pictures: `output/captures/loop-library-kavita-ios/Compare.html`.
- For the reader: a comic series is a stack of its real covers with the next issue on top. Its page opens like the Library, with the issues as a pile and
  the unread ones first. One button downloads what is left and says how large it is. Another library pushes its books in from the side.
- Also: covers that weren't on the iPhone yet stayed blank after a cold start (`ec05f8b0`); a genre finds its books however they spell it.
- **Fixtures:** the older ones for `CoreModel` were made again with `IosFixtureWriterTest`, because Android's rules for names and volumes had changed.
- **The EPUB reader's clock stays hidden while its bars are shown.** It is not a small change: with the clock the safe area changes on iPads and on
  iPhones with a home button, and the book is laid out again each time the bars come. It needs a reader whose page doesn't follow that area.
- Not checked: a real iPhone or iPad and a real Kavita, VoiceOver by ear.
- **Lesson:** SwiftUI on a Mac never scales text (`ScaledMetric`, `dynamicTypeSize`), so a package test can't check large text. Look at it on the simulator.

**2026-12-27, the page of a list in the Library's two layers (iPhone and iPad, for the next version)**

- Branch `claude/loop-list-page-ios`, with `main` merged in. The [brief](ios/reviews/iphone-lists-page.md); what differs from Android and why is in
  [`STATUS.md`](docs/design/loop-system/implementation/STATUS.md#lists-as-folders). Pictures: `output/captures/loop-list-page-ios/Compare.html`.
- For the reader: on an iPhone the books slide up over the list's name, and the bar takes the name. On an iPad on its side the list's books lie in the
  Library's pile beside the covers, in their own order, the next one in front. An empty list shows the outlines of the covers to come.
- **How it is built.** `UserListPageLayers` holds the header and the sheet; the header is placed with `visualEffect`, because through state it trails the finger by
  a frame. `ListPageWide` is the page beside the pile: `LibraryFoldPage`, `LibraryPileLayer`, `LibraryPileWindow`, `LibraryFoldBar`, `PileField` from the
  Library, without its state. `listPagePile` makes the pile; its order comes from fixtures written by the Kotlin (`ListPage.json`). `ListPanePlaces` tells the
  flight where the covers land. Turning the pile doesn't evaluate the grid.
- Codex wrote it from two briefs ([layers](ios/reviews/loop-list-page-1-brief.md), [beside the pile](ios/reviews/loop-list-page-2-brief.md)). The review comes before the version.
- **Found on the simulator, fixed.** VoiceOver's finger found nothing on the sheet beside the pile, and the drawer's New list was still announced under an open
  page. The rail left while books were chosen, so the covers moved. The dimmed covers of the pile shone through each other. The window opened
  onto the dark middle of the colour, and at the end of the way back folder and page were both half transparent.
- **The older swipe back works again** (`579d5716`): the edge swipe of a selection, a search, a related book and Add a source did nothing. `LoopEdgeSwipeTests`
  failed before and passes now. `appInternalBackAction` is a thin cover over `appInteractiveBack`.
- **The dark clock on a landscape iPad in Paper** is right as it is: beside the rail the colour begins under the clock.
- **The pile's words** came with slice 5: VoiceOver says the list's name, the next book lies in front again when the list changes, and a comic keeps its number.
- Checked: all Swift unit tests on the code merged with `main` (4,264 in 28 targets, no failures, the 9 known theme issues); after the last line, the fade as one
  picture, `FeatureListsTests` and `YabaiUITests` again. `testListsLook` on an iPhone 17 (before that line) and an iPad Air simulator, Graphite and Paper, the iPad both ways up, and
  the opening and the way back frame by frame from a film. The walk now also asks that every button beside the pile can be reached and that no cover moves
  while books are chosen.
- Not checked: a real iPhone or iPad, above all how the opening and the sheet feel; VoiceOver by ear; Reduce Motion and High Contrast in the running app; a
  server's lists and a list that holds series in the running app.
- App tests to run before the version: `LoopEdgeSwipeTests`, `testListsLook`, `LoopJournalListsWalkthrough`, and the walk `testRejectedListWrite`.
- **Lessons:** `accessibilitySortPriority` on a container next to another takes its buttons away from the accessibility hit test: only the part that comes last
  gets one. `accessibilityHidden` around a view doesn't reach what stands in its `safeAreaInset`; `hidden()` on the inset's content does. SwiftUI fades layer by layer, so what lies
  behind shines through: `compositingGroup()` before `opacity` for a stack of covers or a whole page. In a crossfade between two views of the same thing the lower one stays solid.

**2026-12-27, Lists as folders in a drawer (iPhone and iPad, for the next version)**

- Branch `claude/loop-lists-ios`. It follows the prototype the owner chose on 26 December and Android's finished drawer. What is different and why:
  [`STATUS.md`](docs/design/loop-system/implementation/STATUS.md#lists-as-folders). Pictures: `output/captures/loop-lists-ios/Compare.html`.
- For the reader: every list is a folder in the colour of its first book, with three covers; the folders slide over each other. The one you touch
  grows into its page and goes back into its place, also with the swipe from the edge.
- **How it is built.** `AppFolderDrawerMetrics` and `AppListFolder` (`YabaiUI`) hold the numbers and the look. `ListsPile` keeps only the folders on the
  screen and the edges under them, and moves them with `visualEffect`, without state while scrolling. `ListFlight` holds what is open, `ListFlightPose`
  the pure numbers of the way, `ListFlightStage` the drawer with the page over it. The drawer stays alive under the page; nothing is pushed.
  `ListsRecency` keeps an opened list in its place until Lists is left.
- Codex wrote it from three briefs ([drawer](ios/reviews/loop-lists-1-brief.md), [page](ios/reviews/loop-lists-2-brief.md),
  [opening](ios/reviews/loop-lists-3-brief.md)). No second review: it comes before the version.
- **Found on the simulator and fixed:** the swipe from the edge did nothing (below), and the title sat on the search field because the scroll view came to
  rest past the padding around its stack. The space is now the stack's first item.
- Checked: all Swift unit tests (4,244 in 28 targets, no failures, the 9 known theme issues) on the code merged with the new Library, and `LoopListsLookTests` on an iPhone 17 and an iPad simulator (iOS 27.2): nine lists and 209, Graphite and Paper,
  the iPad both ways up. The iPhone turns only in a reader.
- **Done since, see above: the Library's two layers for the page of a list,** as Android has them (`f1b11b6d`). Nothing more has to be made public: `LibraryFoldPage`, `LibraryPileLayer`,
  `LibraryFoldBar`, `FoldList` and `LibraryFoldScroll` are `package` and work without the Library's state ([notes](docs/design/loop-system/motion/LIBRARY_BUILD.md#slice-3-on-iphone)).
  `UserListPageLayers` is the only file to replace. `ListFlight` needs from it: the frames of the name, the first covers and the sheet's top, whether the page is
  scrolled, and whether the colour is at the top (`colorAtTop`, for the white clock).
- Not checked: a real iPhone (above all how the opening and the swipe feel), VoiceOver by ear, Reduce Motion and High Contrast in the running app, a
  server's lists and a list that holds series in the running app.
- App tests to run before the version: `LoopListsLookTests` (`testListsLook`), `LoopJournalListsWalkthrough`, `W2TabsTests`, the Lists ones of
  `LoopAcceptanceTests` and `LoopTabletWalkthrough`, and the walk `testRejectedListWrite`. Two of them open More before Edit now.
- **Lesson:** a gesture recognizer put on the superview of a `background { UIViewRepresentable }` never sees a touch, because SwiftUI lays that view beside the
  content. Put it on the view of the nearest view controller, as `appInteractiveBack` does. The older `appInternalBackAction` is built the
  same way, so its swipe did nothing either; fixed on 27 December (above).

**2026-12-27, the new Library on iPhone and iPad (slice 3 of the Library plan, for 0.55.0)**

- Branch `claude/loop-pile-ios-44936f`: `7b759700`, `1537fbd7`, `aefa8dc3`, `49a50042`, and `main` merged in after them. Codex wrote it from four briefs. What was
  built, what differs from Android and why, what was checked and which app tests to run: [`LIBRARY_BUILD.md`](docs/design/loop-system/motion/LIBRARY_BUILD.md#slice-3-on-iphone).
  Pictures: `output/captures/loop-library-phone-ios/Compare.html`.
- For the reader: the books you are reading lie as covers on their own colour, the list slides up over them, a throw runs through several books, and
  "In progress" shows them in the list. The reading card, the shelf tabs and See all are gone.
- **Ready for the page of a list:** the pile, the fold and the list are used without the Library's state.
- Not checked: a real iPhone. How the list and the swipe feel has to be judged on the owner's.
- Seen on the way, older than this slice: the EPUB reader has no clock while its bars are shown, comics and PDF have one; a comic series says
  "4 issues" three times on its tile (fixed with slice 5, above).

**2026-12-27, comics and PDF in Loop's look (iPhone, for the next version)**

- Branch `claude/loop-comics-pdf-ios`. It ports the two readers as Android has them (`86d70276`, `68735bee`). What was built, what differs and why:
  [`STATUS.md`](docs/design/loop-system/implementation/STATUS.md#comics-and-pdf). Pictures: `output/captures/loop-comics-pdf-ios/Compare.html`.
- For the reader: the strip marks the page you are on and glides to it; the slider shows where you would land before you let go; PDFs have
  a grid of pages; the comic settings show the page live; zoomed in, a pill with a small map says "Whole page".
- One set of controls for three readers, in `FeatureReaderCore`: `ReaderControlsFrame`, `ReaderLoopDock`, `ReaderPageStrip`,
  `ReaderPagesPanel`, `ReaderSettingsPanel`, `ReaderZoomPill`. The older dock, frame and panel footer are gone; `ReaderTopBar` stays for a
  reader without its own bars. `AppReaderProgressTrack` and `AppReaderThumbnail` had no user any more and are gone.
- Codex wrote it from three briefs ([shared controls](ios/reviews/loop-comics-pdf-1-brief.md), [comics](ios/reviews/loop-comics-pdf-2-brief.md),
  [PDF](ios/reviews/loop-comics-pdf-3-brief.md)). No second review: it comes before the version, over everything since the last one.
- Checked: all Swift unit tests (4,203 in 28 targets, no failures, the 9 known theme issues), and `LoopReaderLookTests` on an iPhone 17 simulator (iOS 27.2):
  a short comic, a long one, a PDF and a book, portrait and landscape, Graphite and Paper, held slider, zoom, taps between the bars' buttons.
- Three small edits outside the readers: `overDarkPages` in `LoopColors.swift`, the group taken off `LoopReaderBar`, and `YabaiRoot`, which
  now makes the clock light over a PDF too (in Paper it was black on the near-black canvas).
- Not checked: a real iPhone, VoiceOver by ear, Reduce Motion, High Contrast, large text, an iPad. How the strip glides and how the comic
  shrinks into its preview has to be judged on the owner's iPhone.
- App tests to run before the version: `LoopFormatTests`, `W3ReaderTests`, `W12ReaderSheetsTests`, `W12ReaderFixesTests`, the PDF ones
  of `LoopAcceptanceTests` and `LoopReaderLookTests`.
- **Lesson:** do not put an accessibility group (`.accessibilityElement(children: .contain)`) around controls that reach past the safe area
  over a `ScrollView`: iOS then finds the scroll view, not the controls. A real tap still works, so only `isHittable` and VoiceOver show it.

**2026-12-26, the pile of covers, and the trial for the new Library (slice 2 of the Library plan, for 0.55.0)**

- `8a841fec` (slice 2, in `main`) and `5d81c934` (the trial, gone again with slice 3). What was built, what
  differs from Android and what slice 3 needs: [`LIBRARY_BUILD.md`](docs/design/loop-system/motion/LIBRARY_BUILD.md#slice-2-on-iphone).
  Pictures: `output/captures/loop-library-pile-ios/Compare.html`, and `Trial.html` beside it.
- **The trial says: the header lies behind the list**, fed by `onScrollGeometryChange`
  ([numbers](docs/design/loop-system/motion/LIBRARY_BUILD.md#the-iphones-trial)). No gap in either way; with the header in the page the list
  stood still for 100 to 283 ms on every throw back to the top.
- **The owner tried it on their iPhone** (27 December 2026): no difference between the two ways, so it stays behind the list. The sideways
  swipe felt "stuck". The test app now has three, Old, Deck and Throw, and the owner picked **Throw**: "throw is good, let's use it"
  ([values](docs/design/loop-system/motion/LIBRARY_BUILD.md#the-sideways-swipe-three-to-compare)).
- Checked: the whole package with `main` merged in (4,153 tests in 28 targets, no failures, the 9 known theme issues); Kotlin's 421 covers without a difference; the gallery by eye beside Android and the prototype; the trial's two app
  tests with recordings read frame by frame. `testLoadingGridPlacement` now closes
  "Save Password?" while it waits; it passed in its one run, in which iOS did not ask.
- Not checked: a real iPhone, VoiceOver by ear, the pile's own app tests (`LoopCoverPileTests`: run them before the next version). The
  code review waits for the next version too ([what to look at](ios/reviews/loop-pile-3-review-brief.md)).
- Not republished to the Design System artifact: `AppCoverPile`. `gen_screens.py` would undo what Android's slice 5 wrote by hand
  into `LibraryHome` (stacks, the issue browser, another library): put that into the generator before running it.

**2026-12-26, version 0.54.0, build 31**

- Tagged from `main` at `3114a8c5` and installed on the owner's iPhone, in place over build 30. It brings the Library menu, Finished,
  search, filters, sort and the sheets (the two entries below). The owner has not judged them on the phone yet.
- Every walk with the pretend server ran once: 21 of 23 passed. The other two:
  - `testLoadingGridPlacement` found a real fault, new since the Library menu: the books came 4 points lower than their placeholders,
    because the plain heading was less tall than the menu. Fixed in `3114a8c5`, with `plainHeadingIsAsTallAsTheMenu`. Then the walk
    passed once out of four: twice this Mac was too busy for the app's 5-second limit, once iOS laid "Save Password?" over the grid.
    The walk closes that question since `97d75d2d`.
  - `testDamagedDownload` stood still for 18 to 31 seconds among the first tests, and passed alone in 70. Not seen again.
- All Swift unit tests passed on the final code. The signing check ends on 26 December at 22:45: Xcode gives a new profile only after that.
- After a change of `docs/design/system/project/tokens.json` run `ios/scripts/gen-tokens.py` and `ios/scripts/test-gen-tokens.py`.
  The cover pile added `coverTones` without that, and GitHub's iPhone check failed until `ae4c50d9`.

**2026-12-26, search, filters, sort and the sheets in Loop's look (iPhone, for 0.54.0)**

- In `main` since 26 December and in 0.54.0. It ports Android's `93b07d8a..3cb10d36`. What
  was built, what differs and why, the numbers and the checks:
  [`STATUS.md`](docs/design/loop-system/implementation/STATUS.md#search-filters-and-sort). Pictures: `output/captures/loop-search-ios/Compare.html`.
- For the reader: Filters shows genres and series with their covers; Length has large numbers and bars; Search shows the last six books with
  how far you are; covers are fetched, not left as letters; a sheet rises from its edge while the page steps back and follows the finger.
- Codex wrote it from three briefs ([sheets and kit](ios/reviews/loop-search-1-kit-brief.md), [Filters](ios/reviews/loop-search-2-filters-brief.md),
  [Search](ios/reviews/loop-search-3-search-brief.md)). A second session [reviewed it](ios/reviews/loop-search-4-review.md) (19 findings), and
  one [fix round](ios/reviews/loop-search-5-fix-brief.md) followed. 15 are fixed. Put off for both apps: 6 (a series says "All 1 read" for an
  unread book), 7 (a genre spelled two ways counts 2 and finds 1), 8 (Short and Very long show no pick but hide books). 16 is as designed.
- Checked: the whole package outside Codex's sandbox (4,128 tests in 28 targets, no failures, the 9 known theme issues), Kotlin's fixtures (`IosFilterFixtureTest`), four app
  tests on an iPhone 17 simulator, and every page by eye in the running app.
- Not checked: a real iPhone, VoiceOver by ear, High Contrast in the running app, the largest text sizes, the docked panel on an iPad.
- Look at first on the owner's iPhone: how smoothly Filters opens. On the simulator its last third is slower than before (25–35 ms a frame).
- Seen and left, the same in `main`: right after the first sync of a Grimmory server only one book has its progress (Filters says 35 not
  started, 0 in progress, 1 finished); after a relaunch the numbers are right (16, 8, 12).

**2026-12-26, the Library's heading is a menu, and Lists has Finished (slice 1 of the Library plan, for 0.54.0)**

- Branch `claude/loop-library-menu-ios-9520f0`. Not merged when this was written; no version yet. It ports Android's
  `a1710b63..1fa7a460`. What was built, what differs and what Android should take back:
  [`LIBRARY_BUILD.md`](docs/design/loop-system/motion/LIBRARY_BUILD.md#slice-1-on-iphone).
- For the reader: a tap on "All books 1,474" chooses In progress, Not started, On this device or one of Kavita's libraries. In
  progress means the same in the shelf, the menu, Filters, smart lists, a list's own filters and Stalled. Finished is the last of your
  own lists, with your stars, and a Kavita series stands in it once. Covers no longer say "Just started".
- Codex wrote it from a [brief](ios/reviews/loop-library-menu-brief.md) ([report](ios/reviews/loop-library-menu-swift.md)), a second
  session [reviewed it](ios/reviews/loop-library-menu-review.md) (1 P1, 4 P2, 4 P3), and one
  [fix round](ios/reviews/loop-library-menu-fix-brief.md) followed.
- Seen only in the running app, and fixed: "In progress 8" was drawn on two lines and 20 points to the right although one line fits;
  glass showed along the menu's top edge; the counts stood above the baseline; on a list's page a cover with a short title stood
  lower than its neighbours; in High Contrast the menu's edge broke off at the round corners.
- Put off: search in Lists sorts Finished by its name, as on Android. When large text stacks Filter over Sort, a thin line from
  their one-row form stays at the left of Sort; it was there before this slice.
- Checked: the whole package outside Codex's sandbox (4,099 tests in 28 targets, no failures, the 9 known theme issues), Kotlin's
  fixtures, and on an iPhone 17 simulator `LoopLibraryViewTests` (both servers, all views, Finished and its series, High Contrast,
  Paper, large text), `LoopJournalListsWalkthrough/testListActions` and `W12ReaderSheetsTests/testLibraryHeadingRow`.
  `testListsVisibility` still fails, as recorded on 2026-12-14: it looks for "Date added", which the page no longer has.
- Not checked: a real iPhone, VoiceOver by ear, a live server, rotation with the menu open.
- `LoopLibraryViewTests` fills its own library with `-YabaiSeedSyntheticLibrary 48 -YabaiLoopViews` on a simulator named "Loop QA …". It
  starts Kavita and Grimmory separately, because the source list offers only signed-in servers.

**2026-12-26, the two reviews still open are done and their faults fixed (iPhone, for 0.53.1)**

- Branch `claude/loop-iphone-review-db3b13`. Not merged; no version yet.
- Two fresh Codex sessions, read-only, side by side: [Settings and sources](ios/reviews/loop-settings-review.md) (3 P1, 6 P2,
  1 P3) and [EPUB and comics](ios/reviews/loop-epub-35-review.md) (5 P1, 5 P2, 1 P3).
- Fixed in one Codex round, each with a test ([report](ios/reviews/loop-review-fixes-swift.md)):
  - "Reconnect" on a book that needs a sign-in showed "Your library is here" and no sign-in form. Android's Reconnect start mode
    had never been ported.
  - At an endnote, a tap onward or the check marked the book finished and saved the note as your place. A refused jump to a note
    or back could also save the note, or stop saving. In Scroll, a drag at a short notes file at the end finished the book.
  - A fixed-layout book ending in a pair of pages had no turn past the end. "Pages left" was wrong on two-column pages in Slide.
  - A downward drag while a comic strip bounced at its end opened Finished.
  - A sign-in could stay busy until a relaunch (a keystroke arriving after Connect), sync without a second tap, or close Edit
    account while you typed.
  - A long translation covered the selected word.
- Left for later, with reasons in the two reviews: what Android does the same (two sign-in cases, "2 left" on a last spread,
  one-screen books), Settings' nested destinations (no stall seen), a stale message after a failed "Download again".
- Also left, from reading the fix, not run: if you switch tabs while Edit account is signing in, the page no longer closes
  itself when you come back. Back closes it. Android closes it.
- **For Android:** the translation card's fallback can cover the word there too, and a note that will not open stops the saving
  of later pages.
- **For the design system:** the `AppAnchoredCard` note says a card beside a word is 280 to 380 wide. On iPhone it now goes down
  to 220, so that it can stand beside the word on a phone on its side.
- Checked: the whole package (4,067 tests, 9 known theme issues) and a Release build. On a Debug build, all 23 server walks:
  21 passed, and a damaged download and a relaunch during a download passed when run again alone (under load, the first had
  timed out behind a 17 s stall and the second was still at 92% of its first sync). Then the walks for the ends of books: a
  comic in Paged and Scroll, an EPUB in Scroll, a note and back in pages and in Scroll, and selecting a word.
- Not reached by any walk, unit tests only: a fixed-layout pair at the end, pages left in two columns, a short notes file at
  the end, a downward drag on a bouncing comic strip, a long translation.
- `ios/scripts/loop-server-walks.py` now takes the next free port, keeps one simulator's results if the other fails, and
  refuses a Release build.
- Not checked: a real iPhone, VoiceOver, a live server.

**2026-12-25, Settings and sources in Loop's look (Swift by Claude; reviewed by Codex on 26 December)**

- In `main` since 26 December and in 0.53.0. It ports Android's `93fa6aa9` and `c7efb6c5`. The owner had it merged without waiting for the
  Codex review, which ran on 26 December (the entry above). The coder's report: `ios/reviews/loop-settings-swift.md`.
- A server's page lists its actions as rows. Edit account, Cached covers and Reading defaults are pages over it. First launch and
  adding a server share one page frame, from connecting to the arrived library.
- Running the app showed faults the tests had missed. In `main` too: quick typing in the server form lost letters, and Reading
  defaults left the server's page during a sync or after a failed one (Android as well). New code only: the server's page kept
  the sign-in form after Back, and the Settings tab left an empty page when a second page was open (0.52.2 closed a licence's text
  the same way).
- Checked: the whole Swift package (4,024 tests in 28 targets, all passed). Of the walks on an iPhone 17 simulator (iOS 27.2) 16 passed;
  `testLoadingGridPlacement` and `CISmokeTests` failed on a busy Mac and a used simulator and were not repeated, and
  `testRejectedListWrite` and `testLongDownloadsList` were not run on the final code. All four had passed before the last two
  fixes. They still need a run.
- After merging with `main`, before the 0.53.0 release: the app and its UI tests build, and all 4,047 Swift tests passed. Twelve
  Translation and EPUB screen tests first ran out of their five seconds on an overloaded Mac; both groups then passed in full.
  No walk was run on the merged code.
- Not checked: a real iPhone, VoiceOver.
- **Known fault in 0.53.0, iPhone only** (since `bd8b81a0`), fixed after it on 26 December, in no version yet: opening a server's
  form from Add a source could go on redrawing for up to two minutes, because the Reconnect page was one
  `navigationDestination(isPresented:)` inside another (`SourceStartFlow+Views.swift`). The flow now has one list of open pages.
  Six openings in a row took 12 to 117 seconds before, on a very busy Mac, and 1.7 to 2.8 after. `testServerFormSettles` keeps
  watch. `SettingsScreen.swift` had a similar pair; `testSettingsPages` never stood still there, so it was left alone until
  27 December, when the Library turned out to have the same fault.
- The four walks that were still due, and all others that use the pretend server, ran on 26 December: 22 of 23
  passed at once and no app stood still. `testBrowseLibraryFromSeries` failed through its own helper (it asked whether a
  book below the screen can be tapped, which XCTest counts as a failure); with that corrected it passed too. `CISmokeTests` passed on a clean
  simulator.
- **How the walks run changed on 26 December**, because they had cost whole evenings. `ios/scripts/loop-server-walks.py` shares
  them over two simulators (18 minutes for all 23; 16 of them had taken 36). The owner's rule is in `CLAUDE.md`, "Which tests
  to run": up to three walks after a change to a screen, all of them only before a new version goes on the owner's iPhone.
- Next: the owner's look.
- **Fixed in shared code** (`34ade99a`): the app could freeze for good when a page closed while its covers were
  loading. 0.52.2 and older have it. Found when a UI test stood still and the main thread was sampled.
- Seen and left, because it is shared: a message at the bottom lies over the tab bar and takes its taps for about six seconds.

**2026-12-25, the rest of the EPUB reader on Loop (3.5 and 3.6 in `docs/plans/LOOP_NATIVE_PLAN.md`)**

- Built on both apps, in `main` since 26 December. Waits for the owner's visual review. What changed and why is in the
  [log](docs/design/loop-system/implementation/STATUS.md#epub-notes-translation-and-recovery).
- One Codex pass from a brief. The second Codex session, the review, stopped at the account's usage limit, so Claude reviewed the
  Swift against the Kotlin and made the fixes. Codex is available again on 27 December.
- Found in that review and fixed on both apps: a note opened from the notes made the way back lead to the notes, not the text.
- UI tests: `launch()` knows a book that reopens behind its opening screen or in Scroll without bars. `test8ScrollingAndSelection`
  looked for "Close" on a settings sheet that says "Done". The server walk expected a backup address in the connect form.
- Finished opens on the turn after the last page, not when that page comes up (the owner, 25 December). `EpubEndSwipe.swift` is the
  swipe past the end, the Kotlin `EpubEndSwipe.kt` with the same distances; a tap goes through `tap(x:width:)` as before.
  `test8ReflowableBook` and the new `test8ScrollPastTheEnd` walk both layouts.
- Comics follow the same rule (the owner, the same day). `ComicsReaderScreenState` no longer opens Finished when a save finds the book
  complete. A swipe counts only if it began on the settled last page. In Scroll `ContinuousComicEndPull` replaces
  `ContinuousComicEndNavigation`: the pull must begin at the end, is decided as the finger lifts, and works again after Finished is
  closed. Android reads the finger's 48 dp; here the strip stretches at about half the finger's speed, so 24 of stretch is the same
  pull. `test8ComicEndsOnTheNextTurn` walks pages and strip.
- Found by that walk and fixed: the strip's end was measured without the bar above it, so on an iPhone with a notch or Dynamic Island
  a strip at rest on its end said "3 / 4" and the comic was saved as finished only when stretched 62 further.
  `ComicScrollGeometry.topInset` holds that height. Restoring a saved place in the strip still uses the raw offset, as before.
- Differs from the last Codex slice: one word translates in the anchored card on an upright phone too (the sheet copied from Loop could
  cover the word), and the languages are a full sheet, as on Android. The From search is no longer remembered between openings.
- Checks: the whole package (4,013 tests), seven simulator walks for selection, notes, translation and files that can't open, and
  the server walks. Its second Codex session had stopped at the usage limit; the independent review ran on 26 December (above).

**2026-12-25, the tests no longer use up the Mac's preferences service**

- In `main` since 25 December (`e1e874b1`). Only tests, the package manifest and `ios/AGENTS.md` changed; the app did not.
- `LibraryPreferencesAdditionsTest.swift:86` failed because `UserDefaults.synchronize()` returned false. The cause: a test that
  empties a plain preferences suite leaves its file in `~/Library/Preferences` and makes `cfprefsd` hold a file handle for a while
  (deleting the file is no better: the service writes it again).
  After about 500 in a short burst it has no handles left and refuses every write with "Path not accessible", from every app on
  the Mac, until it is restarted. That day it began at 15:29, during 200 repeats of the setup import tests, and the Dock,
  notifications and Telegram were refused too. The same failure on 14 December fits, but its log is gone.
- The owner agreed to restart `cfprefsd`. The test, still unchanged, then passed 3 times out of 3.
- The fix: a test suite is now a file in the temporary folder (`PreferencesTestSupport`: `temporarySuiteName`,
  `removeTemporarySuite`), deleted at the end. 16 test files use it and `TestPreferencesRuleTest` fails on the old way.
- The price: a write to such a suite takes about four times as long (1.5 ms, not 0.35), and the app tests write on the main actor.
  `YabaiAppTests` now takes 17-38 s on a busy Mac; it took 5-10 s that afternoon. `warmupSeedsColdIndexOfflineAndSkipsMisses`
  first failed 4 times in 11 runs, on the 5-second limit of the shared `eventually`. The limit is now 30 s, and the target passed
  14 times out of 14.
- Checked: two full `kit-test.sh` runs (4,006 tests, 28 targets) added no file to `~/Library/Preferences`, and `cfprefsd` held 4
  handles at most. A third, between them, met another checkout's old tests, which left 48. `CoreCommonTests` passed 20 times out
  of 20 outside the full runs.
- No full run was green that evening: other sessions' builds kept the load average between 20 and 200. `FeatureReaderEPUBTests`
  failed on its own 5-second waits, 3 times out of 3 in a build without this change too, and a `FeatureTranslationTests` screen
  test failed once the same way. Neither uses preferences, and both pass one test at a time (`--no-parallel`). Their limits
  (`epubEventually` and `EpubScreenHarness.frames`, `waitForScreen`) could be raised the same way; not done here.
- Checked again on the merged code, with the load average above 200: 27 of 28 targets passed and no file was added.
  `AppIntegrationTests` ran out of time on its waits (21 of them); alone, all 107 tests passed, twice.
- If it happens again: `log show --last 5m --predicate 'process == "cfprefsd"'` shows the refusals.
- The 42,869 old files these tests had left in `~/Library/Preferences` were deleted that evening with the owner's yes, by exact
  name; no other file went and none came back. A checkout without this change still leaves new ones: 885 empty ones appeared
  between 18:28 and 18:49. They are still there; delete those only with a new yes.

**2026-12-25, the sliding-title test no longer fails now and then (tests only)**

- In `main` since 25 December. Written in the worktree branch `claude/angry-ellis-77c0d5`.
- `movingStripDoesNotBuildTextOnEveryDisplayUpdate` failed on its last check, `probe.running` (line 251), in every recorded
  failure: the title had already finished sliding. It was first reported as a slide that had not started.
- Cause, measured: one pass lasts 8.6 s of real time, and in the full group each `await` hands the main actor to the other tests
  for seconds. In a failing run the test saw the start 6 s late and the pass ended during its second sample. A longer time limit
  would not help, because a turn longer than 8.6 s misses the pass completely.
- The fix: the test samples its 12 frames in the main-actor turn that starts the pass, with the run loop still drawing. It also
  checks that the strip moved, so a strip that stands still cannot pass. `LibraryTitlePass` now tells its test observer about the
  start just after `withAnimation` instead of just before; nothing changes in the app, where there is no observer.
- For other tests: do not wait with `settle` for something that is true only for a while. Record it when it happens.
- Checked: with a strip that rebuilds its text on every frame the test fails, on the evaluation count. `FeatureLibraryTests`
  passed 10 times in a row and 5 more with six compiler processes running (the old test failed 1 of 3 the same evening). The whole
  package passed once (4,004 tests in 28 targets). Not built for the simulator.

**2026-12-25, an older catalog read no longer undoes an import (iPhone and Android)**

- In `main` since 25 December. Written in the worktree branch `claude/elastic-sammet-596f93`.
- The bug: an import or a removal publishes its list at once (`updateLibraryState`), while a catalog snapshot read before it can
  still be on its way to the main actor. When it landed, it put back the older list: the Local list lost the new book, or a
  removed book came back, until the next snapshot. An open book lost its place in the list for the same moment.
- The fix, in `AppCatalogStateCoordinator`: a snapshot whose imports are not the current ones keeps its remote half (server
  books, libraries, theme, hydration) and takes the imports, and their progress, as they are now.
- Android had the same bug by the same order: `combine` takes the imports, then builds the snapshot on `default`, and the import
  publishes on the main thread meanwhile. Same fix in the Kotlin `AppCatalogStateCoordinator`.
- Tests that force the order: `CatalogImportOrderTests` (3) holds the main actor between the read and the import;
  `AppCatalogImportOrderTest` (2) holds the snapshot's dispatcher. All five fail without the fix.
  `cancelAndRetryIgnoreTheOldCompletion` checks the list straight after the import again.
- Checked: the whole package passed once in full (4,004 tests in 28 targets). Two later full runs of the same code each had one
  failure, `LibraryPreferencesAdditionsTest.swift:86`: the Mac's preferences service was stuck, see the preferences entry above. The
  setup import tests ran 200 times, eight at once: 200 passed with the fix, twice; without it the strict check failed in 4 runs
  of 200.
  Android: all 491 `app` tests, detekt and lint.
- Not checked: on a simulator, a phone or a tablet.

**2026-12-25, fixes after the UX review of the shared look**

- In `main` since 25 December, together with the Android half. The [review](docs/design/loop-system/implementation/reviews/shared-look-ux-review.md)
  found 25 things on both apps, and its first table says what became of each. The Journal (finding 25) belongs to the session that rebuilds it.
- Done in three Codex passes and one fix round after a second Codex's review. Reports in `ios/reviews/`: `shared-look-ux-b.md`,
  `shared-look-ux-c.md`, `shared-look-ux-review.md`, `shared-look-ux-fixes.md`. The first pass (findings 1, 2, 4, 18, 19, 20) ended without a report.
- What a reader notices: search looks in the whole source; sort says its order and reverses; books picked for a list survive a
  change of source; filters show names and keep their place; an unreachable server is said in plain words; a comic's bars are
  dark in every theme; the reading card and Lists grow with larger text.
- Found on the simulator and fixed after the round: a filter change parked the results' heading behind the top bar; selecting or
  adding from there opened further down the grid; the page range panel hid its last row; "Show 12 books" wrapped.
- Checked: the whole package (4,001 tests in 28 targets) and the simulator build. Seen on an iPhone 17 simulator, iOS 27.2: Library,
  filters, sort, search, Settings, sign-in with a dead address, Theme, Lists, adding books, the three readers, and the first
  accessibility text size. Not checked: offline covers and picks across two sources (they need a server), the ✓ on a book's last
  page, VoiceOver, landscape, a real iPhone. The UI tests were built and not run.
- Known and older than this change: a catalog read that started before an import could land after it and empty the Local list for a
  moment. Fixed later the same day, see the entry above.
- Next: the owner's look on the phone, then the screens step.

**2026-12-25, the Journal on Loop (step 3 of the finishing plan in `docs/plans/LOOP_NATIVE_PLAN.md`)**

- In `main` since 25 December, together with the Android half. Not released. Waits for the owner's visual review.
- The Journal is lit panels, one light each (`LoopLight.swift`, the Kotlin's colours), led by its figures. The old
  dashboard, group headings, shelves and the chips "Time by title", "Stacks" and "By category" are gone.
- The panels' light drifts at 24 frames a second and stops off screen, behind a sheet, in the background and with Reduce
  Motion. Android's stands still until step 4.
- The review found an older bug and the round fixed it: a save that came back late could replace a newer rating or draft.
- Checked: 182 `FeatureJournalTests` and 211 `YabaiUITests` pass (9 known issues); the app and its UI tests build;
  `testJournalOverview`, `testZZJournalRatings` and `testZZWalkJournalPeriods` pass on an iPhone 17 simulator, iOS
  27.2. Seen in Graphite, Paper and at the largest text. A real iPhone and VoiceOver are not checked.
- Next: Lists. It shares none of the Journal's panels, so it need not wait for the owner's review of this one.

**2026-12-24, Loop's shared look on the iPhone (step 2 of the finishing plan in `docs/plans/LOOP_NATIVE_PLAN.md`)**

- In `main` since 25 December, together with the Android half. Not released. Waits for the owner's visual review.
- Type: `AppMaterialTypography` and `AppTypography` follow Loop, with letter spacing. `AppWeight` names the five weights that
  the Kotlin remaps (510, 560, 690, 780, 800). `AppWeightRuleTest` fails on a hand-set 400, 500, 600 or 700 on app text.
- Icons: `gen-icons.py` reads the Kotlin `AppIcons.kt` and `LoopIcons.kt`. The Android drawables it used to read are deleted.
- Rows and groups sit on the ground, panels use Loop's soft surface, and a selected list row uses the accent wash.
- Checked: the whole package (3,926 tests), the simulator build, and Library, Sort, Settings, Theme, Lists, Journal and a
  comic beside Loop on an iPhone 17 simulator. Not checked: the owner's phone, VoiceOver, Increase Contrast. Two older UI
  tests need new expectations: `testListsVisibility` ("Date added" is now "Sort") and `test7LibraryAccessibility` (needs an
  imported file).
- Next: the screens step (Journal first), once the owner has seen this one. Screen sessions don't edit `YabaiUI`; they ask for
  the change in the session that owns the shared look.

**2026-12-14, iPhone build 4 integrated into main**

- The integrated baseline includes `ios-port` through `6491472e` and the build 4 fixes. Use this baseline for
  follow-up work. The earlier slice instructions refer to the branch used before integration.
- Build 4 was installed on the iPhone. The [reader report](ios/reviews/astra-reader-integration.md) covers the
  tests, the macOS preferences failure and the intermittent local opening delay that still needs a sample.
- The library, progress, downloads, imports, reader, navigation and accessibility reviews have code and tests.
  Keep line 77 for landscape hit testing. The four follow-ups proposed in the slice 73 checkout move to
  lines 78–81 to preserve that existing check.
- On the phone, measure first tap and fast scrolling with cold and warm covers. Check that changing sort twice
  in Add books keeps untouched members. Scroll both ways across short EPUB chapters, compare 100%, 105% and
  110% text and check the same passage after reopening.

**2026-12-13, slice 74 (lane B, branch `claude/ios-slice-lane-b-74-27fdb8`, Opus): reader fixes from walkthrough 2, done**

- Scope: walkthrough 2 findings 1, 2, 5. No new Kotlin. Reports: `ios/reviews/reader-fixes-2-swift.md`, the review
  `reader-fixes-2.md`, the round `reader-fixes-2-swift-round-1.md` (with "Claude's changes after the round").
- **PDF blank in portrait, dead taps (finding 1): fixed.** An empty-page fit fed a zero size back into
  `configureViewport`, wiping the pager's width: the bitmap drew at 0×0 and every tap read as a centre tap. The measured
  size is now kept apart (`PdfReaderScreenState.swift`). Simulator: page 1 draws in portrait, side taps turn 1 → 2 → 1,
  a centre tap hides and shows the bars, the strip jumps.
- **EPUB page number and saved place (finding 2): fixed.**
  - `EpubPagination` pairs Readium's locator with its measured viewport and holds back the in-between reports at
    chapter edges, only for a pending turn or jump with a short deadline.
  - A restore opens on the first computed location, with one retry in the middle of the saved screen when Readium lands
    one screen early, and a deadline so "Finding your page…" always clears.
  - A sampled location counts only once Readium has computed it (it has a position): Readium's `currentLocation` starts
    as the initial locator.
  - Slide taps go to the navigator as on Android; the end of the book needs the window's trailing edge at the end.
  - Simulator: every tap and swipe there and back returns to the same screen and label, across chapter boundaries too;
    bursts return; a reopen shows the same paragraph and label; an untouched reopen keeps the saved place.
- **VoiceOver (finding 5): partly.**
  - The title and subtitle are one element (the comic's subtitle no longer comes after Settings).
  - The bars still come after the page: ordering them first with `accessibilitySortPriority` (on the content, the
    chrome or the top bar) made the bar buttons unhittable on the simulator, so the old order stays (Decisions).
  - The settings labels already follow Android ("Reader preferences" in the EPUB, "Reading settings" in the comic).
  - A spoken check is still the user's (walkthrough 2, question 4).
- Seed: a generated 30-page PDF ("Channel Markers": Letter, tall and landscape pages) joins the EPUB and the CBZ.
- Tests: Mac 733 in the five reader and app targets (PDF portrait regression, 16 EPUB pagination tests, the seed).
  `W12ReaderFixesTests` (simulator, seed of 9): PDF portrait, EPUB turns and reopen, untouched reopen and order pass;
  landscape fails on the older overlay bug, now line 77.
- Open:
  - Line 77, landscape settings: the reader bars are not hittable in landscape (lane C's report, confirmed in the EPUB and
    the comic, older than this slice).
  - An intermittent stall of the app's main thread for over 60 s right after opening a reader, seen in 3 of 7 full W12
    runs while two other lanes were building, with the EPUB and the PDF, never in 3 watched runs (Open questions).
  - Phone checks for the next walkthrough: the original Ninth House turns and reopen, Subway Art in portrait.

**2026-12-13, slice 76 (lane A, branch `claude/ios-slice-lane-a-76-efd89c`, Opus): speed leftovers from walkthrough 2, done**

- Scope: walkthrough 2 findings 6, 7, 8. No new Kotlin. Reports: `ios/reviews/speed-leftovers-swift.md` (with
  "Round 1"), `speed-leftovers.md`.
- All books scroll (finding 6): rows report their frames through `onGeometryChange` into a non-observable
  `LibraryViewportTracker` (new file), which keeps them ordered and intersects them with the latest offset in one pass,
  batched on the main queue. The per-row `GeometryReader` preference reduce is gone. Back to top reads a threshold
  Bool, not the position. The rail reads the active letter, not the first index. The paging anchor is written only when
  it changes. The cover prefetch task no longer restarts on every visible-index change: it reads the window after its
  delay.
- Page turns (finding 7):
  - `AppUiState` caches the selected item's index (refreshed when `items` storage or the selected id changes; left out
    of equality and hashing), so `selectedItem` and `isReading` no longer scan the catalog.
  - `AppStatePublication` exposes the same value under two observation keys. `uiState` fires on every change.
    `routeState` stays quiet for changes confined to raw progress, the journal snapshot and the pending-sync summary
    while a reader is open with no Finished sheet (Decisions).
  - The root, route, scaffold, top bar, reader destination and journal warmup read `routeState`, so the hidden library
    is not rebuilt on a turn.
- Kavita marquee (finding 8): the strip is a `drawingGroup()` of the two title copies, moved by one linear offset
  animation instead of a `TimelineView` re-running the body every frame. The timing and pauses are slice 68's.
- Measured (my own simulator `yabai-lane-a-76`, iPhone Air, iOS 27.2, Release, fresh 20,000-book seed per app, the
  before and after apps swapped under the same runner). The Mac was shared with two lanes (load average up to 1,000),
  so CPU time moved with the load; retired instructions did not:
  - All books, 20 fast swipes (W9): instructions 56.6–57.2 G → 50.9–53.0 G in a quiet pair, 58.4–61.4 → 54.1–60.3 G
    in a loaded one (about 7–8 % fewer). App CPU 14.9–17.6 s → 9.9–12.0 s (quiet), 25.1–26.2 → 20.1–24.0 s (loaded).
    XCUITest's own snapshots are inside these numbers.
  - EPUB, 12 tap turns (new `W12SimulatorSpeedTests`): 10.17 G → 10.03 G instructions, CPU 1.49–1.51 → 1.44–1.51 s.
    Time Profiler (attached to the app only) shows `selectedItem` 19 ms and `ReadableItem` copies 16 ms in 36 s
    before, 0 after. The simulator's turn is Readium's `EPUBNavigatorViewController.go` (about 850 ms in 36 s both
    times), and the hidden library's shelves never showed there. The phone's 50 ms per turn came with the user's
    19,593-item library on the phone CPU.
  - Kavita marquee: **not reproducible on the simulator.** Time Profiler of launch onto Kavita shows no
    `TextLayoutManager` or `ResolvedStyledText` frames in either build (the simulator draws text outside the app).
    The Mac test shows the strip's body is not re-evaluated per frame. The CPU saving needs the phone.
  - Mac benchmark (debug, 20,000 items): `selectedItem` 14.5 ms → 3 µs, `isReading` 14.2 ms → 5 µs thread CPU.
- Tests: 7 Swift tests added (observation of the grid, tiles, shelves and route keys, the viewport tracker, the
  marquee strip), 2 more in the fix round, 1 gated benchmark (`SelectionBenchmarkTests`). `W12SimulatorSpeedTests`
  (EPUB and comic turns, leaving a book the app relaunched into). Full `kit-test.sh` outside the sandbox: 3,541 tests in 28 targets, all pass; the app builds for the simulator (Release). After
  merging slice 75: 3,551 tests in 28 targets; `SyntheticLibrarySeederTests.localBooksOpenFromTheInProgressShelf`
  timed out once in its `eventually` wait under load and passed in three reruns (`YabaiAppTests`, then the suite twice).
- Review (second Codex session): one P2, fixed in one round. Leaving All books during a reverse scroll before the
  main queue drained saved the intermediate row (19/0 instead of 16/126). The tracker now flushes the final viewport
  synchronously when the screen goes away, and a queued batch is tied to its screen and context. The review found no
  missed update from the narrowed observation, no stale selection, and no change in cover order or the marquee pass.
- Needs the phone (next walkthrough): the scroll's main-thread share, the turn cost with the user's library, the
  Kavita marquee's CPU, and the strip's sharpness while it moves.

**2026-12-13, slice 75 (lane C, branch `claude/ios-slice-lane-c-75-d7428b`, Opus): reader sheets and the sort chip, done**

- Scope: walkthrough 2 findings 3 and 4. No new Kotlin. Reports: `ios/reviews/reader-sheets-and-sort-chip-swift.md`
  (with `-round-1`), `reader-sheets-and-sort-chip.md`.
- One Close per reader sheet (finding 3): `AppFloatingPanel` draws its `AppPanelHeader` only when given a title (as
  the Kotlin's draws none); the reader panels keep their own header, now pinned above their scrolling rows (the comic's
  Reading settings had it inside the scroll view; an iPhone deviation, the Kotlin's scrolls). The UI tests' close
  identifiers (`<testTag>-close`) moved onto those headers, the EPUB Font page's too. Titled callers (translation sheet,
  gallery) are unchanged.
- The sort chip (finding 4): the cause was SwiftUI's `HStack` sizing the less flexible chips first once the count
  widened the heading. The row now follows the Kotlin `LibraryFilterRow`: heading and count whole, 12, the sort chip
  whole at the end, only the Filters chip's slot gives way (scrolls sideways). The review found that a filtered count
  ("Comics 1,234 of 2,190") then left Filters 0 pt on 375 and 393 pt phones; by the user's choice (Decisions) the count
  moves under "All books" when the row is too narrow (`AppSectionHeading(countBelow:)`, a custom `Layout`, no state).
  Measured on the Mac: count and sort always whole, Filters at least 48 pt (375 pt, filtered, "Number of issues"); on a
  393 pt phone the count is always stacked, on 440 pt only with a filter or "Number of issues".
- Design system first: `LibraryHome` (iPhone, the heading row) and `AppSectionHeading` (count under the text) READMEs
  and their generators. **Not republished to the Design System artifact** (open).
- Tests added (Swift): the heading's inline and stacked forms rendered; the All books row mounted at 375, 393 and
  440 pt in 27 cases (unfiltered and filtered counts, three sort labels; Filters clicked); the real comic and EPUB
  Reading settings sheets scrolled with their header and Close pinned; one header per reader panel. Full kit suite: see
  the discussion log.
- Simulator (`W12ReaderSheetsTests`, new, own simulator `yabai-lane-c-75`, iPhone 16 Pro Max): in portrait the comic's
  Reading settings and Pages and the EPUB's Reading settings and Contents each show exactly one Close, tapped by its
  identifier; the All books row draws "Last read" at its full 118 pt. **Landscape not verified:** after rotating on the
  simulator the reader overlay keeps its portrait width (`epub-reader-overlay` 424×404 on a 956×440 screen; the comic
  likewise), so the bar's settings button outside it is not hittable. Not caused by this slice (no reader overlay code
  changed); W12 runs portrait only until it is fixed (Open questions).
- Seen in passing, not changed: the comic Reading settings' choice rows truncate "Spre…" and "Scre…" in portrait.

**2026-12-13, phone walkthrough 2 (line 73, lane A, branch `ios-slice-lane-a-73`, Opus, Claude only): done**

- Report: `ios/reviews/phone-walkthrough-2.md` (screenshots in `phone-walkthrough-2/`). Release build of `ios-port` at
  `13585089` on the user's iPhone 16 Pro Max, driven by `W6MeasureTests` (now leaving readers by identifier) and the new
  `W11PhoneWalk2Tests` (eight tests, `test08RestoreEpub` included), measured with App Launch and Time Profiler attached
  to the running app.
- Against walkthrough 1:
  - Cold launch: first frame 0.47–0.56 s (0.64), and the main thread is quiet from 2.5–3.5 s with 0.8–0.9 s of work
    (22.1 s in 48 s, a 14.1 s hang).
  - The library is drawn at 1.5 s (black until 5–7 s).
  - Idle Grimmory library: 1 ms in 22 s (2,839 ms in 8 s).
  - All books scroll: 30–32 % of the main thread (42 %).
  - Lists 0.86 s (4.2), Search 2.0 (3.5), Filters 1.8 (2.9), Journal 0.5 (2.1), comic idle 0.09 (1.5).
  - A tap turn about 150 ms (about 150 ms).
- Phone checks that pass:
  - Comic: one page per tap in portrait (78 → 79), spreads in landscape.
  - The left edge leaves both readers; page swipes still turn.
  - Three columns in All books, the Kavita grid and a series.
  - The book page title when scrolled, and the scroll-edge fade in Settings and Journal.
  - Library reselect scrolls to the top.
  - The readers go idle after their panels close.
  - Settings › Kavita.
  - The rotate-during-curl bug was not reproduced in one try.
- New lines:
  - 74 (B): the PDF blank in portrait; EPUB page and saved-place drift; reader VoiceOver order.
  - 75 (C): two close buttons in reader sheets; the "Last…" sort chip.
  - 76 (A): scroll invalidation, turn cost, the Kavita marquee's CPU text drawing.
- Not checked:
  - Hitches: Animation Hitches does not record on the phone (Open questions).
  - A CBR: none exists.
  - The icon: not on the first home page.
  - The launch screen: shorter than the first screenshot at 1.5 s.
- First launch ran on a new, since deleted, simulator: the app idles (one burst of about 1 s at about a minute after
  install).
- Net effect on the user's data: reading progress as before. The EPUB drifted to p. 165 during the walk and was put back
  on position 152 by `test08RestoreEpub`. 13 synced Journal sessions of about 20 s were added (question 2).
- Five questions for the user at the end of the report (Open questions).

**2026-12-13, slice 70 (lane B, branch `claude/ios-slice-lane-b-68-1abd7b`, Opus): reader accessibility and idle, done**

- Scope: walkthrough 1 findings 10 and 6. No new Kotlin. Reports: `ios/reviews/reader-accessibility-swift.md` (with
  "Round 1"), `reader-accessibility.md`.
- Accessibility (finding 10): every bar control of the EPUB, comic and PDF readers carries the Android wording as its
  label and a stable identifier: `reader-back`, `reader-settings`, `reader-contents`, `reader-pages`,
  `reader-page-slider` (the full list per reader is in the coder's report). The page slider is adjustable: its value is
  the visible page or range in reading order ("Page 12 of 40", the comic's spread range, the EPUB frame's second page),
  and increment or decrement steps one page or spread exactly as the pager's own turn does (a step past either end does
  nothing). The bars render pixel-identical to before. `W3ReaderTests` and `WalkSupport` tap the bars by identifier.
- Books on the simulator: the seed (`-YabaiSeedSyntheticLibrary`) also imports, through the app's own Files import, a
  generated EPUB (eight chapters, "Harbour Lights", at chapter three) and a generated 40-page CBZ ("Signal Flags", at
  page 12, on the reading card); their files are written before the catalog is committed. The library opens on Local
  after a fresh seed; `-YabaiSeedStartOnKavita` opens it on Kavita (W9 passes it). A changed seed needs the app erased on
  the simulator first (the guard never fills in a non-empty library).
- Idle (finding 6): **not reproduced on the simulator.** `W10SimulatorReaderTests` opens each seeded book, opens and
  closes its settings and dock panels, then measures 8 s idle: app CPU about 0 (0.000 to 0.008 s) with and without the
  panels, no XCUITest idle wait over 2 s, and leaving takes 1.76 to 1.92 s either way. So no idle fix was made; the
  phone's 20 s waits (real covers, the user's books, Readium on the device) are a line 73 check.
- Tests: 11 added (the bars' labels and identifiers, the sliders of all three readers over the real spread layout and
  save, the seeded books open with the app's loaders, the seed order) and four W10 simulator cases. Full `kit-test.sh`
  outside the sandbox: 3,531 tests in 28 targets, all pass; the app builds for the simulator (Release) and W10 passes on
  a fresh seed.
- Review (second Codex session): three P2 in the new slider (a step past the end cleared a finished comic; stepping
  back a spread saved its second page; Double read only one page) and one P3 (an interrupted seed could leave no books),
  all fixed in one round.
- Needs the phone (line 73): VoiceOver focus order and speech over the glass bars (the dock's caption texts are still
  separate elements beside the slider), and the busy reader after panels with the user's books.

**2026-12-13, slice 69 (lane B, branch `claude/ios-slice-lane-b-68-1abd7b`, Opus): reader behaviour on the iPhone, done**

- Scope: walkthrough 1 findings 3, 4 and 9. No new Kotlin. Reports: `ios/reviews/reader-phone-behaviour-swift.md`
  (with "Round 1"), `reader-phone-behaviour.md`.
- Comic Auto in portrait (finding 3): the page strip now takes the reader's spreads (one array built from the reader's
  size, direction, mode, pages and metadata) instead of deciding from its own 440×90 frame, so it shows single pages in
  portrait Auto and selects the right one. **The two-page turn (78 → 80) did not reproduce**: the coder and the reviewer
  drove 78 → 79 → 78 in portrait Auto through every path they could reach on the Mac (Slide and Curl, zero size first,
  landscape then portrait, stitched pairs, late metadata). The turn code was left alone; the phone check is line 73.
  Found on the way and fixed (pre-existing): rotating late in a book (page 150 of 202) landed on the last page and
  marked the book finished (the pager's count shrank before the target was remapped; now as the Kotlin: target from the
  resume position, no intermediate settlement); page metadata arriving during the tap delay dropped the tap (now keyed
  as the Kotlin: spread id, sizes, direction, fit).
- The left edge (finding 4): one shared 20 pt strip (`ReaderLeftEdge`, `FeatureReaderCore/ReaderPopGestureGuard.swift`,
  window coordinates) for the EPUB and the comic: a touch that starts there and moves right past 8 pt leaves the book
  (the native pop when it takes it, else a pan that dismisses); the page gesture yields at the same threshold. A
  left-zone tap, a swipe from inside the page, EPUB selection and a curl from the page's left half still turn. The left
  edge leaves also in a right-to-left comic.
- The status bar (finding 9): the status bar and the home indicator hide while reading with the bars hidden and return
  with the bars, whatever the immersive option says (Decisions); the option now only chooses who draws the reader's top
  bar (all three formats already choose immersive).
- Tests: 11 added (`ComicPhoneTurnTest`, `ReaderPhoneBehaviourTest`, `EpubPhoneEdgeTest`, the round's regressions); one
  Swift-only strip test that required the short-strip pairing was rewritten for both orientations. Full `kit-test.sh`
  outside the sandbox after merging slice 67: 3,520 tests in 28 targets, all pass; the app builds for the simulator
  (Release). Not tried on the simulator: the seeded library has no book files, so no reader opens there.
- Review (second Codex session): two P1 and one P2 in the comic turn path, all pre-existing; one P3 (a short swipe from
  the edge did neither); the rotation P1, the P2 and the P3 fixed in one round. Left open: a tap curl still animating
  when the phone rotates commits the old spread index (Open questions).
- Needs the phone (line 73): the gesture winners with Readium and UIKit (edge vs. page pan, the interactive pop), the
  status bar and home indicator with sheets over the reader, and whether the 78 → 80 turn is still there.

**2026-12-13, slice 68 (lane B, branch `claude/ios-slice-lane-b-68-1abd7b`, Opus): library screen speed, the marquee and the Library tab reselect, done**

- Scope: walkthrough 1 findings 13, 18 and 14. No new Kotlin. Run in two Codex halves so there was something to measure
  before the fix: first a synthetic library and a simulator measurement test, then the fix.
- Measuring on the simulator (first half, `reviews/library-speed-seed-swift.md`): the launch argument
  `-YabaiSeedSyntheticLibrary <count>` fills an **empty** library with two offline catalogs (Kavita and Grimmory, 10,000
  books each, 24 in progress each, long shelf titles), written in one transaction that checks the tables are empty, so it
  never touches a real library (Decisions). `YabaiUITests/W9SimulatorMeasureTests` (simulator only) measures the idle
  library, idle Journal, the All books scroll (`XCTCPUMetric`, `scrollingAndDecelerationMetric`) and the reselect.
  Results are read from the result bundle (`xcrun xcresulttool get test-results metrics`): a custom `XCTMetric` wrapper
  breaks XCTest's own metrics.
- The fix (`reviews/library-speed-swift.md`): the marquee animates render-side (`TimelineView` over one pass, as
  Compose's `basicMarquee(iterations = 1)`), measures the title once per title, style and width, and pauses when the card
  is off screen, another tab or a sheet (home's, the shelf browser's, Sort and view, delete) is in front, or the app is in
  the background; a card that comes back starts a fresh delay. `LibraryScreen`'s scroll-driven reads moved into small
  child views; sort modes and count labels are cached; grid tiles take an `Equatable` cell model. Reselecting the
  Library tab scrolls the library page, or the shelf's See all page, to its top (an iPhone deviation, Decisions), through
  a UIKit hook on the system tab bar (a tap on the selected tab, also on the minimised bar) and an instant jump (an
  animated `ScrollPosition` scroll stops short in the lazy stack).
- Numbers (iPhone Air simulator, iOS 26, Release, 20,000 seeded books, same runner, the app swapped): All books, 20 fast
  swipes, app CPU 32 to 37 s before, 13 to 16 s after (`scrollingAndDecelerationMetric` gives only the duration on the
  simulator, 2.6 s both; no hitch counts). After launch, app CPU from 15 s until idle: 4.3 s before (idle at about 55 s),
  2.0 s after (idle at about 35 s); both go fully idle (the single pass ends), so the simulator does not reproduce the
  phone's 35 % idle, which came with real covers and passes restarting behind other tabs. W9's idle numbers are noisy
  (launch work of line 66 and XCUITest's own queries); the reselect check passes (the reading card returns to y = 210).
  Feel, hitches and the idle battery cost still need the phone (line 73).
- Tests: no Kotlin tests in scope (the Android marquee instrumentation test is matched by a mounted-card test); 14 added
  in `FeatureLibraryTests`, `FeatureLibraryShelvesTests`, `YabaiAppTests` and `YabaiUITests` (source rules), 5 seed tests.
  Full `kit-test.sh` outside the sandbox: 3,472 tests in 28 targets, all pass; after merging slices 66, 71 and 72: 3,491
  tests in 28 targets, all pass, the app builds for the simulator (Release) and W9's reselect check passes.
- Review (second Codex session): one P1 (reselect skipped the selection call, so a pending book could still open after
  it), two P2 (the marquee kept running under the shelf browser and its sheets; reselect did nothing on the shelf page),
  one P3 (W9's reselect check too weak) and one weakened marquee test, all fixed in one round. Claude added from the
  simulator: the reselect did not reach the top at all (fixed in the same round), and changed W9 itself (plain metrics,
  a 20 s settle before the idle measurements, 10 pt tolerance on the returned card).

**2026-12-13, slice 72 (lane C, branch `claude/ios-slice-lane-c-71`, Opus): small library and screen fixes, done**

- Scope: walkthrough 1 findings 12, 15, 16, 17 and question 6. No new Kotlin.
- In progress (question 6): the 8 vs 9 was **not** the reading card's book. The card's book was already counted (the
  tab counts the whole list, Kotlin and Swift alike); Filters counts every started book, while the shelf skips
  "just started" ones (under 1 %, or page 1 of several; `LibraryShelvesStateComputer.kt`, kept). So the user's premise
  did not hold, and the eligibility stays the Kotlin's (a wider rule let a book opened once to page 1 take over the
  reading card; review P2). What changed, by the user's choice: the strip shows the reading card's book too, in shelf
  order; the tab shows whenever In progress has a book (also when it is only the card's); a reading-order card beyond
  the first twelve takes the strip's last slot. Just-started books stay off the shelf, as on Android (the user, 2026-12-13).
- Shelf covers (finding 12): no visual crop; the 96×171 was the unclipped image frame in the accessibility tree. The
  cover image is now hidden from accessibility (it is decorative). A Canvas redraw was tried and reverted (a per-cover
  Canvas is a scroll-speed risk on the grid).
- Top-level screens (finding 16): `.scrollEdgeEffectStyle(.soft, for: .top)` in `AppTopBar` (Settings, Lists, Library,
  the Finished browser) and `JournalScreen`. Sheets unchanged.
- Book page (finding 17): the header stays pinned and shows the book's title once the hero's title has scrolled out,
  and drops it when scrolled back (an iPhone deviation; the tablet's header scrolls away untitled; Decisions).
- First launch (finding 15): each server row is one button labelled "title, subtitle" (`AppSettingsRow` gained an
  optional `buttonLabel`); Kavita's row builds its Connect model when tapped (before, the page was pushed before the
  model existed and appeared only on the next update). No endless animation found in our code (the review sampled
  layer animations too); the 70 s idle wait stays for line 73 to measure.
- Tests: 4 Kotlin cases adapted to the decisions above (Kotlin names kept), none weakened or missing, 6 added. Full
  `kit-test.sh` outside the sandbox: 3,461 tests in 28 targets, all pass (YabaiUI's 9 known issues). The app builds for the
  iOS simulator. After merging slice 66: 3,470 tests in 28 targets, all pass. Not seen on the simulator: first launch (both shared simulators have a server saved; a clean one needs a
  new device), the scroll edge and the book-page title (a headless simulator takes no taps). Reports:
  `ios/reviews/library-screen-fixes-swift.md`, `library-screen-fixes.md`, `library-screen-fixes-round-1-swift.md`.
- Review (second Codex session): one P2 (above), two P3 (the reading-order card beyond twelve; two Kotlin test names),
  all fixed in one round with the reverts above.
- Seen in passing: on the iPhone 17 simulator with a small Grimmory library, a cold launch shows the empty ground for
  about 15 to 25 s before it restores the open book (both slices' builds, before slice 66 was merged). Line 73 should check it with slice 66 in.

**2026-12-13, slice 71 (lane C, branch `claude/ios-slice-lane-c-71`, Opus): app shell and defaults, done**

- Scope: walkthrough 1 findings 2, 11, 5 and 7. No new Kotlin; a correction to the app target and the cover-size default.
- Launch screen: `Yabai/Info.plist` has a `UILaunchScreen` dictionary (`LaunchBackground` colour, `LaunchMark` image, not
  inset by the safe area); the empty `INFOPLIST_KEY_UILaunchScreen_Generation` flag is gone from both configurations. It is
  the twin of Android's static splash before Android 13: the resting pose of `launch_mark.xml` at 288 points, centred, on
  the device's appearance (Paper `#FFF8F0` / `#405F6B` when light, Graphite `#101214` / `#B7C7D9` when dark). Then the
  theme ground until ready, as line 46 decided (no hold).
- App icon: the Android adaptive icon (foreground `ic_launcher_foreground.png` on `#FFF4E8`), the middle 72 of 108 dp
  shown as an Android launcher shows it, scaled down 8.86 % so the horns and the book base are not cut; one 1024 opaque
  PNG, an upscale of the only 432-pixel source. `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`. No dark or tinted variant
  (iOS derives them; `ic_launcher_monochrome.png` is there for a tinted one later).
- Both are generated by `ios/scripts/gen-launch-assets.swift` (Foundation, CoreGraphics, ImageIO; `--check` says whether
  the committed assets are current) into `ios/Yabai/Assets.xcassets`.
- Cover size: `defaultLibraryGridCellSizeDp` is now Small (96) on the iPhone (`layout.md`, Covers): the app state, the
  browse preferences and codec, the sort chip, the screen and See all. The Kotlin's 176 stays as
  `largeLibraryGridCellSizeDp` for the image-variant threshold and the sanitize fall-backs. All books and the series issue
  grid start at three columns at 393 points (they share the size). No migration (Decisions).
- Tests: 3 Kotlin cases adapted to the iPhone default (with a `layout.md` comment), the threshold cases keep 176, 5 added.
  Full `kit-test.sh` outside the sandbox: 3,456 tests in 28 targets, all pass (YabaiUI's 9 known issues). The app builds
  for the iOS simulator (no warnings in our code). On the iPhone 17 simulator: the launch screen in light and dark and the
  icon on the home screen. Not seen: All books at three columns (that simulator's saved state reopens a book, and a
  headless simulator takes no taps; the column count is tested). Reports: `ios/reviews/app-shell-defaults-swift.md`,
  `app-shell-defaults.md`.
- Review (second Codex session): one P3 (a Kotlin test name changed), fixed by Claude. No fix round needed.
- The phone still has to show: the launch screen (iOS caches it; after an update it may take a restart), the icon's
  sharpness and margins on the home screen, three columns in All books and a series.
- Found: since walkthrough 1 added the shared `YabaiUITests` scheme, Xcode makes no automatic `Yabai` scheme; the build
  command in "How a slice runs" now uses `-scheme YabaiUITests` (it builds `Yabai.app` for running).

**2026-12-12, phone walkthrough 1** (Opus, driven by the new test-only `ios/YabaiUITests` target plus `xctrace`, on the
user's iPhone with their library): `ios/reviews/phone-walkthrough-1.md`. These 21 findings feed the next fix slices.
- The blocker: a 19 s main-thread freeze on every cold launch (`LibrarySourceIndex.build`, quadratic).
- The majors: no launch screen; comic Auto pairs pages in portrait; the EPUB edge swipe turns back; All books
  defaults to Large; the shelf marquee keeps the main thread about 35 % busy; the grid scroll re-evaluates the
  library screen.
- The user's answers to the report's seven questions (2026-12-13): (1) they never set Large, so finding 5 is a wrong
  default; (2) the launch freeze is felt; (3) not sure they see the comic's two-page turn, so line 69 reproduces it
  first; (4) a left-edge swipe always leaves the book; (5) Search as a fifth tab is fine for now (Decisions);
  (6) the In progress shelf should count the reading card's book too; (7) the status bar hides while reading.
- Fix lines 66 to 73 added from the findings (2026-12-13, the dispatcher, at the user's request): lane A 66, 67, 73;
  lane B 68, 69, 70; lane C 71, 72. Finding 8 (Search) has no line, by the user's choice.

**2026-12-13, slice 67 (lane A, branch `claude/ios-slice-lane-a-66-90a3be`, Opus): main-thread recomputes, done**

- Scope: walkthrough 1's findings 19, 20, 21 and the launch cost slice 66 left. Performance only, no behaviour change;
  reports `ios/reviews/main-thread-recomputes-swift.md`, `main-thread-recomputes.md` (review),
  `main-thread-recomputes-round-1.md`.
- Search: no debounce and the quick state stays synchronous, as in the Kotlin (Decisions); a cached projection (the
  validated catalog with the query cleared) and a search index built on the first nonblank query (`CoreModel/
  LibrarySearchIndex.swift`) make a keystroke filter only. Lists: the prepared lookup is an immutable reference with a
  stable identity, assigned to observable state only when it changes (an equal republish deep-compared the whole item
  map, 710 ms in debug); previews, finished counts and first positions are kept per list while their inputs match;
  Lists search folds the query once. Pending progress: a first-position index per catalog (`AppCore/PendingCatalog.swift`)
  replaces the whole-catalog map built on every collect. Launch: `ModelStringMap`/`ModelStringSet` store a non-allocating
  UTF-16 key (no `[UInt16]` per lookup), series grouping and the source index compute each key once, ASCII fast paths
  for trim, blank, prefix and normalization.
- Release on the Mac, 20,000 items (opt-in `YABAI_BENCHMARKS=1 ... --filter Benchmark --no-parallel`; Claude, with
  `AppIntegrationTests` left out for the run): first catalog publication 62 ms (0.60 s after slice 66, 19 s on the phone
  before), index build 31 ms, cold `computeQuick` 54 ms; Search first "h" 20 ms Kavita / 12 ms Grimmory, warm keystroke
  about 1.4 ms; Lists first open 0.4 ms, equal refresh 1.1 ms, a Lists query 7.6 ms; a page turn's pending collect
  0.02 ms. Debug before → after (Mac): keystroke 1,200 → 8 ms, page turn 750 → 0.04 ms, publication 2.6 s → 0.37 s.
- The phone's 1.8 s Lists open did not reproduce with 20 local lists; the review's fixture (80 server reading lists of
  200, 10 collections of 100) found the equal-republish cost, fixed. Line 73 checks the phone.
- Tests: 14 added (storage key, query projection against fresh computations, list previews, pending order) plus gated
  benchmarks. Full `kit-test.sh` outside the sandbox: 3,483 tests in 28 targets, all pass. App not rebuilt for the
  simulator (no UI or iOS-only code changed).
- Review (second Codex session): 710 search comparisons against the `HEAD` code matched; one P1 (the Lists equal
  republish), two P2 (preview misses redo every list; the first Search key was not measured) and one P3 (the resolvable
  ids iterated in another order than Kotlin's), plus the Lists query cost; all fixed in one round.

**2026-12-13, slice 66 (lane A, branch `claude/ios-slice-lane-a-66-90a3be`, Opus): the launch freeze, done**

- Scope: walkthrough 1's blocker. Performance only, no behaviour change; reports `ios/reviews/launch-freeze-swift.md`,
  `launch-freeze.md` (review), `launch-freeze-round-1.md`.
- Fixed: `_modify` accessors on both subscripts of `ModelOrderedMap` and `ModelStringMap` (`CoreModel`), so an append
  through `map[key, default: []]` no longer copies the array (the quadratic `LibrarySourceIndex.build`, and the same
  pattern in series roots, continuation groups, filter sheets and tags); `caseInsensitiveCompare` compares scalar by
  scalar and stops at the first difference, with an ASCII fast path (it built Strings and a `Locale` per scalar: 96 %
  of the visible-items stage); text filters use hashed membership; the first series title is found lazily;
  `AppCatalogSnapshotMerge` (with the active ids and one `RemoteItemScopeIds` entry, whose verified items array the state
  shares) is built before the main-actor hop; `AppUiState ==` checks the catalog identity tokens before the deep array
  compares; the derived cache key reuses the source index's validated arrays. `computeQuick` stays on the main actor
  as in the Kotlin (Decisions).
- Measured on a synthetic catalog of 20,000 items (16,000 Kavita issues in 1,000 series, 3,000 Grimmory books), medians
  of three, opt-in benchmarks (`YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter
  LaunchBenchmarkTests --no-parallel`). Debug, before → after: index build 136 s → 1.2 s; cold `computeQuick` 39 s →
  1.6 s; main-actor part of the first catalog publication 25 s → 1.4–1.8 s. Release on the Mac (after only; Claude, with
  `AppIntegrationTests` left out of the manifest for the run, Open questions): index 0.58 s, cold `computeQuick`
  0.74 s, warm 0.045 s, main-actor publication 0.60 s. The phone took about 19 s before. The 300 ms goal is not met
  yet: the index build's remaining 0.5 s goes to line 67, the phone check is line 73.
- Tests: 9 added (map mutation and unique ownership, catalog reuse in two layers, the comparator against the old one
  over 900 pairs) plus 3 opt-in benchmarks. Full `kit-test.sh` outside the sandbox: 3,460 tests in 28 targets, all
  pass. The app was not rebuilt for the simulator (no UI or iOS-only code changed).
- Review (second Codex session): no behaviour regression found (maps, identity tokens, cache reuse, merge and
  observation order checked with scratch tests); one P1 (the benchmark starved the main actor and failed 28 checks in
  the normal `AppCoreTests` run), two P2 and one P3 (the slow title compare, linear filter membership, the eager series
  title), all fixed in one round.

**2026-12-12, slice 65 (lane B, branch `claude/gifted-darwin-bfbf4a`, Opus): the lists hosts on the phone, done**

- Scope: the Compose part of `app` §31 (`ListsRoute.kt`, `AppListLibraryModes.kt`, `AddToListHost.kt`,
  `AppListFinished.kt`, `AppSmartListSave.kt`, `AppCblImport.kt`, `AppHomeReadingOrder.kt`,
  `AppReaderListContextSaver.kt`, `AppListDownloads.kt`, `AppBookPageLists.kt`, the composable of
  `AppListsCatalogData.kt`; about 1,700 lines), split from line 46. Their logic (line 37) and screens (line 59) were
  ported; this line mounts them.
- Swift: in `YabaiApp`, the Lists tab replaces line 46's slot (overview and its search, a list's page and the manual and
  smart editors pushed in the tab's stack, New list and Save as list, What Lists shows, selection, reading orders, the
  library modes with Filters over list books, keep-downloaded, the CBL import through the Files picker), and outside the
  tab: Add to list from the book page and library selection, the home reading-order card, finished lists on the
  Finished screen, the reader's list context saved and restored, Save filters as list. About 1,170 Swift lines, with
  small slots in `FeatureLibrary`, `FeatureLists` and `FeatureJournal` (`reviews/app-lists-hosts-swift.md`, section 1).
- Tests: the two Kotlin unit files were ported by line 37 (6 cases, faithful); no instrumentation tests; 21 added over
  the real graph (`AppListsHostsTests`). `YabaiAppTests` 81. Full `kit-test.sh` outside the sandbox: 3,399 tests in 28
  targets; one failure, `added_book_page_top_and_pinned_primary_render` (two renders of the same book page differ by
  more than a pixel), passed on two reruns of `FeatureLibraryTests` (Open questions). After merging slice 64: 3,451 tests in 28
  targets, all pass, and the app still builds. The app builds for the iOS
  simulator, no warnings in our code, and the Lists tab shows Want to read on the iPhone 17 simulator. Reports:
  `ios/reviews/app-lists-hosts-swift.md`, `app-lists-hosts.md`, `app-lists-hosts-round-1-swift.md`.
- Review (second Codex session): one P1, three P2, one P3, all fixed in one round with regression tests: Remove from
  library in a list page's cover menu deleted an imported book without the confirmation; opening the list being edited
  from Search dropped its draft; Select several from Search left selection behind another list's page; Clear filters in
  Add books left the old filters saved; New smart list opened the last Library filter subpage. Claude added one from the
  simulator: the Lists tab had no side gutter (content at x = 0; now 16).
**2026-12-12, slice 64 (lane A, branch `claude/jovial-dubinsky-8d4181`, Opus): app integration tests, part 2, done**

- Scope: the other 46 `AppViewModelTest` cases (Kotlin line 1435 to the end), all 4 of `AppStartupLibraryStateTest`
  (on `createViewModel`, never ported; found by this slice), and the two real-server handoffs: slice 36's
  `ReadableAccessResolverTest` "offline cached readable file opens locally where supported" over the real Grimmory read
  cache, and slice 35's "startup probe does not call configured source APIs without source budget" over the real Kavita
  and Grimmory health checks with the raw API counters. Slice 34's "flush against Room-backed journal flows" has no
  Kotlin test behind it: nothing to port. With this, every Kotlin test set aside for an integration target is ported.
- Four new files in `AppIntegrationTests` (`AppViewModelLibraryTest`, `AppStartupLibraryStateTest`,
  `ReadableAccessResolverIntegrationTest`, `RemoteSourceConnectivityStartupIntegrationTest`), the shared support
  extended (an injectable owner scope, recording startup APIs); no production change. Reports:
  `ios/reviews/app-integration-2-swift.md`, `app-integration-2.md`, `app-integration-2-round-1.md`.
- Tests: 52 ported with their Kotlin names (11 faithful, 41 adapted only in how they wait), none disabled, no Stump case.
  `AppIntegrationTests` 107, three runs in a row. Full `kit-test.sh` outside the sandbox: 3,386 tests in 28 targets,
  all pass; after merging lane B's slice 46 (only this file conflicted): 3,430 tests in 28 targets, all pass.
- Review (second Codex session): one high, three medium, all about when a check may pass; fixed in one round (the two
  Back checks now run at once after a completed tap; the empty library-cache lookup, the failed startup scan and the
  first cover read wait for the right event). Fragile on purpose: the three stored-Kavita-library tests wait until the
  owner scope is back to exactly 17 tracked tasks (12 startup observers, 2 session listeners, 2 upstream collectors,
  the progress debounce); if line 46 or later changes the startup observers, they time out and the number needs
  updating (`AppViewModelLibraryTest.swift`, `restoreLibraries`).
- Found: pressing Back while a series selection's recompute is still pending leaves the series grid (open question).
- Stump: none added.

**2026-12-12, slice 46 (lane B, branch `claude/gifted-darwin-bfbf4a`, Opus): the app's root, phone frame and screen hosts, and the Xcode shell, done**

- **The app launches on the simulator.** `ios/Yabai.xcodeproj` was written by hand (no project generator here; Decisions):
  one iPhone app target `Yabai`, iOS 26, its sources the file-system-synchronized folder `ios/Yabai/` (a new Swift file
  there is compiled with no project edit), linking only the package product `YabaiApp`; `Yabai/Info.plist` adds
  `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` to the generated plist; the EPUB fonts are a folder
  reference to `feature/reader-epub/src/main/assets/fonts` copied as `fonts/`; automatic signing, no team; bundle
  identifier `com.example.unifiedreader` and display name "yabai" as placeholders (Open questions). Build command in
  "How a slice runs". On the iPhone 17 simulator it opens to first launch ("Where are your books?"), and with the
  first-launch flag set to the Library tab (Kavita not connected) with the tab bar.
- Split: line 46 was about 4,400 Kotlin lines with the lists hosts, so §31's Compose part became line 65 (lane B, next).
  Ported here: `MainActivity.kt`, `UnifiedReaderRoute.kt`, `UnifiedReaderScaffold.kt`, `UnifiedReaderTopBars.kt`,
  `SourceStartRoute.kt`, `AppJournalWarmup.kt`, `LibraryRoute.kt`, `LibraryTopBar.kt`, `LibrarySearchPanelHost.kt`,
  `LibraryBookPageHost.kt`, `ReaderFinishedHost.kt` (about 2,680). The drawer, rail, menu button and update rows are
  tablet-only or not ported.
- Swift: the shell is one `@main` file (`ios/Yabai/Sources/YabaiMain.swift`) with an orientation delegate; the rest is
  in `YabaiApp` (16 new files, about 2,300 lines): `YabaiRoot` builds one graph per process, starts it once, shows the
  ground or an error, applies `.yabaiAppServices`, the live `.unifiedReaderTheme`, the first-launch gate (suite
  `first_launch`, key `done`), and the four-tab frame (`AppTabBar`; Lists is a slot for line 65); Library with its top
  bar, search panel, book page and Downloads sheet (`itemsRevision` bumps when the ordered items change), the readers as
  pushed destinations over the hidden tab bar (portrait except readers), Journal with the warm-up, Finished at the root,
  Settings. The sync-settings projection is `FeatureSettings/SyncSettingsProjection.swift`. Small slots and `package`
  access in `AppCore`, `FeatureLibrary`, `FeatureSettings` and `YabaiUI` (`reviews/app-frame-swift.md`, section 1).
  `AppTabBar` now tints with the selected content colour (`onPrimaryContainer`, `onPrimary` for character themes); the
  old `primaryContainer` tint made the selected tab nearly invisible on the simulator.
- Tests: 9 Kotlin unit cases ported faithfully (`SourceStartRequestRestoreTest`, `SourceListOrderTest` case 3,
  `LibraryRouteHeaderTest`, `LibraryScreenTransitionTest`); of the 8 instrumentation cases 6 are adapted as Mac tests
  over the real graph (weaker than a UI test; the review lists each gap) and 2 omitted (grid-only view mode, Android
  splash drawable); 29 added. `YabaiAppTests` about 62. Full `kit-test.sh` outside the sandbox: 3,319 tests in 27
  targets, all pass (YabaiUI's 9 known theme issues); after merging slice 43: 3,378 tests in 28 targets, all pass. The
  app builds for the iOS simulator with `xcodebuild`, no warnings in our code, before and after the merge. Reports: `ios/reviews/app-frame-swift.md`, `app-frame.md`, `app-frame-round-1-swift.md`.
- Review (second Codex session): two High, five Medium, one Low, all fixed in one round with regression tests: search
  opened from Journal or Settings showed stale Library results; a reader completion landing after Back left an
  invisible completion blocking the library refresh; Finished kept Read next after the next book vanished; a paging
  change replaced the Library screen and lost the filter facet and scroll target; a shelf's Select ignored books
  outside the loaded page; the journal warm-up ran inside a reader; the series bar had no Offline and Retry; the home
  shelf tab was not restored and was coupled to See all. Claude added two from the simulator (the tab tint, a clipped
  source name on the source button).
- Not checked: anything interactive on the simulator (it runs headless here, so no taps), the phone, live servers.
**2026-12-12, slice 43 (lane A, branch `claude/jovial-dubinsky-8d4181`, Opus): app integration tests, part 1, done**

- Split (the line's own rule): the Kotlin in scope is 5,674 test lines (`AppViewModelTest` 3,394,
  `AppViewModelRemoteDownloadsTest` 635, `AppViewModelTestSupport` 1,645). Line 43 took the shared test graph, all 15
  `AppViewModelRemoteDownloadsTest` cases and the first 40 `AppViewModelTest` cases (Kotlin lines 63 to 1434, less the
  one slice 38 ported); new line 64 takes the other 46 and the real-server handoffs of slices 34 to 36.
- New test target `AppIntegrationTests` (8 files, about 2,300 lines; no production change): `AppViewModelTestSupport`
  builds `AppStateServices` by hand with the real `AppViewModel`, both real remote sources and their coordinators over
  fakes (not through `YabaiAppGraph`, as Kotlin's support does not use Hilt), with the fakes split by topic (catalog,
  reader, downloads, progress, servers). Health checks default to none, as Kotlin's. Waits are bounded polls of the
  owner's state plus an injected virtual clock. Reports: `ios/reviews/app-integration-1-swift.md`,
  `app-integration-1.md`, `app-integration-1-round-1.md`.
- Tests: 55 ported, all with their Kotlin names (5 faithful, 50 adapted only in how they wait), none disabled, no Stump
  case existed. `AppIntegrationTests` 55, three runs in a row. Full `kit-test.sh` outside the sandbox: 3,334 tests in 28 targets, all pass.
- Review (second Codex session): two high, five medium, two low. Fixed in one round: four timing adaptations that let a
  check pass early or cover a different sequence (the startup no-notice check, the offline-then-online case), and five
  graph differences (health checks defaulted to two real probes; the pending flush shared the owner's reader tracker;
  read status also wrote the journal; fakes copied the caller's collections; a negative page count was clamped).
  Finding 1 restored the Kotlin's back-to-back catalog sends in "series route survives process death until the catalog
  has loaded"; the saved key can still be lost (3 of 80 in the review's run), the open question below, so those two
  assertions run under an intermittent `withKnownIssue`. Finding 2 accepted (Decisions).
- Stump: none added.

**2026-12-12, Grimmory list errors (lane A, branch `claude/jovial-dubinsky-8d4181`, Opus, before slice 43): done**

- Closes the open question from slice 37. `AppGrimmory`'s shelf and magic-shelf adapters now go through
  `GrimmorySessionRequests.withLists` (as `AppKavita`'s `withLists`): "Grimmory is not connected." and every
  `GrimmoryError` (a server refusal, "no magic shelf … now", a refused rule) become `ListsError.illegalState` with the
  same text, so the toast reads "Grimmory didn't save that: <reason>" as Kotlin's `IllegalStateException` does;
  transport errors and cancellation pass through ("Couldn't reach Grimmory"). The two magic-shelf refusals throw
  `ListsError.illegalState` directly. Made by Claude (no Codex round: about 20 lines). `GrimmoryListErrorsTest` (4
  added); `AppGrimmoryTests` 84, all pass.

**2026-12-12, slice 45 (lane B, branch `claude/wizardly-curran-73e823`, Opus): the app's dependency assembly, done**

- Scope after R: the Hilt wiring of `AppModule`, `AppCoroutinesModule`, `AppPreferencesModule`, `AppReaderModule`,
  `AppTranslationModule`, `ReaderDisplayPreferencesModule`, `RemoteSourceContributionsModule` with
  `EmptyRemoteSourceContributionsModule`, the `@Module` parts of `AppListsModule` and `AppLibraryTags`,
  `UnifiedReaderApp`, and the two server modules `KavitaSourceModule` and `GrimmorySourceModule` (moved to `source:*` in
  R); not `AppUpdatesModule` or `MainActivity` (line 46). About 1,300 Kotlin lines.
- New package target `YabaiApp` (13 files, about 860 lines; Decisions): `YabaiAppGraph` builds every object once from a
  `YabaiAppConfiguration` (directories, `UserDefaults` suite names, Keychain service and secure storage, URLSession
  configuration, network monitor, clock, the servers to wire), and `start()` runs the stale RAR cleanup, then
  `observeCatalog()`, `observeLists()`, the tag sortings and the startup initializer on the application scope, then the
  state owner's `start()`. The per-server Hilt maps are `SourceType`-keyed dictionaries with empty defaults; `AppCore`
  gained `ReaderDocumentResolver` (local file, then download, then source read cache), which the EPUB and PDF factories
  use. Real defaults: Application Support (`yabai.sqlite`), Caches, Documents for imports, the bundle identifier (or
  `com.example.unifiedreader`) as Keychain service. Reports: `ios/reviews/app-assembly-swift.md`, `app-assembly.md`,
  `app-assembly-round-1.md`.
- Tests: the three post-refactor contract tests (`RemoteSourceAssemblyTest` 3, `RemoteSourceContributionsContractTest`
  5, `RemoteSourcesContractTest` 3) ported over the real graph; 12 added (the graph in a temporary directory with
  isolated defaults and an in-memory Keychain, shared singletons, stored sessions, start order, cancellation, two
  independent graphs, the document resolver). `YabaiAppTests` 20, `AppCoreTests` 520. Full `kit-test.sh` outside the
  sandbox: 3,275 tests in 27 targets, all pass. `YabaiApp` (with the iOS-only EPUB factory) builds for the iOS
  simulator, no warnings.
- Review (second Codex session): two P2, one P3. Fixed in one round: the book-file fallback order lived in the assembly
  (moved to `AppCore`); the contract tests were missing (the brief wrongly said there were none). Accepted: the stores'
  own collectors start when the graph builds them, as Android's eager Hilt singletons do (Decisions).
- Left for line 46 and the app shell: the Xcode app project `ios/Yabai` (`@main`, Info.plist with
  `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`, the bundled fonts, signing), which builds one
  `YabaiAppGraph` and awaits `start()` before showing readers; the root modifier, live theme, journal subscription, list
  effects, screens, scene handling and the sync-settings projection (`app-assembly-swift.md` section 4).
- Stump: none added.

**2026-12-12, slice 38 (lane B, branch `claude/wizardly-curran-73e823`, Opus): `AppCore` state owner, done**

- Scope after R: `AppViewModel.kt` (1,038) and `AppInitialUiStateFactory.kt` (46), whole; `AppToasts.kt` (line 30) and
  `AppViewModelSupport.kt` (lines 28, 40, 41) were done. Lines 39 to 41 took the per-server pieces the queue line once
  named.
- `AppCore` gained 10 files: `AppViewModel` (a `@MainActor @Observable` owner, 240 lines: entry points, injected
  lifetime, forwarding) over `AppStateServices` (the collaborators, built by line 45), `AppStatePublication` (state,
  route save, observation streams, the download completion signature), `AppOwnerStartup` (Kotlin's `init` as an ordered
  `start()` the caller runs once), `AppOwnerBooks`, `AppOwnerLibrary`, `AppOwnerReader`, `AppOwnerSync`,
  `AppJournalSnapshots` and `AppInitialUiStateFactory`. Existing coordinators split a synchronous begin from the async
  run where Kotlin's main-immediate prefix needs it (remote sources, connectivity startup and retry, network change,
  comic preferences, read status). `DataRepository`'s `ApplyReadStatusChangeUseCase` gained a `package` synchronous
  `begin`; `RemoteSourceHealthCheck` now has `beginCheck()` returning an immediate or pending `RemoteSourceProbe`, with
  `AppKavita`'s and `AppGrimmory`'s health checks answering "not configured" inline. The owner neither takes nor exposes
  the lists model (line 46 passes it to the host). No new edges. Reports: `ios/reviews/app-state-owner-swift.md`,
  `app-state-owner.md`, `app-state-owner-round-1.md`.
- Tests: `AppInitialUiStateFactoryTest` (4) and one `AppViewModelTest` case that needs no server code ported; the other
  101 (`AppViewModelTest` 86, `AppViewModelRemoteDownloadsTest` 15) are line 43's, listed by name in the coder's report.
  23 added. `RemoteItemScopeIdsTest`'s identity tests now use their own task-local cache (the flaky test, fixed).
  `AppCoreTests` 517. Full `kit-test.sh` outside the sandbox: 3,252 tests in 26 targets, all pass. `AppCore` builds
  for the iOS simulator, no warnings.
- Review (second Codex session): one P1, one P2, two P3, all fixed in one round. Marking a book finished deferred its
  local write (lost when the owner cleared in the same turn; 7 of 80 mark-then-undo pairs ended finished); a retry of a
  source with no session stayed Checking past return; the owner exposed a writable cover reset counter; the lists model
  had become an owner dependency.
- The saved series selection at startup: kept the Kotlin's behaviour (the intermediate local-only, ready snapshot
  clears the key and saves the cleared route), reproduced in a test. Still needs the Android check (Open questions).
- Left for line 43: the 101 tests and the shared test graph over `AppCore`, `AppKavita` and `AppGrimmory`. Line 45:
  build `AppStateServices`, one owner scope, the paging cache, stores and probes, the lists owner, and call `start()`.
  Line 46: bind the owner to the root and screens (the coder's report, section 6).
- Stump: none added.

**2026-12-12, slice 37 (lane B, branch `claude/wizardly-curran-73e823`, Opus): `AppCore` lists integration, done**

- Scope after R: the non-UI part of the 12 files of survey §31 (`AppListsModule`, `AppListsCatalogData`,
  `AppListLibraryModes`, `AppSmartListSave`, `ListsRoute`, and the decisions inside the composables of `AddToListHost`,
  `AppBookPageLists`, `AppCblImport`, `AppHomeReadingOrder`, `AppListDownloads`, `AppListFinished`,
  `AppReaderListContextSaver`). Same files as the survey; `provideServerListStores` now takes a `SourceType`-keyed map
  (its ordering is a function line 45 calls), and Want to read's binding moved to the source modules.
- `AppCore` gained 15 files: the lists owner (observed state and device writes) split from `AppListDrafts` (creation,
  edits, restore) and `AppServerLists` (refresh, server changes, mirror), plus route, top-bar and presentation effects
  and one file per lifted composable. Pure rules went to `FeatureLists` (`ListLibraryModes`, `ListDestinations`,
  `ListCatalogBooks`, `ListPageFilters`, `ListPageMenu`, the last shared with slice 59's page). New edges
  `AppCore → FeatureLists` and `AppCore → FeatureJournal`. `AppUiState` gained two internal identity tokens (progress,
  on-device ids) like line 33's. `ListsScreenActions`' callbacks are `@MainActor`. `AppKavita`'s list adapters map a
  `KavitaError` (a server refusal or "not connected") to `ListsError.illegalState`, so the toast keeps the reason as
  Kotlin's `IllegalStateException` does. Reports: `ios/reviews/app-lists-swift.md`, `app-lists.md`,
  `app-lists-round-1.md`.
- Tests: all 11 Kotlin tests due here ported faithfully (`AppListLibraryModesTest` 4, `AppListsCatalogDataTest` 2,
  `SourceListOrderTest` 1 and 2, the deferred assertions of `AppConnectionStateTest` 4 to 6); `SourceListOrderTest` 3
  (`toSyncSettingsUiState`) goes with line 46. 23 added. `AppCoreTests` 489, `FeatureListsTests` 106, `AppKavitaTests` 143.
  Full `kit-test.sh` outside the sandbox: 3,140 tests in 25 targets, all pass; after merging lane A's slice 41 (only
  this file conflicted): 3,224 tests in 26 targets, all pass. No Kotlin fixtures (Android module).
- Review (second Codex session): two high and four medium; five fixed in one round (Select all over a fallen-back chip
  hid other servers' lists; a cancelled magic-shelf refresh reported a save; a server refusal lost its reason; a
  retained page kept selection after losing ownership; one server's pending request blocked another's), plus the owner
  cut from 269 to 223 lines. One accepted as a deviation (Decisions). Claude moved the "not connected" guard onto the
  mapped error.
- Left for line 38: `ListLibraryActions` over `AppUiState`, the browse controller and navigation; the reader's list
  selection and `restoreReaderListContext`; `keepDownloadedAction` with the connectivity policy. Line 41 landed first and
  throws `GrimmoryError` from its shelf adapters: open question below. Line 45:
  the stores, `provideServerListStores`, one owner and `observeLists` on the application scope. Line 46: the host
  checklist in `app-lists-swift.md` §2 and §6 plus `app-lists.md` "Scope, boundaries and line 46" (selection into a
  series, seeding each browse context once, Filters for smart modes, the two selection-bar inputs), and
  `SourceListOrderTest` 3.
- Stump: none added.

**2026-12-12, slice 41 (lane A, branch `claude/keen-thompson-a054bd`, Opus): `AppGrimmory`, done**

- Scope after R: every file of `source/grimmory/` except the Hilt module, 23 Kotlin files (about 2,250 lines) as 24
  Swift files in the new target `AppGrimmory` (the credential store split into `GrimmoryCredentialStore.swift` and
  `KeychainGrimmoryCredentialStore.swift`: account `unified_reader_grimmory_credentials`, no extra field, a stored
  sign-in without a refresh token reads as none). `GrimmorySourceModule.kt` is wiring: the table of what it binds is in
  `ios/reviews/app-grimmory-swift.md` for line 45. Edges of `AppGrimmory`: `CoreModel`, `DataGrimmory`,
  `DataRepository`, `FeatureReaderCore`, `AppCore`, `YabaiUI`, `FeatureLibrary`, `FeatureLibraryCovers`,
  `FeatureDownloads`, `FeatureLists`, `FeatureSettings` (all edges of Android's `source:grimmory`). Outside the target:
  `AppCore` gained `SourceDocumentReadCache` (`source:core`'s contract, refining `FeatureDownloads`'
  `RemoteDocumentReadCache` with `documentUriForReading`); `DataGrimmory`'s `grimmoryLongOrNull` is public. Reports:
  `ios/reviews/app-grimmory-swift.md`, `app-grimmory.md`, `app-grimmory-round-1-swift.md`.
- Tests: all 50 Kotlin tests of `source:grimmory` and slice 35's Grimmory startup health check ported (17 adapted for
  the Keychain store, files and virtual time), `GrimmoryTestSupport.kt` as test support; 29 added. `AppGrimmoryTests`
  80. Full `kit-test.sh` outside the sandbox after the fix round: 3,192 tests in 26 targets, all pass. No Kotlin
  fixtures (Android module).
- Review (second Codex session): two P2 and three P3; four fixed in one round, one accepted. Fixed: neither progress
  sync implemented slice 36's `completesSyncImmediately`, so opening a downloaded book with no session deferred the
  open and a quick switch to Lists lost it (now true for an unsupported item, no session or no remote id, in
  `AppGrimmory` and in slice 40's `AppKavita`); a cancelled sync still replaced the journal cache and pushed the journal
  after the reading-history pulls (`DataGrimmory` now checks cancellation after the group, Kotlin's `coroutineScope`);
  address failover retried a `URLError(.cancelled)` that wraps a network error (`DataRepository` now rethrows
  cancellation before the retry check); the connect test allowed a sync or refresh. Accepted (Decisions): progress
  reported through the public `RemoteSource` reaches the callback off the caller's actor.
- Open, from the coder: Android's `AppGrimmoryCoordinator` leaves `hasCatalogChanges` at its default (true) after an
  unchanged refresh while it skips the cover reset; the Swift does the same. Malformed stored EPUB locators were not
  compared (exotic input).
- Stump: none added.
- Next in lane A: 43, which needs lane B's 38 (open). Lane A has no eligible line.

**2026-12-12, slice 40 (lane A, branch `claude/keen-thompson-a054bd`, Opus): `AppKavita` part 2, done**

- Scope after R: the other 14 files of `source/kavita/` (`AppKavitaCoordinator`, `AppKavitaRemoteSource`,
  `KavitaRemoteSourceHealthCheck`, `KavitaProgressSyncService`, `KavitaContentRepository`, `KavitaPageSource`,
  `KavitaCoverRepository` with `KavitaCoverDataSource`, `KavitaCoverAccess`, `KavitaBookDescriptionSource`,
  `KavitaWantToReadAdapter`, `KavitaCollectionClientAdapter`, `KavitaReadingListClientAdapter`,
  `KavitaJournalSessionClientAdapter`, `KavitaSourceJournalPusher`), about 1,380 Kotlin lines, as 14 Swift files in
  `AppKavita`; `KavitaAuthHelpers.swift` gained a small shared request wrapper (failover plus the stored-session runner,
  one runner per adapter as in Kotlin). `KavitaSourceModule.kt` is Hilt wiring and is not ported: the coder's report
  (`ios/reviews/app-kavita-2-swift.md`, "Wiring") has the table of what it binds, for line 45. New edges of `AppKavita`
  (all edges of Android's `source:kavita`): `CoreCommon`, `FeatureLibrary`, `FeatureLibraryCovers`,
  `FeatureReaderComics`, `FeatureDownloads`, `FeatureLists`, `FeatureSettings`. No lower target changed. Reports:
  `ios/reviews/app-kavita-2-swift.md`, `app-kavita-2.md`.
- Tests: 40 Kotlin tests ported (`AppKavitaCoordinatorTest` 8, `KavitaCoverRepositoryTest` 3, `KavitaPageSourceTest` 27,
  and slice 35's two Kavita startup health checks), 18 of them adapted for virtual time, `File`/`Bitmap` and
  cancellation messages; `KavitaTestSupport.kt` ported as test support. 21 added. All 100 tests of `source:kavita` are
  now ported (lines 39 and 40). `AppKavitaTests` 142. Full `kit-test.sh` outside the sandbox: 3,045 tests in 25
  targets, all pass. After merging lane B's slice 36 (only this file conflicted): 3,108 tests in 25 targets, all pass. No Kotlin fixtures (Android module).
- Review (second Codex session): one medium, two low; no fix round. The medium is accepted as a deviation
  (Decisions): a chapter-dimensions response that succeeds after `clear()` is not cached in Swift, where Kotlin's
  still-running `async` writes it. The default prefetch test checks the window's order and the request set, not the
  start order (Kotlin's order comes from its virtual dispatcher; accepted). Claude fixed the third: the startup fake now
  fails the calls the probe must not make, as Kotlin's `error("Not used")` does.
- Stump: none added.
- Next in lane A: 41 (`AppGrimmory`); 43 needs lane B's 38.

**2026-12-12, slice 36 (lane B, branch `claude/awesome-mayer-5930f2`, Opus): `AppCore` comic sources and reader and download actions, done**

- Scope after R: `AppReaderCompletionOrder`, `AppReaderCoordinator`, `AppReaderNextItemResolver`,
  `AppRemoteDownloadController`, `ReadableAccessResolver`, `RemoteReaderContentPreparer`,
  `DownloadedRemoteComicPageSource`, `ComicPageSourceCacheController.kt` (the cache contract and
  `CompositeComicPageSource`: the access choice the queue line placed in `AppModule.kt:820-882` moved here in R) and
  `source:core`'s `SourceComicPages`; about 1,430 Kotlin lines.
- `AppCore` gained 11 Swift files. `AppReaderCoordinator` (509 Kotlin lines) is split into `AppReaderCoordinator`
  (navigation, close, entry points), `AppReaderOpening` (selection generation, access, preparation, open) and
  `AppReaderCompletion` (candidates and next book); `DownloadedRemoteComicPageSource` into the page source and
  `DownloadedComicRecords` (record provider, inspection, diagnostics). Line 35's `ComicPageSourceCacheController` gained
  the reader memory trim and clear (the no-op default on a forwarding overload, by `AGENTS.md`). `SourceComicPages` is a
  class-bound protocol refining `ComicPageSource` that `RemoteComicPageSource` conforms to. Outside `AppCore`:
  `DataRepository`'s `SourceProgressSync` gained `completesSyncImmediately(item:)` (default false; lines 40 and 41 must
  return true when there is no session, as Kotlin's synchronous session read does) and `SyncItemProgressUseCase`
  forwards it; `FeatureReaderComics`' RAR codec keys solid extractions by a per-cache-root generation that invalidation
  bumps synchronously. No new edges. Reports: `ios/reviews/app-reader-actions-swift.md`, `app-reader-actions.md`,
  `app-reader-actions-round-1.md`.
- Tests: of 30 Kotlin tests 26 ported, 3 kept disabled (`DownloadedRemoteComicPageSourceTest`'s copied ZIP and RAR
  archive cases: Android's content-URI copy cache has no iOS counterpart, 2026-12-10 archive rows), 1 set aside for line
  43 (`ReadableAccessResolverTest` "offline cached readable file opens locally where supported", the real Grimmory read
  cache). 34 added. `AppCoreTests` 463. Full `kit-test.sh` outside the sandbox: 3,047 tests in 25 targets, all pass.
  `AppCore` and `FeatureReaderComics` build for the iOS simulator with `xcodebuild`, no warnings. No Kotlin fixtures.
- Review (second Codex session): three P2, two P3 and a rule breach, all fixed in one round. Back in the same turn as a
  completion with no lookup left a closed book in completion state (Kotlin publishes before returning); a progress pull
  that completes at once still deferred the open, so a quick switch to Lists lost it; a RAR invalidation could return
  before the old solid extraction was unusable (8 of 8 reopens read it when the scope ended first); a restart overlapped
  the old archive producer; an empty download batch reported a turn late; an empty same-signature protocol default.
- Left for lines 40 and 41: `completesSyncImmediately` in the Kavita and Grimmory progress syncs. For line 43: the
  real offline Grimmory EPUB read. For line 46: background and memory-warning trims through the composite. Open
  question: the RAR generation is in memory (below).
- Stump: none added.
- Next in lane B: 37 (needs 20, 21, 30, 32, 33, 36).

**2026-12-12, slice 35 (lane B, branch `claude/awesome-mayer-5930f2`, Opus): `AppCore` source lifecycle and startup, done**

- Scope after R and the Stump removal: `AppRemoteSourcesCoordinator`, `RemoteSourceConnectionController`, its factory and
  `RemoteSourceConnectionForm`, `RemoteSourceConnectivityStartupCoordinator`, `AppNetworkChangeCoordinator` (with
  `StoredSessionServerAddressPreference`), `AppStateHydrator`, and of `AppStartupInitializer` the startup tasks, the
  once-only guard and the download recovery; about 600 Kotlin lines. The three per-server controllers became
  `App…RemoteSource` in R (line 39 and lines 40 and 41); the Kavita and Grimmory health checks moved to `source:*` and
  stay with lines 40 and 41; `SourceSyncTimes` was line 28.
- `AppCore` gained 10 Swift files (`StoredSessionObservation` and `RemoteSourceLibraryLists` split out of the
  controller). `CoreCommon`'s `AppStartupTasks.initialize()` is now `async throws` (Kotlin's suspend function can throw;
  a failed recovery or a cancellation reaches the caller and the guard is set only after success); its callers in
  `RoomReaderSessionStore` and `DataLocal`'s `LocalDocumentStore` gained `try`, no other change. No new edges. Reports:
  `ios/reviews/app-source-lifecycle-swift.md`, `app-source-lifecycle.md`, `app-source-lifecycle-round-1.md`.
- Tests: of 26 Kotlin tests 23 ported (one weakened: the zero-budget startup case asserts no entry into two budget
  doubles where Kotlin counts the real checks' API calls; the counters go to line 43), 3 set aside: "kavita startup
  health check accepts current access token before refreshing" and "kavita startup health check refreshes after
  rejected access token" for line 40, "grimmory startup health check refreshes its session without fetching catalogs"
  for line 41. 24 added. `AppCoreTests` 400. Full `kit-test.sh` outside the sandbox: 2,958 tests in 25 targets, all
  pass; after merging slice 60 (only this file conflicted): 2,984 tests in 25 targets, all pass. `AppCore` builds for the iOS simulator with `xcodebuild`, no warnings. No Kotlin fixtures (Android module).
- Review (second Codex session): three P2 and two P3, all fixed in one round. A reader hydration cancelled on its own
  cancelled the remote catalog's load through the task group, leaving it marked hydrated and empty (children now
  surface their own cancellation at their await, in Kotlin's order); a cancelled library lookup ended the session
  observation (now local to the lookup, as `collectLatest`'s child); a queued session value could publish after the
  scope was cancelled; a sync progress report made on the main actor was lost on cancellation; the test doubles marked a
  successful retry as an error.
- The open question (saved series at startup): the added test drives the composite repository through the hydrator and
  line 33's catalog state and reproduces the drop: local item only, not ready, selected → local item only, ready,
  cleared → three items, ready, cleared. It asserts the Kotlin's behaviour; the Android check stays open for line 38.
- Stump: none added.
- Next in lane B: 36 (needs 24, 25, 26, 27, 29, 30, 32, 33, 34, 35, 62).

**2026-12-12, slice 60 (lane A, branch `claude/ios-slice-lane-a-60-4f8cad`, Opus): Settings screens and first launch, done**

- Scope: the 13 composable files of `feature:settings` (`SettingsScreen`, `SettingsHub`, `SettingsLayout`,
  `SettingsPage`, `ThemeSettingsPage`, `SourceSettingsPage`, `SourceLibraryGroup`, `ReadingDefaultsGroup`,
  `ServerConnectionForm`, `SyncStatusSettingsPage`, `FilterChipsSettingsPage`, `LicensesSettingsPage`,
  `SourceStartFlow`), about 2,800 lines with slice 19's logic, drawn in `FeatureSettings` (15 new Swift files). New edges:
  `FeatureSettings` → `FeatureNavigation`, `FeatureTranslation` (as on Android), and a resource. `YabaiUI` gained one
  defaulted parameter, `AppTextField(contentType:)` (`.username`, `.password`, `.URL`; iOS input modifiers only when
  set). Reports: `ios/reviews/settings-screens-swift.md`, `settings-screens.md`, `settings-screens-round-1-swift.md`.
- On the iPhone (Decisions): the Settings tab is the hub with no title and no update rows; pages are pushed with Back,
  the system's back swipe and the Kotlin's transition rule; the sign-in form is one column with saved-password content
  types; Filter chips use the kit's tab pills and reorder handles; Source order is `FeatureNavigation`'s group; the
  Translation page is slice 57's `TranslationSettingsContent(service:)`. First launch is a full screen
  (`SourceStartFlow`), and `.filesImportPicker(isPresented:onPick:)` (`.fileImporter`, one file, `UTType.item`) hands the
  picked URL unchanged to the host for `DataLocal`. The licences page reads an iOS `THIRD_PARTY_NOTICES.md` (resource
  of `FeatureSettings`, the Kotlin's format): Manrope (OFL from `docs/design/system/project/fonts/OFL.txt`), Material
  Symbols Rounded, and the nine linked packages GRDB, Readium (with its two bundled font licences), ZIPFoundation,
  Unrar.swift (with UnRAR's licence), CryptoSwift, DifferenceKit, Fuzi, SwiftSoup and Zip (with MiniZip's zlib terms),
  each verbatim from its checkout; GCDWebServer and SQLite.swift are left out (only Readium's unlinked adapters use
  them). The review diffed all 13 texts byte for byte.
- Tests: the module's 55 Kotlin tests stay ported (52 run, 3 disabled by decision); none exist for the composables. 26
  added (15 by the coder, 11 by the fix round, one of them in `FeatureNavigationTests`), among them smoke renders at 393
  points (hub, server page, sign-in, first launch, theme, uploads), each looked at. Full `kit-test.sh` outside the
  sandbox: 2,886 tests in 25 targets, all pass (9 pinned known issues); after merging lane B's slice 34 (only this file conflicted): 2,937 tests in 25 targets, all pass. `FeatureSettings` and `FeatureNavigation` build for the iOS 26 simulator, no warnings of their own.
- Review (second Codex session): seven findings. Fixed in one round: the filter chips and the Source order group sent
  edits to a replaced host callback (Kotlin's `rememberUpdatedState`); the System tile previewed the forced content
  appearance (the root modifier now publishes the enclosing one as `systemAppearanceIsDark`); derived models were built
  in view bodies (now in the owners, keyed as the Kotlin's `remember`); Fast sync was gated on `.KAVITA` instead of
  the profile's `showsSettingsFastSyncAction`. Not fixed, by decision (Decisions): restoring first launch's pending
  sign-in and the pages' sub-state (filter tab, Edit open, password shown, failures expanded) after the process is
  killed. The coder's test count (52 Kotlin) was three short: 55.
- Seams for line 46: put `SettingsScreen(page:onPageChanged:themeMode:onThemeModeSelected:sources:sourceOrder:...)` in
  the Settings tab, keep `page?.key` for restoration, pass `tagsPage: SettingsTagsPage(summary:content:)` and
  `translationService`; build each `SourceSettingsEntry` with its `RemoteSourceSettingsActions`; present
  `SourceStartFlow(mode:servers:onImportFile:onServerConnected:onOpenLibrary:onClose:initialServer:)` outside the tab bar
  when `firstLaunchPending`; attach one `.filesImportPicker` on a persistent host for first launch and the Library's
  import button. Detail in `ios/reviews/settings-screens-swift.md`, "Line 46 integration".
- Nothing ran on the phone: back swipe and nested restoration, AutoFill suggestions, drag against scrolling, the Files
  provider and security-scoped import, live server actions, and whether the System tile sees the phone's appearance
  while a fixed theme forces the window's (Open questions).
- Stump: none added.
- Next in lane A: 40, 41 and 43 wait on lane B's 35; lane A has no eligible line.

**2026-12-12, slice 34 (lane B, branch `claude/awesome-mayer-5930f2`, Opus): `AppCore` pending progress and journal uploads, done**

- Scope: the seven files of survey §27 at their current state (`AppPendingProgressFlushCoordinator`,
  `AppPendingRemoteSync`, `AppPendingRemoteSyncKeys`, `AppProgressSyncNoticeController`,
  `AppProgressSyncStartupRetryCoordinator`, `AppRemoteArtifactAutoFlushPolicy`, `SourceProgressSyncFailureReporting`),
  about 1,000 Kotlin lines, less what lines 28, 29 and 30 had already taken.
- `AppCore` gained 8 Swift files; `AppPendingRemoteSync.swift` grew. The flush coordinator (281 Kotlin lines) is split:
  `PendingProgressObservation.swift` (the six-input observation, 1.5 s debounce, latest wins, one pending change while a
  push runs) and `AppPendingProgressFlushCoordinator.swift` (eligibility, explicit flush, recording). Time goes through
  `AppCore`'s injected `() -> Int64` clock and an injected millisecond sleeper (the `ReaderWorkCoordinator` pattern);
  logging through `OSLog.Logger` with the Kotlin tag as category. `DataRepository`: `SourceProgressSyncRegistry` and
  `FlushPendingRemoteArtifactsUseCase` now treat a cancelled request (thrown or returned in a failure list) as
  cancellation, by the 2026-12-12 row. `CoreModel`: `ModelFlow` gained a `package` current-value accessor, set by
  `CurrentValueFlow.flow`, so a flush can read a journal value without suspending. No new edges. Reports:
  `ios/reviews/app-pending-sync-swift.md`, `app-pending-sync.md`, `app-pending-sync-round-1.md`.
- Tests: all 34 Kotlin tests ported (`AppPendingProgressFlushCoordinatorTest` 20, `AppPendingRemoteSyncTest` 4,
  `AppProgressSyncNoticeControllerTest` 4, `AppProgressSyncStartupRetryCoordinatorTest` 2,
  `AppRemoteArtifactAutoFlushPolicyTest` 4), none set aside for line 43; virtual time is the injected clock and sleeper
  at the Kotlin's instants; 17 added. `AppCoreTests` 353. Full `kit-test.sh` outside the sandbox: 2,906 tests in 25
  targets, all pass. `AppCore` builds for the iOS simulator with `xcodebuild`, no warnings. No Kotlin fixtures (Android
  modules). After merging the lane A token step (only this file conflicted): 2,911 tests in 25 targets, all pass.
- Flaky test fixed: slice 30's `RemoteItemScopeIdsTest.addedConcurrentReadersBuildEachLazySetOnce` failed in 2 of 6
  `AppCoreTests` runs, because other suites running in parallel replace the one process-wide `RemoteItemScopeIds`
  entry; it now reads the entry it holds (6 of 6 green after). Its sibling `addedEqualRebuildHitsAndPartialComputations
  LeaveTheCatalogCached` checks the shared entry's identity and can fail the same way (seen once); rerun it once before
  treating it as a failure (Open questions).
- Review (second Codex session): two P2, both fixed in one round. An explicit background flush could pick up a reader
  exit made in the same turn and push progress and journal twice (Swift read the journal in a new task; Kotlin's
  `first()` on a non-suspending flow runs the whole first pass before returning); nine "no push" test checkpoints could
  pass while a push was starting (the harness now waits for the observer's decision per generation; a negative control
  proves it catches a duplicate).
- Left for line 38: wiring the observer, the startup retry and the notice controller into the state owner; for line 43:
  the flush against Room-backed journal flows and live servers.
- Stump: none added.
- Next in lane B: 35 (needs 22, 23, 24, 27, 30, 31, 33, 34, 62: done).

**2026-12-12, lane A prep step (branch `claude/ios-slice-lane-a-60-4f8cad`, Opus): the design-system merge and the tokens, done**

- Merged design-system commit `23a41e99` into `ios-port` (the user's approval of 2026-12-12; the dispatcher's merge
  `85e3ff89`, docs only): all eleven themes, `secondary`/`on-secondary`, `on-tertiary`, `tertiary-container`,
  `on-tertiary-container`, `inverse-primary`, and Manrope's licence at `docs/design/system/project/fonts/OFL.txt`.
- `ios/scripts/gen-tokens.py` reads the two new ground patterns, `dots N, R radius` (Terminal 95) and
  `scanlines N, Wpx lines` (VHS Night), into `AppGroundPattern.dots(spacing:radius:color:)` and
  `.scanlines(spacing:lineWidth:color:)`, and rejects a dot wider than its spacing or a line as wide as its band;
  `test-gen-tokens.py` has 17 cases (3 new). `DesignTokens.swift` regenerated, `--check` passes. `AppGround` draws
  both as `AppGround.kt` does (a dot at each tile's centre; a line at the top of each band). Done without Codex (small).
- `AppColors` gained the six new roles; `ReaderPageColors.readerErrorTheme` and the cover-accent theme pass them
  through. Nothing uses them yet (Open questions: the snackbar action, the rating badge, the sync and source families).
- Slice 44's resolver needed no change: Terminal 95, Crimson Court and VHS Night now resolve to their own themes by id;
  the Graphite/Paper fallback stays for the Kotlin `else` branch and is unreachable. Its tests now expect the three
  themes, `ThemeCharacterTest` runs over all five character themes with no filter, and a test checks that every mode
  has a palette. Terminal 95's and Crimson Court's `surface-card` are one step from Kotlin's `cardStepColor`, pinned
  like the four before (Open questions). Added: the three late characters against `UnifiedReaderTheme.kt` (alphas
  round to Kotlin's bytes) and a pixel test of the dots, the scanlines and Crimson Court's empty ground.
- Full `kit-test.sh` outside the sandbox: 2,860 tests in 25 targets, all pass (9 pinned known issues).
- Line 60 is unblocked.


**2026-12-12, slice 33 (lane B, branch `claude/goofy-pascal-0bb20d`, Opus): `AppCore` library state and paging, done**

- Scope: the 23 files of survey §24 at their current state (after R and the Stump removal) and `LibraryItemActions.kt`
  (the import, imported-item delete and remote-file delete use cases); about 2,700 Kotlin lines.
- `AppCore` gained 28 Swift files. The two coordinators over 250 lines are split (recompute scheduling, presentation
  commit; catalog observation and merge), each file under 250 lines, the Kotlin's order of effects kept. Kotlin's list
  identity (`===` on the catalog lists, used by the recompute and retention signatures) is two internal identity
  tokens on `AppUiState` that do not take part in `==` or `hash` (Decisions). The catalog snapshot use case combines its
  six streams in one actor. `LibraryGridPagingCache` keeps one `LibraryGridPagingWindow` per key with its
  invalidation tracking alive while cached. User-choice writes go through `SerialWriter` (line 32). `CoreCommon` gained
  a `package` `TaskScope.isCancelled`; `associateNotNull` now rethrows. No new edges. Reports:
  `ios/reviews/app-library-state-swift.md`, `app-library-state.md`, `app-library-state-round-1.md`.
- Tests: all 58 Kotlin tests ported (`AppLibraryStateRecomputeCoordinatorTest` 19, `AppCatalogStateCoordinatorTest` 12
  over cover doubles in place of the Kavita and Grimmory cover classes, `ObserveAppCatalogSnapshotsUseCaseTest` 5,
  `AppLibraryAutoRefreshCoordinatorTest` 6 and seven smaller files), none set aside for line 43; one weaker (an eager
  publication the Kotlin asserts under an unconfined test dispatcher; checked after a drain); 24 added. `AppCoreTests`
  302. Full `kit-test.sh` outside the sandbox: 2,811 tests in 25 targets, all pass; after merging slices 44 and 57
  (only this file conflicted): 2,855 tests in 25 targets, all pass. `AppCore` builds for the iOS 26 simulator. No Kotlin fixtures (Android modules).
- Review (second Codex session): P1 a cached grid could keep showing a deleted book after a catalog write made while
  the reader was open; P2 `AppUiState` hashed the identity tokens its `==` ignores (equal states, different hashes);
  P3 cold-start restore published into an already cancelled scope; and a progress-only test that could not catch an
  extra snapshot. All fixed in one round. Open question recorded (Open questions): at startup the saved series can be
  dropped when readiness arrives before the composite repository's items.
- Left for line 38: the state updater must handle `LibraryProgressError.invalidPercentage` (Kotlin's rounding throws
  on NaN). For lines 35 and 38: the startup integration over the composite catalog repository.
- Stump: none added.
- Next in lane B: 34 (needs 20, 22, 23, 24, 29, 30, 33: done).

**2026-12-12, slice 57 (lane C, branch `claude/ios-slice-lane-c-57-e408e5`, Opus): Downloads sheet and translation UI, done**

- Scope: `feature:downloads` `DownloadsSheet.kt`; `feature:translation` `ReaderTranslationOverlay.kt`,
  `TranslationPanelContent.kt`, `TranslationLanguageMenu.kt`, `DeepLKeyDialog.kt`, `TranslationSettingsContent.kt`
  (about 1,340 Kotlin lines). Views and `@MainActor @Observable` owners added to `FeatureDownloads` (1 file) and
  `FeatureTranslation` (7 files, among them `SwiftUITranslationModelPreparer` and its `.translationModelPreparer(_:)`
  modifier, the SwiftUI side of Apple's download prompt). New edges: `FeatureDownloads` → `YabaiUI`,
  `FeatureTranslation` → `YabaiUI` (as on Android). No `YabaiUI` change; its theme files untouched (line 44 runs there).
  Reports: `ios/reviews/translation-downloads-screens-swift.md`, `translation-downloads-screens.md`,
  `translation-downloads-screens-round-1-swift.md`.
- On the iPhone (Decisions): Downloads in the kit's half-to-full sheet, a row opening the book page over it; the card
  is `AppAnchoredCard` at the selection, the sheet `AppFloatingPanel`; Copy to the pasteboard, Open in… the system share
  sheet with the translation; the DeepL key dialog the kit's card; Settings › Translation content without Remove buttons
  and with the caption "To remove a language, open the Settings app › Apps › Translate."; phone wording ("tablet" →
  "iPhone", no "about 30 MB").
- Tests: no Kotlin tests for these files (no instrumentation tests on Android); 20 added by the coder and 8 regressions
  by the fix round. Targeted filters 831 tests. Full `kit-test.sh` outside the sandbox: 2,725 tests in 25 targets, all pass; after merging slices 44 and 32 (only this file conflicted): 2,773 tests in 25 targets, all pass. `FeatureTranslation`
  and `FeatureDownloads` build for the iOS 26 simulator, no warnings of their own.
- Review (second Codex session): one P1, five P2, two P3, all fixed in one round: a cancelled prompt task left the
  language in Downloading for good (now `TranslationPreparationError.promptEnded`, so the card offers Try again); a
  replaced preparer stayed attached; detach turned a caller's cancellation into `noHost`; the Downloads rows kept stale
  books when the library changed (the host now passes `itemsRevision`); a failed Keychain write said DeepL refused the
  key (new copy "Couldn't keep the key on this iPhone. Try again."); a language removed in the iPhone's Settings stayed
  listed (new `TranslationService.refreshInstalledLanguages()`, called when the settings content or the reader's overlay
  appears, and on return to the app); replacing the service in place kept the old owners; "The book's language" cleared the From
  search.
- Seams: line 45 builds one `SwiftUITranslationModelPreparer`, passes it to `AppleTranslationEngine(preparer:)`, attaches
  `.translationModelPreparer(_:)` once high in the view tree, and passes `ReaderTranslationOverlay(session:service:)` as
  the EPUB factory's `translationOverlay`; line 60 pushes `TranslationSettingsContent(service:)` and uses
  `translationHubSummary`; the app line that draws the Library top bar draws the Downloads button with its ring from
  `snapshot.buttonState` and applies the `DownloadsSheet` modifier with `itemsRevision`.
- Nothing ran on the phone: Apple's download prompt, the card at real selection geometry, keyboard, share sheet.
- Stump: none added.
**2026-12-12, slice 44 (lane A, branch `claude/ios-slice-lane-a-44-c87e04`, Opus): the app theme, done**

- Ported `app`'s `ui/theme/UnifiedReaderTheme.kt` and `UnifiedReaderDesignTokens.kt` (804 lines) onto the kit; the
  generated tokens are the authority and no Kotlin colour scheme is transcribed. `FeatureSettings` gained
  `UnifiedReaderTheme.swift`: `ThemeMode.appTheme(systemIsDark:)` (each mode resolves through its design-system id to
  a generated `AppTheme`; a missing id takes the Kotlin `else` branch, dark → Graphite, light → Paper),
  `resolvedIsDark`, and the root modifier `.unifiedReaderTheme(mode)` (reads the phone's appearance outside the
  override, applies `.appTheme`, draws the theme's ground behind the safe areas, `preferredColorScheme` nil for System
  and fixed otherwise). `YabaiUI` gained `UnifiedReaderSemanticColors` (`AppTheme.semanticColors`: the seven surface
  aliases from the tokens and the eight reader roles by `toSemanticColors`) and `AppMaterialTypography` /
  `AppMaterialShapes` (the Material 3 scale and shapes, for lines 57 and 60's screens). The resolver lives in
  `FeatureSettings` because `YabaiUI` cannot import `ThemeMode` (cycle). No `Package.swift` change. Reports:
  `ios/reviews/app-theme-swift.md`, `app-theme.md`.
- Not ported: dynamic colour, `AndroidThemeMode.kt` and `AppLaunchSplashTheme.kt` (§37). Left out on purpose: the sync
  and source semantic families (the tokens lack five of their roles; Open questions).
- Terminal 95, Crimson Court and VHS Night resolve to Graphite today; once `tokens.json` gains them (design-system
  branch `claude/musing-cartwright-8d5408`, ids `terminal-95`, `crimson-court`, `vhs-night`) and `gen-tokens.py` is
  rerun, they resolve to their own themes with no code change, and the character tests include them by themselves.
- Tests: `ThemeCharacterTest` (5) ported, adapted only by a filter that leaves out modes the tokens lack; 11 added
  (resolver for all 14 modes and both appearances, `resolvedIsDark`, semantic colours by hand for Paper and Graphite,
  aliases and characters against the Kotlin derivation, type scale, shapes, preferred scheme, a render probe of the
  root). Seven token-versus-Kotlin differences are pinned with `withKnownIssue` (Open questions). Full `kit-test.sh`
  outside the sandbox: 2,713 tests in 25 targets, all pass (the seven pinned known issues recorded); after merging lane B's slice 32: 2,745 tests in 25 targets, all pass. `YabaiUI` and `FeatureSettings` build for the iOS 26 simulator. No Kotlin fixtures
  (`app` is an Android module).
- Review (second Codex session): no production finding; all 200 base colours, all 14 modes in both appearances, the
  eight reader roles, the 15 type styles and 5 radii checked against the Kotlin. Two test findings, fixed by Claude
  directly (cheaper than a round): the quiet/character membership test now compares the whole character (label and
  bar edge too), and the contrast checks use a test-local Kotlin-style calculation instead of the kit's helper.
- Open for line 46: apply `.unifiedReaderTheme(mode)` at the app root and check the appearance switch, status bar and
  safe areas on the phone.
- Stump: none in these files; none added.
- Next in lane A: 60 (57 moved on to lane C the same day), which waits on the user: Manrope's licence text and the
  theme picker's three missing themes.

**2026-12-12, slice 32 (lane B, branch `claude/goofy-pascal-0bb20d`, Opus): `AppCore` navigation, preferences and tag sorting, done**

- Scope after R and the Stump removal: `AppActiveRouteStore.kt` and `AppActiveRouteStateBridge.kt` (keyed series
  selections), `AppComicReaderModeController.kt`, `AppComicReadingDirectionController.kt`, `AppNavigationController.kt`,
  `AppNavigationStateBridge.kt` (with `serverSessions` and `navigationConnectedServers`), `AppSettingsController.kt`,
  `AppSettingsStateBridge.kt`, and the non-Compose part of `AppLibraryTags.kt` (the tags owner, the sorting context, the
  Settings › Tags summary). The Hilt module and the `SettingsTagsPage` view assembly are left for lines 45, 46 and 60.
- `AppCore` gained 10 Swift files. Two iOS choices (Decisions): the series selections are stored one key per source
  (`selected_series_key_<SourceType>`), and the removals of keys only old Android versions wrote are left out. Writes
  that persist a user's choice go through a per-owner `SerialWriter` (new, `package`, in `CoreCommon`), so they reach
  the store in call order. Other changes: `StartupPreferences.apply` (an edit without the flush, as
  `SharedPreferences.apply`), `LibraryTagSortingContext.onSort` is `@MainActor`. New edges: `AppCore` →
  `FeatureNavigation`, `FeatureReaderPreferences`. Reports: `ios/reviews/app-navigation-swift.md`, `app-navigation.md`,
  `app-navigation-round-1.md`.
- Tests: all 6 Kotlin tests ported (`AppActiveRouteStoreTest` 3 with the iOS key, `AppComicReaderModeControllerTest` 1,
  `AppComicReadingDirectionControllerTest` 2), plus the `serverSessions` and `navigationConnectedServers` assertions of
  `AppConnectionStateTest` that line 30 left; 26 added (22 `AppCoreTests`, 4 `CoreCommonTests`). `AppCoreTests` 220.
  Full `kit-test.sh` outside the sandbox: 2,729 tests in 25 targets, all pass. `AppCore` builds for the iOS 26 simulator.
  No Kotlin fixtures (Android modules).
- Review (second Codex session): P1 consecutive selections could persist the earlier one (each write was its own
  unordered task; up to 74 of 100 pairs stale for series mode); P2 a cancelled comic-preference observation could still
  change app state; P3 the hidden-item direction test could pass without the empty-catalog reconciliation; and five
  conversion helpers needlessly `public`. All fixed in one round.
- Left for line 37: the `smartListSources` and `connectedListServers` assertions of `AppConnectionStateTest` 4 and 5 and
  all of test 6.
- Stump: the Kotlin's removal of `selected_stump_series_key` is the legacy cleanup left out above; no Stump Swift added.
- Next in lane B: 33 (its needs 23, 24, 27, 29, 30, 31, 32, 62 are done).

**2026-12-12, slice 31 (lane B, branch `claude/goofy-pascal-0bb20d`, Opus): `AppCore` covers, done**

- Scope after R: `source:core`'s `RemoteCoverDataSource.kt`, `RemoteCoverVariants.kt`, `SourceCoverAccess.kt` (new in
  step 4c: the per-server cover information is the keyed `SourceCoverAccess` map, so the contract-owner row's
  "protocol beside the backfill" is that) and `SourceCoverRepository.kt`; `app`'s
  `DownloadedRemoteCoverCacheBackfillSideEffect.kt`, `RemoteCoverController.kt`, `RemoteCoverPreloader.kt` and
  `AppCoverPreloadController.kt` (with the state aliases of `AppViewModelSupport.kt:3-4`). About 1,400 Kotlin lines.
- `AppCore` gained 9 Swift files (about 1,140 lines). `SourceCoverRepository` is a final generic class over a
  `SourceCoverDriver` (as line 26's page source); the two controllers are `@MainActor` with
  `VisibleLibraryCoverRegistry`; the PDF cover is PDFKit plus CoreGraphics (crop ∩ media, rotation, 1200 px long edge,
  white, PNG). New edges: `AppCore` → `FeatureLibraryCovers`, `DataLocal`; `AppCoreTests` → `ReadiumZIPFoundation`.
  Made `public`: `DataLocal`'s `extractEpubMetadata`, `readZipEntryBytes`, `ImportedEpubMetadata.coverEntryName`;
  `DataRepository`'s `RemoteURI` (init, scheme, fragment, `rendered`) for the cover URL versioning; a `package` batch
  removal on `VisibleLibraryCoverRegistry`. Reports: `ios/reviews/app-covers-swift.md`, `app-covers.md`,
  `app-covers-round-1.md`.
- Tests: all 28 Kotlin tests ported (`RemoteCoverControllerTest` 15, `RemoteCoverPreloaderTest` 4,
  `AppCoverPreloadControllerTest` 2, `DownloadedRemoteCoverCacheBackfillSideEffectTest` 3, `RemoteCoverCacheFileNameTest`
  4), 30 added. `AppCoreTests` 192. Full `kit-test.sh` outside the sandbox: 2,612 tests in 24 targets, all pass;
  after merging lane A's slice 39 (only `Package.swift` and this file conflicted): 2,697 tests in 25 targets, all pass.
  `AppCore` builds for the iOS 26 simulator. No Kotlin fixtures (Android modules).
- Review (second Codex session): seven findings; one fix round fixed five (P1 the PDF cover drawn unscaled in a larger
  bitmap; P2 the crop box ignored, a quadratic per-item removal on refresh (1.3 s for 1,000 items on the main actor),
  preload/clear not doing their synchronous part before returning; P3 PDF open errors swallowed) and a test gap. Not
  fixed, by Claude's call: the cached-cover lookup stats files on the main actor (Android does the same on its main
  thread; parity, no measured cost) and fallback URL versioning gives up on bracketed query parameters (the strict
  `RemoteURI` parser; both servers turn the display fallback off).
- Open for screen wiring (line 33 or 46): after a bulk preload an observer of an empty grid lookup sees no change until
  it asks again (same in Kotlin: no generation tick); check that the grid re-reads covers.
- Stump: none in these files; none added.
- Next in lane B: 32.

**2026-12-12, slice 39 (lane A, branch `claude/amazing-wiles-11650f`, Opus): `AppKavita` part 1, done**

- New target `AppKavita` (10 Swift files, about 1,150 lines) over `AppCore`, from `source/kavita/` (the Kotlin moved
  there from `app` in R step 3, byte for byte): `KavitaSessionContracts`, the credential store (Keychain, as
  `KeychainKavitaCredentialStore` over `DataRepository`'s `KeychainCredentialStore`, account
  `unified_reader_kavita_credentials`, extra field `api_key`), `KavitaSessionConversions`, `KavitaSessionSaving` (with
  the `KavitaSyncReady` typealias), `KavitaAuthHelpers`, `KavitaCatalogFetch`, `KavitaCatalogSyncService`,
  `KavitaSeriesMetadataFetch`, `KavitaSyncSteps`, `KavitaProgressSyncSupport`. Scope after R: two files moved in from
  line 40, `KavitaSessionConversions` (`KavitaSessionSaving` calls it) and `KavitaProgressSyncSupport` (the sync
  service calls `pushDirtyKavitaProgress` and `kavitaLocalRefinesRemote`). Edges: `AppKavita` → `CoreModel`,
  `CoreDatabase`, `DataKavita`, `DataRepository`, `FeatureReaderCore`, `FeatureReaderEPUB` (`epubReadingOrderIndexOf`,
  already there from line 52), `AppCore`, `YabaiUI` (`appCount`, already there from line 47); all are edges of Android's
  `source:kavita`. Reports: `ios/reviews/app-kavita-1-swift.md`, `app-kavita-1.md`.
- Tests: 62 Kotlin tests ported (`KavitaCatalogSyncServiceTest` 32, `KavitaProgressSyncSupportTest` 13,
  `KavitaEpubProgressTest` 8, `KavitaAuthHelpersTest` 4, `KavitaSyncStepsTest` 3, `KavitaCredentialStoreTest` 2), 5 of
  them adapted (the two credential tests over a fake secure storage, the caller-thread test on the main actor, a
  failover error, a cancelled upload); 19 added in `AppKavitaTests` (81 in all), 4 in `CoreModelTests` and
  `DataRepositoryTests`. `KavitaTestSupport.kt` and the other 38 tests of the module wait for line 40. No Kotlin
  fixtures (Android module). Full `kit-test.sh` outside the sandbox: 2,639 tests in 25 targets, all pass.
- Review (second Codex session, scratch tests against the real `KtorKavitaApi` over a `URLProtocol`): one cause, three
  findings. A cancelled `URLSession` request throws `URLError(.cancelled)`, which the Swift catches took as an ordinary
  failure where Kotlin rethrows Ktor's `CancellationException`: a cancelled metadata or early-renewal request let the
  sync go on and write the catalog, a cancelled progress upload was marked FAILED instead of staying DIRTY, a cancelled
  journal pull reported success, and a cancelled marker request asked for a full resync. Fixed in one round:
  `CoreModel` gained `isCancellation` and `runSuspendCatching` rethrows `URLError.cancelled` (Decisions), the shared
  access-token runner in `DataRepository` and the `AppKavita` catches use it; 10 regression tests.
- Stump: none in these files; none added.
- Next in lane A: 40, which needs lane B's 31 and 35 (open). 41 needs 31 and 35 too; 43 needs 38, 40, 41.

**2026-12-12, slice 30 (lane B, branch `claude/ios-slice-30-astra63`, Opus): `AppCore` app state, done (model comparison)**

- Run as a comparison of `gpt-6-astra` and `gpt-6.3-astra` (the user's request; "Model comparison (2026-12-12)").
  The `gpt-6.3-astra` result is the one kept; the `gpt-6-astra` result stays unmerged on
  `claude/ios-slice-30-compare-a2493a`.
- Scope after R: `AppUiState.kt`, `AppConnectionState.kt` (new in R step 2: `connection`, `withConnection`,
  `orderedRemoteConnections`) and `AppToasts.kt` in full, the `AppProgressSyncNotice` type and the value types of
  `AppPendingRemoteSync.kt` (lines 16 to 92). The notice controller, `buildPendingRemoteSyncSummary`,
  `withAttempts`, `isPendingRemoteSync` and `toPendingRemoteSyncItemState` stay with line 34. The kit's toast value
  types were already in `YabaiUI` (`AppToast.swift`).
- `AppCore` gained 10 Swift files (711 lines): `AppUiState` (all 51 Kotlin fields, in order, with Kotlin's
  defaults), its selection getters, `AppCatalogSnapshot` (public, for line 38), the reader completion and list
  context, the two remote-item local-state updates, `RemoteItemScopeIds`, the connection helpers, `AppToasts`,
  `AppProgressSyncNotice` and the pending-sync value types. New edges: `AppCore` → `FeatureLibrary`,
  `FeatureLibraryShelves`, `FeatureDownloads`, `YabaiUI`. Reports: `ios/reviews/app-state-swift.md`, `app-state.md`.
- Tests: the three Kotlin files hold 12 tests; 11 ported (`RemoteItemScopeIdsTest` 2, `AppToastsTest` 4,
  `AppConnectionStateTest` tests 1 to 3 and the `orderedRemoteConnections` parts of 4 and 5), 20 added. Left for
  later lines: the `serverSessions`, `navigationConnectedServers`, `smartListSources` and `connectedListServers`
  assertions of tests 4 and 5, and all of test 6 (`newListServers`). Full `kit-test.sh` outside the sandbox:
  2,554 tests in 24 targets, all pass. No Kotlin fixtures (an Android module).
- Review (second Codex session, `gpt-6-astra`, three scratch tests incl. a 24-case refresh truth table): no
  findings. No fix round.
- Stump: none in these files; none added.
- Next in lane B: 31.

**2026-12-12, slice 29 (lane B, branch `claude/funny-borg-59143d`, Opus): reader persistence and progress push, done**

- `AppCore` gained the reader persistence, progress-push planning and the journal reader hooks (10 Swift files, from
  `app` §13 and §30 at their places after the server refactor: `PendingProgressPush`, `ProgressPushPlan`,
  `ReaderSessionProgressStoreAdapter` and `ReaderProgressEntityCodec` from `source:core`; `ReaderBookEndHold`,
  `ReaderSessionEntityCodec`, `ReaderSessionHydrator`, `RoomReaderSessionStore`, `JournalRecordingAdapters` and
  `RemoteAwareJournalReadingSessionRecorder` from `app`, the last without its two unused parameters).
  `RoomReaderSessionStore` keeps Kotlin's store-wide write locks as `AsyncMutex`es, launches its queued writes on the
  caller's `TaskScope` and tracks them for flushing; hydration and seeding run in the caller's task. `pushDirtyProgress`,
  the plans, `newerServerCopy` and the book-end hold are public for the server targets (lines 40 and 41). New edges:
  `AppCore` → `CoreCommon`, `CoreDatabase`, `FeatureReaderCore`, `FeatureReaderComics` (not `FeatureJournal`: the journal
  protocols are in `CoreModel`); `AppCoreTests` → `CoreDatabase`, GRDB. Reports:
  `ios/reviews/app-reader-persistence-swift.md`, `app-reader-persistence.md`.
- Tests: 26 Kotlin tests ported (`RoomReaderSessionStoreTest` 14, `JournalRecordingAdaptersTest` 6,
  `ReaderSessionEntityCodecTest` 3, `RemoteAwareJournalReadingSessionRecorderTest` 3), one weakened (below); 28 added.
  `AppCoreTests` 102. Full `kit-test.sh` outside the sandbox: 2,563 tests in 25 targets, all pass; after merging lane
  A's slice 63 (Stump removal): 2,523 tests in 24 targets, all pass. `AppCore` builds for
  the iOS simulator. No Kotlin fixtures: these are Android modules.
- Review (second Codex session, 8 scratch interleavings: save during a push, a held DAO write with flush, stale
  hydration reads, cancelled scope): no production finding. One P3: the ported "clear during a session merge" test
  cannot force Kotlin's mid-merge interleaving (Kotlin blocks inside a preference map's getter; the Swift merge is a
  value under a synchronous lock, so there is no hook without a production seam). Accepted as a weakened test; no fix
  round.
- Stump: no Stump branch in these files; none added.
- Next in lane B: 30 (`AppCore` app state), whose needs are done; its scope was written before R and the Stump removal.

**2026-12-11, slice 63 (lane A, branch `claude/ios-slice-lane-a-63-cc5b10`, Opus): Stump removal, done**

- The Swift follows the Android removal `ac9a06d1`: the `DataStump` target, `DataStumpTests` (with its fixtures) and
  `DataRepository`'s `StumpPartialCatalogFetchSupport` (with its test and the Swift-only partial-fetch, cancellation
  and concurrency tests) are deleted; `SourceType.STUMP`, the Stump profile and default addresses, the Stump series
  grouping, the two Stump cover directory names and the navigation icon branch are gone; the list-rule hint is
  "Kavita, Grimmory, Local" and the empty state says "connect a Kavita or Grimmory server."; `CatalogSourceTypes` is
  `('KAVITA', 'GRIMMORY', 'LOCAL')`. `ios/AGENTS.md` names two servers. `grep -i stump` finds nothing in
  `YabaiKit/Sources`, `Package.swift` or `AGENTS.md`. Reports: `ios/reviews/stump-removal-swift.md`,
  `stump-removal.md`.
- Kotlin side (the one file the plan allows): `core/model/.../IosFixtureWriterTest.kt` uses Grimmory as the second
  server without series grouping (the Stump container cases are dropped; the cross-server download cases keep a Kavita
  container over Kavita and Grimmory issues); "STUMP" and "stump:item:1:2" stay as unknown stored values. The
  `CoreModelTests` fixtures are regenerated, byte-identical across two runs. `data/stump/.../IosFixtureWriterTest.kt`
  is deleted. `./gradlew :core:model:test` passes again (122 tests).
- Stored "STUMP": every Swift store that decodes a source name has a test that an old value is hidden and kept on disk
  (catalog rows and paging, journal mappers and repository, download batches, server shelves, user lists and list
  preferences, saved source order, library browse keys, tag choices, sync times, settings page key, item-id prefixes).
  `RemoteCatalogSourceGuardTest`'s new Kotlin case is ported. Reader mode and direction keys stay opaque, as in Kotlin.
- Tests that used Stump as the second server use Grimmory, as the Kotlin tests now do; tests of Stump-only behaviour
  are removed (50 Swift declarations, 33 of them `DataStumpTests`). 10 added, 9 existing unknown-source tests now run
  for "STUMP" and "BOOKORBIT".
- Review (second Codex session): no production mismatch; two Swift-only regression tests lost their point once both
  inputs became Grimmory (a running-only server in the waiting-sources check; startup skipping a disconnected first
  server) and the prefetch test helper used Grimmory where the Kotlin uses Kavita. Claude fixed all three directly.
- Full `kit-test.sh` outside the sandbox after the fix: 2,439 tests in 24 targets, all pass (one target fewer); after merging lane B's slice 59: 2,469 tests in 24 targets, all pass.
  Parity files carry a note that Stump lines are void.
- Not ported because there is no Swift counterpart yet: `AppActiveRouteStore` (the Stump selected-series key cleanup;
  for lines 32/33) and the Kavita progress-sync test change (line 40).
- Lane A has no eligible line now: 39 and 41 need 29 (lane B), 40 needs 39, 43 needs 38, 40 and 41.

**2026-12-11, slice 59 (lane B, branch `claude/funny-borg-59143d`, Opus): lists screens, done**

- The lists screens on the iPhone, in `FeatureLists` (16 new Swift files over slice 21's logic): the Lists tab
  (`ListsScreenState` and `ListsScreen`: the reading order under way, the place chips, the kinds and Sort on one row,
  the cells with tiles in the library grid's three Small columns, letter group labels and the letter strip past 20, the
  folds, the hidden line), the search results for the tab bar's search, a list's page pushed in the tab
  (`UserListPageState`, `UserListPage`: 72 cover, caption, name, pills, buttons, the chips, the books in three columns
  with number pills, the finished check and fade, missing covers, "Next ·", the empty states, a Kavita collection's
  series rows), the list and smart list editors as the page in edit mode (drag through `AppReorder` plus the row
  menu), the rule picker (half to full) and value sheets (content height), Add to list (content height), the New list
  / Save as list dialog (the kit's card), and What Lists shows (half to full). Long press on a list gives the Kotlin's
  list menu (Edit greyed with its reason) as a native context menu; on a book, the library's item menu. Selection
  actions, the toolbar groups (New and •••, the page's •••) and the editors' bars are views and callbacks for the host
  (lines 37 and 46), listed in `ios/reviews/lists-screens-swift.md`, "Host seams". `FeatureLists` now depends on
  `YabaiUI`. `YabaiUI` gained `AppListNumberBadge` and small options: supporting text on `AppContextAction` and
  `AppNativeMenu` (with an icon choice), the list-cover title and reading-order card type in `AppListCover`, a detent
  reset in `AppSheet` when its height changes, and `AppTextField` clearing focus on a false request. Reports:
  `ios/reviews/lists-screens-swift.md`, `lists-screens.md`, `lists-screens-round-2-swift.md`.
- No Kotlin instrumentation tests exist for these files. 23 tests added by the coder (3 renders, each looked at), 5 by
  the fix round; `FeatureListsTests` 100, `YabaiUITests` 129. Full `kit-test.sh` outside the sandbox after the fix:
  2,509 tests in 25 targets; one unrelated failure, see the RAR fixture open question (its target passes in full after
  the fixture is copied again). `FeatureLists` builds for the iOS simulator before and after the fix, no warnings in our
  targets.
- Review (second Codex session): four P2 (Pin and Hide dropped selected lists from another place; a collection's
  ordinary book captioned as a series; an empty smart list saved from Filters lost its Filters chip; tile, row and
  search captions recomputed while drawing). Claude found a fifth: the coder forced the row view on place pages, where
  the `ListsScreen` guideline says every place shows covers. All five fixed in one round, each regression seen failing.
- Stump: the lists UI Kotlin has no Stump branch, so nothing was left out; no Stump-specific Swift was added (the
  user's removal of Stump, 2026-12-11).
- Nothing on a device: the glass toolbar groups, context-menu subtitles, sheet detents, native drag reorder, the
  keyboard and focus, scroll restoration and the letter strip's gestures are for the phone.
- Next in lane B: 29 (`AppCore` reader persistence), whose needs 4, 7, 14, 20 and 22 are done.

**2026-12-11, slice 58 (lane B, branch `claude/ios-slice-lane-b-55-2d9091`, Opus): journal screens, done**

- The Journal tab, the day sheet, the rating editor and the Finished screen on the iPhone, in `FeatureJournal` (16 new
  Swift files over slice 20's logic): `JournalScreen`, the stats content, dashboard, sections and calendars, What you
  read (the longest six, then Show all; the short-visits panel), the Finished shelves and lists, the day sheet and the
  journal item page as a page stack inside the kit's half-to-full sheet, the rating editor (half stars, tap to clear,
  drag preview and release, named accessibility actions, the staggered entrance on an injectable clock), the review
  state, and the phone form of the Finished screen (a bottom sheet in the cover's tint, the note saved on every way of
  closing through an explicit close seam for the host). No top buttons and no title on the Journal tab. Tablet branches
  (Medium and Expanded layouts, the 640 and 440 Finished cards) are not drawn; their pure rules stay. `FeatureJournal`
  now depends on `FeatureLibrary` and `YabaiUI`, as Android's module does. `YabaiUI` gained `AppJournalBarChart`,
  `AppJournalCalendarCell`, `AppJournalMetrics` (the journal's type, figures, split bar, finished badge, short-visit
  row, skeleton) and `AppSheetNavigation` (a native page stack inside a kit sheet), and options on `AppPanelHeader`,
  `AppSheet` (cover tint), `AppTextField` (focus request, colours), `AppProgress` and a public
  `appButtonFullWidth`. Reports: `ios/reviews/journal-screens-swift.md`, `journal-screens.md`,
  `journal-screens-round-2-swift.md`.
- The coder ran as two sessions: the first stopped after 16 minutes at a checkpoint with ten gaps listed; a
  continuation finished them and the declaration audit. What you read shows six rows on the iPhone (Kotlin eight), as
  the design system decided.
- Tests: `JournalRatingEditorComposeTest`'s 5 cases ported over the owners and the ported gesture functions, none
  disabled; 22 added by the coders (10 renders, each looked at), 3 by the fix round. `FeatureJournalTests` 137,
  `YabaiUITests` 127. Full `kit-test.sh` outside the sandbox after the fix: 2,479 tests in 25 targets, all pass.
  `FeatureJournal` builds for the iOS simulator before and after the fix.
- Review (second Codex session): two P2 (the period overview was a computed property, rebuilt for every calendar cell:
  3.15 s against 0.014 s for a year in the debug build; a retained clock owner kept the old day on re-entry after
  midnight) and one P3 (What you read's expansion outlived its panel across a Month → Year → Month round trip in
  January). All fixed in one round, each regression seen failing first.
- Inside the sandbox the full suite stalls in `DataLocal` and Codex cannot stop it, which then locks the build; the
  first coder session ended on that. Briefs now tell Codex not to run the full suite; Claude runs it outside.
- Nothing on a device: the sheet detents and page stack, the tint over the reader, half-star hits and haptics,
  VoiceOver, Dynamic Type and the keyboard are for the phone.
- Next in lane B: 59 (lists screens), whose needs 21 and 48 are done.

**2026-12-11, slice 56 (lane B, branch `claude/ios-slice-lane-b-55-2d9091`, Opus): library screens part 3, done**

- The book page, the series page and See all on the iPhone: `FeatureLibrary` gained `LibraryBookPage` (+Views),
  `LibraryBookPageAbout+Views`, `LibraryBookPageLists`, `LibraryBookDescription+Views`, `LibraryExpandableText` and
  `LibrarySeriesPage`; `FeatureLibraryShelves` gained `LibraryShelfItemsBrowserState`, `LibraryShelfItemsSheet+Views`,
  `LibraryShelfBrowserOptions+Views`, `LibraryShelfBrowserTopBar`, `LibraryShelfBrowserCoverPrefetcher+Views` and
  `LibraryShelvesCards+Views` (`ShelfListRow`). The book page is the kit's full-height sheet with its own back stack of
  related books (Back, the edge swipe; Close or a swipe down closes all) and the primary button pinned to its bottom;
  `LibraryBookPageState.openingContext` wires slice 54's `onOpenItemPage`. The series page wraps slice 54's
  `LibraryScreen` in its series context (no sort modes, the name into the bar once the title scrolls away, the series
  search context for slice 55's panel, the up-next card with a time-left seam). See all is a pushed page: the system
  bar with Back, the shelf's name and •••, the shelf tabs, grid or `ShelfListRow` list, no embedded field (the tab
  bar's search writes its query; Back clears a query first). `YabaiUI` gained `AppInternalBackAction` (a left-edge
  back gesture for a sheet's own stack), `AppNativeMenu` (a choice-only system menu) and an optional header view on
  `AppSheet`/`AppSideSheet`. Slice 54's `LibraryHeader+Views`, `LibraryScreen` and `LibraryScreenState` gained the
  header title's visibility in the viewport report; slice 55's options menu an icon argument. Reports:
  `ios/reviews/library-screens-3-swift.md`, `library-screens-3.md`, `library-screens-3-round-2-swift.md`.
- See all on the iPhone was not in the design system; the brief applied the existing rules (an opened page has the
  system bar with Back and its name; search is the tab bar's button and searches what is open). Open questions.
- `ShelfListRow` follows the system (`AppBookRow`: 40 cover, `inset` 20 from the page edge), as slice 54 decided for the
  shelf placeholders; the shelf-row open question stays open only for Android.
- Tests: the 5 instrumentation cases this line owns ported over the owners (`LibraryBookPageTest` 2 and three
  `LibraryShelvesZoneActionsTest` cases; the ••• became the long-press menu), none disabled; 22 added by the coder, 7
  by the fix round. `FeatureLibraryTests` 367, `FeatureLibraryShelvesTests` 68, `YabaiUITests` 127. Full `kit-test.sh`
  outside the sandbox after the fix: 2,377 tests in 24 targets, all pass. `FeatureLibrary` and `FeatureLibraryShelves`
  build for the iOS simulator before and after the fix.
- Review (second Codex session): four P2 (re-picking the current shelf option scrolled to the top; a retained See all
  owner did not reopen its search, so a second close kept the query; the series page had no way to receive the
  reading-time estimate; a series search kept the large header the Kotlin hides) and one P3 (literal title and
  description font sizes in the feature). All fixed in one round, each behaviour regression seen failing first; the
  book title's 30/34 is now a named constant pending a design-system style.
- Nothing on a device: the sheet's stack and edge swipe against the system's dismissal, the bar title handover, the
  native menu, VoiceOver and Dynamic Type are for the phone.
- Merged `ios-port` at step 5 (lane A's slice 21, `FeatureLists`); only this file conflicted (two sessions' entries).
  After the merge the full `kit-test.sh` outside the sandbox: 2,449 tests in 25 targets, all pass.
- Next in lane B: 58 (journal screens), whose needs 20 and 48 are done.

**2026-12-11, slice 21 (lane A, branch `claude/ios-slice-lane-a-62-0cd5bb`, Opus): `FeatureLists` logic, done**

- New target `FeatureLists` (25 Swift files, about 3,400 lines) on `CoreModel`, `CoreDatabase`, `FeatureLibrary` and
  `DataRepository` (`AsyncMutex` for the server shelves' refresh lock): the 14 non-Compose Kotlin files whole
  (`CblImport`, `CollectionSeries`, `FinishedLists`, `HomeReadingOrder`, `ListDownloads`, `ListPreferences`,
  `ListsBrowse`, `ListsCells`, `ServerShelves`, `SmartLists`, `UserListBooks`, `UserListModels`, `UserListStore`,
  `WantToReadMirror`) and the non-view parts of the Compose files (`ListsRouteState` as an `@Observable` owner with
  a `Codable` snapshot, the smart-list draft and rule helpers, `ListRule.phrase`, `ruleValueCounts`, the list page's
  text helpers and `pills`, `ListsFold`, `namesLine`, `ListsScreenActions`). The stores (`RoomUserListStore`,
  `RoomListPreferencesStore`, `RoomServerShelfStore`) take their DAOs through protocols declared here; the GRDB DAOs
  conform in extensions. It follows the Kotlin after the server refactor (rail order, unknown sources left out of
  server shelves). `CoreModel`'s `formEncode`/`formDecode` became `public` (no behaviour change).
- The coder's report `ios/reviews/feature-lists-swift.md` maps every declaration and lists what lines 37 (the
  app-side lists integration) and 59 (screens) need, including the non-view leftovers of the Compose files.
- Tests: all 60 Kotlin tests ported (48 faithful, 12 coroutine tests adapted to async fakes), 12 added (real GRDB
  stores, the combine helper, the route snapshot, CBL with a BOM and an entity, the empty-volume regression).
  `FeatureListsTests` 72. Full `kit-test.sh` outside the sandbox after merging lane B's slice 55: 2,415 tests in 25
  targets, all pass (23 skips, all older). `FeatureLists` builds for the iOS simulator.
- Review `ios/reviews/feature-lists.md`: a CBL with an empty `Volume` picked a different issue than Kotlin (Swift's
  `range(of: "")` is nil where Kotlin's `contains("")` is true), six tests had dropped `single()`, and sixteen used
  shared helpers that changed the Kotlin fixture values. All three fixed in one Codex round
  (`ios/reviews/feature-lists-round-1.md`).
- Lane A has no eligible line now: 39 needs 29 (lane B), 40 needs 39, 41 and 42 need 29, 31 and 35, 43 needs 38 and
  40 to 42.

**2026-12-11, slice 62 (lane A, branch `claude/ios-slice-lane-a-62-0cd5bb`, Opus): R catch-up part 2, done**

- The ported targets follow the Kotlin at `09029a17` (Release 0.49.0): `FeatureLibrary` uses the keyed series path
  (`LibrarySourceIndex` keeps issue groups per source; `LibraryDerivedStateInput.selectedSeriesKeys` replaces the
  Kavita and Stump keys; browse keys, page counts, continuation, download tracking and window badges read the
  profile), `FeatureLibraryShelves` and `FeatureNavigation` read the profile, `FeatureDownloads` hides a whole batch
  when any of its rows names an unknown source (rows kept on disk) and picks the read cache by the item's source,
  `FeatureJournal` gains `JournalSourceOrder` (rail order in the period views) and the profile's local-write sync
  state, `FeatureSettings` orders entries by the rail (`orderedSourceSettingsEntries`) and takes defaults from the
  profiles (the six URL constants and `SettingsScreen.swift` are gone, as in the Kotlin), `FeatureReaderComics` gets
  `ReaderMemoryTrimRequest.swift` split out, `DataRepository` gets `RemoteCacheNames.swift` (renamed from
  `RemoteCacheNameHelpers.swift`, with Kotlin's receiver-dependent defaults), the failover's profile-based asset
  paths, and grid paging that throws on an unknown row as Kotlin's `checkNotNull` does. All 89 sites of slice 61's
  handoff now follow the Kotlin callers.
- `AppCore` follows `source:core`: files renamed to the Kotlin names (`RemoteSourceConnectionSupport`,
  `RemoteSourceErrorMessage`, `ProgressPushWarningMessage`, `AssociateNotNull`), and the server contract lines 39 to
  42 implement is ported: `RemoteSource` (protocol with extension defaults), `TypedRemoteSource`,
  `RemoteSourcePreparation`, `RemoteSourceHealthCheck`, `RemoteServerAddressPreference`, plus
  `RemoteSourceSessionFlow` (Decisions). Not ported here, left to the lines that port their `app` sections:
  `RemoteSourceKey` (Hilt), `SourceComicPages`, the cover contracts, `SourceDocumentReadCache`, `PendingProgressPush`,
  `ProgressPushPlan`, `ReaderProgressEntityCodec`, `ReaderSessionProgressStoreAdapter`.
- R did not touch `data:kavita`, `data:grimmory` or `data:stump` (empty diff). `StumpPartialCatalogFetchSupport` stays
  in `DataRepository` until line 42 creates `AppStump`. The server names left outside the server targets are listed
  with reasons in `ios/reviews/r-catch-up-2-swift.md` (production: the profiles and grouping in `CoreModel`, the SQL
  allowlist, the Stump fetch support, sample data, the Kavita-only ordered browse key, empty-state copy, persisted
  cover directories, the source icons).
- Tests: `UnknownDownloadSourceTest` 3, `JournalSourceOrderTest` 3, `LibrarySeriesStateTest` 3,
  `SourceSettingsOrderTest` 3, `TypedRemoteSourceTest` 3 new and faithful; `UnknownJournalSourceIntegrationTest` 1
  faithful and 1 partial (its server-push half needs the server targets; lines 34 and 39 to 42 should finish it);
  changes in `LibraryDerivedStateComputerTest` and `LibraryWindowBadgesTest` folded in; the 35 moved Kotlin tests
  were already ported. 3 Swift tests added. Full `kit-test.sh` outside the sandbox: 2,299 tests in 24 targets, all
  pass (23 skips, all older). `AppCore`, `FeatureLibrary`, `FeatureDownloads`, `FeatureJournal`,
  `FeatureLibraryShelves`, `FeatureReaderComics` and `FeatureNavigation` build for the iOS simulator.
- Review `ios/reviews/r-catch-up-2.md` (second Codex session): no production mismatch; two test ports asserted less
  than the Kotlin (`TypedRemoteSourceTest`, `SourceSettingsOrderTest`) and the server-name list was incomplete.
  Claude fixed all three directly as the fix round.
- Next in lane A: 21 (`FeatureLists` logic). 39 to 43 wait on lane B lines (29, 31, 35, 38).

**2026-12-11, slice 55 (lane B, branch `claude/ios-slice-lane-b-55-2d9091`, Opus): library screens part 2, done**

- Filters, Sort and view, tags and search on the iPhone, in `FeatureLibrary` (23 new Swift files) over slices 15 and
  16's logic, filling slice 54's slots (`headingActions`, `appliedFilters`, `searchTagStrip`, `filterSheet`;
  `dockedPanel` stays undrawn): the heading row's Filters chip with its count and the sort button; the applied chips on
  their own row; Filters as a full-height sheet with Find, the sections in one column, "Show N books" pinned with Save
  as list beside it, and facet pages (All N, a letter's authors, places, Library's more, Exact pages) pushed inside the
  same sheet with Back; Sort and view as a half-height sheet (a sort pick closes it, the view controls keep it open and
  the grid follows the slider live); the tag sort sheet at content height and the Settings tags page as a public view
  and owner; the full-screen search content (`LibrarySearchPanel` with `LibrarySearchPanelState` and
  `LibrarySearchPanelController`, field at the bottom) and the search tag strip. `LibraryFilterDock`'s rules are pure
  functions; `LibraryBrowseTopBarContainer` is not drawn (the top bar is slice 54's glass buttons) and
  `LibraryBrowseTopBarSearchField` is kept for line 56's shelf browser. Slice 54's `LibraryScreen.swift` changed only
  to wire the slots. `YabaiUI` gained `AppFacetValueRow`, `AppFlowRow`, `AppMarkedText`, `AppRemovableChip`,
  `AppValueAction`, and options on `AppCheckRow`, `AppTimeline` (sort long press), `AppChip`, `AppRangeSlider`,
  `AppSearchPanel`, `AppSheet`/`AppSideSheet` (caller-owned scrolling; a content-height sheet now scrolls when taller
  than its container), `AppTextField` (number pad, focus change). Reports: `ios/reviews/library-screens-2-swift.md`,
  `library-screens-2.md`, `library-screens-2-round-2-swift.md`.
- The tags page uses slice 61's `CoreModel` `inRailOrder`. The first coder session had added its own
  `CoreModel/SourceOrder.swift`; Claude removed it before slice 61 landed, so the lanes did not collide.
- The Kotlin search panel has **no debounce** (`LibrarySearchPanel.kt`, the controller and host forward each edit);
  the brief asked for one by mistake, the Swift follows the Kotlin, and the review confirmed it.
- Filters' tag-sort long press (on Set in, When and Find values, as the `LibraryTags` guideline requires) has no
  Kotlin counterpart yet. A grouped value (a country, an era pile) gets the action only when it stands for exactly one
  real tag or location among the source's books, and then targets that tag; several give no action (Open questions).
- Tests: `LibraryBrowseOptionsSelectorTest`'s 5 cases ported over the owners (the menu tap became opening the sheet),
  none disabled; 32 added by the coder, 9 cases by the fix round. `FeatureLibraryTests` 344, `YabaiUITests` 127,
  `FeatureLibraryShelvesTests` 53. The coder made the known flaky `anchoredCardStartsItsOwnEntrance` poll for its end
  state (bounded at 2 s) instead of a fixed 400 ms wait; the assertions are unchanged and the review accepted it. Full
  `kit-test.sh` outside the sandbox after the fix: 2,323 tests in 24 targets, all pass, no warnings in the changed
  targets. `FeatureLibrary` builds for the iOS simulator before and after the fix.
- Review (second Codex session): one P1 (Exact pages' range callback captured the filters from when the sheet opened,
  so a later pick was lost on a range edit) and three P2 (the Settings tags page did not recompute when the host loaded
  the sortings, its task key being unobserved; a grouped Filters value's long press sorted a tag no book has; the tag
  sort sheet was 925 points tall at 375 wide with no scrolling). All four fixed in one round (fresh Codex session),
  each regression seen failing first.
- Nothing on a device: sheet detents, the half sheet over the live grid, the keyboard and number pad, search focus,
  scroll-to-letter, tap versus hold in scrollers, VoiceOver actions and Dynamic Type are for the phone.
- The app closed four times during this slice (two coder and two review sessions cut off); each was continued by a
  fresh Codex session from the files on disk. From the third review on, Codex ran detached so it survived a close.
- Merged `ios-port` at step 5 (lane A's slice 62, the feature, data and `AppCore` targets following the server refactor); only this file conflicted (two sessions' entries). After the merge the full `kit-test.sh` outside the sandbox: 2,343 tests in 24 targets, all pass; `FeatureLibrary` builds for the iOS simulator.
- Next in lane B: 56 (library screens part 3: book page, series page, See all), whose need 55 is done.

**2026-12-11, slice 61 (lane A, branch `claude/ios-slice-lane-a-61-cb82b0`, Opus): R catch-up part 1, `CoreModel` and `CoreDatabase`, done**

- `CoreModel` follows refactor steps 4a, 4b and 4d: new `SourceCapability`, `SourceProfiles` (`SourceProfile` with all
  23 properties, `SourceListKind`, `SourceType.profile`, the six default URLs as internal constants),
  `SeriesGrouping` (identity equality like the Kotlin class; `buildSeriesContainer`, the Kavita series-cover rule)
  and `SourceOrder` (`inRailOrder`). The twelve Kavita and Stump twins are gone, replaced by `seriesContainerId`,
  `isSeriesContainer`, `seriesGroupKey`, `belongsToSeries`, `deriveSeriesGrouping(sourceType:items:)`;
  `DomainModels`, `LibraryFilterPanels` (`AllLibraryFilterPanels`), `LibrarySeriesRoots`,
  `RemoteDownloadActionItems` (a container now collects only its own server's issues, as the Kotlin does),
  `RemoteDownloadRequestScope` and `SourceTypeSupport` read the profile. Kotlin's `requireNotNull` on a missing
  series policy is a Swift `throws` (Decisions).
- `CoreDatabase` follows the Guard and step 4e: the six catalog and three journal mappers are `toDomainOrNull()` (nil
  for an unknown source, no `.KAVITA`/`.LOCAL` fallback); `CatalogSourceTypes` holds the SQL allowlist used by
  `countGridRoots` and `getMemberItemIds` (SQL identical to Room's); the rebuild paths drop unknown rows. Schema
  still v37, no migration.
- Callers in `DataRepository`, `FeatureLibrary`, `FeatureLibraryShelves` and `FeatureJournal` (17 files with tests)
  only compile: each twin call became its exact equivalent with an explicit source check, each mapper call a
  `compactMap` or optional lookup as the Kotlin caller now does. So `FeatureJournal` already drops unknown-source
  journal rows (step 4e's behaviour); the rest of its step-4 diff and all restructuring are line 62's. Site list:
  `ios/reviews/r-catch-up-1-swift.md`, "Caller-site handoff for slice 62".
- Fixtures: Claude fixed `core/model/.../IosFixtureWriterTest.kt` (keyed calls for every source, case names changed
  with the functions; new `SourceProfiles` with every scalar fact and the series policy's three observable fields,
  new `SourceOrder`; two cross-source download cases appended, earlier case names unchanged) and regenerated with
  the Homebrew JDK; `./gradlew :core:model:test` passes again. 29 fixture files, 2,835 cases, all pass in Swift.
- Tests: `SeriesGroupingTest` 8, `SourceOrderTest` 3, `SourceProfilesTest` 5, `JournalSourceGuardTest` 2,
  `RemoteCatalogSourceGuardTest` 6 new; `LibrarySeriesRootsTest`, `ReadableItemManualReadStatusActionTest` (one new
  case), `RemoteCatalogEntityMappersTest`, `RemoteCatalogGridRootsTest` updated. 44 faithful, 1 adapted (Kotlin's
  `assertSame` on the null-policy grouping's list is content equality: Swift arrays are values). 3 Swift tests added
  (profile UTF-16 equality and hashing, set order, a single-pass sequence for `inRailOrder`). `CoreModelTests` 176,
  `CoreDatabaseTests` 69. Full `kit-test.sh` outside the sandbox: 2,279 registered in 24 targets, all pass; the only
  warnings are older ones (`DataGrimmoryTests`, ZIPFoundation's manifest).
- Review `ios/reviews/r-catch-up-1.md` (second Codex session): no findings; it checked all 23 profile properties, the
  cover rules, the throw precedence, the SQL character for character and each caller site with five scratch tests.
  No fix round.
- `FeatureJournal` and `FeatureLibraryShelves` (which together build every touched target) build for the iOS
  simulator.
- Next in lane A: 62 (R catch-up part 2), whose needs 20 and 61 are done.

**2026-12-11, slice 54 (lane B, branch `claude/blissful-snyder-991a3b`, Opus): library screens part 1, done**

- The library home and grid on the iPhone, in `FeatureLibrary` (about 30 new Swift files) and `FeatureLibraryShelves`
  (6), as `@MainActor @Observable` owners with views that only bind: `LibraryScreen` with `LibraryScreenState` (the
  grid of three Small columns, the header block, the heading row, the scroll reports and restore, the window badges,
  the visible-cover prefetch, the A–Z rail and back to top, empty and loading states), `LibraryGridPagingWindow` (the
  paging window driver over `FeatureLibrary`'s own source protocol), the cover view over an injected image loader,
  tiles and placeholders, the long-press context menu and selection with its bottom bar (`hideTabBar`), the phone top
  bar's pieces and pull to refresh, the reading card, and the home's `LibraryShelvesTopSlot` and `LibraryShelvesZone`.
  `YabaiUI` gained `AppCoverControls.swift` (`AppCoverButton`, `appContextMenu`/`AppContextAction`, `AppCoverBadge`,
  `AppCoverProgress`, `AppSegmentedProgress`) and `AppTextMeasurement.swift` (Core Text fitting). Two cover logic files
  only gained `public`. The coder's report `ios/reviews/library-screens-1-swift.md` maps every declaration and lists
  the seams for lines 55 (filter and search slots), 56 (book page, series page, See all as callbacks), 46 (top bar
  leading slot for `SourceNavigationMenu`, selection bars, saved state) and 45 (the paging and loader adapters).
- Tests: of the 16 instrumentation cases this line owns, 13 run on the Mac over the owners (4 rewritten in the fix
  round to go through the screen's own slot, loading branch and prefetch trigger; `gridMoreActionsOpensTheBookPage`
  goes through the long-press menu), 3 are disabled by name because their Kotlin assertions no longer match the
  Kotlin they test (Open questions); `LibraryShelvesZoneActionsTest`'s three See all cases are line 56's. Added: 17 by
  the coder, 10 by the fix round. `FeatureLibraryTests` 301, `FeatureLibraryShelvesTests` 53 (3 disabled),
  `YabaiUITests` 126. Full `kit-test.sh` outside the sandbox: 2,094 registered, all pass. The first full run failed `grid_library_loading_state_uses_grid_skeleton` (passes alone): each skeleton card has its own `TimelineView` pulse and under load they sample times a few ms apart; Claude gave its pixel comparison a 16-per-channel drift tolerance (about 50 ms), the other branch still differing by more.
- Review `ios/reviews/library-screens-1.md` (second Codex session): two P1s in the paging window (a rail jump during a
  pending append left the new window unloaded when a tile's task was cancelled; a restarted observer or a source made
  after a failed first one no longer saw invalidations), three P2s (top-menu Select with nothing selectable stayed in
  selection; the reading card's title was cut at 26 before trying 24 to 20; four instrumentation ports bypassed the
  boundary they test) and a P3 (scroll-report dedupe leaked across browse contexts). All six fixed in one round
  (fresh Codex session), each with a regression seen failing first (`ios/reviews/library-screens-1-round-2-swift.md`).
- Builds for the iOS simulator (`swift build` for `FeatureLibraryShelves`, before and after the fix). Nothing on a
  device: long-press menu, toolbar grouping, tab bar replacement, refresh gesture, rail hit testing and grid restore
  under paging are for the phone.
- Merged `ios-port` at step 5 (slices 27 and 20, and the Android server refactor R from `main`). R changed none of the
  UI files ported here; the logic files it changed (`LibraryWindowBadges`, `LibrarySourceIndex` and others) are line
  62's catch-up. The new screen code branches on a source only as `== .LOCAL` (empty state, pull to refresh), as the
  Kotlin does. After the merge the full `kit-test.sh` outside the sandbox: 2,249 registered, all pass (the only
  warnings are older ones in `DataGrimmoryTests`).
- Next in lane B: 55 (library screens part 2: Filters, Sort and view, tags, search), whose need 54 is done.

**2026-12-11, slice 20 (lane A, branch `claude/ios-slice-lane-a-20-869b50`, Opus): `FeatureJournal` logic, done**

- New target `FeatureJournal` (19 Swift files) over `CoreModel`, `CoreDatabase` and `DataRepository`: the nine
  Compose-free files of `feature:journal` whole (`JournalStateComputer`, `JournalStore` with `RoomJournalRepository`,
  the overview and reading models, finishes, page counting, formatting, layout, models) and the pure parts of seven
  Compose files (rating editor values and labels, finished lists, review state, current time, cover art,
  `journalYearMonthColumns` and `formatJournalCellMinutes`, `finishedItemsNeedingRating`). `CoreModel` gained
  `javaFixedDecimal` (Java's `%.Nf`) and made `journalCalendar()` and `periodBounds(…timeZone:)` public, with no
  behaviour change. Mappings in Decisions (2026-12-11, slice 20). The coder's report
  `ios/reviews/feature-journal-swift.md` lists the public surface and the non-view declarations left for line 58.
- **Ported from the Kotlin before refactor step 4** (this worktree was cut before R was merged into `ios-port`). The
  step-4 changes to `feature:journal` (+45 −33: the nullable mappers hiding unknown servers, `sourceOrder`,
  `JournalSourceOrderTest`) are line 62's, as that line already says.
- Tests: all 85 Kotlin unit tests faithful (no fixtures: Android module), none disabled; 17 added (Java decimals,
  daylight-saving days and the autumn hour buckets, the repository over the real DAOs on an in-memory database, the
  combine rule and its failure). Kotlin's tests run in `America/New_York`, not UTC. `FeatureJournalTests` 102.
  Full `kit-test.sh` outside the sandbox after merging `ios-port`: 2,203 registered in 24 test targets, all pass;
  the only warnings are ZIPFoundation's manifest and the UnRAR sources. `FeatureJournal` builds for the iOS
  simulator. The instrumentation test `JournalRatingEditorComposeTest` is line 58's.
- Review `ios/reviews/feature-journal.md` (second Codex session): one P1, one P2, one P3, each reproduced by a scratch
  test. P1: the combine waited for every upstream to end, so a failed database observation left the journal running
  on stale data. P2: a session across the autumn clock change was bucketed by elapsed time, where Java's lenient
  `Calendar` resolves the repeated 01:00 to standard time (checked by the reviewer with OpenJDK). P3: eleven test
  ports had lost Kotlin's `single()`. One Codex fix round fixed all three, each regression seen failing first, and
  ported the three helpers the brief had wrongly left for line 58 (`ios/reviews/feature-journal-round-1.md`).
- Not exercised: nothing calls `FeatureJournal` yet (lines 29, 34, 58; the warm-up in `app`), no simulator run.
- Next in lane A: line 61 (R catch-up, part 1), then 62, then 21.

**2026-12-10, session 1 (the orchestrator, Fable): the server refactor is merged, the hold is lifted**

- `main` at Release 0.49.0 (`09029a17`: refactor steps 1 to 4) is merged into `ios-port` as `3e5391bd`, no conflicts.
  The user walked through 0.49.0 on the tablet ("everything looks like it is working correctly") and released the
  held lines. Step 5 (BookOrbit) is not started on Android.
- Queue: lines 30, 31, 33, 35, 36, 38, 39 to 43 and 45 are Open again, each now needing line 62 instead of "R".
  New lines 61 and 62 (lane A, after 20, before 21) are the catch-up. The note above the queue table says what a
  session taking a released line does first.
- **Known break:** `:core:model:test` does not compile until line 61 (`IosFixtureWriterTest.kt` against the series
  functions step 4b replaced). `:core:network:test :data:grimmory:test :data:kavita:test :data:stump:test` pass on
  the merged tree. `kit-test.sh` was not run here: the merge changes no Swift.
- `ios/AGENTS.md`: the module-to-target table names the new `source:` modules.
- Next: lane A takes 61 after 20, then 62; lane B continues with its open lines and gets the released ones as 62
  and their other needs close. BookOrbit lines come with Android's step 5.

**2026-12-10, slice 27 (lane A, branch `claude/agitated-robinson-362ab4`, Opus): `DataLocal`, done**

- New target `DataLocal` (8 Swift files, about 800 lines) over `FeatureReaderComics`, `FeatureReaderCore`,
  `DataRepository`, `CoreDatabase`, `CoreCommon` and `CoreModel`: `LocalDocumentRepository` (with `comicPages`, the
  imported `ArchiveComicPageSource`), `LocalDocumentStore`, `LocalCoverCache`, `LocalDocumentImportProbe`, the archive
  parsing (a small `XMLParser` DOM, no external entities), the rest of `LocalDocumentSupport` slice 25 left, and
  `DefaultImportedItemDeletionService`. `LocalDocumentImportCopy.swift` is iOS-only: the copy into the app. The DAO
  sits behind a `DataLocal` protocol the GRDB DAO conforms to. `ComicAsyncSemaphore` (`FeatureReaderComics`) became
  `public` (init and `withPermit` too; no behaviour change). Mappings in Decisions (2026-12-10, slice 27).
- Tests: 30 Kotlin tests accounted for: 29 faithful (the repository test's 18 less one, the writer test's 4, the href
  test's 7, and `comicArchiveTitle` moved here from `FeatureReaderComicsTests`, where it was disabled), 1 disabled by
  name (`clear all trim clears copied zip archive cache`: no content-URI copy cache on iOS); 19 added, 5 more in the
  fix round. `DataLocalTests` 54. Full `kit-test.sh` outside the sandbox after merging lane B's slice 17: 2,101 registered in 23 test targets, all pass (lane B's flaky `anchoredCardStartsItsOwnEntrance` passed this time); the only warning is ZIPFoundation's manifest.
  `DataLocal` builds for the iOS simulator (`swift build --triple arm64-apple-ios26.0-simulator`), no warnings in our
  code. **No Kotlin fixtures** (`app` module).
- The coder never compiled (it stopped to ask whether it could make the semaphore public, which the brief had not
  allowed); Claude made that change and fixed one name clash (`CoreModel.caseInsensitiveCompare`), after which
  everything built and passed.
- Review `ios/reviews/data-local.md` (second Codex session): one P1, two P2, one P3, all reproduced by scratch tests.
  P1: a removal racing a re-import of the same bytes deleted the copy the import had just installed, leaving a row
  without its file. P2: a cancelled hydration still published and marked the store hydrated (Kotlin's `withContext`
  throws on return). P2: text of an entity declared in the document's own internal DTD is dropped, where javax DOM
  keeps it: **accepted** as exotic input (an OPF or ComicInfo with an internal DTD subset). P3: four test ports had
  lost their `single()` checks. One Codex fix round fixed the other three, each regression seen failing first:
  removal takes the import lock before the cover lock; `hydrate`, `upsert` and `remove` check cancellation after the
  DAO call and before publishing; the cardinality checks are back.
- Not exercised: the document picker, a real security-scoped URL, iCloud file providers, the Files app showing the
  copies (the app target must set `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`, line 45 or 46), a
  container move on the device. Nothing calls `DataLocal` yet (lines 33, 36, 45).
- Next in lane A: nothing eligible. 39 to 43 need R, which is on hold until the user says it is finished.

**2026-12-10, slice 17 (lane B, branch `claude/inspiring-solomon-88c181`, Opus): `FeatureLibraryCovers` and `FeatureLibraryShelves` logic, done**

- Two new targets. `FeatureLibraryCovers` (6 Swift files, all of `feature:library-covers`; depends on `CoreModel` and
  `DataRepository` for `AsyncMutex`): the cover variants and folder names, `PersistentRemoteCoverStore` with injected
  files and cache folders, `LibraryCoverThumbnailGenerator` over ImageIO and CoreGraphics, `RemoteCoverCacheResolver`
  and `VisibleLibraryCoverRegistry` as a `@MainActor @Observable` class. `FeatureLibraryShelves` (11 Swift files, the
  logic of `feature:library-shelves`; depends on `CoreModel` and `FeatureLibrary`, not on `FeatureLibraryCovers`, as
  on Android): the shelves state and its computer, the tile texts, See all's kinds, states, tabs, entries with search
  and sort, `LibraryShelfBrowserViewState` with its saved form, both prefetchers' target functions and constants, the
  perf log. Existing targets unchanged; `FeatureLibrary`'s LRU could not be made visible without changing it, so the
  shelves computer has its own copy (limit 12). The coder's report
  `ios/reviews/feature-library-covers-shelves-swift.md` maps every declaration, with what waits for line 54.
- Tests: all 47 Kotlin unit tests ported by name (17 covers, 30 shelves; the Robolectric ones run on the Mac with
  ImageIO and temporary folders), none disabled; 25 added by the coder, 2 by the fix. `FeatureLibraryCoversTests` 32,
  `FeatureLibraryShelvesTests` 42. The 10 instrumentation tests (`LibraryShelvesZoneActionsTest`,
  `LibraryShelvesTopSlotTest`) are line 54's. Full `kit-test.sh` outside the sandbox: 2,048 registered, all pass
  (the flaky `anchoredCardStartsItsOwnEntrance` passed this time), no warnings in the new targets.
- Review `ios/reviews/feature-library-covers-shelves.md` (second Codex session): no P1, one P2, one P3, both in the
  Recently finished tile's relative label in a non-English device locale (Android's `DateUtils` follows the device
  locale): under a minute showed `+0 мин` (future) and other minutes `-1 мин` instead of `0 мин. назад` and
  `1 мин. назад`. Claude fixed both directly (the round trip cost more than the fix): `RelativeDateTimeFormatter`
  `.short` (ICU's SHORT, what `FORMAT_ABBREV_RELATIVE` selects) and the past form at zero for every locale, not only
  English; two regressions seen failing first. The review found the 47 ports faithful and nothing else.
- Kotlin behaviours kept as they are (the coder's Questions, none a finding): a warmed folder index does not see files
  written behind the store's back; thumbnails of cached originals are made outside the folder lock; the preview
  prefetch dedupes by item id and the browser's by key; restoring a saved view state with an unknown name throws, as
  `valueOf` does; the relative label uses the system zone for days whatever `zone` is passed.
- Not exercised: nothing built for the simulator (logic only, no iOS-only API) and nothing on a device. The coder used
  Codex's web search to read Android's `DateUtils` source and CLDR data; nothing was downloaded or installed.
- Next in lane B: 54 (library screens, part 1), which needs 16, 17 and 48, all done.

**2026-12-10, slice 53 (lane B, branch `claude/ios-slice-lane-b-53-cc044a`, Opus): `FeatureReaderEPUB` screens, done**

- The second run. The first (branch `claude/magical-vaughan-1675b3`, same day) wrote the coder and review briefs,
  then its Codex coder stopped after 10 minutes on the ChatGPT usage limit; it also merged the Android server
  refactor and Release 0.48.0 from `main` into `ios-port` (one `CLAUDE.md` conflict, both lines kept). This run
  reused both briefs unchanged and started a fresh coder, which read the first run's unbuilt partial files as drafts.
- In `FeatureReaderEPUB` (23 new Swift files, about 1,640 dense lines, plus a small script helper in slice 52's
  `EpubNavigatorSurface.swift`), in three layers: the `@MainActor` protocol `EpubNavigatorDriving` (go to a locator, forward and backward, the location
  stream, preferences, scripts, selection, note marks, the snapshot, insets, the effective reading progression)
  with the Readium Swift binding (`EpubNavigatorSurface+Readium.swift`, `ReadiumEpubNavigatorHost.swift`, inside
  `#if canImport(ReadiumNavigator)`) and a fake in the tests; the `@Observable` owners `EpubReaderScreenState` and
  `EpubReaderScreenEffects`, `EpubPageCurlHost`, `EpubSelectionFollower`; and views that only bind (chrome and
  dock, the page frame strips, settings in tabs with the font page, Contents, the footnote card, the note return).
  `epubReaderFactory` conforms to `ReaderScreenFactory` (immersive chrome) and takes an optional fonts directory and
  an optional translation overlay (line 57 supplies it). The coder's report `ios/reviews/reader-epub-screens-swift.md`
  maps all 58 declarations slice 52 left for line 53.
- `YabaiUI` gained `AppReaderChoiceRow`, `AppReaderColorSwatch`, `AppReaderFont`, `AppReaderBottomCard` (the
  scroll-first bottom card for footnotes) and an opt-in full-height drag for `AppFloatingPanel`
  (`appFloatingPanelExpandsToFullHeight`; only Contents uses it; default sizing unchanged). The design system does
  not name them yet (Open questions).
- Tests: the 6 instrumentation tests of `EpubReaderEdgeTapSmokeTest` run on the Mac by name over the real owner, a
  fake navigator and a manual clock (all adapted; the top and bottom taps go through the strips' own tap entry, the
  Contents test renders the panel slot's content); of slice 52's 4 tests disabled for line 53, 3 now run and the
  fragment-restore one stays disabled (no iOS counterpart). Added: the three slice 52 duties, the phone layout
  functions, panels, the footnote card's close rules, the note return, selection and the follower, the font
  table, `ImageRenderer` smoke renders, and 9 regression tests from the fix round. `FeatureReaderEPUBTests` 156 (was
  126), one disabled; `YabaiUITests` 126 (one new, the panel expansion). Full `kit-test.sh` outside the sandbox:
  1,921 registered; after merging lane A's slice 25, 1,974. All pass but the known timing-flaky
  `anchoredCardStartsItsOwnEntrance` (slice 48; it waits a fixed 400 ms for a window animation), which failed in both
  full runs and passed on each `YabaiUITests` rerun; not this slice's code (Open questions). `FeatureReaderEPUB` builds for the iOS simulator with `xcodebuild`, no warnings in
  our code, after Claude fixed one error the sandbox could not see (`Link` ambiguous between SwiftUI and
  ReadiumShared in two delegate methods; now `ReadiumShared.Link`).
- Review `ios/reviews/reader-epub-screens.md` (second Codex session): one P1, four P2, one P3, each reproduced by a
  scratch test. P1: a note Readium recognized (its note callback with the content) went back through the heuristic
  extractor and, for a plain target, navigated and wrote progress instead of showing the card. P2: screen-owned
  seeks and link lookups outlived dispose and retry; the 2 s curl deadline did not cover the final frame wait; taps
  used the publication's metadata direction instead of the navigator's resolved one (AUTO Arabic books turned the
  wrong way); the hydration failure's Try again, which the brief asked for but the Kotlin does not offer (below).
  P3: the opening status never showed "Getting it from Kavita…". One Codex fix round fixed all of them, each
  regression seen failing first; it also made the end-of-book tap at a note save and finish as the Kotlin does (the
  coder had added a note guard the Kotlin lacks).
- Brief corrected: a hydration failure maps to `NotReadable`, which in the Kotlin offers no Try again (the shared
  resolver filters it); the test now asserts the resolver's actions are empty. Decisions has the slice's mappings.
- Not exercised: nothing on a device. The five iOS-only Readium tests and the binding still only compile (the
  simulator runner was not retried; Open questions). For the phone: typography (Readium Swift has no
  `useReadiumCssFontSize`; the port removes ReadiumCSS's `--USER__fontSize` rule and scales text through WebKit),
  pagination and spreads, the strips around the Dynamic Island, selection menu and handles, the curl against
  Readium's own paging recognizers and the system back swipe, rotation during a curl, external links.
- Next in lane B: 17 (`FeatureLibraryCovers` and the rest of its line), which needs 12 and 16, both done.

**2026-12-10, slice 25 (lane A, branch `claude/ios-slice-lane-a-25-070b8b`, Opus): `FeatureReaderComics` local archive engine, done**

- The slice first stopped at its gate; the user said "Yes, as proposed" to Readium's ZIPFoundation 3.0.2 and
  Unrar.swift 0.5.4 (Decisions). The session added both to `Package.swift` and resolved once outside Codex's sandbox:
  only Unrar.swift was fetched (revision `7216007a`, checked against the tag); Readium, GRDB and the rest were copied
  from lane B's slice 53 worktree `.build`. A probe proved both modules (and UnRAR's C module `Cunrar`) import and build.
- In `FeatureReaderComics` (8 new Swift files; `RemoteComicPageSource.swift` only had three helper types widened from
  `private` to `internal` for reuse): `LocalComicPageLoader`, `ArchiveComicPageSource` as a final generic class over
  `ArchiveComicRecordProvider` (the imported provider `LocalComicPageSource` here, the downloaded one in line 36),
  `ComicArchiveCodec` with `ZipComicArchiveCodec` (ReadiumZIPFoundation) and `RarComicArchiveCodec` (UnRAR through
  Unrar.swift's `Cunrar` C API in `ComicRarBridge.swift`), the solid-RAR extraction cache, `LocalDocumentRecord`,
  `NaturalPageOrderComparator` and `isImageEntryName` (Java string rules), the downloaded entry cache, coordinator and
  invalidation dispatcher. Mappings in Decisions (2026-12-10, slice 25). The record's database mapping, the import
  helpers and `comicArchiveTitle` stay for line 27.
- Tests: the module's 24 Kotlin tests: 15 faithful, 1 adapted (the junrar-limit RAR test now shows the solid flags and
  the cache path), 8 disabled by name (6 for the content-URI copy cache iOS does not have, `comicArchiveTitle` for 27,
  the progress summary for an `AppCore` line); junrar's 464-byte `rar4-solid.rar` copied from the Android test
  resources. 22 added, 7 more in the fix round. `FeatureReaderComicsTests` 290. Full `kit-test.sh` outside the sandbox
  after the fix round: 1,943 registered, all pass bar lane B's known flaky `PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance`
  (failed once under load, passed and failed once more when run alone; not touched here); the only warning is
  ZIPFoundation's manifest. `FeatureReaderComics` with UnRAR's C++ builds for the iOS 26 simulator with
  `xcodebuild`, no warnings, before and after the fix. **No Kotlin fixtures** (`app` module).
- Review `ios/reviews/reader-comics-archive.md` (second Codex session, with junrar 7.5.5 and Java `ZipFile` as oracles
  from the Gradle cache): three P2 and one P3, all reproduced. The RAR header probe opened UnRAR in extract mode, where
  skipping a file of a solid archive decompresses it, so every page read (cache hits too) decompressed the whole
  archive (Claude found the same by reading `dll.cpp` before the review); UnRAR's error state is process-wide
  (`ErrHandler`), so concurrent RAR calls corrupted each other (54 of 300 healthy listings wrong); duplicate ZIP names
  gave the first entry where `ZipFile.getEntry` gives the last; ZIP names that are not UTF-8 decoded to `""` where
  Java refuses the archive. One Codex fix round fixed all four, each regression seen failing first
  (`reader-comics-archive-swift.md`, "Fix round 1"): list-mode header scan, cache check before any native work, one
  process-wide `AsyncMutex` around every UnRAR session (cache-root lock first), last-match ZIP lookup, raw-name UTF-8
  check.
- Kept from the Kotlin on purpose (the coder's questions, not changed): visible page reads are not registered as
  in-flight requests; replacing a preview warm leaves its started byte request running; `clear` keeps preview versions
  and the disk preview store; the entry-cache coordinator's generation check and put are not atomic.
- Not exercised yet: nothing calls the engine before import (27) and the app's composition (36, 46); RAR 5, encrypted
  and multi-volume archives have no fixture; speed and memory on large archives are for the phone.
- Next in lane A: 27 (`DataLocal`), whose Needs 4, 12 and 25 are now done; 39 to 43 need R.

**2026-12-09, slice 26 (lane A, branch `claude/interesting-brahmagupta-48ec03`, Opus): `FeatureReaderComics` remote page source, done**

- In `FeatureReaderComics` (6 new Swift files, no other target touched, `Package.swift` unchanged):
  `RemoteComicPageSource` with `RemoteComicPageDriver`, `RemoteComicPreviewByteSource` and
  `RemoteComicPagePreviewStrategy`; and, from line 25's share of the survey because the base needs them,
  `ComicPageMemoryCaches`, `ComicPagePrefetchJobs` and `ReaderMemoryTrim`, over two new primitives `ComicSizedLRU`
  (`android.util.LruCache`'s rules) and `ComicAsyncSemaphore` (FIFO). Line 25 now says to reuse them. Mappings in
  Decisions (2026-12-09, slice 26). The shared helpers name no server.
- Tests: the 3 Kotlin tests of `ComicPagePrefetchJobsTest` ported, one with its start-order assertion adapted (Decisions);
  `RemoteComicPageSource`, the caches and the trim have no Kotlin tests (the Kavita, Stump and downloaded sources'
  tests belong to lines 36, 40, 42), so 28 were added over a fake driver with gates: request sharing, every
  cancellation path, generations, the three preview strategies, the version flow, prefetch, the trim, the LRU, the
  semaphore. `FeatureReaderComicsTests` 237. Full `kit-test.sh` outside the sandbox after the fix round: 1,764 registered, all executable pass, 9 skipped (none new), no warnings.
  `FeatureReaderComics` builds for the iOS 26 simulator with no warnings. **No Kotlin fixtures** (`app` module).
- Review `ios/reviews/reader-comics-remote.md` (second Codex session): two P2, both reproduced by scratch tests, and
  one P3. A cancelled preview warm gave its permit back while its download was still unwinding (Kotlin's
  `coroutineScope` waits for the child), so the one-at-a-time preview limit could be exceeded; the preview-version
  flow ran on the download scope, so cancelling that scope ended a live observer. One Codex fix round fixed both, each
  regression seen failing first (`reader-comics-remote-swift.md`, "Fix round 1"). The P3 (the order assertion) is
  accepted as above.
- Kept from the Kotlin on purpose: visible loads download inline and are never shared (the Kotlin branch that joins a
  visible request cannot be reached); retargeting cancels prefetch jobs but not the shared byte requests they
  started; the drop trim keeps all metadata.
- Not exercised yet: nothing calls the source before lines 40 and 42 (the drivers) and 36 and 46 (composition, the
  memory-pressure hookup); speed and memory on real servers are for the phone.
- Next in lane A: 27 (`DataLocal`) needs 25 (lane B, waiting for the zip and RAR yes); 39 to 43 need R. So lane A has
  no eligible line until 25 or R lands.

**2026-12-09, slice 52 (lane B, branch `claude/exciting-feistel-618a9f`, Opus): `FeatureReaderEPUB` logic, done**

- The slice first stopped at its gate; the user said yes to Readium Swift 3.11.1 "as proposed" (Decisions). The
  session resolved it once outside Codex's sandbox (Readium and its packages; GRDB copied from another worktree,
  not fetched); `Package.resolved` pins revision `9a8c094b`, checked against the tag.
- New target `FeatureReaderEPUB` (`CoreModel`, `FeatureReaderCore`, `FeatureReaderPreferences`, `FeatureTranslation`,
  `YabaiUI`, and Readium's `ReadiumShared`, `ReadiumStreamer`, `ReadiumNavigator` only on iOS): 32 Swift files. The
  logic runs on plain models of the Readium types (`EpubReadiumModel.swift`: `EpubLocator` with Readium's locator
  JSON, `EpubLink`, `EpubPublicationModel` holding the reading order, contents, positions and the answers of
  `locate(link)` / `locate(progression:)`), tested on the Mac. The iOS-only adapter (`ReadiumEpubAdapter.swift`,
  `EpubPublicationOpener.swift`, inside `#if canImport(ReadiumShared)`) fills the models, maps locators through
  Readium's JSON and the preferences to `EPUBPreferences`, and opens books. The coder's report
  `ios/reviews/reader-epub-logic-swift.md` has the table of all 254 Kotlin declarations (Swift file, adapter, or
  line 53).
- Tests: the module has 110 Kotlin tests (not 111). 104 faithful (two of them iOS-only), 2 adapted (the parser
  hardening switches; the missing-file test drives the shared lifecycle, not a mounted screen), 4 disabled by name
  for line 53 (fragment restore, external links, navigator font size, spread gutter). 17 added, 4 more in the fix
  round. `FeatureReaderEPUBTests` on the Mac: 126 registered, 122 run, all pass. Full `kit-test.sh` outside the
  sandbox: 1,859 registered, all executable pass, 13 skipped (the 4 above new), no warnings bar ZIPFoundation's
  manifest (watchOS `.v4` deprecated, not ours); after merging lane A's slice 26, 1,890 registered, all pass, 13 skipped.
- iOS: `FeatureReaderEPUB` with the adapter builds for the iOS 26 simulator with `xcodebuild` (no warnings; three
  `clamped` calls had to be qualified `CoreModel.clamped`, as a Readium extension shadows the name on iOS). **The
  five iOS-only tests (the two opener cases, the missing file, the locator JSON round trip through Readium, the
  preference mapping) compile but have not run**: `xcodebuild test` timed out "while preparing to run tests" four
  times, on both booted simulators and on a freshly booted iPhone 17, and `simctl spawn` of the test bundle hung
  too. The package scheme cannot test on iOS at all (`CoreModelTests` uses `Process`); a local scheme for
  `FeatureReaderEPUBTests` was used. Open questions, "Running iOS-only tests".
- Review `ios/reviews/reader-epub-logic.md` (second Codex session): two P2, both in the footnote HTML fallback and
  both reproduced by its scratch tests: named entities outside a short list stayed as written (`Fran&ccedil;ois`),
  and a `>` inside a quoted attribute ended the tag. Claude confirmed both in the code. One Codex fix round: the
  full HTML 4 entity table (`EpubHtmlEntities.swift`) and quote-aware tag scanning, each regression seen failing
  first. No P1.
- For line 53 (from the reports): the opener hydrates positions and link answers before Ready and throws on a
  hydration failure (Kotlin returns the publication first); progression answers are cached, so the screen awaits
  `loadProgression` before a seek or progression fallback; the missing-file test must be redone on the mounted
  screen; `EpubPageCurlHost`, `EpubSelectionFollower`, the navigator configuration and fonts are line 53's.
- Next in lane B: 53 (`FeatureReaderEPUB` screens), which needs 49 and 52, both done.

**2026-12-09, slice 51 (lane B, branch `claude/ios-slice-lane-b-51bbe1`, Opus): `FeatureReaderPDF`, done**

- New target `FeatureReaderPDF` (depends on `YabaiUI`, `CoreModel`, `FeatureReaderCore`, `FeatureReaderPreferences`,
  as the Android module): 7 Swift files. `pdfReaderFactory` (immersive, through `FormatReaderFactory`),
  `PdfReaderScreenState` (the Compose state and effects as a `@MainActor @Observable` owner: restore, save, tracker,
  leave, opening, Try again, the 180 ms render request), `PdfReaderTouchController` (the zoom machine, the pager, taps,
  the last-page swipe), the chrome and the portrait-only strip with a 64-entry preview LRU, and the PDFKit
  inspection and rendering. How PDFKit, the units and the two iPhone additions map is in Decisions (2026-12-09,
  slice 51).
- Slice 50's `ComicPagerState` moved down into `FeatureReaderCore` as `ReaderPagerState`, byte for byte bar the
  name (the review checked); `FeatureReaderComics` keeps `public typealias ComicPagerState = ReaderPagerState`, and
  its 206 tests pass untouched. `FeatureReaderCore` also gained `ReaderTaskScope`, an alias of `TaskScope`. No
  existing member was made public.
- Tests: the module's 3 Kotlin tests (`PdfZoomLayoutTest`) faithful; it has no instrumentation tests. 28 added
  (rendering over PDFs the tests build with Core Graphics, the screen state, the phone layout, the swipe and
  landscape, the preview cache), 4 fix-round regressions, 4 pager tests in `FeatureReaderCoreTests`.
  `FeatureReaderPDFTests` 35. Full `kit-test.sh` outside the sandbox, after merging lane A's slice 24: 1,733
  registered, all executable pass, 9 skipped (none new), no warnings. `FeatureReaderPDF` builds for the iOS 26 simulator with no warnings. **No Kotlin fixtures**
  (Android module, no SDK).
- Review `ios/reviews/reader-pdf.md` (second Codex session): three P2 and one P3, each reproduced by a scratch
  test: the renderer used the media box where Android's `PdfRenderer` (PDFium) shows crop ∩ media (Claude had
  flagged the same before the review); a page count shrinking under the reader went through the pager's
  `onSettled` into `navigateToPage` and saved as a user navigation; a page count change did not re-run the save as
  the Kotlin's keyed effect does; the short edge rounded from the fractional box where PDFium gives integer page
  sizes (A4 at 4096: 2896 against 2898). One Codex fix round fixed all four, each regression seen failing first
  (`reader-pdf-swift.md`, "Fix round 1"). Only a settle produced by the user's drag now counts as navigation.
- Not exercised yet (phone): the swipe's and the landscape scroll's feel, the axis lock at slop, the left-edge
  Back swipe against page swipes, Dynamic Island clearance and rotation, VoiceOver's zoom actions, memory and
  speed on large real PDFs. No real document source exists before the app target (lines 45, 46).
- Lane A's slice 24 landed on `ios-port` during the slice; merged in (`Package.swift` conflicted, both sides kept).
- Next in lane B: 52 (`FeatureReaderEPUB` logic on Readium), which needs 13, done. It stops for the user's yes on
  Readium's version and licence before adding it.

**2026-12-09, slice 24 (lane A, branch `claude/ios-slice-lane-a-ce4c1e`, Opus): `FeatureDownloads` logic, done**

- New target `FeatureDownloads` (13 Swift files) over `CoreModel`, `CoreCommon`, `CoreDatabase`, `DataRepository` and
  `FeatureLibrary`. Whole files: the entry types and button state, entry display, the storage mapper (Kotlin's text
  format kept, including legacy nine-field records), the queue store and `DatabaseDownloadQueueStore` over
  `DownloadQueueDao`, the sheet model, the completion side-effect protocol, the data-source protocol and resolver, the
  queue controller, the worker runner. From `app`: `RemoteDocumentDownloadRepository` (generic final class with
  closures, `filesDirectory` injected), `SourceProgressSyncDownloadCompletionSideEffect`, `RemoteItemLocalAvailability`
  with a `RemoteDocumentReadCache` protocol beside it, and `TaskDownloadWorkScheduler` in place of WorkManager. Not
  ported: `DownloadsSheet.kt` (line 57), `RemoteDownloadWorker` and its Hilt entry point. Mappings in Decisions
  (2026-12-09, slice 24). No lower target changed.
- Tests: all 48 Kotlin tests (the module's 46 in four files, two classes in one, and `app`'s
  `RemoteDocumentDownloadRepositoryTest` 2) faithful, the review checked each; 32 added (the GRDB store, the mapper's
  exact text, the repository's lock and file rules, the scheduler's KEEP, network wait, cancel and generations).
  `FeatureDownloadsTests` 80. Full `kit-test.sh` outside the sandbox: every target passes, no warnings.
  `FeatureDownloads` builds for the iOS 26 simulator with no warnings. **No Kotlin fixtures** (Android module; see
  Open questions).
- Review `ios/reviews/feature-downloads.md` (second Codex session): one P2, a cancellation before the runner's first
  read settles the entry (Running becomes Queued, current item cleared) where Kotlin leaves it untouched. Accepted as a
  deviation, not fixed (Decisions, slice 24): on iOS nothing reruns the work in-process, so Queued is the true state,
  and `ensureScheduled` treats both alike. Six scratch tests of its own (overlap races on the real database, every
  status through `ensureScheduled`, series expansion, observation, a scope stop mid-run) matched the Kotlin. No fix
  round.
- Open for later lines: per-server download closures must create the destination's parent directory (40 to 42);
  downloads run only while the app runs, background continuation is the app target's (45, 46; Open questions);
  `ensureScheduled` at startup and on reconnect is wired by line 35; the sheet is line 57.
- Next in lane A: line 26 (`FeatureReaderComics`, remote page-source base); its needs (14, 22) are done.

**2026-12-09, slice 16 (lane A, branch `claude/relaxed-lalande-a07f70`, Opus): `FeatureLibrary` logic part 2, done**

- `FeatureLibrary` grew by 32 Swift files, and `LibraryCoverImageRequests.swift` (part 1's) gained the request sizes and
  decode policy; no other part 1 file changed. Whole files: the derived state and its computer, page counts, the source
  index, the ordered item scope, the series continuation resolver and series next, rating badges, remote download
  availability, the item action context, item cards, download selection, cover preload targets, the book page model,
  the reading card model, scroll restore and position, `LibraryPerfLog` (an `os` `Logger`, category `LibraryPerf`).
  The logic parts of the twelve Compose files the queue line names, plus `LibrarySearchPanelOutcome`. From `app`:
  `BookDescriptionRepository` (source-neutral; public init over `ItemDetailsDao`), `LibraryRefreshTopBarState`, and the
  book page and search panel hosts' rules as public functions over library types. How the caches, the palette store,
  the window badges and the formatting map is in Decisions (2026-12-09, slice 16).
- The target now depends on `FeatureReaderPreferences` too (`ComicReaderMode`, `ComicReadingDirection`). `CoreModel`
  gained `kotlinStringHashCode` (Java `String.hashCode` over UTF-16 in `Int32`), with a test.
- Tests: all 118 Kotlin tests of the module's other 18 test files and the 6 of `app`'s `BookDescriptionRepositoryTest`
  faithful (the review checked each), 19 added. `FeatureLibraryTests` 266. Full `kit-test.sh` outside the sandbox:
  1,557 registered, all executable pass, 9 skipped (none new), no warnings. `FeatureLibrary` builds for the iOS 26
  simulator. **No Kotlin fixtures** (Android module, no SDK).
- Review `ios/reviews/feature-library-2.md` (second Codex session): no findings; nine scratch tests of its own (Kavita
  versus Stump containers, cache invalidation, Base64 keys, swatch ties, continuation ties, regexes, prefetch
  directions, the 30-day refresh edge, the palette LRU) all matched the Kotlin. No fix round.
- Both Codex runs reported the full suite blocked by `CoreCommonTests` (`LibraryPreferencesAdditionsTest`, the startup
  batch's `commit` returning false). It is the sandbox: `UserDefaults.synchronize()` cannot write there. Outside, it
  passes. `ios/AGENTS.md` now says so.
- Not exercised: real covers through the palette's pixel source (the app target fills it), the description sources of
  Kavita and Grimmory (`AppKavita`, `AppGrimmory`), anything on the phone.
- Lane B's slice 50 landed on `ios-port` during the slice; merged in (the plan conflicted, both sides kept), full
  suite rerun: 1,614 registered, all executable pass, no warnings.
- Next in lane A: line 24 (`FeatureDownloads` logic), whose needs (4, 7, 16, 22) are now all done.

**2026-12-09, slice 50 (lane B, branch `claude/distracted-boyd-f8df62`, Opus): `FeatureReaderComics` screens, done**

- `FeatureReaderComics` gains the comics reader's screens on the iPhone: `ComicsReaderFactory` (a
  `ReaderScreenFactory`, immersive chrome, CBZ/CBR), `ComicsReaderScreen` over `ComicsReaderScreenState` (session,
  restore, persistence, opening, previews, completion), the paged surface with a ported pager (`ComicPagerState`),
  spreads, zoom, the curl over slice 49's `PageCurlSurface`, scroll mode, the chrome, the dock's strip, the Reading
  settings and Pages panels; the view halves in `…+Views.swift`, the four files with no logic half under their own
  names. The Compose state and effects are `@MainActor @Observable` owners with injected sleep and frame clock; the
  views only bind. `YabaiUI` gains `AppReaderPageContent.swift` (`AppTheme.comicReaderPageColors`, the canvas as
  `UnifiedReaderTheme.kt:633` picks it, and `AppReaderThumbnail`). `FeatureReaderComics` now depends on `YabaiUI`.
  The mappings are in Decisions (2026-12-09, slice 50).
- Tests: the 30 Android instrumentation tests of the module (slice 14 had not ported them) run as Mac tests over the
  owners and the gesture machines: 28 adapted, 2 kept by name as disabled (live Metal pixels during a held curl; a
  real activity stop), each with a separate added test of its non-native part. 20 added, 7 regression tests from the
  fix round. `FeatureReaderComicsTests` 206. Full `kit-test.sh` (outside the sandbox, after the fix round): 1,342 registered, all executable pass, nine skipped (two new, the disabled ports above), no warnings; the Metal tests ran.
  `FeatureReaderComics` builds for the iOS 26 simulator with no warnings.
- Review `ios/reviews/reader-comics-screens.md` (second Codex session): five P2, one P3, each reproduced by a
  scratch test: an empty opening recorded a journal session; settling a curl cancelled a second held curl; a
  metadata-only update cancelled a held curl; the scroll-end rule read the cumulative overscroll, not the event's
  delta; three instrumentation ports had lost their visible-spread assertion; the dock's strip took the page
  surface's spreads instead of planning its own (Kotlin pairs pages in a wide strip even in portrait). One Codex fix
  round fixed all six, each regression seen failing first (`reader-comics-screens-swift.md`, "Fix round 1").
- Not exercised yet (phone): the pager's and the curl's feel, the left-edge Back swipe against page swipes, pinch
  against the pager, Dynamic Island clearance and rotation, the scroll-mode restore landing after images load, the
  scroll-end pull (iOS rubber-banding damps the overscroll, so 24 points in one update may be harder to reach than
  24 px on Android), the 512 MiB cache budget with real pages. No real page source exists before lines 25, 26, 36.
- Lane A's slice 15 landed on `ios-port` during the slice; merged in (the plan and `Package.swift` conflicted, both
  sides kept), full suite rerun: 1,471 registered, all executable pass, nine skipped. A clean rebuild shows three
  warnings in `DataGrimmoryTests` (an unneeded `await` in `GrimmoryJournalSyncSupportTest.swift:518`, unneeded
  `try`s in `GrimmoryMagicShelfRulesTest.swift:102,129`), older than this slice and outside it; for a lane A session.
- Next in lane B: 51 (`FeatureReaderPDF`), which needs 49, done.

**2026-12-09, slice 15 (lane A, branch `claude/ios-slice-lane-a-199b16`, Opus): `FeatureLibrary` logic part 1, done**

- New target `FeatureLibrary` (depends on `CoreModel`, `CoreCommon`, `CoreDatabase`, `YabaiUI` for `appCount`, and
  GRDB for the tag-choice observation; nothing from `FeatureReaderPreferences` yet): 26 Swift files. Whole files:
  `LibrarySupport` (not `LibraryViewMode.gridCells`), `LibraryBrowseItems`, `LibraryPageSort`,
  `LibraryBrowseStateCoordinator`, `LibraryBrowsePreferencesStore` and `…Codec`, `LibraryPageRangePreferences`,
  `LibraryGridConfiguration`, the five filter model files, `LibraryPageRangeModel`, `LibraryGridHeading`, and in
  `tags/` the choice store, the sorting context (not its composition local) and the tags page model. The logic parts of
  `LibraryProgress`, `LibraryCoverImageRequests` (the variant enum only), `LibrarySearchResults`,
  `LibraryNavigationControls`, `LibraryEmptyState`, `LibraryFilterFacetPage` (`libraryFacetPageLetterIndex`) and
  `LibraryFilterOverviewSections` (`libraryFilterSeriesLine`). How the store, the geometry and the numbers map is in
  Decisions (2026-12-09, slice 15).
- `CoreCommon` grew, additively: an `int` preference value (`PreferenceValue.int(Int32)`, stored as an `"int"`
  entry) and, on `StartupPreferences`, `getInt`, `getBoolean` and a batched `commit(StartupPreferencesEdit)`. Every
  startup writer takes one lock and a batch merges key by key. The two test fakes that conform were extended.
  `CoreModel.kotlinInt(Double)` became public (visibility only).
- Tests: all 106 Kotlin tests of the 21 test files of part 1 faithful (the brief said 101; its per-file numbers add
  up to 106), 18 added; `FeatureLibraryTests` 124, all run. `CoreCommonTests` 14 (5 added). Full `kit-test.sh`
  (outside the sandbox): 1,265 registered, all executable pass, 11 skipped (none new), no warnings. `FeatureLibrary`
  builds for the iOS 26 simulator. **No Kotlin fixtures** (Android module, no SDK).
- Review `ios/reviews/feature-library-1.md` (second Codex session): one P2, reproduced by its scratch test: a batched
  startup commit read and replaced the whole UserDefaults domain, so a string write made beside it could be lost.
  Fixed by Claude directly (all three writers under one lock, per-key merge) with a regression test over both string
  writers. Claude also ported the two helpers the brief had missed (above), so their two Kotlin tests run. No Codex
  fix round. Claude spot-checked the codec's key names and Base64 against the Kotlin.
- The first coder run stopped after 13 minutes when Claude was closed overnight; a second run continued from the
  files on disk.
- Lane B's slice 14 landed on `ios-port` during the slice; merged in (the plan and `Package.swift` conflicted, both
  sides kept), full suite rerun: 1,414 registered, all executable pass, no warnings.
- Next in lane A: line 16 (`FeatureLibrary` logic part 2), whose exact file list is now in the queue.

**2026-12-09, slice 14 (lane B, branch `claude/heuristic-heyrovsky-4d2de1`, Opus): `FeatureReaderComics` logic, done**

- New target `FeatureReaderComics` (depends on `CoreModel`, `CoreCommon`, `FeatureReaderPreferences`,
  `FeatureReaderCore`, and `DataRepository` for `AsyncMutex` only, as the plan allows; not `YabaiUI`): 37 Swift
  files. Whole files: the 25 Kotlin files with no `@Composable` (spread planning, curl sheet geometry, pager and
  terminal-swipe gestures, tap actions, the composite cache, decoders, rasterizer, stitched-spread detection, the
  reader state with its protocols and saver, the session adapter and codec, the preview store, launch, restore,
  completion, title, page numbers, prefetch window, trace). The logic parts of 12 Compose files (the spread types
  and builders of `ComicsReaderSpreadLayout`, `ComicPageViewportState`, the spread-plan state and retry rules, the
  continuous-strip position, the end-navigation rule, the labels of the chrome and the settings sheet, the preview
  strip's and Pages panel's plain functions, the curl preparation timeout). How bitmaps, decoding, the memory budget
  and the raster map is in Decisions (2026-12-09, slice 14). `readerFloatOrNull` in `FeatureReaderCore` became
  public (visibility only).
- Left for line 50: every composable, and four files with no logic part (`ComicsPagedReaderSurface`,
  `ComicsReaderFactory`, `ContinuousComicPageItem`, `RememberComicsReaderState`); the coder's report
  (`ios/reviews/reader-comics-logic-swift.md`, section 2) has the table of every declaration. Line 50 also keeps the
  curl cache's owner and its clearing lifecycle (the key holds no item identity, as in Kotlin) and must call the
  three trace names as static signposts.
- Tests: the module has 130 Kotlin tests (not 135, as the queue's brief said): all ported, 128 faithful, 2 adapted
  (two adapter tests check eventually; Decisions); 19 added. `FeatureReaderComicsTests` 149. Full `kit-test.sh`
  after merging lane A's slice 28: 1,285 registered, all pass, no warnings in the new target.
  `FeatureReaderComics` builds for the iOS 26 simulator. **No Kotlin fixtures** (Android module, no SDK).
- Review `ios/reviews/reader-comics-logic.md` (second Codex session): one P2, two P3, each reproduced by a scratch
  test. Fixed by Claude directly (`reader-comics-logic-swift.md`, "Fix round 1"), no Codex fix round: the curl
  composite cache kept a load counter for every key it ever loaded, through pruning and `clear()` (now removed at
  zero; regression test seen failing first); five tests had lost Kotlin's `single()` (now `kotlinSingle`).
- Not exercised yet: real comic pages on the phone (decode speed and memory at the 512 MiB budget), the curl
  composites on screen, signposts in Instruments. They need line 50 and the app target.
- Next in lane B: 50 (`FeatureReaderComics` screens), which needs 14 and 49, both done. Lane A's 26 (remote
  page-source base) now has its need 14 (it also needs 22, done).

**2026-12-09, slice 28 (lane A, branch `claude/silly-murdock-2d3c69`, Opus): `AppCore` source contracts, done**

- New target `AppCore` (depends on `CoreModel`, `DataRepository`, `FeatureSettings`; `CoreCommon` not needed yet):
  five Swift files, one per Kotlin file. Whole: `SourceSyncResults` (the request protocol, progress, the preparation
  and both result enums) and `RemoteCoordinatorSupport` (connect and refresh preparation, the stored-session flag,
  `persistRemoteSession`, both overloads of each). Parts: of `AppViewModelSupport` `withStoredSession`,
  `userFacingMessage` and `associateNotNull` (not the typealiases, line 30; not the three `toStoredSession`, lines
  40 to 42); of `AppProgressSyncNoticeController` only `progressPushWarningMessage` (the rest is lines 30 and 34);
  of `SourceSyncTimes` the store (`rememberSourceSyncTimes`' view half is line 46's). Every Kotlin `internal` is
  `public`, because the server targets are other modules. How the store and the error text map is in Decisions
  (2026-12-09, slice 28).
- Tests: `RemoteCoordinatorSupportTest`'s 16 Kotlin tests all faithful (47 assertions), 28 added; `AppCoreTests` 44.
  Full `kit-test.sh` (outside the sandbox): 1,136 registered, all executable pass, nine skipped (none new), no
  warnings. `AppCore` builds for the iOS 26 simulator. **No Kotlin fixtures** (Android module, no SDK).
- Review `ios/reviews/app-core-source-contracts.md` (second Codex session): no findings; it ran five scratch tests
  (the warning matrix, the 24 combinations of `persistRemoteSession`, the error fallbacks, the sync-time flow). No
  fix round. Claude spot-checked the connect preparation, the persistence and the store against the Kotlin.
- Next in lane A: line 24 (`FeatureDownloads` logic) waits for line 16 (lane B); line 26 (remote page-source base)
  waits for line 14 (lane B). Lane A has no eligible line until one of them lands.

**2026-12-08, slice 19 (lane A, branch `claude/suspicious-cray-63fbc7`, Opus): `FeatureSettings` logic, done**

- New target `FeatureSettings` (depends on `CoreModel`, `CoreCommon`, `YabaiUI` for `AppStatusTone`,
  `FeatureReaderPreferences`; the ported code uses nothing from `FeatureNavigation` or `FeatureTranslation`, so they
  are not dependencies yet): 24 Swift files. Whole files: `ThemeMode`, `SettingsPreferencesStore`,
  `SettingsStateCoordinator`, `SettingsFormatting`, `SourceSettingsEntry`, `SourceStartModel`, `CoverPreloadUiState`,
  `SyncProgressFill`, `direction/` and `mode/`. The logic parts of twelve Compose files: `SettingsPage` (key, title,
  `fromKey`, parent; the saver is key plus `fromKey`), the form and action state, the sync-status values, labels and
  rows, the notice parsers, `themeTileGroups`, the reading-defaults rows, the hub summaries, the failed-covers lines,
  the server status and account lines, `SourceStartMode` and the choice blurbs, the six default URLs, and
  `resolveSettingsAdaptiveLayout`. How the theme, the store and the dates map is in Decisions (2026-12-08, slice 19).
- Left for line 60: every composable, `SettingsTagsPage` (holds a composable), loading the bundled
  `THIRD_PARTY_NOTICES.md` (the parser is here), the phone's appearance wiring of `system`, and the tokens of
  Terminal 95, Crimson Court and VHS Night (the design-system gap; `ThemeMode` already has the three). Line 46 keeps
  the sync-settings projection from `UnifiedReaderScaffold.kt`. `settingsUsesSidePane` is not ported.
- Tests: of the module's 52 Kotlin tests, 49 ported faithfully and 3 kept by name as disabled (the legacy migration;
  the two side-pane cases); 22 added. `FeatureSettingsTests` 74. Full `kit-test.sh` (outside the sandbox): 1,060
  registered, all executable pass, no warnings; after merging lane B's slice 49, 1,092, all pass. `FeatureSettings` builds for the iOS 26 simulator. **No Kotlin
  fixtures** (Android module, no SDK).
- Review `ios/reviews/feature-settings.md` (second Codex session): no findings; it compared every `ThemeMode` entry
  against a table taken from the Kotlin and ran seven scratch tests (store retry and cancellation, a cancel-storm for
  the lock trap, daylight saving and leap day). No fix round. Claude spot-checked the store, the date rule and the
  gone-row grouping against the Kotlin.
- Next in lane A: line 28 (`AppCore` source contracts), whose needs 19 and 22 are now done.

**2026-12-08, slice 49 (lane B, branch `claude/ios-slice-lane-b-a1b2f4`, Opus): `FeatureReaderCore` and `FeatureNavigation` screens, done**

- `FeatureReaderCore` gains the reader's views: `ReaderChrome` (top bar, dock, bar button, panel slot, frame, panel,
  `ReaderChromeDefaults`), `ReaderOverlayTokens`, `ReaderPanelFooter`, `ReaderFactorySupport`,
  `ReaderSessionLifecycle`, `ReaderZoomGestures`, `ReaderOpeningLayer`, the view halves of the six mixed files
  (`…+Views.swift`), a native touch source (`ReaderTouchSource`) and a `CADisplayLink` frame clock; in `Curl/` the
  shader, surface, drag gesture and drag session. `FeatureNavigation` gains `SourceNavigationFrame` (over
  `AppTabBar`), `SourceNavigationMenu` (the drawer's sources as the Library tab's source button and menu, with
  `navigationIcon()`) and `SourceOrderSettingsGroup`. `YabaiUI` gains `ReaderPageColors`, `AppReaderProgressTrack`
  (with `AppMovingLine`), a public `coverShadow`, and two optional `AppFloatingPanel` parameters (`windowHeight`,
  `showsScrim`; defaults unchanged). Both feature targets now depend on `YabaiUI`, as their Android modules do.
  How the frame, gestures, curl and leaving map is in Decisions (2026-12-08, slice 49).
- Not ported, by decision: the rail, the drawer's layout, the settings badge (it only carried the updater's version),
  `AndroidContextExt.kt`.
- Tests: `ReaderChromeDefaultsTest` (1) and `PageCurlDragSessionTest` (5) ported faithfully; the disabled API 33
  shader gate is now the Metal gate. All 52 Kotlin tests of `feature:reader-core` and the 13 of `feature:navigation`
  run in Swift. 26 added, among them a Metal test that compiles the shader and checks rendered pixels (it runs only
  outside Codex's sandbox, which has no GPU). Full `kit-test.sh` after merging lane A's slice 18: 1,018 registered,
  1,014 pass, 4 skipped (none new), no warnings in the changed targets. `FeatureReaderCore` and `FeatureNavigation`
  build for the iOS 26 simulator with `swift build` and with `xcodebuild` (the plan's check for the shader).
- Review `ios/reviews/reader-core-screens.md` (second Codex session): one P2, reproduced by its scratch render: a
  reader panel stayed glass when the reader turns glass off (the bars did not). Claude found one more: the shader
  read the turn's geometry as texture pixels, so frames rendered at the screen's scale (3× on the iPhone) would curl
  in the wrong place. Both fixed by Claude directly, each with a regression test seen failing first. No Codex fix
  round. The reviewer's own AGSL-worked pixel test could not run in its sandbox (no GPU) and was deleted with its
  scratch file; Claude's Metal runs cover the flat, outside and roll cases at 1× and 3×.
- Not checked, needs the phone (no app target yet): status bar and home indicator, the edge swipe against page
  swipes, the content swipe switched off, touch arbitration, pinch and fling feel, display-link pacing, rotation.
- Next in lane B: 14 (`FeatureReaderComics` logic), which needs 13, done.

**2026-12-08, slice 18 (lane A, branch `claude/brave-jang-d74b37`, Opus): `FeatureTranslation` logic, done**

- New target `FeatureTranslation` (depends on `CoreModel`, `CoreCommon`, `CoreNetwork`): the ten non-Compose files
  of `feature:translation`, one Swift file each, with `MlKitTranslationEngine` replaced by `AppleTranslationEngine`
  (Apple's Translation framework). How the engine, the scope, the preferences and the DeepL key map is in Decisions
  (2026-12-08, four rows). `CoreModel.rootUpper` became public (visibility only), for DeepL's language codes.
- Not in this slice: the five Compose files (line 57), `LocalTranslationService`, and `TranslationService.create`
  (wiring, line 45). Line 57 also owns the SwiftUI `TranslationModelPreparer` (`.translationTask` plus
  `prepareTranslation()`), the "remove a language" row (iOS has no API; point to Settings) and the phone's wording
  for the three "tablet" strings in `TranslationCopy` (kept verbatim). Line 45 passes the Keychain session storage as
  `DeepLSecretStorage` (a one-line conformance), a `UserDefaultsPreferencesDataStore(suiteName: "translation")` and
  an internet-timeout `URLSession`.
- Tests: `FeatureTranslationTests` 69: the 31 Kotlin tests all faithful (one weakened assertion restored in the fix
  round), 38 added. Full `kit-test.sh` (outside the sandbox): 125 + 69 + 35 + 17 + 33 + 163 + 100 + 99 + 41 + 151 + 61 + 9
  = 903 before merging lane B's slice 13; after the merge and the deadlock fix below, 125 + 69 + 35 + 81 + 17 + 33 +
  163 + 100 + 99 + 41 + 153 + 61 + 9 = 986, all pass, no warnings in the new target. Built for the iOS 26 simulator by
  Claude (`FeatureTranslation`, and `CoreModel`, `CoreCommon`, `DataRepository` after the fix): clean.
- **No Kotlin fixtures**: `feature:translation` is an Android module and there is no Android SDK on this Mac. The
  review compared `Locale.forLanguageTag`, the language names and `normalize` against a local OpenJDK 21 instead.
- Review `ios/reviews/feature-translation.md` (second Codex session): 2 P2, 1 P3, all fixed in the one fix round
  (`ios/reviews/feature-translation-swift.md`, "Fix round 1"; each regression seen failing first): back-to-back
  card actions (`swap(); swap()`, `pickTo` then `swap`, `follow` back) read the previous pair, because the
  collector's first pass ran later instead of synchronously as on `Main.immediate`; `normalize` skipped Java's tag
  parser (`zh-yue` is `yue`, `no-bok` is `nb`, not `zh` and `no`); the pro-key test lost its one-request check. Plus
  one from Claude: the first brief wrongly asked DeepL to check the status before reading the body (Kotlin's calls
  are buffered), so the coder wrote a URLSession delegate; now `session.data(for:)`. Not re-reviewed; Claude read the
  session fix, ran the tests and the iOS build.
- **A deadlock in the shared flow helpers, found and fixed by Claude** (after merging lane B's slice 13, one full run
  hung; a stack sample showed it). `AsyncThrowingStream` runs `onTermination` under its own lock, and
  `CurrentValueFlow.update` yields under the flow's lock while its `onTermination` took the flow's lock: a collector
  cancelled during an update deadlocks both threads. `TranslationSession` cancels its collector on every action, so
  the app would have hung too. The same pattern was in `RepositoryStateFlow` (`DataRepository`) and
  `UserDefaultsPreferencesDataStore` (`CoreCommon`); all three fixed the same way (Decisions). Regression test
  `CurrentValueFlowCancellationTest` in `CoreModelTests`: it hung on the old code (sampled, same stack) and passes
  now; the translation and flow suites then ran six times in a row without a hang. Not reviewed by Codex.
- Not exercised anywhere yet: the real Translation framework (availability, installed sessions, the download
  prompt), the real Keychain and live DeepL. They need the app target (lines 45, 57) and the phone.
- `ios/AGENTS.md` gains two known traps (the `Main.immediate` first pass; `onTermination` under the stream lock) and `ios/parity/readers.md` §6 an iOS note.
- Next in lane A: line 19 (`FeatureSettings` logic), whose needs 12 and 18 are now done.

**2026-12-08, slice 13 (lane B, branch `claude/vibrant-snyder-969bd9`, Opus): `FeatureReaderCore` logic, done**

- New target `FeatureReaderCore` (depends on `CoreModel`, `CoreCommon`, `FeatureReaderPreferences`; not `YabaiUI`):
  17 files. Whole files: `ReaderActiveSessionTracker`, `ReaderOpenMode`, `ReaderSessionCodec`, `ReaderSessionStore`,
  `ReaderTapSide`, `ReaderWorkCoordinator`, `ReaderZoomViewportState` (with its animations), and in `Curl/`
  `PageCurlMath`, `PageCurlTurn`, `PageTurnStyle`. The logic parts of `ReaderDocument` (the loader as an `async`
  function), `ReaderOpening` (`ReaderOpeningState` without `colors`), `ReaderPageNumbers`, `ReaderDockProgress`,
  `ReaderHost` (`ReaderChrome`, `ReaderNavigationActions`) and `ImmersiveReaderOverlay` (`ReaderOverlayState` and its
  saved form). `ReaderGeometry.swift` holds the Float `ReaderOffset`, `ReaderSize`, `ReaderIntSize`, `ReaderIntRect`.
  How the scope, frames, fling, sleep and errors map is in Decisions (2026-12-08, slice 13).
- Left for line 49 (listed in `ios/reviews/reader-core-logic-swift.md`): every composable, `ReaderChrome.kt` with
  `ReaderChromeDefaults` and its test, `ReaderOverlayTokens`, `ReaderPanelFooter`, `ReaderFactorySupport`,
  `ReaderSessionLifecycle`, `ReaderZoomGestures`, `ReaderOpeningLayer`, `ReaderDockDefaults`, `ReaderScreenFactory`,
  `ReaderOpeningState.colors`, a display-link `ReaderFrameClock`, the conversion of a page colour to the plain
  `ReaderColor` of `ReaderPageNumberStyle`, and in `curl/` the shader, surface, drag gesture and drag session (with
  the 5 tests of `PageCurlDragSessionTest`). `AndroidContextExt.kt` has no counterpart.
- Tests: of the module's 52 Kotlin tests, 45 ported, all faithful (the review compared each case); 6 left for line 49
  and 1 (the API 33 shader gate in `PageCurlMathTest`) kept by name as disabled, its function being in the surface.
  35 added. Full `kit-test.sh`: 915 registered, 910 pass, 5 disabled (4 from before), no warnings.
  `FeatureReaderCore` builds for the iOS 26 simulator. **No Kotlin fixtures** (Android module, no SDK).
- Review `ios/reviews/reader-core-logic.md` (second Codex session): one P2, reproduced by the reviewer against a JVM:
  chapter starts were rounded from the Float's shortest string, where Java's `%.4f` rounds the promoted Double
  (`0.99995f` saves `0.9999` in Kotlin, `1.0000` in Swift). The brief's hint had said the wrong thing. Fixed by Claude
  directly (one line, `Double(value)`), the added test's expected values corrected from the reviewer's JVM probe. No
  Codex fix round.
- Two Kotlin behaviours ported as they are and raised as Open questions (possible Android bugs): the zoom fling
  cancels itself on its first frame, and the journal tracker records the new page as the session's start page.
- Next in lane B: 49 (`FeatureReaderCore` and `FeatureNavigation` screens), which needs 13 and 48, both done.

**2026-12-08, slice 12 (lane B, branch `claude/festive-khorana-b163b7`, Opus): `CoreCommon`, `FeatureReaderPreferences`, `FeatureNavigation` logic, done**

- Three new targets. `CoreCommon` (depends on `CoreModel`): `TaskScope` (the application scope: caller-owned,
  tracks its tasks, `cancel()` reaches running and later launches), `AppStartupTasks` (`AppStartupInitializer.kt:11-13`
  only), and two new files with no Kotlin counterpart: `PreferencesDataStore` (the `DataStore<Preferences>`
  counterpart: a `ModelFlow` of snapshots that can fail with `PreferencesIOError`, and `edit`;
  `UserDefaultsPreferencesDataStore` keeps one suite per Kotlin DataStore name, entries in order, edits serialized)
  and `StartupPreferences` (the `SharedPreferences` counterpart, commit and apply). `FeatureReaderPreferences`: all
  11 Kotlin files, one Swift file each; the `DataStore…Store` classes are `UserDefaults…Store` over
  `PreferencesDataStore` with the same retry-on-IO-error and hydration. `FeatureNavigation`: the preferences store
  (with its two layers, store plus synchronous startup snapshot), the state coordinator, the sources helpers and
  `SourceNavigationDestination`; the screens, the rail and `navigationIcon()` are line 49.
- `CurrentValueFlow` moved unchanged from `DataRepository/SourceSessionContracts.swift` to `CoreModel` (Decisions),
  so the feature targets can use it; the `DataRepository` diff is only the removal.
- Tests: the 35 Kotlin tests all ported, all faithful (the review compared each case); 28 added (`CoreCommonTests` 9,
  `FeatureReaderPreferencesTests` 35, `FeatureNavigationTests` 17, 2 `CurrentValueFlow` tests in `CoreModelTests`).
  Full `kit-test.sh`: 804 pass, no warnings; after merging lane A's slice 23, 834 pass. `FeatureReaderPreferences` and `FeatureNavigation` build for the iOS 26
  simulator. **No Kotlin fixtures**: both feature modules are Android modules and this Mac has no Android SDK.
- Review `ios/reviews/reader-preferences-navigation.md` (second Codex session): one P2, reproduced by its scratch
  test: `TaskScope.cancel()` cancelled the tasks under its mutex, so a cancellation handler that launches on the
  same scope deadlocked and crashed the process. Fixed by Claude directly (a three-line change, cheaper than a Codex
  round): the handles are copied under the lock and cancelled after it; the reviewer's case is now a regression
  test, seen crashing the target before the fix. New known trap in `ios/AGENTS.md`.
- Open, lane B's: `YabaiUITests` `PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance` (slice 48) failed once
  in the first full run and passed 3 of 3 alone and in the next full run. It waits a fixed 400 ms for an animation,
  so it is timing-flaky under load. Not touched here (outside the slice).
- Next in lane B: 13 (`FeatureReaderCore` logic), which needs 12.

**2026-12-08, slice 23 (lane A, branch `claude/ios-slice-lane-a-088115`, Opus): `DataRepository`, catalog repositories, done**

- `ios/YabaiKit/Sources/DataRepository/` gains three files for `RemoteCatalogRepositories.kt` (585 lines):
  `RemoteCatalogRepositories.swift` (the eight contracts, `DatabaseRemoteCatalogRepository` for Kotlin's
  `RoomRemoteCatalogRepository`, `CompositeCatalogRepository`), `RemoteCatalogPaging.swift` (`LibraryGridPager`,
  `LibraryGridPagingConfig`, `LibraryGridRootsPaging` and its mapped source) and `RemoteCatalogStore.swift` (the DAO
  calls as a protocol, `RemoteCatalogDao` conforming). `RepositoryStateFlow` became a public read-only type. How
  the DAO, the `init` collectors and `Pager` map is in Decisions (2026-12-08, three rows).
- `Package.swift`: `DataRepository` and its tests now declare GRDB, which the paging file imports for
  `AsyncValueObservation`. Added by Claude after the review: the coder's build passed only because SwiftPM
  resolves a transitive module, which Xcode's explicit-module builds may reject.
- Tests: `DataRepositoryTests` 163 (133 before; the 10 Kotlin tests all ported with the same inputs and
  assertions, four of them on the real DAO over an in-memory database because the Kotlin fake inherits the DAO's
  transactions, the 900/300 delete batches pinned by SQL tracing; 20 added, 40 cases). Full `kit-test.sh`
  (outside the sandbox, after merging lane B's slice 48): 125 + 33 + 163 + 100 + 99 + 41 + 149 + 61 = 771, all pass,
  no warnings.
- **No Kotlin fixtures**: `app` needs the Android SDK (as slices 7 and 22).
- Review `ios/reviews/data-repository-catalog.md` (second Codex session): **no findings**. It ran scratch tests
  for all 28 source and sort combinations, 14 cancellation cases over the seven recovery sites, and the
  `combine` and observer lifetimes. No fix round.
- Kotlin quirks kept on purpose (coder's "Questions", in `ios/parity/library.md`): `orderedGridRootIds` orders
  Author and Series by title; filtered queries order Author and Series by title; `getItemsByIds` keeps chunk
  order and can repeat an id across chunks; a failed or cancelled `hydrate` still marks the catalog hydrated and
  never retries.
- Small accepted difference, not worth a round: when `hydrate` is cancelled but a DAO read returns normally,
  Swift publishes nothing (it checks cancellation before publishing); Kotlin would publish that read. The catalog
  is marked hydrated either way and `observeCatalog` fills it.
- Next in lane A: line 18 (`FeatureTranslation` logic), which needs 2, done.

**2026-12-08, slice 48 (lane B, branch `claude/vigorous-galileo-2c8f6b`, Opus): `YabaiUI` kit part 2, done**

- `ios/YabaiKit/Sources/YabaiUI/` gains 20 files, one per Kotlin file: `AppSettingsList`, `AppFormRows`,
  `AppCheckRow`, `AppListRow`, `AppBookRow`, `AppListCover`, `AppCoverStack`, `AppCoverColors` (from
  `core:ui-theme`), `AppTileGrid`, `AppLetterGrid`, `AppLetterStrip`, `AppTimeline`, `AppAnchoredCard`,
  `AppRangeSlider`, `AppReorder`, `AppEmptyState`, `AppSearchPanel`, `AppFloatingPanel`, `AppToast`, `AppSnackbar`;
  the tab pill view joins `AppTabPill.swift`; `KitGalleryPartTwo` shows them all. The kit is now complete except the
  five pieces not ported by decision (rail, drawer item, window size, insets, splash hold).
- Phone forms: `AppFloatingPanel` keeps the Kotlin resolver and its tests, and adds a phone resolver (portrait: a
  bottom sheet up to 70% of the height; landscape: a 360 wide sheet on the physical right edge under the reader's top
  bar). `AppSearchPanel` is whole-screen content with the field at the bottom (no anchored window). `AppListRow`
  takes a native context-menu builder (the phone's long-press menus); without one, a long press calls `onLongClick`
  as in Kotlin. Toast and snackbar message types are plain `Sendable` values for logic targets.
- New edge: `YabaiUI` depends on `CoreModel` (Decisions, 2026-12-08), for the Kotlin string helpers.
- Tests: `YabaiUITests` 125 (70 before): the 20 Kotlin tests of `AppAnchoredCardPlacementTest`,
  `AppFloatingPanelLayoutTest`, `AppReorderTest` and `AppCoverColorsTest` all faithful (the review checked each
  case), 35 added (render, host and state tests; 7 of them fix-round regressions). `kit-test.sh` after merging lane
  A's slice 22: 125 + 33 + 133 + 100 + 99 + 41 + 149 + 61 = 741 pass, no warnings. Built for the iOS 26 simulator by Claude: clean.
- The open lane B item is closed: `coverShadingIsNeutralAndThemeIndependent` was flaky, not theme-dependent. Repeated
  renders of the same theme's spine differ by up to 1 per channel (29 of 30 renders, measured by Claude), so a
  byte-exact comparison failed by chance (4 of 4 under `--filter YabaiUITests`, passing in the full run). The test
  now allows 1 per channel; the review showed it still rejects a theme-coloured spine (difference 42).
- Review `ios/reviews/yabai-ui-kit-2.md` (second Codex session): 2 P2, 5 P3, all reproduced by scratch tests, all
  fixed in the one fix round (`ios/reviews/yabai-ui-kit-2-swift.md`, "Fix round 1", each regression seen failing
  first): a list row's long press offered `onLongClick` as a menu item instead of calling it; a replaced toast's
  action was dropped; tile rows grew to the offered height; disabled settings and form rows faded the selected
  surface and caller controls (now an `appContentColor` environment, the counterpart of `LocalContentColor`); the
  anchored card had no entrance of its own; the floating panel moved by the whole screen instead of a third of its
  height (28 for the edge panel). Not re-reviewed; Claude ran the tests and the iOS build and read the two P2 fixes.
- For the phone (nothing ran on a device or simulator yet): the list row's long press is a high-priority gesture
  over a button, so check it does not delay taps or block scrolling; VoiceOver actions; panel and card motion; the
  range slider's drag (the review could not drive it in a Mac host).
- New open question: the snackbar's action colour (no `inverse-primary` in the system).
- Next in lane B: 12 (`FeatureReaderPreferences`, `FeatureNavigation` logic, `CoreCommon`), which needs nothing.

**2026-12-08, slice 22 (lane A, branch `claude/gracious-kowalevski-ca9b28`, Opus): `DataRepository`, shared server access, done**

- `ios/YabaiKit/Sources/DataRepository/` gains 11 files for survey §11 and §12 and `GrimmoryCacheHelpers.kt:9-65`:
  `SourceSessionContracts`, `KeychainSourceSessionStore` (for `EncryptedSourceSessionStore.kt`),
  `KeychainCredentialStore` (for `EncryptedCredentialStore.kt`), `RemoteAccessSessionSupport`, `TokenRefresh`,
  `RemoteServerAddressFailover`, `ServerBaseUrlValidation`, `AppNetworkConnectivityMonitor`,
  `RemoteSourceConnectivityPolicy`, `RemoteCacheNameHelpers`, and a new `AsyncMutex` (Kotlin's `Mutex`). Kotlin
  `internal` became `public` for the targets above. `DataRepository` now also depends on `CoreNetwork` (the
  failover predicate). How the Android mechanisms map is in Decisions (2026-12-08, four rows).
- Tests: `DataRepositoryTests` 133 (62 from slice 7; the 15 Kotlin tests in scope all ported, three of them adapted
  from SharedPreferences and the cipher to a fake Keychain storage; 46 added; 10 fix-round regressions). One real
  Keychain test runs only with `YABAI_KEYCHAIN_TESTS=1`; Claude ran it outside the sandbox and it passes. Full
  `kit-test.sh` (outside the sandbox): 70 + 33 + 133 + 100 + 99 + 41 + 149 + 61, all pass except lane B's render
  test (next point). No warnings in `DataRepository`.
- **No Kotlin fixtures**: these files are in `app`, an Android module, and this Mac has no Android SDK (as slice 7).
  Parity rests on the ported tests, the added ones and the review.
- Review `ios/reviews/data-repository-access.md` (second Codex session): one P1, two P2, each reproduced by a
  scratch test; all fixed in the one fix round (`ios/reviews/data-repository-access-swift.md`, "Fix round 1",
  fresh Codex session), each with a regression test shown to fail on the old code. P1: URLSession reports a
  cancelled task as `URLError(.cancelled)`, not `CancellationError`, so a cancelled early renewal fell back to the
  old token and still ran the request; now every catch in the slice that falls back or records a failure checks
  the task's cancellation first (new known trap in `ios/AGENTS.md`). P2: `URLComponents` repairs raw `[` `]` that
  `java.net.URI` rejects, so the Kotlin's parse-failure fallback never ran; P2: `192.168.1.256` passed validation.
  Also fixed: the real Keychain test's `kSecAttrAccessible` check runs on iOS only (Decisions). Not re-reviewed;
  Claude ran all tests and read the fixes.
- Lane B's `FixRoundOneRenderTest.coverShadingIsNeutralAndThemeIndependent` still fails outside the sandbox, but
  **passed inside Codex's sandbox** in all three Codex runs of this slice: it depends on the environment, not on
  the code. For lane B.
- Next in lane A: line 23 (`DataRepository`, catalog repositories), which needs 4 and 7, both done.

**2026-12-08, slice 7 (lane A, branch `claude/interesting-ramanujan-5bf0d9`, Opus): `DataRepository`, done**

- `ios/YabaiKit/Sources/DataRepository/` ports all 14 Kotlin files of `data:repository` (one Swift file each; the
  two Kotlin packages are one Swift module). Dependencies exactly as the Android module: `CoreModel`, `CoreDatabase`,
  `DataStump`. Only `CoreModel.textLess` became `public`. Nothing from `app` yet: that is lines 22 and 23.
- `DataRepositoryTests` has 62 tests: the 31 Kotlin tests all ported (28 with identical assertions; 3 cancellation
  tests check the thrown type instead of Kotlin's `"cancelled"` message, which Swift's `CancellationError` has no
  room for), 31 added (result order under out-of-order completion, the concurrency bound of 3 and 6, progress
  counts, sibling and parent cancellation, insertion order, the protocol defaults). Merged with lane B,
  `kit-test.sh`: 70 + 33 + 62 + 100 + 99 + 41 + 149 + 61; all pass except one lane B test (next point).
- **No Kotlin fixtures**: `data:repository` is an Android library module and this Mac has no Android SDK, so, as
  for `CoreDatabase`, parity rests on the ported tests and the review's line-by-line comparison.
- Review `ios/reviews/data-repository.md` (second Codex session): one P2, one P3, both fixed in the one fix round
  (`ios/reviews/data-repository-swift.md`, "Fix round 1"; a fresh Codex session, resume refused as in Decisions).
  P2: a Swift task group drains normally after its parent is cancelled, so a cancelled catalog fetch whose last
  detail requests returned normally gave back a full catalog; Kotlin's `coroutineScope` throws. Now the bounded
  fetch, the empty-series path and the Stump fetch after its cache recovery check cancellation before returning;
  five regression tests failed on the old code. P3: the ported Stump test's fake returned series for any library
  ID; restored to the Kotlin's keyed lookup. Not re-reviewed; Claude ran the tests and read the fix.
- **Open, lane B's:** `YabaiUITests` `FixRoundOneRenderTest.coverShadingIsNeutralAndThemeIndependent` fails
  deterministically on this Mac (the Graphite spine bytes differ from Paper and Sepia, line 139), also on a clean
  checkout of `ios-port` at `f52addbb`, so it came in with slice 47, not this slice. Slice 47 reported it passing;
  perhaps it depends on the Mac's appearance or display. For lane B's next session. **Closed by slice 48**: render
  dithering of 1 per channel, not the theme; the test now allows it.
- Next in lane A: line 22 (`DataRepository`, shared server access), which needs 2 and 7, both done.

**2026-12-08, line 10 split and slice 47 (lane B, branch `claude/sharp-heisenberg-85ff0f`, Opus): `YabaiUI` kit part 1, done**

- Line 10 is split into lines 47 to 60 (queue): two kit slices (the Android kit is 7,616 lines, about 7,170 of them
  ported), the reader frame with the page curl, comics, PDF, EPUB logic (the Readium yes-gate) and screens, three
  library lines, downloads with translation, journal, lists, settings with first launch. Lane B's order places each
  screen line after its feature's logic line; lines 45 and 46 now name their needs.
- Slice 47: `ios/YabaiKit/Sources/YabaiUI/` gains 33 files for 28 kit and 4 theme Kotlin files (one Swift file
  each), `AppTabBar` (the system `TabView` with a search-role tab, four tabs, minimise on scroll), `KitGallery`, an
  SVG path parser, the icons generated by the new `ios/scripts/gen-icons.py` (60 Android drawables, 61 names), and
  Manrope registered from `Resources/`. Not ported: rail, drawer item, window size, insets, splash hold. How the kit
  meets the system's controls is in Decisions (2026-12-08).
- Tests: `YabaiUITests` 70 (5 old token tests; 9 Kotlin behaviour tests faithful; the 3 rule tests as Swift source
  scans over the drawing targets and `ios/Yabai`, each shown to fail on a planted violation; added: icon parser,
  rendered line heights for all 23 styles, `appCount`, render sizes and colours). 8 icon-script Python tests.
  `kit-test.sh` after merging lane A's slices 5 and 6: 70 + 33 + 100 + 99 + 41 + 149 + 61 = 553 pass, no warnings
  in `YabaiUI` (three unneeded `try`/`await` warnings in `DataGrimmoryTests`, lane A's). Built for the iOS 26 simulator by Claude (Decisions):
  clean. No app target yet, so nothing ran on a simulator or the phone.
- Review `ios/reviews/yabai-ui-kit-1.md` (second Codex session): 9 findings, all reproduced by scratch tests; all
  fixed in the one fix round (`ios/reviews/yabai-ui-kit-1-swift.md`, "Fix round 1", each with a test shown to fail
  on the old code): line heights (body text was 25 between lines, not 20; now the iOS 26 exact line height), the
  centred row with several actions, the RTL slider, caller colours on buttons and the panel header, the rule scope,
  the progress ring size, neutral cover shading, SemiBold dialog actions, compact arc flags. Not re-reviewed; Claude
  ran the tests and the iOS build and read the line-height, colour and rule-scope fixes.
- New open questions: Manrope's licence text is missing from the repository; five palette roles are missing from the
  system; the deferred model comparison. The three missing themes stay open; the kit takes its theme list only from
  the generated tokens, so adding them later is a regeneration.
- Next in lane B: 48 (`YabaiUI` kit part 2).

**2026-12-08, slice 6 (lane A, branch `claude/ios-slice-lane-a-19d6ec`, Opus): `DataStump`, done**

- `ios/YabaiKit/Sources/DataStump/` ports all three Kotlin files of `data:stump` (one Swift file each).
  `DataStumpTests` has 33 tests: the 12 Kotlin tests all ported faithfully (the review checked inputs and
  assertions), 4 fixture consumers, 17 added platform, transport and concurrency tests. `kit-test.sh`: 5 + 33 + 100
  + 99 + 41 + 149 + 61 pass.
- Parity is proven by Kotlin fixtures: the writer
  `data/stump/src/test/kotlin/com/example/unifiedreader/data/stump/IosFixtureWriterTest.kt` writes 610 cases over
  27 functions to `ios/YabaiKit/Tests/DataStumpTests/Fixtures/` (`dtos`, `progress`, `graphql`, `requests`; 472 KB),
  byte-identical across two runs. New over the earlier writers: `requests.json` drives every `KtorStumpApi` method
  through a small fake Ktor engine written inside the test file (the module has no mock engine on its test
  classpath), so the GraphQL query text, variables, URLs for six base-URL shapes and headers are compared byte for
  byte in Swift; and Kotlin `JsonNull` is tagged apart from `null`. `:data:stump:test` (12 + 4) and
  `:data:stump:detekt` pass.
- Review `ios/reviews/data-stump.md`: one P3, fixed by Claude directly (`ios/reviews/data-stump-swift.md`, "Fix
  round 1"): a non-2xx response with a blank body takes Ktor's status description, and the Swift table lacked
  300–308 and 425, read from Ktor 3.0.3's `HttpStatusCode`. The review ran 28 deliberate wrong-value probes, one per
  fixture function group, and all failed as they should; it also showed the fixture adapter that turns Swift
  `DecodingError`s into kotlinx wording cannot read the expected output.
- Open, not this slice's: `DataKavita` and `DataGrimmory` have the same status table with the same gap (300–308,
  425). The three copies should become one helper in `CoreNetwork`; do it when one of them is next touched.
- Review clarification, nothing to change: header-first 401 rejection holds for the streamed `downloadMediaFile`.
  Buffered calls read their whole body before the status check in Kotlin too (Ktor saves the body first), so a
  401 whose body fails mid-transfer gives a network error on both sides.
- Kotlin quirks kept on purpose (coder's "Questions"): a percentage of `1` means 1% unless on the final page;
  active progress uses the passed `pageCount`, not the DTO's `pages`; a completion with an equal or missing
  timestamp beats active progress; EPUB and PDF media map to no catalog entry; a GraphQL auth error with a blank
  message is not counted.
- Next in lane A: slice 7 (`DataRepository`), which needs 4 and 6, both done.

**2026-12-08, slice 5 (lane A, branch `claude/ios-slice-lane-a-ac14d8`, Opus): `DataGrimmory`, done**

- `ios/YabaiKit/Sources/DataGrimmory/` ports all eleven Kotlin files of `data:grimmory` (one Swift file each).
  `DataGrimmoryTests` has 99 tests: the 73 Kotlin tests all ported faithfully (the review checked inputs and
  assertions), 5 fixture consumers, 21 added platform, transport and journal-concurrency tests. Merged with lane B's
  `CoreDatabase`, `kit-test.sh`: 5 + 100 + 99 + 41 + 149 + 61 pass.
- Parity of the pure mapping is proven by Kotlin fixtures: the writer
  `data/grimmory/src/test/kotlin/com/example/unifiedreader/data/grimmory/IosFixtureWriterTest.kt` writes 673 cases
  over 31 functions to `ios/YabaiKit/Tests/DataGrimmoryTests/Fixtures/` (`dtos`, `progress`, `rules`, `journal`,
  `requests`; 418 KB), byte-identical across two runs; all pass in Swift. The reviewer checked a wrong value fails
  for every one of the 31 keys. Generate with `:data:grimmory:test --tests '*IosFixtureWriterTest*'`;
  `:data:grimmory:test` (73 + 5) and `:data:grimmory:detekt` pass.
- Writer limit: it writes Kotlin `null` and `JsonNull` both as JSON null, so the one request case that needs an
  explicit `dateFinished: null` (`clear-finished`) is told apart by its case name in the Swift consumer. Make the
  writer tag `JsonNull` when it is next touched.
- Review `ios/reviews/data-grimmory.md`: no findings. Claude found one by measuring instead: every JSON call read
  its body through `AsyncBytes` one byte at a time, 0.15 s for a 3 MB catalog (2,000 books) on the Mac against under
  1 ms buffered. Fixed in the one fix round (`ios/reviews/data-grimmory-swift.md`, "Fix round 1"): buffered calls use
  `session.data(for:)` as Ktor buffers them; only `downloadBookContent` streams, as Kotlin's `prepareGet…execute`
  does, with the 401 check before any body. Now a known trap in `ios/AGENTS.md`. Not re-reviewed after the fix;
  Claude ran the tests and read the changed transport.
- Kotlin quirks kept on purpose (coder's "Questions"): login tokens read from the JSON tree turn an explicit `null`
  into the string `"null"`; enrichment counts `complete` as finished but not `done`, the journal the reverse; the
  rating fallback returns the unclamped rating; a published-date `in_between` rule reads only the years.
- Next in lane A: slice 6 (`DataStump`).

**2026-12-08, line 11 (branch `claude/ios-app-split-c5a3a8`, with the user): the `app` split is decided; queue lines 12 to 46 are written**

- Five decisions, all the user's (Decisions, 2026-12-08): the server code of `app` goes to three new targets
  `AppKavita`, `AppGrimmory`, `AppStump` **above** a source-neutral `AppCore`; the shared server-access code goes
  to `DataRepository`; `core:common` becomes a small `CoreCommon`; local files get `DataLocal`; the lanes are
  balanced. The other contract owners follow one rule and are in the table under "The `app` split".
- The survey's 26 slices are replaced by queue lines 12 to 46 (35 lines: 11 for the non-UI parts of the feature
  modules, 21 for the `app` code, 3 for the theme and the app target). Every line needs only lower-numbered lines, so
  the queue has no cycle. "The `app` split" maps each survey section to its line.
- Nothing was built or run: no Swift, no Codex. The owners were checked against the Kotlin imports, not by a
  compiler, so a slice may still find an edge nobody listed; the rule for that case is in "The `app` split".
- Corrected on the way: line 7 (`DataRepository`) needed 3 and 4; `data:repository` depends on `data:stump`, not
  `data:kavita`, so it now needs 4 and 6.
- New open question: the zip and RAR libraries (line 25) need the user's yes, as GRDB did.
- Next: the dispatcher goes on. Lane A: 5, 6, 7, then 22. Lane B: 4, 10, then 12.

**2026-12-08, slice 3 (lane A, branch `claude/ios-slice-lane-a-a68f4a`, Opus): `DataKavita`, done**

- `ios/YabaiKit/Sources/DataKavita/` ports all ten Kotlin files of `data:kavita` (one Swift file each) plus
  `KavitaRequestDeadline.swift` (fix round). `DataKavitaTests` has 100 tests: the 80 Kotlin tests all ported
  faithfully (the review checked inputs and assertions, not only names), 5 fixture consumers, 15 added platform and
  regression tests. `kit-test.sh` after merging lane B's `YabaiUI` tokens: 5 + 100 + 41 + 149 pass.
- Parity of the pure mapping is proven by Kotlin fixtures: the writer
  `data/kavita/src/test/kotlin/com/example/unifiedreader/data/kavita/IosFixtureWriterTest.kt` writes 372 cases over
  40 functions to `ios/YabaiKit/Tests/DataKavitaTests/Fixtures/` (`dtos`, `progress`, `titles`, `session`,
  `requests`; 208 KB), byte-identical across two runs; all pass in Swift, and a changed expected value was checked
  to fail. `requests.json` compares the encoded request bodies byte for byte. Generate as for `CoreNetwork`, with
  `:data:kavita:test --tests '*IosFixtureWriterTest*'`; `:data:kavita:test` and `:data:kavita:detekt` pass.
- The API clients take an injected `URLSession`; tests stub it with a `URLProtocol`. `KtorKavitaApi` is an actor
  (its API key is mutable state). Twelve `CoreModel` helpers became `public` (`textKey`, `textEquals`,
  `rootLower`, `trimmed`, `nonblank`, `regexGroups`, ...); their code is unchanged.
- Review `ios/reviews/data-kavita.md` (2 findings, both fixed in the one fix round, see
  `ios/reviews/data-kavita-swift.md`, "Fix round 1"): a chapter download now throws the unauthorized error on a 401
  before reading the body, and the four reader calls (chapter info 30 s, image and thumbnail 45 s, download 120 s)
  have an overall deadline over the whole call, as Ktor's `requestTimeoutMillis` has, besides the idle interval.
  Not re-reviewed after the fix round; Claude ran the tests and read the deadline code.
- Two Kotlin quirks kept on purpose (coder's "Questions"): an archive title without a backslash keeps its forward-
  slash path (`/comics/Saga 001.cbz` → `/comics/Saga 001`), and a chapter with no ID uses up one of the 50
  supplemental chapter-info requests.
- Next in lane A: slice 5 (`DataGrimmory`).
**2026-12-08, slice 4 (lane B, branch `claude/ios-slice-lane-b-d3802c`): `CoreDatabase`, done**

- GRDB 7.12.1 (MIT, no dependencies of its own) added after the user's yes (Decisions); `Package.resolved` is
  committed, its revision `ba709ef3` checked against the tag. Claude added the dependency and the empty target
  outside the sandbox, so Codex never fetched anything (it builds with `--disable-automatic-resolution`).
- `ios/YabaiKit/Sources/CoreDatabase/` ports all of `core:database` except the migrations: the v37 shape as iOS
  migration `v1` (the 47 `createSql` statements of Room's export, verbatim: 23 tables, 24 indices), the 25
  entity and projection structs as GRDB records, all 11 DAOs (169 methods, 121 `@Query` strings byte-identical),
  `LibraryFilteredGridRootsQuery`, both mapper files on the Swift `CoreModel` types (no `CoreModel` changes), and
  an opener (`UnifiedReaderDatabaseFactory.create(at:)`, a WAL `DatabasePool`; `inMemory()` for tests). Where the
  file lives is left to the app target.
- Room mechanisms by hand: `Flow` is a GRDB `ValueObservation` over whole tables, no deduplication; `PagingSource`
  is `LibraryGridPagingSource`, Room's limit/offset subset only (refresh from no key, keyed append, the keys and
  counts Room reports) plus an `invalidations()` sequence; the caller reloads. Prepend, anchor refresh, jumping and
  Pager/PagingData are not ported: the library UI slice decides what it needs.
- Tests: 61 in `CoreDatabaseTests`, the 48 Kotlin DAO and mapper tests faithful, 13 added (a schema parity test
  against `Fixtures/room-schema-37.json` through `PRAGMA`, NOCASE order, 1,805-element `IN` lists, Bool 0/1, paging
  keys, observation timing, rollback, WAL reopen). The 35 migration tests and 3 Room schema tests are not ported
  (Decisions: no migrations). `kit-test.sh`: 5 + 100 + 41 + 149 + 61 = 356 pass, no warnings.
- Review `ios/reviews/core-database.md` (second Codex session): **no findings**. It extracted the SQL by its own
  script, ran 154 scratch probes (every query against Kotlin's SQL, every insert path, 40-commit observation on a
  queue and a pool) and showed the schema test fails on a wrong affinity, index column and default. No fix round.
  Claude ran the whole package and compared two ports and the `IGNORE` path with the Kotlin.
- Parity is checked by the ported tests and the probes, not by Kotlin fixtures: `core:database` is an Android
  module (Room under Robolectric) and needs the Android SDK, which this Mac lacks.
- Known limit, not a bug today: `DatabaseQuery` expands a list parameter by text replacement of `:name`, so a list
  name that is a prefix of another parameter in the same query would break. No current query has one.
- Next in lane B: slice 10 (`YabaiUI` kit and screens; split it first).

**2026-12-08, slice 9 (lane B, branch `claude/ios-slice-lane-b-4ccd67`): design tokens in Swift, done**

- `ios/scripts/gen-tokens.py` (Python standard library) reads `docs/design/system/project/tokens.json` and writes
  `ios/YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift`: the 8 themes, 33 colours per theme with aliases,
  `at N%` and `rgba()` resolved, the ground pattern as its own type, 20 spacing values, 6 radii, both font families,
  the Manrope face and the 16 text styles, each with its `usage` as a doc comment. It fails on any value form it
  does not know, and `--check` says whether the file is stale. The new target `YabaiUI` holds it plus three small
  hand-written files (`AppRGBA`, its SwiftUI `Color` conversion, the value types); the generated file has no SwiftUI.
- Tests: 5 Swift tests in `YabaiUITests` decode tokens.json themselves and compare every name, order and value; one
  compares a digest of the whole JSON, so **any edit to tokens.json, prose included, fails the iOS tests until the
  generator is rerun**. 15 Python tests cover the generator (`ios/scripts/test-gen-tokens.py`). `kit-test.sh`:
  5 + 41 + 149 pass (3 old skips).
- Review `ios/reviews/design-tokens.md` (second Codex session): no findings. It compared all 264 colours, every
  spacing, radius and text style by its own script, made the generator fail on five malformed inputs, and showed a
  wrong alias is caught even with the digest updated. No fix round.
- Parity with the Kotlin (coder's report `ios/reviews/design-tokens-swift.md`, two claims checked by the reviewer
  and Claude): all 200 base colours (25 by 8 themes) match `UnifiedReaderTheme.kt`. Differences: Kotlin's character
  alphas are 8-bit (89/255 for 0.35), stale fallback values in `UnifiedReaderThemeTokens.kt` that the active theme
  overrides, and the shelf book row (14/12 padding, 12 gap) against `inset` 20 and `grid-gap` 16. Two new open
  questions: three themes missing from the system, and the shelf row.
- Not generated, for line 10: the phone sizes that live only in `usage` prose (`display-title` 32/36,
  `period-title` 26, `section-heading` 18/24) and the font file itself.
- Next in lane B: slice 4 (`CoreDatabase`), which stops for the user's yes on GRDB.

**2026-12-08, slice 8 (lane B, branch `claude/ios-slice-lane-b-091d77`): `AppCore` survey, done; its split waits for a decision**

- The survey is `ios/reviews/app-core-survey.md` (Codex): every one of the 198 main files (29,974 lines) and 93
  test files has a row with its `wc -l` count and a destination; areas; 26 proposed slices (its §11 to §36, with
  exact file sets and sizes); ownership questions; totals that add up. By destination, main lines: `AppCore`
  10,494; the three server targets 5,245 (Kavita 2,385, Grimmory 1,723, Stump 1,137); `DataRepository` 1,884;
  feature targets 7,298 (most in `FeatureReaderComics` 3,430 and `FeatureLists` 2,138); `YabaiUI` 804; the app
  target 3,836; not ported 413.
- The independent review is `ios/reviews/app-core-survey-review.md` (second Codex session). Coverage, line counts,
  slice sizes, totals and a sample of test classifications pass. But the proposed slices, taken as whole Kotlin
  files, form **one dependency cycle (slices 11 to 34 and 36)**: shared session and cipher code sits in the
  Grimmory credential store, server coordinators call app-state and progress-notice helpers, local import and
  the archive engines use each other, library state uses a top-bar type from a screen file, and so on (review
  finding 1 lists each edge with file and line). It also moves two library hosts (181 lines) from the app target
  to `FeatureLibrary` and adds missing needs (queue 7 for progress contracts, `YabaiUI` for `appCount`).
- So the 26 lines were **not** written into the queue: none could run. One line was added instead (11): the
  decision on contract owners, made with the user. Lane B goes on with 9, 4, 10 meanwhile; they do not depend on it.
- Claude checked three review claims against the Kotlin (the cipher in `EncryptedSourceSessionStore`, the top-bar
  state from `LibraryTopBar.kt`, `appCount` in `KavitaSyncSteps`): all true. No Swift was written, so no tests ran.
- Next in lane B: slice 9 (design tokens).

**2026-12-08, slice 2 (branch `claude/ios-slice-eb25dc`, Opus): `CoreNetwork`, done**

- `ios/YabaiKit/Sources/CoreNetwork/` ports all five Kotlin files (one Swift file each); `CoreNetworkTests` has
  41 tests (the 5 Kotlin tests faithful, 1 opt-in 256 MiB benchmark disabled). `kit-test.sh`: 41 + 149 pass.
- Parity of `resolveSameOriginUrl` is proven by Kotlin fixtures: the writer
  `core/network/src/test/kotlin/com/example/unifiedreader/core/network/IosFixtureWriterTest.kt` writes 384 cases
  (8 bases by 48 URLs) to `ios/YabaiKit/Tests/CoreNetworkTests/Fixtures/same-origin-urls.json`, byte-identical
  across two runs; all pass in Swift. Generate as for `CoreModel`, with `:core:network:test` (Homebrew
  `openjdk@21` starts the wrapper; the JetBrains JDK in `~/.gradle/jdks` runs the daemon; no Android SDK).
- The other four files are platform mappings, not fixture-checkable: see the two new Decisions rows (connect
  timeout, JSON numbers), the retry decision table in `NetworkFailureClassification.swift`, and the JSON DTO
  duties in `ios/reviews/core-network-swift.md` (now also a known trap in `ios/AGENTS.md`).
- Review `ios/reviews/core-network.md` (4 findings): `badServerResponse` made retryable and `writeBody` made
  chunked (256 MiB in 0.9 s instead of 19.5 s on the Mac) in the fix round; the other two accepted as deviations.
  Not re-reviewed after the fix round; Claude ran the tests and read the changed code.
- Open for later slices: the reviewer's three extra URL cases (a Kavita cover with `+`/`=` in the key, a Stump
  subpath download, a scoped IPv6 base) matched Kotlin when run by hand but are not in the writer; add them when
  the writer is next touched. The address failover port (`AppCore`) must not count on a 2 s connect limit.

**2026-12-07, phone layout session (branch `claude/ios-phone-layout-0ed146`, Fable, with the user)**

- Phase 1 is done: every screen has a phone layout decided by the user and written into `docs/design/system/`.
  The frame is `project/layout.md` ("The iPhone": navigation, sheets, rotation, the three readers, first launch,
  file import) and `project/components/AppTabBar/`; each screen has an "On the iPhone" entry in its own guideline
  (`LibraryHome`, `LibraryFilters`, `LibraryTags`, `AppSearchPanel`, `AppTopBar`, `JournalScreen`, `ListsScreen`,
  `SettingsScreen`) and `project/titles.md` has the bar rule. The edits went through `tools/gen_components.py`
  and `tools/gen_screens.py`.
- Not done: the external Design System artifact is not republished (ask the user first), and there are no
  iPhone screen mocks in the system beyond `AppTabBar`; the drawings shown to the user lived in the chat. A UI
  slice that needs a mock adds it through the generators.
- Slice 10 is unblocked. The Android app is unchanged: everything above is marked as iPhone-only.
- To judge on the phone, not to reopen before: the left-edge swipe leaving a book (accidental exits), and
  whether the "continue reading" strip above the tab bar is missed.

**2026-12-07, slice 1 (branch `claude/ios-slice-2f54c0`): `CoreModel` fixtures, done**

- The fixture route works end to end. The Kotlin writer
  `core/model/src/test/kotlin/com/example/unifiedreader/core/model/IosFixtureWriterTest.kt` (27 opt-in tests,
  about 2,780 cases) writes 27 JSON files to `ios/YabaiKit/Tests/CoreModelTests/Fixtures/` (13 MB on disk, about
  300 KB compressed, committed; byte-identical across two runs). It compiles, passes detekt, and the 80 existing
  Kotlin tests still pass.
- The 27 Swift fixture tests (all 144 function keys) pass against it: `kit-test.sh` 149 tests, 147 run, 2 old
  scanner stubs skipped. A wrong expected value was checked to fail the test. So the Swift `CoreModel` matches
  the Kotlin on every recorded case, with no fix round.
- The finding 4 order tests can no longer pass by chance. Not done: a test for the `periodBounds` fallback (no
  input reaches it without a seam in the source; left as inspected).
- Next: slice 2 (`CoreNetwork`).

**2026-12-06, session 2 (branch `claude/ios-coremodel-findings-6134db`, cut from `claude/funny-jang-2e7e67`)**

- Done: `CoreModel` fix round 2. All ten "To fix" findings in `ios/reviews/core-model.md` are fixed, with 15
  regression tests (`ReviewFindingsTest.swift`); 118 tests pass (2 disabled stubs). A second Codex session
  verified each fix and found no new problem (`ios/reviews/core-model-round-2.md`). `CoreModel` is accepted for
  now, with two items still in "To decide" and no Kotlin-generated fixtures yet (no Java runtime outside Android
  Studio on this Mac; see Open questions).
- This round was also the trial of Claude Opus as orchestrator; measurements in the discussion log.
- Next: the first open line of the slice queue (see "Order of work"). The phone layout (phase 1) is designed
  with the user in its own session and blocks only the UI slices, not the logic ones.
- The port lives on the branch `ios-port`; every session starts from it and ends by moving it forward (see
  "How a slice runs", steps 0 and 5).
- The comparison's working copies are in `/tmp/yabai-bakeoff/` and `/tmp/yabai-review/` and can be deleted.

**2026-12-06, session 1 (branch `claude/funny-jang-2e7e67`)**

- The approach and scope were decided, the docs, package skeleton, `kit-test.sh` and parity checklist written,
  Codex set up from the command line, and four models compared on `core:model`; GPT-6-Astra's port went in with
  the findings in `ios/reviews/core-model.md`.

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-06 | Native SwiftUI rewrite in `ios/` of this repository. | The readers are platform-specific either way and are the heart of the app; the Android app is not put at risk. Rejected: Compose Multiplatform (needs a deep refactor of the working Android app: replace Hilt, move Room to its multiplatform version, remove `java.*` from about 100 files; large comic pages are a memory risk) and sharing only the server clients through Kotlin Multiplatform (saves about 10k of 110k lines and adds a Gradle-plus-Xcode toolchain). |
| 2026-12-06 | iPhone only. No iPad layout. | The user's choice. The Android app was built for a tablet and never tested on a phone, so the phone layout has to be designed first (phase 1). |
| 2026-12-06 | The user's own device only, for now: a free Apple ID (Personal Team), re-signed every 7 days. No App Store, no TestFlight. | The user's choice. The user's phone is an iPhone 16 on iOS 27. |
| 2026-12-06 | Full feature parity with the Android app, except `feature:updates` (the APK updater). | The user's choice. The updater has no meaning on iOS. |
| 2026-12-06 | Minimum iOS 26. | The only device runs iOS 27; one version of slack costs nothing. Proposed by the session, not yet confirmed by the user. |
| 2026-12-06 | Codex writes the Swift; the Claude session writes briefs, builds, tests, reviews against the Kotlin and keeps the docs; the user judges feel on the phone. | The user's choice. Small fixes may be made by the reviewer directly when a round trip costs more than the fix. |
| 2026-12-06 | Codex runs from the command line with `-c model_provider=openai` (the user's ChatGPT sign-in), never through the Mac's default provider, and `~/.codex/config.toml` is not edited. | The default provider on this Mac is a work proxy (`stefania-models-subscription`); it also failed with a 502 on 2026-12-06. `ChatGPT.app` here is the Codex desktop app and shares the sign-in, so the command line reaches the same account without driving a window. No cap on usage (the user's word). |
| 2026-12-06 | Codex model: `gpt-6-astra` at high reasoning effort. Compare again (against `gpt-6.2-astra`) at the first SwiftUI slice, because the comparison only covered pure logic. | It was the most faithful to the Kotlin on one module, one run each; see "Model comparison". The margin over GPT-6.2-Astra is small. |
| 2026-12-12 | Codex model from now on: `gpt-6.3-astra` at high reasoning effort, for coder and review runs (replaces the row above; needs codex-cli 0.177 or later). Watch the Codex usage limit on the first slices. | The user's decision after the slice 30 comparison ("Model comparison (2026-12-12)"): no review findings where `gpt-6-astra` had one confirmed P1, 13% faster, same tokens. One slice, one run each, so the gap could be noise. OpenAI says 6.3 counts 3x against plan usage compared with 6.2; how it compares with `gpt-6-astra` is not known. |
| 2026-12-06 | Cost rules: no Claude subagents without a stated cost and the user's yes; review by a second Codex session; fixtures for logic parity; one slice per session; one fix round per slice; a cheaper Claude model for routine review turns. The binding text is in `CLAUDE.md` ("iOS port"). | The first session used up the user's 5-hour limit, mostly on 12 Claude subagents. The user chose Codex to save Claude limits. Adopted by the user. |
| 2026-12-06 | Tolerance: parity is required on realistic library data. A difference that needs exotic input (decomposed accents, halfwidth forms, characters above U+FFFF, dates before 1582) is fixed when the fix is cheap and is not hunted for. | Most findings in the first review were of this kind and cost the most to find. Taken from the user's "adopt it"; the user can tighten it. |
| 2026-12-06 | Home branch `ios-port`. A session's worktree fast-forwards to it first, and fast-forwards it to the session's commit at the end. Nothing goes to `main` until the repository plumbing below is done. | A new session's worktree is cut from `main`, which has no plan. iOS commit subjects on `main` would appear in the Android app's "What's new". |
| 2026-12-06 | Routine slices are orchestrated by Claude Opus with the standing prompt in "How a slice runs". The phone layout, architecture decisions and a stuck slice go to a Fable session with the user. | The Opus trial (discussion log, session 2). One easy slice is the only evidence; look again after the first SwiftUI slice. |
| 2026-12-06 | Fixtures, Kotlin side: one test class per module, `IosFixtureWriterTest` in that module's test folder, writes JSON into the directory named by the environment variable `YABAI_IOS_FIXTURES_DIR` and does nothing when it is unset. Codex writes it in a separate run from the repository root, with a brief that allows that one file; Claude checks `git status` shows nothing else outside `ios/`, then runs it with Android Studio's JDK (`CLAUDE.md`, "Build and test") pointing at `ios/YabaiKit/Tests/<Target>Tests/Fixtures/`. Codex's Swift tests read the files. | Codex's sandbox cannot run Gradle and may not write outside `ios/` in a normal run. This is the one allowed addition to the Android tree. Proposed by the session; partly tried on 2026-12-07 (slice 1), see the next row. |
| 2026-12-07 | Fixture route, what slice 1 learned. (1) Codex writes the Kotlin file from the repository root with `codex exec -C . -s workspace-write` and the brief naming the one file: it worked, `git status` showed only that file. (2) The run needs a JDK the Gradle daemon accepts: `gradle/gradle-daemon-jvm.properties` pins the daemon to a **JetBrains** JDK 21, so a Homebrew `openjdk@21` is not enough by itself, and Gradle's own download of that JDK from foojay timed out twice on this Mac. A manual download by hand was stopped as the user's decision. (3) After the user's go-ahead, Gradle downloaded the JetBrains JDK itself on the third try (about 5 minutes) into `~/.gradle/jdks`; with `JAVA_HOME` set to Homebrew's `openjdk@21` (`/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home`) to start the wrapper, `./gradlew :core:model:test` and `:core:model:detekt` run with **no Android SDK** (`core:model` is a plain JVM module). The environment variable reaches the test JVM with no build change. The generate command is in `ios/YabaiKit/Tests/CoreModelTests/Fixtures/README.md`; regenerate after any change to the Kotlin module and commit the JSON. (4) Fixture JSON shape (from the writer): `{"functions":{"<name>":[{"name","input","output"}]}}`, records tagged `type`, enums `{"type","name"}`, maps as ordered `entries`. Maps with no defined order in Kotlin (`HashMap`) are written sorted by key on both sides; the only one is the text counts of `LibraryFilterFacetCounts`. | The review of slice 1 found that a `HashMap`'s order would fail the comparison although the counts agree. |
| 2026-12-07 | Phone navigation: the system's floating tab bar (Library, Lists, Journal, Settings) with search as the round button beside it, opening at the bottom. **The search button is gone since 2026-12-28.** Sources are a menu on the Library tab's top bar. No drawer and no "continue reading" strip above the bar. Written in `docs/design/system/project/components/AppTabBar/` and `layout.md` ("The iPhone"). | The user's choice ("like Apple Music"), confirmed on a drawn preview. One tap within thumb reach, the left edge stays free for the system's Back, and it is the phone's form of the tablet rail. The strip was left out because the reading card on the library home does the job, it would sit on all four tabs, and it can be added later without touching anything else. The Android app keeps its drawer. |
| 2026-12-07 | Library home on the phone: All books starts at Small covers (three columns); the shelf strip is always Small (96); the top is the system's separate glass buttons (source button at the start, Downloads and ••• grouped at the end) instead of one glass bar; the reading card stays 160 tall with an 80 cover. | The user's choices, on a drawing of three against two columns. Large, the tablet default, gives one column at 393 points and a strip about 330 tall. With search in the bottom bar a full-width top bar would be mostly empty, and separate buttons match the tab bar. |
| 2026-12-07 | Library grid on the phone: a long press on a cover opens the book's context menu (with Select at its end) and tiles lose their •••; selection mode puts its actions where the tab bar is; applied filter chips get their own row; the A–Z strip stays; pull down refreshes. | The user chose the menu over Android's long-press-to-select after asking how selecting then starts (Select in the menu, or in the top ••• menu). The other four were proposed with a drawing and not objected to. At 110 wide a ••• under every cover is a small target. |
| 2026-12-07 | Book page on the phone: a full-height sheet with its own back stack and the primary button pinned to its bottom edge. A series is a page pushed inside the Library tab, its name moving into the top bar on scroll; the search button searches the series there. | The user chose the sheet over a pushed page: one close returns to where you were, however many related books were opened, and it matches the design system. The layout inside, the pinned button and the series page were proposed with a drawing and not objected to. |
| 2026-12-07 | **Its search part was replaced on 2026-12-28.** On the phone, Filters is a full-height sheet with "Show N books" pinned at the bottom; Sort and view is a half-height sheet instead of a menu, the grid following the cover-size slider above it; search opens on the whole screen with the field at the bottom and searches the source, the series, the lists, or (on Journal and Settings) the source's library. | Proposed with a drawing; the user answered "Yes, as drawn". A system menu cannot hold a slider and closes on each tap. The system shows the search button on every tab, so it needs a meaning on Journal and Settings. |
| 2026-12-07 | Reader frame on the phone: the Compact frame as written, and the system's left-edge swipe leaves the book (the reader is a pushed page, not a full-screen cover). Status bar and home indicator hide while reading; pages stay clear of the Dynamic Island; in landscape a panel is a 360 wide sheet on the right edge; no swipe down to close. | The user chose to keep the edge swipe against the session's recommendation (Back button only, as Apple Books does), so leaving works as everywhere else in the app. Known risk, to judge on the phone: a page swipe started too close to the left edge leaves the book, and in a right-to-left comic that edge is "next page". The rest was proposed with a drawing and not objected to. |
| 2026-12-07 | Comics reader on the phone: Auto is one page in portrait and a spread in landscape; the dock's thumbnail strip shows only in portrait; settings and Pages are bottom sheets (right-edge sheets in landscape); scroll mode runs edge to edge; Slide stays the default page turn. | Proposed with a drawing; the user answered "Yes, as proposed". In landscape the strip and the bars together would cover about half of a 393-point-tall page. |
| 2026-12-07 | EPUB reader on the phone: settings as a bottom sheet in tabs, Contents as a bottom sheet that drags to full height, footnotes as a bottom card, the system's selection menu with Copy and Translate, translation as a card (1 to 3 words) or a bottom sheet, a two-column spread in landscape. | The user's "Yes, as proposed". A single column 852 points wide makes lines too long. |
| 2026-12-07 | PDF reader on the phone goes beyond the Android app in two places: a swipe turns the page when not zoomed, and in landscape the page fits the width and scrolls down. | The user's choices. Android turns PDF pages by taps only and always fits the whole page, which at 393 points of height is unreadable. Noted in `ios/parity/readers.md` as iPhone-only. |
| 2026-12-07 | On the phone, Downloads is a sheet at half height that drags to full; the Journal tab has no top buttons and a day opens as a half-height sheet; Lists has New list and ••• at the top, a list's page pushed inside the tab, long-press menus as in the library, and Add to list as a bottom sheet. | Proposed with a drawing; the user answered "Yes, as proposed". A list's long-press menu is the Android one (Pin, Hide, Select several, Edit), checked against `ios/parity/` after the session first guessed Pin, Rename, Delete. |
| 2026-12-07 | Settings and first launch on the phone: the hub then pushed pages; a one-column sign-in form with the system's saved passwords; drag handles for reordering; Source order orders the source menu; first launch is a full screen without the tab bar. | The user's "Yes, as proposed". |
| 2026-12-07 | Theme: one "System" entry replaces System Dynamic and follows the phone's appearance, Paper in light and Graphite in dark. | The user's choice over dropping the entry. iOS has no dynamic colour. |
| 2026-12-07 | Settings › About keeps Version (no update check) and Open-source licenses; "Check for updates daily" goes. | The user's choice over licenses only. |
| 2026-12-07 | Imported files are copied into the app and show in the Files app under yabai. | The user's choice over a bookmark to the original, as Android keeps: the book survives the original being moved or deleted. |
| 2026-12-07 | Rotation: every screen is portrait only except the three readers, which rotate. | The user's choice. Landscape on the iPhone 16 is 852 by 393 points, which would need a second layout for every screen; in the readers it is what makes the comics spread and wide PDF pages useful. |
| 2026-12-08 | The chain: a dispatcher session starts the next slice by itself, in two lanes (see "The chain"). "One slice per session" and "no Claude subagents" stay. | The user's choice, after seeing that the port is about 45 to 60 slices: starting each by hand is the cost that matters. Given up: nobody looks at a slice before the next builds on it; the Codex review and tests still run each time. |
| 2026-12-08 | Design tokens reach Swift only through `ios/scripts/gen-tokens.py`; `DesignTokens.swift` is never edited by hand. After any change to `tokens.json`, run `python3 -I ios/scripts/gen-tokens.py` and commit both. The Swift values follow the system's exact numbers (alpha 0.35, not Kotlin's 89/255). | The system is binding (`CLAUDE.md`, "UI work"); the iOS test fails on a stale file, so the two cannot drift silently. Decided by the slice session (Opus). |
| 2026-12-08 | `YabaiUI` builds for iOS 26 and macOS 26, with iOS-only API behind `#if os(iOS)`, so `kit-test.sh` tests it on the Mac. Claude checks the iOS side after every UI slice with `swift build --scratch-path <tmp> --cache-path YabaiKit/.build/spm-cache --config-path YabaiKit/.build/spm-config --security-path YabaiKit/.build/spm-security --disable-automatic-resolution --triple arm64-apple-ios26.0-simulator --sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" --target YabaiUI`, run from `ios/YabaiKit`. First copy `checkouts`, `repositories` and `workspace-state.json` from `YabaiKit/.build` into the new scratch path: without them SwiftPM clones the pinned packages from GitHub even with `--disable-automatic-resolution` (slice 61). | Codex's sandbox cannot build for the simulator, and no app target exists yet to run one. The separate scratch path lets it run beside a Codex `kit-test.sh`. Decided by the slice 47 session (Opus). |
| 2026-12-08 | Icons reach Swift only through `ios/scripts/gen-icons.py`: it copies the `pathData` of the Android drawables `core/ui-components/src/main/res/drawable/ic_*.xml` verbatim into `YabaiUI/Generated/AppIconPaths.swift`, and a Swift SVG path parser in `YabaiUI` draws them. Never edit the generated file; a new icon is added to the Android drawables first, then regenerated. No SF Symbols in the kit or the screens. Manrope is the Android `app/src/main/res/font/manrope.ttf`, copied into `YabaiUI/Resources` and registered with Core Text. | The system names Material Symbols Rounded and Manrope (`components/Icons`, `tokens.json`); one source for both apps. Decided by the slice 47 session (Opus). |
| 2026-12-08 | How the kit meets the system's controls on the iPhone: the top bar of a top-level screen is the system's toolbar glass buttons, an opened page the system navigation bar with Back and its name; `AppSheet` and `AppSideSheet` are the system bottom sheet with `AppPanelHeader` and four named heights (full; half that drags to full; half; content); dialogs are the kit's card in a modal host, not a system alert (the system's 380 card with form and list content); `AppTabBar` is the system `TabView` with a search-role tab. The three Android rule tests are Swift source scans with zero allowed (no baselines) over every drawing target and `ios/Yabai`. | Follows `layout.md` ("The iPhone") and `AppTabBar`. Decided by the slice 47 session (Opus) in the brief; the review found no reason to reopen them. |
| 2026-12-08 | A fix round runs as a fresh Codex session, given the coder's report and the review, when `codex exec resume` fails. With codex-cli 0.171 it refuses every resume: the thread is stored under the Mac's default provider (`stefania-models-subscription`) although it ran on `openai`, and it will not switch providers on resume. The override is never dropped to make a resume work. | Found in slice 47. A fresh session reads the code and both reports, which is all the fix round needs. |
| 2026-12-08 | The session store: one Keychain generic-password item per server (account = the server's store name, service passed in by the app target, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), whose value is the field map as one JSON object with the Kotlin key names and nil fields left out. Behind the `SessionSecureStorage` protocol so tests use a fake. A failed read keeps the item and gives nil; a failed save or clear throws `SessionPersistenceError` with the Kotlin message (retryable through a POSIX `EIO` cause, as Kotlin's `IOException` is) and leaves the in-memory session. The per-server stores supply closures (`sessionFrom`, `extraFields`) to `KeychainCredentialStore`, not subclasses. | One write per save is atomic, as one `commit()` of a SharedPreferences file is; per-field items would not be. Decided by the slice 22 session (Opus) in the brief. |
| 2026-12-08 | Kotlin's `Mutex` becomes `AsyncMutex` in `DataRepository` (FIFO, held across `await`, a cancelled waiter leaves the queue and throws). A Swift `actor` is not a substitute: its methods interleave at every `await`. | Token renewal must refresh once for concurrent callers. Decided by the slice 22 session (Opus). Later targets (`AppKavita` and the others) use the same type. |
| 2026-12-08 | The network monitor wraps `NWPathMonitor` behind a snapshot protocol. `defaultNetworkId` (Android's `networkHandle`) is the first 8 bytes of a SHA-256 over the first interface's type and name and the gateways; nil when unsatisfied. Accepted deviation: two Wi-Fi networks with the same interface and the same gateway address look like one network, so moving between them is not a new connection. | iOS has no network handle; the gateway is the nearest stable thing that changes between networks. Decided by the slice 22 session (Opus); the user can reopen it. |
| 2026-12-08 | The real Keychain test runs only with `YABAI_KEYCHAIN_TESTS=1`, outside the Codex sandbox, and checks `kSecAttrAccessible` on iOS only: an unsigned macOS test binary cannot use the data-protection keychain, and the legacy file keychain does not keep that attribute. The production code sets it on both. | Found by the slice 22 session when it ran the test on the Mac. |
| 2026-12-08 | `YabaiUI` depends on `CoreModel`, which the Android `core:ui-components` does not. Accepted. | The search highlight in `AppListRow` needs Kotlin's case-insensitive matching and trim, and `ios/AGENTS.md` says to reuse the `CoreModel` helpers rather than copy them. No cycle: `CoreModel` depends on nothing. The other uses (UTF-16 equality in item types, the letter sets) only matter outside realistic data, per the review. Decided by the slice 48 session (Opus). |
| 2026-12-08 | Render tests that compare whole rasters of gradients allow 1 per channel. | `ImageRenderer` dithers gradients: repeated renders of one view differ by up to 1 (slice 48). Solid fills stay exact. Decided by the slice 48 session (Opus). |
| 2026-12-08 | The catalog repository takes its DAO through a protocol in `DataRepository` (`RemoteCatalogStore`, exactly the calls it makes), which the concrete GRDB `RemoteCatalogDao` conforms to in an extension. Tests that need the DAO's own transactions run on the real DAO over an in-memory database. | Kotlin's DAO is an abstract class the test fakes; the Swift DAO is a struct. `CoreDatabase` stays unchanged. Decided by the slice 23 session (Opus) in the brief. |
| 2026-12-08 | Kotlin collectors started in a constructor on an injected scope become a public `async` method the caller runs in its own task (`observeCatalog()`: both collectors as child tasks, returns on cancellation, one failing collector leaves the other running). The app target runs it in the application scope (`TaskScope` once line 12 lands). | `ios/AGENTS.md` rule 6: a type never starts work by itself. Decided by the slice 23 session (Opus); later ports of `init { scope.launch { … } }` follow it. |
| 2026-12-08 | androidx Paging: the repository returns `LibraryGridRootsPaging`, the Paging 3 config with its implicit defaults made explicit (rail sorts 60, prefetch 60, placeholders, initial 180, max 360, jump 180; others 60, 60, no placeholders, 180, unbounded, none) and a factory for a single-use source whose pages are mapped to `ReadableItem` and which reports invalidations. The window driver (placeholders, eviction, jumps, prefetch) belongs to the library screens (line 54). | iOS has no Paging library, and the windowing is a screen concern. Decided by the slice 23 session (Opus) in the brief. |
| 2026-12-06 | One Swift package (`ios/YabaiKit`), one target per Android module, a thin app target (`ios/Yabai`). Tests use Swift Testing and every Kotlin test is ported. | Mirrors the Android module ownership, so `ARCHITECTURE_RULES.md` applies unchanged and a reviewer can put Kotlin and Swift side by side. |
| 2026-12-06 | The logic in the Android `app` module (sync services, auth helpers, coordinators, stores; about 30k lines with as many lines of tests) goes into a kit target `AppCore`, or into the per-server `Data…` target when it is server-specific. The Xcode app target only wires things. **Changed 2026-12-08:** server-specific code goes to `AppKavita`, `AppGrimmory`, `AppStump`, not to the `Data…` targets (see that row). | The survey found most sync and orchestration code in `app`. In a package target it is tested on the Mac with `kit-test.sh`; in the app target it would need a simulator. Proposed by the session. |
| 2026-12-06 | The database starts at the shape of Room schema v37 with its own version counter from 1. The 37 Android migrations are not ported. | There is no older iOS install to migrate. |
| 2026-12-06 | Docs: this file, `ios/AGENTS.md` (rules Codex reads), `ios/parity/` (the checklist), `ios/reviews/` (open findings per target), and the iOS section of `CLAUDE.md`. Every session records decisions and discussions here. | The user's rule, so new agents do not forget or reopen anything. |

| 2026-12-08 | `CoreNetwork`: URLSession has no separate connect timeout, so `buildHttpClient` keeps `connectTimeoutMillis` unused and maps only the socket timeout (to `timeoutIntervalForRequest`). Accepted deviation. | Only Network.framework could time the connect apart, which is out of proportion for this slice. Cost: a stalled connect waits the socket timeout, not 2 s, before address failover; the `AppCore` failover slice must not assume 2 s. Decided by the slice session (Opus); the user can reopen it. |
| 2026-12-08 | Ktor's per-request `requestTimeoutMillis` is an overall deadline and `URLRequest.timeoutInterval` only an idle interval, so a Swift port maps the first to a task-group deadline that throws `URLError(.timedOut)` (retryable, as `HttpRequestTimeoutException` is) and the second to `timeoutInterval`. The helper is `KavitaRequestDeadline` in `DataKavita`; only `data:kavita` sets `requestTimeoutMillis` today, so it stays there until a second module needs it, then moves to `CoreNetwork`. | Found by the slice 3 review: a body that keeps trickling ran 34 s past a 30 s limit. Decided by the slice session (Opus). |
| 2026-12-08 | GRDB v7.12.1 (MIT) is the SQLite layer for `CoreDatabase`, pinned `exact:` in `Package.swift`, with `Package.resolved` committed. The first third-party dependency of `YabaiKit`. | The user's yes, after the slice 4 session checked the version, licence and that it has no dependencies of its own. Rejected: the system `SQLite3` C API by hand (more code to write and review for the DAOs). The pinned revision `ba709ef3` was checked against the tag on GitHub. |
| 2026-12-08 | `LenientJson`: Swift's `JSONDecoder` rejects a quoted number (`"7"`) for an `Int` and accepts `7.0`, where kotlinx.serialization does the opposite. Accepted deviation, pinned by a test. | Kavita (.NET), Stump (Rust) and Grimmory (Java) emit plain JSON numbers. A data slice that meets a quoted number on real data adds a decoding helper then. Decided by the slice session (Opus). |
| 2026-12-08 | The server code of the Android `app` module (sync services, auth helpers, page sources, coordinators; 5,245 lines) goes to three new targets, `AppKavita`, `AppGrimmory`, `AppStump`, which sit **above** `AppCore`. `AppCore` holds source-neutral protocols and cannot name a server; the app target builds the concrete classes. `DataKavita`, `DataGrimmory`, `DataStump` stay plain API clients, as their Android modules are. | The user's choice. Putting it into the `Data…` targets makes a cycle (`DataStump` → `FeatureDownloads` → `DataRepository` → `DataStump`; `data:repository` depends on `data:stump` on Android too). Above `AppCore`, the rule against Kavita/Stump/Grimmory branches in app code is enforced by the compiler. Rejected: the same targets below `AppCore` (needs one more shared target and lets the branches back in), and per-server files inside `AppCore` (about 15,700 lines in one target, the boundary only a convention). |
| 2026-12-08 | The shared server-access code (stored sessions and their store, address failover, token renewal, URL validation, the connectivity policy and monitor; survey §11 and §12) goes to `DataRepository`. The session store is the Keychain; `GrimmoryCredentialCipher` and the encrypted-preferences stores are not ported as such. | The user's choice. The page engines, covers and downloads use the session contracts, so the owner must sit below the features; `data:repository` already shares the app's package and holds the progress-sync contracts the connectivity policy uses. On iOS the Keychain does what the cipher plus SharedPreferences do, which removes the Grimmory-owns-the-cipher cycle. Rejected: a new `CoreSources` target (a type would have to move down with it) and `CoreNetwork` (a Keychain store is not HTTP). |
| 2026-12-08 | `core:common` becomes the target `CoreCommon`: a `TaskScope` (the application scope a class takes from its caller) and the `AppStartupTasks` protocol. `AppDispatchers` is not ported. | The user's choice. Keeps one target per Android module. Swift concurrency has no dispatchers to pick; the startup protocol needs a home below the reader and local stores that await it. Rejected: folding into `CoreModel`, and dropping the scope and the startup wait. |
| 2026-12-08 | Local files get their own target, `DataLocal`: import, the local document store, the local cover cache, imported-item deletion (survey §15). The archive record type and the image-name helpers move down into `FeatureReaderComics`. | The user's choice. `DataRepository` cannot hold it: the code uses the archive engine in `FeatureReaderComics`, and a data target below the features cannot use a feature (`LibraryItemActions.kt` also uses `FeatureDownloads`, which depends on `DataRepository`). Moving the record type down removes the engine-and-import cycle. Rejected: inside `AppCore` (local-source code in the coordination target) and inside `FeatureReaderComics` (import also covers EPUB and PDF and writes the database). |
| 2026-12-08 | Contract owners: a protocol lives in the lowest target that owns the idea, the per-server class lives in its server target, and the app target wires them. The owners are listed under "The `app` split". | The user accepted the list as a whole. Each entry removes one back-edge from review finding 1. |
| 2026-12-08 | A file from `app` goes into a feature target only if that adds no dependency on a sibling feature that the Android module does not have. Otherwise it is a cross-feature adapter and goes to `AppCore`. So reader persistence (survey §13), the journal reader hooks (§30), the cover adapters and backfill (§18) and the downloaded and composite comic page sources (part of §17) go to `AppCore`, not to the feature the survey named. | Decided by the session while writing the queue, as an application of the user's rule; the user can reopen it. The Android module graph has no cycle, so a Swift graph that adds no feature-to-feature edge cannot gain one. The survey's destinations would have made `FeatureReaderCore` depend on `FeatureReaderComics` (the reverse of Android) and `FeatureLibraryCovers` on the comics codecs and downloads. |
| 2026-12-08 | The non-UI part of each feature module gets its own queue line (12 to 21, 24); the screens stay with line 10. Lanes are balanced: lane A takes the servers, the data targets and the pieces the servers stand on; lane B takes reader and library logic, journal, lists, the rest of `AppCore` and the UI. | The user's choice. With a strict split lane A would wait while lane B did ten lines. |
| 2026-12-08 | `CurrentValueFlow` (the `StateFlow` counterpart) lives in `CoreModel`, beside `ModelFlow`, moved unchanged from `DataRepository`. | Feature targets need it and may not depend on `DataRepository`. `CoreModel` depends on nothing, so no edge is added below. Decided by the slice 12 session (Opus). |
| 2026-12-08 | DataStore and SharedPreferences reach Swift through `CoreCommon`: `PreferencesDataStore` (a flow of snapshots that can fail with `PreferencesIOError`, plus `edit`) with `UserDefaultsPreferencesDataStore` (one suite per Kotlin DataStore name; entries kept as an ordered array so key order and literal keys survive), and `StartupPreferences` (commit and apply). `CoreCommon` now depends on `CoreModel`. A Kotlin store keeps its structure over these (retry on IO error, hydration, a startup snapshot beside the store) even where UserDefaults would make a layer unnecessary, so its tests port one to one. Later stores (`feature:settings`, `feature:library`, `app`) use the same two types. | Both feature targets of line 12 need the same mechanism, and Kotlin gets it from the `androidx.datastore` library, which has no Swift owner. `CoreCommon` is the lowest target for a platform service shared by features; `CoreModel` stays free of storage. Decided by the slice 12 session (Opus); the user can reopen it. |
| 2026-12-08 | Translation engine on iOS: `AppleTranslationEngine` (Translation framework, iOS and macOS 26) behind the Kotlin `TranslationEngine` protocol, with `supportedLanguages()` async (Apple's list is). Tags are two-letter language codes ("zh-Hans" and "zh-Hant" are both "zh"); "downloaded" is English plus every language whose pair with English is installed; translating keeps one `TranslationSession(installedSource:target:)` open for the last pair. `TranslationService.start()` reads the supported list in its startup task, so `normalize` returns nil until then (`ready` already waits for it). | Apple's framework replaces ML Kit (decided with line 18); it is on the phone, needs no SDK and no download from us. Decided by the slice 18 session (Opus) in the brief; the user can reopen it. |
| 2026-12-08 | Translation downloads go through a `TranslationModelPreparer` protocol that the SwiftUI host fills in (line 57: `.translationTask` plus `prepareTranslation()`, the system's own prompt). Removing a language throws `removalUnsupported`: iOS has no API for it, so the settings page points to the system's settings instead of a Remove button. | Apple downloads only through a system prompt shown from SwiftUI, and manages the files itself. Decided by the slice 18 session (Opus); the Remove row is line 57's to draw. |
| 2026-12-08 | The DeepL key: `SecureDeepLKeyStore` over a `DeepLSecretStorage` protocol with exactly the shape of `DataRepository.SessionSecureStorage` (account `deepl_key`, the trimmed key as UTF-8; a failed or non-UTF-8 read is no key). The app target passes the existing Keychain storage through a one-line conformance; `FeatureTranslation` calls no `SecItem` and does not import `DataRepository`. | `feature:translation` does not depend on `data:repository` on Android, and a second Keychain wrapper would be a copy. Decided by the slice 18 session (Opus). |
| 2026-12-08 | A flow helper that yields to `AsyncThrowingStream` continuations under its own lock never blocks on that lock in `onTermination`: it removes the observer with `withLockIfAvailable`, and the publisher drops every continuation whose `yield` returns `.terminated`. Applied to `CurrentValueFlow`, `RepositoryStateFlow` and `UserDefaultsPreferencesDataStore`. Alternative for new code: yield outside the lock in a single drain loop (as `SecureDeepLKeyStore` does). | The stream calls `onTermination` while holding its own lock, so a blocking handler deadlocks against a concurrent publish (slice 18, reproduced by a test and a stack sample). Decided by the slice 18 session (Opus). |
| 2026-12-08 | Kotlin classes that run on `Dispatchers.Main.immediate` and collect a `StateFlow` in a launched job (`TranslationSession.show`) run the collector's first pass synchronously under the type's lock, then launch the rest on the `TaskScope`. Later ports of the same pattern do the same. | Found by the slice 18 review: without it, two taps in a row (swap, swap) read the previous pair. |
| 2026-12-08 | `FeatureSettings` mappings. `ThemeMode` keeps all fourteen Kotlin entries; the first is the case `system` (storage value still `"system"`, label "System", "Follow the phone's appearance: Paper in light, Graphite in dark.", no dynamic colour). The settings store is built like `FeatureNavigation`'s over `CoreCommon` (suites `unified_reader_app_preferences` and `unified_reader_startup_preferences`, key `theme_mode`) with **no legacy SharedPreferences and no migration**. The date labels use a Gregorian calendar in the device's zone, with the zone as a defaulted parameter. `settingsUsesSidePane` (window size classes) is not ported. | The System entry is the 2026-12-07 theme decision as written in `SettingsScreen/README.md`. There is no older iOS install to migrate, as with the database. The phone always pushes a page over the hub. Decided by the slice 19 session (Opus) in the brief; the review found no reason to reopen them. |
| 2026-12-09 | `AppCore` source contracts. Kotlin `internal` in `app` becomes `public` in `AppCore` (the server targets are separate modules). `userFacingMessage` reads `LocalizedError.errorDescription`, then the `NSError` localized description, then the Swift type name, then "unknown error". `SourceSyncTimeStore` is a UserDefaults suite `source_sync_times` (keys `KAVITA` and so on, `Int64` milliseconds, nil suite keeps nothing) and publishes `syncTimes`, a `CurrentValueFlow` in `SourceType` order updated after its own `markSynced`, in place of the Compose preferences listener. | The same message rule `DataRepository` already uses; the app has one store instance, so its own writes are the only ones to publish. Decided by the slice 28 session (Opus) in the brief; the review found no reason to reopen them. |
| 2026-12-09 | `FeatureLibrary` mappings (part 1). The browse preferences store is built like `FeatureSettings`' over `CoreCommon` (suites `unified_reader_library_browse_preferences` and `unified_reader_library_browse_startup_preferences`), with every Kotlin key name and the base64url (no padding) value encoding kept, no migration. `CoreCommon` gains an `Int32` preference value and, on `StartupPreferences`, `getInt`, `getBoolean` and one batched `commit` (an ordered list of puts and removes, as one `SharedPreferences.Editor`); every startup writer takes one process-wide lock and a batch merges key by key, never replacing the domain. Room's tag-choice store becomes `DatabaseLibraryTagChoiceStore` over the `CoreDatabase` DAO. Compose `Dp` is a `Float` in points; `Density.libraryGridColumns` takes the display scale and rounds as `roundToPx()`. `NumberFormat.getIntegerInstance()` (device locale) becomes a `NumberFormatter` with a defaulted `locale: Locale = .current`. The Kotlin default grid size 176 stays in the logic; the phone's Small start (2026-12-07) is the screens' to apply. | `StartupPreferences` had only string writes, and the library store writes ints and booleans in one commit. The review showed a whole-domain replace loses a string write made beside a batch. Decided by the slice 15 session (Opus) in the brief and its fix; the user can reopen them. |
| 2026-12-09 | `FeatureLibrary` mappings (part 2). `LibraryDerivedStateComputer` is a `Sendable` class whose caches sit behind one `Mutex`, a whole `compute` under it; the two access-ordered caches are a 24-entry LRU each. Kotlin's `IdentityBox` keys become content equality with a hash of the counts only: Swift's collection `==` returns at once on shared storage, so an unchanged input is as cheap as in Kotlin, and a rebuilt but equal input hits where Kotlin misses (same value out); tests read internal hit counters where Kotlin uses `assertSame`. `LibraryPerfLog` is an `os` `Logger` (subsystem `com.example.unifiedreader`, category `LibraryPerf`, debug). Values holding closures (`LibraryItemActionContext`, `LibraryReadingOrderCard`, `LibraryRefreshAction`) are `Sendable` structs without `Equatable`. `LibraryCoverPalettes` is an instance with an injected cache directory and a `LibraryCoverPixelSource` the app fills, keeping Kotlin's file name (SHA-1 hex) and text. `rememberLibraryWindowBadges` is a pure async resolve (prefix of 30, then all) plus the window signature the screen reruns on. Java's `%.1f` (shortest digits of the widened Double, half up) and `String.hashCode` are reproduced, not taken from C. The book description repository is source-neutral in `FeatureLibrary`; the Kavita and Grimmory sources come with their app targets. The book page and search panel hosts' rules are public functions over library types; their controller stays with the screens (line 54). | The brief's choices, so the logic ports without screens and keeps Kotlin's outputs. Decided by the slice 16 session (Opus); the review found no deviation from them; the user can reopen them. |
| 2026-12-09 | `FeatureDownloads` mappings. `Uri` is a file `URL` (Kotlin names kept); the Kotlin interface defaults are protocol requirements with extension defaults. `RemoteDocumentDownloadRepository` is a generic final class with closures for `download`, `onStoredDocumentChanged` and `cacheFileName` (as the session store, 2026-12-08), an injected `filesDirectory`, and `AsyncMutex`; it creates no directory, so each server's download closure creates the parent. WorkManager becomes `TaskDownloadWorkScheduler` on the `TaskScope`: one task per entry id with KEEP, a wait for `AppNetworkConnectivityMonitor` to report a network (the CONNECTED constraint), cancel per entry, cleanup only by the task's own generation; `Stopped` is not rerun in-process (the entry is Queued and `ensureScheduled` picks it up). Kotlin's `NonCancellable` settlement is an awaited unstructured `Task`, because GRDB's async reads and writes throw on a cancelled task. Accepted deviation (review P2): the runner's cancellation boundary also covers its first read, and the scheduler settles a cancel that lands while it waits for the network, so such a cancel stores Queued (or Canceled for a user cancel) where Kotlin leaves the row as it was for WorkManager's rerun. Error text: `LocalizedError.errorDescription`, then the `NSError` description key, else "Unknown error". | No WorkManager on iOS, and nothing reruns a stopped task in the app, so the stored state should say Queued. Background continuation is left to the app target. Decided by the slice 24 session (Opus) in the brief and on the review; the user can reopen them. |
| 2026-12-08 | `FeatureReaderCore` mappings. Kotlin's `CoroutineScope` parameters become `TaskScope`. The zoom state is a `@MainActor @Observable` class whose animations run on frames from an injected `ReaderFrameClock` (`nextFrameNanos()`, the `withFrameNanos` counterpart; the default sleeps 1/60 s, line 49 gives a display link): the zoom is a 220 ms cubic Bezier (0.4, 0, 0.2, 1), the fling Compose's spline decay at density 1 written out in Swift (friction 0.015, Android's fling spline), so points stand in for dp and the fling distance in points equals Android's in dp. `ReaderWorkCoordinator` takes an injectable sleep for its timeout. Java exceptions map to error families: file not found is `CocoaError` no-such-file or `ENOENT`, security is a no-permission `CocoaError` or `EACCES`/`EPERM`, other `IOException` is any `URLError`, other `POSIXError` or file `CocoaError`. Compose geometry becomes Float value types in the target. | iOS has no Compose animation clock or decay; a frame source the screen supplies keeps the logic testable on the Mac. Compose's decay source was not on this Mac, so the brief wrote the formula out; the fling's feel is judged on the phone. Decided by the slice 13 session (Opus) in the brief. |
| 2026-12-08 | Line 13 took the pure curl geometry (`PageCurlMath`, `PageCurlTurn`, `PageTurnStyle`, 17 Kotlin tests) from line 49. The drag session stays in line 49 because it drives the surface's state. | By the plan's own rule a file with no `@Composable` is logic; it makes line 49 smaller. Decided by the slice 13 session (Opus). |
| 2026-12-08 | The page curl's shader is Metal Shading Language kept as a Swift string and compiled at runtime (`makeLibrary(source:)`, once, cached), drawn by an `MTKView` in a representable. Its uniforms are in the surface's canvas units (points, as the turn's geometry); the renderer maps drawable pixels to canvas units and canvas units to the frames' pixels, so the frames (`CGImage`s) may be rendered at any scale. No Metal device or a failed compile draws `outside`, as Android below API 33. | One source builds under `swift build` and Xcode with no resource rule, and a Mac test compiles it and checks rendered pixels. Decided by the slice 49 session (Opus) in the brief; the units rule after Claude found the shader mixing points and pixels. |
| 2026-12-08 | Reader gestures: Compose's pointer loops (`detectReaderZoomGestures`, the curl drag) become pure state machines over pointer samples, tested on the Mac, fed on iOS by one `UIGestureRecognizer` that forwards every touch. Android's touch slop 8, fling limits 50 and 8000 per second, points for dp. Velocity is a least-squares fit over the last 100 ms, not Compose's tracker. A drag from the left screen edge (20 points) yields to the system's Back swipe, a tap there still turns the page; iOS 26's swipe back from anywhere in the content (`interactiveContentPopGestureRecognizer`) is switched off while a reader shows and restored when it leaves. | Keeps the Kotlin decisions testable and the left-edge leave the user chose (2026-12-07). Feel and the edge width are judged on the phone. Decided by the slice 49 session (Opus). |
| 2026-12-08 | Leaving a reader on the iPhone: Back gives `Close` then `onBack`; the system's edge swipe (no back handler on iOS) gives `Close` then `Dispose` when the view disappears without a close, and no `onBack`; background and foreground give `Stop` and `Start` from `scenePhase`. The status bar shows only with the bars; the home indicator auto-hides; the navigation and tab bars are hidden in the reader. | On Android the back gesture runs the same close as the button, so the journal records the same leave. Decided by the slice 49 session (Opus) in the brief. |
| 2026-12-08 | `FeatureNavigation` on the iPhone: `SourceNavigationFrame` is `AppTabBar` (`.source` is the Library tab, which keeps its last source; `.addSource` comes from the source menu); the drawer becomes `SourceNavigationMenu`, the source button and its menu, placed on the library home by line 54; the order group says "The source menu lists your sources in this order." No settings badge. | The tab bar decision (2026-12-07); the badge only carried the updater's version. The sentence is the session's wording of the `SettingsScreen` README; the user can reword it. |
| 2026-12-09 | `FeatureReaderComics` bitmaps and decoding. `ImageBitmap` is `CGImage` (results compare images by identity). Decoding is ImageIO: raw pixel bounds with no EXIF orientation (as `BitmapFactory`), the Kotlin power-of-two sample size, a full decode at sample 1 and an untransformed thumbnail at the sampled long edge above it, both cached immediately (`prepareToDraw`). Previews decode in 8-bit (no RGB_565), the byte accounting stays 4 per pixel, preview bytes are JPEG at 0.82. A sampled size may differ by one pixel. The raster is an 8-bit premultiplied sRGB CoreGraphics context, top-left origin, high interpolation, no dithering. Trace sections are `OSSignposter` intervals. | Native counterparts of each Android call, testable on the Mac. Decided by the slice 14 session (Opus) in the brief. |
| 2026-12-09 | The comics caches' memory budget: `Runtime.maxMemory()` becomes a fixed 512 MiB (`ComicPageLoaderCacheSizing.defaultMaxMemoryBytes`), so the clamps give 64 MiB of decoded pages, 16 of page bytes, 16 of previews, 8 of preview bytes, as on a 512 MiB Android heap. | iOS has no heap limit to read, and a fixed value keeps the sizes deterministic. Tune it on the phone (line 50 or phase 8) if pages reload or memory warnings come. Decided by the slice 14 session (Opus). |
| 2026-12-09 | Two `ComicsReaderSessionAdapter` tests check eventually where Kotlin checks immediately (the combined hydration, the launched flush). Accepted as a timing adaptation: Kotlin's immediacy comes from the tests' `Dispatchers.Unconfined`; on the application scope Kotlin delivers both later too. The adapter's first values stay synchronous. | Found by the slice 14 review (P3). Making the adapter's later updates synchronous would go beyond the `Main.immediate` rule (which covers the first pass only). Decided by the slice 14 session (Opus). |
| 2026-12-09 | `FeatureReaderComics` screens on the iPhone. Compose's `HorizontalPager` is a ported pager (`ComicPagerState`) fed by slice 49's touch source through the zoom machine's yielded one-finger pan, so the left-edge Back swipe, zoom, curl, slide and the terminal swipe share one touch path; Compose's defaults as the brief stated them (one page per fling, settle forward above 400 points per second or past half a page, snap spring stiffness 400 and programmatic 1500, damping 1, only the current page and one neighbour built). Scroll mode is a SwiftUI `ScrollView` with a `LazyVStack`, edge to edge (`continuousReaderPhoneContentWidth`: the Kotlin width without its 32 of margin); the visible position comes from measured item frames, a restore scrolls to the page's id and then to the measured offset, and the end rule gets the change in overscroll since the last geometry update during a user drag. The Compose state and effects are `@MainActor @Observable` owners with an injected sleep and frame clock, so the Android instrumentation tests run on the Mac. One curl composite cache per paged surface, cleared as Kotlin does; the leave traces are static signposts. | A SwiftUI paging `ScrollView` would have its own pan competing with the system's edge swipe and the zoom; the ported machine keeps the Kotlin rules testable. Feel, the edge, the scroll restore and the end pull are judged on the phone. Decided by the slice 50 session (Opus) in the brief; the delta rule after the review. |
| 2026-12-09 | `FeatureReaderPDF` on the iPhone. PDFKit, never `PDFView`: each inspection and render opens its own `PDFDocument` in a `@concurrent` function and returns only an immutable `CGImage` (sRGB, opaque white, the crop box intersected with the media box with the page's rotation, as PDFium shows a page; integer page sizes truncated before the Kotlin's `Float` scaling). Pixels are points × the display scale (injected): the render bucket is `max(content) × zoom × displayScale` into the Kotlin's 2200 / 3200 / 4096; the 12 dp padding is 12 points. The iPhone swipe reuses slice 50's pager, moved into `FeatureReaderCore` as `ReaderPagerState` (comics keeps a typealias); only a settle from the user's drag navigates, programmatic syncs do not. A swipe on the last page completes the book (as Next) when the pager's own rule would turn a page: velocity above 400 points per second forward, or past half a page. A neighbour shown during a swipe shows its 420 px preview or the fallback. Landscape fits the width (12 of padding at both ends of the scroll), scrolls at 1× through `ReaderZoomViewportState`'s pan, which already pans content larger than the viewport; the axis is chosen at the 8-point slop (horizontal wins a tie) and held until release; every turn lands on the page's top; taps keep the zones at 1×. The preview cache is the screen's, shared by the strip and the swipe. | The Kotlin's single-page model and its tests carry over; a feature cannot depend on its sibling, so the pager moved down instead of being copied. Decided by the slice 51 session (Opus) in the brief; the crop box, rounding and navigation rules after the review. Feel is judged on the phone. |
| 2026-12-09 | Readium Swift toolkit 3.11.1 (BSD-3-Clause), pinned `exact:` with `Package.resolved` committed; `ReadiumShared`, `ReadiumStreamer` and `ReadiumNavigator` linked only under `condition: .when(platforms: [.iOS])`, since Readium builds only for iOS and `kit-test.sh` runs on the Mac. `Package.resolved` also pins GCDWebServer and SQLite.swift (SwiftPM pins Readium's whole graph); they are not linked. CryptoSwift's notice goes on the About page (line 60). | The user's yes ("as proposed"), after the slice 52 session checked version, licence, dependencies and that the route builds on both platforms. Rejected: all EPUB tests on the simulator only; a hand-written EPUB parser; the 4.0 alpha. |
| 2026-12-09 | `FeatureReaderEPUB` logic. Readium types never reach the logic: plain models (`EpubLocator` with Readium Kotlin's locator JSON and key order for saved sessions, `EpubLink`, `EpubPublicationModel`) hold what the Kotlin reads, including the answers of Readium services (positions by reading order, `locate(link)`, `locate(progression:)`), which the iOS-only adapter fills and tests fill directly. URL steps are string functions with Readium Kotlin's results for the tested hrefs. Opening uses `EPUBParser` with `PublicationOpener`, because Readium Swift's `DefaultPublicationParser` needs a PDF factory (Kotlin passes none); non-EPUB fallbacks are dropped. The opener hydrates the model before Ready. Footnotes: Foundation `XMLParser` builds the DOM (qualified names kept, external entities off); `Html.fromHtml(COMPACT)` is a small converter with the HTML 4 entity table and quote-aware tags; never `NSAttributedString(html:)`. | Keeps every decision testable on the Mac while Readium stays iOS only. Decided by the slice 52 session (Opus) in the brief; the parser and hydration by the coder from Readium Swift's API, accepted after the review; the entities and quotes after the review. |
| 2026-12-09 | `FeatureReaderComics` remote page source. Kotlin's abstract `RemoteComicPageSource<Session>` is `public final class RemoteComicPageSource<Driver: RemoteComicPageDriver>`: a non-final class cannot be checked `Sendable`. The driver protocol carries the Kotlin's abstract and open members (`activeSessionFor`, `downloadPageBytes`, `pagePreviewStrategy`, `downloadPagePreviewBytes`, `onReaderContentFailure`, the last three with the Kotlin defaults); Kavita and Stump (lines 40, 42) conform, and Kavita's two overrides (`loadPageMetadata` first from its own map, `clear` then its maps) become a wrapping `ComicPageSource` over the public base methods. `scope.async` requests are unstructured tasks on the injected `TaskScope`, shared through the in-flight maps; a cancelled request wakes every awaiter at once, and each call site applies the Kotlin's live-caller fallback; a preview warm that created its download waits for it to finish before giving back its permit (Kotlin's `coroutineScope`). The version flow is pulled in the collector's own task. `android.util.LruCache` is `ComicSizedLRU` (same eviction rules), `Semaphore` is the FIFO `ComicAsyncSemaphore`; `ioDispatcher` is dropped for `@concurrent`; `Log.d` is an `os` `Logger`. `readerMemoryTrimRequestForAndroid` is not ported: `readerMemoryTrimRequest(for:)` maps `appBackgrounded` to dropping previews and distant pages (UI_HIDDEN) and `memoryWarning` to clear all (RUNNING_CRITICAL); the app target (lines 36, 46) wires it. `ComicPagePrefetchJobsTest`'s window-order test checks visiting order and the set of started jobs, not their start order: a `TaskScope` does not start tasks in launch order the way the Kotlin test's `UnconfinedTestDispatcher` does. Accepted. | Native counterparts that keep the Kotlin's cancellation and cache semantics, testable on the Mac. Decided by the slice 26 session (Opus) in the brief and after the review. |
| 2026-12-10 | Comic archives: zip through `readium/ZIPFoundation` 3.0.2 (MIT, module `ReadiumZIPFoundation`, the fork Readium already pins; declared `exact` and linked on every platform so the Mac tests run), RAR through `mtgto/Unrar.swift` 0.5.4 (MIT wrapper over RARLab's UnRAR 7.23 source, UnRAR licence; revision `7216007a`, checked against the tag). Both linked only into `FeatureReaderComics`. The UnRAR licence text goes into Open-source licenses (line 60). iOS also opens RAR 5 comics, which junrar cannot: accepted as a superset. | The user said "Yes, as proposed" to slice 25's gate proposal (Open questions, now answered). Upstream ZIPFoundation would clash with Readium's fork on package identity; UnrarKit's package support is a beta; libarchive would be vendored C. |
| 2026-12-10 | `FeatureReaderComics` archive engine. Archives are always app-owned files (imports are copied in), so `Context` + `Uri` become a file `URL` and an injected `cacheDirectory`; the content-URI copy cache (`ensureReadableArchiveFile`'s copy, the signature and TTL refresh, `queryArchiveSignature`) is not ported and its six tests are kept disabled by name; `cacheIdentity` falls back to `"<uri>::unknown::<pageCount>::<entries>"` for a missing or non-file record. The abstract `ArchiveComicPageSource` is `public final class ArchiveComicPageSource<Provider: ArchiveComicRecordProvider>` (`getPages`, `recordFor`, `knownRecordFor`, `entryNameFor`); `LocalComicPageSource` is the imported provider with a `makePageSource` factory, the downloaded provider is line 36's. `clearMemoryCaches` and `trimMemoryCaches` are `async throws`: the loader clears first, then the RAR cache under its lock. Zip: `ReadiumZIPFoundation` with UTF-8 names (Java `ZipFile`'s rule, the flag ignored), an archive with a name that is not UTF-8 refused as Java does, the CRC compared, the last entry of a duplicated name. RAR: names, flags and extraction through UnRAR's C API (`Cunrar`), headers read in list mode only, one process-wide `AsyncMutex` around every UnRAR session because UnRAR's error state is global (the cache-root lock taken first); the solid extraction cache keeps the Kotlin's folder, `.complete` marker and keep-two rule, and a completed extraction answers without opening UnRAR. The comparator and image filter follow Java string rules (ASCII digits, `Locale.ROOT` lowercase, UTF-16 order). The invalidation dispatcher's `observeInvalidations` is a hot per-observer `AsyncStream<Void>`, 16 buffered, no replay. | Native counterparts that keep the Kotlin's cache and cancellation semantics, testable on the Mac. Decided by the slice 25 session (Opus) in the brief; the zip name and lookup rules and the RAR locking after the review. |
| 2026-12-10 | `FeatureReaderEPUB` screens in three layers: a `@MainActor` navigator protocol (`EpubNavigatorDriving`) with the Readium Swift `EPUBNavigatorViewController` binding iOS-only and a fake in tests; `@Observable` owners for the Compose state and effects, their screen-owned tasks cancelled on dispose and retry; views that only bind. Taps decide with the navigator's resolved reading progression, as the Kotlin reads `fragment.settings`. A note Readium recognizes shows the card from the content Readium supplies; only plain anchors go through the extractor. | Lets the 6 instrumentation tests and the screen rules run on the Mac, as slices 50 and 51 did. The task lifetime, direction and note rules came from the review (slice 53). |
| 2026-12-10 | EPUB fonts are not copied into `ios/` (15 MB): `epubReaderFactory` takes an optional fonts directory URL and declares Android's seven bundled families from a plain table (variable roman and italic, Atkinson's four files) with `CSSFontFamilyDeclaration`; the app target (line 45) bundles `feature/reader-epub/src/main/assets/fonts/`. With no directory, Readium's six built-ins still work. The picker preview registers the file with Core Text, else the kit's text. | Keeps the repository small and the fonts in one place. Decided in the slice 53 brief. |
| 2026-12-10 | EPUB translation: line 53 only hides the chrome and feeds `TranslationSession` (selection follower, `withCurrentSelection`); the factory takes an optional overlay view over the session, which line 57 supplies with the card and sheet. | Keeps line 57 the owner of the translation UI. Slice 53 brief. |
| 2026-12-10 | EPUB curl snapshots draw the whole navigator view with `UIGraphicsImageRenderer` and `drawHierarchy(afterScreenUpdates: true)`, not `WKWebView.takeSnapshot` (both web views of a spread and the insets in one image). The 2 s deadline covers the location and the next frame, as the Kotlin's `withTimeoutOrNull`. | The coder's choice, accepted; the deadline from the review. Freshness of the painted snapshot is for the phone. |
| 2026-12-10 | EPUB text size: Readium Swift has no `useReadiumCssFontSize = false`, so the binding removes ReadiumCSS's `--USER__fontSize` rule and scales text through WebKit's text zoom, keeping the publisher's CSS. | The nearest equivalent of the Kotlin's configuration; to be checked on the phone with Original and Custom typography. |
| 2026-12-10 | An EPUB hydration failure (slice 52's opener throws while loading positions) shows `NotReadable` with no Try again, as the Kotlin's shared resolver filters retry for that failure; the slice 53 brief's "with its Try again" was wrong. The end-of-book tap at a note saves finished progress and requests completion, as the Kotlin's unguarded `onEndNavigationRequested` does. | The Kotlin is the specification; both found in the slice 53 review and fix round. |
| 2026-12-10 | `FeatureLibraryCovers` and `FeatureLibraryShelves` mappings. Files are file `URL`s; `PersistentRemoteCoverStore` takes `filesDirectory` and `cacheDirectory` in place of `Context`; its maps sit behind one Synchronization `Mutex`, never across an `await`, with one `AsyncMutex` per storage folder. The thumbnail reads raw ImageIO bounds (no EXIF orientation), samples by powers of two through `CGImageSourceCreateThumbnailAtIndex`, fits in Float maths without enlarging, draws with CoreGraphics at high interpolation and writes JPEG 0.95 through `writeFileAtomically`; a one-pixel sampled-size difference is accepted. `VisibleLibraryCoverRegistry` is `@MainActor @Observable` with only the resolved URI observed. `LibraryShelvesStateComputer` caches like `LibraryDerivedStateComputer` (content keys, 12-entry LRU, one `Mutex`). `LibraryShelfBrowserViewState` is `@MainActor @Observable` with a `Codable` saved form keeping the Kotlin's flat string list. The Recently finished label ports `DateUtils.getRelativeTimeSpanString` with `RelativeDateTimeFormatter` in the device locale, `.short` style, the past form kept at zero minutes. `LocalLibraryCoverGeneration` is a parameter for line 54, not a global. | Decided in the slice 17 brief; the label's style and zero rule from the review (P2, P3). Decided by the slice 17 session (Opus). |
| 2026-12-10 | `DataLocal` (slice 27). Import copies the picked file into an injected `importsDirectory` (the app passes Documents, which the Files app shows under yabai): through a staging copy in `cacheDirectory/local-import-staging/<UUID>`, probed there and moved into place only when the probe accepts it (a rejected file leaves the folder untouched), inside the source's security-scoped access. The copy keeps the source's file name; the same bytes under that name are the same document imported again (replaced, same id, `addedAt` kept), different bytes get `<stem> (2).<ext>` and so on; a file already directly inside the folder is probed in place. The database's `documentUri` holds the copy's name relative to the folder and the record's `uri` is resolved to an absolute file URL at hydrate, because an iOS container path changes across reinstalls; the item id is the Kotlin rule (`<prefix>-<hex Java hashCode>`) over that relative name. Removing an imported item deletes the app's copy where Android releases its URI permission. Covers live in `filesDirectory/imported-cover-cache` (Application Support). Import and removal share one import lock, taken before the cover lock. An entity declared in a document's internal DTD loses its text (javax keeps it): accepted. | The user chose copying (2026-12-07); a name-based identity replaces the Android URI, and an absolute path would break after a reinstall. Two different files with one name (`Vol 1.cbz` from two series) are realistic, so they must not replace each other. Decided by the slice 27 session (Opus) in the brief; the lock and cancellation rules after the review; the user can reopen them. |
| 2026-12-11 | `FeatureJournal` (slice 20). Depends on `CoreModel`, `CoreDatabase` and `DataRepository` (for `AsyncMutex`), not on `FeatureLibrary`: only the Android module's Compose files use it. Dates go through `CoreModel`'s `journalCalendar()` (now `public`, as is `periodBounds(period:nowEpochMillis:timeZone:)`): Gregorian, US rules, Sunday weeks, the device zone, with an internal zone parameter so tests pin `America/New_York`. Java's lenient `Calendar` is ported field by field, including the autumn clock change: an hour boundary rebuilt from wall-clock fields resolves a repeated 01:00 to standard time, as Java does, so a 00:30 to 02:30 session that night puts 1.5 h in hour 00 (Android's quirk, kept). `String.format("%.1f")` is Java's: half up on the shortest decimal form (`javaFixedDecimal` in `CoreModel`; 0.25 gives 0.3, 0.35 gives 0.4). `RoomJournalRepository` takes its two DAOs through protocols in `FeatureJournal` that the GRDB DAOs conform to; Kotlin `combine` is `combineJournalFlows` (no value before every input has emitted; the first upstream error ends it at once and cancels the others), computed off the main actor. The pure helpers the module's unit tests reach in Compose files (`journalYearMonthColumns`, `formatJournalCellMinutes`, `finishedItemsNeedingRating`, the rating editor's values and labels, `JournalFinishedList`'s lines, `shouldSaveJournalReview`, `millisUntilNextLocalDay`, `toReadableItem`) are in `FeatureJournal`; the views are line 58's. Ported from the Kotlin before refactor step 4; line 62 brings the step-4 changes. | The Kotlin is the specification; one target per Android module. The DST rule and the combine failure came from the slice 20 review, the rest from the brief. Decided by the slice 20 session (Opus); the user can reopen the DST quirk with an Android fix first. |
| 2026-12-11 | Library screens on the iPhone (line 54). `FeatureLibrary` declares its own paging source protocol and config (the shape of `DataRepository`'s `LibraryGridRootsPagingSource` and `LibraryGridPagingConfig`) and `LibraryGridPagingWindow` drives it: one load task per window generation owned by the window, the latest demanded index kept while a load runs, Room's refresh key `max(0, anchor - initialLoadSize / 2)` after an invalidation, a fresh invalidation subscription per `observe()`. Covers load through a cover image loader protocol in `FeatureLibrary`, reached through the SwiftUI environment with a default that loads nothing; `LocalLibraryCoverAsPrinted`, `LocalLibraryCoverGeneration` and `LocalLibraryTagSorting` are environment values. The source button is a leading slot the host fills with `SourceNavigationMenu`. The shelf placeholders use the system's spacing (inset 20, 14, grid-gap 16), not Android's 14/12. The rating badge uses `secondaryContainer`/`onSecondaryContainer` until the system has `secondary`/`on-secondary`. `LibraryScreenContentTypes` is not ported. | `feature:library` depends neither on `data:repository` nor on `feature:navigation` on Android, so neither may `FeatureLibrary`; the app target adapts (line 45) and assembles (line 46). The paging lifecycle rules come from the slice 54 review's two P1s. The spacing follows the rule that the system wins. Decided in the slice 54 brief and fix round (Opus). |
| 2026-12-11 | Library screens part 2 on the iPhone (line 55). Filters is the kit's full-height sheet with its own page stack (facet pages and Exact pages pushed inside it, a custom page range opening on its page); Sort and view the half-height sheet; the tag sort sheet content height, and a content-height sheet scrolls its body when taller than its container (in the kit, for every caller). Search is full-screen content the host shows from the tab bar's search role; edits go through at once, with no debounce, as the Kotlin. Filters' tag-sort long press addresses the real tag: a grouped value (a country, an era pile) offers it only when it stands for exactly one tag or location among the source's books. | The phone decisions of 2026-12-07 and the kit's sheet heights; the debounce was a brief error found against the Kotlin; the long press is the `LibraryTags` guideline's, and sorting a display label wrote a tag no book has (slice 55 review). Decided in the slice 55 brief and fix round (Opus). |
| 2026-12-11 | Library screens part 3 on the iPhone (line 56). The book page is the kit's full-height sheet with its own stack of related books, closed all at once by Close or a swipe down, its header supplied through an optional header view on `AppSheet`; a left-edge swipe steps back inside it (`AppInternalBackAction`). The series page wraps `LibraryScreen` and hides its header while a search is applied, the bar keeping the name. See all is a page pushed in the Library tab with the system bar (Back, the shelf's name, •••), the tabs in its content, and no search field: the tab bar's search searches the open shelf. Options with a slider are the half sheet, choice-only options a system menu (`AppNativeMenu`). | The book page and series decisions of 2026-12-07; See all had no phone design, so the existing rules for an opened page and for search were applied. The header and search rules follow the Kotlin route (slice 56 review). Decided in the slice 56 brief and fix round (Opus). |
| 2026-12-11 | Journal screens on the iPhone (line 58). `FeatureJournal` depends on `FeatureLibrary` and `YabaiUI`, as Android's `feature:journal` does. The day opens in the kit's half-to-full sheet with its own native page stack (`AppSheetNavigation`); the Finished screen is only the phone form, a cover-tinted bottom sheet, and its note is saved by an explicit close the host calls, not by the view disappearing. Derived journal models are retained per the Kotlin's `remember` keys, never recomputed in a view's body. | The phone decisions of 2026-12-07 and the `FinishedScreen` guideline; the close rule because a transient disappearance is not a close; the retention rule from the slice 58 review (a year calendar rebuilt the overview 365 times). Decided in the slice 58 brief and fix round (Opus). |
| 2026-12-11 | R catch-up part 1 (line 61). A Kotlin `requireNotNull` on a missing series policy (`seriesContainerId`, `buildSeriesContainer` for Grimmory or Local) is a Swift `throws` (`SeriesContainerError.missingSeriesGrouping`, checked before `.emptyIssues`, as Kotlin checks the policy before `first()`); the fixtures map it to `IllegalArgumentException`. Callers that pass a known server use `try?`. `SeriesGrouping` is a final class with identity equality, as the Kotlin class has. The Swift twins were removed, not kept as wrappers; callers in other targets were kept on their old behaviour with explicit source checks so line 62 does the reshaping. | The port has modelled Kotlin crashes in fixtures as throws since slice 1; a trap would make the fixture cases untestable. Keeping callers unchanged keeps line 61 small and reviewable. Decided by the slice 61 session (Opus). |
| 2026-12-11 | R catch-up part 2 (line 62). Kotlin's abstract `TypedRemoteSource<Request, Session>` is a Swift protocol with associated types whose extension implements `prepareConnect`/`prepareRefresh` by binding the typed preparation into a `RemoteSourcePreparation.Ready` value (request, active connection and two closures); Kotlin's `final` on those two cannot be enforced, so conformers must not reimplement them. `RemoteSource.sessionFlow` is a read-only `RemoteSourceSessionFlow` (synchronous `value` plus an async sequence) over the typed `CurrentValueFlow<Session?>`, with no forwarding task. `RemoteItemLocalAvailability` takes `documentReadCaches: [SourceType: any RemoteDocumentReadCache]` (Kotlin's keyed map) over the existing small protocol in `FeatureDownloads`. Small review findings in tests or reports may be fixed by Claude directly as the slice's fix round. | Keeps the typed request and session on each server's side without casts, as the Kotlin does, and adds no target dependency. Decided by the slice 62 session (Opus). |
| 2026-12-11 | `FeatureLists` (slice 21). Depends on `CoreModel`, `CoreDatabase`, `FeatureLibrary` (the Android module's own dependency) and `DataRepository` (`AsyncMutex`). Store DAOs are protocols in `FeatureLists` whose observations are associated `AsyncSequence` types, so production code does not import GRDB. `ListsRouteState` is a `@MainActor @Observable` class; Compose's `Saver` is a `Codable` `Snapshot` with the same three fields. Kotlin `Pair` keys are `ListsPair` (a tuple cannot be `Hashable`). CBL import keeps Kotlin's regex tokenising (it accepts fragments, duplicate attributes and only five named entities, which a whole-document `XMLParser` pass would reject) and decodes text through `XMLParser` with external entities off. | Each keeps the Kotlin's observable behaviour on the inputs its tests and real `.cbl` files use. Decided by the slice 21 session (Opus). |
| 2026-12-11 | Lists screens on the iPhone (line 59). `FeatureLists` depends on `YabaiUI`, as Android's `feature:lists` does. A place page always shows tiles in the library grid (three Small columns), never rows; a list's page and the editors are pushed in the Lists tab; Add to list and a rule's value sheet are content height, What Lists shows and the rule picker half to full; New list, Save as list, Rename and the delete confirmations are the kit's dialog card. Pin and Hide act on every selected list, whichever place it was picked in. Captions are retained in the owner, never derived while drawing. | The `ListsScreen` guideline ("Every place shows covers ... never rows", its iPhone section) and the sheet heights of 2026-12-08; the sheets the guideline does not size were given the nearest existing height. The selection rule follows the Kotlin route (slice 59 review). Decided in the slice 59 brief and fix round (Opus). |
| 2026-12-12 | Reader persistence in `AppCore` (line 29). `RoomReaderSessionStore` launches its queued writes on the caller's `TaskScope` under two store-wide `AsyncMutex`es (progress, session) as Kotlin's two `Mutex`es, tracks each write so `flushPendingWrites` joins them (repeating until none remain; a joiner's cancellation leaves the writers alone), and runs hydration, seeding and compare-and-replace in the caller's task. Its DAOs are reached through two narrow persistence protocols over the `CoreDatabase` DAOs. `AppCore` depends on `CoreCommon`, `CoreDatabase`, `FeatureReaderCore` and `FeatureReaderComics`. | The Kotlin's write ordering kept exactly; the edges are the ones `source:core` and `app` use, `AppCore` sitting above the features. Decided in the slice 29 brief (Opus); the review found no reason to reopen it. |
| 2026-12-12 | App state in `AppCore` (line 30). `AppUiState` and its small types are `Sendable`, `Hashable` value structs with Kotlin's defaults; `var` fields stand in for `copy`. `RemoteItemScopeIds` keeps Kotlin's single last-list cache but keyed by content equality of the items array (Swift arrays have no identity), each set computed at most once per entry under a `Mutex`; tests read the entry and a computation count where Kotlin uses `assertSame`. `AppPendingRemoteSyncItem.sortKey` is stored at init and the fields it is built from are `let`, so it cannot go stale. Omitted Kotlin default arguments of the two local-state updates are `nil` (an explicit empty set stays empty). `AppToasts` is a caseless enum. | Kotlin's results kept without a forty-parameter `copy`. Decided in the slice 30 brief (Opus); the immutable key inputs by the coder, after the other comparison run was found to leave the key stale. |
| 2026-12-12 | Covers in `AppCore` (line 31). The `source:core` cover contracts sit beside line 62's server contract; `SourceCoverRepository` is a final generic class over a `SourceCoverDriver` (naming, legacy names, download), so cache and failover cannot be overridden. `RemoteCoverController` and `AppCoverPreloadController` are `@MainActor`, sharing `VisibleLibraryCoverRegistry`'s actor so lookups and state changes stay ordered; their synchronous first part runs before they return (Kotlin's main-immediate scope) and only storage and fetches go on the caller's `TaskScope`. The cached lookup reads file metadata on the main actor as Android does. The PDF cover renders through PDFKit and CoreGraphics like `FeatureReaderPDF`. `AppCore` depends on `FeatureLibraryCovers` and `DataLocal`. | The Kotlin's ordering kept without locks around the registry; parity on the main-thread file checks, which only a measured cost would change. Decided by the slice 31 session (Opus) from the coder's choices and the review. |
| 2026-12-12 | `AppKavita` (line 39). Kotlin `internal` in `source:kavita` stays `internal` (one module, one target), public stays public, and what the app target builds (the credential store and its init) is public; tests use `@testable import`. The credential store is `KeychainKavitaCredentialStore` over `KeychainCredentialStore` (account `unified_reader_kavita_credentials`, extra field `api_key`). `KavitaApiFactory` is a protocol plus a closure-backed struct. The sync service drops `workDispatcher`: `sync` and `fastSync` are `nonisolated(nonsending)`, the work runs in a `@concurrent` function and yields its steps into an `AsyncStream` that the method drains on the caller's isolation before returning, failure included. Request concurrency is a bounded task group keeping input order. | The Kotlin's observable contract (progress on the caller, in order, all before return) without a dispatcher. Decided in the slice 39 brief (Opus); the review found no reason to reopen it. |
| 2026-12-12 | A cancelled HTTP request is cancellation: `CoreModel`'s `isCancellation` is true for `CancellationError` and `URLError(.cancelled)`; `runSuspendCatching` throws `CancellationError()` for both, and every catch that Kotlin guards with a `CancellationException` rethrow uses `isCancellation`. This changes `runSuspendCatching` for every caller in the package. | Ktor throws `CancellationException` for a cancelled request and Kotlin rethrows it everywhere; URLSession throws `URLError(.cancelled)`, also when the surrounding task is cancelled. `DataKavita` and `DataGrimmory` already treated it so. Found by the slice 39 review (a cancelled sync could still write the catalog and mark progress FAILED). Decided by the slice 39 session (Opus). |
| 2026-12-12 | The app theme on iOS (line 44). A `ThemeMode` resolves to a generated `AppTheme` through its design-system id, never through transcribed Kotlin schemes; a mode whose id the tokens lack takes Kotlin's `else` branch (dark → Graphite, light → Paper), so the three missing themes appear by themselves after the next `gen-tokens.py` run. The resolver and the root modifier `.unifiedReaderTheme(mode)` live in `FeatureSettings` (`YabaiUI` cannot import `ThemeMode`); the semantic colours and the Material type scale and shapes live in `YabaiUI`. The root sets `preferredColorScheme` only for fixed modes (System passes nil and keeps following the phone). The sync and source semantic families wait for their palette roles; nothing is synthesized. Where a token and the Kotlin derivation differ, the token wins. | The tokens are the authority (`CLAUDE.md`, "UI work"); the fallback is the Kotlin's own rule and needs no change when the themes land. Decided in the slice 44 brief (Opus); the review found no reason to reopen it. |
| 2026-12-12 | Navigation, preferences and tags in `AppCore` (line 32). The active route is stored over `StartupPreferences` (suite `unified_reader_active_route`, Kotlin's keys) except the series selections, one key per source named `selected_series_key_<SourceType raw value>`, so `AppCore` names no server; the Kotlin's removals of keys only older Android versions wrote are left out. A controller that persists a user's choice writes through one `SerialWriter` (`CoreCommon`, `package`) per owner on the caller's `TaskScope`, so writes reach the store in call order, as Kotlin's main-immediate `viewModelScope` launches do; a cancelled observation never updates state (checked on the main actor). The tags owner is `@MainActor @Observable`. | No iOS install has the old keys, and keyed names keep server names out of `AppCore`. Independent tasks per call let two quick choices land in the wrong order (slice 32 review). Decided by the slice 32 session (Opus); the serial writer from the fix round. |
| 2026-12-12 | Library state in `AppCore` (line 33). Kotlin's identity checks on the catalog lists (`===`, for the recompute and retained-presentation signatures) become two internal `CatalogListIdentity` tokens on `AppUiState`, renewed when the `libraries` or `items` buffer changes and on every catalog replacement; `==` and `hash(into:)` leave them out, so equal states stay equal and hash alike. A cached grid window keeps its database invalidation tracking while no screen observes it, as Room's pager does. `AppLibraryStateRecomputeCoordinator` and `AppCatalogStateCoordinator` are split by the 250-line rule. | Swift arrays have no identity; the tokens keep the Kotlin's scheduling without making state equality depend on it (slice 33 review P2). Decided by the slice 33 session (Opus) from the coder's design and the review. |
| 2026-12-12 | Reader actions in `AppCore` (line 36). Where Kotlin's main-immediate launch finishes without suspending (a completion with no list or series lookup, a progress pull with no session, an empty download batch), Swift finishes before the method returns; the progress-sync contract gains `completesSyncImmediately(item:)` so the coordinator can tell. A RAR invalidation makes the old solid extraction ineligible synchronously (a per-root generation in the cache key) and deletes it later on the application scope. `SourceComicPages` is a class-bound protocol, not a wrapper. | Keeps the Kotlin's order of effects (slice 36 review). Decided by the slice 36 session (Opus) from the coder's design and the review. |
| 2026-12-12 | Lists integration in `AppCore` (line 37). The lists owner's five eager flows are one `observeLists` the caller runs on its `TaskScope`, with the Kotlin's first values (`shelves` and finished lists nil until the database answers); device writes share one `SerialWriter`; server changes run on one serial writer per store (source and list kind), so a slow server never holds up another's change. A state error from a server's list adapter is `ListsError.illegalState` with the Kotlin's message (the toast's reason). Accepted deviation: a server change that fails before any suspension (a session gone while New list is open) reports its failure one main-actor turn after the call returns, not before. | Keeps the Kotlin's order where it is visible; the deviation's toast is the same, and making it synchronous would need a synchronous session check in the source-neutral contract (slice 37 review, finding 6). Decided by the slice 37 session (Opus) from the coder's design and the review. |
| 2026-12-12 | The state owner in `AppCore` (line 38). `AppViewModel` is a thin `@MainActor @Observable` owner over `AppStateServices` (collaborators passed in, built by line 45) and small per-job types; Kotlin's `init` is `start()`, run once by the caller, and `onCleared` cancels the owner's scope. Where Kotlin's main-immediate launch does work before its first suspension, the Swift collaborator exposes a synchronous begin step that runs before the method returns and an async remainder on the owner's scope (read status, connectivity probes and retry, source sessions, network baseline, comic preferences). A source health check answers `beginCheck()` with an immediate result when it knows synchronously (no stored session). The owner does not hold the lists model. | Keeps the Kotlin's order of effects (slice 38 review: a deferred read-status write lost marks and reversed undos; a no-session retry stayed Checking). Decided by the slice 38 session (Opus) from the coder's design and the review. |
| 2026-12-12 | The app's dependency assembly (line 45) is a package target `YabaiApp`, tested on the Mac with `kit-test.sh`; the Xcode app target `ios/Yabai` stays a thin shell (line 46 or phase 3) that builds one `YabaiAppGraph` from a `YabaiAppConfiguration` and awaits `start()`. The graph builds each Hilt `@Singleton` once; per-server Hilt maps are `SourceType`-keyed dictionaries. Construction starts only the stores' own collectors (preferences, comics session), as Android's eager singletons do; `start()` starts the app's observers and the owner. Stale RAR solid extractions are invalidated and deleted at every start (answers the slice 36 open question). Background downloads stay on the in-process scheduler (open question kept). | No Xcode project can be made here without new tools, and a package target keeps the wiring testable; the shell's `@Main` adds no logic, so the 2026-12-06 "thin app target" holds. The RAR cleanup costs one re-extraction per launch and only touches disposable files. Decided by the slice 45 session (Opus) from the brief, the coder's design and the review. |
| 2026-12-12 | The Xcode app project (line 46) is written by hand and kept minimal: `ios/Yabai.xcodeproj` (object version 77) with one target whose sources are the file-system-synchronized folder `ios/Yabai/`, so adding a Swift file needs no project edit; it links only `YabaiApp`, takes `Yabai/Info.plist` merged into the generated plist, and copies the EPUB fonts from the Android assets by folder reference (no copy in `ios/`). Builds run offline: `-disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile -clonedSourcePackagesDirPath YabaiKit/.build`, with the project's own `Package.resolved` a copy of the package's. The screens' hosts, the frame and the bootstrap live in `YabaiApp`, not the app target; the shell is one `@main` file and an orientation delegate. Signing is automatic with no team, for the user to set on their Mac. | No project generator is installed and none may be added; a synchronized folder keeps the hand-written file from growing with every source file, and hosts in a package target are tested on the Mac. Decided by the slice 46 session (Opus). |
| 2026-12-12 | The iPhone tab bar tints the selected tab with the selected navigation item's content colour (`onPrimaryContainer`, `onPrimary` for character themes), not the selection pill's colour (`primaryContainer`). | On iOS the tint colours the icon and label; the pill colour made the selected tab almost invisible on Paper in the simulator. Found and decided by the slice 46 session (Opus); the `AppTabBar` guideline should say so (Open questions). |
| 2026-12-12 | Source lifecycle in `AppCore` (line 35). `CoreCommon`'s `AppStartupTasks.initialize()` is `async throws`. `AppDispatchers.io` is not ported (the work runs `@concurrent`). Kotlin's `coroutineScope { async … await }` becomes a task group in which an ordinary child failure cancels the siblings at once but a child's own cancellation surfaces only at its await, in launch order; `collectLatest`'s per-value child becomes a lookup task whose own cancellation does not end the observation, and a queued value is dropped once the scope or the observer is cancelled. | Kotlin's structured-concurrency semantics (slice 35 review: a reader cancellation otherwise left the catalog hydrated and empty). Decided by the slice 35 session (Opus) from the coder's design and the review. |
| 2026-12-12 | Pending uploads in `AppCore` (line 34). Kotlin's `debounce` and throttle clocks become `AppCore`'s injected epoch clock and an injected millisecond sleeper. An explicit flush on a journal with a current value runs keys, the open-book hold and the attempt record before it returns (Kotlin's main-immediate `first()` does not suspend); on a journal that must emit first, the hold check waits for that value. A cancelled push request, thrown or returned in a failure list, is cancellation in both `DataRepository` push paths. `AppPendingProgressFlushCoordinator` is split into the observation and the flush. | Keeps the Kotlin's order of effects (slice 34 review P2: otherwise a same-turn reader exit pushed twice) and the 2026-12-12 cancellation row. Decided by the slice 34 session (Opus) from the coder's design and the review. |
| 2026-12-12 | Translation and Downloads UI on the iPhone (line 57). Downloads is the kit's half-to-full sheet and a row opens the book page over it (`onOpenBookPage` at once; the Kotlin's after-close action kept for a host that closes first); the host passes an `Equatable` `itemsRevision` so rows re-resolve when the library changes. The card is `AppAnchoredCard` at the selection, the sheet `AppFloatingPanel`; Open in… is the system share sheet with the translated text. Apple's download prompt runs through `SwiftUITranslationModelPreparer`: one request at a time, a host attached once (`.translationModelPreparer(_:)`), no host fails at once with `noHost`, a prompt task that ends without the caller cancelling fails with `promptEnded` so the card offers Try again. `TranslationService.refreshInstalledLanguages()` rereads the installed languages when Settings › Translation appears or the reader opens, and on return to the app while Settings › Translation shows, because a language can be removed in the iPhone's Settings. | Apple downloads only from SwiftUI and manages the files itself; the review showed the waits and stale lists these rules prevent. Decided by the slice 57 session (Opus) in the brief and the fix round; the user can reopen it. |
| 2026-12-12 | Settings and first launch on the iPhone (line 60). The hub is the Settings tab with no title and no update rows; pages are pushed (`AppScreenHost`) with Back and the system's back swipe; the host keeps `page` and restores it by `page?.key`, and the views keep their own sub-state only while alive: restoring first launch's pending sign-in and the pages' sub-state (filter tab, Edit open, password shown, failures expanded) after the process is killed is not ported. The licences page shows what the iPhone app bundles, not the Android file: Manrope, Material Symbols and every package a library product links, each licence verbatim from its source (`ios/YabaiKit/Sources/FeatureSettings/THIRD_PARTY_NOTICES.md`); a new linked package must add its notice there. `AppTextField(contentType:)` gives the sign-in fields the system's saved passwords. The Files picker is `.filesImportPicker(isPresented:onPick:)` (one file, any type, the URL passed on unchanged). | iOS keeps view state across rotation and rarely restores a killed process; a notice list must match the binary it ships in. Decided by the slice 60 session (Opus) in the brief and after the review; the user can reopen it. |
| 2026-12-12 | Phone wording for translation: every "tablet" in `TranslationCopy` reads "iPhone" ("On this iPhone", "This iPhone", "…so this iPhone translated."); the download heading is "Download" and the body "A one-time download. After that it works with no internet." (Apple shows its own size); Settings › Translation has no Remove button and the caption "To remove a language, open the Settings app › Apps › Translate."; a failed Keychain write says "Couldn't keep the key on this iPhone. Try again." (no Kotlin twin). The `tablet_android` icon stays until a phone icon is added to the drawables. | "This tablet" is wrong on a phone, and the 30 MB figure was ML Kit's. Proposed by the slice 57 session; slice 18 left the phone wording to line 57. The design system still says the tablet wording (Open questions). |
| 2026-12-11 | Stump is removed from yabai: the port keeps Kavita and Grimmory (BookOrbit after the port). Line 42 (`AppStump`) is dropped; line 63 removes the ported Stump Swift after the Android removal (`claude/remove-stump`) is merged; stored Stump rows fall to the unknown-source guard. | The user's decision, relayed by the Android removal session to the dispatcher; the user then said yes to this plan change. |
| 2026-12-12 | `KavitaPageSource` (line 40): a chapter-dimensions request still running when `clear()` is called is cancelled and its result dropped, even if it succeeds; Kotlin cancels the `Deferred` but a body that returns anyway still writes the cache. | With a real server both cancel the HTTP call (Ktor throws `CancellationException`, URLSession `URLError.cancelled`), so they differ only when the response completes at the same instant as `clear()`; the Swift keeps no stale dimensions. Found by the slice 40 review; accepted by the slice 40 session (Opus) rather than porting the race. |
| 2026-12-12 | Server sync progress through the public `RemoteSource` (lines 40 and 41): `executeSync` on `AppCore`'s `RemoteSource` is a plain `async` requirement, so the server's `onProgress` runs off the caller's actor when reached through it (direct calls to the sync service keep the caller's isolation). | `RemoteSourceConnectionController` already hands off-actor reports to the main actor, so no update is lost; making the contract `nonisolated(nonsending)` would change `AppCore` and both servers for no visible gain. Found by the slice 41 review; accepted by the slice 41 session (Opus). |
| 2026-12-12 | Line 43's Grimmory delete test ("delete grimmory local file removes downloaded state") waits for the refresh to finish and the delete action to appear before deleting, where Kotlin deletes as soon as the downloaded ids match. Accepted as the Swift stand-in for Robolectric's looper idle (Kotlin's `waitForUiState` drains the main looper between polls). | The review showed that deleting mid-recompute leaves the Local file-location facet; a user cannot reach that state, because the delete action appears only after the refresh. If line 46 offers delete earlier, revisit (`AppLibraryStateRecomputeCoordinator`). |
| 2026-12-13 | After the slice queue: one phone walkthrough (`ios/reviews/phone-walkthrough-1.md`, 21 findings), then fix lines 66 to 73 from it, then a second walkthrough (line 73). | The user's order: first see the whole app on the phone, measured, then fix in small slices. |
| 2026-12-13 | **Replaced on 2026-12-28 (search has no tab).** Search stays a fifth item inside the tab bar for now (walkthrough 1, finding 8), not the separate round search button `layout.md` asks for. | The user: fine for now. Revisit later; no line. |
| 2026-12-13 | The In progress shelf counts and shows the book on the reading card too (walkthrough 1, question 6). | The user's choice; line 72 checks what Android does. |
| 2026-12-13 | On the iPhone a swipe from the screen's left edge always leaves a book, and the status bar hides while reading whatever the immersive option says (walkthrough 1, questions 4 and 7). | The user confirmed what `layout.md` says; line 69. |
| 2026-12-13 | Tapping the selected Library tab on the iPhone scrolls the library page (home, a series, or the shelf's See all page) to its top; it still runs the selection Library ran before (so a pending book open is cancelled, as Android does). Other tabs are unchanged. | Android has no tab bar: picking the source again in its rail or drawer keeps the grid where it was. The system tab-bar convention on iOS wins here (walkthrough 1, finding 14); decided by the slice 68 session. The user may veto it. |
| 2026-12-13 | The app accepts `-YabaiSeedSyntheticLibrary <count>` in every configuration (Release included, for measuring): it seeds two offline synthetic catalogs only when the database holds no book and no local import, checked inside the writing transaction, and does nothing otherwise. Only Xcode and XCUITest can pass a launch argument. | Line 68 needed a large library on the simulator, measured on a Release build, without a server or the user's data. |
| 2026-12-13 | The readers' left-edge strip on the iPhone is 20 pt in window coordinates, one definition for the EPUB and the comic (`ReaderLeftEdge`); a rightward move past 8 pt from it leaves the book (also right to left), below that the page keeps the touch. The immersive option no longer decides the status bar on the iPhone: it only chooses who draws the reader's top bar. | `layout.md`, The iPhone, and the user's answers of 2026-12-13 (walkthrough 1, questions 4 and 7); line 69. 20 pt is the system's edge width the old touch code already used. |
| 2026-12-13 | The iPhone's library starts at Small (96, three columns); no migration of the old Large default (line 71). The Kotlin's 176 stays as the Large size, the image-variant threshold and the sanitize fall-back. | `layout.md`, Covers. The codec never stores the default (it removes the key at the default), so a phone showing Large had nothing stored and now reads Small; a Large chosen on purpose was stored the same way and cannot be told apart, and the only user never chose it (walkthrough 1, question 1). Choosing Large now stores 176. |
| 2026-12-13 | The iOS launch screen is the static resting pose of the splash on the device's light or dark appearance (Paper or Graphite), like Android's splash before 13; the app icon is the Android adaptive icon, upscaled from its 432-pixel foreground (line 71). | iOS launch screens cannot animate or read the saved theme. No new design (the line's rule); a sharper icon needs a larger source from the design system. |
| 2026-12-13 | In progress on the iPhone (line 72): the strip shows the reading card's book too (in shelf order; a reading-order card beyond the first twelve takes the last slot), and the tab shows whenever In progress has a book. Which books are In progress stays the Kotlin's rule (just-started books are left out). | The user's choice for question 6. The Kotlin leaves the card's book out of the strip and hides a card-only tab. The 8 vs 9 the user saw came from just-started books, not the card (Status, slice 72); widening the rule would let a book opened once take over the reading card, so it waits for the user (Open questions). |
| 2026-12-13 | The book page's pinned header shows the book's title once the hero's title has scrolled out (line 72). | Walkthrough 1, finding 17: an empty glass band under the handle. `titles.md`: "Close, and the title where the sheet has one". The tablet's header scrolls away untitled; on the iPhone the sheet keeps Close pinned. The design system's book page should say so (not edited by this lane). |
| 2026-12-13 | `computeQuick` stays on the main actor in `AppLibraryStateRecomputeCoordinator.updateState`; only pure snapshot work (`AppCatalogSnapshotMerge`) runs before the main-actor hop in `observeCatalog`. Line 66's text ("the Kotlin computes off the main thread") was wrong for this path. | The Kotlin collects the catalog on the main thread and runs `computeQuick` inline (`AppLibraryStateRecomputeCoordinator.kt:209-213`); only the full `compute` and the off-main servers' shelves run in the background. Moving it would change when callers see a coherent state. Decided by the slice 66 session (Opus); the cost is cut instead (line 67 continues). |
| 2026-12-13 | Performance benchmarks are Swift Testing tests behind `.enabled(if: YABAI_BENCHMARKS=1)`, run serially (`--no-parallel`) and never in the normal suite; each prints its median and asserts a generous bound with a thread-CPU limit. | A 20,000-item benchmark in the normal run held the main actor for seconds and failed 28 unrelated checks in `AppCoreTests` (slice 66 review). |
| 2026-12-13 | `AppStatePublication` gives one `AppUiState` two observation keys. `uiState` fires on every change; `routeState` skips changes confined to raw progress, the journal snapshot and the pending-sync summary while a reader is open and no Finished sheet is shown. The app's navigation (root, route, scaffold, top bar, reader destination, journal warmup) reads `routeState`; Lists effects, the Journal and Settings read `uiState`. | A page turn rebuilt the hidden library behind the reader (walkthrough 2, finding 7). Compose skips unchanged inputs; Swift's Observation fires on any write. Decided by the slice 76 session (Opus); the review traced each narrowed read. |
| 2026-12-13 | The In progress shelf leaves out just-started books (under 1 %, or page 1 of several), as on Android; Filters' In progress keeps counting every started book, so the two counts may differ. | The user's answer to the open question from slice 72. Counting them would also let a book opened once take over the reading card. |
| 2026-12-13 | Search keeps no debounce and publishes its quick state synchronously on the main actor; line 67's "debounce as the Kotlin does" was wrong. The cost is cut with caches instead. | The Kotlin passes every keystroke straight to `updateState` (`AppViewModel.kt:220`, `AppLibraryBrowseController.kt`), which runs `computeQuick` inline. Decided by the slice 67 session (Opus). |
| 2026-12-13 | When the library's heading row is too narrow for the heading with its count, Filters and sort at their whole labels, the count moves onto its own line under "All books"; Filters and sort keep their whole labels; if even then Filters does not fit, its slot scrolls sideways (the Kotlin's rule). Reader sheets show one header with one Close, pinned above their scrolling rows. | The user's choice (option A of three: count under the title, an icon-only sort chip, or the Kotlin's shrinking Filters), relayed by the dispatcher, after slice 75's review showed Filters at 0 pt on 375 and 393 pt phones with a filtered count. Recorded in `docs/design/system` (`LibraryHome`, `AppSectionHeading`). |
| 2026-12-13 | EPUB restore (line 74): the first location Readium has computed (it has a position) opens the book through the first-location path, as the Kotlin does (no save, no completion; leaving untouched keeps the saved place). If a plain saved paginated locator lands on another screen than its progression points to, the restore is retried once with a temporary locator in the middle of that screen (the stored CFI and progression stay); a deadline (1.5 s after a mismatched report, 10 s with none) always clears the opening layer. Chapter-edge reports are held back only for a pending turn or jump, with a short deadline. Slide taps all go to the navigator (Readium refuses a move while moving), curls keep their mutex. | The first filter waited for an exact screen and hung the reopen on the simulator when Readium landed one screen early (a stale width or a shorter layout at restore, per the review's run of Readium's own snapping script). Readium Swift starts `currentLocation` as the initial locator, which has no position, so a sample before its first computation must not move the label. |
| 2026-12-13 | Reader VoiceOver order (line 74): the bars keep coming after the page; only the title and subtitle are combined into one element. | Every bars-first ordering tried on the simulator (`accessibilitySortPriority` on the content, the whole chrome group, or the top bar with the page in a full-size container) made the bar buttons unhittable for XCUITest's accessibility hit test, so presumably for VoiceOver touch too. Reachable buttons matter more than the order. The settings labels stay as on Android, which itself says "Reader preferences" (EPUB) and "Reading settings" (comic). |
| 2026-12-24 | The icon set is generated from the Kotlin names and Loop's drawings, not from Android drawables. | Both apps then draw the same glyph for the same action, and the prototype is the one source. |
| 2026-12-24 | Follow device means Paper or Graphite on the iPhone, as before. Wallpaper colours stay Android only. | iOS has no wallpaper palette to read. |
| 2026-12-25 | Good design and UX come before a 1:1 match with Loop. | The owner: "it is not important to be 1:1 with design, good design and ux is more important". |
| 2026-12-25 | The Journal's panels keep their own dark light in every theme; High Contrast draws them black. | One set of contrast checks instead of one per theme, and Loop does the same. |
| 2026-12-25 | A comic's bars, strip and status bar are dark in every theme, drawn from the theme's inverse colours. Its panels keep the theme. | A comic's page is near-black everywhere, so light bars glowed around it (review finding 8). Same on Android. |
| 2026-12-25 | A book that can't be opened offline fades to 60%, and VoiceOver says why. Downloaded, local and series items never fade. | One look says what can be read now (finding 11). |
| 2026-12-25 | Sort has a direction. A second tap on the same sort reverses it, the panel stays open, and each source keeps its own. | Finding 20. Old saved sorts read as the natural order. |
| 2026-12-25 | Library, Language and Mood values are ranked by their books once, when Filters opens. | A pick changes the counts, and a reordered list moves values from under the finger (finding 22). Same on Android. |
| 2026-12-25 | An EPUB or a comic opens Finished on the turn after its last page: a tap, a swipe, a pull up in Scroll, or an EPUB's ✓. Reaching the page only saves the book as finished. PDF always worked this way. | The owner chose it over the choice of 24 October: the last page can be read first. Same on Android, and as Loop has it. |
| 2026-12-25 | A control that follows a finger inside a scrolling page uses `AppHorizontalScrub`, not `DragGesture(minimumDistance: 0)`. | A vertical swipe over the reader's text panel changed the text size from 100% to 125%. Offscreen renders can't show this: check it on a simulator. |
| 2026-12-25 | A catalog snapshot read before an import or a removal keeps its remote half and takes the current imports. | Dropping it was rejected: it would also hold back the server's books and a theme change, and while covers are being made for many imports every snapshot is a little old, so the library could stay empty until they are done. |
| 2026-12-26 | The Library heading's menu is the kit's own (`LoopMenu`), in a system popover, not the system's `Menu`. | The system's menu sets its own type and has no place for a count beside a name. A trial on a simulator showed the popover right under the heading, close to Loop and Android; only its small arrow stays the system's glass, and nothing SwiftUI offers colours it. |
| 2026-12-26 | One meaning of In progress everywhere, the shelf's: never opened or only just opened is Not started. This replaces the row of 2026-12-13 that let Filters count every started book. | The menu's number and the shelf's stand on one page. Same on Android, the owner's OK there. |
| 2026-12-26 | A series opened from a list shows all its issues; the Library's filters are set aside, unsaved, and come back when the reader leaves the series. | With the Library on In progress, a finished series opened empty. Android does the same and should follow. |
| 2026-12-26 | Sheets stay the kit's own, in a transparent full-screen presentation; the system's `.sheet` is not used. | The system's sheet cannot move the page behind a full-size sheet as Loop does, nor open a book from its cover. A trial showed that the presentation and the page can be moved by Core Animation as pictures, on one clock. |
| 2026-12-26 | A page behind a sheet is moved by animations only; its layer keeps no transform. | Safe areas, touches and VoiceOver frames are measured through a real transform. With one, the Library's bar went under the clock when the keyboard closed. |
| 2026-12-26 | The page behind comes to rest under the clock, not at the top of the screen as on Android. | Its edge would cut through the clock. |
| 2026-12-26 | A search suggestion from a section the reader has hidden applies, and its chip shows. | Since slice 1 a pick in a hidden section has its chip and its count. Android's tap does nothing; it should follow. |
| 2026-12-27 | On the iPhone on its side, Pages opens at the right edge like the settings, with three columns; the title keeps its second line there. | One place for panels in landscape (decision of 2026-12-07); the bar is as high with one line as with two. |
| 2026-12-27 | The bars of all three readers are not an accessibility group. | See the status entry of the same day: a group past the safe area hides its buttons from VoiceOver over a scroll view. |
| 2026-12-26 | The rows of a sheet fade in with the system's offset and opacity, not a modifier of our own. | Ours was worked out on the main thread for every frame. |
| 2026-12-26 | The new Library's header lies behind the scrolling list and follows it by `onScrollGeometryChange`. Not a row of the page held by `visualEffect`. The owner saw no difference on their iPhone (27 December). | In the trial neither showed a gap, but the page stalled on every throw back to the top, and it needs a second header for the bar. Android is built the same way. |
| 2026-12-27 | The clock over the Library's colour is made white by a second, clear window that takes no touches. | The page has no navigation bar, and `preferredColorScheme` would turn the whole page dark. |
| 2026-12-27 | On an iPad with the rail the colour begins below the clock. | White on the pale rail can't be read, and iOS has one colour for the whole status bar. |
| 2026-12-27 | A touch that catches a running throw never opens a book; decided when the finger comes down. | Android's rule. Within a twentieth of a book the pile counts as lying still, or a tap after every swipe would be lost. |
| 2026-12-26 | The pile of covers runs on its own frame clock, not on SwiftUI's animations. | A finger has to catch it halfway, and covers and colour need one position in one frame. |
| 2026-12-28 | Search has no tab and no button in the bar. It is a page of the Library (from the group with Filter and Sort) and of Lists (its field). On a tablet it lies in the list, not in a panel over it. | The owner: "I don't need a separate tab. That's not a very popular scenario", and on the mockups "Yes, built it. In the list". Both apps. |
| 2026-12-28 | Lists doesn't make room for the keyboard. | Making room laid the folders out again, and on an iPad a page could keep that room after the keyboard had gone. A drag on the results closes the keyboard, so every row can be reached. |

Library choices are proposals until the slice that first needs each one checks the current version and licence:
Readium Swift toolkit (EPUB; checked and added 2026-12-09), PDFKit (PDF), GRDB (SQLite; checked and added 2026-12-08), ZIPFoundation (Readium's fork) and Unrar.swift (comics; checked and added 2026-12-10), URLSession
(network), Apple's Translation framework plus DeepL (translation). Pure-logic targets take no third-party code.

## Model comparison (2026-12-06)

Each model ported `core:model` (31 Kotlin files, 3,468 lines, 80 tests) from an identical copy with the same
prompt and `ios/AGENTS.md`, at high reasoning effort, one run each. All four finished with their own tests
passing, so passing tests did not separate them. Each port then got a blind review against the Kotlin, and all
four got the same 16 probes built from the reviews' findings (14 with an expected value).

| Model | Time | Tokens | Source lines | Tests | Kotlin tests ported faithfully | Review grade | Value probes passed |
|---|---|---|---|---|---|---|---|
| GPT-6-Astra | 25 min | 176k | 4,895 | 103 | 78 of 78 portable | A− | 11 of 14 |
| GPT-6.2-Astra | 21 min | 184k | 3,603 | 91 | 77, 1 weakened | A− | 10 of 14 |
| GPT-6.2-Sol | 19 min | 237k | 4,202 | 94 | 78 of 78 portable | A− | 9 of 14 |
| GPT-6-Sol | 20 min | 187k | 2,382 | 87 | 76, 2 weakened | B | 4 of 14 |

What decided it:

- **GPT-6-Astra** missed only on exotic input: decomposed "ё", halfwidth katakana (all four missed that one) and
  the order of one set. Nothing on ordinary data. It mirrored every test file and was the slowest.
- **GPT-6.2-Astra** had the best error handling (throws instead of traps) and ordered enum maps, but two slips on
  plain data: it merged the Kavita and Stump container builders, so Stump containers gained locations, and it
  trimmed both ends where Kotlin trims one, which changes a description snippet.
- **GPT-6.2-Sol** was fastest but missed a plain-data case ("5th century BCE" is not seen as an era), the Greek
  final sigma, and string keys that differ only in Unicode form.
- **GPT-6-Sol** compared text by character cluster instead of UTF-16 unit throughout, parsed timestamps
  differently, squeezed the tests into five files and left a protocol default that silently does nothing.

Limits of this comparison: one module of pure logic and one run per model, so the gap between the top three
could be noise. Reviewers derived most Kotlin results by reading, not by running the Kotlin.

## Model comparison (2026-12-12)

The user asked whether `gpt-6.3-astra` should replace `gpt-6-astra`. Queue line 30 (`AppCore` app state, about 560
Kotlin lines, mostly value types and derived state) was given to both: the same brief, two clean worktrees from
`ios-port` `a7df6643`, the standing command with only `-m` differing, high effort, codex-cli 0.177.1, run one after
the other (6 first) on warmed build folders. Each result had a blind review by `gpt-6-astra` with the same review
brief. Claude ran the full suite outside the sandbox and spot-checked the findings against the Kotlin.

| | GPT-6-Astra | GPT-6.3-Astra |
|---|---|---|
| Coder wall time | 10.1 min | 8.8 min |
| Coder tokens | 109k | 107k |
| Built first time outside the sandbox | yes, no new warnings | yes, no new warnings |
| `kit-test.sh`, full | 2,560 tests in 24 targets, all pass | 2,554 tests in 24 targets, all pass |
| Swift written | 10 source files, 793 lines; 7 test files, 658 lines | 10 source files, 711 lines; 5 test files, 522 lines |
| Kotlin tests ported (of 11 in scope) | 11, none weakened | 11, none weakened |
| Tests added | 26 | 20 |
| Scope mistakes, stops to ask, files touched outside scope | none | none |
| Review (blind, `gpt-6-astra`) | 1 P1, confirmed: `AppPendingRemoteSyncItem.sortKey` stays stale after its fields are changed (Kotlin's `copy` rebuilds it), and an added test asserts the stale key | no findings (3 scratch tests pass) |
| Review wall time and tokens | 3.6 min, 94k | 3.2 min, 84k |

The `gpt-6.3-astra` result was kept (correct where the other had a confirmed finding, otherwise as complete, a
little faster, same tokens); it needed no fix round. **For the remaining slices I would use `gpt-6.3-astra`: on this
slice it was as faithful to the Kotlin and a little faster, and it avoided the one real mistake.** **The user
decided the switch on 2026-12-12: the standing model is now `gpt-6.3-astra`** (see Decisions).

Limits: one slice and one run per model, and a slice of value types, so the gap is small and could be noise. The
P1 came partly from the brief's own wording ("a stored value computed at init" next to "`var` fields").

## How a slice runs

0. **Start (Claude).** In the session's worktree: `git merge --ff-only ios-port`. Take the first slice in the
   queue ("Order of work") that is not done and not blocked. If it waits on the user, stop and say what is needed.
1. **Brief (Claude).** Names the owning Kotlin module, the Swift target, the files to create, what must not be
   touched, the tests to port, and what done means. The shape follows `CODEX_PROMPT_TEMPLATE.md`. Rules that
   apply to every slice live in `ios/AGENTS.md`, not in the brief.
2. **Code (Codex).** Run from `ios/`, so its sandbox can write nowhere else in the repository:

   ```bash
   STEFANIA_MEMORY=off codex exec -C ios -s workspace-write -c model_provider=openai -m <model> \
     -c model_reasoning_effort=high -o <report file> "<brief>" < /dev/null > <log file> 2>&1
   ```

   `STEFANIA_MEMORY=off` keeps the user's work memory tooling from writing digests of these sessions.
   Follow-up findings go to the same session with `codex exec resume <session id>`; the id is in the log. If the
   resume fails (codex-cli 0.171 always does; Decisions), run the fix round as a fresh session that reads the
   coder's report and the review.
3. **Review (a second Codex session).** Passing tests are not evidence of parity: in the model comparison all
   four ports passed their own tests and still differed from the Kotlin. So a fresh Codex session, which did not
   write the code, reviews the slice against the Kotlin by the "Reviewing" rules in `ios/AGENTS.md` and writes
   `ios/reviews/<target>.md` (a fix round writes `ios/reviews/<target>-round-N.md`, scoped to `git diff HEAD`
   and the coder's report, so the open findings are not overwritten). Same command as step 2 with a review brief. For logic modules the main check is
   fixtures (see `ios/AGENTS.md`), and the review covers what fixtures cannot.
4. **Check (Claude).** Run `ios/scripts/kit-test.sh` outside the sandbox, and later `xcodebuild` and the
   simulator, which Codex's sandbox most likely cannot run. Read the coder's report and the review, spot-check a
   few findings, and send all findings back in one fix round. No Claude subagents for this (see the cost rule in
   `CLAUDE.md`).
   The app (since slice 46), from `ios/`, offline: `xcodebuild build -project Yabai.xcodeproj -scheme YabaiUITests
   -destination 'platform=iOS Simulator,id=<a shut-down iPhone>' -derivedDataPath /tmp/<slice>-dd
   -disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile -clonedSourcePackagesDirPath YabaiKit/.build`,
   then `xcrun simctl install` and `launch` with the bundle `com.example.unifiedreader`. The simulator runs headless,
   so only screenshots (`simctl io … screenshot`), no taps (the scheme is `YabaiUITests` since walkthrough 1: Xcode makes no automatic `Yabai` scheme once a shared one exists; it builds `Yabai.app`); first launch can be skipped by writing `done` = true into
   the app container's `Library/Preferences/first_launch.plist`.
5. **Record (Claude).** Update Status, the queue line, the parity lines and anything decided, with the Codex
   minutes and tokens in the discussion log. Commit on the session's branch, then move the home branch forward:
   `git fetch . HEAD:ios-port` (it refuses anything but a fast-forward; if it refuses, another session got there
   first: merge `ios-port` in, rerun the tests, try again). Never push.
6. **Phone (user).** Anything about feel, speed or layout is judged on the iPhone. The simulator is for
   correctness only.

A long Codex run goes in the background; never guess its result before it reports.

The standing prompt for a slice session (Claude Opus). Since 2026-12-11 a session runs up to three slices of its
lane in a row (the user's choice): the app lets the dispatcher start a session only on the user's own message, so
each session that runs longer means fewer clicks.

```text
Run the next slices of the iOS port: up to three, one after another.

First run `git merge --ff-only ios-port` in your worktree. Then read `CLAUDE.md` ("iOS port") and
`IOS_PORT_PLAN.md`: Status, Decisions, "How a slice runs" and the slice queue. Read `ios/AGENTS.md` only as far
as you need to write briefs. Read nothing else up front.

Your lane is <A or B>. Take the first slice of your lane, in the lane's order, that is not done and whose
"Needs" are done. If it is blocked on a decision of mine, stop and tell me what you need; do not pick other
work and do not take a line from the other lane.

Run each slice exactly by "How a slice runs". At most one fix round per slice.

After a slice's step 5 is done in full (its commit on `ios-port`), start the next one: merge `ios-port` into
your branch again, re-read the queue (the other lane may have moved it) and take your lane's next eligible
line as above, with a fresh Codex brief. Stop after three slices, at the first slice that is blocked or
failed, or when your lane has no eligible line.

Limits: no Claude subagents. No model comparisons. No hunting for exotic-input differences. Touch only `ios/`,
`IOS_PORT_PLAN.md` and, for fixtures, the one Kotlin test file the plan allows.

End with a short report that starts with one line per slice you ran, in order, each one of
`SLICE DONE <number>`, `SLICE BLOCKED <number>: <what is needed>` or `SLICE FAILED <number>: <why>`, then
what is done, what is open, what you need from me. Between slices, a one-line progress note is enough.
```

### The chain

Adopted 2026-12-08: the user does not start each slice by hand. One dispatcher session (Claude Opus, started by
the user with the prompt below) keeps one slice session running per lane. A slice session still does exactly one
slice in a fresh context; only the dispatcher lives long, and it reads nothing but the queue and the first line
of each report. Two lanes at most: each worktree needs about 5.4 GB of disk, each lane spends Claude and ChatGPT
usage at the same time, and both lanes edit `Package.swift` and this file, so step 5's merge-and-retest is
expected, not an accident.

The dispatcher prompt:

```text
You are the dispatcher for the iOS port. You write no code and run no Codex; you only start slice sessions
and read their reports.

Read `IOS_PORT_PLAN.md` on the branch `ios-port` (`git show ios-port:IOS_PORT_PLAN.md`): "How a slice runs",
"The chain" and the slice queue. Nothing else.

For each lane (A and B) that has no slice session running: find the lane's first line that is not done and
whose "Needs" are done, and start a fresh session for it on Claude Opus, in its own worktree cut from
`ios-port`, with the standing prompt from the plan and the lane filled in. Then end your turn; you are woken
when a session reports.

When a session reports: if its first line is `SLICE DONE`, check that `ios-port` contains its commit and that
the queue line is marked done, then start that lane's next slice. If it is `SLICE BLOCKED` or `SLICE FAILED`,
or the check fails, do not start anything for that lane; tell me in two lines what is needed and keep the
other lane going. If a lane has no eligible line, say so once and leave it.

Stop the whole chain and tell me if: the same slice fails twice, free disk drops under 8 GB (`df -h`), or a
session reports that it downloaded or installed something it was not told to. Never start more than one
session per lane, never use subagents, never push.
```

### Chain progress

Kept by the dispatcher; last updated 2026-12-08, 23:00. Status has each slice's detail; this is the overview.

**Where it stands**

- Queue: 16 of 59 lines done (lane A 8 of 19, lane B 8 of 40; line 10, split into 47 to 60, is not counted).
  Done: lane A 1, 2, 3, 5, 6, 7, 22, 23; lane B 4, 8, 9, 11, 12, 13, 47, 48.
- Ported: about 27,000 of the Android app's 110,300 Kotlin main lines, roughly a quarter. In full: `core:model`,
  `core:network`, `core:database`, `core:common`, `data:kavita`, `data:grimmory`, `data:stump`, `data:repository`,
  the `core:ui-components` kit (bar the five pieces left out on purpose) and `feature:reader-preferences`. The logic
  only: `feature:navigation`, `feature:reader-core`, and from `app` §11, §12 and `RemoteCatalogRepositories.kt`.
- `ios/` holds about 31,100 Swift lines and 25,400 lines of tests. The full `kit-test.sh` passes (915 tests, 5 of
  them disabled).
- Nothing has run in the simulator or on the iPhone: there is no app target before lines 45 and 46, and no Xcode
  project or signing yet (phase 3).

**Running**

- Lane A: slice 18 (`FeatureTranslation` logic), in its fix round. Its line lists only 2 under Needs, but it also
  needed `CoreCommon` from line 12 and waited for it.
- Lane B: slice 49 (`FeatureReaderCore` screens), started 2026-12-08 23:00.

**Next, in lane order**

- Lane A: 76 (added 2026-12-13 from phone walkthrough 2; 73 done 2026-12-13). Before: 73 (66 and 67 done 2026-12-13) once 66 to 72 were done and the user had the phone ready (added 2026-12-13 from phone walkthrough 1). Before that: none eligible (64 done 2026-12-12; 43 done and split 2026-12-12; 41 and 40 done 2026-12-12; 35 landed 2026-12-12; 60 done 2026-12-12; 44 done 2026-12-12; 44, 57 and 60 moved from lane B on 2026-12-12, 57 on to lane C the same day, the user's request, while 40, 41 and 43 wait on lane B; 39 done 2026-12-12; 63 done 2026-12-11; 42 dropped 2026-12-11, Stump removed; 15 and 16 moved from lane B on 2026-12-09, 25 on 2026-12-10, 20 and 21 on 2026-12-10). 15, 16, 24, 25, 26 and 27 are done.
- Lane B: 74 (added 2026-12-13 from phone walkthrough 2). Before: no eligible line (68, 69 and 70 done 2026-12-13, added from phone walkthrough 1). Before that: no eligible line (46 and 65 done 2026-12-12: the app launches on the simulator with every tab). Done before: 14, 50, 51, 52, 53, 17, 54, 55, 56, 58, 59, 29 to 38, 45 (44, 57 and 60 moved to lane A on 2026-12-12).
- Lane C: 75 (added 2026-12-13 from phone walkthrough 2). Before: no eligible line (71 and 72, added 2026-12-13 from phone walkthrough 1, done 2026-12-13); 57 done 2026-12-12. Lane C was added 2026-12-12 at the user's request: a third lane for small lines that no running slice of lanes A and B touches. It takes a line only when its "Needs" are done and neither other lane is working on it; a third worktree adds about 5.4 GB and a third Codex stream on the usage limits.
- Two slices stop for the user's yes on a dependency: 52 (Readium; said yes 2026-12-09) and 25 (a zip and a RAR library; said yes 2026-12-10).

**Waiting on the user** (detail in Open questions)

- Gaps in the design system, to fill before the screens that use them: the shelf row's padding. (The three themes,
  the five palette roles, `inverse-primary` and Manrope's licence arrived with design-system commit `23a41e99`, merged
  into `ios-port` on 2026-12-12.)
- Run the skipped model comparison on a later UI line, or drop it.
- Two Android behaviours that look like bugs (the zoom fling, the journal's start page): check on the tablet.
- The network-identity deviation (Decisions, slice 22), if it matters.

**How the chain runs in practice** (learned 2026-12-08)

- The app refuses to start a session from a turn that another session's report woke. The dispatcher then
  proposes the next slice as a card, and the user clicks it; if the user writes to the dispatcher, it starts the
  slice itself. So each slice needs one action from the user.
- A card's worktree is cut from `main`, not `ios-port`. That works while `main` is an ancestor of `ios-port`,
  because the slice's first step fast-forwards.
  When `main` moves past `ios-port` (2026-12-10: the Android server refactor), the fast-forward fails; the slice
  then merges `ios-port` into its branch, which carries `main`'s new commits into `ios-port` at step 5.
- A slice worktree takes 0.2 to 1.6 GB, not 5.4, yet free disk fell by up to 5 GB per slice. The dispatcher
  removes the worktrees of finished slices once they are clean and merged into `ios-port`; the branches stay.
  34 GB were free at 23:00.
- Codex's sandbox cannot fetch GRDB. Slices copy the pinned 7.12.1 checkout from another worktree's
  `ios/YabaiKit/.build/checkouts/`, so one live worktree must keep it.
- `codex exec resume` fails with codex-cli 0.171, so fix rounds run as fresh Codex sessions.
- At about 22:30 both slice sessions stopped on an account-side API error. Told to resume, both went on without
  redoing finished work.

## Order of work

| Phase | What | State |
|---|---|---|
| 0 | Setup: docs, package skeleton, Codex route, model choice. | Done 2026-12-06 |
| 1 | Phone layout: settle each screen's Compact layout in `docs/design/system/` with the user, before any screen is coded. | Done 2026-12-07 (Fable, with the user). `docs/design/system/project/layout.md`, "The iPhone", is the entry point. |
| 2 | Foundation: `CoreModel`, `CoreNetwork`, `DataKavita` with its tests, `CoreDatabase`, `AppCore`, design tokens generated into Swift, the `YabaiUI` kit. | `CoreModel` ported, findings fixed, parity proven by Kotlin fixtures (2026-12-07). `CoreNetwork` ported, URL parity proven by fixtures (2026-12-08). `DataKavita` ported, mapping parity proven by fixtures (2026-12-08). `app` surveyed and its split decided (2026-12-08): queue lines 12 to 46. Design tokens generated into `YabaiUI` (2026-12-08). `CoreDatabase` ported on GRDB (2026-12-08). `DataGrimmory` ported, mapping parity proven by fixtures (2026-12-08). `DataStump` ported, mapping and request parity proven by fixtures (2026-12-08). `DataRepository` (the Android module) ported, its tests faithful (2026-12-08). `DataRepository` shared server access (sessions in the Keychain, failover, token renewal, connectivity) ported (2026-12-08). `DataRepository` catalog repositories ported (2026-12-08). `YabaiUI` kit part 1 with the tab bar frame (2026-12-08); line 10 split into 47 to 60 |
| 3 | First slice on the phone: connect Kavita, library grid, open a CBZ, sync progress. Needs the Xcode project and signing. | |
| 4 | Readers: comics in full, EPUB (Readium), PDF, CBR, page curl. | |
| 5 | Library depth: home shelves, filters, sort, search, series and book pages, covers, paging. | |
| 6 | Downloads and offline reading, Grimmory, local files (Stump removed 2026-12-11). | |
| 7 | Journal, lists, translation, settings, first launch. | |
| 8 | Polish and speed on the phone; whatever the checklist still shows open. | |

### Slice queue

One line is one session. Two lanes run side by side (see "The chain"): a session is given its lane and takes the
first line of that lane, in the order the lane lists, that is not done and whose "Needs" are done. A line whose
"Needs" are open is skipped, not waited for. Lane A (the servers, the data targets and what the servers stand
on): 5, 6, 7, 22, 23, 18, 19, 28, 15, 16, 24, 26, 25, 27, 20, 61, 62, 21, 63, 39, 40, 41, 43, 64, 66, 67, 73, 76, 78, 79 (line 76, from phone walkthrough 2, added 2026-12-13; lines 66, 67 and 73, from phone walkthrough 1, added 2026-12-13; line 64, the second half of 43, added 2026-12-12; lines 61 and 62, the R catch-up, added 2026-12-10; line 42 (`AppStump`) dropped and line 63 (the Stump removal) added on 2026-12-11; 15 and 16 moved from lane B on 2026-12-09, 25 on 2026-12-10, and 20 and 21 on 2026-12-10, by the user, so lane A is not idle while its own lines wait on lane B). Lane B (reader and library logic, journal,
lists, the rest of `AppCore`, the UI): 4, 10, 47, 48, 12, 13, 49, 14, 50, 51, 52, 53, 17, 54, 55, 56, 58,
59, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 44, 57, 60, 45, 46, 65, 68, 69, 70, 74, 77, 80, 81 (74, from phone walkthrough 2, added 2026-12-13; 68 to 70, from phone walkthrough 1, added 2026-12-13; 65 split from 46 on 2026-12-12). Lane C
(small lines that no running slice of lanes A and B touches): 57, 71, 72, 75 (71 and 72 added 2026-12-13; 75, from phone walkthrough 2, added 2026-12-13). The session that splits line 10 gives its new lines numbers from 47 and says where they go in
lane B's order (a screen after the logic line of its feature). New lines get a lane when they are added; a line
that needs work from the other lane names it under "Needs". The session that finishes a line marks it with the
date and commit; the session that takes the last open line also adds the next lines from the phases above,
splitting anything over about 4,000 Kotlin lines into several.

Lines 12 to 46 come from the `app` split (line 11); read "The `app` split" below before taking one. In those
lines "§N" is a section of `ios/reviews/app-core-survey.md`, which has the exact file list; "logic" of a feature
module means its Kotlin files with no `@Composable` plus the state holders the screens need, with their tests.
Sizes are Kotlin main lines.

**The Android server refactor ("R"): steps 1 to 4 are in, the hold is lifted (2026-12-10, the user).** From 2026-12-09
the lines that port server wiring waited while Android was reshaped (`SOURCE_REFACTOR_PLAN.md`): each server sits
behind one `RemoteSource` contract, connection state is keyed by `SourceType`, each server's classes moved out of
`app` into `source:kavita`, `source:grimmory` and `source:stump` (contracts in `source:core`), server facts live in
`SourceProfile` in `core:model`, Kavita and Stump share one series-grouping path, and unknown stored source types
are left out. Steps 1 to 3 came with Release 0.48.0, step 4 with Release 0.49.0 (merged here as `3e5391bd`); the
user walked through 0.49.0 on the tablet and released the lines. Step 5 (BookOrbit, a fourth server beside
Grimmory) is not started; its iOS lines are added when it lands. **Step 5 is paused by the user (2026-12-10): the port
continues with three servers, and BookOrbit is added on Android and then on iOS after the port.** No line waits for it.

- **Lines 61 and 62 are the catch-up** for Swift that was ported from the Kotlin before R. Every released line
  needs 62.
- **`./gradlew :core:model:test` compiles and passes again since line 61 (2026-12-11)**: its
  `IosFixtureWriterTest.kt` now calls the keyed series API and writes two more files (`SourceProfiles`,
  `SourceOrder`). The Stump removal broke it again (`SourceType.STUMP`); line 63 fixed it
  (2026-12-11).
- **The "Kotlin" column of lines 30 to 45 was written before R.** File names and owners moved: the session that
  takes a released line first maps its scope through `SOURCE_REFACTOR_PLAN.md`, "For the iOS port" (one section
  per step, every moved, renamed or split file and every changed signature), and says in its report what the
  scope became. Known already: the three `App…RemoteSourceController` files are gone (each server's
  `RemoteSource` is in its `source:` module), `RemoteSourcesModule` is gone, the named connection fields in
  `AppUiState` are one keyed map, and per-server collaborators come from `SourceType`-keyed maps. The open lines
  that were never held (29, 32, 34, 37) port `app` code too and use the same section.

**Stump is removed from yabai (2026-12-11, the user).** Android drops `source:stump`, `data:stump`, the `STUMP`
entry of `SourceType`, `StumpProfile`, its icon and default addresses, and the Stump-only code in shared modules
(the Stump series grouping, the Stump partial catalog), on branch `claude/remove-stump`, cut from `09029a17`. The
servers are now Kavita and Grimmory; BookOrbit comes after the port. Stored Stump rows (catalog, downloads, server
shelves, journal) fall to the unknown-source guard from R: hidden, kept on disk, no crash.

- **Line 42 (`AppStump`) is dropped.** Lines 39 to 41, 43 and 45 leave Stump out: no `AppStump`, no Stump case in
  the server contract, the hosts or the tests. Where they say "the three server targets", read two.
- **Line 63 removes Stump from the Swift** once the Android removal is merged into `main` and then into `ios-port`
  (done 2026-12-11, merge `4501db8a`). **Line 63 is done (2026-12-11)**: no Stump Swift is left. 43 and 45 need it.
- A slice adds no Stump-specific Swift (no Stump views, cases, fixtures or strings); a Kotlin Stump branch in old
  code is left out and named in the slice's report.

| # | Lane | Slice | Kotlin | Needs | State |
|---|---|---|---|---|---|
| 1 | A | `CoreModel` fixtures: try the fixture route (Decisions) on the ported target; fold in the two reviewer notes (a test for the `periodBounds` fallback, order tests that cannot pass by chance). | `core:model` | | Done 2026-12-07: 2,780 Kotlin cases pass in Swift; the `periodBounds` fallback stays untested |
| 2 | A | `CoreNetwork` | `core:network` | | Done 2026-12-08: 384 Kotlin URL cases pass in Swift; two accepted platform deviations (Decisions) |
| 3 | A | `DataKavita`, with its tests | `data:kavita` | 2 | Done 2026-12-08: 80 Kotlin tests ported, 372 Kotlin fixture cases pass in Swift; two transport findings fixed |
| 4 | B | `CoreDatabase`: schema v37 shape through GRDB, the DAOs and their queries. Check GRDB's version and licence first, and stop for the user's yes before adding the dependency. | `core:database` | | Done 2026-12-08: GRDB 7.12.1; 121 queries identical, 48 Kotlin tests plus a schema parity test; review found nothing |
| 5 | A | `DataGrimmory` | `data:grimmory` | 2 | Done 2026-12-08: 73 Kotlin tests ported, 673 Kotlin fixture cases pass in Swift; review found nothing; one transport speed fix |
| 6 | A | `DataStump` | `data:stump` | 2 | Done 2026-12-08: 12 Kotlin tests ported, 610 Kotlin fixture cases (every request byte for byte) pass in Swift; one status-text finding fixed |
| 7 | A | `DataRepository` | `data:repository` | 4, 6 | Done 2026-12-08: 31 Kotlin tests ported (no fixtures: Android module, no SDK); parent-cancellation finding fixed |
| 8 | B | `AppCore`, survey only: Codex lists the logic in the Android `app` module by area with line counts and proposes the split; the session writes the resulting lines into this queue. | `app` | | Done 2026-12-08: `ios/reviews/app-core-survey.md` and `-review.md`; the split is a dependency cycle, so line 11 replaces the 26 proposed lines |
| 9 | B | Design tokens generated into Swift from `docs/design/system/project/tokens.json` | | | Done 2026-12-08: `ios/scripts/gen-tokens.py` into `YabaiUI`; every value checked against the JSON; review found nothing |
| 10 | B | `YabaiUI` kit and everything with a screen. The session that takes it reads `docs/design/system/project/layout.md` ("The iPhone") and `components/AppTabBar/`, and splits this line into slices: the kit and the tab bar frame first, then screens in the order of phases 3 to 7. | | 9 | Split 2026-12-08 into lines 47 to 60 (sizes are Kotlin lines in files with a `@Composable`) |
| 11 | B | `app` split decision, **not a slice session**: the owners of the shared contracts, `core:common`, local files, the feature logic lines and the lanes, decided with the user; the survey's 26 slices rewritten as lines 12 to 46. | `app` | the user | Done 2026-12-08: five decisions (Decisions), the owners and the mapping under "The `app` split" |
| 12 | B | `FeatureReaderPreferences` (all of it), `FeatureNavigation` logic, and the new `CoreCommon` (`TaskScope`, `AppStartupTasks`; no dispatchers) | `feature:reader-preferences` 694, `feature:navigation` about 350, `core:common` 22 | | Done 2026-12-08: 35 Kotlin tests ported (no fixtures: Android modules), 28 added; DataStore maps to UserDefaults through `CoreCommon`; one scope-cancellation finding fixed |
| 13 | B | `FeatureReaderCore` logic | `feature:reader-core`, about 1,800 | 12 | Done 2026-12-08: 45 Kotlin tests ported (no fixtures: Android module), 35 added; curl math and turn taken from line 49; one formatting finding fixed |
| 14 | B | `FeatureReaderComics` logic | `feature:reader-comics`, about 3,400 | 13 | Done 2026-12-09: 130 Kotlin tests ported (no fixtures: Android module), 19 added; bitmaps as `CGImage` over ImageIO and CoreGraphics; one cache-bookkeeping and two test findings fixed |
| 15 | A | `FeatureLibrary` logic, part 1: the session lists the module's non-UI files (about 4,950 lines), takes the half the other half builds on (models, filters, sort, search, tags), and writes the exact rest into line 16 | `feature:library` | 4, 12 | Done 2026-12-09: about 3,100 Kotlin lines; 106 Kotlin tests ported (no fixtures: Android module), 18 added; `CoreCommon` gained int and batched startup writes; one review finding fixed |
| 16 | A | `FeatureLibrary` logic, part 2, in the existing target (part 1's 26 files are done; reuse them). Whole files of `feature/library/.../feature/library/`: `LibraryDerivedStateComputer`, `LibraryDerivedState`, `LibraryPageCounts`, `LibrarySourceIndex`, `LibraryOrderedItemScope`, `LibrarySeriesContinuationResolver`, `LibrarySeriesNext`, `LibraryRatingBadgeState`, `RemoteDownloadActionAvailability`, `LibraryItemActionContext`, `LibraryItemCards`, `LibraryDownloadSelection`, `LibraryCoverPreloadTargets`, `LibraryBookPageModel`, `LibraryReadingCardModel`, `LibraryScrollRestore`, `LibraryScrollPosition`, `LibraryPerfLog` (as an `os` `Logger` timing, or left out with the call sites kept as plain calls: the brief decides). The logic parts of Compose files: `LibraryWindowBadges` (`LibraryWindowBadges`, `withWindowBadges`, `overlaidBy`, `unionWith`, `computeLibraryWindowBadges`, and the rule inside `rememberLibraryWindowBadges` as a function so `LibraryWindowBadgesResolveTest` runs), `LibraryHeader` (`LibraryHeader`, `librarySeriesSummary`; not `isLibraryCompactWindow`), `LibraryBookDescription` (`LibraryBookDescriptionLoader`, `LibraryBookDescriptionState`), the rest of `LibraryCoverImageRequests` (`libraryCoverImageRequestSize`, `LibraryCoverImageDecodePolicy`, `libraryCoverImageDecodePolicy`), `LibraryCoverPalette` (`LibraryCoverPalettes`, `coverSwatches`), `LibraryCoverPlaceholder` (style, palette, spec, `libraryCoverPlaceholderSpec`, `splitsWordAt`), `LibraryBookPageAbout` (`libraryBookPageTagRows`), `LibraryVisibleCoverPrefetcher` (the two target functions, the target, request and direction types, the four delays), `LibraryCover` (`isComic`), `LibraryTopBarControls` (`LibraryRefreshAction`). Tests: the other 18 test files of the module (118 tests). Plus from `app`: `BookDescriptionRepository.kt` with `RemoteBookDescriptionSource` (source-neutral constructor only), `LibraryRefreshTopBarState` (`LibraryTopBar.kt:178`), and the rules inside `LibraryBookPageHost.kt` and `LibrarySearchPanelHost.kt` as functions over library types. Not ported anywhere: `LibraryScreenContentTypes` (Compose lazy-list keys; line 54 decides) | `feature:library` about 2,500; `app` about 280 | 15 | Done 2026-12-09: 118 + 6 Kotlin tests ported (no fixtures: Android module), 19 added; `CoreModel` gained Java `String.hashCode`; review found nothing |
| 17 | B | `FeatureLibraryCovers` (all of it) and `FeatureLibraryShelves` logic | `feature:library-covers` 814, `feature:library-shelves` about 500 | 12, 16 | Done 2026-12-10: 47 Kotlin tests ported (no fixtures: Android modules), 27 added; thumbnails over ImageIO and CoreGraphics; the relative-label review findings (P2, P3) fixed |
| 18 | A | `FeatureTranslation` logic: Apple's Translation framework and DeepL, the DeepL key in the Keychain | `feature:translation`, about 1,160 | 2, 12 (added by the slice: `TaskScope`, `PreferencesDataStore`) | Done 2026-12-08: 31 Kotlin tests ported (no fixtures: Android module), 38 added; Apple engine behind the Kotlin protocol; 3 review findings and a transport simplification fixed |
| 19 | A | `FeatureSettings` logic (no `feature:updates`) | `feature:settings`, about 760 | 12, 18 | Done 2026-12-08: 49 Kotlin tests ported (no fixtures: Android module), 3 disabled by name, 22 added; System replaces System Dynamic; review found nothing |
| 20 | A | `FeatureJournal` logic | `feature:journal`, about 2,050 | 4, 16 | Done 2026-12-11: all 85 Kotlin tests ported (no fixtures: Android module), 17 added; the Kotlin from before refactor step 4 (line 62 brings step 4); three review findings fixed in one round |
| 21 | A | `FeatureLists` logic | `feature:lists`, about 2,400 | 4, 16 | Done 2026-12-11: 60 Kotlin tests ported (12 adapted to async fakes), 12 added; the Kotlin after the server refactor; three review findings (one CBL tie-break, two test fidelity) fixed in one round |
| 22 | A | `DataRepository`, shared server access: sessions and the Keychain session store, address failover, token renewal, URL validation, the connectivity policy and monitor, and the shared cache-name helpers | `app` §11 (659) and §12 (262); `GrimmoryCacheHelpers.kt:9-65` | 2, 7 | Done 2026-12-08: 15 Kotlin tests ported (no fixtures: Android module, no SDK); Keychain store; one cancellation and two URL findings fixed |
| 23 | A | `DataRepository`, catalog repositories | `app`: `RemoteCatalogRepositories.kt` (585; its test has 835) | 4, 7 | Done 2026-12-08: 10 Kotlin tests ported (no fixtures: Android module, no SDK); paging as a config plus a source factory; review found nothing |
| 24 | A | `FeatureDownloads` logic, with the download store and queue bridge and `RemoteItemLocalAvailability` (its Grimmory read cache behind a protocol declared here) | `feature:downloads` about 1,230; `app` §19 (233), `RemoteItemLocalAvailability.kt` (26) | 4, 7, 16, 22 | Done 2026-12-09: 48 Kotlin tests ported (no fixtures: Android module), 32 added; WorkManager as an in-process scheduler on the `TaskScope`; one cancellation finding accepted as a deviation |
| 25 | A | `FeatureReaderComics`, local archive engine, with the archive inputs moved in (`LocalDocumentRecord`, the image-name predicate and the natural comparator from `LocalDocumentSupport.kt`). Line 26 already ported `ComicPageMemoryCaches.kt`, `ComicPagePrefetchJobs.kt` and `ReaderMemoryTrim.kt` with `ComicPagePrefetchJobsTest` into `FeatureReaderComics` (with `ComicSizedLRU` and `ComicAsyncSemaphore`): reuse them, do not port them again. Check the zip and the RAR library (version, licence) and stop for the user's yes before adding either | `app` §14 (1,946) | 14, the user | Done 2026-12-10: ZIPFoundation (Readium's fork) and Unrar.swift approved; 24 Kotlin tests accounted for (15 faithful, 1 adapted, 8 disabled by name), 29 added; four review findings fixed in one round |
| 26 | A | `FeatureReaderComics`, the remote page-source base | `app`: `RemoteComicPageSource.kt` (956) | 14, 22 | Done 2026-12-09: with `ComicPageMemoryCaches`, `ComicPagePrefetchJobs`, `ReaderMemoryTrim` from line 25 (243); 3 Kotlin tests ported (1 order assertion adapted), 28 added; a final generic class over a driver protocol; two lifetime findings fixed in one round |
| 27 | A | `DataLocal` (new target): import, the local document store, the local cover cache, imported-item deletion. `LibraryItemActions.kt` (it uses downloads and the library state assembler) is left for line 33 | `app` §15 (1,201) less `LibraryItemActions.kt` (68) | 4, 12, 25 | Done 2026-12-10: 29 Kotlin tests faithful, 1 disabled by name, 24 added; imports copied into the app with a relative stored name; three review findings fixed in one round, one accepted |
| 28 | A | `AppCore`, source contracts: sync requests, preparations and results, the connect and refresh helpers, the shared session-to-connection helper and error text, the progress-push warning text, the sync-time store | `app`: `SourceSyncResults.kt`, `RemoteCoordinatorSupport.kt`, `AppViewModelSupport.kt:14-39,90-100`, `progressPushWarningMessage` (`AppProgressSyncNoticeController.kt:75`), `SourceSyncTimes.kt`; about 500 | 19, 22 | Done 2026-12-09: 16 Kotlin tests ported (no fixtures: Android module, no SDK), 28 added; new target `AppCore`; review found nothing |
| 29 | B | `AppCore`, reader persistence, progress-push planning and the journal reader hooks (the two unused constructor parameters of `RemoteAwareJournalReadingSessionRecorder` are dropped) | `app` §13 (707) and §30 (164) | 4, 7, 14, 20, 22 | Done 2026-12-12: scope mapped through R (4 files now in `source:core`, the entity codec split); 26 Kotlin tests ported (1 weakened: a race it cannot force), 28 added; review found no production issue |
| 30 | B | `AppCore`, app state: `AppUiState` and its helpers, the notice and pending-summary types split from their controllers, the toasts (the kit's toast value types go into `YabaiUI`) | `app`: `AppUiState.kt`, `AppToasts.kt`, the types at `AppProgressSyncNoticeController.kt:7` and `AppPendingRemoteSync.kt:64`; about 450 | 9, 13, 16, 17, 19, 20, 28, 62 | Done 2026-12-12 (model comparison; scope after R adds `AppConnectionState.kt`): 11 Kotlin tests ported, 20 added; review found nothing |
| 31 | B | `AppCore`, covers: the cover contracts and shared server-cover cache, the backfill from downloaded files (per-server cover information behind a protocol, not three credential stores), preload coordination | `app` §18 (512) and §26 (1,006) | 17, 22, 24, 25, 30, 62 | Done 2026-12-12: scope mapped through R (`SourceCoverAccess` is the cover-information protocol); 28 Kotlin tests ported, 30 added; five review findings fixed in one round, two declined |
| 32 | B | `AppCore`, navigation, preferences and tag sorting | `app` §25 (754) and §33 (114) | 7, 14, 19, 29, 30 | Done 2026-12-12: series keys stored per source, old Android key cleanups left out; 6 Kotlin tests ported, 26 added; review findings (write order, a cancelled observer, a weak test) fixed in one round |
| 33 | B | `AppCore`, library state and paging, with the library item actions (`DeleteRemoteLocalFileUseCase`) | `app` §24 (2,657), `LibraryItemActions.kt` (68) | 23, 24, 27, 29, 30, 31, 32, 62 | Done 2026-12-12: both big coordinators split; 58 Kotlin tests ported (1 weaker), 24 added; four review findings (stale cached grid, state hashing, cancelled restore, a weak test) fixed in one round; a startup hydration question left open |
| 34 | B | `AppCore`, pending progress and journal uploads | `app` §27 (1,019) less what lines 28 and 30 took | 20, 22, 23, 24, 29, 30, 33 | Done 2026-12-12: flush coordinator split (observation, flush); 34 Kotlin tests ported, 17 added; two review findings (a same-turn double push, no-push checks that could pass early) fixed in one round |
| 35 | B | `AppCore`, source lifecycle and startup: the controller protocol and the shared sequencing. The three `App…RemoteSourceController` files and the three health checks in `RemoteSourceConnectivityStartupCoordinator.kt` are left for lines 40 to 42. Of `AppStartupInitializer` only the download recovery is ported | `app` §28 (1,101) less 200 | 22, 23, 24, 27, 30, 31, 33, 34, 62 | Done 2026-12-12: scope after R (the per-server controllers and health checks with 40 and 41); 23 Kotlin tests ported (1 weakened), 3 set aside for 40 and 41, 24 added; five review findings (cancellation in hydration, session observation and sync progress, a test double) fixed in one round |
| 36 | B | `AppCore`, comic source composition and reader and download actions: the downloaded page source, the composite source over a list of page sources, reader open, close and completion, download actions, and the local, downloaded, remote-cache access choice now inside `AppModule.kt:820-882` | `app` §29 (962) less `RemoteItemLocalAvailability.kt`; `DownloadedRemoteComicPageSource.kt` (318), `ComicPageSourceCacheController.kt` (210) | 24, 25, 26, 27, 29, 30, 32, 33, 34, 35, 62 | Done 2026-12-12: scope after R (the access choice is `CompositeComicPageSource` in `ComicPageSourceCacheController.kt`); coordinator split in three; 26 Kotlin tests ported, 3 disabled (Android copy cache), 1 set aside for 43, 34 added; six review findings fixed in one round |
| 37 | B | `AppCore`, lists integration: the list state, server mirroring, CBL import and keep-downloaded behind protocols, not `AppViewModel`. Pure list rules that need nothing beyond `FeatureLists`' own dependencies go into `FeatureLists`. The Compose routes and hosts are left for line 46 | `app` §31 (2,138), non-UI part | 20, 21, 30, 32, 33, 36 | Done 2026-12-12: scope after R (same 12 files); owner split in three, pure rules in `FeatureLists`; 11 Kotlin tests ported, 23 added; five review findings fixed in one round, one accepted |
| 38 | B | `AppCore`, the state owner: the `AppViewModel` counterpart, split so no type passes 250 lines of coordination, with the tests that need no real server code | `app` §32 (1,271) less `AppToasts.kt` | 30, 31, 32, 33, 34, 35, 36, 37, 62 | Done 2026-12-12: scope after R (the two remaining files); owner of 240 lines over per-job types; 5 Kotlin tests ported, 101 listed for line 43, 23 added; four review findings fixed in one round |
| 39 | A | `AppKavita` (new target), part 1: session, auth and catalog sync. Adds `appCount` to `YabaiUI` if it is not there | `app`: `KavitaSessionContracts`, `SharedPreferencesKavitaCredentialStore`, `KavitaSessionSaving`, `KavitaAuthHelpers`, `KavitaCatalogFetch`, `KavitaCatalogSyncService`, `KavitaSeriesMetadataFetch`, `KavitaSyncSteps`; 1,230 | 3, 4, 7, 9, 13, 20, 22, 23, 28, 29, 62 | Done 2026-12-12: scope after R from `source/kavita/`, with `KavitaSessionConversions` and `KavitaProgressSyncSupport` moved in from line 40; 62 Kotlin tests ported (5 adapted), 19 added; one review cause (URL request cancellation) fixed in one round, `runSuspendCatching` now rethrows it |
| 40 | A | `AppKavita`, part 2: progress, content, pages, covers, descriptions, the list and journal adapters, the coordinator, the source controller and the health check. Creates `FeatureReaderEPUB` with `epubReadingOrderIndexOf` only (no Readium) | `app`: the other 11 files of §20, `AppKavitaRemoteSourceController.kt`, `AppViewModelSupport.kt:57-72`; 1,233 | 16, 21, 24, 26, 31, 35, 39, 62 | Done 2026-12-12: the other 14 files of `source/kavita/` (the Hilt module left for line 45, with a wiring table in the report); 40 Kotlin tests ported (18 adapted, among them slice 35's two Kavita health checks), 21 added; review: one deviation accepted (late chapter dimensions after `clear()`), two test findings, one fixed by Claude |
| 41 | A | `AppGrimmory` (new target): §22 without the cipher and the shared cache helpers, plus the source controller and the health check | `app` §22 (1,723), `AppGrimmoryRemoteSourceController.kt`, `AppViewModelSupport.kt:41-55`; about 1,700 | 4, 5, 7, 9, 13, 16, 20, 21, 22, 23, 24, 28, 29, 31, 35, 62 | Done 2026-12-12: every file of `source/grimmory/` but the Hilt module (wiring table in the report), `SourceDocumentReadCache` in `AppCore`; 51 Kotlin tests ported (17 adapted, with slice 35's Grimmory health check), 29 added; review: four findings fixed in one round (among them `completesSyncImmediately` for both servers), one accepted |
| 42 | A | `AppStump` (new target): §21, plus the source controller and the health check | `app` §21 (1,137), `AppStumpRemoteSourceController.kt`, `AppViewModelSupport.kt:74-88`; about 1,220 | 4, 6, 7, 13, 22, 23, 24, 26, 28, 29, 31, 35, 62 | Dropped 2026-12-11: Stump is removed (see the note above the table) |
| 43 | A | App integration tests: a test target over `AppCore` and the three server targets, for the tests built on `AppViewModelTestSupport` and any test lines 29 to 38 set aside because it builds real server code. Tests only; split in two if it passes about 4,000 test lines | `app` tests of §32 (6,750 with the 1,746 of shared support) | 38, 40, 41, 62, 63 | Done 2026-12-12: split, line 64 has the second half; test target `AppIntegrationTests` with the shared graph, 15 + 40 Kotlin tests ported, none disabled; review: seven findings fixed in one round, one accepted, the series-selection loss kept as an intermittent known issue |
| 64 | A | App integration tests, part 2 (split from 43 on 2026-12-12): in `AppIntegrationTests`, over line 43's shared graph, the other 46 tests of `AppViewModelTest.kt` (from "refresh progress rebuilds summaries from stored progress", Kotlin line 1435, to the end: refresh progress, library filters, search, browse preferences, sort, scroll contexts, Kavita series, connect and refresh for Kavita and Grimmory, covers, delete); and the real-server handoffs: slice 36's `ReadableAccessResolverTest` "offline cached readable file opens locally where supported" (the real Grimmory read cache), slice 35's zero-budget startup probe with the raw API counters of the real health checks ("startup probe does not call configured source APIs without source budget"). Also `AppStartupLibraryStateTest.kt` (4, on `createViewModel`, never ported; found by slice 64). Slice 34's "flush against Room-backed journal flows" has no Kotlin test behind it. Tests only | `AppViewModelTest.kt` lines 1435 to 3394 (about 1,960) plus the handoffs | 43 | Done 2026-12-12: 46 + 4 + 2 Kotlin tests ported, none disabled, `AppIntegrationTests` 107; review: five timing findings fixed in one round; the early-Back race recorded as an open question |
| 44 | A | `YabaiUI`, the theme from the app's `ui/theme` (the generated tokens stay the authority; System maps to Paper and Graphite) | `app` §35 (804) | 9, 19 | Done 2026-12-12 (moved to lane A that day): resolver and root modifier in `FeatureSettings`, semantic colours and the Material type scale in `YabaiUI`; 5 Kotlin tests ported (1 filter adaptation), 11 added; review found no production issue, two test fixes. Terminal 95, Crimson Court and VHS Night fell back to Graphite until the tokens had them; since the lane A prep step of 2026-12-12 they resolve to their own themes |
| 45 | B | Yabai app, dependency assembly: builds every kit object, no root screen. Construction only, no policy; starts the long-lived observers such as `observeCatalog()` (line 23) in the application scope | `app` §34 (1,126) less `MainActivity.kt` | 18, 38, 40, 41, 51, 52, 62, 63 | Done 2026-12-12: scope after R (with the two `source:*` modules); new target `YabaiApp`, the Xcode shell left for 46; 11 Kotlin contract tests ported, 12 added; two review findings fixed in one round, one accepted |
| 46 | B | Yabai app, screen hosts, navigation frame and the root hookup, on the phone layout, and the thin Xcode app shell `ios/Yabai.xcodeproj` (written by hand: no project generator here). The sync-settings projection in `UnifiedReaderScaffold.kt:843-905` goes to `FeatureSettings`. Split 2026-12-12: the lists hosts of §31 are line 65 | `app` §36 (about 2,680 with the library, search and book-page hosts), `MainActivity.kt` | 44, 45, 47 to 60 | Done 2026-12-12: the app launches on the simulator from the hand-written `ios/Yabai.xcodeproj`; §31's hosts split to line 65; 9 Kotlin unit cases and 6 of 8 instrumentation cases ported, 29 added; eight review findings and two simulator findings fixed in one round |
| 65 | B | Yabai app, the lists hosts on the phone: the Lists tab in line 46's slot (your lists, a list's page, reading orders, smart-list save), Add to list from the book page and the reader, the CBL import, the home reading order, keep-downloaded, finished lists and the reader's list context | the Compose part of §31: `ListsRoute.kt` (832), `AppListLibraryModes.kt` (328), `AddToListHost.kt` (95), `AppListFinished.kt` (111), `AppSmartListSave.kt` (90), `AppCblImport.kt` (60), `AppHomeReadingOrder.kt` (47), `AppReaderListContextSaver.kt` (46), `AppListDownloads.kt` (43), `AppBookPageLists.kt` (25), the Compose part of `AppListsCatalogData.kt`; about 1,700 | 46 | Done 2026-12-12: the Lists tab and every lists host mounted over lines 37 and 59; 21 tests added over the real graph; five review findings and the simulator gutter fixed in one round (line added by the slice 46 session: line 46 with §31 was about 4,400 Kotlin lines) |
| 47 | B | `YabaiUI` kit, part 1: theme in the environment, Manrope, text styles, `AppLayout`, icons (generated from the Android drawables), ground, glass, press, buttons, controls, fields, chips, pill, progress, panels, panel header, sheets, top bar, screen host, segmented row, menu, dialog, `appCount`; and the `AppTabBar` frame. Rail, drawer, window size, insets and the splash hold are not ported | `core:ui-components` about 3,660 of 7,616; `core:ui-theme` about 270 | 9 | Done 2026-12-08: 70 `YabaiUI` tests, icons generated, builds for the iOS simulator; 9 review findings fixed |
| 48 | B | `YabaiUI` kit, part 2: rows (settings, form, check, list, book), covers (list cover, cover stack, cover colours), tile and letter grids, the A–Z strip, timeline, anchored card, range slider, reorder, empty state, tab pill, search panel, the reader panel (`AppFloatingPanel` as the phone's bottom sheet and landscape right-edge sheet), toast, snackbar | `core:ui-components` about 3,510; `AppCoverColors.kt` 217 | 47 | Done 2026-12-08: 20 Kotlin tests ported, 125 `YabaiUI` tests, builds for the iOS simulator; 7 review findings fixed; the flaky spine test fixed |
| 49 | B | `FeatureReaderCore` screens: the reader frame on the phone (glass bars, dock and page strip, tap zones, panels, status bar and Dynamic Island, the left-edge leave, landscape), `ReaderPageColors`, the page curl as a Metal shader over the geometry and commit rules already in `FeatureReaderCore` (`PageCurlMath`, `PageCurlTurn`; this line ports the shader, surface, drag gesture and drag session with `PageCurlDragSessionTest`; check that both `kit-test.sh` and `xcodebuild` compile it), the rest slice 13 left (its report lists it: `ReaderChromeDefaults` and its test, `ReaderOpeningState.colors`, a display-link `ReaderFrameClock`); and `FeatureNavigation` screens | `feature:reader-core` UI about 1,700 (the curl folder 570 of it), `feature:navigation` UI 428 | 13, 48 | Done 2026-12-08: all 52 + 13 Kotlin tests of both modules run in Swift, 26 added; the curl in Metal compiled at runtime, checked on the Mac GPU; builds with `xcodebuild` for the simulator; two findings fixed |
| 50 | B | `FeatureReaderComics` screens on the phone: spreads, the dock strip, settings and Pages sheets, scroll mode, zoom | `feature:reader-comics` UI 3,503 | 14, 49 | Done 2026-12-09: all 30 instrumentation tests run on the Mac (2 disabled by name), 20 added; a ported pager on the shared touch path; six review findings fixed in one round |
| 51 | B | `FeatureReaderPDF`, all of it: PDFKit behind the one-page reader with tap zones, plus the two iPhone additions (swipe turns the page; landscape fits the width) | `feature:reader-pdf` 1,112 | 49 | Done 2026-12-09: 3 Kotlin tests ported, 32 added; PDFKit into the Kotlin's pixel buckets; the pager moved into `FeatureReaderCore`; four review findings fixed in one round |
| 52 | B | `FeatureReaderEPUB` logic on the Readium Swift toolkit. Check its version and licence and stop for the user's yes before adding it. Line 40 (lane A) creates the target with `epubReadingOrderIndexOf`; whichever line runs second adds to the existing target | `feature:reader-epub` logic about 1,870 | 13 | Done 2026-12-09: Readium Swift 3.11.1 on iOS only, logic on plain models tested on the Mac; 110 Kotlin tests accounted for, 21 added; two review findings fixed in one round; the 5 iOS-only tests compile but did not run (simulator runner timeout) |
| 53 | B | `FeatureReaderEPUB` screens on the phone: the page frame strips, settings in tabs, Contents, footnote card, the selection menu, spreads in landscape | `feature:reader-epub` UI 3,614 | 49, 52 | Done 2026-12-10: three layers over a navigator protocol and the Readium Swift binding; the 6 instrumentation tests run on the Mac, 3 of slice 52's deferred tests enabled, 156 EPUB tests; builds for the iOS simulator; six review findings fixed in one round |
| 54 | B | Library screens, part 1: the library home and grid (the source button slot and the top bar pieces, the reading card, the shelf strip and top slot, the grid, the long-press menu and selection, the A–Z rail, pull to refresh, covers and placeholders, the paging window driver). Files: `feature:library` `LibraryScreen`, `LibraryCover`, `VisibleResolvedLibraryCover`, `LibraryCoverActionCard`, `LibraryGridCoverCard`, `LibraryGridPlaceholderCard`, `LibraryLoadingPlaceholders`, `LibraryCoverPlaceholder`, `LibraryCoverPalette`, `LibraryCoverImageRequests`, `LibraryNavigationControls`, `LibraryReadingCard`, `LibraryReadingCardText`, `LibraryRatingBadge`, `LibraryReadStatusBadge`, `LibraryProgress`, `LibrarySeriesStack`, `LibraryEmptyState`, `LibraryHeader`, `LibraryWindowBadges`, `LibraryVisibleCoverPrefetcher`, `LibraryTopBarControls`, `menu/LibraryItemMenuButton`, `LibraryDeleteImportedItemDialog`, `LibraryItemPageButton`; `feature:library-shelves` `LibraryShelvesZone`, `LibraryShelvesTopSlot`, `LibraryShelvesSections`, `LibraryShelvesCards` (not `ShelfListRow`), `LibraryShelvesPlaceholders`, `LibraryShelvesPreviewCoverPrefetcher` | `feature:library` UI 8,633, `feature:library-shelves` UI 1,872; this line about 5,400 (about 1,200 of it logic already ported) | 16, 17, 48 | Done 2026-12-11: 13 of 16 instrumentation tests run on the Mac, 3 disabled as stale Kotlin assertions, 27 added; builds for the iOS simulator; six review findings (two P1 in the paging window) fixed in one round |
| 55 | B | Library screens, part 2: Filters, Sort and view, tags, search. Fill line 54's slots (`LibraryScreenSlots.headingActions`, `appliedFilters`, `searchTagStrip`, `filterSheet`; `dockedPanel` stays undrawn on the iPhone) from the state line 54 already owns (`LibraryScreenState.openFilters`, `dismissFilters`, `filterPanelRequest`, `tagSuggestions`). Files of `feature:library`: `LibraryFilterSheet`, `LibraryFilterOverviewSections`, `LibraryFilterRow`, `LibraryFilterFacetPage`, `LibraryFilterSections`, `LibraryPagesFilterSection`, `LibraryFilterDock` (rules only), `LibraryBrowseControls`, `LibrarySortControls`, `tags/LibraryTagSortSheet`, `tags/LibraryTagsSettingsContent`, `LibrarySearchPanel` (with `LibrarySearchPanelController`), `LibrarySearchResults` (with `LibrarySearchTagStrip`), `LibraryBrowseTopBar`. Instrumentation: `LibraryBrowseOptionsSelectorTest` (5) | about 3,200 | 54 | Done 2026-12-11: 5 instrumentation tests ported, 41 added; builds for the iOS simulator; one P1 and three P2 review findings fixed in one round |
| 56 | B | Library screens, part 3: the book page sheet, the series page (a page pushed in the Library tab around line 54's `LibraryScreen` with its header block and series reading card; the name into the bar on scroll), the shelf browser (See all). Settle the shelf-row open question first. Files: `feature:library` `LibraryBookPage`, `LibraryBookPageAbout`, `LibraryBookPageLists`, `LibraryBookDescription` (the view), `LibraryExpandableText`; `feature:library-shelves` `LibraryShelfItemsSheet`, `LibraryShelfBrowserOptions`, `LibraryShelfBrowserTopBar`, `LibraryShelfBrowserCoverPrefetcher`, `ShelfListRow` from `LibraryShelvesCards`. Seams from line 54: `LibraryItemActionContext.onOpenItemPage`, `LibraryShelvesZoneState.onBrowseShelf`/`seeAll`, `onItemSelected`. Instrumentation: `LibraryBookPageTest` (2), and `LibraryShelvesZoneActionsTest`'s `shelfItemsBrowserMoreActionsOpensTheBookPage`, `seeAllOpensBrowserAndBackReturnsToShelves`, `shelfItemsBrowserExternalSearchFiltersWithoutEmbeddedSearch` | about 1,900 plus the series page | 55 | Done 2026-12-11: 5 instrumentation tests ported, 29 added; builds for the iOS simulator; four P2 and one P3 review findings fixed in one round |
| 57 | C | Downloads sheet and translation UI (the card at the words, the sheet) | `feature:downloads` UI 397, `feature:translation` UI 941 | 18, 24, 48 | Done 2026-12-12: no Kotlin tests to port, 28 added; both targets build for the iOS simulator; one P1, five P2 and two P3 review findings fixed in one round |
| 58 | B | Journal screens: the period, stats, calendars, the day sheet, the rating editor, the finished screen. Split in two if it stays over about 4,000 lines once tablet-only code is left out | `feature:journal` UI 4,324 | 20, 48 | Done 2026-12-11: kept as one line (much of the 4,324 was logic already ported); 5 instrumentation tests ported, 25 added; builds for the iOS simulator; two P2 and one P3 review findings fixed in one round |
| 59 | B | Lists screens: your lists, a list's page, Add to list, reading orders | `feature:lists` UI 3,468 | 21, 48 | Done 2026-12-11: no instrumentation tests to port, 28 added; builds for the iOS simulator; four P2 review findings and one from Claude (place pages as rows) fixed in one round |
| 60 | A | Settings screens and first launch: the hub and its pages, the sign-in form, Source order, the Files import picker, first launch (`SourceStartFlow.kt`) | `feature:settings` UI 2,799 | 19, 44, 48 | Done 2026-12-12 (moved to lane A that day): 13 composable files drawn in `FeatureSettings`, the iOS licences file (11 components), `AppTextField(contentType:)`, the Files picker modifier; 26 tests added; review: 4 findings fixed in one round, 2 accepted as iOS deviations |
| 61 | A | R catch-up, part 1: `CoreModel` and `CoreDatabase` follow the refactor. `CoreModel`: `SourceProfile` and the profiles, `SourceCapability` (moved into `core:model`), `SeriesGrouping` with the one keyed series path (`seriesContainerId`, `isSeriesContainer`, `seriesGroupKey`, `belongsToSeries`, `buildSeriesContainer`, `deriveSeriesGrouping`) in place of the Kavita and Stump twins, `SourceOrder` (`inRailOrder`), the filter-panel, download-scope and `SourceTypeSupport` changes. First fix `core/model/.../IosFixtureWriterTest.kt` so it compiles against the keyed API (case names change with the functions), regenerate the fixtures, then make Swift pass them; callers of the removed Swift twins in other targets are updated to compile, their own logic is line 62. `CoreDatabase`: the unknown-source guard (mappers return nil, the SQL allowlist of `CatalogSourceTypes`), the nullable journal mappers, with the new Kotlin tests | `core:model` (+358 −239 in step 4), `core:database` (+195 −157 over R); `SOURCE_REFACTOR_PLAN.md` sections 4a, 4b, Guard, 4e | | Done 2026-12-11: writer fixed, fixtures regenerated (two new files), all 29 fixture suites pass; 45 Kotlin tests ported or updated (1 adapted: array identity); callers in five targets kept to the old behaviour; review found nothing |
| 62 | A | R catch-up, part 2: the ported feature, data and `AppCore` targets follow the refactor, target by target from the Kotlin diff `0f474ad9..09029a17` and `SOURCE_REFACTOR_PLAN.md`, "For the iOS port": `FeatureLibrary` (+108 −184), `FeatureDownloads` (+57 −44, unknown sources hide a batch), `FeatureSettings` (+21 −33), `FeatureLibraryShelves`, `FeatureNavigation`, `FeatureReaderComics` (`RemoteComicPageSource` now lives there on Android too), `DataRepository` (shared server access moved in from `app`), `AppCore` (line 28's contracts, now `source:core`), and `FeatureJournal` (+45 −33) if line 20 ported the Kotlin from before step 4. Line 61 left every caller of the removed twins and the renamed mappers on its old behaviour with explicit source checks (`sourceType == .KAVITA && isSeriesContainer()`, `try?` over `seriesContainerId` for a known source); the list of those sites is in `ios/reviews/r-catch-up-1-swift.md`, "Caller-site handoff for slice 62", and they are where this line starts. `FeatureLists` is not here: line 21 runs after this one and ports the new Kotlin. `DataKavita`, `DataGrimmory`, `DataStump`: R did not touch `data:kavita`, `data:grimmory` or `data:stump`; confirm with the diff and say so. Ends with the server-named references left in Swift outside the three server targets listed and justified, as Android's plan does | the diff above, about 800 changed Kotlin lines outside `app` and `core`, plus the moved `app` pieces | 20, 61 | Done 2026-12-11: every ported target follows `09029a17`; the `source:core` server contract in `AppCore`; 16 new Kotlin tests faithful, 1 partial; review found no production mismatch, three test and report findings fixed by Claude |
| 63 | A | Stump removal: the Swift follows the Android removal (the note above the table), file by file from that commit's diff: drop the `DataStump` target with `DataStumpTests`, its fixtures and the Kotlin fixture writer's Swift side, `StumpPartialCatalogFetchSupport` and its test, `SourceType.stump`, the Stump profile and the Stump bits in `CoreModel` (`SourceProfiles`, `SeriesGrouping`, `ListRules`, `DomainModels`), `CoreDatabase` (`CatalogSourceTypes`), `FeatureLibrary`, `FeatureLibraryCovers`, `FeatureNavigation` and anything a later slice added. A stored "STUMP" string follows the unknown-source guard, with a test per store that reads one. Keep `ios/reviews/data-stump*.md` as history | the Android Stump removal `ac9a06d1` (diff `09029a17..ac9a06d1`, 129 files), merged into `main` (fast-forward) and into `ios-port` as `4501db8a` on 2026-12-11. Swift-relevant: `SourceType.STUMP`, `StumpProfile` and the default Stump URLs, `StumpSeriesGrouping`, the `ListRules` hint ("Kavita, Grimmory, Local"), `KNOWN_CATALOG_SOURCE_TYPES_SQL` (the old migrations keep 'STUMP'), the two Stump cover directory names, the empty-state text ("connect a Kavita or Grimmory server."), the navigation icon branch; tests that used Stump as the second server now use Grimmory (default order Kavita, Grimmory, Local); new `RemoteCatalogSourceGuardTest` (port it); `AppActiveRouteStore` drops the Stump series key (for line 32/33 if not yet ported). Also the two Kotlin fixture writers this port added: delete `data/stump/src/test/kotlin/com/example/unifiedreader/data/stump/IosFixtureWriterTest.kt` (its module is gone) and drop the Stump cases from `core/model/src/test/kotlin/com/example/unifiedreader/core/model/IosFixtureWriterTest.kt`, which no longer compiles (`SourceType.STUMP`), then regenerate the `CoreModelTests` fixtures; `./gradlew :core:model:test` must pass again | 62 | Done 2026-12-11: `DataStump` and every Stump case gone from the Swift; fixture writer fixed, `:core:model:test` passes again; a stored "STUMP" is hidden and kept at every store, with tests; review found no production mismatch, three test findings fixed by Claude |
| 66 | A | Launch freeze (walkthrough 1, finding 1, the blocker): `LibrarySourceIndex.build` (`FeatureLibrary/LibrarySourceIndex.swift:48`) appends through `ModelOrderedMap`'s get/set subscript (`CoreModel/ModelStringCollections.swift`, no `_modify`), so every append copies the per-source array: quadratic, 14 to 16 s on the main thread for the user's 17,403 Kavita items. Build the arrays in a plain `Dictionary` and wrap them once (or add `_modify`). Then take the quick recompute off the main actor: `AppCatalogStateCoordinator.observeCatalog` (`AppCore/AppCatalogStateCoordinator.swift:89-110`) runs `computeQuick` inside `MainActor.run`; the Kotlin computes off the main thread. Cut the `ReadableItem ==` and `AppUiState ==` comparisons (4.6 s together at launch) where they run on every update. Proof (`ARCHITECTURE_RULES.md`: performance changes need measured proof): a benchmark test over a synthetic catalog of 20,000 items in two sources, before and after, numbers in the report; the phone check is line 73 | none new (compare `LibraryDerivedStateComputer` and its caller in the Kotlin) | – | Done 2026-12-13 (slice 66; `computeQuick` stays on the main actor as in the Kotlin; release on the Mac 0.60 s for the first publication, the index's remaining 0.5 s moved to line 67; phone check line 73) |
| 67 | A | Main-thread recomputes (walkthrough 1, findings 19, 20, 21): Search recomputes the whole library state on every keystroke (`AppViewModel.onLibrarySearchQueryChanged` → `AppLibraryStateRecomputeCoordinator.updateState`, about 360 ms a key): debounce as the Kotlin does, or filter only the results, off the main thread; opening the Lists tab costs 1.8 s in `ListsScreenState.synchronize` (through `ListHosts.update`): rebuild only what changed; each page turn costs about 150 ms in `AppPendingProgressFlushCoordinator.collect` (`ModelStringMap.init(_:uniquingKeysWith:)` rebuilt from the catalog): build it once or keep it incremental, off the main thread. Also (found by slice 66): `LibrarySourceIndex.build` still takes about 0.5 s in a release build on the Mac for 20,000 items after the quadratic fix (`deriveSeriesGrouping`, the `ModelStringMap` key handling: profile it) and the cold `computeQuick` 0.74 s; bring the first catalog publication under 300 ms in release without moving `computeQuick` off the main actor (Decisions). Benchmarks over line 66's 20,000-item catalog (`LaunchCatalog.swift`, opt-in `YABAI_BENCHMARKS=1`), before and after, in debug and release | none new | 66 | Done 2026-12-13 (slice 67; no debounce, as in the Kotlin; release on the Mac: first catalog publication 62 ms, keystroke 1.4 ms, Lists equal refresh 1.1 ms, page-turn collect 0.02 ms; phone check line 73) |
| 68 | B | Library screen speed and the marquee (walkthrough 1, findings 13, 18, 14): the shelf title marquee (`LibraryCardMarqueeState`, `FeatureLibrary/LibraryCoverActionCard.swift:6-35`) ticks every 16 ms through an `@Observable` value and re-measures the text (`YabaiUI/AppTextMeasurement.swift`), about 35 % of the idle main thread, also behind other tabs: animate render-side, measure once, pause when the card or the tab is not visible. Scrolling All books re-evaluates `LibraryScreen` (42 % of the main thread, a 250 ms hitch, a 2.1 s stall): keep scroll-driven state out of the screen's body, cache `availableSortModes` and the count labels, keep `ReadableItem` copies out of the grid. Reselecting the Library tab scrolls to the top (check what Android does first). Proof: scroll metrics (`XCTOSSignpostMetric.scrollingAndDecelerationMetric`) and main-thread time in `YabaiUITests` on the simulator with a large seeded library, before and after | none new | – | Done 2026-12-13: the marquee render-side and paused when hidden, scroll reads out of the screen body, cached labels, an equatable cell model, reselect scrolls to the top; measured with a seeded 20,000-book library and `W9SimulatorMeasureTests` on the simulator (scroll CPU about halved); the phone check is line 73 (added 2026-12-13 from `ios/reviews/phone-walkthrough-1.md`) |
| 69 | B | Reader behaviour on the iPhone (walkthrough 1, findings 3, 4, 9): comic Auto in portrait shows and turns one page: the page strip decides spreads from its own size (`FeatureReaderComics/ComicPagePreviewStrip+Views.swift:52`, about 440×90, so always pairs); give it the reader's size, then reproduce the two-page turn (78 → 80) in a test before fixing it (the user is not sure they see it); a swipe from the screen's left edge always leaves the book, never turns back, in the EPUB and the comic reader (the user confirmed 2026-12-13; `layout.md`, The iPhone); the status bar hides while reading and returns with the bars on the iPhone whatever the immersive option says (the user confirmed; `FeatureReaderCore/ReaderHost+Views.swift:150`) | none new | – | Done 2026-12-13: the strip takes the reader's spreads; the 78 → 80 turn did not reproduce on the Mac (phone check in line 73); rotation late in a book no longer finishes it; a shared 20 pt left-edge strip leaves the book in the EPUB and the comic; the status bar hides with the bars (added 2026-12-13 from `ios/reviews/phone-walkthrough-1.md`) |
| 70 | B | Reader accessibility and idle (walkthrough 1, findings 10, 6): the reader's glass bars expose Back, settings (Aa), contents and the page slider as labelled accessibility elements (VoiceOver can leave a book), and `YabaiUITests` taps them by identifier instead of by coordinates; find what keeps a reader busy after its panels have been opened (XCUITest waited about 20 s for idle each step, and leaving took about 20 s; suspects the dock's page strip and the slider) and stop it, measured with `YabaiUITests` on the simulator | none new | 69 | Done 2026-12-13: labelled bar controls with identifiers and an adjustable page slider in the three readers; W3 taps by identifier; the seed adds a generated EPUB and CBZ; W10 found the readers idle after their panels on the simulator (finding 6 not reproduced, phone check in line 73) (added 2026-12-13 from `ios/reviews/phone-walkthrough-1.md`) |
| 71 | C | App shell and defaults (walkthrough 1, findings 2, 11, 5, 7): a launch screen (`AppLaunchSplash` in the design system; the app target sets `INFOPLIST_KEY_UILaunchScreen_Generation` with no content, `ios/Yabai.xcodeproj/project.pbxproj:263,290`); the app icon, from the Android icon or the design system (no new design; if neither fits, `SLICE BLOCKED` and ask); All books and the series page start at Small, three columns, on the iPhone (`defaultLibraryGridCellSizeDp = 176` in `FeatureLibrary/LibraryGridConfiguration.swift:76`, used by `AppCore/AppUiState.swift:101`). The user never chose Large: if the old default was stored rather than picked, decide whether to migrate it and record why in Decisions | none new | – | Done 2026-12-13 (slice 71, branch `claude/ios-slice-lane-c-71`) |
| 72 | C | Small library and screen fixes (walkthrough 1, findings 12, 15, 16, 17 and question 6): the In progress shelf also counts and shows the reading card's book (the user's choice 2026-12-13: Filters counts 9, the shelf 8; check what Android does and record any difference in Decisions); shelf covers fit their 96×144 frames (reported 96×171, cropped at the top); top-level screens (Settings, Journal) fade the scroll edge under the status bar; the scrolled book page carries the book's title in its header instead of an empty band (check its guideline first); first launch: each server row is one accessibility element, Kavita's row opens its Connect page on the first tap, and the screen goes idle (an endless animation is suspected) | none new | – | Done 2026-12-13 (slice 72, branch `claude/ios-slice-lane-c-71`) |
| 73 | A | Phone walkthrough 2 (Claude, no Codex; needs the user's iPhone on the cable, unlocked, Auto-Lock Never, and about 1 GB free on it): rerun `YabaiUITests`' flows with `xctrace` (Time Profiler; Animation Hitches with `--time-limit`, never stopped with Ctrl-C) on a Release build, and compare with walkthrough 1. Then what walkthrough 1 could not check: a PDF and a CBR (each left on the page it started on), landscape, the comic edge swipe, the Kavita settings page, hitches after the first minute. Report `ios/reviews/phone-walkthrough-2.md`, its questions at the end, findings that need work as new lines | – | 66, 67, 68, 69, 70, 71, 72 | Done 2026-12-13: `ios/reviews/phone-walkthrough-2.md`. The launch freeze is gone (first frame 0.47–0.56 s, main thread quiet from 2.5–3.5 s), the idle library is at 0 %, Lists 0.9 s; slices 69–72's phone checks pass; Animation Hitches cannot record on this phone; findings became lines 74, 75 and 76 |
| 74 | B | Reader fixes from walkthrough 2 (findings 1, 2, 5): the PDF reader in portrait shows a blank page (the page image is in the tree, 440×860 at 100 % zoom; the strip's thumbnails draw; landscape renders) and its side and centre taps do nothing (`test04`, Subway Art). The EPUB's page number jumps on single turns (157 → 166 on a swipe; 165 → 148 and 149 → 166 on taps), the opposite turn does not come back, a reopen shows another page than the saved one (165 saved, 160 shown), and W6's three taps forward and three back moved the saved place 152 → 157: reproduce with the simulator's seeded EPUB, make the page label and the saved locator follow the screen shown, and check quick taps during a running turn. VoiceOver: the EPUB exposes the whole chapter's text (about 200 elements, most off screen) before the bars, the comic reads its subtitle after Settings, and the settings button is "Reading settings" in the comic and "Reader preferences" in the EPUB (take the Android wording). Proof: UI tests on the simulator (a turn there and back returns to the same page and saved locator; the PDF page draws in portrait and turns), then the phone in the next walkthrough | – | none new | Done 2026-12-13 (slice 74): the PDF draws and turns in portrait; EPUB turns, chapter crossings and reopens keep the screen, label and saved place; title and subtitle are one VoiceOver element, the bars still follow the page (Decisions); landscape bar taps split to line 77 (added 2026-12-13 from `ios/reviews/phone-walkthrough-2.md`) |
| 75 | C | Small screen fixes from walkthrough 2 (findings 3, 4): every reader sheet (the comic's and the EPUB's Reading settings, the EPUB's Contents) has two close buttons, because `AppFloatingPanel` (`YabaiUI/AppFloatingPanel.swift:112`) always draws an `AppPanelHeader` with a close, even with no title, and the reader panels draw their own header: keep one, as Filters does (check the guideline). The library's sort chip truncates to "Last…" once the count ("2,190") shows: check what the design system says for a narrow heading row first | – | none new | Done 2026-12-13 (slice 75, branch `claude/ios-slice-lane-c-75-d7428b`; landscape and the phone open) |
| 76 | A | Speed leftovers from walkthrough 2 (findings 6, 7, 8): scrolling All books still takes 30–32 % of the main thread, mostly AttributeGraph invalidation (`UpdateStack::update`, `propagate_dirty`) with `LibraryScrollTracking`, `LibraryViewportTracker.report` → `LibraryScreenState.reportViewport` and `LibraryMeasure.body` on top: find what each viewport report invalidates (the SwiftUI instrument) and keep it out of the grid's inputs. A page turn costs about 150 ms of main thread because the reader's updates re-run `AppUiState.selectedItem` (a `ReadableItem` copy, about 50 ms), `isReading` and the hidden library's shelves (`LibraryShelvesZoneState.contextActions` → `LibraryScreenState.canSelect`): keep a reader's updates from invalidating the library screen. The Kavita shelf marquee redraws its text on the CPU every frame while it runs (`ResolvedStyledText.TextLayoutManager.draw`, about 30 % of the main thread for 4–7 s after the library appears): move a pre-rendered title instead. Proof: `W9SimulatorMeasureTests` and `W10SimulatorReaderTests` on the simulator with the seeded library (scroll CPU, `XCTOSSignpostMetric` scroll hitches, main-thread time per turn), before and after; Animation Hitches cannot record on the phone | – | none new | Done 2026-12-13: scroll viewport out of the grid inputs, selected-item index and a route observation key, rasterised marquee strip; scroll about 7–8 % fewer instructions on the simulator, turns and the marquee need the phone (Status); review: one P2 fixed in one round |
| 77 | B | Reader bars in landscape: after rotating a reader to landscape the bar buttons are not hittable (`W12ReaderFixesTests.testLandscapeSettings`: "epub Settings covered, comic Settings covered"; `reader-settings` at 837,15 and `reader-back` at 77,15 on a 956×440 window, while the chrome's accessibility group stays 424×404 at 70,8, its portrait size). Found by slice 75 on the simulator, confirmed by slice 74 in the EPUB and the comic, older than slice 74. Compare the outer and inner safe proxies, the painted bar edges and the accessibility parent after rotation (review `ios/reviews/reader-fixes-2.md`, "Landscape Settings": first suspect the spanning `.contain` group in `ReaderChrome.swift` keeping the portrait union; else the overlay's proposal from `ReaderHost+Views.swift`); never recreate the reader or navigator to refresh a bar. Check on the phone whether it happens there. Proof: W12 landscape passes (EPUB, comic, PDF), then portrait again | – | none new | – | Open (added 2026-12-13 by slice 74) |
| 78 | A | Review progress and sync on the integrated build. Read offline, force quit, reconnect and reconcile with a second device. Inject a failed save and retry. Compare the locator, finished state and Journal on both devices, including duplicate sessions. | none new | 74, 75, 76 | Open for device verification (2026-12-14) |
| 79 | A | Review downloads and local imports. Interrupt a large download, exhaust storage, lose the file provider and retry. Test duplicates, colliding names, damaged metadata and offline reopen after relaunch. Removing a local copy must leave the server book intact. | none new | 78 | Open for device verification (2026-12-14) |
| 80 | B | Review PDF and comics on iPhone. Verify line 74 in portrait, rotate mid-turn, zoom, switch reading direction and resume a large CBZ and CBR under memory pressure. Check both page and zoom on return. | none new | 74, 75, 76 | Open for device verification (2026-12-14) |
| 81 | B | Review accessibility from setup through the library, Add books, downloads and reader controls. Check VoiceOver order and focus after dismissals, Dynamic Type, Reduce Motion and competing gestures. Record any tasks that require sight or a precise swipe. | none new | 79, 80 | Open for device verification (2026-12-14) |

### The `app` split (line 11, decided 2026-12-08)

The Android `app` module (198 files, 29,974 lines) is surveyed in `ios/reviews/app-core-survey.md` and reviewed in
`ios/reviews/app-core-survey-review.md`. Their file lists, line counts and test classifications stand. Their
slices (§11 to §36), "Needs" and "Corrected queue lines" do **not**: ported as whole files they are one cycle.
Lines 12 to 46 replace them. A session that takes one of those lines reads this section first.

**The targets, lowest first.** A target may depend only on targets above it in this list.

1. `CoreModel`, `CoreCommon` (new), `CoreNetwork`, `YabaiUI`
2. `CoreDatabase`
3. `DataKavita`, `DataGrimmory`, `DataStump`: the API clients, nothing from `app`
4. `DataRepository`: `data:repository`, the shared server access, the catalog repositories
5. The feature targets, with exactly the feature-to-feature dependencies their Android modules have (read
   "is used by": `ReaderPreferences` → `ReaderCore` → `ReaderComics`, `ReaderEPUB`, `ReaderPDF`;
   `ReaderPreferences` → `Library` → `LibraryShelves`, `Downloads`, `Journal`, `Lists`; `ReaderPreferences`,
   `Navigation`, `Translation` → `Settings`; `LibraryCovers` uses no other feature). One addition, on a data
   target: `FeatureReaderComics` may use `DataRepository`, for the session protocol.
6. `DataLocal` (new): local files, over `FeatureReaderComics`
7. `AppCore`: source-neutral coordination and every adapter that joins two features
8. `AppKavita`, `AppGrimmory`, `AppStump` (new): one server each, over `AppCore`
9. The app target `ios/Yabai`: builds the concrete objects and the screens

**Rules for the slices.**

- `AppCore` names no server. Where the Kotlin takes a concrete Kavita, Stump or Grimmory class, the Swift takes
  a protocol (or a list of them) declared in the lowest target that owns the idea; the class that conforms lives
  in its server target and the app target passes it in. A Hilt constructor that picks concrete sources is app
  wiring, not part of the ported type.
- A file from `app` goes into a feature target only if that adds no dependency on a sibling feature the Android
  module does not have. Otherwise it goes to `AppCore`.
- A logic slice that needs a plain value type or pure function from the kit (`appCount`, the toast message types)
  adds just that to `YabaiUI`, with no view. Line 10's kit slices build the views around it.
- A slice that finds an edge nobody listed (the owners were checked against imports, not compiled) applies the
  first two rules, says so in its report, and the session adds a row to the table below. If the rules do not
  settle it, the slice stops as blocked; it does not invent a target.
- Not to be copied into Swift as they are (survey, "Findings"): the five coordinators over 250 lines get split
  by the slice that ports them; `AppViewModel` is not rebuilt as one 1,150-line type; `AppStartupInitializer`
  keeps only the download recovery (`ensureScheduled`); `RemoteDocumentReadCache` is Grimmory's.
- A Kotlin test that builds real server coordinators (through `AppViewModelTestSupport` or directly) is not
  ported into an `AppCore` test target; it is set aside for line 43.

**Contract owners.** Each row removes one back-edge of review finding 1.

| Contract | In Kotlin today | Swift owner | Concrete side |
|---|---|---|---|
| Stored sessions, session store | `SourceSessionContracts.kt`, `EncryptedSourceSessionStore.kt`, `EncryptedCredentialStore.kt` | `DataRepository` (line 22), one Keychain-backed store | each server target keeps its own session type and field mapping |
| Credential cipher | `GrimmoryCredentialCipher` in `GrimmoryCredentialStore.kt:58` | none: the Keychain replaces it | |
| Address failover, token renewal, URL validation | `RemoteServerAddressFailover.kt`, `TokenRefresh.kt`, `RemoteAccessSessionSupport.kt`, `ServerBaseUrlValidation.kt` | `DataRepository` (22) | |
| Connectivity policy and monitor | `RemoteSourceConnectivityPolicy.kt`, `AppNetworkConnectivityMonitor.kt` | `DataRepository` (22); the monitor behind a protocol over the system's path monitor | |
| Shared cache-name helpers | `GrimmoryCacheHelpers.kt:9-65` | `DataRepository` (22) | the Grimmory names stay in `AppGrimmory` |
| Application scope | `@ApplicationScope` in `core:common` | `CoreCommon` (12) as `TaskScope` | the app target makes the one scope |
| Startup tasks | `AppStartupTasks` in `AppStartupInitializer.kt:11` | `CoreCommon` (12) | `AppStartupInitializer` in `AppCore` (35) |
| Archive inputs | `LocalDocumentRecord`, the image-name predicate and natural comparator in `LocalDocumentSupport.kt` | `FeatureReaderComics` (25) | the database mapping stays in `DataLocal` (27) |
| Description source | `RemoteBookDescriptionSource` in `BookDescriptionRepository.kt:19` | `FeatureLibrary` (16), with the repository | Kavita and Grimmory sources in their targets (40, 41) |
| Remote page source | `RemoteComicPageSource.kt` | `FeatureReaderComics` (26) | Kavita and Stump page sources (40, 42); the composite over a list in `AppCore` (36) |
| Sync requests, preparations, results | `SourceSyncResults.kt`, `RemoteCoordinatorSupport.kt` | `AppCore` (28) | the three coordinators (40, 41, 42) |
| Progress-push warning text | `progressPushWarningMessage`, `AppProgressSyncNoticeController.kt:75` | `AppCore` (28) | |
| Sync-time store | `SourceSyncTimeStore` in `SourceSyncTimes.kt:23` | `AppCore` (28) | |
| App-state types | `AppUiState.kt`, `AppProgressSyncNotice`, `AppPendingRemoteSyncSummary`, `AppToasts.kt` | `AppCore` (30), before any controller that uses them | |
| Session-to-connection conversions | `AppViewModelSupport.kt` | the shared one in `AppCore` (28); `toStoredSession` per server (40, 41, 42) | |
| Local availability | `RemoteItemLocalAvailability.kt` | `FeatureDownloads` (24), with a read-cache protocol | `RemoteDocumentReadCache` in `AppGrimmory` (41) |
| Cover information for backfill | three credential stores in `DownloadedRemoteCoverCacheBackfillSideEffect.kt:48-50` | a protocol in `AppCore` (31), beside the backfill | each server target |
| Source controller, health check | `App…RemoteSourceController.kt`, `RemoteSourceConnectivityStartupCoordinator.kt` | protocols in `AppCore` (35) | each server target |
| Library top-bar state | `LibraryRefreshTopBarState`, `LibraryTopBar.kt:178` | `FeatureLibrary` (16) | drawn by the app target (46) |
| Book-page and search rules | `LibraryBookPageHost.kt`, `LibrarySearchPanelHost.kt` | `FeatureLibrary` (16) | thin hosts in the app target (46) |
| Reader access choice | provider closures in `AppModule.kt:820-882` | `AppCore` (36) | |
| Lists hosts' use of `AppViewModel` | `AppHomeReadingOrder.kt`, `AppReaderListContextSaver.kt`, `ListsRoute.kt` | protocols and callbacks in `AppCore` (37) | hosts in the app target (46) |
| Top-bar pieces used by Lists | `ThemedTopBarContainer`, `DrawerMenuButton` in `UnifiedReaderTopBars.kt` | `YabaiUI`, with line 10's kit (the phone has no drawer) | |
| Count formatting | `appCount` in `core:ui-components` | `YabaiUI` (39 adds it if the kit has not) | |

Two places differ from the list the user accepted, both because of the sibling-feature rule: the cover
information protocol sits in `AppCore` beside the backfill (the cover adapters need `FeatureLibrary` and the
comics codecs, which `feature:library-covers` does not depend on), and of the page-source cache controller only
the protocol stays in `FeatureReaderComics`; the composite class is in `AppCore`.

**Where each survey section went.**

| Survey | Line | Survey | Line |
|---|---|---|---|
| §11, §12 | 22 | §24 | 33 |
| §13 | 29 | §25, §33 | 32 |
| §14 | 25 | §26 | 31 |
| §15 | 27 (`LibraryItemActions.kt`: 33) | §27 | 34 (types: 30; warning text: 28) |
| §16 | 23 (catalog), 16 (descriptions) | §28 | 35 (sync times: 28; controllers and health checks: 40 to 42) |
| §17 | 26 (base), 36 (downloaded, composite) | §29 | 36 (local availability: 24) |
| §18 | 31 | §30 | 29 |
| §19 | 24 | §31 | 37 (screens: 46) |
| §20 | 39, 40 | §32 | 38 (toasts: 30; server-built tests: 43) |
| §21 | 42 | §34 | 45 (access choice: 36; root hookup: 46) |
| §22 | 41 (cipher and shared helpers: 22) | §35 | 44 |
| §23 | 28, 30 (per-server conversions: 40 to 42) | §36 | 46 (library rules and top-bar state: 16) |

§37 (413 lines) is not ported.

Repository plumbing, to do before iOS commits reach `main`:

- `.github/scripts/release-notes.sh` skips only Markdown and `docs/` commits, so iOS commits would show up in the
  Android app's "What's new". Make it skip commits that touch only `ios/`.
- `.github/workflows/ci.yml` runs the Android tests on every push. Skip them for iOS-only pushes and add a macOS
  job that runs `ios/scripts/kit-test.sh`.

## Android to iOS

| Android | iOS |
|---|---|
| Readium Kotlin toolkit (EPUB) | Readium Swift toolkit; the same concepts (publication, locator, preferences, decorations) |
| `PdfRenderer` | PDFKit, keeping the one-page-with-tap-zones reader, not PDFKit's continuous scroll |
| zip and junrar (CBZ, CBR), `BitmapFactory` | a zip library, a RAR library, ImageIO downsampling |
| Page curl, AGSL `RuntimeShader` | a Metal shader with the same geometry and commit rules |
| Room | SQLite through GRDB |
| Ktor, kotlinx.serialization | URLSession, Codable with the same JSON field names |
| WorkManager downloads | background URLSession, keeping the resume-after-completed-files rule |
| DataStore and SharedPreferences | UserDefaults |
| Android Keystore (DeepL key), stored sessions | Keychain |
| ML Kit translation, DeepL | Apple's Translation framework, DeepL |
| File picker with a kept permission | the Files picker; the file is copied into the app |
| Haze blur | SwiftUI materials |
| System Dynamic theme (Android dynamic colour) | a "System" entry: Paper in light, Graphite in dark |
| Per-theme launch splash | a static launch screen plus a first view in the theme's colours |
| Predictive back, process-death restore | the system back swipe, state restoration |
| APK updater | not ported |

## Parity checklist

The checklist lives in `ios/parity/`, one file per area, written from a read-only survey of the Android code on
2026-12-06. It is a first pass: the slice that ports an area re-reads the owning Kotlin module and corrects the
file. A line is ticked only when it is verified on the phone.

- `ios/parity/library.md`: home shelves, library grid, series and book pages, filters, sort, search, covers,
  navigation frame.
- `ios/parity/readers.md`: the shared reader frame, comics, PDF, EPUB, reader preferences, translation.
- `ios/parity/journal-lists-downloads-settings.md`: journal, lists, downloads, settings, first launch, local
  file import, the component kit, themes, and the updater parts that are dropped.
- `ios/parity/data-sync.md`: the three servers, the database, the domain model, startup and background work.

Each file ends with three lists worth reading before a slice: Android mechanisms that need another approach,
rules found only in tests or comments, and what the survey could not determine.

## Device and signing

From notes of an earlier iPhone project on this Mac (November 2026); re-check when phase 3 starts:

- Xcode 27.2 is installed and was set up; an iPhone was paired over USB with Developer Mode on, and a Personal
  Team build was signed, installed and run.
- The target's team is chosen in Xcode under Signing & Capabilities. The first signing may show a macOS dialog
  asking for access to the signing key, which the user answers.
- After the first install the phone may refuse to launch the app until the developer is trusted in
  Settings › General › VPN & Device Management. The phone must be unlocked and connected.
- A free account cannot use capabilities that need the paid programme. Check each capability the app wants
  (background downloads are fine; anything iCloud or push is not needed).

## Open questions

- **The reader overlay keeps its portrait width after a rotation on the simulator**: confirmed by slice 74 in the EPUB and
  the comic; now queue line 77.
- **An intermittent main-thread stall after opening a reader on the simulator** (found 2026-12-13, slice 74): in 3 of 7
  full `W12ReaderFixesTests` runs the app stayed busy for over 60 s right after a cover tap (XCUITest: "main thread busy
  for 30 s", "idle notification not received"), once with the PDF, twice with the EPUB; never in single-test runs or in
  3 runs with a CPU watcher that would have sampled it. Two other lanes were building and measuring at the time. Not
  sampled, so not known to be the app's. Next time it shows: `sample <pid>` of the simulator's `Yabai` process (script
  in slice 74's notes, `watch.sh`), and check it on the phone in the next walkthrough.
- **The Design System artifact is behind the repo** for slice 75's two README changes (`LibraryHome`,
  `AppSectionHeading`): republish them.

- **Phone walkthrough 2's questions wait on the user** (2026-12-13, `ios/reviews/phone-walkthrough-2.md`, Questions):
  a CBR to check (none on the phone or the Mac); whether the walks' synced Journal sessions (about 20 s each) are
  acceptable or need a test-only switch; a look at the app icon; one try with VoiceOver in an EPUB; whether PDFs are read
  on the phone (the order of line 74).

- **Animation Hitches does not record on the phone** (found 2026-12-13, walkthrough 2). Attached (`xctrace record
  --attach yabai`; lowercase, as `Yabai` matches the test runner and a pid is not found) xctrace asserts when saving
  (`DTKTraceTapMessageHandler.m:76`) and leaves an empty trace, whether the app exits first or the time limit ends it;
  launched from xctrace, the recording disconnects when `xcodebuild` connects for the UI test. Each failed attempt left
  6–9 GB in `$TMPDIR/instruments*.ktrace` (one filled the disk). Time Profiler attached works. Measure hitches on the
  simulator (`XCTOSSignpostMetric`) or with Instruments by hand; after any xctrace run check `$TMPDIR` for leftovers.

- **A tap curl still animating when the phone rotates commits the old spread index** (found 2026-12-13, slice 69 review,
  pre-existing): from 78–79 in landscape Auto, a right-zone tap's curl that is still running when the phone turns to
  portrait lands on page 41 (the old index 40 in the new single-page plan). The Kotlin also commits a captured index;
  Android's rotation lifecycle was not checked. Rare (a rotation inside the curl's animation); a small lane B task. Phone walkthrough 2 (2026-12-13) tried it once on the phone: not reproduced (the turn was dropped and the comic stayed on p. 78).

- **The simulator cannot show the Kavita marquee's text cost or the phone's turn cost** (found 2026-12-13, slice 76).
  Time Profiler on the simulator shows no CPU text drawing in the app, and a turn there is mostly Readium's navigator;
  the scroll's CPU time moves with the Mac's load (compare retired instructions). Check findings 6–8 of walkthrough 2
  in the next phone walkthrough. `W12SimulatorSpeedTests.testComicTurns` timed out opening the comic under heavy load
  and has not passed yet; the library's source menu items were not found by `pickSource` on the simulator.

- **A release build of the test targets crashes the Swift compiler** (found 2026-12-13, slice 66). `swift test -c
  release -Xswiftc -enable-testing` dies in LLVM's coroutine split on `AppIntegrationTests`
  (`AppViewModelRemoteDownloadsTest.downloadGrimmoryItem`, Swift 6.4.2, Xcode's toolchain); the debug build is fine.
  Release benchmarks therefore run with that target left out of `Package.swift` for the run (restore it afterwards).
  The app's own Release build works (slice 68 built it for the simulator).

- **`added_book_page_top_and_pinned_primary_render` is flaky** (found 2026-12-12, slice 65). It failed once in a full
  `kit-test.sh` run outside the sandbox (two renders of the same book page differ by more than a pixel) and passed on
  two reruns of `FeatureLibraryTests`. Slice 65 touched the book page's views (an Add to list slot). Rerun once before
  treating it as a failure; a fix (wait for the render to settle) is a small lane B task.
- **A library recompute that is still running can leave a stale presentation** (found 2026-12-12, slices 43 and 64
  reviews). `AppLibraryStateRecomputeCoordinator.swift:74–82,112–119` can show a quick result while its last full
  computation still describes the earlier state; returning to that earlier signature cancels the pending work and keeps
  the quick presentation. Two repros in the reviews: tap into a Kavita series and press Back before the selection's
  recompute finishes (the series issues and the `kavita:series:` scroll key stay, even after later refreshes;
  `reviews/app-integration-2.md` finding 1), and Server → Local → delete a download before the recompute finishes (the
  Local facet stays; `reviews/app-integration-1.md` finding 2, not reachable today because the delete action appears
  only after the refresh). The Kotlin has the same branches (`AppLibraryStateRecomputeCoordinator.kt:125–145,340–343`);
  its tests run on unconfined dispatchers and never hit the window, so whether Android shows it is not known. Decide
  after checking on the tablet (open a series, press Back at once, on a large library) whether the fix goes into both
  apps or Swift only; the tests cover only the completed-tap sequence.
- **Line 46's phone checks** (2026-12-12). On the iPhone: launch and first launch, Files import and the Files app's
  yabai folder, the EPUB fonts, the edge swipe leaving a reader versus a page turn, the reader's place kept without an
  explicit flush, portrait lock with the three readers turning to landscape and back, sheets stacked over the book page
  and Downloads, the keyboard in search, the tab bar's selected tab in Paper and a character theme, and the source button
  beside Offline and Downloads. Since line 65 also the Lists tab: a list's page and the editors at the gutter, Add to
  list's height, Remove from library's confirmation over a list page, the CBL import from Files. The review also lists the instrumentation cases that are only Mac tests
  (`reviews/app-frame.md`, "Test parity"); an app-hosted UI test target could now run them, and the Readium tests.
- **The `AppTabBar` guideline and the tab tint** (2026-12-12, slice 46). For a design-system session: say that on the
  iPhone the selected tab's tint is the selected content role, not the indicator fill (Decisions).
- **`addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload` fails often inside Codex's sandbox** (found
  2026-12-12, slice 37). Slice 36's test failed at `DownloadedRemoteComicPageSourceTest.swift:170` (`current != old`,
  the solid-extraction directory did not change after invalidation) in 4 of about 6 sandboxed `AppCoreTests` runs, and
  passed in the full run outside. Not investigated: rerun once, and look at it if it fails outside the sandbox.
- **Startup can drop the saved series selection** (found 2026-12-12, slice 33 review). With the app's composite catalog
  repository, the readiness flag can reach the snapshot before the hydrated items: the intermediate snapshot is
  "remote hydrated" with only the local item, so `retainedSeriesKeys` drops the saved Akira series (39 of 40 runs in a
  scratch test; 0 of 40 with the direct repository). The Kotlin clears the key for the same snapshot too; whether Android
  ever emits it is not known. Check the sequence on Android (open a series, kill the app, relaunch) before deciding where
  the fix goes; lines 35 and 38 should cover startup over the composite repository. Line 35 (2026-12-12) reproduced it
  over the composite repository through the hydrator: local only, not ready, selected → local only, ready, cleared →
  three items, ready, cleared (`addedOpenQuestionStartupCanDropTheSavedSeriesSelection`, asserting the Kotlin's
  behaviour). Line 38 (2026-12-12) kept the Kotlin's behaviour through the owner too (the cleared key is saved).
  Still needs the Android check: the user opens a series, kills the app, relaunches, and says whether the series is
  still open; if Android keeps it, the fix goes into the startup hydration (lines 35 and 38's code).
  Line 43 (2026-12-12): the faithful port of "series route survives process death until the catalog has loaded"
  (items and readiness sent back to back) lost the key in 3 of 80 runs in the review; the cause is that Swift's
  `ObserveAppCatalogSnapshotsUseCase` collects items and readiness in separate tasks where Kotlin combines them. The
  two affected assertions run under `withKnownIssue(isIntermittent: true)`: remove it when this is fixed.
- **The System tile's preview on the phone** (2026-12-12, slice 60). The root modifier publishes the appearance it
  reads above itself as `systemAppearanceIsDark`, and the theme page previews System from it. On a device
  `preferredColorScheme` for a fixed theme may override the window's appearance, so that value could be the forced one
  and System would preview Paper or Graphite by the chosen theme, not the phone. Line 46 (2026-12-12) reads the scene's
  screen traits instead (`ScreenAppearance.swift`); still to check on the iPhone: a fixed theme with the phone in the
  opposite mode, and a live change with Settings open.
- **Slice 60's design-system follow-ups** (2026-12-12). For a design-system session: `SettingsScreen` could name the
  Reading › Translation row (when the service exists), the optional Tags row, the compact Server row's pill under the
  account, the generated theme thumbnails, the Filter chips tab pills, the AutoFill roles of `AppTextField`, and that
  the iPhone's licences list follows the linked packages.
- **Slice 57's design-system follow-ups** (2026-12-12). For a design-system session: `ReaderTranslation` should say
  the iPhone wording (Decisions, 2026-12-12), Apple's download prompt in place of "about 30 MB", no Remove in Settings ›
  Translation with the removal caption, the Keychain-failure line in the key dialog, and that Open in… shares the
  translated text; a phone icon (Material Symbols `smartphone`) should be added to the Android drawables and generated,
  to replace `tablet_android` in the provider chip and the card footer on the iPhone; `layout.md` could say the
  Downloads sheet stays under the book page it opens.
- **The RAR fixture test is fragile** (found 2026-12-11, slice 59). `FixRound1ArchiveTests`' "a solid RAR cache hit
  survives payload damage with the same signature" restores the copied fixture's modification date through
  `FileManager.setAttributes`, which keeps microseconds; when the built fixture's mtime has nanoseconds just under a
  millisecond (here `.486999746`, rounded to `.487000`), the millisecond signature changes and the test fails on every
  run of that build. About 1 build in 2,000. Copying the fixture again (a `touch` and a rebuild) clears it. Not this
  slice's code; for lane A or a small fix: restore the date with `utimensat` (nanoseconds) or compare the signature
  computed after the restore.
- **Slice 59's kit pieces and sheet heights are not in the design system** (2026-12-11). For a design-system session:
  `AppListNumberBadge` (white tabular number on a 62% black capsule), supporting text on context-menu and native-menu
  actions (including a greyed Edit's reason), the list-cover title and reading-order card type, and on the iPhone the
  heights of What Lists shows and the rule picker (half to full) and of a rule's value sheet (content).
- **Slice 58's kit pieces are not in the design system** (2026-12-11). For a design-system session: the journal bar chart (72 high, empty and minimum stubs, highlighted windows, sparse labels), the calendar heat cell, today ring and legend, the journal's figure and unit styles and split bar, the finished badge and short-visit row, the four-row skeleton, the cover-tinted sheet and header, the page stack inside a sheet (`AppSheetNavigation`), and the Finished screen's close contract.
- **See all and the book title on the iPhone are not in the design system** (2026-12-11, slice 56). For a design-system session: (1) See all as a pushed Library-tab page (system bar with Back, the shelf's name and •••, the shelf tabs as the first content row, the tab bar staying), searched by the tab bar's button with no field, Back clearing a query first; grid options in the half sheet, list options a system menu; (2) a book-title style for the book page (Kotlin's inline 30/34 Medium; Swift keeps it as a named constant); (3) the series page's "heading with Filters and sort": the Kotlin shows no catalog heading and no sort inside a series; (4) the kit's optional sheet header view and the sheet's internal edge-back.
- **Slice 55's design-system follow-ups** (2026-12-11). For a design-system session: (1) `LibraryTags` and Filters should say that a grouped country or era pile offers Sort tag only when it stands for exactly one tag or location, and then sorts that tag, never the label; (2) `layout.md`'s iPhone sheets: a content-height sheet scrolls its body when taller than the screen, header and footer kept; (3) Exact pages is a page inside Filters on the iPhone; (4) the new kit pieces `AppFacetValueRow`, `AppFlowRow`, `AppMarkedText`, `AppRemovableChip` and the sort long press on `AppCheckRow`/`AppTimeline`; (5) the search screen forwards each edit (no debounce). Also: Android's Filters has no tag-sort long press although the guideline asks for it.
- **Three Kotlin instrumentation tests look stale** (found 2026-12-11, slice 54). `LibraryShelvesTopSlotTest`'s
  `reading_card_shows_issue_title_and_page` and `loading_transition_does_not_show_stale_shelves_for_new_browse_context`
  expect separate "Chapter 7" and "Page 3 of 10" nodes, and `LibraryShelvesZoneActionsTest`'s
  `readingCardDetailsOpensTheBookPage` expects "CONTINUE READING"; the current Kotlin card draws "Chapter 7 · Page 3
  of 10" in one line and the overline in sentence case. The Swift ports keep them disabled by name, with active
  replacements over the current Kotlin text. Run them on the emulator or tablet: if they fail, fix the Android tests.
- **The rating badge's colour** (found 2026-12-11, slice 54). Android draws it in Material `secondary`/`onSecondary`
  (the sync accent); the badge still uses `secondaryContainer`/`onSecondaryContainer`. Since 2026-12-12 the tokens have
  `secondary` and `on-secondary` (design-system commit `23a41e99` merged into `ios-port`), so switch the badge.
- **Slice 54's kit pieces are not in the design system** (2026-12-11). `AppCoverButton`, `appContextMenu`/
  `AppContextAction` (the long-press menu), `AppCoverBadge`, `AppCoverProgress`, `AppSegmentedProgress` and the Core
  Text title fitting. For a design-system session, with slice 53's pieces.
- **Running iOS-only tests** (found 2026-12-09, slice 52). `FeatureReaderEPUB`'s five Readium tests compile for the
  iOS 26 simulator but never ran: `xcodebuild test` timed out "while preparing to run tests" on every simulator
  tried (two booted by other sessions, one freshly booted), and the package scheme cannot test on iOS at all
  (`CoreModelTests` uses `Process`). Untried: a scheme with only the EPUB tests on a quiet machine, a test target
  hosted in the app (lines 45, 46), or running them from Xcode. Until one works, the adapter is checked only by
  compiling. For the session that takes line 53, or the user. Slice 53 (2026-12-10) did not retry: its Readium
  binding also only compiles. Still for the user, or the app-hosted test target of lines 45 and 46.
- **`anchoredCardStartsItsOwnEntrance` under load** (lane B, since slice 48). It now fails in most full
  `kit-test.sh` runs (both of slice 53's) and passes alone. It sleeps 400 ms and expects the entrance animation to be
  mid-way and then done. A fix (drive it with a frame clock, or wait for the last width) is a small lane B task.
- **The design system and slice 53's kit pieces** (2026-12-10). `YabaiUI` gained `AppReaderChoiceRow`,
  `AppReaderColorSwatch`, `AppReaderFont`, `AppReaderBottomCard` and the opt-in full-height drag of
  `AppFloatingPanel` (Contents), built to what `layout.md` already says. `docs/design/system/` does not list them as
  components yet; slice sessions may not touch it. For a design-system session: add their guidelines and mocks.
- **Background downloads on iOS** (found 2026-12-09, slice 24). `TaskDownloadWorkScheduler` runs downloads only
  while the app runs; when iOS suspends the app, a running download is cancelled at the next suspension point or
  frozen, and resumes after the files already done on the next `ensureScheduled`. Android's WorkManager keeps going in
  the background. A background `URLSession` or a continued-processing task (iOS 26) would match it; the server
  download closures (lines 40 to 42) and the app target (45, 46) decide. For the session that takes line 45, or the user.
- **Kotlin fixtures for Android modules** (found 2026-12-09, slice 24). Since the SDK came back on this Mac
  (2026-12-09), an `IosFixtureWriterTest` could run in Android modules too (Robolectric), which "no fixtures: Android
  module, no SDK" ruled out until now. Not tried; slice 24 relied on its 48 ported tests. Whether later logic slices
  should generate fixtures again is the user's call.
- **Nine token values differ from the Kotlin theme by a step** (found 2026-12-12, slice 44). `surface-card` of Paper
  (`#EAE4DD` against Kotlin's computed `#E9E3DC`), High Contrast, OLED Reader and Sepia Reading, and since the
  2026-12-12 merge of the three late themes Terminal 95 (`#132D1D` against `#142E1D`) and Crimson Court (`#3A1D29`
  against `#3B1E2A`), differ by one unit in a channel; Blueprint's grid and bar edge and Detective File's grain alpha are rounded decimals (0.08, 0.35, 0.13)
  where Kotlin has 20/255, 89/255, 33/255. The tokens win on iOS; the tests pin each with `withKnownIssue`. Paper's
  token card measures 1.198:1 against its ground, just under the system's 1.2:1. For a design-system session:
  regenerate the six cards with the step calculation, or accept them.
- **The shelf book row disagrees with the system** (found 2026-12-08, slice 9). Android pads `ShelfBookRow` 14 by 12
  (10 on Compact) and spaces placeholder covers 12 (`UnifiedReaderThemeTokens.kt:67-69`, used in
  `LibraryShelvesCards.kt` and `LibraryShelvesPlaceholders.kt`); the system says `inset` 20 and `grid-gap` 16. By
  the rule the system wins, so the iPhone would look different from the tablet there. Settle it before the shelves
  screen is built: change the system or the Android app.
- **Where the UI lines go in lane B's order** (2026-12-08, line 11). Line 10 sits before the feature logic in
  lane B, as before. If the phone should show something early, the session that splits line 10 can place a
  Kavita-only path first; nothing in lines 12 to 46 assumes an order for the screens.
- **Roles the design system gained on 2026-12-12 that existing kit code does not use yet** (merge of `23a41e99`,
  prep step of lane A). The tokens now have `secondary`/`on-secondary` (sync accent), `on-tertiary`,
  `tertiary-container`, `on-tertiary-container` (source accent) and `inverse-primary` (the snackbar action), and
  `gen-tokens.py` emits them. Still to switch: `AppSnackbar`'s action colour (it takes one from its caller) to
  `inversePrimary`, slice 54's rating badge to `secondary`/`onSecondary`, and slice 44's `semanticColors`, which left
  out the sync and source families (`syncAccent`, `sourceAccent` and their on- and container roles) for want of these
  roles. Small; for the next session that touches any of these pieces. (Replaces the open questions on the missing palette roles, the snackbar's action colour, the three
  missing themes and Manrope's licence, all answered by that merge: the licence is
  `docs/design/system/project/fonts/OFL.txt`.)
- **The model comparison at the first SwiftUI slice** (Decisions, 2026-12-06) was not run: the standing prompt
  forbids comparisons. Slice 47 used `gpt-6-astra` and its review found nine fixable findings, no plain-data
  surprises. For the user: run it once on a later UI line, or drop it.
- **The reader kit pieces are not in the design system yet** (found 2026-12-08, slice 49). The coder added to
  `YabaiUI` what the reader frame needed and the kit lacked: `ReaderPageColors` (the five page palettes, from
  `core:ui-theme`), `AppReaderProgressTrack` (the dock's track, ticks and knob) with `AppMovingLine` (the opening
  layer's line), `AppFloatingPanel`'s optional `windowHeight` and `showsScrim` (the reader keeps its top bar above a
  panel without a scrim), and the cover shadow made public. By the rule the system comes first; a session allowed to
  edit `docs/design/system/` writes them there (the Android app already draws them).
- **The comics reader is not in the design system** (found 2026-12-09, slice 50). The system has no screen folder
  for it; the coder's report (`ios/reviews/reader-comics-screens-swift.md`, "What the design system should now say")
  lists what to write: the iPhone contract (two-line title in portrait, the 70 strip only in portrait, the panels,
  the safe-area canvas), `AppReaderThumbnail` (the selectable thumbnail with its 2 and 2.5 rings), the comics
  canvas palette. A session allowed to edit `docs/design/system/` writes them, with slice 49's reader pieces.
- **The PDF reader's iPhone contract is not in the design system either** (found 2026-12-09, slice 51).
  `layout.md` has the two additions in a few lines; the coder's report (`ios/reviews/reader-pdf-swift.md`, "What the
  design system should now say") lists the rest: the single rasterized page in the safe-area frame, 12 points of
  padding at both ends of the landscape scroll, every turn landing on the top, the axis chosen at slop, the
  last-page swipe rule, the 70 strip only in portrait. Written with the comics reader's entry above.
- **Two Android behaviours that look like bugs** (found 2026-12-08, slice 13; ported as they are). (1) The zoom fling
  (`ReaderZoomViewportState.launchFling`, used by comics and PDF): Compose runs the decay's block on the first frame at
  time 0, where the pan consumed is zero, and the block cancels the animation when a frame consumes at most 0.5 px, so
  the fling likely stops before it moves. (2) `ReaderActiveSessionTracker.flushAndReset` reads `fromPage` and
  `fromPercent` inside the launched coroutine but sets them to the new page right after launching, so with a queued
  dispatcher the journal records a session starting on the page it ended on. Both need a look on the tablet; if they
  are bugs, fix Android first and the Swift port follows.
  (3) Found 2026-12-11 (slice 20), minor: on the night clocks go back, `JournalStateComputer`'s hourly buckets give
  a session from 00:30 to 02:30 1.5 h in hour 00, 1 h in hour 01 and 0.5 h in hour 02, because Java resolves the
  repeated 01:00 to standard time. One night a year; ported as it is.
- **Android Studio and the Android SDK are not on this Mac** (found 2026-12-07), so `CLAUDE.md` ("Build and test")
  is out of date here. The fixture route does not need them (Decisions); Android builds and the emulator do.
- **Bundle identifier and display name.** A free account needs an identifier nobody else uses. Since line 46 the
  project uses `com.example.unifiedreader` and "yabai" as placeholders; the user sets the team and, if needed, a unique
  identifier in Xcode's Signing & Capabilities (the Keychain service follows the bundle identifier).
- **Moving data from the tablet.** The servers hold the library and progress, but the journal history, own
  lists and reader settings are local to the Android app. Does the iPhone start empty, or is an export and
  import wanted?
- **Minimum iOS 26** needs the user's confirmation (see Decisions).
- **Disk space.** 12.2 GB was free on 2026-12-06, which is tight for Xcode builds and simulators beside the
  Android build.

## Discussion log

**2026-12-06, session 1**

- The user asked whether the app can be ported to iOS and whether Codex can do the coding with Claude only
  reviewing. Survey: about 110k lines of Kotlin in 24 modules and 68k lines of tests; only the models and the
  three server clients (about 10k lines) are free of Android.
- Three approaches were laid out; the user chose the native SwiftUI rewrite, iPhone only, own device, full
  parity, in an `ios/` folder.
- Codex: the terminal command failed twice through the Mac's default work proxy and worked at once through its
  own provider. The user asked to use the ChatGPT app; it turned out to be the same Codex with the same sign-in,
  so the command line is used and the window is not driven.
- The user set no usage cap and asked which model is best: GPT-6-Astra, GPT-6.2-Astra, GPT-6-Sol or GPT-6.2-Sol.
  A comparison on one module (`core:model`) was started to decide by result, not by description.
- The user asked for a working doc so new agents forget nothing, and for a rule that docs are updated with the
  current plan and what is discussed. That rule is the first section of this file and is in `CLAUDE.md`.
- Agreed order: write the docs, settle Codex, then design the phone layout.
- The user gave the phone: iPhone 16 on iOS 27.
- Four survey agents read the Android code and produced the parity checklist in `ios/parity/`. Things the
  surveys turned up that change the plan: most sync and orchestration logic sits in the Android `app` module
  (hence `AppCore`); the EPUB reader has no user highlights or bookmarks to port; `HOME_SHELVES_PLAN.md` is out
  of date (shelves are computed on the device); the design system already defines a Compact layout for most
  screens, including reader panels as bottom sheets and a drawer for navigation.
- Phone layout topics queued for the discussion: drawer or tab bar for navigation; portrait only or rotation;
  the default cover size on a 393-point-wide screen; how the reader's edge tap zones and page swipes live with
  the system back swipe and the home indicator; which iOS habits to adopt (sheet detents, context menus,
  pull to refresh, haptics, Dynamic Type) where the design system is silent; the System Dynamic theme.
- **Cost.** This session used up the user's whole 5-hour limit. The Claude side cost far more than Codex: 12
  subagents (4 surveys, 4 blind reviews, 4 probe runs, about 2.9M tokens) against about 0.8M tokens for the four
  Codex runs. The user chose Codex to save Claude limits, so this was the opposite of what they wanted. The
  survey and the model comparison are one-time costs, but the review loop as written in "How a slice runs" would
  repeat the problem. Proposed and adopted by the user the same day (now in Decisions, "How a slice runs",
  `CLAUDE.md` and `ios/AGENTS.md`); how the Kotlin side of the fixtures is run is still to be settled in the
  first slice that uses them:
  - no Claude subagents unless the cost is stated and the user agrees;
  - the independent review is a second Codex session, not Claude agents; Claude reads the two reports, runs the
    tests and spot-checks;
  - for logic modules, parity is checked by fixtures: run the Kotlin once to dump inputs and outputs to JSON,
    and have the Swift tests read the same files;
  - a tolerance for exotic Unicode input, set by the user, so reviews do not hunt for it;
  - one slice per session, started fresh from this file; routine review turns on a cheaper Claude model.

**2026-12-06, session 2: CoreModel fix round, and the trial of Opus as orchestrator**

- The user wanted to know whether Claude Opus is enough to orchestrate a slice under the cost rules. One slice was
  run exactly by "How a slice runs": fix `ios/reviews/core-model.md` items 1 to 10.
- Coder (Codex `gpt-6-astra`, high effort, fresh session from `ios/`): 10 of 10 fixed, 15 tests added, 118 pass;
  9 minutes, 164k tokens. It left logs in `ios/test-results/`, which were deleted.
- Reviewer (fresh Codex session, same model, brief scoped to the fix round): 0 problems, 2 test-coverage notes
  (the `periodBounds` fallback has no test; the finding 4 order tests can pass by chance against the old code),
  neither a bug; 5 minutes, 103k tokens. It ran 9 scratch tests and deleted them.
- Claude checked: `kit-test.sh` outside the sandbox (118 pass) and read findings 6, 7 and 9 against the Kotlin
  (whole-input regex; `java.util.Calendar` field-set-then-add for the daylight-saving gap; the lazy index keeps
  the last entry like `associateBy` and stays out of equality). All agree. Fix rounds needed: 0.
- Claude cost: about 20 tool calls over 4 turns, no subagents; context ended near 120k tokens, of which about
  45k is fixed overhead (system prompt, skills, MCP tools). Total billed tokens are not visible to the session.
- Process notes: the briefs were short because `ios/AGENTS.md` carries the rules; the reviewer brief pointed at
  `git diff HEAD` and the coder's report, which kept it scoped. Unclear: "How a slice runs" step 3 said the
  reviewer writes `ios/reviews/<target>.md`, which would overwrite the open findings in a fix round; a round
  file (`<target>-round-N.md`) was used and step 3 now says so. `CODEX_PROMPT_TEMPLATE.md` is named in step 1 but a fix-round
  brief does not need its shape. Fixtures could not be used: no Java runtime is found by `java_home`.
- Judgment: comfortable for Opus. A fix round on a pure-logic target with a precise finding list is mostly
  waiting for Codex and reading two reports. Harder slices for the orchestrator: SwiftUI screens (judging
  against the design system and the phone needs screenshots and the simulator), readers with Readium or Metal,
  and anything where the reviewer and coder disagree and Claude has to settle it by reading a lot of Kotlin.
- Checked from session 1 (Fable) before merging: reran `kit-test.sh` (118 pass) and read the diff of the three
  edited existing tests (they only gained `try`). The branch was fast-forwarded into `claude/funny-jang-2e7e67`.
- Conclusion on the orchestrator model, from the user's question "Fable or Opus": Opus runs routine slices
  (logic targets, fix rounds, doc upkeep). Fable is kept for the phone layout design, architecture decisions and
  a slice that is stuck. One easy slice is the only evidence so far; look again after the first SwiftUI slice.
- Still open from the reviewer: the `periodBounds` fallback has no test, and the finding 4 order tests can pass
  by chance against the old code. Fold both into the next `CoreModel` touch.

**2026-12-07, slice 1: `CoreModel` fixtures (Opus orchestrator)**

- Codex runs, all `gpt-6-astra` at high effort: the Kotlin writer from the repository root, 15 minutes, 126k
  tokens; the Swift side from `ios/`, 13 minutes, 184k tokens; the review (fresh session), 5 minutes, 147k
  tokens (`ios/reviews/core-model-fixtures-review.md`). The coder's report is `ios/reviews/core-model-fixtures-swift.md`.
- The review found no compile or detekt problem in the writer by reading, every Swift handler calling the right
  function, missing files skipping and unknown keys failing, and the order tests strictly stronger. One finding:
  `tallyTextFacet` counts are a `HashMap`, so their order on the JVM is undefined while the comparison is
  ordered. Claude fixed it directly (both encoders sort those ten maps by UTF-16 key), cheaper than a Codex round
  trip. No other fix round.
- The Kotlin side could not run. Android Studio's JDK and the Android SDK are gone from this Mac; Gradle refused
  the Homebrew JDK because the daemon is pinned to a JetBrains JDK, and its own download timed out twice. The
  session started fetching the JetBrains JDK by hand; the coordinating session stopped that as the user's call,
  and the partial file was deleted unopened. Recorded as an open question.
- The user then chose to let Gradle download the JDK. It worked on the third try overall; the writer compiled
  and passed detekt as written, the fixtures came out deterministic, and all 27 Swift fixture tests passed on the
  first run, so no fix round was needed. Claude checked that a changed expected value fails the test.
- The `periodBounds` fallback stays untested: no input reaches it without a seam in the source. Worth a decision
  only if the fallback ever matters; it returns `(now, now)` when Foundation cannot build a date.

**2026-12-06 to 07, session 1 again: making the plan runnable by Opus sessions**

- The user asked for a prompt to start each Opus session with, and whether the plan needed changes first. It
  did: the plan was not on `main`, there was no list of slices, the layout stood in front of the logic work, and
  the fixture route was undecided. The user agreed to the changes.
- Added: the home branch `ios-port`, the slice queue, the fixture route (untried, slice 1 tries it), the
  standing prompt, and the rule that the layout blocks only UI slices. The layout talk with the user comes
  later, in its own session.

**2026-12-07, phone layout session: the navigation frame and rotation**

- The session laid out what the design system already says for Compact, where it is silent (series and book
  pages, search, downloads, first launch, all reader controls) and the order of 15 screen groups (in Status).
- Navigation. Offered: A, the drawer the system defines for Compact (the library keeps the full height and the
  docs stay as they are, but the menu button sits in the top-left corner and every switch is two taps), or B, a
  tab bar with the sources in a menu. The user asked for "the new one, like in Apple Music": the floating glass
  bar with a separate round search button. Confirmed on a drawing of three states (at rest, shrunk while
  scrolling, search open at the bottom). The session knows this bar as of iOS 26 and could not confirm what
  iOS 27 changed; the slice that builds it checks the API names.
- The "continue reading" strip above the bar (Apple Music's mini player slot): the user was unsure; the session
  recommended leaving it out and the user moved on without objecting. Reopen it if the user misses it on the phone.
- Search moves from the top bar to the bottom with this bar; the user accepted that with the drawing. What the
  search button does on Journal and Settings is left for the search group.
- Rotation: the user chose "readers rotate and the rest stays portrait" over portrait only and rotation
  everywhere.
- Library home (group 2). The user picked three columns (Small) over two (Medium) for All books, Small covers
  for the shelf strip over the tablet's Large, and the system's separate glass buttons over Android's one glass
  bar. Where the Offline pill goes (between the source button and the end group) was the session's placement,
  not asked.
- Library grid (group 3). Long press: menu or select. The user asked how selection starts if the long press
  opens a menu; answer: Select at the menu's end, or in the top ••• menu, one tap more than on Android. A hidden
  gesture (two-finger tap, drag across covers) was offered and not recommended. The user chose the menu.
- Series and book pages (group 4). Book page as a full-height sheet or a pushed page: the user chose the sheet.
  A half-height first stop was not offered: the page is reached deliberately (the menu's Book page, the reading
  card's •••), so it opens whole.
- Filters, sort and view, tags, search (groups 5 and 6) were taken together because the design system already
  says most of it. The user accepted all of it as drawn, without changes.
- Reader frame (group 7). Leaving the book: Back button only (recommended) or the system's edge swipe. The user
  chose the edge swipe. If accidental exits turn up on the phone, the fallbacks are a narrower exit strip or the
  Back button only; do not reopen it before then.
- Comics reader (group 8): accepted as proposed, no changes.
- EPUB and PDF readers (groups 9 and 10), asked as three direct questions without a drawing. EPUB accepted as
  proposed. PDF: the user chose to add swipe page turns over exact parity (taps only), and fit-width with
  scrolling in landscape over fitting the whole page.
- Downloads, journal, lists (groups 11 to 13): accepted as proposed, no changes.
- Settings and first launch (groups 14 and 15), asked without a drawing together with three open questions.
  All four answers were the recommended ones: as proposed; System maps to Paper or Graphite; About keeps Version
  and licenses; imported files are copied in.
- How the session ran, for the next design talk: one group per turn with a small drawing and one question in
  the next-step box worked; from group 9 on, direct multiple-choice questions were faster where the design
  system already covered the phone. The user changed two recommendations (the Apple Music style bar instead of
  a plain tab bar; the edge swipe in readers) and accepted the rest.

**2026-12-08, session 1: how many slices, and the chain**

- The user asked how many slices there are and when the phone can be tested. Answer given: 10 written, all
  foundation; about 45 to 60 for the whole port (an estimate from 110k Kotlin lines at about 4,000 per slice
  plus the work with no Kotlin counterpart); first device test at phase 3, after about 15.
- Offered and not yet answered: an early "on the phone" slice right after `DataKavita` (Xcode project, signing,
  a bare screen that logs in and lists the library), and ordering the work so a Kavita-only reader lands first.
- The user asked to stop limiting Opus. Settled: keep one slice per session and no subagents; lift "then stop"
  by adding the dispatcher, and run two lanes.
- A session downloading a JDK from a bare CDN address was stopped on 2026-12-07; a runtime is the user's to
  install. The dispatcher stops the chain if a session reports an install it was not told to do.

**2026-12-08, slice 2 (`CoreNetwork`, Opus, no user turns)**

- Codex runs, all `gpt-6-astra` at high effort: the Kotlin writer from the repository root (47k tokens; only the
  one test file changed); the Swift port from `ios/` (103k tokens); the review, fresh session (124k tokens, ran
  JVM probes and a 256 MiB release benchmark); the fix round (72k tokens). About 50 minutes of Codex in all.
- `codex exec resume <id> -c model_provider=openai` failed: Codex refused to change the thread's provider from
  the Mac's default on resume, although the thread was started with the `openai` override. The fix round went to
  a fresh session with the same brief plus a line naming the files. Until that is understood, send fix rounds to
  a fresh session; never resume through the default provider.
- Gradle needed the Ktor and kotlinx.serialization jars from Maven for `core:network` (not cached; `--offline`
  failed). That is ordinary dependency resolution, not a runtime install.
- Of the four review findings, two were fixed and two accepted (Decisions). Claude cost: about 25 tool calls, no
  subagents.

**2026-12-08, slice 9: design tokens (Opus orchestrator, lane B, no user turns)**

- Codex runs, both `gpt-6-astra` at high effort from `ios/`: the coder, 13 minutes, 113k tokens; the review (fresh
  session), 6 minutes, 104k tokens. No fix round. Claude cost: about 20 tool calls, no subagents.
- Scope chosen in the brief: tokens only. `core:ui-theme`'s logic (`AppCoverColors`, `CardStepColor`,
  `ReaderPageColors`, `AppMotion`, the theme character) and its 9 Kotlin tests go with line 10, the kit; the brief
  said so and the reviewer counted them as deferred, not dropped.
- The generator is Python, not a Swift plugin: the system's own generators are Python, it needs no build step, and
  the sandbox runs it. A Swift test reads tokens.json directly instead of trusting the generator.
- The coder went past the brief usefully in the parity note: it traced the shelf row's padding to its use in
  `feature:library-shelves` and found the fallback values in `UnifiedReaderThemeTokens.kt` stale. Both are noted,
  neither changed; the shelf row is an open question.
- Claude found the three missing themes by setting the coder's remark against `ios/parity/` ("13 selectable themes")
  and `ThemeMode.kt`.

**2026-12-08, slice 8: `AppCore` survey (Opus orchestrator, lane B)**

- Codex runs, both `gpt-6-astra` at high effort from `ios/`: the survey, 7 minutes, 125k tokens; the review
  (fresh session), about 25 minutes, 162k tokens. The survey's own report is at its end; the review's handoff is
  its last section. No fix round: what the review found is not a mistake in the survey to correct but a choice
  of owners, which the survey had already flagged as gates G1 and G2.
- The survey went beyond its brief usefully: it found `core:common` with no Swift target, an `AppStartupInitializer`
  that is mostly old Android migrations but also restarts the download queue (keep that part), five coordinators
  over the 250-line limit in `ARCHITECTURE_RULES.md`, and reader-access policy inside `AppModule.kt` providers.
  These are listed in its "Findings and unresolved ownership" and should not be copied into Swift as they are.
- Why the 26 proposed lines were left out of the queue: every one of them was blocked, the review showed they
  form one cycle, and a dispatcher reading them would only stop. They stay in the survey (§11 to §36) and the
  review ("Corrected queue lines") as the starting point for line 11.
- Lanes: the survey put all its lines in lane B; the server adapters (its §20 to §22, the `App…Coordinator`
  files and their helpers) are a natural fit for lane A once line 11 has rewritten them. Left to line 11.

**2026-12-08, slice 3: `DataKavita` (Opus orchestrator, lane A, no user turns)**

- Codex runs, all `gpt-6-astra` at high effort: the Kotlin writer from the repository root, 9 minutes, 128k
  tokens (only the one test file changed; it compiled and passed detekt as written); the Swift port from `ios/`,
  21 minutes, 201k tokens; the review (fresh session), 9 minutes, 199k tokens; the fix round (fresh session, as
  slice 2 found that resuming with the `openai` provider fails), 4 minutes, 83k tokens. About 43 minutes and 611k
  tokens of Codex in all.
- Gradle used the cached JetBrains JDK and Homebrew `openjdk@21`; nothing was downloaded or installed.
- The review found nothing in the mapping (fixtures) or the tests; both findings were transport timing, which
  fixtures cannot reach. Claude read both against the Kotlin before the fix round, and checked that a mutated
  fixture value fails. Claude cost: about 30 tool calls, no subagents.
- Lane A note for slices 5 and 6: the same two traps (401 before reading an error body, overall request deadline)
  are now in `ios/AGENTS.md`, "Known traps", so the Grimmory and Stump coders see them.

**2026-12-08, slice 4: `CoreDatabase` (Opus orchestrator, lane B)**

- The first run stopped at the GRDB gate as the queue line asks (version and licence checked through the GitHub
  API, nothing fetched). The user said "Yes, add GRDB"; the same session then ran the slice.
- Codex runs, both `gpt-6-astra` at high effort from `ios/`: the port, 16 minutes, 216k tokens; the review (fresh
  session), 10 minutes, 169k tokens. No fix round.
- The brief made the Room export the specification (statements copied from `37.json`, checked back through
  `PRAGMA`), since the Kotlin fixture route cannot run Room without the Android SDK. Worth keeping for any later
  slice that changes the schema: change Android's Room schema first, then copy the new `createSql` into a new
  GRDB migration and the fixture.

**2026-12-08, line 11: the `app` split (with the user; no Codex, no subagents)**

- Read: the plan, the survey's gates, slices and totals, the review's findings 1 to 4, `ARCHITECTURE_RULES.md`,
  `ios/AGENTS.md`. Checked in the Kotlin: every module's Gradle dependencies, the imports of the files of §11 to
  §22, §26 and §30, and nine files in full or in part. Sized the feature modules by counting files without
  `@Composable` (a floor for "logic": a state holder in a screen file is not counted).
- What turned the problem: `data:repository` depends on `data:stump`, and the Stump adapters need downloads,
  which needs `data:repository`. So the plan's own rule (server-specific `app` code into the `Data…` target) was
  a cycle before any file was looked at. And the three coordinators never touch `AppUiState`; they need only the
  sync-result and preparation helpers. So `AppCore` can sit under the servers and stay source-neutral.
- Asked one at a time, each with a recommendation; the user took the recommended answer all five times:
  server code in own targets above `AppCore` (over: below `AppCore`; inside `AppCore`); shared server access in
  `DataRepository` (over: a new `CoreSources`; `CoreNetwork`); a `CoreCommon` target (over: folding into
  `CoreModel`; dropping it); a `DataLocal` target (over: inside `AppCore`; inside `FeatureReaderComics`); the
  remaining owners accepted as one list (offered: one by one; or local availability in `AppCore`); balanced lanes
  (over: strict; one lane).
- Decided by the session afterwards, while writing the queue, and reported to the user: the sibling-feature rule
  (Decisions). It moved §13, §30, §18 and two files of §17 from the feature the survey named to `AppCore`. The
  survey and its review both named the features; neither had checked the Android module graph for those edges.
- `feature:reader-epub`: `AppKavita` needs one function of it (`epubReadingOrderIndexOf`, pure JSON, in a file
  that otherwise uses Readium). A line of its own was dropped; line 40 creates the target with that function.
- Not asked, left as they were: GRDB (line 4, another session), the position of line 10 in lane B (open
  question), the three missing themes (already an open question; it bears on line 44).
- Line 7's "Needs" corrected from 3, 4 to 4, 6 (the Gradle file and `StumpPartialCatalogFetchSupport.kt`).
- Cost: about 45 tool calls in one session, no subagents, no Codex.

**2026-12-08, slice 5: `DataGrimmory` (Opus orchestrator, lane A, no user turns)**

- Codex runs, all `gpt-6-astra` at high effort: the Kotlin writer from the repository root, 131k tokens, about 50
  minutes of work, then it hung for about 3 hours on reconnects ("stream disconnected") and exited 1 with no final
  report; the file was finished and self-checked before the drop, and it compiled and passed detekt as written. The
  Swift port from `ios/`, 55 minutes, 233k tokens; the review (fresh session), 7 minutes, 210k tokens; the fix round
  (fresh session), 3 minutes, 68k tokens. About 2 hours and 642k tokens of Codex, not counting the hang.
- Lesson for the next slice: a Codex run that stops printing for more than about 20 minutes with `Reconnecting`
  in its log is stuck on the network; check whether its file is complete before waiting further.
- Gradle took about 34 minutes on the first run (dependency resolution on a slow network; nothing installed) and
  32 s on the second.
- The coder ran `swift-format` over `Package.swift` and reindented it (2 spaces); Claude restored the file and kept
  only the six added lines, so lane B's merge stayed clean. The Grimmory sources are 2-space indented, Kavita's
  4-space; left as is.
- The fix round came from Claude, not the review: the review read the transport for correctness, not speed. Claude
  measured it with a scratch test (deleted). Claude cost: about 40 tool calls, no subagents.
- `git commit` needed an identity in this worktree; the session passed the repository owner's noreply identity
  through `GIT_AUTHOR_*`/`GIT_COMMITTER_*` for its commands, as earlier slice commits show, and changed no config.

**2026-12-08, slice 6: `DataStump` (Opus orchestrator, lane A, no user turns)**

- Codex runs, all `gpt-6-astra` at high effort: the Kotlin writer from the repository root, 9.5 minutes, 106k
  tokens (only the one test file changed; it compiled and passed detekt as written); the Swift port from `ios/`,
  12.5 minutes, 148k tokens; the review (fresh session), 8 minutes, 135k tokens. No Codex fix round: the one finding
  was a table of strings, cheaper for Claude to fix. About 30 minutes and 390k tokens of Codex in all; no network
  hang this time.
- Gradle used `--offline` with Homebrew `openjdk@21` and the cached JetBrains JDK: 5 s per run, nothing downloaded.
- SwiftPM in the coder's sandbox could not reach GitHub through the local proxy to resolve GRDB, so the coder
  copied the already pinned GRDB 7.12.1 checkout from the previous lane A worktree's ignored `.build/` into this
  one. Nothing was downloaded and `Package.resolved` is unchanged; Claude's own `kit-test.sh` run outside the
  sandbox passed the same way.
- The brief let the writer build a fake `HttpClientEngine` in the one allowed file instead of adding the Ktor mock
  engine to the Gradle build; it worked and gave request fixtures without touching the build. Worth reusing for
  `data:repository` if its tests lack a mock engine.
- A hang monitor that greps the Codex log for "Reconnecting" fires on Codex reading this file; match `^ERROR: `.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-08, line 10 split and slice 47: `YabaiUI` kit part 1 (Opus orchestrator, lane B, no user turns)**

- Line 10 was split from file sizes, not a Codex survey: `wc -l` of the kit, and of the files with a `@Composable`
  per feature module (a ceiling for "screens": state holders in those files count). EPUB and PDF had no queue line at
  all, so lines 51 to 53 add them; the curl moved with the reader frame (it lives in `feature:reader-core`).
- Codex runs, `gpt-6-astra` at high effort from `ios/`: the port, 35 minutes, 237k tokens; the review (fresh
  session), 12 minutes, 216k tokens; the fix round (fresh session, resume refused; Decisions), 12 minutes, 159k
  tokens. A first fix-round run died one minute in when the desktop app quit; it had changed nothing and was rerun.
- `ImageRenderer` on the Mac does not draw native text fields, switches or scroll views (placeholders), so render
  tests cover kit-drawn parts and frame sizes only. Native behaviour (toolbar glass, search tab, sheet heights, Back
  swipe, long press) is unchecked until the app target exists (lines 45, 46) and the phone.
- Choices made in the fix brief: caller colours are `Color?` overrides (the book page's cover tint is computed, not a
  token), and the cover art's shading is neutral black and white as named constants, as in the Kotlin, not a token.

**2026-12-08, slice 7: `DataRepository` (Opus orchestrator, lane A, no user turns)**

- Codex runs, all `gpt-6-astra` at high effort: the Swift port, 18 minutes, 169k tokens; the review (fresh
  session), 4 minutes, 129k tokens; the fix round, 2 minutes, 98k tokens, as a fresh session after `codex exec
  resume` was refused (the provider problem in Decisions). About 24 minutes and 400k tokens of Codex. No hang.
- No Kotlin writer this time: `data:repository` is an Android library module, and its Gradle build needs the
  Android SDK this Mac lacks. The brief asked the coder instead for added tests where Swift could diverge and a
  table of every public function with the tests that cover it; the review then compared each of the 31 Kotlin tests
  and each public function line by line.
- GRDB: the session copied the pinned checkout (`checkouts`, `repositories`, `workspace-state.json`) from the
  previous lane A worktree's `.build` before the first build and ran `kit-test.sh --disable-automatic-resolution`
  throughout, so neither Claude nor Codex fetched anything.
- The review's P2 is a new known trap (`ios/AGENTS.md`): a Swift task group does not throw when its parent is
  cancelled and its children return normally.
- The lane B render-test failure was checked in a throwaway worktree of `ios-port` (removed after), with
  `--filter YabaiUITests` only.
- The shell had no git identity; the commits pass the owner's noreply identity through `GIT_AUTHOR_*`/
  `GIT_COMMITTER_*`, config untouched. Claude cost: about 50 tool calls, no subagents.

**2026-12-08, slice 22: `DataRepository`, shared server access (Opus orchestrator, lane A, no user turns)**

- Codex runs, all `gpt-6-astra` at high effort from `ios/`: the Swift port, 17 minutes, 138k tokens; the review
  (fresh session), 6 minutes, 128k tokens; the fix round (fresh session; resume not tried, as Decisions says it is
  refused), 7 minutes, 106k tokens. About 30 minutes and 372k tokens of Codex. No hang.
- The brief settled the Android-to-iOS mappings up front (Keychain item shape, async mutex, monitor snapshot,
  `java.net.URI` on realistic URLs) instead of leaving them to the coder; the review then found nothing in them.
  The three findings were all platform behaviour the brief had not named: URLSession's cancellation error, and
  `URLComponents` being more lenient than `java.net.URI`.
- No Kotlin fixtures, as slice 7: `app` needs the Android SDK. The reviewer checked Java's URI rules against the
  Java documentation, not a JVM run.
- Kotlin quirks kept on purpose (coder's "Questions"): the early-renewal back-off is checked before the mutex, so
  two concurrent failed renewals can both run; during the back-off the passed session is returned, not the stored
  one; `canFetchCover` and `canScheduleDownload` test only Online, so they are true for Local if Local is marked
  Online; any non-network failure marks a source reachable; the decoded query is split after decoding, so `%26`
  splits a query part.
- GRDB: the pinned checkout copied from the previous lane A worktree's `.build`, `--disable-automatic-resolution`
  throughout; nothing fetched. Claude's own runs used a separate scratch path in `/tmp`. Claude cost: about 45 tool
  calls, no subagents.

**2026-12-08, slice 48: `YabaiUI` kit part 2 (Opus orchestrator, lane B, no user turns)**

- Codex runs, `gpt-6-astra` at high effort from `ios/`: the port, 34 minutes, 238k tokens; the review (fresh
  session), 16 minutes, 215k tokens; the fix round (fresh session, as Decisions), 11 minutes, 155k tokens. About
  61 minutes and 608k tokens of Codex. No hang.
- The brief asked the coder to fix the flaky spine test first; it could not reproduce it inside its sandbox (it
  passed there 40 times). Claude reproduced it outside the sandbox with `--filter YabaiUITests` (4 of 4), then a
  scratch probe showed the same theme rendering differently between runs by at most 1, so the test, not the code,
  was wrong; Claude changed the test directly (one assertion) and the review checked it still catches a
  theme-coloured spine.
- The review was asked to judge the new `YabaiUI` → `CoreModel` edge; it found one use that needs Kotlin semantics
  (the search highlight) and the rest harmless. Kept (Decisions) rather than spend a round on replacing helpers.
- GRDB: the pinned checkout copied from lane A's slice 7 worktree, `--disable-automatic-resolution` throughout;
  nothing fetched. `ios-port` had moved (lane A's slice 22); merged cleanly, tests rerun.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-08, slice 23: `DataRepository`, catalog repositories (Opus orchestrator, lane A, no user turns)**

- Codex runs, both `gpt-6-astra` at high effort from `ios/`: the Swift port, 14 minutes, 146k tokens; the review
  (fresh session), 5 minutes, 126k tokens. No fix round (no findings). About 19 minutes and 272k tokens of Codex.
- The brief again settled the Android mappings up front (DAO protocol, observers as a caller-run method, Paging
  as config plus source factory, cancellation checks before logging); the review found nothing in them.
- Claude's checks: read the hydrate, cold-start seed and paging code against the Kotlin; added the GRDB dependency
  to `Package.swift` (one line each for the target and its tests); corrected `ios/parity/data-sync.md` (the
  composite repository merges the sample catalog, not local items).
- GRDB: the pinned checkout copied from the slice 22 worktree's `.build`, `--disable-automatic-resolution`
  throughout; nothing fetched. Claude cost: about 35 tool calls, no subagents.

**2026-12-08, slice 12 (lane B, Opus)**

- Line 12 had no needs, so it ran straight from the queue. Two structural calls made in the brief, not asked of
  the user (both in Decisions): `CurrentValueFlow` down to `CoreModel`, and the DataStore counterpart in
  `CoreCommon`. Rejected: putting the preferences store in `CoreModel` (it would carry storage) and dropping the
  navigation store's startup snapshot because UserDefaults is synchronous (its Kotlin tests check that layer).
- No fixtures: `feature:reader-preferences` and `feature:navigation` are Android modules, no Android SDK on this Mac.
- Codex (`gpt-6-astra`, high): the coder 26 minutes, 131k tokens; the review 21 minutes, 123k tokens. About 47
  minutes and 254k tokens. No hang. The coder wrote its report to `ios/reports/`; moved to
  `ios/reviews/reader-preferences-navigation-swift.md` by Claude.
- The one finding was fixed by Claude directly instead of a Codex fix round (Decisions, 2026-12-06: small fixes when
  a round trip costs more). The review was not repeated for it; Claude ran the regression red, then green, and the
  full suite.
- GRDB: the pinned checkout copied from lane B's slice 48 worktree, `--disable-automatic-resolution`; nothing fetched.
- Claude cost: about 30 tool calls, no subagents.

**2026-12-08, slice 13 (lane B, Opus)**

- Line 13's needs (12) were done, so it ran straight from the queue. Scope calls made in the brief, not asked of the
  user (Decisions): the pure curl files come into line 13; the zoom state keeps its animations, on an injected frame
  clock, with Compose's spline decay written out; the composables, gestures and lifecycle hooks stay with line 49.
- No fixtures: `feature:reader-core` is an Android module. Compose's sources are not in the Gradle cache here, so the
  fling formula came from the session; the coder said it checked Compose's first-frame timing against the androidx
  source on GitHub (read only, nothing installed).
- Codex (`gpt-6-astra`, high): the coder 24 minutes, 202k tokens; the review 6 minutes, 125k tokens. About 30
  minutes and 327k tokens. No hang.
- The one finding was fixed by Claude directly (one line), as in slice 12. Not re-reviewed; the reviewer's JVM probe
  gave the expected values, and the full suite and the iOS build ran after it.
- GRDB: the pinned checkout copied from lane B's slice 12 worktree, `--disable-automatic-resolution`; nothing fetched.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-08, slice 18: `FeatureTranslation` logic (Opus orchestrator, lane A, no user turns)**

- Line 18 listed only line 2 under Needs, but the port needs `TaskScope` and the DataStore counterpart, which lane
  B's line 12 was writing at the time. The session waited for line 12 to reach `ios-port` (about 30 minutes) rather
  than write a second scope and preferences store into `FeatureTranslation`, and added 12 to the line's Needs.
  Rejected: reporting the line blocked (the rest of lane A waited on lane B anyway).
- Codex runs, all `gpt-6-astra` at high effort from `ios/`: a first coder run stopped after 2 minutes (101k tokens)
  because the brief said to stop when a lower target lacks something, which overrode `ios/AGENTS.md`'s "make the
  `CoreModel` helper public"; the brief was corrected. The coder 20 minutes, 154k tokens; the review 8 minutes,
  115k tokens; the fix round (fresh session) 6 minutes, 105k tokens. About 36 minutes and 475k tokens of Codex.
- Lesson for briefs: the "status before body" trap applies only to streamed calls; an ordinary Ktor call buffers.
- GRDB: the pinned checkout copied from the slice 23 worktree's `.build`, `--disable-automatic-resolution`;
  nothing fetched. Claude ran its tests and the iOS build in separate scratch paths so they did not collide with
  Codex. Claude cost: about 90 tool calls, no subagents (the merge with lane B's slice 13 and the deadlock hunt
  took about half).
- The deadlock was fixed by Claude directly rather than by a second Codex round (the slice had used its one round),
  under the "small fixes" rule. A first stress test did not reach the race; the version that waits until every
  collector is suspended before cancelling during an update storm hung every time on the old code.

**2026-12-08, slice 49: `FeatureReaderCore` and `FeatureNavigation` screens (Opus, lane B, no user turns)**

- Line 49's needs (13, 48) were done. Calls made in the brief, not asked of the user (Decisions, four rows): Metal
  compiled at runtime instead of a `.metal` resource (SwiftPM's command line and Xcode treat those differently);
  gestures as state machines plus one native touch source; the leave sequence for the system's edge swipe; the
  drawer as the source menu and no settings badge.
- Codex (`gpt-6-astra`, high): the coder 30 minutes, 295k tokens; the review 9 minutes, 140k tokens. About 39 minutes
  and 435k tokens. No hang. Neither sandbox has a GPU, so the Metal tests ran only in Claude's runs.
- Both findings fixed by Claude directly (a parameter for the P2; a units fix of about 20 lines in the shader and
  renderer for the scale bug), as in slices 12 and 13; each regression seen failing, then the full suite, the
  simulator build and `xcodebuild` again. Not re-reviewed.
- `xcodebuild -list` resolved GRDB into Xcode's DerivedData from GitHub on its first run, although the brief's
  `swift` commands never fetch: the same pinned 7.12.1 (`ba709ef3`, checked), `Package.resolved` unchanged. The
  `kit-test.sh` runs used the checkout copied from lane B's slice 13 worktree.
- Lane A's slice 18 landed on `ios-port` during the slice; merged in (one conflict in `Package.swift`, both sides
  kept), full suite rerun.
- Claude cost: about 50 tool calls, no subagents.

**2026-12-08, slice 19: `FeatureSettings` logic (Opus orchestrator, lane A, no user turns)**

- The scope of a "logic" line in a module whose tests mostly test functions inside Compose files: the brief named
  each pure declaration in those files, so their tests could be ported; tablet-only pieces (`settingsUsesSidePane`)
  were left out and their tests kept by name as disabled, as slice 13 did with the API 33 shader gate.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 13 minutes, 183k tokens; the review 5 minutes, 127k tokens.
  About 18 minutes and 310k tokens. No fix round (no findings).
- GRDB: the pinned checkout copied from the slice 18 worktree's `.build`, `--disable-automatic-resolution`; nothing
  fetched. Claude ran the full suite before the review and the iOS build in a separate scratch path.
- Lane B's slice 49 landed on `ios-port` during the slice; merged in (the plan's two new entries conflicted, both
  kept; `Package.swift` merged by itself), full suite rerun.
- Claude cost: about 40 tool calls, no subagents.

**2026-12-09, slice 28: `AppCore` source contracts (Opus orchestrator, lane A, no user turns)**

- The first `AppCore` slice. The brief made every ported declaration `public` (Kotlin `internal` in `app` is used by
  the server code, which is now three other modules) and replaced the Compose listener of `SourceSyncTimes.kt` with a
  flow on the store.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 9 minutes, 102k tokens; the review 5 minutes, 97k tokens.
  About 14 minutes and 199k tokens. No fix round (no findings).
- GRDB: the pinned checkout copied from the slice 18 worktree's `.build`, `--disable-automatic-resolution`; nothing
  fetched. The iOS build ran in a separate scratch path beside the review.
- After this line lane A has nothing eligible: 24 needs 16, 26 needs 14, 27 needs 25 (all lane B), and 39 needs
  lines from lane B too.
- Claude cost: about 30 tool calls, no subagents.

**2026-12-09, slice 15: `FeatureLibrary` logic part 1 (Opus orchestrator, lane A, no user turns)**

- Lines 15 and 16 came to lane A from lane B (the user's move, earlier the same day). The session listed the module's
  files: 38 with no `@Composable` (about 4,950 lines) and 44 with one, some holding pure helpers their tests need. Part 1
  took the files nothing else in the module builds on except each other (support, browse items, the coordinator, the
  preferences store and codec, grid configuration, the filter models, page ranges, tags) and the pure helpers of five
  Compose files; a name-level dependency scan showed part 1 needs nothing from part 2 but the cover-variant enum, which
  it took. Part 2 got the exact rest (line 16).
- The brief missed two helpers in Compose files whose tests sit in a part 1 test file; the coder disabled the two tests
  and asked. Claude ported the helpers (8 lines each) instead of a Codex round trip.
- The first coder run was cut off when Claude was closed overnight (13 minutes in, no report, never built). The
  dispatcher asked to resume; a fresh Codex session continued from the files on disk with a short preface and the same
  brief, rather than starting over.
- Codex (`gpt-6-astra`, high, from `ios/`): the first coder run 13 minutes (tokens not recorded, cut off); the second
  21 minutes, 489k tokens; the review 7 minutes, 408k tokens. About 41 minutes and more than 900k tokens, the most of
  any lane A slice: two coder runs, and a large module.
- The review's one P2 (a startup batch losing a concurrent string write) was fixed by Claude with a regression test.
- GRDB: the pinned checkout copied from the slice 28 worktree's `.build`, `--disable-automatic-resolution`; nothing
  fetched. The iOS build ran in a separate scratch path beside the review.
- Claude cost: about 55 tool calls over two sittings, no subagents.

**2026-12-09, slice 14: `FeatureReaderComics` logic (Opus orchestrator, lane B, no user turns)**

- Mixed files handled as in slices 13 and 19: the brief named the plain declarations inside the Compose files, so
  every Kotlin test could be ported; no test needed a composable.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder about 28 minutes (its token count was lost: Claude was closed
  overnight while the run wrote its last line, after its report and final full run were already on disk); the
  review 10 minutes, 273k tokens. No Codex fix round; Claude fixed the three findings directly.
- Lost time, Claude's own: the first three coder launches ran with the shell inside the Kotlin test folder, so
  `cd ios` failed, the brief variable stayed empty and Codex got an empty prompt (two of them first failed on
  Codex's thread-store lock). Launch Codex with absolute paths and a `test -s` on the brief file.
- The commit needed the author on the command line (`git -c user.name=… -c user.email=…`, the noreply identity
  of earlier slices): this shell had no git identity configured.
- GRDB: the pinned checkout copied from lane B's slice 49 worktree's `.build`, `--disable-automatic-resolution`;
  nothing fetched. The iOS build ran in a separate scratch path.
- Lane A's slice 28 and the lane change for lines 15 and 16 landed on `ios-port` during the slice; merged in (one
  conflict in `Package.swift`, both sides kept), full suite rerun.
- Claude cost: about 60 tool calls, no subagents.

**2026-12-09, slice 24: `FeatureDownloads` logic (Opus orchestrator, lane A, no user turns)**

- The brief decided the platform pieces the queue line left open: `Uri` as a file `URL`; the abstract download
  repository as a generic final class with closures (the session-store precedent); WorkManager as an in-process
  scheduler on the `TaskScope` with KEEP, a network wait and per-entry cancel. Rejected for now: a background
  `URLSession` (needs the server download code and app delegate hooks, lines 40 to 46).
- Fixtures were not generated: the data never crosses platforms (no shared database), and the 48 Kotlin tests cover
  the encoding and rules; raised as an Open question now that the SDK is back.
- The review's one P2 (cancellation before the first read) was accepted as a deviation instead of a fix round: the
  Swift result is the truer stored state on iOS, where no rerun follows; the fix would have reproduced a state that
  only makes sense under WorkManager.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 21 minutes, 190k tokens; the review 6 minutes, 131k tokens. No
  fix round.
- GRDB: the pinned checkout copied from slice 16's worktree `.build`, `--disable-automatic-resolution`; nothing
  fetched. The iOS build ran in a separate scratch path.
- Claude cost: about 35 tool calls, no subagents.

**2026-12-09, slice 16: `FeatureLibrary` logic part 2 (Opus orchestrator, lane A, no user turns)**

- The brief decided what the queue line left open: `LibraryPerfLog` as an `os` `Logger`; the identity-keyed caches as
  content equality with count hashes (Swift has no reference identity for value collections; the alternative, a
  revision token from every caller, would have changed the computer's signature); the palette's Coil loader behind a
  pixel-source protocol; and the `app` pieces into `FeatureLibrary`, since they add no dependency the target lacks.
- `LibrarySearchPanelOutcome` (in a Compose file) was added to the slice because the search host's rules need it;
  `LibrarySearchPanelController` and `LibrarySelectionTip` were left to line 54 as screen state.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 32 minutes, 351k tokens; the review 7 minutes, 220k tokens. No
  fix round.
- Both Codex sessions flagged the same CoreCommon test as a blocker; Claude's run outside the sandbox passed it, so it
  went into `ios/AGENTS.md` as a known sandbox failure instead of a fix.
- GRDB: the pinned checkout copied from the slice 15 worktree's `.build`, `--disable-automatic-resolution`; nothing
  fetched. The iOS build ran in a separate scratch path.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-09, slice 50: `FeatureReaderComics` screens (Opus orchestrator, lane B, no user turns)**

- The brief decided the pager (ported, on the shared touch path) and scroll mode (SwiftUI) up front, and asked for
  the module's 30 instrumentation tests, which slice 14 had left, to run on the Mac over observable owners.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 31 minutes, 398k tokens; the review 10 minutes, 198k tokens;
  one fix round (fresh session, `codex exec resume` still fails) 7 minutes, 123k tokens. About 48 minutes and 719k
  tokens.
- Claude checked the comics canvas against `UnifiedReaderTheme.kt:633` and three findings (empty opening, end delta,
  strip plan) against the Kotlin before the fix round; built `FeatureReaderComics` for the iOS 26 simulator before
  and after the fixes, and ran the full suite outside the sandbox, where the Metal tests run.
- GRDB: the pinned checkout copied from slice 14's worktree `.build`; nothing fetched.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-10, session 1: the refactor landed in two releases; hold lifted**

- The refactor ran in the BookOrbit analysis session with Codex as coder: steps 1 to 3 and the unknown-source
  guard (1,977 tests), then step 4 in five parts (2,030 tests; server-named lines outside the server modules about
  250 → 24, each listed in `SOURCE_REFACTOR_PLAN.md`). The user had each stage merged to `main` and released
  (0.48.0, 0.49.0) to test on the tablet instead of a local build.
- Asked whether to release the iOS lines right after the merge or after the tablet test, the user chose after
  the test; the test passed, so they are released. Reason for waiting on step 4 as well as steps 1 to 3: step 4
  rewrites the shared code the held lines port (`core:model`, the `app` wiring), so releasing earlier meant
  porting it twice.
- The broken `core:model` fixture writer was left for line 61 on purpose: the keyed series functions do not map
  one to one onto the old per-server ones (the old ones answered for any item, the new ones follow the item's own
  server), so a compile-only patch would have changed fixture meaning without the Swift side following.
- The user paused step 5 (BookOrbit) the same day: finish the port first, add BookOrbit after it. The refactor
  makes that cheap on both sides: one `source:bookorbit` module on Android, one `AppBookOrbit` target on iOS.
- Not decided: whether the catch-up Swift keeps per-server wrappers; line 61's brief decides, following
  `ios/AGENTS.md` ("`AppCore` never names a server").

**2026-12-09, session 1: hold for the Android server refactor; BookOrbit**

- Another conversation of the user's (adding BookOrbit as a server) found that every server is wired in by hand:
  328 `SourceType.KAVITA/GRIMMORY/STUMP` references in 93 main-code files (199 in `app`, 47 in
  `feature:library`), 42 uses of the three named connection fields, and 800 to 2,000 lines of per-server classes
  in `app` for each server. Checked here against the code; the counts hold.
- Decided by the user: do the refactor now, not after the port, so iOS ports the reshaped code once. Lines 30,
  31, 33, 35, 36, 38, 39 to 43 and 45 are on hold ("needs R"); everything else continues.
- Decided by the user: Grimmory stays, and BookOrbit is added beside it. Line 41 (`AppGrimmory`) stays in the
  queue.
- The refactor is orchestrated from the BookOrbit analysis session on Android's side; its handoff doc is on its
  own branch, not here.

**2026-12-09, slice 51: `FeatureReaderPDF` (Opus orchestrator, lane B, no user turns)**

- The brief decided PDFKit into the Kotlin's single-page bitmap model (not `PDFView`), points × display scale for
  the pixel buckets, and the pager moved down into `FeatureReaderCore` for the iPhone swipe, since a feature target
  cannot depend on its sibling and copying the pager would have left two to keep in step. Rejected: a swipe without
  the page following the finger (the layout says "as in comics").
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 25 minutes, 184k tokens; the review 10 minutes, 176k tokens;
  one fix round (fresh session) 8 minutes, 117k tokens. About 43 minutes and 477k tokens.
- Claude spot-checked restore, save, the persistence guard and the opening status against the Kotlin, and found the
  media-box renderer before the review did; confirmed the review's two page-count findings in the code before the
  fix round; ran the full suite outside the sandbox before the fixes (1,649, all pass) and after merging lane A's
  slice 24 (1,733, all pass); built `FeatureReaderPDF` for the iOS 26 simulator before and after.
- The review's full UI run once failed `PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance` (a timing
  assertion after a fixed wait) under its sandbox's load; it passed on rerun there and in both of Claude's full
  runs. Not this slice's code; watch for it as a flaky test.
- GRDB: the pinned checkout copied from slice 50's worktree `.build`; nothing fetched.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-09, slice 26: `FeatureReaderComics` remote page source (Opus orchestrator, lane A, no user turns)**

- The plan's line 26 listed only 14 and 22 under Needs, but the base stands on three `app` files the survey gave to
  line 25 (`ComicPageMemoryCaches`, `ComicPagePrefetchJobs`, `ReaderMemoryTrim`, 243 lines, no archive library).
  The session took them into this slice rather than wait for line 25, which waits on the user's zip and RAR yes, and
  wrote the reuse into line 25.
- The brief decided a final generic class over a driver protocol (rejected: an `open` class, which needs the banned
  `@unchecked Sendable`), and an iOS memory-pressure mapping in place of Android's trim levels.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 16 minutes, 129k tokens; the review 5 minutes, 115k tokens; one
  fix round (fresh session) 7 minutes, 99k tokens. About 28 minutes and 343k tokens.
- Claude read the base and the helpers against the Kotlin before the review (sharing, cancel outside locks, the
  generation guards, the cache-key text, the preview store's thrown write, which the Kotlin also lets through), read
  both fixes, ran the full suite outside the sandbox after the fix round, and built `FeatureReaderComics` for the iOS 26
  simulator before and after it.
- GRDB: the pinned checkout copied from slice 24's worktree `.build`; nothing fetched.
- Claude cost: about 50 tool calls, no subagents.

**2026-12-09, slice 52: `FeatureReaderEPUB` logic (Opus orchestrator, lane B, one user turn)**

- The line's gate: checked Readium Swift's latest release, licence, `Package.swift` and the licences of its
  dependencies through the GitHub API (read only). Found that it builds only for iOS, which the Mac test run cannot
  build, and proposed Readium conditional on iOS with Readium-free logic tested on the Mac. The user answered
  "Yes, as proposed". Before the brief, Claude proved the route with a probe: the target builds on the Mac without
  Readium and for the simulator with it.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 34 minutes, 360k tokens; the review 9 minutes, 222k tokens;
  one fix round (fresh session) 4 minutes, 91k tokens. About 47 minutes and 673k tokens.
- Claude: fixed the iOS-only `clamped` name clash itself (three calls), confirmed both review findings in the code
  before the fix round, ran the full suite outside the sandbox, built for the simulator before and after the fix,
  and tried four times to run the iOS-only tests (Status). The reviewer cited Android's `Html` and TagSoup sources
  by URL; nothing was downloaded into the repository.
- Readium and its packages were fetched once by the user's yes; GRDB copied from `ios-slice-lane-b-51bbe1`.
- Claude cost: about 70 tool calls, no subagents.

**2026-12-10, slice 53, first run: `FeatureReaderEPUB` screens (Opus orchestrator, lane B, no user turns), stopped**

- `git merge --ff-only ios-port` failed: the card's worktree came from `main`, which had moved past `ios-port`
  (the Android server refactor, Release 0.48.0). `git reset --hard ios-port` was refused by the session's
  permission checks, so the session merged `ios-port` into its branch, as earlier slices did.
- The brief decided the three-layer split, the fonts directory parameter instead of copying 15 MB of fonts, and the
  translation overlay slot for line 57 (Status).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 10 minutes, 271k tokens, then the account's usage limit. No
  review, no fix round.
- Readium and GRDB: the pinned checkouts copied from slice 52's worktree `.build`; nothing fetched. A baseline
  `FeatureReaderEPUBTests` run passed (126 tests) before Codex started. Build products deleted afterwards; the
  checkouts stay in this worktree's `.build`.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-10, slice 53, second run: `FeatureReaderEPUB` screens (Opus orchestrator, lane B, no user turns), done**

- Started by the dispatcher after the Codex limit reset; `git merge --ff-only ios-port` worked (the first run had
  brought `main` into `ios-port`). Both briefs reused unchanged; the coder was told the partial files were drafts.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 32 minutes, 432k tokens; the review (fresh session) 16 minutes,
  383k tokens; one fix round (fresh session) 12 minutes, 157k tokens. About 60 minutes and 972k tokens, plus the
  first run's 10 minutes and 271k.
- Claude: built for the simulator before the review and fixed the one compile error itself (`ReadiumShared.Link`);
  checked the P1 and the direction finding in the Kotlin before the fix round; judged the hydration Try again a brief
  error (the Kotlin offers none for `NotReadable`) and the coder's end-tap note guard a departure from the Kotlin,
  and sent both into the fix round; ran the full suite outside the sandbox and the simulator build again after it.
  The simulator test runner was not retried (the open question).
- Readium and GRDB: the pinned checkouts copied from the first run's worktree `.build`; nothing fetched or installed.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-10, slice 25: `FeatureReaderComics` local archive engine, the library gate (Opus orchestrator, lane A)**

- The user moved line 25 to lane A on 2026-12-10. The plan held no yes for the zip and RAR libraries, so the
  session ran only the gate: checked through the GitHub API (read only) the candidates' latest releases, licences
  and `Package.swift`, the UnRAR licence text and version, and Readium's own zip dependency; and read the Kotlin
  codecs (`ComicArchiveCodecs.kt`) for what the RAR side must do (list, extract one entry, the solid-archive path).
- Found that Readium already brings `readium/ZIPFoundation` 3.0.2, pinned, and that upstream ZIPFoundation would
  clash with it on package identity, so the zip proposal adds nothing new. For RAR, `mtgto/Unrar.swift` 0.5.4 is the
  only maintained Swift package on a stable release; UnrarKit's package support is a beta from a week ago, and
  libarchive would be vendored C. Proposal and rejected options in Open questions.
- Stopped with `SLICE BLOCKED 25`. No Codex run, nothing downloaded, no Swift changed.
- The user answered "Yes, as proposed" in the same session, which then ran the slice. The brief decided the record
  provider protocol, file URLs in place of content URIs, the C API for the solid flag and the one-pass extraction,
  and Java string rules for the comparator. Rejected: keeping the content-URI copy cache (iOS never has such URIs);
  extracting solid pages one at a time through Unrar.swift (each read would decompress every page before it).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 20 minutes, 191k tokens; the review 17 minutes, 193k tokens;
  one fix round (fresh session) 13 minutes, 93k tokens. About 50 minutes and 477k tokens.
- Claude read the RAR bridge and codecs before the review and found the extract-mode header scan (the review's first
  finding), checked the fix's lock order and cache-first routing, ran the full suite outside the sandbox before the
  review and after the fix, and built for the simulator before and after the fix.
- Claude cost: about 60 tool calls, no subagents.

**2026-12-10, slice 17: `FeatureLibraryCovers` and `FeatureLibraryShelves` logic (Opus orchestrator, lane B)**

- Took line 17 after slice 53 (its needs 12 and 16 done). Line 54 was not eligible before it.
- The brief decided the file, lock, ImageIO and Observation mappings and left every Compose declaration and the two
  instrumentation test files for line 54. Rejected: putting the shelves on `FeatureLibraryCovers` (the Android module
  has no such dependency); making `FeatureLibrary`'s LRU public (it would change an existing target for a copy of
  twenty lines).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 28 minutes, 225k tokens; the review 6 minutes, 160k tokens. No
  Codex fix round: Claude fixed the two review findings (a few lines in `LibraryShelvesText.swift`) with regressions
  seen failing first. About 34 minutes and 385k tokens.
- Package checkouts copied from slice 53's worktree `.build`; nothing fetched or installed.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-10, slice 27: `DataLocal` (Opus orchestrator, lane A, no user turns)**

- Took line 27 (its needs 4, 12 and 25 done; 39 to 43 wait for R). The brief decided the copy rules, the relative
  stored name and the id over it, removal deleting the copy, the three injected folders, the DAO protocol and a
  `DataLocal`-own XML DOM. Rejected: replacing a same-named file with different bytes (two series' `Vol 1.cbz` would
  overwrite each other); storing the absolute URL (breaks after a reinstall); keeping the copy after removal (it would
  stay in the Files app with no book); depending on `FeatureReaderEPUB` for its XML DOM (links Readium for a parser).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 25 minutes, 168k tokens (stopped before compiling, to ask for
  the semaphore's access); the review 14 minutes, 142k tokens; one fix round (fresh session) 14 minutes, 128k tokens.
  About 53 minutes and 438k tokens.
- In the sandbox both Codex sessions saw the parallel `DataLocalTests` run stop making progress and used
  `--no-parallel`; outside the sandbox the parallel run passes in about 2 seconds.
- Package checkouts cloned (APFS) from slice 25's worktree `.build`; nothing fetched or installed.
- Merged `ios-port` (lane B's slice 17) before step 5: one `Package.swift` conflict, both sides kept.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-11, slice 20: `FeatureJournal` logic (Opus orchestrator, lane A, no user turns)**

- Took line 20 (moved to lane A on 2026-12-10; needs 4 and 16 done). The brief took the module's nine Compose-free
  files and named the pure parts of five Compose files; it left every other Compose file to line 58, which held back
  three tests whose helpers sit in Compose files. Corrected in the fix round: a helper a unit test of the module
  reaches is logic. The brief decided the US calendar in the device zone with a pinned zone in tests, Java's `%.1f`,
  the DAO protocols, the combine helper and `AsyncMutex` from `DataRepository`. Rejected: depending on
  `FeatureLibrary` (only the Compose files use it); "fixing" the autumn bucket quirk in Swift alone (the Kotlin is the
  specification; an Android fix comes first if the user wants one).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 31 minutes, 370k tokens; the review 7 minutes, 172k tokens; one
  fix round (fresh session) 10 minutes, 166k tokens. About 48 minutes and 708k tokens.
- `ios-port` had moved during the slice (R merged, held lines released): merged before step 5 with no conflict and no
  Swift change; the journal's step-4 changes stay with line 62.
- Package checkouts copied from slice 27's worktree `.build`; nothing fetched or installed.
- Claude cost: about 50 tool calls, no subagents.

**2026-12-11, slice 54: library screens part 1 (Opus orchestrator, lane B, no user turns)**

- Took line 54 (needs 16, 17, 48 done). Claude listed the UI files of both modules and split them: the home and grid
  to 54, Filters, Sort and view, tags and search to 55, the book page, series page and See all to 56 (exact files in
  the queue). `LibrarySearchPanelController`, which slice 16 had left to 54, went to 55 with the search panel.
- The brief decided: no `DataRepository` or `FeatureNavigation` edge for `FeatureLibrary` (a paging protocol of its
  own, a leading slot for the source button), covers through an environment loader, owners and views as slices 50 to
  53, the iPhone's long-press menu and selection bottom bar, and the system's shelf spacing. Rejected: making
  `FeatureLibrary` depend on `DataRepository` for `LibraryGridRootsPaging` (Android's module has no such edge).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 49 minutes, 434k tokens; the review 19 minutes, 302k tokens; one
  fix round (fresh session) 25 minutes, 148k tokens. About 93 minutes and 884k tokens.
- Claude read the paging window and confirmed the two P1s in the code before the fix round, checked one disabled
  test's claim against the Kotlin card, built for the simulator before and after the fix, and ran the full suite
  outside the sandbox.
- Package checkouts copied from slice 17's worktree `.build`; nothing fetched or installed.
- Claude cost: about 45 tool calls, no subagents.

**2026-12-11, slice 61: R catch-up part 1, `CoreModel` and `CoreDatabase` (Opus orchestrator, lane A, no user turns)**

- Took line 61 (no needs). Claude fixed the Kotlin fixture writer itself (the one Kotlin file the plan allows) before
  the brief, since Codex's sandbox cannot run Gradle: the keyed calls over every source, two new fixture files for
  the profile facts and the rail order, cross-source download cases appended at the end so the earlier case names did
  not move. Rejected: serializing `SourceProfile` whole (its series policy holds closures), and inserting the new
  download cases in the middle (it renamed an existing case).
- The brief kept callers in other targets on their old behaviour, so this line stays reviewable and line 62 reshapes
  them against the Kotlin; the coder listed every site for line 62.
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 16 minutes, 214k tokens; the review 6 minutes, 149k tokens; no
  fix round. About 22 minutes and 363k tokens.
- Claude checked the allowlist SQL, the same-source download filter and two caller sites, ran the full suite outside
  the sandbox and built `FeatureJournal` and `FeatureLibraryShelves` for the iOS simulator (both clean).
- Package checkouts copied from slice 20's worktree `.build`. **One unplanned fetch:** the first simulator build used
  a fresh `--scratch-path` with no checkouts, and SwiftPM began cloning the pinned packages from GitHub although
  `--disable-automatic-resolution` was set (that flag only stops it changing versions). The user closed the app
  mid-run (about 36 MB fetched); Claude deleted that scratch directory, copied `checkouts`, `repositories` and
  `workspace-state.json` from the worktree's `.build` into it, and the rerun fetched nothing. The 2026-12-08 row on
  the simulator build now says to do that first. Nothing installed.
- The session was cut by the app closing after the review; the dispatcher resumed it, and it reran only the
  simulator build before committing.
- Claude cost: about 55 tool calls, no subagents.

**2026-12-11, slice 62: R catch-up part 2, the feature, data and `AppCore` targets (Opus orchestrator, lane A, no user turns)**

- Took line 62 (needs 20 and 61 done). Scoped from `git diff 0f474ad9..09029a17` per module and by comparing each file
  that moved out of `app` with its old copy: most moves into `data:repository`, `source:core` and
  `feature:reader-comics` carry no content change. Brief decision: `AppCore` also takes the new source-neutral
  contract from `source:core` (`RemoteSource` and its preparation, health check and address preference), since
  lines 39 to 42 implement it and no other line names it; the cover, progress-push, codec and read-cache contracts
  stay with the lines that port their `app` sections. Rejected: moving `StumpPartialCatalogFetchSupport` now (its
  owner `AppStump` does not exist before line 42).
- Codex (`gpt-6-astra`, high, from `ios/`): the coder 21 minutes, 224k tokens; the review needed three runs because
  the user closed the app twice (runs 1 and 2 cut off after 4 and 3 minutes, their scratch tests deleted); run 3 was
  started detached with `nohup` so a quit could not stop it, and took 11 minutes, 180k tokens. About 39 minutes and
  over 400k tokens in all.
- The coder deleted `FeatureSettings/SettingsScreen.swift`: Claude checked that it held only the six default-URL
  constants, which the Kotlin also dropped. The coder's server-name inventory was a 2,400-row table that still missed
  lines; Claude replaced it with a per-file list and test counts.
- Fix round by Claude (no Codex): the two weakened test ports compare the whole prepared value and the entries'
  actions; the inventory is regenerated. Claude checked the browse-key and download-tracking code against the
  Kotlin, ran the full suite outside the sandbox, and built the seven touched targets for the simulator (pinned
  checkouts copied into the scratch path first; nothing fetched).
- From the dispatcher, mid-slice: the user wants up to three lane-A slices per session (`f7068c3a`); next is line 21.
- Package checkouts copied from slice 61's worktree `.build`; nothing fetched or installed.
- Claude cost: about 75 tool calls, no subagents.

**2026-12-11, slice 63: Stump removal (Opus orchestrator, lane A, no user turns)**

- Took line 63 (needs 62 done; released by the dispatcher once `ac9a06d1` was merged into `ios-port`). Claude did the
  Kotlin fixture writer itself (14 Stump references, smaller than a Codex run): Grimmory became the second server
  without series grouping in the samples; the Stump container cases went; "STUMP" and "stump:item:1:2" were kept as
  unknown stored values, so the fixtures pin the fallback. Rejected: replacing the Stump container cases with
  Grimmory containers (`buildSeriesContainer` requires a grouping and would throw).
- Codex (`gpt-6-astra`, high, from `ios/`, detached with `nohup`): coder 20 minutes, 225k tokens; review 8 minutes,
  176k tokens. About 28 minutes and 400k tokens. The coder registered the copied GRDB checkout in the build folder's
  `workspace-state.json` so SwiftPM did not try to fetch; nothing was downloaded.
- Fix by Claude (no Codex round): the review's three test findings. The two Swift-only regressions got their point
  back with Kavita (a separate running-only case; only Kavita connected in the reorder case).
- Package checkouts copied from slice 62's worktree `.build`; nothing fetched or installed.
- Claude cost: about 40 tool calls, no subagents.

**2026-12-11, slice 55: library screens part 2, Filters, Sort and view, tags, search (Opus orchestrator, lane B, no user turns)**

- Took line 55 (need 54 done). The brief named the slots slice 54 left and the phone decisions of 2026-12-07; it
  wrongly asked for a search debounce, which the Kotlin does not have (the coder and the review both caught it).
- The app closed four times. Two coder sessions and two review sessions were cut off; each was continued by a fresh
  Codex session told what was on disk and what the cut session had found, never restarted from scratch. From the third
  review on, Codex was launched detached (its own process session, a `.done` marker file), which survived. Claude kept
  each cut review's scratch tests in the notes folder and passed their suspects on as leads.
- Mid-slice, lane A's slice 61 landed `CoreModel/SourceOrder.swift`; the first coder had added the same file. Claude
  moved the copy into `FeatureLibrary` before 61 landed, then fast-forwarded to 61 and switched to `inRailOrder`.
- Grouped-value long press: rejected targeting the display label (writes a tag no book has) and removing the gesture
  (the guideline requires it); chose the single-identity rule.
- Codex (`gpt-6-astra`, high, from `ios/`): coder sessions about 27 and 4 minutes (cut, tokens not reported) and 18
  minutes / 220k; review sessions about 3 and 2 minutes (cut) and 6 minutes / 169k; one fix round 15 minutes / 133k.
  About 75 minutes and over 522k tokens (the cut sessions' tokens unknown).
- Claude checked the P1 in the code, confirmed the missing debounce in the Kotlin, ran the full suite outside the
  sandbox twice and built `FeatureLibrary` for the iOS simulator twice (scratch path with the checkouts copied in).
- Package checkouts copied from slice 54's worktree `.build`; nothing fetched or installed.
- Claude cost: about 70 tool calls, no subagents.

**2026-12-11, slice 21: `FeatureLists` logic (Opus orchestrator, lane A, same session as slice 62, no user turns)**

- The second slice of this session, on the dispatcher's word that the user wants up to three lane-A slices per
  session; line 21 was lane A's only eligible line after 62.
- Brief: the 14 non-Compose files whole, the non-view parts of six Compose files named one by one, the app-side
  list files left to line 37; DAOs behind protocols as `FeatureJournal` did; a CBL via `XMLParser`.
- Codex (`gpt-6-astra`, high, from `ios/`, each run detached with `nohup` so an app quit could not stop it): the coder
  32 minutes, 273k tokens; the review 21 minutes, 207k tokens (it survived one app quit and a short network drop);
  the fix round 5 minutes, 129k tokens. About 58 minutes and 609k tokens.
- Claude checked the CBL tie-break fix and one restored fixture against the Kotlin, confirmed that "a saved Rows view
  reads as Covers" is deliberate in the Kotlin (`.copy(view = ListsView.Covers)`), ran the full suite outside the
  sandbox before and after merging lane B's slice 55 (`9268b491`, a fast-forward), and built `FeatureLists` for the
  simulator (checkouts copied into the scratch path; nothing fetched).
- Claude cost: about 30 tool calls for this slice, no subagents.

**2026-12-11, slice 56: library screens part 3, the book page, the series page, See all (Opus orchestrator, lane B, no user turns)**

- Took line 56 (need 55 done) right after slice 55 in the same session, as the user's three-slice rule now allows.
  "Settle the shelf-row open question first": slice 54 had already decided it for iOS (the system wins), so it did
  not block; it stays open for Android.
- See all had no phone design. Rejected: a full-height sheet (See all is a place you browse and open books from, and
  the book page is already the sheet) and keeping Android's embedded search field (search is the tab bar's button
  everywhere on the phone). Chose a pushed page like the series page.
- The P3 asked to move the book title into the tokens; that needs the design system first, so the fix kept the value as
  a named constant and the gap went to Open questions.
- Codex (`gpt-6-astra`, high, from `ios/`, all launched detached): the coder 45 minutes, 369k tokens; the review 10
  minutes, 191k; one fix round 7 minutes, 112k. About 62 minutes and 672k tokens. The coder's own full run stalled in
  `DataLocal` inside the sandbox (as in slice 55); outside it the full suite passed.
- Claude confirmed the series-search header finding in the Kotlin route, ran the full suite outside the sandbox twice
  and built both targets for the iOS simulator twice (checking the objects were rebuilt after the fix).
- Nothing fetched or installed. Claude cost: about 30 tool calls, no subagents.

**2026-12-11, slice 58: journal screens (Opus orchestrator, lane B, no user turns)**

- The third slice of this session. Kept as one line: the 4,324 counted whole Compose files, of which slice 20 had
  already ported the pure parts; the brief left tablet branches out.
- The first coder session stopped after 16 minutes with a checkpoint and ten listed gaps, its full-suite run stuck in
  `DataLocal` (the sandbox cannot stop it, and it holds the build lock). Claude stopped the stuck test process (a child of
  its own Codex launch) and ran a continuation session told not to run the full suite; it took nearly four hours of wall
  time but finished all ten items and the audit.
- Codex (`gpt-6-astra`, high, from `ios/`, all detached): coder sessions 16 minutes / 184k and about 3 h 55 m / 397k;
  the review 9 minutes, 203k; one fix round 7 minutes, 114k. About 4 h 27 m and 898k tokens.
- Claude confirmed the overview finding in the code, ran the full suite outside the sandbox twice and built
  `FeatureJournal` for the iOS simulator twice (checking the objects were rebuilt after the fix).
- Nothing fetched or installed. Claude cost: about 25 tool calls, no subagents.

**2026-12-11, slice 59: lists screens (Opus orchestrator, lane B, no user turns)**

- The first slice of this session. Kept as one line (3,474 Kotlin lines in the eleven files, under the 4,000 split
  mark). No Kotlin instrumentation tests exist for `feature:lists`.
- The dispatcher passed on the user's decision to remove Stump while the coder ran; the lists UI has no Stump branch,
  and the review brief checked that no Stump-specific Swift came in.
- Codex (`gpt-6-astra`, high, from `ios/`, all detached): the coder 43 minutes, 418k tokens; the review 12 minutes,
  212k; one fix round 11 minutes, 153k. About 66 minutes and 783k tokens.
- Claude spotted the place-page row override in the code against the guideline and added it to the fix round,
  confirmed review findings 1 and 3 in the Kotlin, ran the full suite outside the sandbox, traced its one failure to
  the RAR fixture's mtime rounding (Open questions), and built `FeatureLists` for the iOS simulator twice.
- Nothing fetched or installed. Claude cost: about 45 tool calls, no subagents.

**2026-12-12, slice 29: reader persistence (Opus orchestrator, lane B, no user turns)**

- The second slice of this session. The scope mapped through `SOURCE_REFACTOR_PLAN.md` ("For the iOS port", step 3a):
  `PendingProgressPush`, `ProgressPushPlan` and `ReaderSessionProgressStoreAdapter` moved to `source:core`, and the
  progress conversions of `ReaderSessionEntityCodec` split into `source:core`'s `ReaderProgressEntityCodec`. Nothing of
  it had been ported by lines 61 and 62.
- Codex (`gpt-6-astra`, high, from `ios/`, detached): the coder 15 minutes, 137k tokens; the review 7 minutes, 144k.
  No fix round (one P3 about a test, accepted). About 22 minutes and 281k tokens.
- Claude ran the full suite outside the sandbox and built `AppCore` for the iOS simulator.
- Nothing fetched or installed. Claude cost: about 15 tool calls, no subagents.

**2026-12-12, slice 30: `AppCore` app state as a model comparison (Opus orchestrator, lane B)**

- Started from a sibling session with the user's request to compare `gpt-6.3-astra` with `gpt-6-astra` on one
  slice; the plan's "no model comparisons" rule was lifted for this slice only. Paused once on the user's word
  before any Codex run and resumed on their "continue".
- The scope mapped through `SOURCE_REFACTOR_PLAN.md` step 2: `AppConnectionState.kt` joins it; tests 4 to 6 of
  `AppConnectionStateTest` mostly test navigation and list helpers of later lines, so only their
  `orderedRemoteConnections` assertions were ported.
- Codex: coder 6 10 min, 109k; coder 6.3 9 min, 107k; two reviews (`gpt-6-astra`) 4 and 3 min, 94k and 84k. One
  first attempt failed in a second on a relative `-o` path (no tokens). No fix round. About 30 minutes and 395k
  tokens in all, roughly one slice more than usual.
- Claude ran the full suite in both worktrees outside the sandbox and spot-checked the P1 and four functions of the
  kept result against the Kotlin. Nothing fetched or installed. No subagents.

**2026-12-12, slice 31: `AppCore` covers (Opus orchestrator, lane B, no user turns)**

- The first slice of this session (three allowed). The worktree was cut from `main` (with 0.50.0), so the fast-forward
  failed and the branch was reset to `ios-port` (clean tree), as the dispatcher said.
- The scope mapped through `SOURCE_REFACTOR_PLAN.md` step 4c: four cover files now in `source:core`, three keyed maps in
  place of the three server classes and credential stores.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached; codex-cli 0.177.1): coder 16 minutes, 165k tokens; review 10
  minutes, 171k; one fix round 10 minutes, 148k. About 36 minutes and 484k tokens.
- Claude read the PDF renderer against `FeatureReaderPDF` (findings 1 and 4 confirmed), checked Android's
  `PersistentRemoteCoverStore` for finding 3 (it stats files the same way, so declined), ran the full suite outside the
  sandbox and built `AppCore` for the iOS simulator. Nothing fetched or installed. No subagents.

**2026-12-12, slice 39: `AppKavita` part 1 (Opus orchestrator, lane A, no user turns)**

- Restarted by the dispatcher after the model choice; the first lane A slice on `gpt-6.3-astra`. The worktree was cut
  from `main` (Release 0.50.0), so the fast-forward failed and the branch was reset to `ios-port`. An earlier paused
  attempt at line 39 (old model, never reviewed) in another worktree was not read or used.
- Scope mapped through `SOURCE_REFACTOR_PLAN.md` (R step 3, Kavita): every file in `source/kavita/` byte for byte.
  Two files had to move from line 40 into 39 because the line 39 files call them.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 16 minutes, 211k tokens; review 7 minutes, 166k; fix round
  8 minutes, 125k. About 31 minutes and 502k tokens.
- Claude ran the full suite outside the sandbox (once on a snapshot copy during the review, once in the worktree after
  the fix) and checked the sync's request and progress order against the Kotlin. Nothing fetched or installed. No
  subagents.

**2026-12-12, slice 44 (lane A, Opus)**

- Line 44 was eligible (9 and 19 done). The tokens on `ios-port` still hold 8 of 11 themes and lack the sync and
  source roles; the user's answers to both sit on the unmerged design-system branch, which slice sessions may not
  merge. Instead of stopping, the slice resolves each mode through its design-system id with the Kotlin `else`
  fallback, so nothing has to change when the tokens land; the sync and source families are left out rather than
  guessed. Rejected: transcribing the Kotlin schemes into Swift (a second palette beside the tokens) and mapping
  the three missing modes to hand-picked themes.
- Codex (`gpt-6.3-astra`, high): coder 12 min, 123,850 tokens; review 5 min, 90,764 tokens. No fix round: the two
  review findings were test-only and Claude fixed them directly.

**2026-12-12, slice 32: `AppCore` navigation, preferences and tag sorting (Opus orchestrator, lane B, no user turns)**

- The second slice of this session. The brief decided two iOS storage choices for the active route up front (keyed
  series keys, no legacy key cleanups) instead of porting Kavita and Stump key names into `AppCore`.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 12 minutes, 127k tokens; review 7 minutes, 142k; one fix
  round 9 minutes, 104k. About 28 minutes and 373k tokens.
- Claude read `AppSettingsController` and `TaskScope` to confirm the ordering finding before the fix round, ran the
  full suite outside the sandbox (it also covers `CoreCommonTests`' commit assertion, which fails only in the sandbox)
  and built `AppCore` for the iOS simulator. Nothing fetched or installed. No subagents.

**2026-12-12, slice 36: `AppCore` comic sources and reader and download actions (Opus orchestrator, lane B, no user turns)**

- The third and last slice of this session. The queue line's `AppModule.kt:820-882` no longer exists after R; the brief
  named `CompositeComicPageSource` in `ComicPageSourceCacheController.kt` instead.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 18 minutes, 170k tokens; review 7 minutes, 164k; one fix
  round 14 minutes, 146k. About 39 minutes and 480k tokens.
- Claude confirmed the completion finding against the Kotlin (main-immediate launch, no lookup) before the fix round,
  read the fix's `DataRepository` and codec changes, recorded the in-memory generation as an open question instead of a
  second round, ran the full suite outside the sandbox and built both changed targets for the iOS simulator. No
  subagents.
- The session as a whole (lines 34, 35, 36): Codex about 109 minutes and 1.37M tokens; each slice took one fix round.

**2026-12-12, slice 35: `AppCore` source lifecycle and startup (Opus orchestrator, lane B, no user turns)**

- The second slice of this session. The scope was rewritten from the queue line against the code after R: the three
  `App…RemoteSourceController` files no longer exist (they became `App…RemoteSource`), the health checks moved to
  `source:*`, and `RemoteSourceConnectionForm` and the controller factory are new.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 20 minutes, 191k tokens; review 9 minutes, 154k; one fix
  round 7 minutes, 111k. About 36 minutes and 456k tokens.
- Claude confirmed the hydration finding in the code (a throwing `group.next()` cancels the remote load) before the fix
  round, accepted the `AppStartupTasks` change (the review found no regression at its callers), ran the full suite
  outside the sandbox and built `AppCore` for the iOS simulator. Nothing fetched or installed. No subagents.

**2026-12-12, slice 34: `AppCore` pending progress and journal uploads (Opus orchestrator, lane B, no user turns)**

- The first slice of this session. The worktree was cut from `main` (Release 0.50.0), so the fast-forward failed and
  the branch was reset to `ios-port` (clean worktree), as the dispatcher's note says.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached; codex-cli 0.177.1): coder 16 minutes, 165k tokens; review 8
  minutes, 151k; one fix round 10 minutes, 118k. About 34 minutes and 434k tokens.
- Claude confirmed the double-push finding against the Kotlin (`scope.launch` with `first()` before the hold check)
  before the fix round, accepted the coder's `DataRepository` cancellation change as the 2026-12-12 row asks and the
  fix's small `CoreModel` accessor, ran the full suite outside the sandbox before and after the fix and built `AppCore`
  for the iOS simulator. `.build` copied with `workspace-state.json`; nothing fetched or installed. No subagents.

**2026-12-12, slice 33: `AppCore` library state and paging (Opus orchestrator, lane B, no user turns)**

- The third and last slice of this session. One line, not split: about 2,700 Kotlin lines, under the 4,000-line rule.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 24 minutes, 230k tokens; review 9 minutes, 198k; one fix
  round 7 minutes, 116k. About 40 minutes and 544k tokens.
- Claude confirmed the hashing finding in the code (custom `==`, synthesized hash) before the fix round, left the
  hydration-order question open instead of fixing it without the Android behaviour, ran the full suite outside the
  sandbox and built `AppCore` for the iOS simulator. Nothing fetched or installed. No subagents.
- The session as a whole (lines 31, 32, 33): Codex about 104 minutes and 1.4M tokens; each slice took one fix round.

**2026-12-12, lane A: the design-system merge, then slice 60 (Opus orchestrator, no user turns)**

- Started by the dispatcher with a prep step before the queue: merge design-system commit `23a41e99` (the user's yes of
  2026-12-12) and teach `gen-tokens.py` the dot grid and the scanlines. Done by Claude without Codex (a generator
  change, two `AppGround` cases, six pass-through colour roles and test updates); the merge landed on `ios-port` as
  `7495922e`, and the dispatcher's branch `ios-port-design-system` was deleted.
- Slice 60: the session settled in the brief what the README left open for the phone (the iOS licences inventory from
  the linked packages, the AutoFill parameter on the kit's field, the Files picker as a `FeatureSettings` modifier) and,
  after the review, accepted not restoring sub-state after a killed process (Decisions) rather than spending a round on
  it.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached; codex-cli 0.177.1): coder 23 minutes, 230k tokens; review 10
  minutes, 186k; one fix round 12 minutes, 134k. About 45 minutes and 550k tokens.
- Claude read both reports and the fix diff, looked at three renders, ran the full suite outside the sandbox and built
  `FeatureSettings` and `FeatureNavigation` for the iOS simulator. No subagents.
- Lane A has no eligible line after 60: 40, 41 and 43 need lane B's 35.

**2026-12-12, slice 57: Downloads sheet and translation UI (Opus orchestrator, lane C, no user turns)**

- The first slice of lane C, started by the dispatcher. The worktree was already at `ios-port`, so the fast-forward was
  a no-op. Needs 18, 24 and 48 were done; nothing from line 44's theme was needed.
- The session decided the phone wording (slice 18 had left it to line 57) rather than stopping for the user: it is
  copy, not product scope, and recorded in Decisions for the user to reopen.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached; codex-cli 0.177.1): coder 17 minutes, 229k tokens; review 9
  minutes, 179k; one fix round 10 minutes, 177k. About 36 minutes and 585k tokens.
- Claude read the preparer and its host before and after the fix, the DeepL save change and the service addition, ran
  the full suite outside the sandbox and built both targets for the iOS simulator. The coder found the copied `.build`
  without `workspace-state.json` and re-registered the existing checkouts; a GRDB submodule clone it set off failed in
  the sandbox, nothing was fetched. Next time copy `workspace-state.json` with `checkouts` and `repositories`. No
  subagents.

**2026-12-12, slice 40: `AppKavita` part 2 (Opus orchestrator, lane A, no user turns)**

- The worktree was cut from `main` (Release 0.50.0), so the fast-forward failed and the branch was reset to `ios-port`
  `17afbc16`. Scope mapped from `source/kavita/` (R step 3): the 14 files line 39 left, plus slice 35's two Kavita health
  check tests.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 20 minutes, 237k tokens; review 8 minutes, 169k. No fix
  round: the one behaviour finding was accepted as a deviation and the test-only finding was fixed by Claude. About 28
  minutes and 406k tokens.
- Claude ran the full suite outside the sandbox, checked the coordinator's sync paths against the Kotlin and the
  review's dimensions finding against `KavitaPageSource.kt`. Nothing fetched or installed. No subagents.

**2026-12-12, slice 41: `AppGrimmory` (Opus orchestrator, lane A, no user turns)**

- Started in the same session right after slice 40. Scope mapped from `source/grimmory/` (R step 3): the whole module
  but the Hilt wiring, plus slice 35's Grimmory health check test. `source:core`'s `SourceDocumentReadCache` had no
  Swift contract; the brief let the coder add it to `AppCore`.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 20 minutes, 246k tokens; review 8 minutes, 211k; fix round
  5 minutes, 128k. About 33 minutes and 585k tokens.
- The fix round also gave slice 40's `KavitaProgressSyncService` its `completesSyncImmediately`: slice 36 added the
  requirement after slice 40 was briefed and left it to lines 40 and 41.
- Claude ran the full suite outside the sandbox before the review and after the fix, checked the coordinator's
  `hasCatalogChanges` against the Kotlin and the fix diff in the three lower targets. Nothing fetched or installed. No
  subagents.

**2026-12-12, slice 37: `AppCore` lists integration (Opus orchestrator, lane B, no user turns)**

- The first slice of this session. The worktree was cut from `main` (Release 0.50.0), so the fast-forward failed and
  the branch was reset to `ios-port`.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 24 minutes, 224k tokens; review 9 minutes, 214k; one fix
  round 10 minutes, 167k. About 43 minutes and 605k tokens.
- Claude confirmed findings 2 and 5 in the code before the fix round, accepted finding 6 as a deviation instead of a
  contract change, moved the Kavita "not connected" guard onto the mapped error, ran the full suite outside the sandbox
  and built `AppCore` for the iOS simulator. In the sandbox, slice 36's
  `addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload` failed in 4 of about 6 `AppCoreTests` runs
  (`current != old`); it passed in the full run outside. No subagents.

**2026-12-12, slice 38: `AppCore` state owner (Opus orchestrator, lane B, no user turns)**

- The second slice of this session. The open series-selection question did not block the line: the brief kept the
  Kotlin's behaviour, as the dispatcher asked.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 21 minutes, 300k tokens; review 11 minutes, 186k; one fix
  round 7 minutes, 129k. About 39 minutes and 615k tokens.
- Claude confirmed the read-status finding against the Kotlin (`AppViewModel.kt:647-656`, main-immediate launch)
  before the fix round, read the fix's `DataRepository`, health-check and controller diffs, ran the full suite outside
  the sandbox and built `AppCore` for the iOS simulator. No subagents.

**2026-12-12, slice 45: the app's dependency assembly (Opus orchestrator, lane B, no user turns)**

- The third slice of this session. With no Xcode project and no tool to create one, the session put the assembly in a
  package target and left the shell to line 46 (Decisions), rather than stopping for the user: the 2026-12-06 decision
  already asks for a thin app target.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 22 minutes, 311k tokens; review 9 minutes, 203k; one fix
  round 7 minutes, 123k. About 38 minutes and 637k tokens.
- Claude accepted the eager-collector finding as Android's behaviour (the review itself says the Kotlin stores collect
  eagerly), corrected the brief's "no Kotlin tests" in the fix round, ran the full suite outside the sandbox and built
  `YabaiApp` for the iOS simulator twice. No subagents.
- The session as a whole (lines 37, 38, 45): Codex about 120 minutes and 1.86M tokens; each slice took one fix round.

**2026-12-12, Grimmory list errors and slice 43: app integration tests, part 1 (Opus orchestrator, lane A, no user turns)**

- The dispatcher asked for the Grimmory toast fix (open question from slice 37) with line 43. Claude made it directly
  (about 20 lines and one test file; a Codex round would have cost more than the fix) and committed it on its own
  before the slice.
- Line 43 was split before the brief: its Kotlin is 5,674 test lines against the line's limit of about 4,000. The cut
  follows `AppViewModelTest`'s topics: opening, routes, trims, connectivity, pending sync and import go with the shared
  graph and the downloads suite; library state, Kavita series and connect flows (line 64) start at "refresh progress".
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 20 minutes, 224k tokens; review 10 minutes, 182k; one fix
  round 8 minutes, 115k. About 38 minutes and 521k tokens.
- Claude decided the review's two production-looking findings before the fix round: finding 1 is the known
  series-selection question (kept faithful, marked as an intermittent known issue, not fixed in a tests-only slice);
  finding 2 is not reachable by a user (accepted, Decisions). Spot-checked the network-retry and series tests against
  the Kotlin and ran the full suite outside the sandbox. No subagents.
**2026-12-12, slice 46: the app's root, phone frame and screen hosts, and the Xcode shell (Opus orchestrator, lane B, no user turns)**

- Line 46 with the Compose part of §31 was about 4,400 Kotlin lines; the session split off the lists hosts as line 65,
  as the dispatcher's brief allowed, keeping the library hosts here so the first runnable app shows the library.
  It was first numbered 64; lane A's slice 43 took 64 for its own split at the same time, so at step 5's merge the
  lists line became 65.
- No project generator: Claude wrote `Yabai.xcodeproj` by hand before the coder ran and built it for the simulator, so
  the line was not blocked. Package resolution ran offline from the copied checkouts.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 31 minutes, 377k tokens; review 15 minutes, 281k; one fix
  round 19 minutes, 218k. About 65 minutes and 876k tokens.
- Claude launched the app on a shut-down iPhone 17 simulator (headless: screenshots only), found the faint selected tab
  and the clipped source name, added them to the fix round, ran the full suite outside the sandbox and rebuilt the app
  after the fix. No subagents.

**2026-12-12, slice 64: app integration tests, part 2 (Opus orchestrator, lane A, no user turns)**

- The second slice of this session. The brief added `AppStartupLibraryStateTest` (a `createViewModel` suite no slice
  had listed) and dropped slice 34's handoff note, which names no Kotlin test.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 13 minutes, 187k tokens; review 10 minutes, 184k; one fix
  round 12 minutes, 141k. About 35 minutes and 512k tokens.
- Claude read the Back finding as a production race the Kotlin test does not exercise (unconfined dispatchers finish the
  tap before Back), so the fix round made the Swift wait for the completed tap and assert at once after Back, and the
  race went to Open questions with slice 43's delete-facet case. Accepted the exact task-count wait as loud, not
  silent, when it breaks. Spot-checked the connect tests, ran the full suite outside the sandbox. No subagents.
- Lane A has no eligible line after 64. The session as a whole (Grimmory fix, 43, 64): Codex about 73 minutes and
  1.03M tokens; each slice took one fix round.
**2026-12-12, slice 65: the lists hosts on the phone (Opus orchestrator, lane B, no user turns)**

- The second slice of this session, split from line 46 by this session and run next, as the dispatcher's brief asked.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 27 minutes, 335k tokens; review 13 minutes, 314k; one fix
  round 14 minutes, 154k. About 54 minutes and 803k tokens.
- Claude saw the missing gutter on the simulator (the Lists tab opened by writing `top_level` = Lists into the app's
  `unified_reader_active_route` defaults), added it to the fix round, ran the full suite outside the sandbox, reran the
  one flaky render test twice and rebuilt the app. No subagents.
- Lane B has no eligible line after 65; the session stops after two slices.

**2026-12-13, slice 71: app shell and defaults (Opus orchestrator, lane C, no user turns)**

- Started by the dispatcher with lanes A (66) and B (68) running. The icon was not blocked: the Android adaptive icon fits
  without new design. The no-migration call was made by this session from the codec (Decisions).
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 12 minutes, 140k tokens; review 6 minutes, 132k. No fix
  round (one P3, a test name, fixed by Claude). About 18 minutes and 272k tokens.
- Claude looked at the generated icon and launch marks, ran the full suite outside the sandbox, built the app and checked
  the launch screen (light and dark) and the icon on a shut-down iPhone 17 simulator. No subagents.

**2026-12-13, slice 66: the launch freeze (Opus orchestrator, lane A, no user turns)**

- The first slice of this session, started by the dispatcher with lanes B (68) and C (71) running at the same time.
- Claude read the Kotlin caller before the brief and found that the Kotlin also runs `computeQuick` on the main thread,
  so the brief kept it there (Decisions) and asked for the cost to be cut instead.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 52 minutes, 182k tokens; review 17 minutes, 158k; one fix
  round 9 minutes, 98k. About 78 minutes and 438k tokens.
- The coder's debug numbers came from a Mac loaded by three lanes, so Claude ran the benchmarks in a release build
  (a separate scratch path in `/tmp`, kept for line 67); the first try hit the compiler crash in Open questions.
  Claude spot-checked the `_modify` accessors, the identity-token shortcut and the comparator diff, ran the full suite
  outside the sandbox. No subagents.

**2026-12-13, slice 72: small library and screen fixes (Opus orchestrator, lane C, no user turns)**

- The second slice of this session. The brief asked the coder to make the shelf count equal Filters'; the coder found the
  real cause (just-started books) and widened the shelf, which the review showed takes over the reading card. Claude put
  the Kotlin rule back in the fix round and made it a question for the user, kept the user's strip choice, and reverted
  an unrequested Canvas cover redraw and a scroll-edge change to every sheet.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 17 minutes, 203k tokens; review 11 minutes, 173k; one fix
  round 14 minutes, 125k. About 42 minutes and 501k tokens.
- Claude ran the full suite outside the sandbox and built the app. By mistake it installed this build over the app on
  the iPhone Air simulator, which another lane had booted meanwhile; it terminated the app at once and told lanes A and B.
  Lesson: check `simctl list` right before installing, not only at the start. No subagents.
- Lane C has no eligible line after 72; the session stops after two slices.

**2026-12-13, slice 68: library screen speed (Opus orchestrator, lane B, no user turns)**

- The first slice of this session, run at the same time as lanes A (66) and C (71, 72). Split into two Codex coder runs so
  the "before" could be measured: the seed and W9 first (committed), then the fix.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): seed coder 30 minutes, 172k tokens; fix coder 22 minutes, 220k;
  review 23 minutes, 187k; one fix round 19 minutes, 172k. About 94 minutes and 751k tokens.
- Claude built Release for the simulator (21 minutes cold, 5 after), ran W9 before and after on one iPhone Air
  simulator by swapping the app in the build products (same test runner), read the metrics from the result bundles and
  sampled the app's CPU time with `ps` after launch. The first W9 run failed in XCTest's metric harvesting (a custom
  wrapper); Claude replaced it with plain metrics. Lane C installed its build over this simulator once by mistake and
  said so; the runs after it reinstall this lane's build. No subagents.
- Android check for finding 14: no reselect behaviour (no tab bar); the iPhone follows the system convention (Decisions).

**2026-12-13, slice 67: main-thread recomputes (Opus orchestrator, lane A, no user turns)**

- The second slice of this session. Claude found that the Kotlin does not debounce Search either, so the brief kept the
  synchronous keystroke (Decisions) and asked for caches, and folded the launch cost slice 66 left into this line.
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 46 minutes, 314k tokens; review 17 minutes, 226k; one fix
  round 12 minutes, 167k. About 75 minutes and 707k tokens.
- Claude spot-checked the Lists search fold against Kotlin's `contains(ignoreCase = true)`, ran the full suite outside
  the sandbox and the benchmarks in a release build. No subagents.
- Lane A has no eligible line after 67: line 73 needs lines 68 to 72 and the user's iPhone. The session as a whole
  (66, 67): Codex about 153 minutes and 1.15M tokens; each slice took one fix round.

**2026-12-13, slice 69: reader behaviour on the iPhone (Opus orchestrator, lane B, no user turns)**

- The second slice of this session. Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 15 minutes, 162k
  tokens; review 8 minutes, 138k; one fix round 7 minutes, 111k. About 30 minutes and 411k tokens.
- The brief asked to reproduce the two-page turn before fixing it; neither Codex session could, so the turn code is
  unchanged and the question goes to the phone. The review found three older bugs in the same path; Claude put the
  rotation one (it saved a book as finished) and the dropped tap into the fix round and left the rotation-during-curl
  case as an open question (rare). Claude built the app for the simulator and ran the full suite outside the sandbox;
  no reader could be opened on the simulator (no book files in the seed). No subagents.

**2026-12-13, slice 70: reader accessibility and idle (Opus orchestrator, lane B, no user turns)**

- The third and last slice of this session. Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 15 minutes,
  238k tokens; review 9 minutes, 152k; one fix round 9 minutes, 127k. About 33 minutes and 517k tokens.
- Planned like 68 in two halves (the accessibility work and seeded books first, so the readers could be measured, then
  an idle fix). The measurement showed no busy reader on the simulator, so the second half was not run (it would have
  been a fix with nothing measured). Claude erased the app on its own simulator (iPhone Air) twice to reseed, built
  Release, ran W10, read the metrics from the result bundle and the XCUITest idle waits from the log. No subagents.
- Lane B has no eligible line after 70; 73 (walkthrough 2) is lane A's and needs the phone.

**2026-12-13, phone walkthrough 2 (Opus, lane A, line 73; Claude only, no Codex, no subagents)**

- Started by the dispatcher. Paused twice:
  - once when the user took the phone away;
  - once when the disk filled. Failed Animation Hitches attempts had left about 16 GB of Instruments temp files in
    `$TMPDIR`, on top of older ones. The user cleaned up; the session deleted only its own files from 17:10 on, and the
    dispatcher's rule since is to check `df` and `$TMPDIR/instruments*.ktrace` after each recording.
- The phone asked once for its passcode to enable UI Automation; the user entered it.
- Recording:
  - `xctrace --launch` lost the recording when `xcodebuild` connected.
  - Attaching by name works for Time Profiler, but needs retries until the process is listed.
  - Animation Hitches never saved a trace, so it was dropped.
- The EPUB's saved place drifted during the walk (finding 2) and was restored by tapping the slider track at the saved
  percent; the DB copied before, during and after confirms it.
- Two of three App Launch runs failed late in the session ("waiting for device to boot").
- First launch was checked on a new simulator device, deleted afterwards; the shared simulators were not touched.
- Nothing downloaded or installed beyond the app's own build.

**2026-12-13, slice 76: speed leftovers (Opus, lane A, started by the dispatcher, no user turns)**

- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 58 minutes, 209k tokens; review 17 minutes, 178k; one
  fix round 21 minutes, 111k. About 96 minutes and 498k tokens.
- Claude wrote `W12SimulatorSpeedTests` before any fix and built the unchanged app first, so before and after ran under
  the same runner (the app swapped by `UITargetAppPath` in a copied `.xctestrun`). Runs were on Claude's own new
  simulator (`yabai-lane-a-76`), not the shared ones. The Mac was shared with lanes B and C (load average up to about
  1,000), which made UI tests time out and CPU time unreliable. So the pairs were rerun when the machine was quiet, and
  retired instructions are the number to trust.
- Time Profiler attached to the simulator app only (`xctrace --device <sim> --attach <pid>`); each run's own `$TMPDIR`
  ktrace was deleted after it. Free disk dipped to about 9–10 GB for a few minutes while other lanes built. About
  22.5 GB of older `instruments*.ktrace` files from earlier sessions were in `$TMPDIR`; the session asked the dispatcher
  and did not delete them; they were gone by the end of the slice (39 GB free).
- No subagents. Nothing downloaded or installed beyond the build.

**2026-12-13, slice 75: reader sheets and the sort chip (Opus orchestrator, lane C)**

- Both findings were settled by the design system and the Kotlin, except the narrow heading row: the review found that
  the Kotlin's rule leaves Filters 0 pt wide on 375 and 393 pt phones with a filtered count. The design system had no
  rule; the session stopped and offered three options (count under the title, recommended; an icon-only sort chip; the
  Kotlin's shrinking Filters); the user chose the first through the dispatcher. The design system was changed first,
  then the fix round ran (it also replaced a source-grep test of the pinned reader header with a mounted one).
- Codex (`gpt-6.3-astra`, high, from `ios/`, detached): coder 37 minutes, 177k tokens; review 25 minutes, 140k; one fix
  round 17 minutes, 132k. About 79 minutes and 449k tokens.
- Claude built the app and wrote and ran `W12ReaderSheetsTests` on its own new simulator (`yabai-lane-c-75`, left in
  place, shut down). Landscape failed on the reader overlay's stale width (Open questions), not on the sheets. Free disk
  dipped to 9.7 GB while three lanes built; Claude deleted its own DerivedData and result bundles (back to 15 GB) and
  went on. No subagents.
- Full kit suite outside the sandbox: all 27 Swift Testing runs (3,396 tests) and the XCTest runs pass. Claude fixed the
  slice's new library-row render test itself: it passed in Codex's sandbox (which renders at 1x) but failed on the Mac's
  2x screen (exact frame and pixel equality with fractional expected values; `fittingSize` rounding each measure up to a
  whole point). Expected frames are now snapped to the pixel grid with a one-pixel tolerance, the exact pixel
  comparisons run only at 1x, and the inline-boundary case checks 3 points either side. `SyntheticLibrarySeederTests`
  (`YabaiAppTests`) failed once under the parallel full run and passed on its own and in the rerun.
- Lane C has no eligible line after 75; the session stops after one slice.

**2026-12-13, slice 74: reader fixes from walkthrough 2 (Opus orchestrator, lane B, no user turns)**

- Codex (`gpt-6.3-astra`, high, from `ios/`): coder 46 minutes, 395k tokens; a first review was stopped by the disk
  rule before it wrote anything; review 20 minutes, 190k; one fix round 18 minutes, 184k. About 84 minutes and 769k
  tokens, plus the stopped run.
- The session stopped once with `SLICE BLOCKED` when free disk fell to 9.7 GB (three lanes building; 21 GB of old
  `.ktrace` files in `$TMPDIR`, deleted by the user's approval through the dispatcher) and resumed at 39 GB.
- Claude reproduced on its own simulator (`yabai-lane-b-74`, iPhone 16 Pro Max, the user's screen size; shut down, left
  in place). It isolated the slice's VoiceOver change by reverting it for a run, which showed the PDF and EPUB fixes
  working and the reopen hang, and gave the review the evidence.
- After the fix round Claude made three small changes itself, each confirmed on the simulator:
  - It removed the last sort priority (it still broke hit-testing).
  - A sampled EPUB location must carry a position (it opened on Readium's initial locator: "Page 13" for chapter 3's
    first screen, 15 expected).
  - W12 falls back to the All books card when the In progress strip does not have the book in its tree.
  - `SyntheticLibrarySeederTests.localBooksOpenFromTheInProgressShelf` waits up to 30 s for the three seeded books
    (`eventually(timeout:)`); with the PDF added, the 5 s default failed under load (1 of 4 runs, as lane C saw).
- `W12ReaderFixesTests` then passed four of five in full runs; landscape fails on the older overlay bug (line 77).
- A main-thread stall after opening a reader showed in 3 of 7 full runs and was never caught by the sampler (Open
  questions). Kit tests: the five reader and app targets (733) pass; after merging slice 76, also `AppCoreTests` and
  `FeatureLibraryTests`.
- Lane C's landscape report was checked as the dispatcher asked: real, older than 74, now line 77 (lane B).

**2026-12-24, Loop's shared look (one session for both platforms)**

- The owner asked how to finish the redesign and whether several agents could do it. Agreed order: one design to follow, the
  shared look, the screens, depth and motion, the final check. The shared look goes first and alone, because every screen
  inherits it and two sessions would overwrite each other in `YabaiUI` and `core:ui-components`.
- Codex (`gpt-6.3-astra`, high, from `ios/`): coder 20 minutes, 238k tokens; review 12 minutes, 188k
  (11 findings, `ios/reviews/loop-shared-look.md`); one fix round
  12 minutes, 147k. About 44 minutes and 573k tokens.
- A simulator build beside a review session and a first simulator boot pushed the load average above 500. Build for
  `arm64` only, and don't boot a new simulator while another build runs.

**2026-12-25, fixes after the UX review (one session for both platforms)**

- The owner asked to fix the review's findings on both apps. Judging rule: good design and UX come before a 1:1 match with Loop.
  Another session rebuilds the Journal at the same time, so `FeatureJournal`, `AppJournal*` and `LoopLight` were left to it.
- Codex (`gpt-6.3-astra`, high, from `ios/`): first pass about 35 minutes, 493k tokens; second about 55 minutes, 229k; third about
  35 minutes, 208k; review about 30 minutes of work, 242k (10 findings); fix round about 14 minutes, 185k.
- The Mac slept during the review and the network dropped twice. Codex reconnected by itself each time.
- Tests that import files hang in Codex's sandbox. All 58 that "failed" there pass outside it.
- The reviewer caught two things the coder's own report had not: a test changed to hide a new question on "Stop adding", and
  search closing after every book picked for a list.
- A `DragGesture(minimumDistance: 0)` inside a scroll view blocks scrolling. The three sliders use `AppHorizontalScrub` instead.
- `scrollTo(id:anchor: .top)` ignores the content margin under the bar, and a scroll set in points loses its row when the shelf above
  goes away. `LibraryViewportTracker.finishRestore` holds the row and rests it under the bar.
- Reading a view's part (`Page(...).section`) outside the view tree gives it the default environment, so it loses the theme.
- A store hears its own saves late. Tests that read the startup copy wait for `preferencesFlow` first.
- The XCUITest driver stops when it reads the element tree inside an open EPUB. Use coordinates and screenshots there.

**2026-12-25, the Journal (Android by Claude, iPhone by Codex from the finished Kotlin)**

- Android first, looked at on emulators until it was right, then one brief with the Kotlin as the reference. That order
  saved a round: the iPhone's first version already matched.
- A separate session reviewed the shared look (`docs/design/loop-system/implementation/reviews/shared-look-ux-review.md`)
  and fixes its findings in the same checkout. The two sessions split the files by name; a build can still fail on the
  other's half-done edit, so wait a minute and build again.
- Codex (`gpt-6.3-astra`, high, from `ios/`): coder 475k tokens; review 200k (14 findings,
  `ios/reviews/loop-journal.md`); one fix round 217k, then three short rounds for what only the running app showed: 136k,
  46k and 41k.
- Look at the running app before a slice is called done. The renders and 385 passing tests missed black sheet pages, a chart that
  blocked scrolling and a swipe that rated a book. A small UI-test bundle that reads its steps from the environment made each
  look take a minute, without rebuilding the app.
- The Mac ran on battery and slept most of the night, so a 20-minute build took hours. Plug it in for long runs.

**2026-12-25, Settings and sources (Swift by Claude)**

- Codex was out of usage until 27 December. The owner was asked and chose "Claude, now", for this task only: the rule that Codex
  writes the Swift stands. The independent review stays with Codex, because Claude cannot review its own port.
- SwiftUI does not refresh a page while the page above it slides off. A page that must be right the moment it is uncovered reads an
  observed object (`LiveServers`), not values passed down.
- For the same reason a page that slides off keeps old bindings. One that closes a page must ask for the app's page now
  (`SettingsRoute.current`), or it reopens what the app has already closed.
- Never resume a continuation inside a lock that `onCancel` also takes: the runtime holds a task while it cancels it, and the two wait
  for each other. `AsyncMutex` did this. The other cancellation handlers were read; they resume outside their locks.
- A field bound straight to app state loses quick typing, because the app answers a turn later. `FieldDraft` keeps the field's own
  text until the app has caught up.
- iOS's "Save Password?" sheet swallows the taps of a UI test. `declineSavingPassword()` in `WalkSupport.swift` handles it, and
  turning AutoFill off on the test simulator avoids it.

**2026-12-26, the two open reviews (iPhone, for 0.53.1)**

- Codex was available again. Both reviews ran side by side (18 minutes; 217k and 302k tokens), then one fix round in a fresh
  session (14 minutes, 212k), all `gpt-6.3-astra`, high. No second round.
- Each review loaded Codex's own work security skill on this personal project and tried to list the work code mount, which timed
  out. Nothing was sent anywhere that the logs show. A brief that forbids work skills stopped it in the fix round: put that line
  in every brief.
- A fresh worktree has no `YabaiKit/.build`, and a Codex sandbox has no network. Build once outside it first (`kit-test.sh
  --filter NoSuchTest`, about 5 minutes with the downloads), so that the review's test runs do not fail on packages.
- Fixed only what breaks on the iPhone. Where Android behaves the same and the harm is small, it waits for a change to both apps.
- Build the walks with `-configuration Debug`. The `YabaiUITests` scheme tests in Release, which leaves out the switch that gives
  each walk a clean app: every walk after the first then fails on its first screen. A run was lost to this.
- The walks that read the sample books (`LoopFormatTests.swift`) belong to the `LoopAcceptanceTests` class. An
  `-only-testing` filter with the file's name runs nothing and reports success. They need the books from
  `docs/design/loop-system/implementation/native/fixtures/` in the simulator's Files app, and an app past first launch
  (`test1FirstLaunchAndLocalLibrary` gets there). The page layout is saved per book: `test8ScrollingAndSelection` leaves
  Tide Log in Scroll for a note walk after it.

**2026-12-26, slice 1 of the Library plan (iPhone, for 0.54.0)**

- The coding run took 30 minutes (390,000 tokens), the review 21 (400,000), the fix round 35 (257,000). All `gpt-6.3-astra`, high.
- The orchestrating session asked for the port without waiting for the owner, who is away. Small choices were made here and are in
  Decisions and in `LIBRARY_BUILD.md`.
- A look at the running app before the fix round paid off: four faults of layout went into the same round. No test had seen them,
  because the Mac's drawings hand the heading other widths than the page does.
- The first fix for "In progress 8" passed 396 drawings on the Mac and changed nothing on the iPhone. Only a new screenshot showed it.
  The cause is most likely `ViewThatFits` inside a frame: it measures one line, gets a rounded width back that is a hair too small, and
  draws the two-line version in the one-line space. The heading now has its own small layout (`HeadingLine`), and the walk checks where
  the letters start on the screen. Look at the pictures again after the fix round, not only before it.
- The review compares with the Kotlin, so it also finds what the Kotlin gets wrong. Four of its nine findings are Android's too. They
  were fixed here and written down for Android, not left out as "parity".
- A walk that starts on a simulator that has just booted fails on a busy Mac: one lookup took four seconds and the tab "did not
  exist". Boot first, wait until the Mac is calm, then test, and keep the simulator on between runs.
- With an accessibility text size the tab bar's buttons have no identifier in a UI test, only their labels.
- A fresh worktree's `YabaiKit/.build` can take its packages from a sibling: clone `artifacts`, `checkouts`, `repositories` and
  `workspace-state.json` and correct the paths in the last one. No download, and the first build works offline.

**2026-12-26, search, filters and sort (iPhone, for 0.54.0)**

- Three coding runs of 22, 32 and 21 minutes (256,000, 372,000 and 295,000 tokens), the review 15 (442,000), the fix round 23 (232,000). All
  `gpt-6.3-astra`, high. The orchestrating session asked for it without waiting for the owner; the small choices are in Decisions.
- A trial of the moving page came before the first brief, on the simulator. It settled the one open question (can the page step back behind
  a sheet of our own?), and the brief could then say how.
- The worst faults came from using the app, not from tests or the review: the bar under the clock, and a drag that pressed the button under
  the finger. The second is in the released app too.
- Check a fix brief against the review by its numbers. This one stopped at 17 of 19; the last two were found when the records were
  written, and Claude fixed them: a scan that did not stop when the reader typed on, and a late report from the system that could
  close a sheet just opened again. The second could not be provoked in the running app, so that fix is a precaution.
- Slow frames are easy to blame on what is new. Runs with one part switched off at a time showed that the moving page, the fade and the
  shadow cost nothing in Filters. Switch parts off before changing them.
- `W1LibraryTests` only takes pictures; its tests cannot fail. For search, filters and sort use `testCatalogFacets`, `testCatalogAlphabet`
  and `testZZWalkSaveFilters`. The last needs `TEST_RUNNER_LOOP_FILE_FAULTS=1` and a simulator named "Loop QA Catalog …", or it is skipped
  and the run still says success. `W12ReaderSheetsTests` needs an app that no other test has used.

**2026-12-26, slice 2 of the Library plan and the trial (iPhone, for 0.55.0)**

- Two coding runs side by side, 33 and 21 minutes (195,000 and 168,000 tokens), `gpt-6.3-astra`, high. Claude read the code instead of a second
  Codex session, as the owner's new rule says (build first, review once before a version).
- Reading found what the tests had not: a light edge drawn half as thin as Android's, new books easing in from black, and a comic
  series whose next issues stood on the wrong side from right to left, in the released app too.
- For a trial, put marks on both edges and let a small program read the recording. It saw at once that the edges were fine, and then, in
  the times between the pictures, the stall that nobody was looking for.
- A setting on `xcodebuild`'s command line replaces what the packages set for themselves. `SWIFT_ACTIVE_COMPILATION_CONDITIONS` broke Readium;
  `OTHER_SWIFT_FLAGS='$(inherited) -D …'` adds a condition without that.

**2026-12-27, evening: build 33 in the owner's hands (iPhone, for build 34)**

- The owner found by using it what no test, review or side-by-side picture had shown: a Search button that led back to the same page, and an app that is always loading something. The tests start with an empty app and a pretend server
  with few books; the phone has thousands and a week of saved covers.
- "Slow" became clear only in a recording on their phone (Instruments, 90 seconds of use): the frames were fine, the work behind them was not. A guess told to the owner before it (covers
  are first asked from the server) was wrong.
- When they looked again the slowness was gone: "I think races are over and everything loaded". So a fresh start has to be recorded, not an app that has been open for a while.
- `test9SearchLocalBooks` can only pass on a simulator where somebody has put "Field Notes.pdf" into the app by hand.

**2026-12-27, late evening: the review of the iPhone app (another session, on the owner's word)**

- It reads, it doesn't fix. Its order is a suggestion: the start first, then the three small data faults, then what a finger feels. The owner decides.
- A cause read from the code is a candidate, not the cause: the guess before build 34 was wrong in the same place, and only the recording showed what the phone was doing.

**2026-12-28: round 1 of the review's fixes**

- A part that was written and tested was taken out again after a review by another reader: the EPUB that opened early could lose a page. Its own tests had been green. Android had the same with the Library's recompute.
- Both apps have the same faults in lost data, so the second fix read the first one's commits: Android's first version of the review fix lost the server's note id, and the iPhone's has a test for that case.
- The start has three fixes and no measurement. Build 34 has to be recorded before build 35 replaces it.

**2026-12-28: round 2 of the review's fixes, and a test that failed now and then**

- Every one of the five reviews of round 2 found a real fault in a fix whose own tests were green. A fix of a race needs a second reader.
- "Known, fails under load, passes alone" had been written down twice for one test. Its own message held the answer: the same number each time. Reading it took minutes; the reruns had cost more.

**2026-12-28: the review before build 35**

- It read the whole range at once and found two serious faults in round 2's own sign-in fix, which the reviews of single pieces had passed. So the one review before a version stays, also when every piece has had its own.
- It proposed one lock across the whole Journal sync. That would have made a new review wait for every request of a long sync. Decided instead when the result is saved: what changed since the sync began is kept.
