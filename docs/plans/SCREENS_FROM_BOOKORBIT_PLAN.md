# Screens taken from BookOrbit: the first build run

Started 29 December 2026 by the orchestrator while the owner was away ("can you select the best ideas from session which
researches bookorbit and start implementing them while i am gone? I think journal, reading log and hightlights are safe bet
to start"). Android only. Codex writes and reviews; the Claude session writes the briefs, runs the tests on the PC, reads
the diffs and keeps this page. **Nothing here is merged into `main`, pushed, released or installed.** The mockups
(`docs/design/bookorbit-ideas/`) are not accepted: they gave the direction, and the owner judges the built screens.

The ideas and why these four: `BOOKORBIT_IDEAS.md` and `BOOKORBIT_PLAN.md` (29 December, "A second build run, for screens").

## Status

| Slice | Branch | Commit | State |
|---|---|---|---|
| 1 · Journal figures: rhythm, sittings, days in a row, a sentence per panel | `screens/1-journal-figures` | `01326919` | built, reviewed, fixed, seen on the emulator |
| 2 · Journal › Days | `screens/2-journal-days` | `ceb8cdd7` | built, reviewed, fixed, seen on the emulator; two things seen there are fixed in slice 3's branch |
| 3 · A book's reading log, read only | `screens/3-reading-log` | `26521658` | built, reviewed, fixed, seen on the emulator |
| 4a · The highlights table (Room 38) | `screens/4a-annotations-db` (from `main`, merged into the stack) | `11d0c549` | built, reviewed, fixed |
| 4 · Highlights in the EPUB reader, kept on the device | `screens/4-highlights` | `9cd98723` | built, reviewed, fixed, seen on the emulator |

Each branch is stacked on the one before; the first is cut from `main` at `786f3d67` plus a merge of
`claude/ecstatic-kalam-0a0045` (documents only: the ideas, the mockups, `BOOKORBIT_PLAN.md`).

## Rules of the run

- Everything in slices 1 to 3 is counted on the device from the sessions and finishes the Journal already holds
  (`feature/journal`). No new server call, no database change, no figure kept as a device-only fact.
- A sitting: sessions of one book less than ten minutes apart. It belongs to the day and the period it starts in.
- A day read is a day with reading time or another trace of reading; a day with only books marked as read is not
  (the rule since 0.64.2, unchanged).
- Where the mockup and the shipped Journal disagree, the shipped look wins and the difference is written below.
- No value in `tokens.json` changed.

## For the owner

Choices made without you, nearest to the mockup and the shipped look. Each can be changed.

**Slice 1**

1. **The new panels use lights the Journal already has**, because a new light would be a new token: Your rhythm takes
   the Pages light (rose, as the mockup), Sittings takes the Most read light. The mockup drew Sittings in copper; the
   shipped Most read light is green with a teal accent. If Sittings should have its own colour, that is a token and a
   word to the iPhone's side.
2. **Where the panels stand:** right after Days read, Rhythm then Sittings, on a phone and in the two piles of a tablet.
   The mockup's three columns on a tablet were not taken: the two piles ship since 28 December.
3. **The sentences** say only what the figures show and stay away when the data is thin. Reading time: "More than half
   of your reading was after ten in the evening." / "...before nine in the morning." / "Most of your reading was between
   21:00 and 01:00." (from one hour and three days read). Rhythm: "Almost none of your reading is on weekday mornings."
   (under 3% of the time, from ten days with reading time) / "Weekends take 62% of your reading." (from half). Sittings:
   "Of 52 sittings, the longest was 2 h 40 min on Sunday 27 December." / "31 of your 52 sittings were under 15 minutes."
   The mockup's "Two thirds of it after ten in the evening" became "More than half": one threshold, no fractions to
   get wrong. The wording is yours to change; each sentence is one function in `JournalConclusions.kt`.
4. **Your rhythm shows from two hours of reading and five days read** in the period; Sittings from three sittings.
5. **Days in a row** is one line at the foot of the Days read panel: "In a row now · 4 days · best 12" in the current
   month or year, "Longest run · 12 days" in a past one. "Now" counts back over the whole journal, also before the
   period; "best" is inside the period. A run that ended yesterday still counts as now until today is over.
6. **A sitting of exactly 60 minutes** is in "30–60 min"; 15 and 30 open the next group.
7. **The goal and "Where books stop"** from the mockup are not built (not in this run).

**Slice 2**

8. **Where the switch stands.** The mockup replaces Month / Year by Overview / Days / Books. You asked on 28 December to
   keep Month / Year in view, so it stays, and "Overview / Days" is a second switch of the same kind: on a tablet both
   stand at the end of the period's line, on a phone side by side on the second line. Books is not built, so it has no
   segment. When the labels would not fit (large text, a phone on its side) the switches take a line each.
9. **Days works in Year too:** the year's days under month headings. The mockup shows a month only.
10. **No device on a sitting** ("this phone", "tablet" in the mockup): the Journal does not know it.
11. **A gap line from three days** without anything ("13 days without reading"); the earlier written plan of the
    reading log said five. Three reads better in a month's list; the book's log keeps five.
12. **"Opened briefly"** is a sitting under two minutes that did not move; one that moved back says "Went back"; one that
    did not move says nothing. A move smaller than one percent shows no "31% to 31%".
13. **On a wide tablet the calendar panel stays beside the list;** a tap on a day scrolls the list to it instead of
    opening the day's sheet. In Year the months open as before; a month with marks but no reading does not open from
    the dots (use the arrows).
14. **A day's total is the time of the sittings listed under it** (a sitting belongs to the day it began), so around
    midnight it can differ from the calendar's figure for that day, which splits at midnight. (Fixed in slice 3's
    branch after the look on the emulator: before, a day could show a total with no sitting under it.)
15. **No "Started" on the day a book is also finished** (a comic read in one sitting showed both; fixed with slice 3).

**Slice 3**

16. **Where the log opens from:** the "Reading log" row on a book's page inside the Journal's sheet, and a tap on a
    sitting in Days. Not from the library's book details: that is another module and another screen, and the mockup's
    "Reads" page there belongs with Reads / Not finished, which are not built. The page leaves room for them: the
    figures, the chart and the sittings are three blocks under one header.
17. **The four figures** are time, sittings, pace and time left ("so far" while reading; a finished book shows its total
    and the days it took instead of time left). They count every sitting the Journal holds for the book, over all reads:
    until Reads exists the log cannot split a second read from the first.
18. **Pace is pages an hour when the book's pages are known, percent an hour otherwise.** A jump no one could have read
    (more than two percent a minute) and a sitting that went back or stood still are left out of the pace, not of the time.
19. **Time left** is the rest of the book at that pace, and is not shown when there is no pace or nothing left. An
    unfinished book never shows 100%: places stop at 99% until it is marked finished.
20. **The chart** draws only places the Journal knows, scaled to the stretch that was read (a book read from 8% to 34%
    fills the height), and is not shown under two known places.
21. **Eight sittings first, then "Show earlier · 12";** a gap line from five days without the book.

**Slice 4**

22. **Colours are one tap away.** The mockup draws four dots in the selection toolbar; Android's toolbar holds words
    only, so it has Highlight and Note, and the dots are in the highlight's sheet. Highlight uses the colour you picked
    last (yellow at first), over all books.
23. **Four colours: yellow, blue, green, pink,** kit constants with a tint per page colour, not tokens.
24. **A highlight with a note is underlined** in its colour; the list shows the note under a pencil.
25. **The list's button** is the quotation marks beside Contents in the dock. The list has no Notes / Bookmarks tabs and
    no Export (not built). Each row repeats its chapter under the chapter's heading ("Early ferry · today"), as the
    mockup's "ch. 4 · today" does; with the heading above it the chapter could go.
26. **Delete asks nothing and cannot be undone.** A note saves by itself while you type.
27. **A selection still opens the translation card** when "translate on select" is on, beside the new toolbar items.

## Slice by slice

### Slice 1 · Journal figures (`screens/1-journal-figures`, `01326919`)

- **Built** (`feature/journal`, new files): `JournalSittings.kt` (the sitting, shared with slices 2 and 3),
  `JournalRhythm.kt`, `JournalStreak.kt`, `JournalConclusions.kt`, their panels and the streak line; the hour
  allocation moved out of `JournalStateComputer.kt` into `JournalReadingHours.kt` (the computer shrank by 19 lines) and
  is shared by Reading time and Rhythm; Most read's bar row is shared with Sittings. Kit: `AppHeatGrid` in
  `core:ui-components` with its system page; the Journal's system page has the two panels, the line, the sentence rule
  and the order of the piles ("Session lengths" left its Not built list: four groups were built, not five).
- **Tests:** `:feature:journal:testDebugUnitTest` and `:core:ui-components:testDebugUnitTest` on the PC: 312 tests, none
  failed. detekt clean for both modules, no baseline changed. New: `JournalSittingsTest`, `JournalRhythmTest`,
  `JournalStreakTest`, `JournalConclusionsTest`, `AppHeatGridTest`; one app test added and compiled, not run:
  `JournalRhythmComposeTest` (the headline at 200% text size).
- **Review** (a second Codex session): 14 findings, none a blocker. Fixed, ten: nested sessions split a sitting; sessions
  with no or negative length counted; the hour allocation could step back on an odd time-zone change; "almost never"
  claimed frequency from a share of time; a weekend share rounded up to 100%; bars too faint in High Contrast (Most
  read too); a long headline broke inside a word at large text; the hour marks under the grid did not sit on their
  columns; the system page left out the height rule of the two piles; days in a row rebuilt the earlier journal during
  composition. Plus three detekt findings.
- **Left, on purpose:** a 45-minute time-zone change (Chatham Islands) deals a session's minutes to the wrong hour, as
  the shipped hourly chart already did; changing the device's time zone while the Journal is open keeps the old zone's
  figures until the journal reloads (shipped behaviour); a run carried into an empty new month is not shown, because an
  empty period shows the empty state; a rounding of one millisecond per session; and the reviewer's least sure point,
  that the pile's scroll anchor may jump when a period gains the two panels above the card you were on (to be looked at
  on the emulator and on the tablet).

### Slice 2 · Journal › Days (`screens/2-journal-days`, `ceb8cdd7`)

- **Built** (`feature/journal`): `JournalDaysModel.kt`, `JournalDaysMarks.kt`, `JournalDaysList.kt`,
  `JournalHeaderLayout.kt`; the view is kept in `JournalSelection`; `JournalStatsCalendars.kt` ended one line shorter than
  before. Kit: `AppTimelineMark` and `AppTimelineGap` (`AppTimelineRows.kt`), `AppFittedSegment` in `AppSegmented.kt`;
  sitting rows are the kit's `AppBookRow` with the time in its leading slot. System pages: `AppTimelineRows`, a line in
  `AppSegmentedRow`, a Days section and mock in `JournalScreen`.
- **Tests:** the two modules' unit tests on the PC: 326, none failed; detekt clean, no baseline changed. New:
  `JournalDaysModelTest`. App tests added and compiled, not run: `JournalSelectionComposeTest`, `JournalDaysComposeTest`,
  `JournalHeaderComposeTest`. Also new, opt-in, asserts nothing: `LoopJournalLookWalkthrough` in `app` (shows the
  Journal with three months of made-up reading and holds it; `-e journalLook true`), used for the look below.
- **Review:** 13 findings, none a blocker. Fixed: Started and Finished marks could land under the wrong sitting;
  switching to Days and back lost the Overview's scroll position; rows were tappable before the books had loaded and
  opened a sheet that closed at once; the switches' labels could clip at large text, and the period's title shrank (it
  keeps its shipped size again; the switches move instead); a sitting row at large text; two volumes of one comic
  looked the same; the rows were rebuilt at every switch; two weak tests; three detekt findings.
- **Left:** a change of the device's time zone while the Journal is open (as in slice 1); the two system generators
  grew past the size the architecture rules like for code (they are tools; splitting them is its own job).
- **Seen on the PC emulator** (tablet 2560x1600 and phone 1080x2340, Graphite and Paper, screenshots
  `/tmp/yabai-screens/seen/s2-*`; the Journal alone in a test activity with made-up reading, without the app's rail,
  dock and colour layer): the Overview with the two new panels in the piles, the streak line, the sentences; Days with
  sittings, marks, the gap line, the calendar beside the list on the tablet. Beside the mockup: the rows, marks and gap
  line match; the header differs as said above (8). Found there and fixed in slice 3's branch: 14 and 15 above.

### Slice 3 · A book's reading log (`screens/3-reading-log`, `26521658`)

- **Built** (`feature/journal`): `JournalReadingLogModel.kt`, `JournalReadingLogPage.kt`, `JournalReadingLogChart.kt`; a
  `ReadingLog` page in the Journal's sheet (`JournalSheet.kt`, its header extracted, the file ended shorter). Kit:
  `AppFactRow` and `AppFact` with a system page; the `ReadingLog` system page is rewritten for what was built and names
  Reads, Not finished and editing as not built. The Days fixes named in 14 and 15 are in this commit.
- **Tests:** once, at the end, on the PC: every module's unit tests (2955 in 27 modules, none failed), detekt and lint
  clean, the app and its test APK build. The literal-padding baseline of `JournalSheet.kt` went down from 5 to 3. New:
  `JournalReadingLogModelTest`, `AppFactRowTest`. After the last small fix (detekt findings in the look harness) only
  the parts that had failed were run again, not the whole line.
- **Review:** 12 findings, none a blocker. Fixed, ten: a real finish taken for a second read; one impossible jump
  ruling the pace; a comic that stood still counted as read forward; unknown places drawn as if measured; a sitting over
  midnight adding a day to a gap; 100% beside "time left"; work done while drawing the header; missing tests; figures
  that jumped in width; a closing page that could close the next one.
- **Left:** TalkBack describes the chart by its first and last place and misses a restart in between; a book with
  hundreds of sittings prepares all of them when the log opens, though it shows eight; the generators' size (as in 2).
- **Seen on the PC emulator** after the fixes (`/tmp/yabai-screens/seen/s3-*`): phone and tablet, Graphite and Paper:
  the log of a book being read (figures, chart, sittings by day), on the phone also a finished book and the book page
  with its "Reading log" row (Graphite, the build before the fix round); Days with totals that equal the listed
  sittings. Beside the mockup: header, figures and sitting rows match; the mockup's Reads switch is not there (16).

### Slice 4a · The highlights table (`screens/4a-annotations-db`, `11d0c549`)

- **Built** (`core/database` only, cut from `main` so the server work can merge it before its own migration 39):
  `AnnotationEntity`, `AnnotationDao`, migration 37 to 38, `schemas/38.json`, the registration lines. The migration
  test's helper now opens with `allMigrations` instead of a second list.
- **Tests:** `:core:database:testDebugUnitTest` twice on the PC (104, none failed on the second run), detekt clean.
- **Review:** five findings. Fixed: an order test that could not tell created from changed; the second migration list.
  Left on purpose: the DAO reads by `itemId` alone (ids carry their source, as in the Journal); no wider index; no
  test of the physical column order.

### Slice 4 · Highlights (`screens/4-highlights`, `9cd98723`)

- **Built:** new module `feature:annotations` (model, `AnnotationStore`, Room-backed); in `feature:reader-epub`
  `EpubHighlights*.kt` (controller kept in a book-keyed ViewModel, selection capture, CFI, decorations, the two sheets)
  and `EpubSpineOrdinals.kt`; Highlight and Note in `EpubSelectionMenu.kt`; one button in `EpubDock.kt`; wiring lines
  in `EpubReaderEntry.kt` and `ReadiumEpubNavigatorHost.kt`; the last colour in `ReaderPageColorPreferencesStore`;
  `app` got one dependency line and `AppAnnotationsModule.kt`; `settings.gradle.kts` one line. Kit: `AppHighlightColors`,
  `AppColorDots`, `AppHighlightRow` with system pages; `ReaderPages` describes the reader's part. No token changed.
  `ReaderDocument.kt`, `ReaderOpening.kt` and `CatalogSourceTypes.kt` are untouched.
- **Tests:** once at the end on the PC: every module's unit tests (2987 in 28 modules, none failed; one settings test
  timed out in the big run and passed alone), detekt and lint clean (the new module got an empty lint baseline), the
  app and its test APK build.
- **Review:** 18 findings and 6 test gaps; four were called blockers, all about losing or misplacing a highlight.
  Fixed, thirteen: a highlight lost when the reader closes during the save; text paired with another chapter's place; a
  selection in the second visible chapter (the right page of a spread) not saved; the CFI's chapter step wrong for
  books with out-of-line spine items (it is now read from the book's package file, and left empty when unsure); a
  double tap saving twice; rotation closing the editor; a toolbar that could stay open; highlights on one page listed
  in the order made; a highlight whose place is gone could not be edited; a failed preference write; the font asked
  for twice; Delete waiting for the sheet's animation; row menus that all read the same in TalkBack. **The fix round
  itself was not reviewed again.**
- **Left:** a jump to a far highlight in continuous scroll may snap back (read from the code, not seen); every change
  re-reads all locators of the book; two highlights over the same words darken each other below the contrast rule; the
  dock at 200% text on a 320 dp phone; text in CDATA sections.
- **Seen on the PC emulator,** in the real debug app with the fixture book `Island Hours.epub` (two short chapters),
  Paper, tablet and phone (`/tmp/yabai-screens/seen/s4-*`): the toolbar with Highlight, Note, Copy; a yellow highlight
  in the text; Note in the right-hand chapter of a spread opening the sheet with the keyboard; the colour changed to
  blue and a note typed; the list by chapter with colour bars and the note; a tap on a highlight opening its sheet; on
  the phone both sheets from the bottom and the row menu with Edit and Delete. The two rows in the database had a
  correct CFI range each (`epubcfi(/6/2!/4/4,/1:15,/1:19)` for "quay"), the Journal's key and empty sync columns.
  Beside the mockup: the list's rows match; the toolbar differs (22); no Notebook.

## Not verified

- **The screens in the real app.** The look was the Journal alone in a test activity with made-up reading: no rail,
  dock or colour layer around it, no real library, no covers. The Year view of Days and a book with hundreds of
  sittings were not looked at.
- **Highlights beyond the happy path:** dark page colours, continuous scroll, a jump from the list, Delete, rotation,
  closing the reader mid-save, a long book, a book from a server and TalkBack were not tried on the emulator.
- **App tests** were not run (the rule: build first). Added and compiled only: `EpubHighlightsSheetTest` (and
  `EpubReaderEdgeTapSmokeTest` changed to compile), `JournalRhythmComposeTest`,
  `JournalSelectionComposeTest`, `JournalDaysComposeTest`, `JournalHeaderComposeTest`, `LoopJournalLookWalkthrough`.
  No existing app test had to change to compile.
- **Speed and feel:** nothing was timed; the emulator says nothing about the tablet. The reviewer's point about the
  pile's scroll anchor (slice 1) did not show on the emulator and wants a look on the device.
- **The design system's artifact** was not republished; the pages in `docs/design/system/` are regenerated in the branches.
- **Nothing on the owner's devices,** no real server, nothing for the iPhone. TalkBack and 200% text were checked by
  unit tests and the reviewer's reading only.

## Fixes after 0.65.0 (the screens lane, started 30 December 2026)

The owner installed 0.65.0 and approved five fix packages (`BOOKORBIT_PLAN.md`, "The owner's answer"). This lane builds
packages 2, 3 and 4, Android only: Codex writes, a second Codex reviews, the Claude session briefs, tests on the PC and
looks on the PC emulator. **Nothing here is merged into `main`, pushed, released or installed.**

| Slice | Branch | State |
|---|---|---|
| 2 · The Journal's choice of server | `fix/2-journal-server-choice` | built, reviewed, fixed, seen on the emulator |
| 3 · Journal figures wrong on every server | `fix/3-journal-figures` | built, reviewed, fixed, seen on the emulator |
| 4 · Columns: the design system | `fix/4-columns` | written, the prototype's tablet scenes changed |
| 4a · Columns: the Journal Overview | `fix/4-columns` | built, reviewed, fixed, seen on the tablet emulator |
| 4b · Columns: Lists | `fix/4-columns` | built, reviewed, fixed, seen on the emulator |
| The checks before stopping | `fix/4-columns` | all unit tests, detekt, lint and the app pass on the PC; looked at on a tablet and a phone |

### Slice 2 · The Journal's choice of server

**What the owner sees on first open.** With three servers and nothing chosen yet, the Journal opens on the server
selected in the rail (Grimmory, say), with a line of tabs under the switches: All, Grimmory, Kavita, BookOrbit, This
device. The figures are that server's alone, so nothing doubles. All shows the old combined figures: a book whose
history is on two servers still counts twice there (the owner's choice, "2 - probably a only"), and its rows name
their server.

- **Built:** `JournalSourceChoice.kt` (the filter on events, sittings and entries before anything is counted),
  `JournalDisplayStore.kt` (the choice, remembered, computed off the main thread), `JournalScopedLists.kt`,
  `JournalSourceLabels.kt`, `JournalLoadingPanels.kt`; the header's third line in `JournalHeaderLayout.kt`. Kit:
  Lists' place tabs moved into `core:ui-components` as `AppPlaceTabs`, with a system page; Lists uses it. The Journal's
  system page has a Server section. Uploads, saving a rating and removing history still read the whole journal.
- **Choices made without the owner:**
  1. **The control is Lists' row of place tabs,** on its own line under the period and the switches, in the fixed
     header. Five names do not fit a third segmented switch on a phone, and the owner knows these tabs from Lists. On
     a phone on its side the tabs share the switches' line when both fit. No counts on the tabs.
  2. **Until a tab is tapped the Journal follows the rail's server** (All when that server has no history) and saves
     nothing. A tap, also on All, is remembered from then on and no longer follows the rail. A remembered server
     that lost its history shows All and stays remembered.
  3. **The tabs show only when more than one source has history;** only sources with history get a tab; local books
     are "This device", last.
  4. **In All, a book's page and its reading log name the server;** a row names it only when another server has a
     book with the same title (comics: the same series and number). This is a label only; no figure uses it.
  5. **Lists finished under one server** describe that server only: its books, its first reading, its time up to the
     day the list was finished.
  6. **While figures are computed** the Journal shows the period and empty loading panels, no tabs; on a change of
     period or server the title, switches, tabs and panels change together.
  7. Changing the server closes an open sheet.
- **Review** (a second Codex session): 9 findings, 2 called blockers. Fixed, eight: a sheet kept the other scope's
  figures; the first choice could be frozen as All while a server was still syncing (the rule became choice 2); a
  mixed list kept the other server's dates and covers; the Journal could open blank; the switches could show Year
  beside December's figures; a file name detekt rejects; joined server names under the waiting covers; app tests
  that did not wait for the new page. **Left:** at 200% text on a phone on its side the header (period, stacked
  switches, tabs) can take most of the height; it did before the tabs, which add a line.
- **Tests on the PC:** `feature:journal` 207, `feature:lists` 144, `core:ui-components` 165, `app` 645, none failed;
  detekt clean for the four modules, no baseline changed; the app and its test APK build. New: `JournalSourceChoiceTest`,
  `JournalDisplayStoreTest`, `JournalScopedListsTest`, `AppPlaceTabsTest`. App tests changed to compile, not run:
  `JournalDaysComposeTest`, `LoopJournalTest`, `LoopJournalPeriodsTest`, `LoopJournalReviewTest`,
  `LoopJournalLookWalkthrough` (new option `-e servers true`: three servers and one book on two of them).
- **Seen on the PC emulator** (the Journal alone in the look harness, made-up reading, `/tmp/yabai-fix/j/seen/s2-*`):
  tablet Graphite on Grimmory (17 h 13 min), on All (the same days at twice the time, the two copies of one book in
  Finished named Grimmory and BookOrbit), Days in All; phone Paper on Grimmory with the tabs on the third line, "This
  device" reached by scrolling the line sideways.
- **Not verified:** the real app with real servers; the remembered choice across a restart; the tabs with TalkBack and
  at 200% text; a phone on its side; the fix round was not reviewed again.

### Slice 3 · Journal figures that were wrong on every server

Findings 17 to 22 of `research/0.65.0-user-facing-review.md` and three things from the walk of 0.65.0. Each has a
regression test named after it. `JournalStateComputer.kt` went from 730 to 554 lines; the moved parts are in small files
(`JournalCountedReading.kt`, `JournalDailyPages.kt`, `JournalClockSpan.kt`, `JournalRead.kt`, `JournalTraces.kt`).

- **Rules now in force (and in the system pages):**
  1. **A typical sitting** is the middle sitting by count; with an even count, the shorter of the two middle ones (22).
  2. **In a row now · N days · best M:** both cover the whole journal up to today (as scoped by the server tab), so now
     is never longer than best. A past period keeps "Longest run", inside that period (20).
  3. **A sitting is counted whole in the day, month and year it starts in,** in every panel. By hour and Your rhythm
     still put the minutes at the clock hours they were read at, inside the period the sitting starts in, so a
     period's hours add up to its Reading time (18).
  4. **One definition of a day read, the calendar's.** A day with reading recorded without time is listed in Days: a
     row per book, no time, "Reached 34%" or "Reached page 24"; a tap opens the reading log; on the tablet a tap on
     that day in the calendar scrolls to it. The gap line counts only days neither view counts; a date with only a
     finish is listed and does not break the gap (19).
  5. **Overlapping sessions of one book** (two devices) never add up to more than the clock time they cover (21).
  6. **A book's reading log shows the latest read.** A finish ends a read; the four figures and the chart are the
     latest read's. Earlier reads stay in the list under "Earlier read · finished 14 January 2026 · 9 days · 6 h
     40 min". Only the latest finish carries the stars, in the log and in Days (21).
  7. **Comic pages after a pull from BookOrbit:** a sitting with percents and no page numbers counts pages from the
     percent and the book's page count, and Days says "Pages 1 to 24" again; nothing is kept on the device for it.
     Pages are reconciled per book per day, so a year equals its months (17).
  8. **One sum, one format** for a day's time in the calendar cell, the day's sheet and the Days heading.
  9. **"Went back"** only for a move back of a whole percent (a comic: a page); a sitting under two minutes that
     moved less says "Opened briefly".
- **17 needs the server lane.** The cause is in `source/bookorbit`: the pull rebuilds a session without page numbers
  and with a page count that can be empty. What the Journal needs is written for that lane in the shared notes
  (`screens-lane-need-from-bookorbit-pull.md`): a positive page count on each pulled session, kept across pulls once
  the reader resolved it. Until then a comic whose page count BookOrbit does not give still shows percents.
- **Review:** 19 findings, 3 called blockers; 16 fixed in one round: a reread begun within ten minutes of the finish
  folded into the finished read; recovered pages not adding up between a year and its months; an overnight finish
  counting its pages in two months; untimed progress missing from the latest read and a stale "time left"; overlap
  moving minutes to the wrong hour; a finished list's time changed for ordinary reading and its month depending on
  the order of its books; the EPUB pace changed by mistake; a day's sheet stale after a sync; a finish-only date
  splitting a gap; a comic "Went back" from rounding; two finishes with the same time both starred; a quadratic
  search; the finish line in the log built in the feature (now a read-only `AppTimelineMark` in the kit); five detekt
  findings. **Left:** minutes in the wrong clock hour across a daylight-saving change (as before this slice); a
  skipped midnight (Santiago, Asuncion) puts a sitting in two day or month windows, and the month boundary is in
  `core/model`, not this lane's file; a change of the device's time zone while the Journal is open. **The fix round
  was not reviewed again.**
- **Ratings under the bar on a tablet: not found.** Both Ratings routes use the same sheet, header and inset as the
  other pages, and in the look harness the Ratings sheet starts below the status bar. It needs the real app.
- **Tests on the PC:** `feature:journal` 243, `core:ui-components` 166, `app` 645, none failed; detekt clean for the
  three, no baseline changed; the app and its test APK build. No app test had to change.
- **Seen on the PC emulator** (look harness, tablet, Graphite, `/tmp/yabai-fix/j/seen/s3-*`): Sittings says 49 min with
  18 sittings of which 14 are over half an hour; the Ratings sheet; Days with headings that equal their sittings; a
  finished comic's reading log with one sitting, "Pages 1 to 24" and the starred finish.
- **Not verified:** the harness has no sitting over midnight, no reread, no untimed day and no overlap: those rules
  are covered by unit tests only. The phone was not looked at for this slice.

### Slice 4 · Columns that scroll on their own

The owner: "moving all columns together with one scroll is weird (lists, journal) - we need to make each column move
separately based on my swipes", and "yes, fix design system and everything".

**The design system first** (its own commit). `layout.md` has a section "Columns on a tablet": the header stays, a
swipe or fling moves only the column it starts in, each column piles, stops and keeps its place by itself, the screen
counts as scrolled when any column moved, the phone is unchanged. It names the screens that keep one scroll on
purpose (the Library's grid, book details, an opened list, search results, Journal Days). The pages `JournalScreen`,
`AppCardPile`, `ListsScreen`, `AppListFolder` and `AppLetterStrip` follow it through the generators, their mocks show
columns at different places, and the tablet scenes of the current prototype scroll each column by itself. The
sentences of 28 December ("One scroll position", "a short column waits") are gone. Not looked at by the Claude
session: the prototype in a browser (Codex reports it checked both themes, tablet and phone).

**4a · The Journal Overview.** Under the fixed header (period, arrows, switches, server tabs) the two piles are two
lists side by side, each with its own place (`JournalOverviewState.kt`, `JournalOverviewPlaces.kt`; the kit's
`AppCardPile` got an independent one-column mode). The same panels are in the same columns as before.
- **Choices made without the owner:** places are remembered for the last 12 periods of a visit, by the leading card
  and its offset; a first visit to a period starts both columns at the top; changing the server tab starts both at
  the top; when the window narrows to one column it opens at the card that led in the column touched last.
- **Review:** 7 findings, 2 called blockers, both about restoring places: the wrong card could lead after the window
  widened; both columns could flash to the top before returning. Fixed, six. **Left:** Open in Library from a book's
  page and back starts the Journal anew (period, view and places): the shell disposes the screen, as before this
  slice. The fix round was not reviewed again.
- **Tests on the PC:** `feature:journal` 258, `core:ui-components` 174, `feature:lists` 144, `app` 645, none failed;
  detekt clean; the app and its test APK build. New: `JournalOverviewPlacesTest`, `JournalOverviewStateTest`, more in
  `AppCardPileMetricsTest`. App tests changed to compile, not run: `LoopJournalPeriodsTest`, `LoopJournalReviewTest`,
  `LoopJournalListsWalkthrough`.
- **Seen on the PC tablet emulator** (look harness, `/tmp/yabai-fix/j/seen/s4a-*`): a swipe in the right column moved
  only that pile while the left stood (Graphite and Paper); the left taken to its last card while the right stayed;
  after Days and back, and after November and back, December's right column was where it was left; November opened
  with both at the top. What looks off: in Paper each column shows as a faintly paler band behind its cards.
- **Not verified:** how it feels under a finger (flings, a swipe across the gap, the short column); TalkBack order;
  rotation and 125% text collapsing to one column; "Remove animations"; the real app with its rail.

**4b · Lists on a tablet**

- **What changed for a user:** on a tablet the folders of Lists stand in columns that each scroll on their own, under
  the search field, the place tabs and the sort, which stay put. In All each place heads its column (Your lists,
  Grimmory, Kavita); a fourth place takes its heading under the shortest column. With one place chosen its folders
  are dealt row by row over the columns, Recent first in the first column, and the letter strip stays at the edge.
  Opening a folder and going Back leaves every column where it was. The phone keeps its single pile. The editor of a
  server shelf now says: "Books and comics stay in the order you add them. To rename or delete this shelf, use
  <server>." (asked for by the server lane).
- **Choices made without the owner:** a folder keeps its column for the whole visit, so nothing jumps sideways when
  the server answers; a new folder goes where row-by-row dealing would put it, and columns can be uneven until the
  screen is opened again; a place split over columns repeats its heading in each ("A to Z 117" twice); folders in
  neighbouring columns no longer line up by row; Read through and Hidden stand last in the first column.
- **Review:** 10 findings, 2 called blockers; fixed, nine. **Left:** the columns' places do not survive the system
  ending the app in the background (the route's state has no saved-state handle; not this slice's to add). The fix
  round was not reviewed again.
- **Tests on the PC:** see the checks below. Rewritten: `ListsPileGeometryTest`, `ListsDrawerTest`, `ListFlightTest`,
  `ListSyncWordingTest`, `AppFolderDrawerMetricsTest`, `AppListsCatalogDataTest`; new `ListsColumnPlacesTest`. App
  tests changed to compile, not run: `LoopListsDrawerTest`; new `LoopListsFixture` and the look harness
  `LoopListsLookWalkthrough` (asserts nothing).
- **Seen on the PC emulator** (`/tmp/yabai-fix/j/seen/s4b-*`): tablet, Graphite and Paper: three columns with their
  headings; a swipe in the Kavita column moved only it; the middle column taken to BookOrbit, with its heading under
  Grimmory's folders; Kavita chosen: Recent, then A to Z over the columns, the letter strip; a folder opened and
  Back, every column where it was. Phone, Graphite and Paper: the single pile as before.
- **What looks off:** a short column ends in empty space while its neighbours go on (the price of the choice); the
  repeated "A to Z 117" side by side reads as two lists; a column's heading scrolls away with it, so deep in Kavita
  nothing says which place a column shows; on the phone the last place tab is cut by the sort button until the row
  is swiped (as before this slice).
- **Not verified:** a finger on the glass (flings, the letter strip dragged, the folder's flight from a scrolled
  column); TalkBack order across columns; 125% text and rotation; the real app with its rail and a real server; the
  flight was not timed, on purpose.

### The checks before stopping (30 December 2026, `fix/4-columns`)

- On the PC, once: `testDebugUnitTest` and the four JVM modules, 3267 tests in 29 modules, none failed; detekt and
  `lintDebug` pass with no baseline changed (lint still shows three old warnings in `core:ui-components` files this
  lane did not touch); the app and its test APK build. No app test was run.
- Looked at on the PC emulator: Journal and Lists, tablet on its side and phone, Graphite and Paper for Lists and the
  tablet Journal; the phone Journal in Graphite only (`final-journal-phone-*`). The Journal's Days, Ratings and the
  reading log were looked at on the tablet only.
