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
| 4 · Highlights in the EPUB reader, kept on the device | not cut | | **not started:** the orchestrator was asked for the Room version (38 proposed) and did not answer in this run; the brief is drafted |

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

### Slice 4 · Highlights (not started)

The reader and the database are shared with the server work, so the orchestrator was to name the Room version first. Sent:
version 38 on top of 37 (no branch has taken 38 yet, `bookorbit/4-reading-state` included), one new table
`annotations`, and the reader files to touch (`EpubSelectionMenu.kt`, `ReadiumEpubNavigatorHost.kt`,
`EpubReaderChrome.kt`, `EpubNoteReturn.kt`, wiring in `EpubReaderEntry.kt`). No answer came during the run, so nothing
was cut. The brief waits in `/tmp/yabai-screens/brief-4.md` (a copy of its decisions: a highlight has its own UUID, the
book's key as progress has it, a CFI range worked out in the page and empty when that fails, the Readium locator as
JSON, text, note, colour by name, style, chapter title, created and changed, and four empty columns for a server: its
id, its change time, a sync state and a deletion time). `READER_FEATURES_PLAN.md` is unchanged.

## Not verified

- **The screens in the real app.** The look was the Journal alone in a test activity with made-up reading: no rail,
  dock or colour layer around it, no real library, no covers. The Year view of Days and a book with hundreds of
  sittings were not looked at.
- **App tests** were not run (the rule: build first). Added and compiled only: `JournalRhythmComposeTest`,
  `JournalSelectionComposeTest`, `JournalDaysComposeTest`, `JournalHeaderComposeTest`, `LoopJournalLookWalkthrough`.
  No existing app test had to change to compile.
- **Speed and feel:** nothing was timed; the emulator says nothing about the tablet. The reviewer's point about the
  pile's scroll anchor (slice 1) did not show on the emulator and wants a look on the device.
- **The design system's artifact** was not republished; the pages in `docs/design/system/` are regenerated in the branches.
- **Nothing on the owner's devices,** no real server, nothing for the iPhone. TalkBack and 200% text were checked by
  unit tests and the reviewer's reading only.
