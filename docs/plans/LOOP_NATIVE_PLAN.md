# Yabai · Loop on iOS and Android

**26 December 2026 · The shared look, Journal, EPUB 3.5 and 3.6, Settings and sources are built on both apps and released in 0.53.0; the Library menu, Finished, search, filters, sort and the sheets in 0.54.0 · The owner looked at 0.53.0 on the iPhone and takes it as the baseline; the tablet and 0.54.0 still wait for their look · Next: [the six stages](#the-plan-from-here)**

**Start with the [Finishing plan](#finishing-plan).** It sets the order of what is left.

**Since 29 December 2026 [docs/design/README.md](../design/README.md) names the source for each screen.** The links to `screens/Yabai.html` below are to the first prototype, Loop 1.0. For the frame, the Library, Lists and the Journal it is out of date and must not be built from; the current prototype is [motion/index.html](../design/loop-system/motion/index.html). For the readers, book details, Settings, Filters and the sheets it still holds.

**Review [Phase 0.5 · Backgrounds and visual depth](#phase-05--backgrounds-and-visual-depth).** Open `output/captures/loop-depth-05/Compare.html` locally. Compare Graphite panels in Library, Book details and reading settings against build 25 and Loop. Use Motion to check the panel edges while opening, scrolling and closing.

**The EPUB reader is complete for review.** [3.5 and 3.6](../design/loop-system/implementation/STATUS.md#epub-notes-translation-and-recovery) (notes, translation, opening, finishing and recovery) were built on 25 December: open `output/captures/loop-epub-35/Compare.html`. Library 1.1–1.7, Book details and EPUB 3.2–3.4 still await visual review. The [3.4 comparison](../design/loop-system/implementation/STATUS.md#epub-typography-and-paper) covers text scaling and publisher styles.

## Finishing plan

Agreed with the owner in December 2026 after comparing both apps with all of Loop. This section sets the order of the remaining work. The phase table below keeps the step numbers.

**When a screen is done.** It has Loop's character, reads and works well on a phone and on a landscape tablet, and the owner has approved it. Compare it with its Loop scene side by side, but a 1:1 match is not the goal: "good design and ux is more important" (the owner, 25 December 2026). Where the app is better for the reader than the mockup, keep the app's way and write down why. "It works" is not enough: the older `review.csv` findings are mostly functional and say little about the look.

### Where this stands

26 December 2026. Steps 1 and 2, the Journal, the rest of EPUB and Settings and sources are built, in `main` and released in 0.53.0.

- **Waits for the owner's look.** The shared look first, because every later screen inherits it. Then the Journal. From before: Library 1.1–1.7, Book details, EPUB 3.2–3.4 and Phase 0.5. New: EPUB 3.5 and 3.6, and all of 0.54.0.
- **What the Journal's review holds up.** Only step 4, where its charts and numbers get their motion. Lists shares none of the Journal's panels, so it can start before that review.
- **Settings and sources** is built on Android and iPhone, in `main` since 26 December, and waits for the owner's look. Claude wrote its iPhone part, by the owner's choice, and the owner had it merged before its Codex review. That review is still open (from 27 December): [brief](../../ios/reviews/loop-settings-review-brief.md).
- **Next to build.** See [the plan from here](#the-plan-from-here), agreed on 26 December 2026.
- **For the owner to decide.** On a two-page spread the EPUB page line now counts what is left from the right page, "1–2 / 2 · 0 left"; it said "1 left". Say so if you want the old count. Decided on 25 December 2026: every reader opens Finished on the turn after the last page, as in Loop. EPUB and comics are changed; PDF always worked that way.
- **Not checked for any of it.** The owner's tablet and iPhone, TalkBack and VoiceOver. On the iPhone, offline covers and picking books across two servers are covered by tests only.

### The plan from here

Agreed with the owner on 26 December 2026. It puts the ideas of the [motion prototype](../design/loop-system/motion/README.md)
into the screens they belong to, so that no screen is built twice. It replaces the older order (Search, Lists, Comics and PDF,
then motion).

**The owner confirmed the direction on 26 December 2026** ("Yes, that's it"), from mockups of every stage beside today's
Library: the pile of books in front of its own colour, the list that slides over it (sideways on the tablet), the front book
that becomes the bar, no In progress and Finished tabs, Kavita as stacks, lists as folders, a cover that slips into its details
and a book that opens. The prototype is the drawing to build from. Each built screen still needs the owner's own acceptance.

| Done | Stage | What it brings | Version |
|---|---|---|---|
| [ ] | 1 · Close what is open | The iPhone fix for "Add a source"; Codex reviews the iPhone code of Settings and EPUB, and one fix round (**both done, in `main` since 26 December**); the owner's comments on 0.53.0 | 0.53.1 |
| [ ] | 2 · Search and filters | [Slice 1 of the Library plan](../design/loop-system/motion/LIBRARY_BUILD.md) first (the list Finished, the heading becomes a menu; **built on both, in `main` since 26 December**, Android with the owner's OK, the iPhone awaiting it), then Loop's look for search, filters and sort, Back closes the docked Filters pane, and sheets that come from their edge (**[built on both](../design/loop-system/implementation/STATUS.md#search-filters-and-sort), in `main` since 26 December; the owner looked at the Android pictures, "they look alright"**) | 0.54.0 |
| [ ] | 3 · The new Library | Slices 2 to 4: the deep colour and the pile, the phone, the tablet. Before slice 3, today's scrolling is measured on the owner's devices. iPhone may be released after slice 3, Android only after slice 4 | 0.55.0 |
| [ ] | 4 · Kavita and Lists | Slice 5, then Lists as folders in a drawer | 0.56.0 |
| [ ] | 5 · Comics and PDF, opening a book | Loop's look for both readers; a cover slips into its details (with slice 6); the book opens, after a trial on the owner's tablet | 0.57.0 |
| [ ] | 6 · Final check | The owner's devices, speed, TalkBack and VoiceOver, what is left over; the Journal as a pile of cards (**the owner asked for it again on 27 December; built on the iPhone**, Android open) | |

**How a stage runs** (the faster way, agreed with the owner on 26 December 2026, 21:55)

- **Build first, test at the end.** The first day of this plan went mostly into timing animations on the emulator, reviews and
  repeated app tests. While a piece is built only unit tests run, and its screen is looked at once. The review, the app tests and
  the walks come once, before a version. The rule is "Which tests to run" in `CLAUDE.md`.
- **Up to four pieces at a time,** when they write different files: two for Android, which build on the owner's Linux PC since
  27 December 2026, and two for the iPhone, which share the Mac.
- **Android is built, tested and looked at on the PC:** `tools/pc-gradle.sh` and `tools/pc-emulator.sh` (`CLAUDE.md`, "Android on the
  Linux PC"). Put both into the brief of every Android session.
- **Codex writes Android too.** From the worktree's root: `STEFANIA_MEMORY=off codex exec -C . -s workspace-write -c
  model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o <report> "<brief>"`. It does not read `CLAUDE.md` and
  cannot run Gradle, so the brief names the rules and the files it may write, and the Claude session builds, tests and looks.
- Android comes first where both apps get the same thing; Codex then writes the iPhone version from the values Android wrote down.
- Session `local_98e2f20b` orchestrates: it writes the briefs, starts the sessions, checks their results and merges after the
  owner's OK. Every session starts fresh and builds one piece.
- Tests follow "Which tests to run" in `CLAUDE.md`, and heavy jobs take the lock described there.

**Without the owner's review, from 26 December 2026, 12:20.** The owner is away and said: "start next slices of the plan as soon
as possible, don't wait for my review". So the orchestrating session reviews each branch itself, merges it into local `main` when
its checks pass and starts the next piece, as many building sessions as "How a stage runs" allows. Waiting for the owner: pushing to GitHub, a release or
version tag, anything on their phone or tablet, and accepting a screen. Each piece leaves a `Compare.html` for that.

| Order | Android | iPhone (Codex) |
|---|---|---|
| Done, in `main` since 26 December | Loop's look for search, filters and sort; sheets from their edge; six small faults (below); [slice 2](../design/loop-system/motion/LIBRARY_BUILD.md#slice-2-on-android): deep colour, real covers, the pile | The Library menu and the list Finished; search, filters and sort; sheets from their edge |
| Built, 27 December | [Slice 3](../design/loop-system/motion/LIBRARY_BUILD.md#slice-3-on-android), the new Library on a phone and an upright tablet; in `main`, awaits the owner's look | Slice 2 is in `main`; the owner tried slice 3's movement and picked Throw |
| Built, 26 and 27 December | Loop's look for comics and PDF, from stage 5; in `main` | The same, see [STATUS](../design/loop-system/implementation/STATUS.md#comics-and-pdf); in `main`, awaits the owner's look |
| Built, 27 December | [Slice 4](../design/loop-system/motion/LIBRARY_BUILD.md#slice-4-on-android), the new Library on the tablet, and the Throw swipe in the pile; both in `main`, await the owner's look and the numbers from their tablet | [Slice 3](../design/loop-system/motion/LIBRARY_BUILD.md#slice-3-on-iphone), the new Library on iPhone and iPad, with Throw; in `main`, awaits the owner's look |
| Built, 27 December | [Lists as folders](../design/loop-system/implementation/STATUS.md#lists-as-folders) in a drawer, from stage 4; in `main`, awaits the owner's look. The page of a list has the Library's two layers since the same night | The drawer, the folder that opens and the page of a list; in `main`, awaits the owner's look. The page of a list has the Library's two layers since the same day |
| Built, 27 December | [Slice 5](../design/loop-system/motion/LIBRARY_BUILD.md#slice-5-on-android), Kavita's stacks and the page of a series; in `main`, awaits the owner's look | [Built, 27 December](../design/loop-system/motion/LIBRARY_BUILD.md#slice-5-on-iphone); in `main`, awaits the owner's look |
| Built, 27 December | [The book opens](../design/loop-system/implementation/STATUS.md#the-book-opens), from stage 5: on trial, `BookFilmEnabled` switches it off; in `main`, awaits the owner's look | Later, from `bookFilm` in tokens.json, once the owner has judged it on the tablet |
| Built, 27 December | [A cover slips into its details](../design/loop-system/implementation/STATUS.md#a-cover-slips-into-its-details) on the tablet, from stage 5; in `main`, awaits the owner's look | Later: the iPhone's own zoom opens the details; the iPad's panel can follow this |
| Built, 27 December | The fixes after the review of everything since 0.54.0 (below); in `main` | The Library and series: [compared and fixed](../../ios/reviews/iphone-review-round.md) on 27 December. Lists, the readers and the Journal are part 2 |
| Built, 27 December | [Slice 6](../design/loop-system/implementation/STATUS.md#covers-that-travel), the covers that travel, with the review's last three findings: on trial, `PileSpreadEnabled` switches the spreading pile off; in `main`, awaits the owner's look | Later, from `coverTravel` in tokens.json, once the owner has judged it on the tablet. "4 volumes" in the grid and "The only issue" (`comicCountLabel`, `LibraryPileModel.kt`) |
| Now | The Library's six slices are built, reviewed and tested ("Checked for 0.55.0 on Android", below). Out as 0.55.0 and, with the owner's polish, 0.56.0 since 27 December ([the polish](ANDROID_POLISH_PLAN.md)); the owner tries it on their devices | [What the Android reviews changed](../../ios/reviews/iphone-review-round.md): both parts, one review of everything since 0.54.0 and its fixes are in `main` since 27 December ([status](../../IOS_PORT_PLAN.md#status)). The app tests and walks ran the same day and showed ten more faults, all fixed. Next: the owner's word on a build |

- **For Android, found by the iPhone's review** (27 December 2026; not started, nothing here was tried on Android):
  1. Undo on a Kavita list sends the whole old order, so an order made on another device in the meantime is lost (`ListBookChange.kt`). The iPhone's answer is `restoredOrder` in `ListBookChange.swift`.
  2. All four lengths without the unknown ones ("Known lengths") are forgotten after a restart (`LibraryPageRangePreferences.kt`). The iPhone writes `::0`.
  3. For both apps: in double pages, choosing the last page but one before the last pages have loaded can finish the comic; and a comic's last page counts as read even if its picture never came.
- **0.55.0 is out for Android** (27 December 2026, the owner's word after looking at the pictures: "All looks correct, it is hard to judge like this"). They judge it on their own
  devices: speed, the feel of the swipe, and which of the three movements on trial stay (the pile that spreads, the book that opens, the cover that slips into its details).
  The iPhone's build follows when what the Android reviews changed is in.
- **0.54.0 is out** (26 December 2026, the owner's word): Android on GitHub, build 31 on the owner's iPhone (renewed the same evening as build 32; build 33 with the iPhone's fixes since 27 December, signed until 2 January 2027, 22:47), everything up to
  Android's slice 2. No Android version could be released between slices 3 and 4. With slice 4 one can, after the checks named in its notes.
- Every walk with the pretend server ran on it. They found two faults: on Android, covers stayed blank after a server's first
  sync until you left the page (old, also in 0.53.0; `8803ba03`); on the iPhone, books came 4 points lower than their
  placeholders (new with the Library menu; `3114a8c5`). On Android they passed at a phone's size.
- **The nine Android walks that stopped at the tablet's size pass there and at a phone's** (27 December, with slice 4): `recovery`,
  `seriesEnd`, `pending`, `defaults`, `outage`, `transfer`, `resume`, `catalog` and `reader`.
- **Decided by the owner on 27 December 2026 ("Yes, Library first"):** on a tablet, Back from Settings, Lists or Journal goes to the
  Library first; only from the Library does it leave the app. Built with slice 4, on a phone too, which left the app from there as well.
- **The review of everything since 0.54.0 on Android** (27 December 2026, two fresh Codex sessions, 22 findings, none a blocker).
  Nineteen are fixed in `main` (`f556b89b`); three concerned the covers that travel to a list's page and were fixed with slice 6. What was
  decided on the way, for the iPhone too, where only the lists' part is done (Select all, Remove and the count, 27 December): a series lies on the pile while there is an
  issue being read or one after the last finished; an earlier gap alone doesn't bring it back. Select all and Remove mean the books
  that are shown. The count says "24 of 48" as soon as anything is left out. Download names only what nobody has asked for yet. Only
  the issue you looked for is remembered over a rotation; the first one makes room for what was read since. A series' own cover
  stays until its issue's has loaded, but no issue's cover stands in for the next one.
- **The review of what came after it on Android** (night of 27 December 2026, two fresh Codex sessions over `911ae3ae..` slice 6 and the
  change of library: 20 findings, 10 important). In `main`: the second session's eleven (Lists, readers, Journal) and two of the first
  session's nine. The other seven (the pile that spreads: Back in the first moment, taps on covers that aren't there yet, a jump by
  letter, the cost of planning) are fixed too, see "The review of the covers that travel". What changed for the reader follows. **On the iPhone, Lists, the readers and the
  Journal have been compared with it and corrected** (27 December, [`IOS_PORT_PLAN.md`](../../IOS_PORT_PLAN.md#status)); the points about the Library and series are still open there.
  - **The Library closed when a book left the pile** while In progress stood behind it (new with slice 6, never on a device). The app
    test `LoopLibraryPileTest` found it, not the review.
  - Undo in a list puts back the entries as they were, with their dates and places, also books whose server is off
    (`ListBookChange.kt`). Before, it rebuilt them from the books it could find.
  - The next issue opened from a finish page gets a reader of its own. Before, the last one could save its page under the new book.
  - A comic on its last page stands at 99% until its reader says it is finished; a server's own 100% counts as before. The Journal
    counts a book as finished at that moment too, also when the page didn't change.
  - Reading on in a PDF after closing its finish page counts as reading time again.
  - A list flies out of its folder only while both show the same books, and right to left too. An empty list keeps its dark name.
  - Right-to-left series lie the same way on their details as in the grid.
- **A finished sync closed what you had opened meanwhile** (Android, old, found by the walk `compact` while the PC was busy, fixed on
  27 December 2026). "Sync now" in Settings and the first sync after signing in end by opening the Library. They did so wherever you
  were by then: an open series closed, and so did an open book, minutes later with a big library. Now only a reader who is still in
  Settings is taken there (`RemoteSourceConnectionForm.afterSync`). The iPhone has the same rule since the same day.
- **Every walk with the pretend server passes at the tablet's size on the merged code** (16, 27 December 2026), and at a phone's size
  `compact`, `catalog`, `recovery`, `pending`, `seriesEnd` and `reader`. A walk needs the app installed anew each time: the first-launch
  page doesn't come after an update or after emptying the app's data. The Library's own ones are repeated after its last fixes.
- **Seven classes of app tests still looked for the app of 0.53.0** (its search bar, its "view" buttons, its first launch) and were brought up to
  date in the same night. App tests that wait for work in the background need `junit4.v2.createComposeRule`: with the old rule a
  value set off the main thread is never seen, and the test waits for ever.
- **To make nicer, seen with a half-read list on the tablet:** its folder shows books 1 to 3, its page opens at book 12, so nothing
  flies and the folder is a bare coloured card for a third of a second. On a phone the first books are on the page and do fly.
  Proposal: the folder of a list being read shows the next books, like a Kavita stack does since slice 5.
- **A tap got lost after a hard throw to the top** (Android at a phone's size, seen and fixed on 27 December 2026): the list stood still
  but counted as moving for as long as the throw would have gone on, and Android takes the next touch for the one that stops it.
  A throw now ends at the top (`libraryFoldAtTop`); `LoopLibraryPileTest.aThrowThatReachedTheTopLeavesTheNextTapToTheBook` fails without it.
- **A series shows all its issues, however you got there** (Android, 27 December 2026). Before, the Library's filter went on inside:
  opened from In progress, a series showed only the issue being read, or "Nothing in progress". The code had no reason for it; only a
  series opened from a list was whole. Now the Library's view, filters and search wait outside (`LibraryFiltersAside.kt`, for
  every way in and out) and come back with Back, another library or a restart.
  - Filters and a search on the series' own page are for that visit: they count its issues, are never saved, and go when you leave.
    A change to Settings › Filter chips drops them too. The heading and Select all follow them; the pile and "Download 14" are always the whole series.
  - While Filters is open on behalf of a smart list, a series opened on the way has its own Filters, without that list's Save.
  - **Local and Grimmory have no page for a series,** there it is a filter. "See all" on a book's page added it to the filters
    already on, so In progress hid the rest of the series. It now replaces them and ends the search. They don't come back by
    themselves: one tap in the heading's menu does it.
  - **Back to the pile** was forgotten as soon as a series, a book or another tab had been open over In progress (since the pile's
    button exists): Back then left the app. The app now remembers it above its screens (`LibraryPileReturn`), see the next point.
  - **The iPhone does the same** since 27 December, "See all" for Local and Grimmory included (`LibraryFiltersAside.swift`).
- **Checked for 0.55.0 on Android** (27 December 2026, 09:20, `d0719e92`): all unit tests, detekt and lint; on the emulator the app tests of every changed screen at a
  phone's and a tablet's size, the app tests of the modules, and the walks with the pretend server. All 16 walks passed at the tablet's size before the last merge;
  `catalog`, `recovery`, `compact`, `grid` and `seriesEnd` again after it. Not checked: a real device, so neither speed nor how a swipe feels; TalkBack by ear.
- **The review of the covers that travel** (a fresh Codex session, 27 December 2026): seven findings about the Library's grid and the pile's button. All
  seven were real and are fixed on Android.
  - **Back from In progress** goes to the view the button was pressed in, not always to all books: its reading status, "On this
    device" and library come back, other filters stay as they are now. It is kept for each library, also through a search with Show all.
    Pressing the button again still goes to all books. Back works from the press on: before the grid is there it calls the opening off.
  - **Opening In progress far down** (tablet) left the grid blank for up to a second. It shows at once now, and so it does when none
    of the pile's books are in it, because of another filter.
  - **A cover that doesn't show yet** opened its book when touched. It takes a finger once it is half visible (`touchedOnceShown`).
  - **A letter on the rail, or the button back to the top,** ends the flight. The flight plans only for the rows a screen can hold.
  - **Found on the way, older than this:** Show all from In progress, scrolled down, left its covers standing under the results. The
    grid now moves before the new list is laid out (`rememberLibraryScrollRestore`).
  - **What the iPhone needs of it** (its code was read, nothing was run there):
    - **Built on 27 December, without a flight: the way back from In progress (3, 4).** The Library has no Back there, so the pile's button itself
      returns to the view it was pressed in: status, "On this device" and library as they were, the other filters as they are now. Android's
      button goes to all books because Back does this. A series, a book, a search, another tab or a restart doesn't lose it; picking In
      progress in the heading's menu forgets it (`LibraryPileReturn.swift`, kept in `LibraryRoute`).
    - **With the flight (`coverTravel`), not before:** In progress opened below its first row shows at once (1); a cover takes a tap, a long press and
      its menu only once it is half visible, while the list scrolls (2); the button calls off an opening that is still under way (5); a letter
      on the rail and the way to the top end the flight (6); plan only for the rows a screen can hold (9).
    - **Not needed, by its code:** the covers left standing after Show all. That came from the way Android's grid fades out what leaves it, and the
      iPhone's grid has no such fade. One look is enough: In progress, scrolled down, search, Show all.
- Small things seen on the way. **Fixed on Android (27 December 2026):** "All 1 read" for an unread book with Format filtered (a
  series now says how many are read only while all its books are in view); a genre, author, tag or language spelled with other
  capitals is one name, in the count and in the books it finds; Short and Very long together, and all four lengths, show their pick;
  Search no longer offers a tag, genre or author whose Filters section is hidden; and the progress of a server's first sync shows
  at once. The library was read while the sync was still saving the progress, book by book, and not again until the next start.
  **On the iPhone** all of them were there too, the first sync's gap as well, and are fixed since the same day.
- **Covers that weren't stored yet stayed blank after a cold start** within 15 minutes of the last sync. Fixed on Android on
  27 December: a cover on the screen asks a server nobody has talked to yet, once (`checkForScreen`); the start itself still asks no
  server. The iPhone had the same fault and has the same fix since slice 5 (`ec05f8b0`).
- **The clock went dark on a book's colour** when one coloured page gave way to another (Android): the leaving page switched it off for the
  new one. Fixed on 27 December, `StatusIconsOver`; the page that came last decides.
- The owner looked at the pictures of search and filters (Android) and of the Library menu (iPhone) on 26 December: "they look
  alright". Trying them on the devices is still open.
- Slice 2 was planned as one session for both platforms. It is split, because the iPhone's search needs `YabaiUI` at the same time:
  the Android session owns `core/ui-theme` and `core/ui-components`, the iPhone session owns `YabaiUI`.
- Today's scrolling was to be measured on the owner's devices before slice 3. Release 0.53.0 stays the version to measure against,
  so building can start; no version with the new Library is released before that comparison.
- The six small Android faults, all found by the iPhone reviews: the four of the
  [Library menu](../design/loop-system/motion/LIBRARY_BUILD.md#slice-1-on-iphone), the translation card that can cover the selected
  word, and a note that will not open and stops later pages from being saved. **All six are fixed** (26 December 2026).
- **The owner tried the new Library's movement on their iPhone** (27 December 2026, the test app "Fold trial", made-up covers). Header
  in the page or behind the list: "I don't see any different", so it goes behind the list, which never paused on the simulator. The
  sideways swipe: "don't feel satisfactory, feels like books are stuck". The numbers agree: the cover under the finger moves 1.33
  times the finger in the first half of a turn and 0.18 in the second, a throw turns one book however hard, and a touch stops a moving
  pile. Session `iphone-pile` builds two better swipes into the test app, the owner picks one, and both apps get it.
  Old, Deck and Throw were on their iPhone from 27 December, 01:47 (`3d3cbc58`). **They picked Throw** ("throw is good, let's use it").
  The iPhone gets it with slice 3, where Old, Deck and the test app's files go; Android as a piece of its own (session `android-throw`).
  **Android has it** (branch `claude/android-throw-15d190`, awaiting the owner's try on their own device): `AppCoverPileMotion.kt` and
  `AppCoverPileSwipe.kt` are new, the pile's public functions are unchanged. The unit tests hold the numbers of the Swift tests and
  tables printed by the Swift itself. Decided on the way: the direction is clear after Android's own 8 dp, not 10, so the list never takes
  a thumb's arc first; a tick is the one the Journal's rating has, which every Android version knows; a finger that lay still for 40 ms
  before it left has no speed (Android's rule; the iPhone waits 80); **a tap on a pile still on its way opens nothing**, or a throw stopped
  with a finger would open a book nobody chose. The iPhone does that last one too since its slice 3. Checked on
  the PC's phone: `LoopCoverPileTest` (5) and `LoopLibraryPileTest` (22); stills in `output/captures/loop-android-throw/`. Not checked: how
  it feels and how smooth it is on a real device, and Android's animation switch outside the unit tests.
- **Android is built and tested on the owner's Linux PC** since the same night (`CLAUDE.md`, "Which tests to run"). Tried there on `main`:
  all unit tests, detekt, lint, the app, `LoopLibraryPileTest` at a phone's size (22 of 22) and the `grid` walk.
- Left over from comics and PDF on Android, for whoever has the file open: the panel dims the page by 22% while the comic settings are
  open and Loop keeps it bright (an option in `core/ui-components`); on a phone with a camera cutout the readers' top bar sits 47 dp below
  the cutout, Loop's 47 includes it; a double page is paired with its neighbour in the strip until the reader has met it. The app tests to
  run before 0.55.0 because of it: `LoopRecoveryTest.tapsMirrorForRightToLeftBooks`, `LoopSourceFlowTest.adjustReadingPositionWithAccessibility`,
  `LoopReaderCompletionTest` (`pagePicker`, `comicPreferences`), the comic and PDF walks of `LoopInstalledReaderWalkthrough`,
  `LoopReaderReviewTest`, `LoopTransferRecovery`, `LoopOfflineServerTest.seriesCompletion`, and in `feature:reader-comics` `ComicPagesStateTest`,
  `ComicsReaderGestureModifierTest`, `ComicsReaderPageCountRetentionTest`, `ComicsReaderRestoreSmokeTest`, `PageCurlGestureTest`.
- Slice 4 on Android beside the prototype and the version before, with a recording of the slide:
  `output/captures/loop-library-tablet/Compare.html`. For the owner to judge there: in Paper the deep colour runs over the rail at the
  height of the status bar.
- Slice 3 on Android beside the version before and the prototype, with three recordings: `output/captures/loop-library-phone/Compare.html`
  (also in the orchestrator's worktree). The app tests to run before the version are named in its notes. Reviewed and merged on 27 December,
  00:30; the merged code is the tested one (2,399 unit tests, detekt, lint).
- Slice 2 on Android shows nothing by itself. Its pictures beside the prototype: `output/captures/loop-library-pile/Compare.html`.

The table below keeps the older step numbers, because the rest of this file uses them.

| Done | Step | What it covers |
|---|---|---|
| [x] | 1 · One design to follow | `CLAUDE.md`, `ROADMAP.md`, `ios/AGENTS.md` and the design system point at Loop. The Shelf plan is in `docs/archive/`. |
| [ ] | 2 · Shared look | Text weights and spacing, icons, rows, groups, panels and "Follow device", once for both apps. Everything below inherits it. **Built and tested on both, in `main` since 25 December, released in 0.53.0, awaiting the owner's review:** open `output/captures/loop-shared-2/Compare.html`. The [UX review](../design/loop-system/implementation/reviews/shared-look-ux-review.md) of 25 December found 25 things. 1–24 are fixed where they apply, and 25 was the Journal; its first table has the details. |
| [ ] | 3 · Screens | Journal, the rest of EPUB (3.5, 3.6), Settings and sources, Search and filters, Lists, then Comics and PDF. **Journal is built on Android and iPhone, in `main` since 25 December, released in 0.53.0, awaiting the owner's review:** open `output/captures/loop-journal/Compare.html`. **EPUB 3.5 and 3.6 are built on Android and iPhone, in `main` since 26 December, released in 0.53.0, awaiting the owner's review:** open `output/captures/loop-epub-35/Compare.html`. **Settings and sources are built on Android and iPhone, in `main` since 26 December, awaiting the owner's review;** the Codex review of the iPhone part is open. Open `output/captures/loop-settings/Compare.html`. **Search, filters and sort are built on Android**, in `main` since 26 December, **and on the iPhone**, awaiting the owner's review: open `output/captures/loop-search/Compare.html` and `output/captures/loop-search-ios/Compare.html`. |
| [ ] | 4 · Depth and motion | Across finished screens. Prototype in Loop first, then build what the owner picks. |
| [ ] | 5 · Final check | On the owner's tablet and iPhone. |

**Decisions**

- "Follow device" switches between Loop's Paper and Graphite. Wallpaper colours (Android 12 and later) are a separate theme that the reader picks.
- Sheets keep the approved plain dimming. The page behind a sheet steps back since 26 December 2026; it is not blurred.
- Until 29 December 2026 Loop's look won over `docs/design/system/`. Now the owner's dated decisions there come first, then the Android app, then the current prototype, then Loop 1.0 ([order](../design/README.md#where-to-look)).

**Known differences by screen** (found on an emulated tablet with 0.52.0, in the 14–20 December iPhone captures and in code; check each against the current build before fixing it)

- **Everywhere.** Done in step 2, awaiting the owner's review: text, icons, rows, groups, panels, Follow device, ⋯, the empty glass bar and the [fixes after the UX review](../design/loop-system/implementation/STATUS.md#fixes-after-the-ux-review). See the [results](../design/loop-system/implementation/STATUS.md#shared-look). Popup menus still have a blue-grey surface.
- **Journal.** Rebuilt on Android and iPhone on 25 December 2026, see the [results](../design/loop-system/implementation/STATUS.md#journal). Left for step 4: numbers that roll, bars and curves that grow in, panels that land one after another, and the iPhone's drifting light on Android.
- **Lists.** Rows, piles and the list page are close in layout. On the iPhone the title sat almost on the search field; fixed on 27 December 2026. Check the title face (Crimson), counts, the menu and the smart-rule editor. Done by the UX review: the New list page, picking books from search or another source, and rows that grow with larger text.
- **Settings and sources.** Fixed on 25 December 2026: the tablet's page titles, divider and spare space, raw connection errors, uneven text and hairline edges. Source rows keep a status dot that Loop doesn't have: it says at a glance which server is offline. Rebuilt on Android the same day (a server's page, its account, covers and reading defaults as pages, adding a source, progress sync), see the [results](../design/loop-system/implementation/STATUS.md#settings-and-sources). The iPhone still has the older pages and small centred titles; Loop puts a large title beside Back. For the shared bar: on a phone, Back stands 12 dp inside the page's edge on Settings and Lists pages.
- **Search, filters and sort.** Rebuilt on Android and iPhone on 26 December 2026, see the [results](../design/loop-system/implementation/STATUS.md#search-filters-and-sort): what was built and which differences are deliberate. Back closes the docked Filters pane now. Left: three small faults of the shared logic, and how Filters opens on a real iPhone.
- **Comics and PDF.** The comic reader's bars are dark in every theme since the UX review. Rebuilt on Android on 26 December 2026 with the EPUB reader's controls, see the [results](../design/loop-system/implementation/STATUS.md#comics-and-pdf): what was built, which differences are deliberate and what is left. The iPhone followed on 27 December.
- **Not drawn in Loop.** Journal's four extra panels and the per-book Reading log need a Loop mock before any code.

**Depth and motion to prototype (step 4)**

- The Library grid slides over the reading card, which shrinks to a small bar.
- The page behind a sheet steps back, and nested sheets stack. **Built on Android and iPhone on 26 December 2026** with search, filters and sort.
- A cover lifts off its shelf, opens into the reader and returns to the same place.
- Journal months behave as a deck of cards, and charts grow in.
- A list's cover pile fans out. A finished book drops onto its shelf.

Each needs a speed check on the real tablet and a Reduce Motion version.
The [depth and motion prototype](../design/loop-system/motion/index.html) is in its fourth version: two layers on every screen, a book that opens, and Kavita with its series, with build notes and a ranked list. The owner confirmed it on 26 December 2026; "The plan from here" says what is built when. Its Library has its own plan of [six slices](../design/loop-system/motion/LIBRARY_BUILD.md); slice 1 is in `main` for both, slice 2 for Android.

**Who works on what.** One session at a time owns the shared look (`core/ui-theme`, `core/ui-components`, `YabaiUI` and the type tokens). After step 2, at most two building sessions run together, each with one screen on both platforms, plus one that only edits the prototype. More than two builds at once overloads this Mac. Screen sessions do not edit shared files: they ask for the change here. State the expected usage to the owner before starting parallel sessions.

## Current progress

- **1.2 · Continue reading.** iOS, Android and Loop now keep the author 10 units below the title and the chapter at least 12 units below the author. The [spacing comparison](../design/loop-system/implementation/STATUS.md#continue-reading-spacing) includes a wrapped Cyrillic byline and scroll recordings. Physical device review remains open.
- **1.3 · iPhone shelf tabs.** The three-tab layout now reserves space for See all. The [shelf comparison](../design/loop-system/implementation/STATUS.md#iphone-shelf-tabs) covers five widths, larger text, tab switching and the full shelf. Review the change on an iPhone after installation.
- **Foundations and navigation.** Implemented the shared themes, phone dock and tablet rail. Keep the approved glass dock and hide-on-scroll behavior. Broader device and accessibility checks remain open.
- **Shared components.** The owner accepted the revised controls after reviewing build 18 on iPhone. The installer verified build 18 in place. Android was checked on emulators. The flatter Library toolbar buttons are acceptable for now. Keep the difference documented and use Loop’s reader-specific materials when reviewing EPUB.
- **Sheets.** Both platforms use the shared sheet presentation. The owner confirmed that Filter and Sort now look right on iPhone 16 Pro Max with build 23. Keep the [remaining device and accessibility checks](../design/loop-system/implementation/STATUS.md#sheet-stabilization) in the regression checklist.
- **Backgrounds and visual depth.** Commit `b0b404a5` adds shaded panels, reader tabs, shadows and edge highlights. The [comparison log](../design/loop-system/implementation/STATUS.md#backgrounds-and-visual-depth) covers 27 states and six motion sequences. All 88 Graphite samples along the Text panel on each platform matched Loop within one level per RGB channel.
- **Library.** The 1.1–1.4 follow-up landed in `57a69020` with grid tests in `03a052b0`. Open `output/captures/loop-library-15/Compare.html` for toolbar and tablet controls and `output/captures/loop-library-17/Compare.html` for motion, loading and retry. The latter covers opening and closing Details from the grid.
- **Book details.** Both platforms now have a [comparison with Loop](../design/loop-system/implementation/STATUS.md#book-details) for each of the 14 reference states. Review the pinned action, metadata, membership and series flows with the motion captures.
- **EPUB.** Recorded the 3.0 baseline. Both apps now support [full-height scrolling](../design/loop-system/implementation/STATUS.md#epub-continuous-reading), [tap-to-show controls and Contents](../design/loop-system/implementation/STATUS.md#epub-controls-and-contents), [pages and spreads](../design/loop-system/implementation/STATUS.md#epub-pages-and-spreads) and revised [typography and paper](../design/loop-system/implementation/STATUS.md#epub-typography-and-paper). Use the 3.3 gallery for page turns and the 3.4 gallery for the current reading settings.
- **Installed build.** The installer verified iPhone build 26 from `b0b404a5` after an in-place update. Build 25 (`4672a0fa`) is the comparison baseline and includes Library, Book details and EPUB through 3.4. See the [sheet history](../design/loop-system/implementation/STATUS.md#sheet-stabilization) for the dimming and motion fixes in earlier builds.

## What governs the work

- **Visual target.** The source that [docs/design/README.md](../design/README.md#where-to-look) names for the screen governs appearance and states: the current prototype for the frame, Library, Lists and Journal, and the first [Loop prototype](../design/loop-system/screens/Yabai.html?view=scroll&mode=graphite) with its component examples for the rest. Keep the approved glass dock behavior, the book-only Scroll view described in 3.1 and the dim-only sheet backdrop in 0.4. A difference that makes a screen clearer or easier to use needs no approval in advance (25 December 2026). Record the screen, state and reason.
- **Written rules.** Cross-check [Library](../design/system/project/components/LibraryHome/README.md), [dock](../design/system/project/components/AppTabBar/README.md) and component notes against Loop. Some notes were changed to describe the first native pass. Review those edits and correct conflicting guidance using the rendered reference and approved exceptions. Never adjust Loop or acceptance criteria solely to make the current build pass.
- **Scope.** Preserve library data, permissions, progress, downloads, sync, account state, source behavior, rendering engines, saved preferences and existing gestures. Keep fallback views available where practical. Review intentional behavior changes separately.
- **Tracking.** This plan sets the review order. The [older roadmap](../design/loop-system/implementation/ROADMAP.md) starts with Book details. Its step IDs below still point to the [192 reference states and native entry points](../design/loop-system/implementation/coverage.csv). Those states include errors and variations of the same screen. Record build-specific results in the [delivery log](../design/loop-system/implementation/STATUS.md).

## Delivery order

Rows reflect the current priority. A check records acceptance for the stated scope. Track remaining checks with the screen that owns them.

| Done | Phase | What to deliver | Earlier steps |
|---|---|---|---|
| [ ] | 0 · Foundations and navigation | Type, colour, spacing, surfaces, shared controls and motion needed for Library. Glass phone dock and stable tablet rail. | 0.1–0.2, 2.1 |
| [x] | 0.3 · Shared components | Revised on both platforms and accepted for the current scope. Keep the regression checklist below. | Cross-screen |
| [x] | **0.4 · Unified sheets and overlays** | Shared presentation implemented on both platforms. Reader controls and Contents remain in 3.2. | Cross-screen |
| [x] | **0.4.1 · Sheet stabilization** | Filter and Sort accepted on iPhone build 23. Android verified on emulators. Physical Android checks remain open. | Cross-screen |
| [ ] | **0.5 · Backgrounds and visual depth · under review** | Implemented and tested on both platforms. Review the device appearance and motion checks below. | Cross-screen |
| [ ] | **1 · Library · in progress** | Review the 1.1–1.7 captures. Verify resizing, assistive focus and motion on devices. | 2.1–2.3 |
| [ ] | **2 · Book details · under review** | Reversible cover transition, title hierarchy, primary action, download, membership, issues and adaptive sheets. Return to the same shelf position. | 1.1–1.3 |
| [ ] | 3 · EPUB reader · 3.2–3.6 under review | Review controls, Contents, page layouts, type and paper, notes, translation, finishing and recovery. | 6.1–6.3, 6.6 |
| [ ] | 4 · Comics and PDF | Page picker, zoom, direction, spreads, continuous comics, last position and format-specific recovery. | 6.4–6.6 |
| [ ] | 5 · Search, filters and sort · built, under review | Results, counts, active values, clear, dismiss, selection, saved filters, sort and empty states. | 2.3–2.5 |
| [ ] | 6 · Lists | Browse, manual order, smart rules, membership, import and failed edits. | 4.1–4.5 |
| [ ] | **7 · Journal · under review** | Aurora overview, periods, day and session detail, ratings, history and accessible charts. | 3.1–3.3 |
| [ ] | 8 · Settings, sources and downloads · under review | Appearance, accounts, import, sync, transfer queue, retries, offline access and Android-only updates. | 5.1–5.5, 7.1–7.3 |
| [ ] | 9 · Final review | Cross-screen consistency, remaining states, themes, performance, accessibility, device checks and regressions. Track release separately. | 8.1 |

## Parallel work

Start each screen with the same reference states. One person integrates the results and resolves differences before the next screen. Keep shared rules under one owner so two platform changes cannot silently redefine the same interaction.

| Owner | In parallel now | After baseline review |
|---|---|---|
| Design and shared behavior | Capture Loop, record measurements, align fixtures and define checks. | Review both builds side by side. Record decisions before updating written rules. |
| iOS | Check iPhone safe areas, scroll boundaries, related books and Dynamic Type. | Work in SwiftUI under `ios/`, using `YabaiUI` and the owning feature targets. |
| Android | Check the landscape tablet, system insets, font scaling and issue navigation. | Work in Compose using `core/ui-theme`, `core/ui-components` and the owning features. |

## Phase 0.4 · Unified sheets and overlays

[Loop Library](../design/loop-system/screens/Yabai.html?view=library&mode=graphite) · [Contents](../design/loop-system/screens/Yabai.html?view=chapters&mode=graphite) · [Book settings](../design/loop-system/screens/Yabai.html?view=text&mode=graphite) · [Shared sheet guide](../design/system/project/components/AppSideSheet/README.md)

**Implemented on both platforms.** [iOS surface](../../ios/YabaiKit/Sources/YabaiUI/AppSheetSurface.swift) · [Android presenter](../../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppSideSheet.kt) · [Results and remaining checks](../design/loop-system/implementation/STATUS.md#unified-sheets-and-overlays)

Open Phase-0.4/Compare.html beside the exported plan. Compare Book settings and Contents against Loop. Use Together to see the two current panels and Bottom edge to check the iPhone fix. For the latest Library motion checks, see [Phase 0.4.1](#phase-041--sheet-stabilization). The scope covers the sheet surface and its behavior. Typography controls and paper choices stay in 3.4.

**Decision on 20 December.** Build 20 fixed the sliding blur in Library but left a second backdrop animation after dismissal. Contents and book settings used separate frames, leaving a gap beneath settings on iPhone. Use one lightly dimmed background for a modal sheet. Target 22% darkening with no blur. Keep the original Loop renders in comparisons and label this agreed difference. Leave the dock and floating reader bars unchanged.

| Area | Acceptance check |
|---|---|
| Shared presentation | The platform kit owns the sheet surface, header, close target, motion, dismissal and safe areas. A screen supplies title, actions, content, sizing and preferred edge. Remove independent backdrop animations and feature-specific sheet frames. |
| Compact windows | Cover the full width and extend the opaque surface to the physical bottom edge. Round the top corners. Keep the grabber, last row and footer usable with home and system gestures. Let long content scroll and keep short menus fitted. |
| Wide windows | Adapt the same surface to a side panel. Use the leading side for Contents and the trailing side for settings. Keep the reading position unchanged, including when a panel closes. |
| Appearance | Use a raised surface and an outline that remain visible on OLED. Check both reader sheets over Black paper. Confirm the backdrop disappears with Close, an outside tap, a swipe or system Back. Avoid stacked dimming in a nested flow. |
| Reader | Compare Contents with Aa, switch tabs, open a nested font choice and go back. Verify the active chapter, persisted settings, progress, selection and the same visible passage on dismissal without changes. |
| Library and other sheets | Compare More, Downloads, filters and sorting. Preserve follow-up actions such as Browse Library. Check that hiding Continue reading, visiting Journal and returning keeps the grid fixed. Inspect other sheet callers for shared behavior. |
| Regression | Check keyboard clearance, larger text, focus restoration, reduced motion and high contrast. Keep permanent panels, alerts and system pickers separate. Record any unverified paths in the delivery log. |

## Phase 0.4.1 · Sheet stabilization

**Accepted for the reported iPhone issue on 20 December.** The installer verified build 23 on the paired iPhone 16 Pro Max. The owner confirmed that the dimming looks right when opening Filter and Sort directly above the grid. The earlier More → Sort check covered a different route. Keep both in the regression checks. [Results and remaining checks](../design/loop-system/implementation/STATUS.md#sheet-stabilization).

Build 21 and the follow-up review exposed transition and sizing problems in Phase 0.4. Keep one stationary 22% backdrop while a panel changes, including on OLED. Preserve the active book, scroll position and saved choices.

| Flow | Acceptance check |
|---|---|
| Library options and Details | Open Filter and Sort directly above the grid twice each. Verify the whole card darkens in the same frame and fully recovers on close. More → Sort and display keeps the Library at the same brightness. Opening and closing book details moves only the foreground. Check bright cover art and Reduce Motion. |
| Dragging | Fit empty Downloads. Follow the finger both ways, including past a collapsed stop, and allow one long pull to dismiss. Hand off a downward body drag only at the scroll boundary in Details, Journal, Comics and EPUB. |
| Reader layout | Keep the tabs still across all settings sections. At 720 × 320 and 800 × 360 dp allow every control and chapter to be reached. Respect the requested width and top trailing placement in wide windows. |
| Nested panels | Check Details → Add to list → New list, Fonts and the DeepL key prompt. Dim the page once. Restore the parent on Back. Reject dismissal during validation without leaving the dialog offset. |
| Interrupted transitions | Cancel a selection during dismissal. A later action must never replay it. Check Search, reversed drags and Journal removal confirmation. Only show the confirmation once the previous sheet is gone. |
| Delivery | Run platform tests, replay the Library and reader scenarios, inspect the motion recording and verify an in-place installation on the paired iPhone. Record the checks and remaining physical-device coverage. |

## Phase 0.5 · Backgrounds and visual depth

The simulator and emulator walkthroughs passed. Remaining checks include Paper, OLED and High Contrast on iPhone, the compact reader shadow on Android, and motion on physical devices. Keep this phase open until visual approval.

Use [Loop filters](../design/loop-system/screens/Yabai.html?view=filters&mode=graphite), [Sort](../design/loop-system/screens/Yabai.html?view=sort&mode=graphite), [Book details](../design/loop-system/screens/Yabai.html?view=book&mode=graphite) and [reading settings](../design/loop-system/screens/Yabai.html?view=text&mode=graphite). Open `output/captures/loop-depth-05/Compare.html` to see the original, revised and reference screens. [Verification notes](../design/loop-system/implementation/STATUS.md#backgrounds-and-visual-depth) distinguish the visual target from existing platform decisions.

| Area | Acceptance checks |
|---|---|
| Shared panels | In Graphite, a subtle 168° gradient fades to the canvas color by 46% along the slope. Look for an uninterrupted surface behind the title, content and lower safe area. The shadow follows the moving panel. Keep the 0.4.1 single dim layer. |
| Reading settings | The stationary tab strip has its own 167° gradient. Switch Text → Spacing → Page and close. Check both edges over Black paper. Verify the paper, passage and floating controls after dismissal. |
| Library and details | Open and dismiss Filter and Sort. Check the tablet rail, flat docked filters and floating Sort panel. Open a cover, scroll past About and close. The top light should stay with the sheet while its contents scroll. |
| Themes | Check the light Paper app theme as well as Graphite. Preserve clear edges on solid OLED and High Contrast surfaces. Keep the app canvas, cover-derived Library light and book paper independent. |

## Phase 2 · Book details

Compare the local Phase 1.7 baseline, revised app and Graphite prototype in `output/captures/loop-book-2/Compare.html`. Use the same state on both platforms. In Motion, step through the cover transition, the pinned reading action during scroll and the return to Library. Compare the list checkmark and dismissal in Add to list. See the [verification log](../design/loop-system/implementation/STATUS.md#book-details) for capture conditions.

| Review | Reference and acceptance checks |
|---|---|
| 2.1 · Layout and reading | [Details](../design/loop-system/screens/Yabai.html?view=book&mode=graphite) · [Long title](../design/loop-system/screens/Yabai.html?view=long) · [Missing cover](../design/loop-system/screens/Yabai.html?view=missing). Keep the cover upright and the primary action reachable. Check Start reading, Continue and Read again. Close to the same shelf position. |
| 2.2 · Actions and navigation | [About](../design/loop-system/screens/Yabai.html?view=about) · [Related title](../design/loop-system/screens/Yabai.html?view=related) · [Actions](../design/loop-system/screens/Yabai.html?view=quick) · [Removal](../design/loop-system/screens/Yabai.html?view=remove). Follow supported metadata links. Check Back within the stack, Close, offline actions and the original file after removing an import. |
| 2.3 · Lists and issues | [Membership](../design/loop-system/screens/Yabai.html?view=membership) · [Issue](../design/loop-system/screens/Yabai.html?view=comic) · [Series](../design/loop-system/screens/Yabai.html?view=series) · [Issues](../design/loop-system/screens/Yabai.html?view=issues). Reopen a changed list. Keep the partial download count, reading preferences and individual issue progress distinct. |

Keep Phase 2 open for visual approval and device checks, including interactive dismissal, large text, screen reader focus and restoration after rotation. Confirm durable changes against a test library.

## Phase 3 · EPUB reader

[Loop iPhone](../design/loop-system/screens/Yabai.html?view=scroll&size=0&os=iOS&mode=graphite) · [Loop Android landscape](../design/loop-system/screens/Yabai.html?view=scroll&size=2&os=Android&mode=graphite) · [iOS source](../../ios/YabaiKit/Sources/FeatureReaderEPUB) · [Android source](../../feature/reader-epub)

- [x] **3.0 · Capture the reader.** Use the same multi-chapter EPUB and saved passage on both apps. Record viewport, orientation, paper, font, margins and progress settings. Compare each app side by side with its matching Loop view at chapter start, mid-scroll, across a break, with controls visible and with Contents open. Record a short scroll in both directions. Document any different sample text in Loop.
- [x] **3.1 · Continuous reading.** Implemented and tested on both platforms. In [Scroll](../design/loop-system/screens/Yabai.html?view=scroll), text fills the viewport vertically. Chapter spacing moves with the text. Check the first and last readable lines, safe areas, hidden and visible progress, and passage stability across short and long chapters. Keep horizontal margins configurable. Preserve the existing paged layout.
- [ ] **3.2 · Controls and table of contents.** Implemented on both platforms, awaiting visual review. Compare [reading controls](../design/loop-system/screens/Yabai.html?view=chrome) and [Contents](../design/loop-system/screens/Yabai.html?view=chapters). Show and hide the bars without shifting the text. Verify the title, active chapter, slider and progress agree after a scroll, scrub, chapter jump, dismissal and reopen. Check nested entries and long titles.
- [ ] **3.3 · Pages and spreads.** Implemented on both platforms, awaiting [visual review](../design/loop-system/implementation/STATUS.md#epub-pages-and-spreads). Check [immersive pages](../design/loop-system/screens/Yabai.html?view=epub) and [layout](../design/loop-system/screens/Yabai.html?view=layout). Compare single pages and two-page spreads, reading direction, rotation and page turns. Keep the same passage when switching modes.
- [ ] **3.4 · Typography and paper.** Implemented on both platforms, awaiting [visual review](../design/loop-system/implementation/STATUS.md#epub-typography-and-paper). Compare [type](../design/loop-system/screens/Yabai.html?view=text), [fonts](../design/loop-system/screens/Yabai.html?view=fonts), [spacing](../design/loop-system/screens/Yabai.html?view=spacing) and [paper](../design/loop-system/screens/Yabai.html?view=paper). Test publisher styles, reflow, large type, persisted preferences and app theme changes.
- [ ] **3.5 · Selection, notes and translation.** Implemented on both platforms, awaiting [visual review](../design/loop-system/implementation/STATUS.md#epub-notes-translation-and-recovery). Check text selection, footnote return, sharing and translation, including cancellation and offline fallback. Saved highlights are a feature of their own (`READER_FEATURES_PLAN.md`).
- [ ] **3.6 · Progress and recovery.** Implemented on both platforms, awaiting the same review. Verify reopening at the saved passage, completion, next book, return to the originating shelf, missing files and retry. Preserve locators and sync behavior. Keep comics and PDF verification in Phase 4.

**Reading behavior agreed on 20 December.** In reflowable Scroll mode, leave only the book visible. A tap reveals the chapter, reading progress, settings and Contents. Another tap or a vertical drag dismisses the bars without reflowing the text. Leave Loop’s floating page number out of this mode, even when page numbers are enabled. The owner emphasized phone space. The same choice is applied to the tablet for review.

**The chapter in the progress, decided on 28 December.** The owner missed two things that went with the move to Loop in 0.52.0, on both apps and without a decision: "there are no more chapters mark on progress bar, i don't see how many pages left in the chapter". And: "if something is missing from loop - we should add it for iOS too". Loop lacked both; its mockup has them now.
- **Ticks where chapters start** on the EPUB slider: 1.5 wide, 10 high, under the knob; the action colour behind it, the ink at 0.4 ahead of it. A chapter less than 5 from the last tick or from an end gets none, so a book with very many chapters doesn't become a band. Comics and PDF have no ticks.
- **"225 / 684 · 6 left in chapter"** under a page, "End of chapter" on its last one. The book's rest ("· 459 left") stands in while the chapter's isn't known. Scroll stays clean, as agreed on 20 December.
- On a two-page spread the chapter is counted in spreads, as it was before Loop, while the numbers beside it are pages. Android counts the same way.
- Lost in the same change and not decided yet: how far a chapter is read and the checks in Contents, and the chapter's name above the page.

**Controls and Contents.** Review the floating bars, the iPhone bottom sheet and the landscape tablet side panel. Dragging previews the destination. Releasing moves the book. Yabai uses the actual EPUB position, so Chapter 5 begins at 40% in the test book. Loop shows 50% from the chapter number. Review this difference alongside [the walkthrough results](../design/loop-system/implementation/STATUS.md#epub-controls-and-contents).

**Before and after.** The iPhone 17 [continuous controller](../../ios/YabaiKit/Sources/FeatureReaderEPUB/EpubContinuousController+Readium.swift) now scrolls over 874 pt instead of 698 pt. The landscape tablet [navigator](../../feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/ReadiumEpubNavigatorHost.kt) uses 800 dp instead of 688 dp and shows adjacent documents together. In 3.0 a short Android chapter stopped at the bottom of its document. Paged and fixed-layout books keep their existing frame. The reference and captures use the same Glass Meridian excerpts with different native font metrics.

## Phase 0.3 · Shared components

### Fidelity pass

The [first implementation log](../design/loop-system/implementation/STATUS.md#20-december-2026--phase-03--shared-components) records what shipped in the local build. The owner accepted the revision on 20 December. Preserve the first comparison gallery as the before state. The steps below document how to repeat the comparison.

Use the [revision log](../design/loop-system/implementation/STATUS.md#phase-03-fidelity-review) for the latest evidence. Verify generated sources with `node docs/design/loop-system/implementation/native-glyphs.cjs --check` and `node docs/design/loop-system/implementation/native-palettes.cjs ios`. The prototype supplies the paths and colours. Keep its rendering independent of the apps.

1. **Capture and measure.** Start with Downloads and cover marks. For each state, record the Loop view, platform, viewport, density, theme, text scale, sample data and screenshot. Extract icon paths, stroke widths, control bounds, insets, gaps, corner radii, material, colours, type metrics and motion from the rendered example and its source. Flag conflicts between CSS and the visible result.
2. **Implement shared controls.** Use one reference for SwiftUI and Compose. Extend or replace existing primitives where they diverge. Keep native accessibility, larger touch targets, user data and actions intact. Separate the visible control from its hit area. If a necessary state is absent from Loop, show the proposed treatment and obtain approval before implementing it.
3. **Review one component at a time.** Compare Loop, iPhone and Android at the same logical scale with matching artwork, content and state. Include enlarged crops and the uncropped screens. Check both the isolated primitive and its production use. Document any test-only layout or override. Track visual acceptance separately from build, interaction and accessibility tests.
4. **Revisit Library in Phase 1.** Check the revised primitives in 1.1–1.4. Recheck the frame, Continue reading, shelf strip, See all and grid across all densities on iPhone, Android phone and landscape tablet. Compare Loop, before and after. Resolve discrepancies or record approved exceptions before resuming the toolbar and tablet phases.

| First-pass discrepancy | What to verify on both platforms |
|---|---|
| Icons and toolbar surfaces | Match Loop's path geometry, stroke, weight, glyph size, backdrop and spacing. Replace mismatched system glyphs, including Auto, Single and Spread. Check shelf and pane directions, Search, More, Close and Back. |
| Downloads | Compare idle, active, unknown progress, failed and mixed queues. The rendered mast hides the declared ring across the 11 palettes. The revised toolbar keeps a stable glyph. Check transfer semantics and the queue separately. |
| Cover marks and progress | Match position, priority, contrast and selection outline. Loop uses one leading mark for issue count, download or completed score. Review extra finished checks, secondary badges, the Details affordance, Tiny collisions and reading versus transfer progress. |
| Buttons, typography and spacing | Check font family, size, weight, tracking, baseline, line height, action height, alignment and gaps. Compare primary, tonal, secondary, destructive, disabled, busy and pressed states, including the sheet footer. |
| Choices and switches | Match the underlined tab, segmented selection fill and edge, illustrated choices, selection circles, switch track, thumb and checkmark. Inspect native defaults and large text. |
| Filters and sort | Compare the grouped control, icons, separator, active counts, chips and checks. Check each action independently and inspect narrow Android search while scrolled. |
| Fields and feedback | Compare name, description and search fields, placeholder and focus styling, validation, Clear, loading, errors, notices and retry. |
| Menus, sheets and tablet layout | Compare the phone sheet and tablet panel with Library options. Apply the 0.4 backdrop decision. Check headers, rows, dismissal, focus and replacement of the reading pane during tablet filtering. Track full filter editing in phase 5. |

### Component regression checklist

Use these checks when changing a component or reviewing its host screen. Unchecked cases remain available for follow-up after the accepted 0.3 revision.

Use the [Loop component examples](../design/loop-system/components/specimens.js) and the [Library](../design/loop-system/screens/Yabai.html?view=library&mode=graphite). Put reusable SwiftUI controls in `YabaiUI` and Compose controls in `core/ui-components`. Keep transfer state, permissions and book data in the owning features. Use native test fixtures to show states that are hard to catch live. Label any state missing from Loop.

- [ ] **Icons and buttons.** Compare shelf visibility, Search, Downloads, More, Close and Back. Check glyph size, stroke, surface, touch target and accessible name. Include idle, active and failed transfers.
- [ ] **Covers and progress.** Check downloaded, downloading, finished with and without a rating, selected and unselected. Test competing marks, Details, busy artwork and Tiny covers. Distinguish reading progress from transfer progress.
- [ ] **Actions and feedback.** Compare primary, secondary, tonal, destructive, disabled and busy actions. Check progress, loading placeholders, notices, errors and retry behavior on their owning screens.
- [ ] **Choices.** Distinguish view tabs, single-choice segments, filter chips, counts, multi-select checks and switches. Check selection by touch and accessibility action.
- [ ] **Inputs.** Compare a single line, description and search. Check placeholder, focused, filled, clear, disabled, error, multiline and keyboard behavior.
- [ ] **Containers and navigation.** Check menu rows, sheet headers and footers, dialogs, dock, tablet rail and dismissal in context. Keep the approved dock behavior from 0.2.

Review the controls first and then check the same code in its real screen. Record which controls were reused, changed or deferred. A sample alone cannot close a screen or establish visual acceptance.

## First review · Library

**In progress.** Both platforms already implement 1.1–1.4. The checkboxes track visual review. Start with the current Library and Loop side by side.

[Loop iPhone](../design/loop-system/screens/Yabai.html?view=library&size=0&os=iOS&mode=graphite) · [Loop Android landscape](../design/loop-system/screens/Yabai.html?view=library&size=2&os=Android&mode=graphite) · [Earlier native comparisons](../design/loop-system/implementation/native/acceptance/index.html#library)

- [ ] **1.1 Frame.** Match gutters, safe areas, scroll position, toolbar and navigation. Check the first and last rows with the dock expanded and hidden.
- [ ] **1.2 Continue reading.** Open `output/captures/loop-card-12/Compare.html` locally. Check the gaps around the author after scrolling away and returning. Compare cover scale, ambient colour, title, author, progress and time remaining. Try neutral art, missing art, long names and large type.
- [ ] **1.3 Shelves.** Open `output/captures/loop-shelves-13/Compare.html` locally. Verify that In progress, Up next and Finished show their full counts, the rounded end stays visible and See all opens the selected shelf. Check larger text, single-book cases and independent scroll positions.
- [ ] **1.4 Grid.** Compare cover proportions, type hierarchy, metadata, progress, badges and actions at each density. Verify large text and long translated titles.
- [ ] **1.5 Toolbar.** Check source switching, shelf visibility, menus, search, filters, sort and selection entry points. Full results and editing flows belong to phase 5.
- [ ] **1.6 Tablet.** Verify reading pane and grid alignment, rail, docked filters, rotation and the transition to stacked content.
- [ ] **1.7 Motion and states.** Review [scroll, cover opening and return, loading, empty, offline and error recovery](../design/loop-system/implementation/STATUS.md#library-motion-and-recovery). Check reduced motion and focus restoration with VoiceOver and TalkBack on devices.

### Before Phase 0 · findings from the initial review

**Phone dock.** Use a floating Liquid Glass dock. Hide it fully as the reader moves down the list and reveal it when scrolling up or returning to the top. Content should flow beneath the glass without jumping. Keep navigation accessible with reduced motion, reduced transparency and high contrast. Keep the wide tablet rail.

- **Loop.** Change the phone `nav` in `screens/base/app.js` and `styles.css`, keeping routing in `screens/flows/shell.js`. The prototype’s `.dock` is the tablet filter panel. Rebuild through `build.cjs` and compare the expanded, hidden and returning states.
- **iOS.** [AppTabBar.swift](../../ios/YabaiKit/Sources/YabaiUI/AppTabBar.swift) already uses system glass tabs. Scrolling down currently leaves Library and Search visible. Preserve Search, tab reselection and accessibility fallbacks when adding full hiding. Update [the current minimized-bar test](../../ios/YabaiUITests/LoopAccessibilityTests.swift) to check visibility, upward return and the last row.
- **Android.** Reuse [SourceNavigationDock.kt](../../feature/navigation/src/main/java/com/example/unifiedreader/feature/navigation/SourceNavigationDock.kt) and the existing glass treatment. Coordinate scroll with the visibility rules in `UnifiedReaderScaffold.kt` and measured insets in `LibraryViewport.kt`. Exercise keyboard, selection, editing and tab return on a phone.

**iPhone Library.** The saved Local example has three books and a Small grid. Loop shows 36 Grimmory books with a two-column grid. Compare like for like before changing defaults. Check whether the title needs the full width above More in [LibraryCoverActionCard.swift](../../ios/YabaiKit/Sources/FeatureLibrary/LibraryCoverActionCard.swift). “Harbour Lights” is already truncated at standard size. Review the stacked reading card at large type. Preserve the deliberate choice to keep the current book in shelf order and the separate Filters and Sort controls.

**Android tablet Library.** The saved 12-book example uses generated jackets and shows three columns. Loop shows four with full artwork. Compare the same logical width and density. Check the cost of the separate toolbar row, the reading pane width, clipped shelf titles and space for author and progress in [the grid](../../feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryGridCoverCard.kt). Preserve the newer search and shelf controls, independent pane scrolling, saved cover sizes and scroll anchor through resize and filtering.

Existing local evidence is in `output/library-controls-review/native/index.html` in the original working tree. These files are untracked. Record fresh captures with the build identifier before relying on them for acceptance.

### Filter case to carry forward

- [Filters](../design/loop-system/screens/Yabai.html?view=filters) currently keep Fantasy after either Escape or Show 8 books. The latter can hide the chip under the toolbar. Agree on dismiss behavior before changing it. Verify that active filters remain discoverable and removable.

## Review checklist for every screen

1. Save Loop, native before and native after side by side for each device. Record the OS, build, local edits, viewport, fixture, theme, density and text scale. List any remaining differences explicitly.
2. Inventory the screen’s controls against 0.3. Reuse shared components, compare any new variants side by side and document platform exceptions. Check layout, type, colour, placement and interaction. Record short clips for motion, gestures, dismissal and returning to the same position.
3. Exercise normal, empty, long text, loading, offline and recovery states where applicable. Check Graphite, Paper, High Contrast, large text, screen reader focus, reduced motion and rotation. Recheck all palettes after shared changes.
4. Run the affected Android module tests, UI checks, architecture checks and debug build. Run `ios/scripts/kit-test.sh`, the affected app scheme and simulator UI tests. Separate simulator results from physical-device checks. Verify performance and data preservation.
5. Record what passed, what remains unverified and the next action. Review both platforms together and get visual approval before marking the screen complete.

| Screen | Loop target | iOS before / after | Android before / after | Review | Next action |
|---|---|---|---|---|---|
| Shared components | [Examples](../design/loop-system/components/specimens.js) | Simulator gallery and iPhone build 18 | Compose emulator gallery | 0.3 accepted | Carry remaining checks into the relevant screens. |
| Unified sheets | [Book settings](../design/loop-system/screens/Yabai.html?view=text) · [Contents](../design/loop-system/screens/Yabai.html?view=chapters) | iPhone · bottom edge | Tablet · adaptive sides and compact phone | 0.4.1 · iPhone fix accepted | Check physical Android motion and predictive Back. |
| Backgrounds and visual depth | [Graphite](../design/loop-system/screens/Yabai.html?view=text&mode=graphite&paper=Black) | iPhone 17 simulator · 12 states | Landscape tablet · 15 states | 0.5 under review | Check phone themes and shadows, then verify the fixed header while scrolling Book details. |
| EPUB reader | [Text](../design/loop-system/screens/Yabai.html?view=text) · [Page colors](../design/loop-system/screens/Yabai.html?view=paper) | iPhone 17 · bottom sheet | Android tablet · trailing panel | 3.2–3.4 under review | Check controls, Contents, turns, reflow and the same choices after reopening. |
| Library | [Loop Library](../design/loop-system/screens/Yabai.html?view=library) | iPhone 16 Pro Max · Large | Landscape tablet · Large | Phase 1 active | Review controls, motion and recovery. Check rotation, text scaling and screen readers. |
| Book details | [Loop book](../design/loop-system/screens/Yabai.html?view=book&mode=graphite) | iPhone 16 Pro Max · full sheet | Landscape tablet · trailing panel | Phase 2 under review | Compare all 14 states, open and close, scrolling and membership. |
