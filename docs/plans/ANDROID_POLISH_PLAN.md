# Android polish after 0.55.0

Started on 27 December 2026. The owner tried 0.55.0 on their tablet: "I like most of it, but some elements are weird and I
want to work on them". This plan holds those elements: what is weird, why, what was decided, and where each one stands.

**How it runs.** Design first, with the owner, then code only for what they chose. Each element is looked at in the running
app (PC emulator, tablet and phone size), then shown in a clickable mockup in `docs/design/loop-system/polish/`: the app as it
is beside two or three clearly different versions, real covers, Graphite and Paper, tablet first, with movement that also plays
slowly. The owner chooses. Good design and UX come before a match with Loop. Only the owner accepts a screen.
What was chosen here is the current look: `docs/design/README.md` is its entry page, and each decision is also written into
`docs/design/system/` and drawn in the current prototype, `docs/design/loop-system/motion/index.html` (since 29 December 2026).

**Work split on 27 December.** This session: all Android code, this file, the polish mockups, both PC emulators. The iPhone's orchestrator
(`local_98e2f20b`): `ios/`, `IOS_PORT_PLAN.md`, `LOOP_NATIVE_PLAN.md`. Shared: `docs/design/system/` and local `main`. Until
`claude/iphone-review-1` and `-2` are merged, `LibraryHome/README.md`, `tools/gen_screens.py` and `motion/LIBRARY_BUILD.md` are
not touched here; the other orchestrator is told before `tokens.json` changes. What is decided and built on Android goes to them
as a short note with the commit and the values. (The branches merged, see “Build order”. The iPhone session closed on 28 December.)

## Where this stands

**28 December 2026. All three rounds are in `main`.** Rounds 1 and 2 shipped in 0.56.0 and 0.57.0.
The owner resumed polish after 0.59.0. Round 3, six things from the tablet, shipped in **0.60.0 (versionCode 67)**.
The check passed (see “Before 0.60.0” below).

- Next the owner tries the pane, a list at Rail, the Journal and the EPUB count on the tablet. Keep or drop each
  of the three movements. The gap, portrait layout, remaining title bars and EPUB chapter details still need their word.
- Lists reach Rail. Full still needs work in `AppSheetHost`. The two-column Journal deck needs a mockup.
- Of the six loading faults, three shipped as fixes in 0.58.0. See the [Android review](ANDROID_REVIEW_PLAN.md)
  for the other three (P19, V2, E10).

**First look, 27 December 2026.** Points 1 and 2 on the PC's emulator with 0.55.0 and a pretend Kavita,
tablet in Paper and Graphite and at phone size. Pictures in `docs/design/loop-system/polish/seen/`.
[group1-frame.html](../design/loop-system/polish/group1-frame.html) shows that build beside A, B and C.
The choices and builds follow in order.

**The mockups** are built by `python3 docs/design/loop-system/polish/build.py` from `polish/src/`: one file each, with Loop's
covers and fonts written into it, because the app's preview pane loads nothing that lies beside a page. The built pages are not in git:
run the script once in a new checkout, then the links below open.

## The list

| # | Element | Where | Status |
|---|---|---|---|
| 1 | The status bar (clock, battery) | Tablet | Decided: A, with your book as ground. Done, see piece 1 |
| 2 | The rail (Library, Lists, Journal, Settings) | Tablet | Decided: A, with your book as ground. Done, see piece 1 |
| 3 | The pile on the page of a series and on a filtered Library | Tablet and phone | Decided: the sheet alone; on the phone Read is a pill over the dock. Done, see piece 2 |
| 4 | Smaller faults: broken transitions and others | Tablet, then phone | F1–F10; see the table |

### 1 · The status bar

- **The owner:** "it looks at odds and weird with everything else in the app."
- **What 0.55.0 did** (first reading of the code): on the tablet the book's deep colour runs along the whole top
  edge at the height of the status bar, over the rail and over the list, and both start below it. It was done because Android
  gives clock and battery one ink for the whole window (`LocalRailStatusGround` in `AppNavigationRail.kt`, `StatusIcons.kt`;
  decision 4 in `LIBRARY_BUILD.md`, which already said the owner has to see it in Paper).
- **Seen on the emulator:** only the Library, a series and a list's page have the band; Lists, Journal and Settings have a plain
  paper bar with a dark clock. In Paper the band is a coloured stripe over a cream rail and a cream list. In Graphite it is still
  there, blue-grey over black. On a phone there is no fault: the colour simply lies under the clock.
- **What is wrong:** the band belongs to no layer. It is there for the clock's sake, and it shows.
- **Decided:** A (done, see "Group 1" and piece 1).

### 2 · The rail

- **The owner:** everything else is redesigned and slides; the rail "is straight from the old design".
- **What 0.55.0 did:** `AppNavigationRail` in `core:ui-components`, 88 dp, on the screen's flat background with a faint
  light along its edge, icon over label, a pill behind the chosen one. It predates the two layers: it takes no part in the
  deep colour, in the list that slides, or in any movement.
- **Seen on the emulator:** the rail is a paper column between the screen's edge and the colour, so the Library reads paper,
  colour, paper. With the list slid over, a dark strip 108 wide stands between two cream fields. The chosen place is a small bar
  at the edge and orange ink, which nothing else in the app uses. Sources (Kavita, Local, Add) and screens (Lists, Journal,
  Settings) share the column; the phone keeps sources in the heading and has a glass dock for the screens.
- **What is wrong:** it cuts the back layer off from the edge of the screen, and it never moves.
- **Decided:** A (done, see "Group 1" and piece 1).

### 3 · The pile on a series and on a filter

- **The owner:** the pile that turns is good on the main page, to resume a book quickly. "Why would I need it when I open a
  series?" Not sure it is good UX there, or on a filter.
- **What 0.55.0 did:** since slice 5 the page of a series is the Library's own screen with another pile, its issues with the
  next one in front. Local and Grimmory have no page for a series; there a series is a filter, so the pile shows with it.
- **First impression:** agreed. On the Library the pile answers "what was I reading?", a choice between books. In a series
  there is one sensible answer, the next issue, and the issues are already the list beside it. The pile says the same thing
  twice and costs a third of the tablet.
- **Decided by the owner (27 December 2026):** "Drop the pile whenever the Library is filtered or searched, and on a series."
  So the pile stays only on the unfiltered Library. What takes its place, including in In progress, was decided
  next (done, see “Group 2”).

### 4 · Smaller faults

Collected while 1 to 3 are looked at on the emulator, with whatever the owner notes on the tablet. Each gets a line: where, what
happens, what should happen.

- **"Your library is here", after a first sync (tablet, Paper):** the clock and the battery are white on the cream page, so they
  are gone. They should be dark. Picture: `polish/seen/t-first-sync-paper.jpg`.

**The walk of 27 December 2026:** the tablet emulator, Paper, the pretend Kavita, every animation at a tenth of its speed, a
picture about every tenth of a real second. The frames of four of them are in `polish/seen/walk/`. Not walked: the phone, an
EPUB (the pretend server has comics only), a list's folder, the pile that spreads (one book in progress is no pile).

| # | Where | What happens | What should happen | Status |
|---|---|---|---|---|
| F1 | "Your library is here" | Clock and battery white on cream | Dark | See piece 1 and the clock fix in round 2 |
| F2 | A comic opens out of its cover (`book-opens.html`) | Half way, a small cover with the title shows through the first page while the reader's bars fade in. A comic's first page is its cover, so the film goes cover, title leaf, the same cover. The strip of pages is empty for about half a second | No title leaf for a comic: the cover grows into the first page. Bars after the film | Waits for keep or drop of the movement |
| F3 | A series opens and closes | The whole page fades through a grey wash; the stack that was tapped does nothing | Falls away with group 2: the sheet slides over the pane | Rebuilt with group 2 |
| F4 | Selecting books (`selection.html`) | The bar with "Add to list" is centred on the window, so it lies across the pane's edge, half on the dimmed pile | Centred on the list | Done, see piece 4 |
| F5 | The front book's ⋯ opens its details (`cover-to-details.html`) | The cover flies from the pane across the whole grid, over the other covers, to the panel on the right, about 800 dp | The owner judges it on the tablet; a shorter way would be a cover that grows in the panel | Waits for keep or drop of the movement |
| F6 | Filters open in the pane's place (`filters-open.html`) | The panel fades in over the pile while the pile's words are still readable, and comes from under the rail with its heading cut | One movement, nothing readable through anything | Done, see piece 3 |
| F7 | Changing place on the rail | The whole page fades through paper, pane and band too | Falls away with A: the colour stays and only the sheet changes | Rebuilt with group 1 |
| F8 | Phone, selecting a book after Filters, a series pick, Clear all and Back | "1 selected" is drawn over the current book's title (`LibraryFoldState.kt`, `LibraryFoldBar.kt`); 0.55.0 does it too | The title gives way | Done, see piece 2 |
| F9 | Tablet, "Saved to Lists" | The message is centred on the window and crosses the pane's edge (`UnifiedReaderScaffold.kt`) | Centred on the list | Done, see piece 2 |
| F10 | A new smart list closed with a tap beside its sheet | The Library is left without its heading menu, on the phone too | The menu comes back | Done, see piece 2 |

The Filters session found F8 to F10 (done, see piece 2).

**Filters come from the right** (the owner, 27 December 2026: "A side sheet from the right edge, like a book's details"). They
stood where the pane is, and the pane goes away as soon as a filter is picked. On the tablet they are an `AppSideSheet` now, and
F6 goes with the old panel.

## Group 1 · the status bar and the rail

One mockup for both, because the band exists only where the rail and the colour disagree about the top edge.

| Version | The idea | The status bar | The rail |
|---|---|---|---|
| Now | | A band of the book's colour over rail and list | Paper column, sources and screens |
| A · One back layer | The colour starts at the screen's edge; the list is the only sheet | White on the back layer, on every screen | Lies on the colour, white; a glass mark glides to the chosen place. Lists, Journal and Settings get a calm deep ground and become sheets too |
| B · The dock | The phone's dock, upright | White on the colour in the Library, dark on paper elsewhere | Gone. Four places in a glass capsule; sources move into the heading, as on the phone |
| C · Paper frame | The colour becomes a rounded card | Dark on paper everywhere, no band | Stays paper, with a soft mark behind the chosen icon |

A switch on the page hides Android's bar and puts a clock into the rail or the dock, for every version.

**Recommended: A.** It answers both points with the one idea the redesign already has, two layers, and it is what the phone
does. The band stops being a stripe, because it is the back layer showing above the sheet. The rail keeps its reach and its
labels. What it costs: in Paper the rail is dark on every screen, the other screens need a ground colour (the mockup's are a
proposal), and `tokens.json` gets new values, so the iPhone's orchestrator is told first. Worth taking from B whatever is chosen:
sources in the heading, so the rail holds four places like the phone's dock. Not recommended: hiding Android's bar. It takes the
battery and the notifications away to solve what A solves anyway.

**The owner's choice (27 December 2026): A, one back layer.** "Rail on the colour, list as the only sheet." The sources stay in
the rail; the owner did not take the four places. Android's bar stays.

**The details of A,** shown in [group1-a.html](../design/loop-system/polish/group1-a.html):

| Detail | Choices | Recommended |
|---|---|---|
| The ground behind Lists, Journal and Settings | Calm (one deep neutral) · Each its own (Journal indigo, Lists brown) · Your book (the colour of the book in front, everywhere) | Your book |
| The mark of the chosen place | Glass (a lozenge that glides) · Ink (no shape: full white and a dot) | Glass |
| Labels under the icons | Shown · Icons only | Shown |
| The sheet's corner | Top only · Top and bottom, with the colour showing below | Top only |

**The owner's choice (27 December 2026): as recommended.** The ground behind every screen is the colour of the book in front
("Your book"), the mark is the glass lozenge that glides, labels are shown, and the sheet is round at the top only.

## Group 2 · where the pile goes away

The mockup is [group2-pile.html](../design/loop-system/polish/group2-pile.html), drawn in the frame of A: a series, a search, a
filter and In progress, today beside three versions. Looked at as it is in the emulator pictures of 27 December (slices 4 and 5):
a series turns a pile of its own issues, search results stand beside a pile they have nothing to do with, and In progress shows
the same books in the pile and in the grid.

| Version | A series | Search, filter, In progress |
|---|---|---|
| Now | A pile of its issues that turns | The Library's pile stays beside the results |
| 1 · The sheet alone | The issues at full width; Read in the heading, the next issue marked | Full width, nothing else |
| 2 · One cover, standing still | A narrower pane (340) with the next issue alone, the line of issues and Read; nothing turns | The list slides over to the strip (108): the book in front stays one tap away |
| 3 · A line on top | A band of colour above the sheet with cover, line of issues and Read | A slim line above the sheet to go on reading |

**Recommended: 2.** On a series the big Read stays under the left thumb and the cover that was tapped has a place to land, but
nothing turns and the pane is narrower. For search, filters and In progress it uses the slide the app already has, so there is
little new to build, and it comes back by itself when the filter is cleared. Version 1 is the literal answer to "why would I
need it"; its Read is a small button far from the thumbs. Version 3 costs height, which a landscape tablet has least of. The
versions can be mixed: the series of one with the rest of another.

**The owner's choice (27 December 2026): 1, the sheet alone.** "Full-width sheet everywhere; Read sits in the series heading."
The recommendation was 2; the owner took the plainer one. So on the tablet the pile and its pane show only on the unfiltered
Library. On a series, a search, a filter and In progress the sheet covers the pane, and only the rail and the top edge keep the
colour. A series has Read in its heading and marks the next issue in the grid. (Tablet heading changed again, see round 3, item 3.)

**The phone** follows in [group2-phone.html](../design/loop-system/polish/group2-phone.html): the sheet covers the fold, and the
question was where to put Read (done, see P2 below).

| Version | Where Read is |
|---|---|
| Now | In the fold, under a pile of issues that turns |
| P1 · A row under the heading | A full-width button between the heading and Filter; it scrolls away with the list |
| P2 · Above the dock | A pill that floats over the dock and stays while you scroll |

**Recommended: P2.** It is always under the thumb, also far down in a long series, and it says which issue. P1 is gone after
one swipe.

**The owner's choice (27 December 2026): P2.** "A pill over the dock that stays while you scroll." Search, filters and In
progress on the phone have nothing to choose: the sheet covers the fold.

## Build order

The original order (done, see 0.56.0 below). Each piece: the design system first (`docs/design/system/`), then the code, the unit tests of the changed
modules, one look at the running screen beside its mockup, and the owner sees it before it is merged.

| Piece | What | Where mostly | Depends on |
|---|---|---|---|
| 1 · The frame | A: the rail on the colour of the book in front, every screen a sheet with a round top corner, white clock, the glass mark that glides. The band and `LocalRailStatusGround` go. F1 and F7 with it | `core:ui-components` (`AppNavigationRail`), `feature:navigation`, the top-level screens in `app`, `LibraryLending.kt` | The iPhone's orchestrator knows about the new tokens |
| 2 · The pile only on the Library | Tablet: on a series, a search, a filter and In progress the sheet covers the pane. A series has Read in its heading and marks the next issue. Phone: the sheet covers the fold, Read is a pill over the dock. F3 with it | `feature:library` (`LibrarySeriesPile.kt`, `LibrarySlide.kt`, `ParallelLibraryBody.kt`, the phone's fold) | Piece 1, because both change what the Library lends the rail |
| 3 · Filters from the right | The tablet's Filters as an `AppSideSheet`; the docked panel goes. F6 with it | `feature:library` (the Filters files) | Piece 2 |
| 4 · The selection bar | F4: centred on the list | `feature:library` | None; can ride with 3 |

**Both reported on 27 December 2026 (see “Built and merged” below). Started** by the owner's word ("commit and start separate opus agents to build it"): piece 1 in session
`polish-frame` (branch `claude/android-polish-frame…`) and pieces 3 and 4 together in session `polish-filters`
(`claude/android-polish-filters…`), both on Opus, both cut from this plan's branch at `890a7cac`. They write different files.
Piece 2 followed the frame. Neither session edits this file; the orchestrator writes their results here.
The frozen files (`LibraryHome/README.md`, `tools/gen_screens.py`, `motion/LIBRARY_BUILD.md`) are free: `claude/iphone-review-1`
and `-2` are in `main` since 27 December (checked at `7061e34b`).

**For the iPhone to follow, after the Android build:** no pile beside a search, a filter, In progress or a series on the iPad either. `main`
had "the pile stays beside a search on the iPad" (`7061e34b`), which is the opposite of what the owner chose for Android.

## Built and merged for 0.56.0

**The owner looked at the pictures on 27 December 2026 and said: "Merge and go on".** Both branches went into
`claude/musing-meitner-f9cbcb` (`62071fe9`), then in `main` (done, see 0.56.0). The sum: 2,614 unit tests, none failed, 46 skipped; detekt and lint
pass after one comment in `SourceNavigationFrame.kt` was wrapped (it was 180 wide, re-wrapped after the frame's own run).
Piece 2 was built on top of it (next section). The owner tried it on the tablet next (see round 2).

Pictures of both, beside 0.55.0: `output/captures/android-polish/Frame.html` and `Filters.html` in the orchestrator's checkout
(local, not in git). The two branches had one conflict, in `docs/design/system/tools/gen_screens.py`.

**Piece 1 · the frame** (`claude/android-polish-frame-bd0417`, `37ab4c19` design system, `8ce7f1c5` app; 27 December 2026).
New in the kit: `AppBackLayer`, `AppSheetHost`, `AppRailMark`; `KeptBackLayer` in `core:ui-theme` keeps the colour over a
restart, because the app can open straight on Settings. Tokens: one new group, `appFrame` (`rail`, `mark`, `sheet`, `change`),
nothing renamed. 2,615 unit tests, detekt and lint pass; app tests compiled (run later, see “Before the version”).

- Differs from the mockup: unchosen labels are white at 72%, not 68% (contrast on some book colours); the Library's books stand
  still while the sheet covers them, only the other screens slide 28 dp; the list's shade on the pane fades out at the top; in
  portrait the Library's list keeps both top corners; an open list or series shows its own colour while it is open.
- High Contrast has a plain raised ground, a line round the sheet and a solid white mark. Other themes keep the book's colour.
- Not checked: the swipe back between screens, covers of different hues (the pretend server's are all teal), the owner's tablet.
- For piece 2: `libraryPushedPage(alone = true)` turns the back layer slate, so skip it when a filter hides the pile; a Library
  page without a pane needs no `LendSheetEdge`.

**Pieces 3 and 4 · Filters from the right, the selection bar** (`claude/android-polish-filters-5afbc3`, `cef14f67`, `f1a7f283`,
`cdaddaef`). Filters are the kit's side sheet, 540 wide like a book's details; `LibraryFilterDock.kt` is gone. 2,603 unit
tests, detekt and lint pass; `LoopShelvesTest` and `LoopCatalogTest` compiled (done, see “Before the version”).

- What one sheet for phone and tablet changes on the tablet: a filter named by the heading (In progress) also shows as a chip with
  Clear all; "Save as list" is at the foot, shows after a pick and closes the sheet; changing a smart list starts with its
  summary; **Filters no longer reopen by themselves at launch.**
- Not checked: TalkBack, right to left, an upright tablet, large text, the owner's tablet.
- For piece 2: `LibraryPane`'s `covered` is always false and can go; the bar follows the list through `overLibraryList()`.

Neither session republished the design system's artifact.

## Built and merged for 0.56.0: piece 2, the pile only on the Library

**The owner looked at the pictures on 27 December 2026 and said: "Merge it".** It went into `claude/musing-meitner-f9cbcb` (`217ee217`),
then in `main` (done, see 0.56.0). The sum on the PC passed: all unit tests, detekt, lint and the debug app. The merged code is the session's own code (only
this plan differs), so Gradle took most results from that run. The owner tried it on the tablet next (see round 2).

Branch `claude/elastic-clarke-af3c77`, on top of `98beeadf`, last commit `32370d77` (27 December 2026). Pictures:
`output/captures/android-polish/Pile.html` in the orchestrator's checkout (local). Its own run: 2,617 unit tests, none failed, 46
skipped; detekt and lint pass; no baseline changed. `LoopIssuesTest`, `LoopLibraryPileTest`, `LoopShelvesTest` and `LibraryFoldTest`
compiled in that run. See “Before the version” for the app tests run later.

- **The rule:** the pile shows only with no series, no search and no filter. Finished, or two statuses together, count as a filter;
  one Kavita library does not; a smart list's Library is the sheet alone from the start. Picking or adding books is not a filter:
  the pane stays, dimmed. A tablet standing up takes the phone's form. When a filter is cleared the pile opens again if it was open.
- **Tablet:** the sheet slides over the pane up to the rail and back, one movement. A series' heading in 0.56.0 (replaced in round 3): Back, title and count, the
  line ("Issue 2 is 50% read · 1 more after it"), Read ("Read issue 5", "Continue issue 5", "Read issue 1 again"), Download with
  its number, search, Filter and sort, the menu; a second row below 960 dp. The next issue's caption is in the accent colour
  ("Up next · 22 pages" or "Reading · 40%"). `LibrarySeriesPile.kt` is gone. The spreading pile still works.
- **Phone:** the sheet covers the fold to 12 below the status bar. Read is the kit's new `AppReadPill` over the dock; it stays
  while the list scrolls and takes the dock's place when that hides.
- **F8, F9, F10 are fixed.** F8 could not be reproduced on the old build: a cause found in the code was fixed and the steps are
  clean now. F10: closing a new smart list's sheet in any way counts as Cancel and goes to Lists.
- **Differs from the mockup:** the phone's covered sheet keeps the source's name (muted), Downloads and the menu, because filters
  persist and the source picker would be out of reach; the phone's heading scrolls away with the list; a phone's series says
  "Sort", not "Unread first"; the pill's cover starts 12 from its edge, not 8; the tablet's series title is 26, not 28.
- **Tokens, only added:** `librarySheet` (`phoneTop` 12, `radius` 28, `coverStiffnessTablet` 110, `coverStiffnessPhone` 190,
  `damping` 1, `line` 13, `read` 46/14/700, `seriesCommandsNeed` 960) and `readPill` (`height` 54, `start` 12, `end` 22, `gap` 12,
  cover 28x42, `arrow` 20, `text` 16, `weight` 700, `aboveDock` 12, `rise` 30).
- **Seen in the slowed frames, for the tablet to judge:** while a series opens, the list it leaves turns pale before the series'
  sheet arrives; on the way back the right part of the grid is empty for about 0.4 s.
- **Not checked:** the owner's devices, the motion at full speed, large text, High Contrast, TalkBack, right to left, manga and
  book series, a series that is only a filter (Local, Grimmory). The design system's artifact is not republished.

## Before the version (27 December 2026, resumed after the PC came back, done for 0.56.0)

The owner said "Prepare a version": one Codex review, one round of fixes, the app tests of the changed screens, the walks; then
the owner is asked before `main` or a release.

- **Review:** a fresh Codex session (gpt-6.3-astra, read only) over everything Android since 0.55.0, which is exactly this polish.
  Ten findings, none a blocker; the report is `output/captures/android-polish/codex-review.md` (local).
- **Fixed in `43f40707`:** clearing filters while a list picks books cleared the Library's own filters for good (also in 0.55.0);
  on a filtered phone Library the source picker and Back could be pressed under the bar for picked books; a long title made the
  tablet's Read button squeeze Back and the other commands (now 280 at most); a series' colour was kept for the other screens and
  over a restart; "the last unread" was said while an earlier issue still waited (now "1 more unread"); the phone's Read pill
  used the screen's own handler, not the series'; a picked cover was composed again on every frame of its growth.
- **Not changed, with the reason:** a window with the rail but without room for the pane gets the tablet's series heading, which
  has Read, so nothing is lost; `LoopLibraryPileTest.resultsAndPickingBringTheListUp` passes as it is; a series' issues are sorted
  during composition, which is short for one series.
- **On `43f40707`:** all unit tests, detekt, lint, the debug app and its test package pass on the PC.
- **App tests on the tablet emulator, final code:** `LoopShelvesTest`, `LoopCatalogTest`, `LoopIssuesTest`, `LoopLibraryPileTest`,
  `LoopNavigationTest`, `LoopLibraryMotionTest`, `LoopFacetTest`, `LoopListsOverviewTest`, `LoopJournalTest`, `LoopCoverPileTest`:
  57 run, 56 passed. `LoopCatalogTest.showAllKeepsTheQueryOnTheResultsGrid` passed and failed by turns: a keyboard that comes up
  late moved the list after "Show all" was found. The test now reaches and presses it again (`2fc130a1`); it passed four times in
  a row, the first run after an install included, and the class passes (8 tests). The search panel is not part of this polish.
- **Walks, on `2fc130a1`:** all 16 Android walks pass on the tablet emulator (`compact`, `grid`, `recovery`, `progress`, `pending`,
  `write`, `defaults`, `seriesEnd`, `archive`, `reader`, `stopping`, `disconnected`, `transfer`, `resume`, `outage`, `catalog`).
  Their pictures are in `output/captures/android-polish/walks/` (local) and were not compared one by one.
- **For the next one who runs the walks:** they need an app that was installed, never updated. `adb install -r` over an older
  build makes every walk wait a minute for the first-launch screen and fail at sign-in; uninstall both packages on the emulator
  first. `pm clear` between walks is enough after that.
- The PC went off once in the middle (exit 75); the work went on when the owner said it was back. The emulator is stopped.
- **Released as 0.56.0 (versionCode 63) on the owner's word, 27 December 2026:** `main` was fast-forwarded to this branch, pushed
  and tagged. The iPhone project's version in `ios/` was not touched (it is the iPhone orchestrator's). The owner's
  tablet verdict follows in round 2.
- **On GitHub after the push:** the release job's first try failed in its tests because Robolectric could not download its
  Android library on the runner (a network error, the same for all 698 failures); run again, it built and published
  `yabai-0.56.0.apk` (85.6 MB). The release's notes were reworded by hand for readers. CI's unit tests failed the same way and
  were started again.
- **The iOS workflow failed after this polish** (done, see `ios/scripts/gen-tokens.py:172-175`). The generator
  rejected new top-level groups in `tokens.json`. "Only add keys" was not enough. It now accepts `appFrame`, `librarySheet` and `readPill`.
  The iPhone orchestrator was told on 27 December. Ask before adding another group.

## Round 2 · the owner's list after 0.56.0 on the tablet (27 December 2026)

The owner: "I like it quite a bit. It feels pretty unique. But it still needs polishing, but this time I actually think that it
is polishing, and not a complete do over." Design first again: mockups, the owner chooses, then code. (Done, see “Before the next version” for 0.57.0.)

| # | What the owner sees | First reading (from the code, not yet looked at on the emulator) |
|---|---|---|
| R1 | In the pile's pane, Continue and the other words stand at a different height from book to book. | Not a loading fault. `PaneBooks` in `LibraryPane.kt` puts Continue 22 dp under the words, and the title is one or two lines (`LibraryPileWords.kt`), so a long title pushes Continue down. Fix: the words get a fixed room, Continue a fixed place. |
| R2 | The handle should go further: hide the strip too, and further still the rail, so the books take the whole window. Four widths: full window; rail; rail and strip; rail and full pane. | New. Needs a way back from the full window (the handle stays at the edge) and the widths remembered. To mock up. |
| R3 | The strip shows one book. It should show all books in progress, in a vertical column. | New. To mock up: small covers that scroll, the front one marked, what a tap does. |
| R4 | The books lie too close under the row of commands (search, Filter, sort, download, more): the space above the row and below it differ. No more space below; make the icons smaller and move them a little up. | A layout fix in `TabletLibraryTools.kt` and `LibraryListCommands.kt`. To mock up with the real sizes. |
| R5 | The three dots and the "N issues" line under a cover stand at a different height from book to book; it looks chaotic (the owner's picture, 27 December). | A title takes one or two lines and the line with the count and the dots follows it, so in one row it stands at two heights. To mock up: keep the room of two lines, one line only, or the dots beside the title. |
| R6 | Local with nothing in progress still shows the strip. | Agreed: no books in progress, no pane and no strip, on every source. |
| R7 | A list still has the pane (perhaps good). Its animation is broken: the pile's books are drawn over the list's books for a few seconds. | A fault to reproduce on the emulator. Whether a list keeps the pane is the owner's choice, after seeing it fixed. |
| R8 | Sort opens in a sheet that slides in; the three dots open a plain menu. The plain menu is better for sort. | Agreed, to check in the code how sort opens today. |

**The owner's answers (27 December 2026):** a tap on a small cover in the strip continues that book; the chosen width is "probably
better" one for the whole app; "do mockups".

**The mockup:** [round2-library.html](../design/loop-system/polish/round2-library.html) (build it with `build.py`): one tablet with
switches. Width: full window, rail, strip, pane, also by dragging the handle. Strip: now, A a column of all books in progress,
B the front one larger. Continue: now, or a fixed place. Commands: now, A smaller (38) and 2 higher, B without circles. Captions:
now, A two lines kept, B one line, C dots beside the title. In progress: some or nothing. Recommended: strip A, Continue fixed,
commands A, captions A. The choice follows.

**The owner chose (27 December 2026): "A", everything as recommended:** four widths with one setting for the whole app; the strip
as a column of all books in progress (A); Continue at a fixed place; the commands smaller and higher (A); captions with the room
of two lines kept (A). And: "why keep coloured status bar if colour comes from nothing visible? Maybe make it all the same colour
as background of all comics/books?" So **in the full window the status bar is a band in the list's own background colour, with the clock in the theme's ink, and the
list stays below it.** Nothing scrolls under the clock and battery. (The orchestrator first read this as "the list goes up under the
status bar"; the owner corrected it the same day: that makes the clock slide over the app, which is why they asked for a colour.)

**Round 2 was built and merged for 0.57.0** (27 December 2026): branch `claude/android-polish-round2-44b4aa`, twelve
commits on top of `7d45e5a4`, last `24117f6d`. Pictures: `output/captures/android-polish/Round2.html` in the orchestrator's
checkout (local). Its own run on the last commit: 2,627 unit tests, none failed, 46 skipped; detekt and lint pass; no baseline
changed. The app tests compiled here and ran before 0.57.0 (`LoopShelvesTest`, `LoopCatalogTest`, `LoopListsReviewTest`,
`LoopJournalListsWalkthrough`, `LibraryBrowseOptionsSelectorTest` were changed).

- **Widths (R2, R6):** full window, rail, strip, pane; the handle settles on the nearest, a throw faster than 250 goes one further;
  one width for the app, kept over a restart. In the full window the band behind the clock has the list's colour and the list's
  top does not move (`567712f2`, after the owner's correction). Back stays in the full window; the handle is the only way back,
  TalkBack has actions for it. A series, a search and a filter follow the width between full and rail only; a list's page keeps
  its own pane or strip (Rail added in round 3). Lists, Journal and Settings keep the rail; an upright tablet keeps the fold. Nothing in progress: no
  pane, no strip, no pane button, and the tablet's invitation is gone.
- **Strip (R3):** every book in progress, 64 by 96, percent and bar, the front one outlined, the foot fades; the first 12, then
  "+N" that opens In progress. A tap continues the book, a long press opens its details.
- **Pane (R1):** the title always has the room of two lines (46) and the author's line its place, so Continue does not move.
- **Commands (R4):** buttons 38, icons 18, 8 above and 18 below, touch 48; the same on a series and on a list.
- **Captions (R5):** always the room of two title lines; on the phone too, which had the same fault.
- **Sort (R8):** a menu at its button on a tablet; "Cover size and look" is its last row and opens a small sheet. The phone keeps
  its sheet.
- **A list opening (R7):** the flying covers stay under the list's sheet (`57da5fff`).
- **Found while looking and fixed:** while books are picked the pile no longer ends at the rail; a long title over the Library ends
  in three whole dots.
- **Tokens:** new keys inside `librarySheet` only (`widths`, `strip`, `paneWords`, `commands`); no new group.
- **Seen in the pictures and fixed on the owner's word ("Fix both, then merge"):** the pile's outer covers end where the pane
  begins and fade over its first 28 dp, so nothing lies over the rail's Local and Add, and the pile takes touches only inside the
  pane (`a5f122c8`, token `railFade` 28 in `librarySheet.paneWords`); the Sort menu hangs from its own button, 280 wide, and no
  row is lit except the chosen one (`24117f6d`).
- **Merged into `claude/musing-meitner-f9cbcb` (`2889c327`), then into `main`** (done, see 0.57.0). The sum on the PC passed: all unit tests, detekt,
  lint, the debug app and its test package. The merged Android code is the session's own, so Gradle took most results from its
  run (2,627 tests, none failed, 46 skipped). App tests and walks followed (done, see below).
- **Not checked:** the owner's tablet (the drag, the strip's scrolling), a real server, Grimmory, right to left, TalkBack by ear.
  The thin arc on a settled list was fixed in 0.58.0. Check the opening movement separately (Android review, round 2).

## Before the next version: round 2 (27 December 2026)

On the owner's word ("Prepare a version"). The check came before the merge and push (done, see 0.57.0 below).

- **Review:** one fresh Codex session over everything since 0.56.0: 14 findings, two of them must-fix (a short wide window showed
  the fold and an empty space for the pane; the full width swallowed a system bar at the side). The report is local:
  `output/captures/android-polish/codex-review-round2.md`.
- **One round of fixes, all 14:** `89555ca0` (the full window keeps clear of a system bar at the side; the handle goes while
  books are picked; short wide windows), `ee97d148` (the list keeps its place through all four widths), `3c8448fd` (the strip's
  "+N" counts only books it cannot show), `8fb5f739` (the clock's ink follows the band's real brightness), `8782a5b7` (in the
  full window the handle is a 48 dp button with a name), `6007d49a` (Read and Done grow with large text), `3c3b42ec` (the strip
  takes touches only once it is seen and draws its covers only when shown; the hidden rail takes none; Sort closes when the
  window turns into a phone; an empty pile composes no pane; the jump test checks position too).
- **On the final code (`3c3b42ec`), on the PC:** all unit tests (2,633, none failed, 46 skipped), detekt, lint, the debug app and
  its test package pass. App tests of the twelve changed screens' classes: 68 of 68. The 16 walks with the pretend server: 11
  passed in the long run; `seriesEnd`, `archive`, `stopping`, `transfer` and `catalog` stopped early (at sign-in or at the first
  download, before any changed screen) and **all five passed when run again alone**. Why they stopped the first time is not
  proven; the same happened to nothing in round 1.
- **Known and left:** in the full window the handle's button lies over 24 dp of the first cover's edge for 48 dp of height: a
  tap there brings the rail back and does not open the book. The owner judges it on the tablet. The "+N" case has only a unit
  test. A cutout is not emulated. The design pages are not republished to the artifact.
- **Not checked:** the owner's tablet (the drag, the strip's scrolling), a real server, Grimmory, right to left, TalkBack by ear.

- **Released as 0.57.0 on the owner's word** (27 December 2026): local `main` merged first (only iPhone files came in), the sum
  passed on the PC, `main` and the tag are `3baeeb91`, versionCode 64. GitHub built `yabai-0.57.0.apk` (85.7 MB, sha256
  `b8232454…`); the notes are reworded by hand. CI's unit tests failed once on Robolectric's download (network, as with 0.56.0)
  and passed when run again. The iOS jobs are the iPhone work's: "First launch and tabs" is red on `main` as before, and the
  release run shows red only because its Swift tests were cancelled. The push also published the iPhone's local commits on
  `main`; that session was told, with round 2's values.

## Open after 0.57.0 (27 December 2026)

The owner paused polish on 27 December for the [Android review](ANDROID_REVIEW_PLAN.md). Rounds 1 and 2
had shipped. The review fixes followed in 0.58.0 and 0.59.0. Polish resumed on 28 December (see round 3).

- **The owner on the tablet:** a small gap in the coloured card on top (not found on the emulator yet; a picture is asked
  for), and portrait "probably needs some love": at 800 dp it is the phone's layout stretched (a small pile in a wide coloured
  field, four huge columns, the dock over the covers, a tall block for "Nothing in progress"). Suggested: its own design pass,
  mockups first. Pictures: `output/captures/android-polish/portrait/` (local).
- **From the iPhone's loading work, read from the code of `d5bd7f55`, nothing measured:** (1) the cover clean-up after a sync
  walks all keys per book on the main thread (`RemoteCoverController.clearSource`, `VisibleLibraryCoverRegistry.remove`): 60 ms
  for 3,000 books on the Mac; (2) every catalog update checks each remote book's file one by one
  (`RemoteDocumentDownloadRepository.storedDocumentItemIds`); (3) Settings counts all tags at every opening
  (`rememberSettingsTagsPage`); (4) on a phone Search from Lists finds only books (`LibraryDock.onSearch`); (5) the Journal's
  cards do not stack as on the iPhone; (6) a Kavita cover replaced under the same address is never fetched again, on both apps.
  (1), (2) and (4) are done, see the review's P6, P5 and V1. Left are the Settings count (P19), the deck
  (V2, see round 3 for the bars and light) and replaced covers (E10).

## The three movements on trial

The owner says keep or drop for each, after trying them on the tablet.

| Movement | Switch | The owner's answer |
|---|---|---|
| The pile spreads into In progress | `PileSpreadEnabled` (`LibrarySpread.kt`) | Open |
| The book opens out of its cover | `BookFilmEnabled` (`AppBookFilm.kt`) | Open |
| The cover slips into its details | None of its own | Open |

## Decisions

The choices are recorded with each group and round. See "The three movements on trial" for what still waits.

## Round 3: six things from the owner's tablet (28 December 2026)

Run by the Android review's orchestrator (`claude/magical-bose-f39566`), after 0.59.0. The owner's order: the small fixes, then the
title bar's mockup, then the Journal; a design step waits for their choice. "If something is missing from Loop, we add it for iOS too."

| # | What the owner saw | Cause | Where it stands |
|---|---|---|---|
| 1 | The Journal lacks the iPhone's animations | No card pile, no moving light, By hour bars neither grow nor shimmer | Bars and light: built (`bae5ae47`), from the iPhone's values; the light moves on the emulator, the bars were not seen (no reading time in the pretend month). The pile needs a mockup for two columns |
| 2 | The handle on a series does nothing | It only went left, from a strip 20 wide; a series has no pane | Built: a tap or a drag covers the rail and brings it back. Seen on the emulator |
| 3 | Busy titles (a series, a list) | Eight things in one row | Three mockup rounds (`round3-titles*.html`). **Decided: G without the Read button, Download in the menu.** Built (`ab9627e5`): a series' heading on a tablet is Back, the name, search, Filter and order, the menu; a list's page loses its count. The Library's heading and the phone are unchanged. Seen on the emulator |
| 4 | A line across the top of the pane | The back layer was drawn in two clips that met 28 below the sheet's top | Built: one draw (`AppBackLayer.kt`, `LibraryGround.kt`). Not seen running |
| 5 | A list's page can't hide its strip or go full screen | Only Strip and Pane were allowed there | Built: Pane, Strip and Rail. Full needs `AppSheetHost` to let a list's sheet over the rail: not done |
| 6 | EPUB: no chapter marks, no pages left in the chapter | Lost in 0.52.0 (`3948d1e8`, `4672a0fa`) without a decision; both are back in the mockup (see the Loop plan, §3.2) | Built: ticks on the slider, "225 / 684 · 6 left in chapter". Also in iPhone build 36 |

- **Commits** (in `main`, released as 0.60.0): `5bd27301` the line, `966f76e8` the handle and the list's widths, `00865ccb` and `347764b0`
  the reader. All unit tests, detekt, lint and the debug app pass on the PC. The `reader` and `progress` walks pass.
- **Tick values, shared with the iPhone:** 1.5 by 10, round, across the 4-high track, under the knob; the fill's colour when read, ink at
  0.4 ahead (0.8 in high contrast); none closer than 5 to the one before or to an end; chosen in reading order, then mirrored.
- **Seen on the emulator:** the handle (tap and drag, both ways), a chapter tick on the EPUB slider. **Not seen:** the line (the pretend
  server has no book in progress), the page line with the chapter's count (the bars were up), a list's page at Rail, anything on the tablet.
- **Not decided:** chapter progress and read marks in Contents, the running chapter heading over a page: both went in the same commits.
- **The title bar, in the owner's words:** "everything in one row, do not add another row, it is already too much"; "why should I see how
  many issues in the title? keep only title"; "G, but without read issue 1 button. Maybe hide download all behind ... menu?" Reading
  starts from the cover marked "Up next". Not decided: a list's facts line and Edit, the Library's "All comics 1,477".

### Before 0.60.0 (28 December 2026)

The owner: "push and release new version so i can test on tablet". The check ran once, on the final code, on the PC's tablet emulator.

- **Review:** a fresh Codex session over the seven commits since 0.59.0: no blocker, five findings, all fixed in `700f6630`: the chapter's
  count on a spread of two short files; ticks for nested contents where the count sees one chapter; Download offered in the menu while
  searching inside a series; the hourly clock running when the only bar never shimmers; the pane button's label at a list's Rail.
- **App tests:** `LoopIssuesTest`, `LoopListEditorTest`, `LoopJournalTest`, `LoopLibraryPileTest`, `LoopCatalogTest`: 41 of 41. After the
  fixes `LoopIssuesTest` again: 3 of 3.
- **Walks:** all 16 pass; `reader` again after the fixes.
- **Left as it is:** when the only filled hour is deselected, its shimmer stays off; charts with several hours keep 24 frames a second
  between shimmers.
- **For the tablet to judge:** the line at the top of the pane, a list at Rail, the By hour bars with real history, the count under an
  EPUB page, how the moving light feels and what it costs in battery.

## Round 4 (28 December 2026, after 0.60.0)

On `claude/magical-bose-f39566`; not in `main`, not released.

- **A list's page takes the whole window** (point 5 of round 3, finished): `0053d492` as `93712607`, `f03ab5bf`. `AppSheetHost` lets a
  sliding page over the rail; a hosted list has the Library's four widths; the handle or Back brings the rail back, and Back
  then leaves the list. The clock is dark on the list's paper. Seen on the PC's tablet emulator (drag to full, tap back). Left:
  the folder's flight from full width, and the tablet.
- **The Journal's pile on a wide tablet: a mockup,** [round4-journal-pile.html](../design/loop-system/polish/round4-journal-pile.html)
  (build it with `build.py`): Now; K two piles, one per column; L one pile of wide cards; M the month's totals stay at the left
  and the other panels pile at the right; N a row of two piles as one. Recommended: M. **The owner chooses.**
- **The pile in a series, asked again by the owner (28 December):** "On iOS I can enter comic series and in the top part I will
  see a carousel with the first 12 books. On Android we removed it and now there is nothing, but the handle is still there …
  Can you propose a unified logic to have between both platforms?" The facts (`q-carousel`, read from both apps): the iPhone
  still has what Android had until 27 December, a pile of the series' own issues from your place, at most 12; Android dropped it
  on the owner's word ("Drop the pile whenever the Library is filtered or searched, and on a series"; "Full-width sheet
  everywhere") and the iPhone was to follow but has not. A list's page on a tablet still has a pile of its own books on both.
  Beside a filter or a search the iPad keeps the Library's pile, Android covers it. Three rules were put to the owner: A the pile
  only on the Library's front page, on both; B a pile wherever there is a reading order (a series, a list), none beside a
  filter or a search; C the same pile of what you are reading everywhere. Recommended: A. 

**The owner's choices (28 December 2026, evening):** "Let's go with A"; the Journal: "probably K"; merge "after the choices".

- **A, the pile only on the Library's front page, on both platforms.** Android: a list's page on a wide tablet is the sheet alone,
  like a series (`5ab97313` and its build fix): no pane, no strip, no pile, no pane button; it stands at the rail and the handle or
  a drag gives it the whole window; the ground keeps the first book's colour; the next book keeps its "Next ·" caption; the folder's
  covers fly to the grid. `ListPagePile.kt` and `ListPanePlaces.kt` are gone. Seen on the emulator at the rail and at full window.
  **For the iPhone to follow** (its session is told): no pile in a series (the Read pill over the dock on the phone, "Up next" on
  the iPad), none beside a filter, a search or In progress on the iPad, none on a list's page on the iPad.
- **K, two piles in the Journal** (`901b48db`): new kit piece `AppCardPile` (`core:ui-components`, with its guideline); on a wide
  tablet each column piles at its own pace under one scroll position, cards keep their own heights; a phone, a narrow window and
  large text get one pile, as on the iPhone; with animations off the page scrolls plainly; a covered card stops its light and its
  bars and takes no focus. Seen piling on the emulator, with the pretend month's few panels only. The recommendation was M.
- **Checks:** all unit tests, the four JVM modules, detekt and lint pass on the PC. App tests changed to compile, not run:
  `LoopListEditorTest` (a new tablet test for the list's colour, handle and Back), `LoopListsReviewTest`.
- **The Journal's light made cheap** (`22baac7a`, the owner: "Fix the light first"): the same look at a third of the redraws
  (glows 8 a second, the beam 16, bars 25 only while they move), one shared clock, the light in its own layer, no frames between
  the bars' shimmers. On the tablet 0.60.0 used 61% of one core with the Journal standing still; the new figure needs the next
  signed build. Details in [the review plan](ANDROID_REVIEW_PLAN.md), round 4.
- **Before the version (28 December, night):** a fresh review, one fix round (a blocker in Kavita paging and seven smaller
  faults, and after it the Journal's place on rotation), all unit tests, detekt, lint, 58 app tests and the 16 walks pass. In the
  round: on a phone the dock no longer covers the bottom of a piled Journal card; the clock's colour follows a drag to Full.
  **Released as 0.61.0** (28 December 2026). For the owner to try on the tablet after the next version: the list
  alone, the Journal's two piles, Remove download with Undo, and the Journal's battery use.

## Round 5 (28 December 2026, night, after 0.61.0 on the tablet)

The owner, with 0.61.0: "scroll of the card works on the month, but not on the year"; "maybe free row with year/month? so I can
[scroll a] card and still see month/year toggler"; "by design, I should be able to scroll until the very last card is on top of
the first one, both on android and ios (in journal and list), but now it doesn't work like this".

- **One cause for the first and the third:** the page ended with its content, so the last cards could never reach the top; a
  Year with a tall first panel hardly piled at all. Now `AppCardPile` keeps room under its last card: the page ends when the
  last card of every column lies on top of its pile; the shorter column holds its last card until the longer is done; a lone
  card on the short side waits at the top. Lists on a phone: the sliding pile that ends the page keeps room under its last
  folder (`listsPileRoom`). Tablets' Lists do not slide, nothing changed there.
- **The period row stays** (period, arrows, Month / Year) and the panels pile up under it, on phones and tablets.
- Design system first: `AppCardPile`, `AppListFolder`, `JournalScreen` guidelines and their generators.
- Seen on the PC emulator: tablet Journal, Month, both piles to the end with the row in place; phone Lists with seven lists to
  the end. Not seen: a phone's Journal with data, the Year with real data. A covered taller card's shadow shows as a very faint
  line beside the pile at the end (two steps of 255): left.
- Checks: all unit tests, the JVM modules, detekt, lint. No app tests (they compile).
- **For the iPhone** (not passed on: its review session was archived when the note was sent; the owner asked for both platforms): the same end in its Journal pile and its Lists
  drawer, and the period row in place.
- **Released as 0.62.0** (28 December 2026, versionCode 69) on the owner's word, without app tests or walks.
- Housekeeping the same night: the 32 writer worktrees of this review were removed and their branches deleted (all in `main`); only `review-fix/15-sessions` (sign-in, held) is kept as a branch. The disk went from 2.6 to 32 GB free.


## Round 6 (28 December 2026, late, after 0.62.0 on the tablet)

The owner, with 0.62.0: "For month it works exactly how I expected, but for years it is broken. For lists it doesn't work, but
should work exactly like for months." The Year and the tablet's Lists had not been looked at before 0.62.0 went out: only the
Month on the tablet emulator and the Lists on a phone.

- **The Year, found and fixed.** After Month → Year the cards scrolled away plainly; only a card that changed its size (Reading
  days) still piled. Cause: `AppCardPile` made its measurements, and with them every card's pose state, anew when the cards
  changed. A card that stayed got a new pose and its layer was set again in the middle of the layout pass that placed the new
  card (Time by month); after that Compose no longer told that layer when the pose changed. The pose was right (the logs showed
  it at every scroll step), it was just never drawn. Now the pile keeps one measurement state for its life and every card keeps
  one pose state for its own; where a card stands (column, row) goes in through a state. `AppCardPileMetrics.pose` and `hang`
  answer "rests" for a card the column has not measured yet.
- Tests: `AppCardPileMetricsTest` (the unmeasured card), app test `LoopJournalReviewTest.yearPilesAfterMonth` (Month, then Year,
  scroll: the first card stays). Seen on the PC tablet emulator: the Year piles in both columns to the end. All unit tests, the
  JVM modules, detekt, lint; `LoopJournalReviewTest` 10 and `LoopJournalTest` 3 pass.
- **Lists on a tablet: built.** The folders pile in every column, on All (a place per column) and on a place's page (rows of
  two or three: each column is a pile, they move together). A short column holds its last folder in front until the longest is
  done; a place with one list waits at the top. The lazy grid drops a folder whose own place is far above, so the few folders a
  much shorter column still shows live outside the grid (`ListsRetainedFolders`, five per column at most); long columns stay
  lazy. Search results and an open fold stay plain. `ListsPileGeometry` holds the maths. Design system: `AppListFolder` and
  `ListsScreen` guidelines and their generators.
- Seen on the PC emulator: tablet All (5, 6 and 1 lists) to the end, a place with 300 lists in three columns in the middle,
  the phone's one pile to the end. `LoopListsDrawerTest` 5, `LoopListsOverviewTest` 2 and `LoopListsReviewTest` 7 pass on both
  sizes. After the merge with `main`: all unit tests, the JVM modules, detekt, lint.
- Not seen: the flight of a retained folder to its page and back, a tap on one, smoothness on the owner's tablet.
- **For the iPhone:** its Lists pile only in one column too (`ListsPile.swift`, `row.columns == 1`); an iPad is not a target.
- **Rule for the next version:** before it goes out, look at Month and Year after switching both ways, and at Lists on a phone
  and a tablet, with full data.
- Not measured yet: the Journal's light on 0.62.0 (the tablet kept dropping off adb).
- **The iPhone has round 5** (its session's note, 28 December, late): the note did reach it; the Journal and Lists end with the
  last card on top and the period row stays, on local `main` (99c64c2b), not on the phone. One difference: Month ↔ Year keeps
  the scroll distance there, not the card in front. Notes for the iPhone go to its orchestrator, the review session is archived.
- **Released as 0.63.0** (28 December 2026, versionCode 70) on the owner's word, without walks. To try on the tablet: the Year
  after Month and back, Lists on All and on a long place, a tap on a folder at the top of a short column.

## Search without its own tab (built 28 December 2026; the owner: "start search first, after that release new version and measure")

Designed and approved in the iPhone's session ("In the list" on tablets); mockups in `docs/design/loop-system/search/`, rules in
`AppSearchPanel`, `AppTabBar`, `LibraryHome`, `ListsScreen`, `layout.md`. Two Codex writers built it, one for the Library and a
series' page, one for Lists.

- **The dock** holds Library, Lists, Journal and Settings; `searchFromDock` is gone.
- **Library and a series' page:** Search is the first of three joined buttons, Search | Filter | Sort (icons on a phone, words on a
  wide tablet), and no longer takes the place of the button with the number. Pressed, the field and Cancel are the header and the
  list's sheet carries the results (the sheet that covers the header for a filter; the floating panel and its scrim are gone):
  Recently read, one line of "Filter by" pills with a fan of covers, Books (up to 50, two columns on a wide tablet, the typed
  letters marked), "Show all N in All books" as the last row. Cancel and Back restore the page and its scroll position. A series
  searches its issues by title or number. `LibrarySearchRows` holds the order of the sections; `LibrarySearchPanelController`
  opens with words given from outside.
- **Lists:** its own field only. The field, the places with Sort at their end and the place's kinds stay at the top while the
  folders scroll (the design text's "The tools stay"; **the owner was asked whether Android wants it and has not answered: it
  is built, say so if it should go**). On focus the field and Cancel are the header; the folders stay until the first letter;
  then "Lists" (three columns on a wide tablet) and "Books in your lists" (two), over every place, hidden lists left out; the
  last row, also under No matches, is "Search Kavita for “…”" and opens the Library's search with the same words. Results start
  at the top and end above the keyboard; Cancel puts the scroll position back. `ListsSearch.kt`, `ListsSearchPane.kt`,
  `ListsSearchResults.kt`; the kit's `AppSearchWords` matches without case and accents, words in any order.
- **Beyond the brief, by the Lists writer:** All can be sorted too (inside each place, pins first) and opens as Recently opened.
- **Accents (the owner, 29 December: "make both forgiving"), in 0.64.1:** the Library's search ignores accents as Lists' does:
  `normalizedSearchText` drops them ("cafe" finds "Café", й is read as и), and the reasons and the pills fold letter by letter so
  the marks keep their place (`LibrarySearchMatches`). The iPhone is told; until it follows, the two apps differ here.
  Lists shows up to 60 books, the Library 50.
- **Checks:** all unit tests, the JVM modules, detekt, lint. On the PC tablet emulator, as a tablet and with a phone's size:
  `LibraryTopBarSearchTest`, `LoopCatalogTest`, `LoopIssuesTest`, `LoopLibraryPileTest`, `LoopNavigationTest`,
  `LoopListsOverviewTest`, `LoopListsReviewTest`, `LoopListsDrawerTest`, `LoopLibraryMotionTest`; as a tablet also
  `LoopShelvesTest`, `LoopPrimitivesTest`, `LoopLibraryReviewTest`, `LoopJournalReviewTest`. One failure, with a phone's size
  only: `LoopLibraryPileTest.resultsAndPickingBringTheListUp` (selecting leaves the heading at 218 where the test wants 94.6);
  it fails the same way on `main` before Search, so it is older or comes from faking a phone on the tablet emulator. Seen in
  the running app with the walk's catalogue: Library search and its results on both sizes, Lists' search, the row that hands
  the words to the Library.
- **Before 0.64.0:** the 15 server walks and `LoopInstalledCatalogWalkthrough` (17) pass on the PC tablet emulator (after a clean
  install: over an older build the app skips its first-launch question and every walk stops at sign-in). From the iPhone's
  findings: no autocorrection in the field, six recent covers on an upright tablet and seven on its side.
- **Found on the way, older than Search (0.63.0 and 0.64.0 have it), fixed on 29 December, in 0.64.1:** after a cold start
  the Library showed its books but search found nothing. Seen with the server out of reach; the cause does not need that: the
  saved order of the grid holds series ids that no book answers to, so `sourceItems` came out empty, and the recompute's
  signature leaves out hydration, so it could stay so. Search now reads the whole catalogue the device has
  (`LibraryDerivedState`'s search catalogue, `LibraryOfflineSearchTest`); the grid's cold-start order is untouched. Checked on
  the emulator: the catalog walk, the process killed, the server gone, "isl" finds five books. The owner's answers the same
  day: the tools stay at the top of Lists, Sort on All stays.
- Not seen: TalkBack, text size 1.3 by eye, the movement of the field on the owner's devices.

