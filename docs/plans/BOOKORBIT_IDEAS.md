# What yabai can take from BookOrbit

Research and a design proposal (track B of the BookOrbit work), 29 December 2026. **Every design choice is the owner's.**
Four ideas were built on Android the same day (ideas 3 and 4, part of 1 and 7): branch `screens/4-highlights`, nothing
merged, `SCREENS_FROM_BOOKORBIT_PLAN.md` on that branch. The pages `journal.html`, `book-log.html` and `highlights.html`
now show the built screens, with what is not built and what is proposed marked as such. Track A (BookOrbit as a server) is the orchestrator's `BOOKORBIT_PLAN.md`.

**The mockups: `docs/design/bookorbit-ideas/index.html`.** Eleven pages on the current look (`../loop.css`), phone and landscape
tablet, with a Graphite / Paper switch. Serve `docs/design` (`python3 -m http.server --directory docs/design`) and open
`/bookorbit-ideas/`. They are written by `build.py` in that folder. The first round's three sketches were drawn on Loop 1.0
and are gone; the long first version of this file is in git (`0c44c4ad`).

How a fact was learned: **live** = seen on the owner's BookOrbit 3.14.0 in the browser, looking only. **code** = read in
`bookorbit/bookorbit` at `v3.14.0`. **A** = tried by track A with an API key. **?** = not checked.

## For the owner

Decide when back; my recommendation is first in each line. Nothing waits on these but the screens themselves.

1. **Where the week, the goal and "next" live.** Recommended: a strip of three figures on the Library's colour plus a Now
   card on top of the Journal (`dashboard.html`, B and D). Drawn beside it: a Home of its own (C), and nothing new (A).
2. **What is built first.** Recommended: the book's reading log, then the Journal's Books and Days views.
3. **"Put down" as a state in the Journal's Books view.** Recommended: yes on BookOrbit (it has "abandoned"); on Grimmory
   and Kavita the book just leaves "Reading" when you say Not finished.
4. **The Notebook.** Recommended: a self-filling folder in Lists, like Finished; the other place is a fourth Journal view.
5. **The goal with two book servers.** Recommended: one goal, kept on BookOrbit, counting finishes from every server;
   not shown while BookOrbit is not connected.
6. **Audiobooks.** Recommended: not now. Worth its size only if your audiobooks move to BookOrbit.

## What else the Journal can show (29 December, the owner's question)

BookOrbit holds a lot about reading and the Journal shows little of it. What BookOrbit has and the Journal, with today's
build, does not. Every route below was called on the owner's 3.14.0 with the key, `GET` only (**live**); nothing was
changed. "On the device" means yabai can count it from the sessions and finishes the Journal already pulls, so it needs
no new call and is the same on Grimmory, Kavita and BookOrbit.

**Three questions, my recommendation first:**

1. **Count on the device, or show BookOrbit's own figures?** Recommended: count on the device, as the Journal does. The
   ready figures are open to a key today, but they cover BookOrbit only (about 15 of your 75 hours), and 47 statistics
   routes changed in three weeks.
2. **Which three first?** Recommended: Against last month, On the go, Records (drawn on `journal.html` as "proposed").
3. **Reading by device (phone, tablet).** Recommended: not now. Only BookOrbit keeps a device on a sitting; yabai would
   have to send a device name with each one, and Grimmory and Kavita would show nothing.

| # | What it shows | BookOrbit's route (all open to a key, live) | On the device | Grimmory, Kavita | Take |
|---|---|---|---|---|---|
| J1 | **Against last month or year**: time, days read, finished, a typical sitting beside the period before | `user-statistics/reading-year` (`previousTotalSeconds`) | yes | yes | first; small |
| J2 | **On the go**: every open book, how far, time left, which one waits | `user-statistics/nightstand` (percent, last read, time left, "stalled") | yes | yes | second; small |
| J3 | **Records**: longest sitting, day, book and run, fastest book | `reading-history/summary` (`records`), `reading-year` (`longestStreak`) | yes | yes | third; small |
| J4 | **Time by genre and author** | `user-statistics/genre-hours` | yes, from the books' genres | yes | after tidy genres: your BookOrbit has two; in the system as "not built" |
| J5 | **Pace** over the weeks or months | closed (`activity-details/pace`) | yes (the reading log counts it already) | yes | small; in the system as "not built" |
| J6 | **Time to finish** per finished book | closed (`activity-details/completion-speed`) | yes | yes | small; in the system as "not built" |
| J7 | **The goal** and "likely by the year's end" | `reading-year` (`goalBooks`, `goalReachedOn`; yours is not set); the projection widget is closed | the count yes, the number no | no place for the number | waits for question 5 above |
| J8 | **Where books stop**: started, a quarter, half, three quarters, finished | `user-statistics/where-you-stop` | yes, as a funnel | yes | after "put down" exists (question 3 above) |
| J9 | **Re-reads and how reads ended** (finished, skimmed, put down) | `reading-history/summary` (`rereads`, `outcomes`) | no: needs reads as records | no | with the reading log's second half |
| J10 | **By device and format** | `user-statistics/reading-calendar` (`parts`), `reading-timeline/calendar` (`devices`) | format yes, device no | format only | not now (question 3) |
| J11 | **Highlights on a day** in Days | `reading-timeline/days` (`highlights`) | once highlights are on a server | **?** | after highlights sync |
| no | Achievements, "reading DNA", a diversity score, the library's size | `achievements`, `dashboard/widgets/reading-dna`, `diversity-score`, `library-overview` | | | scores, not records |

Already in the Journal and not listed: hours by hour, days read, days in a row, rhythm, sittings, pages, ratings, finished,
most read, reading time by month. BookOrbit's counterparts (`reading-rhythm`, `session-length`, `finished-books`,
`reading-calendar`) answered too and show the same kinds of figures.


### Status: parked on 29 December

The owner parked the Journal proposals until the build of the four screens is done ("We'll discuss more after build is done"). Nothing here is decided or scheduled. To pick up:

1. The owner chooses among the four drawings below (comparison picker, All time, the year map, finished against every year) and the three before them (On the go, Records, and the plain Against panel).
2. Open points to settle first: three scopes on a phone, a full-width panel above the tablet's two piles, crowded labels with many years, and whether figures are counted on the device (recommended) or taken from BookOrbit.
3. A chosen panel goes into `docs/design/system/` first, then into the build plan.

### Second round, drawn on 29 December after the owner went through BookOrbit's panels

The owner compared twelve BookOrbit panels with the Journal and asked for four to be drawn. They are on `journal.html`, first section, marked Proposed; all four are counted on the device, so they work on every server.

| What | How it is drawn | Open point |
|---|---|---|
| Against another month or year | The J1 panel with chips: the period before, the same one a year back, "Other…" for any | Reading time exists only from the first recorded sitting; older years compare by finishes alone |
| All time | A third scope beside Month and Year: Finished and Reading time by year | Three labels beside Overview / Days are tight on a phone |
| The year as one map | A column a week, like a commit map, in place of the twelve small months; two halves on a phone, one row on a tablet above the two piles | A full-width panel above two piles is new to the Journal's layout |
| Finished against every year | This year's running count over the other years' lines; a tap on a year lights it | With many years the labels at the end crowd |

## Taken in from track A (the owner's answers, 29 December, `BOOKORBIT_PLAN.md`)

- **Grimmory, Kavita and BookOrbit side by side; nothing is removed.** So every idea is judged per server, the Journal
  counts over all of them as today, and the tablet rail in the mockups shows BookOrbit beside Grimmory and Kavita.
- **The server's rules stand:** finished at 98 %, no sitting under 10 seconds. The reading log shows what the server holds
  and does not apply a rule of its own; "Did you finish these?" stays, for finishes with no reading behind them.
- **Comics are grouped by series, per library.** The series ladder (idea 9) sits on that series page.
- **A BookOrbit list keeps its order of adding.** The Notebook and "Want to read" are folders that fill themselves, so
  they need no order from the owner.

## The answer

1. **yabai needs BookOrbit's records, not its statistics.** The Journal already counts on the device from sittings and
   finishes. Everything below is counted the same way, so it works on Grimmory too and a new device shows the same numbers.
2. **One Journal, three views** is how BookOrbit's four pages (Statistics, My Reading, Timeline, History) live together:
   Overview (how much, when), Days (what happened on a day), Books (what happened to a book). All three open the same
   **reading log** of one book.
3. **The reading log comes first.** It is the only place that fixes the record: Not finished, Read again, a wrong date, a
   doubled sitting. The owner's BookOrbit already shows doubled sittings and finishes with a date only (live).
4. **No Home.** A strip of three figures on the Library's colour and a Now card in the Journal are enough. BookOrbit's
   dashboard is a page of shelves, which Loop removed on purpose.
5. **Not for yabai:** achievements, challenges, Reading DNA, Discover, book requests, the character map.

## Every idea, in the order I would build

| # | Idea | Mockup | Needs from the server | Grimmory | Size per app |
|---|---|---|---|---|---|
| 1 | **Built in part** (read only: figures, line, sittings). A book's reading log: reads, sittings, pace, Not finished, Read again, change dates | `book-log.html` | reads as attempts: list, add, change, merge, remove (code; listing A) | one read, sittings only | medium |
| 2 | Journal › Books: reading, stalled, finished, put down | `journal.html` | the same reads | without "put down" | small |
| 3 | **Built.** Journal › Days: sittings per day, gaps, started and finished marks | `journal.html` | sittings (A) | yes | small |
| 4 | **Built**, but for the goal and where books stop. Journal › Overview: rhythm, sittings, days in a row, where books stop, one sentence per card | `journal.html` | sittings; "stop" needs reads | all but "stop" | small each |
| 5 | Goal for the year | `journal.html`, `dashboard.html` | one number in the user's settings (code; writing it **?**) | no place for it | small |
| 6 | Figures on the Library's colour, Now card in the Journal | `dashboard.html` B and D | nothing new | yes | small |
| 7 | **Built in part** (EPUB highlights, colours and notes, kept on the device). Highlights, notes and bookmarks kept on the server, colours | `highlights.html` | EPUB and PDF highlights, comic page notes, EPUB and PDF bookmarks (A) | **?** | part of `READER_FEATURES_PLAN.md` |
| 8 | Notebook: every mark from every book, a folder in Lists | `highlights.html` | the same | **?** | small after 7 |
| 9 | Series ladder: read, now, not yet, missing | `series.html` | volume numbers (both have them) | yes | small |
| 10 | What next: three picks with a reason, by the time you have | `series.html` | nothing; counted on the device | yes | small |
| 10a | Want to read: a self-filling folder in Lists | `lists.html` | the book’s status (code) | **?** | small |
| 10b | A filter kept as a folder | `lists.html` | nothing | yes | small |
| 10c | The last page: time it took, stars, next book, Not finished | `moments.html` | the same reads as idea 1 | stars and next only | small, with idea 1 |
| 10d | A highlight as a picture | `moments.html` | nothing | yes | small, after 7 |
| 10e | Home-screen widgets: the book, the week | `moments.html` | nothing | yes | small, twice (Android, iPhone) |
| 10f | An author's page | `lists.html` | nothing | yes | small; maybe |
| 10g | A word's meaning, kept in the Notebook | `moments.html` | the device's dictionary; BookOrbit's own **?** | yes | small; maybe |
| 11 | Year in review, On this day | `year.html` | nothing new | yes | small, after 1 to 4 |
| 12 | Who is this, Where you were (AI, no spoilers) | `companion.html` | the server's AI routes (**?**) | no | medium, last |
| 13 | Audiobook player, mini player, switch reading and listening | `listening.html` | audio routes (**?**) | no | large |
| no | Home tab, achievements, challenges, Discover, requests | `dashboard.html` C, `companion.html` | closed to other apps or the server's own job | | |
| no | Comics panel by panel | `moments.html` | panels found by the server (**?**) | no | large |

Sizes are my guess from reading the code, not measured. Read aloud is already in `READER_FEATURES_PLAN.md` (nothing built
there yet); BookOrbit adds only "listening counts as a sitting".

## What was seen on BookOrbit

- **Dashboard (live):** fourteen cards: currently reading with time left, goal, Pick for me, streak, Discover, authors, week,
  recently added, Time to read (15 min to 2 h), series, continue reading, a challenge, suggestions from outside catalogues.
- **My Reading (live):** eleven cards, each ending in one sentence: calendar, books finished, rhythm by weekday and hour,
  nightstand with stalled books, hours by genre, time to finish, where you stop, sitting length, reading against listening.
- **Timeline (live, new in 3.14.0):** days with sittings (time, book, from and to, device, length), gaps, "opened briefly",
  started marks, a month header. Days are counted in UTC until a time zone is set.
- **History (live):** reads with "2nd read", "finish date only", source, stars; filters finished, skimmed, abandoned.
- **A book's Reading Log (live):** status, dates, total time, sittings, pace, attempts, progress over time, edit and delete.
- **The dashboard's tray of spare cards (live, opened and cancelled):** Where were we (needs AI), On its way (requests),
  Want to read, Up next in series, a Collection as a shelf. Highlight of the day waits for a first highlight. Also on the
  page: Your authors ("15 unread of 16") and Continue listening.
- **Collections (live):** a plain list of folders with a count and "Custom order". yabai's Lists already do more.
- **A book's page (live):** tabs Details, Edit metadata, Files, Reading log, Highlights. Its body did not load on this look
  (the server was adding books); the Reading log tab was seen earlier the same day.
- **Notebook (live):** no page at `/notebook` and no link on the dashboard in the web app; only the Annotations page.
- **Series (live):** a bar of volumes with the read ones marked. **Annotations (live):** the page exists, the owner has none.
- **From code only:** highlights with colours and export, the Notebook with a daily review, AI recap and questions, read
  aloud, audiobooks with read-along, year in review, requests. Its phone apps are not public and were not seen.

## Which routes another app may call (code, 3.14.0)

- **Open to a key:** reading history and its summary, the timeline (31 days a call), a book's reading attempts (read and
  write), the statistics lists (year, calendar, day, rhythm, nightstand, finished, genre hours, where you stop, sitting
  length; all but "day" called live on 29 December), achievements, and the widgets library overview, "reading DNA",
  diversity score, long wait and neglected gems (live). Dashboard widgets as a batch is a `POST` (code; not called).
- **Closed (BookOrbit's own apps only):** single dashboard widgets (goal, streak, rhythm, highlight of the day, challenge),
  the year review, activity statistics, annotation colours.
- That is the second reason to count on the device: the closed ones are exactly the ready-made figures.

## Beside yabai's Journal

| | BookOrbit | yabai today |
|---|---|---|
| Hours, days read, finished, ratings per month and year | yes | yes |
| Day by day list of sittings | Timeline | no |
| One book's sittings and reads | Reading Log | no |
| Not finished, re-reads | yes | no |
| Goal, days in a row, rhythm, sitting length | yes | no |
| Works without the server's statistics | no | yes |
| The same on every server | no | yes |

The owner's BookOrbit holds far less history than yabai's Journal today (15 h against about 75 h, live), so the Journal
must keep counting from what yabai pulled, not from BookOrbit's totals.

## Not verified

- Writing the goal with a key, and the AI, audio, read-along and request routes: not tried.
- The statistics routes were called once each for the year 2026 and read for their shape only; their figures were not
  checked against yabai's Journal. Whether a session sent by yabai can carry a device name: not checked.
- The redrawn pages follow the emulator screenshots (`/tmp/yabai-screens/seen/`, made-up reading, the Journal in a test
  screen without rail and dock); the frame around them is drawn, not seen. The three proposed panels are drawings only.
- Highlights were not seen live (the owner has none); their mockup follows code and docs.
- Grimmory's side of highlights and bookmarks.
- The mockups were checked in a desktop browser only, the tablet frames at 80% size. Nothing was built or run in either app.
- The new pieces (marked "new" in the mockups) are not in `docs/design/system/`; one the owner takes goes there first.
