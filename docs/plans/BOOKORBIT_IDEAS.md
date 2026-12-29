# What yabai can take from BookOrbit: ideas, 29 December 2026

Research and a design proposal (track B of the BookOrbit work). Nothing here is built or decided; every design choice is
the owner's. Track A (BookOrbit as a server) is a separate piece; the orchestrator joins both in `BOOKORBIT_PLAN.md`.

The owner's question: "BookOrbit feels more advanced than Grimmory. What can yabai take from it and support itself?"
with a dashboard, reading rhythm and a reading goal as examples.

**How each fact was learned.** **code** = read in BookOrbit's public source (`bookorbit/bookorbit`, branch `main`, 29
December 2026; the owner's server runs 3.12.0, which is older). **docs** = its `docs/` folder. **Loop** = seen in yabai's
prototype `docs/design/loop-system/screens/Yabai.html`. **yabai** = read in yabai's code. **?** = not confirmed.
**live** = seen on the owner's own BookOrbit, **version 3.14.0**, in the browser on 29 December 2026, signed in by the owner,
looking only (the first version of this file was written before that, from code alone). The server had been 3.12.0 the same
morning; nothing below was seen on 3.12.0 or 3.13.0. Release `v3.14.0` is from 27 December and `main` was 18 commits ahead of
it, but none of them touches the Timeline, My Reading, History, the dashboard's routes or the reads of a book (checked
per file), so for these "code" is the code of 3.14.0. BookOrbit's iPhone and Android apps are not in its public
repository, so their screens were not seen at all; what follows is its web app and its server.

## The answer in short

1. **yabai does not need BookOrbit's statistics, only its records.** yabai's Journal already counts everything on the device
   from the sessions and finishes it pulls from the server (yabai: `JournalStateComputer`). Rhythm, days in a row, sittings,
   pace and time by genre can be counted the same way. They then work on every server that holds sessions with real times,
   and a new device shows the same numbers, because it pulls the same sessions. This matters twice: BookOrbit says its API
   may change, and several of its statistics routes answer only its own apps (below).
2. **Two things need a place on the server of their own:** the goal (one number) and reads of a book (each reading as its
   own record: started, ended, how it ended). BookOrbit has both. Reads are the most valuable thing to take: they also
   answer the open question "what the Journal calls finished" (`ANDROID_REVIEW_PLAN.md`).
3. **A dashboard does not need a new tab.** yabai's Library already opens on Continue reading with the time left (Loop).
   Three small cards there (This week, Goal, Up next) give the "one page for what matters" without a fifth place in the
   dock.
4. **Not recommended:** achievements, monthly challenges, "reading DNA" and scores. They are a different product from
   Loop's "the book leads".

Sketches, in Loop's Graphite look, phone and landscape tablet (open from disk; made-up numbers and Loop's fixture books):

- [1 · Today, at the top of the Library](../design/bookorbit-ideas/home.html)
- [2 · Goal, rhythm and sittings in the Journal's Year](../design/bookorbit-ideas/journal.html)
- [3 · Reads of a book, and "Not finished"](../design/bookorbit-ideas/reads.html)

## What BookOrbit has

All **code** unless marked. Types are in `packages/types/src/`, routes in `server/src/modules/`.

- **Dashboard** (`dashboard.ts`, web `client/src/features/dashboard`). A page the reader arranges from two kinds of blocks.
  - Shelves: continue reading, continue listening, want to read, up next in series, recently added, random, one
    collection, one smart filter.
  - Cards: days in a row, reading goal (with the year's finished books and a projection), currently reading (with time
    left), your week (seven days, the books of each day, last week for comparison), time to read (what fits a sitting),
    pick for me (longest wait, rated highly, short, next in series, want to read), your series (a stretch of each series
    around the current book, with missing numbers), your authors, highlight of the day, "where were we" (a recap written
    by an AI the server must have), on its way (book requests), long wait, neglected gems, library overview, year
    projection, reading rhythm, monthly challenge, reading DNA, diversity score.
- **My Reading statistics** (`my-reading-statistics.ts`, routes `user-statistics/*`), for a year or the last 12 months:
  totals against the period before, goal and the day it was reached, days in a row now and longest, days read; a calendar
  of days coloured by device, medium or format; **rhythm** as weekday by hour; "nightstand" (every open book, time left,
  "stalled" after 14 days); finished books by month; hours by genre, then author, then book; **where you stop** (of the
  books started, how many reached 25, 50, 75 % and the end, and which stopped where); **session length** (buckets, by
  week, and a "typical" sitting weighted by time, because short sync fragments outnumber real sittings).
- **Reading history** (`reading-history.ts`): one row per finished read, by month, with which read of the book it was,
  time, sittings, devices, that read's own rating, highlights made during it; a summary with re-reads, pages, average
  rating, records (longest book, most re-read, longest and fastest read), formats, and the goal. A read can be removed.
- **Reading timeline** (`reading-timeline.ts`): day by day, sessions joined into sittings (less than ten minutes apart),
  with progress from and to, device, milestones (started, finished, abandoned), highlights and notes of the day; a month
  summary. Sittings under a minute share one line.
- **Reads of a book** ("reading attempts", `books/:bookId/reading-attempts`): list, add, start a re-read, change, merge,
  delete. Outcomes: completed, skimmed, abandoned. Read statuses also include on hold and re-reading.
- **Year in review** (`year-review.ts`): the year as a story of cards, with a "reading personality".
- **Achievements** (`achievement.ts`): tiers, rarity, hints on how to earn the next one.
- **Notebook** (`notebook.ts`): every highlight, note, bookmark and review in one place, a daily review of ten, "on this
  day". **Book journal** (`book-journal.ts`): free notes on a book, tied to a place in it.
- **Ratings:** half stars (0.5 to 5), per read as well as per book; an optional seven-part score (CAWPILE).

### Which of it another app may call

- **docs** (`API_KEYS.md`, `APP_ATTESTATION.md`): API keys work on `/api/v1`; some routes answer only BookOrbit's own
  iPhone and Android apps, proven by the device ("app attestation"), and "attestation will stay".
- **code**, marked `@RequireAppAttest()`, so **closed to yabai:** the single-card routes for goal, days in a row, currently
  reading, rhythm, highlight of the day, monthly challenge and year projection; the whole year in review
  (`mobile/year-review`); `user-statistics/activity-*`; the reader's highlight colours.
- **code**, not marked, so **open as of today:** the dashboard's shelves and its card batch (`dashboard/widgets/batch`,
  which serves the same cards the closed single routes do; **?** whether that stays), `user-statistics/reading-year`,
  `reading-calendar`, `reading-day`, `reading-rhythm`, `nightstand`, `finished-books`, `genre-hours`, `where-you-stop`,
  `session-length`, `session-timeline`; all of `reading-history`, `reading-timeline`, `books/:id/reading-attempts`;
  the list of achievements.
- **The goal** is `readingGoal`, books a year, one number for every year, in the dashboard's settings (`DashboardConfig`).
  The web app saves its dashboard through `PATCH /api/v1/users/me/settings`, which is not among the routes refused to
  keys (code). **?** the exact field path for the goal, and that a key with write access may set it: not tried.
- The lesson: build on records (sessions, reads, progress, the goal's number), which track A needs anyway, and count on
  the device. A statistic taken ready-made from a route can be closed or changed under yabai.

## Seen on the owner's server (live, 3.14.0)

Looked at: the Dashboard, the Timeline, Statistics (Library Stats and My Reading), History, and one book's Reading Log.
Two view tabs were clicked (My Reading, Reading Log); nothing was set, edited or dismissed. "Customize dashboard" was not
opened. No book titles from the owner's library are named here.

- **Dashboard.** The page as it comes, in this order: Currently Reading (one book at a time of 10, time left, Continue),
  the year's Goal (books finished with their covers; "Set goal", since none is set), Pick for Me (one book with its reason,
  "Next in" a series, pages and "about 6h"; Start, Again), Streak (days in a row, the best, a heat strip of five months),
  a Discover shelf, Your Authors, Your Week, Recently Added, Time to Read (choose 15m, 30m, 1h or 2h and see how far each
  open book gets), Your Series, Continue Reading, a Challenge ("A genre new to you"), Get Started, and suggestions from
  Audible. Reading DNA, highlight of the day, neglected gems, reading rhythm and diversity score are in the code but not on
  this page; they are presumably in the tray of spare cards, which was not opened.
- **My Reading** (new in 3.13.0 by its release notes). Four figures (time, books finished with the goal, current streak and
  best, days read of days so far), then eleven cards, each with one sentence of conclusion under its title: reading
  calendar (a year of days, coloured by time, medium, device or format), books finished (a rising line), reading rhythm
  (weekday by three-hour block), on your nightstand (open books, time left, "Stalled"), where your hours go (genre, then
  author, then book), finished shelf by month, time to finish, where you stop, session length (typical sitting, share of
  time per length, week by week), how you read (devices), reading and listening.
- **History.** A year's reads by month, with chips for each year and quarter. Totals: reads, books, re-reads, pages, time and
  days read, average rating; bars by month split into first reads and re-reads; filters for finished, skimmed, abandoned.
  A row shows the day, the read's number ("2nd read"), when it started and how many days it took, sessions and time, where
  it was read, and its stars. A read with no start says "Finish date only". Share image and Export.
- **A book's Reading Log.** Status, started and finished (both can be changed there), total time, sessions, average
  session, active days, pace in percent an hour, last read; every session as a row (day, time, length, change, position
  reached, source) with edit and delete, and "3 days without reading" between them; the book's attempts; records; progress
  over time.
- **What the owner's data showed, for track A:**
  - The history there is thin: 15 hours and 44 days read in 2026, against the 75 hours and 165 finishes of yabai's
    Journal. It holds what came over from the book server; the comics read through Kavita are not in it.
  - An imported read (its origin says "migration") lists several sessions twice, the same minute and length. This looks
    like Grimmory's sessions without an id (`SERVER_CHOICE_NOTES.md`) carried over by the import. Not looked into further.
  - Three finishes of one April day stand in History as "Finish date only", with no sessions: the same doubtful finishes
    `ANDROID_REVIEW_PLAN.md` lists. So they are on the server too, and "Did you finish these?" (idea 1) has real cases.
  - 109 of the year's 130 sittings are under 15 minutes, and 24 of 26 books started this year stopped before a quarter.
    Short fragments and opened-then-closed books dominate, which is why a typical sitting must be weighted by time and why
    "opened briefly" should not count as reading a book.
  - Days are counted in UTC until the account chooses a time zone (a notice on the Timeline offers the browser's zone). A
    reader who reads past midnight gets different days in BookOrbit and in yabai until that is set. The owner's is not set.
  - The Dashboard's goal card said 5 books finished; My Reading and History, minutes later, said 7. The libraries were
    still being scanned and other work was writing to the server at the time, so which is right was not settled.
  - While these pages were only being looked at, achievement notices appeared on three of them and the bell's count rose
    from 13 to 26. Nothing was clicked on them. Achievements are awarded by the server as data arrives; whether showing a
    notice marks it as seen on the server was not checked.

## The Timeline and My Reading beside yabai's Journal

The owner's question on updating to 3.14.0: it adds something very like the Journal. That is the **Timeline** ("A Timeline of
everything you read", new in 3.14.0 by its release notes; code `reading-timeline`, web `client/src/features/reading-timeline`;
live at `/timeline`). With My Reading (3.13.0) and History it covers the Journal's ground from three sides.

**What the Timeline is (live, 3.14.0).** One long list of reading days, newest first, under month headers with the month's
time and days read. A day shows its total and its sittings: the time of day, the book, where it got to ("31% to 34%"),
where it was read (Web, the Android app), reading or listening, and the length. Sittings under a minute fold into "Opened 1
book briefly". Between days stands "16 days without reading". A day also carries "Started" and finished marks and the
achievements earned. Above the list: a calendar to jump by, a search by book, filters, Export, and Add session. A session
can be edited, moved to another book or deleted; two attempts can be merged (release notes; the dialogs were not opened).

| | BookOrbit: Timeline, My Reading, History (3.14.0) | yabai: Journal (Loop, 0.64.2) |
|---|---|---|
| Shape | Three pages and a tab on each book; a list of days is the centre | One page for a month or a year; panels with one figure each are the centre |
| Reading time | Per day, month, year; against last year | Per month and year; average per reading day |
| By hour | Weekday by three-hour block | Hour by hour with the peak hour; no weekdays |
| Days read | A year of days, coloured four ways; days in a row | A month as a calendar with finishes marked; a year by month; no days in a row |
| A day | Sittings with time of day, progress from and to, device | A sheet per day with its books |
| Gaps | "16 days without reading" | Not shown |
| Pages | A year's total only | Pages by day, the best day, pages by books and comics |
| Finished | By month, with the read's number, days taken, source; skimmed and abandoned apart | A pile of covers with date and stars; a book finished twice counts in each period |
| Books and comics | Reading against listening; by file format | Books against comics throughout, each with its own time, pages and days |
| Ratings | Stars per read, in the History rows; an average | A panel of its own: the spread of ratings, "Waiting for a rating", rate and review in place |
| Most read | Hours by genre, author, book | Counts by author, genre, tag, and for comics by writer and penciller |
| Lists | Not there | Finished lists |
| Open books | Nightstand: time left, stalled | "What you read" in the period; open books are in the Library |
| Where books stop, time to finish, session length, devices | Yes | No |
| Goal | Yes | No |
| Correcting the record | Add, edit, move and delete a session; merge reads; change start and finish | Remove a book's journal entry; nothing finer |
| Export, share | Export, a share image | No |
| Sources | Its own server only | Kavita, Grimmory and files on the device in one Journal; works without a connection |

**What it shows that the Journal lacks:** weekdays in the rhythm, days in a row, gaps, sittings as such (joined sessions,
with the device), where books stop, time to finish, session lengths, hours by genre, the goal, re-reads as their own
rows, "stopped early", and above all the means to correct a wrong session or finish.

**What the Journal has that it lacks:** pages (per day and in all), books against comics as a split through every figure,
the ratings panel with what still waits for a rating, comic credits in Most read, finished lists, a Month that is a page
of its own and not a filter, several sources in one place, and one calm screen in place of three busy ones. BookOrbit's
pages state a conclusion in words under each card's title ("Most reading happens 4 PM to 7 PM"); the Journal has the peak
hour and nothing else of the kind, and it is worth taking.

**What it is built on (code).** Reading sessions (start, end, seconds, progress change and end position, the app or device,
read or listen, and the read they belong to), reads of a book (start, end, outcome, origin), progress, ratings per read
and per book, highlights and notes with their dates, achievements. Days are cut in the account's time zone, and a session
past midnight is split between two days. Sittings are sessions of one book less than ten minutes apart.

**Could yabai's Journal be filled from the same data? Yes, nearly all of it.**

- Reading time, By hour, days read, finishes with their dates, what you read, a book's history: from sessions and reads.
  `reading-timeline/days` gives whole days with their sessions, 31 days a call with a cursor, and `reading-timeline/calendar`
  gives every day and month at once, so a new device can rebuild a year in about a dozen calls (code: both routes are not
  closed to other apps; neither was called with a key).
- Ratings: yes; BookOrbit has half stars and a rating per read.
- **Pages are the gap.** A BookOrbit session carries percent, not pages. The Journal's pages would be the book's page count
  times the percent read. On the owner's server the page count is missing on 3,931 books (live, Library Stats), which is
  exactly the number of CBZ files: no comic has one in its details. For comics the count would have to come from the pages
  route (`cbz/files/{id}/pages`) or from yabai's own count on opening.
- Books against comics: from the library a book is in or its format; BookOrbit itself has no such split.
- Finished lists and the review text: lists are track A's question (collections); the personal note was not read.
- The other way round: sessions yabai sends would show in the Timeline. The source label there names BookOrbit's own
  apps and the web; what a session sent with an API key is labelled as was not checked.

So the Journal can stay the Journal and take its figures from BookOrbit; what yabai should borrow from the Timeline is
the list of days with gaps and sittings (as a second view of a month), and a way to correct a session or a finish.

## What yabai has

- **Journal** (Loop, yabai). Month and Year. Panels: reading time with By hour and the peak hour, days read as a calendar
  with finishes, ratings, pages by day, finished, what you read (time and days per book); then Books & comics, Most read
  by author, genre and tag (by count), Finished lists, Earlier periods. A day opens as a sheet; a book has its history
  (sessions) and its rating and review. On a tablet the panels stand in two columns beside the rail.
- **Missing against BookOrbit** (yabai: no code for any of it): a goal, days in a row, rhythm by weekday, session lengths
  and pace, time by genre, where books stop, re-reads as separate reads, "stopped early", a year in review.
- **Library** (Loop). Phone: the source, Continue reading with page, percent and time left, In progress and Finished as a
  strip, then All titles. Tablet: a pane with Continue reading and the In progress covers, beside the grid. So half of
  BookOrbit's dashboard is already the top of the Library.
- **Lists** (Loop): server lists and yabai's own, in a folder view. BookOrbit adds nothing here except shelves on the
  dashboard built from a collection, which the Library's strip could show later.
- `ROADMAP.md`, "Ideas without a date" already asks for a Journal mockup of session lengths, pace, time to finish, time by
  genre and the per-book reading log. Sketches 2 and 3 are a first answer to it.

## The ideas

"Servers" says where the data lives, by the owner's rule (a statistic only the device knows is lost on a new device).
BookOrbit and Grimmory hold sessions with the client's real times; Kavita holds only its own clock's times and loses
reading without a connection; local files have no server at all (`SERVER_CHOICE_NOTES.md`). Cost is a guess from the
size of similar work: S = days for one app, M = about a week, L = more. The iPhone repeats each (Codex writes it).

| # | Idea | Data it needs | BookOrbit | Grimmory | Kavita | Local files | Where in yabai | Android | iPhone |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Reads of a book**: each reading its own record; re-read; "Not finished"; "Did you finish these?" | A record per read: start, end, outcome | Yes (code) | One finish date only (code, not read to the end); re-reads **?** | No: a flag at the server's time | Device only | A book's history; the Journal's Finished | M, with track A's finish sync | M |
| 2 | **Today in the Library**: This week, Goal, Up next beside Continue reading | Sessions (week), goal, series order | Yes | Yes; series order is by name only | Week is rough; series yes | Week on the device; no series | Top of the Library (phone), its pane (tablet) | M | M |
| 3 | **Reading goal** with pace and projection | One number per reader; finishes with dates | Number on the server (code, **?** write) | No place found for the number (**?**) | No place | Device only | Journal Year; the Library card | S, plus the number's sync | S |
| 4 | **Rhythm**: weekday by hour | Sessions with real start and end | Yes | Yes | Rough | Device only | Journal, after Reading time or behind its Details | S | S |
| 5 | **Sittings**: typical length, buckets, longest | Sessions | Yes | Yes | Rough | Device only | Journal | S | S |
| 6 | **Days in a row**, now and longest | Days read (yabai has them) | Yes | Yes | Rough | Device only | Journal; the This week card | S | S |
| 7 | **Where books stop**: stalled books, how far each got | Progress and last-read date | Yes | Yes | Yes | Yes | Journal, a row "Stopped" | S | S |
| 8 | **Hours by genre and author** (today: counts) | Sessions and book metadata | Yes | Yes | Rough | Device only | Journal, Most read | S | S |
| 9 | **Pace and time to finish** per book | Sessions with progress | Yes | Yes | Rough | Device only | The book's page and history (the Library hero already shows time left) | S | S |
| 10 | **Year in review**: the year as a few cards, to share | Everything above | Counted by yabai (BookOrbit's own route is closed) | Yes | Rough | Device only | Journal Year, in December and January | L | L |
| 11 | **All highlights in one place**, highlight of the day | Highlights and notes | Yes (code) | Yes (code) | Yes, books (routes only) | Device only | After the reader features exist | — | — |
| 12 | **Pick for me**: longest wait, short, next in series | Library data, ratings | Yes | Yes | Yes | Yes | The Library, later | M | M |
| 15 | **Correct the record**: edit or delete a session, change a start or finish date | Sessions and reads that can be changed | Yes (live: the Reading Log's rows; code) | **?** | No | Device only | A book's history | S to M | S to M |
| 13 | Achievements, challenges, reading DNA, scores | Sessions; awards stored on the server | Yes (list open, celebrations closed) | No | No | No | Not recommended | — | — |
| 14 | "Where were we": an AI recap of the book so far | The server's AI | If set up on the server | No | No | No | Not recommended now | — | — |

Notes on the rows:

- **1 · Reads.** Today a finish in yabai is "the last page was on screen", and it cannot be taken back; 12 of the year's
  165 finishes are doubtful (`ANDROID_REVIEW_PLAN.md`). With reads as records: a finish is a record the reader can remove
  or turn into "stopped early" (BookOrbit: `abandoned`), the server holds the answer, and every device agrees. "Did you
  finish these?" (already proposed in that plan) asks once about finishes with almost no reading time and no rating. A
  re-read stops overwriting the first reading's dates. Each read can carry its own rating on BookOrbit; whether yabai
  shows that is a choice. On Grimmory the same screens work with one read per book; on Kavita "Not finished" can only
  mark the book unread.
- **2 · Today.** It replaces nothing and adds no tab. On a phone it costs about 290 points between Continue reading and
  In progress (the fallback: one row of three chips, about 90 points). On a tablet it takes the place of one row of In
  progress covers in the pane. "Up next" is the next book of the series last finished or being read; for comics and
  manga it is the most useful of the three. The alternative, a Home tab of its own, would be a fifth place in the dock
  and would split "what am I reading" between two screens; not recommended.
- **3 · Goal.** BookOrbit's goal is one number, not one per year, and counts each book once (re-reads are extra). yabai
  would do the same. The goal is only as honest as the finishes, so it should come after or with idea 1. On Grimmory and
  Kavita the number has no server home found; there it would live on the device and be lost with it. Say so in the
  setting, or offer the goal only where the server can hold it: the owner's call.
- **4 to 6 · Rhythm, sittings, days in a row.** Counted on the device from sessions the Journal already keeps. Two things
  worth taking from BookOrbit's way of counting: sessions less than ten minutes apart are one sitting, and the "typical"
  sitting is weighted by time. The roadmap's open question "does idle time count" belongs here; BookOrbit caps a
  session's seconds at the span between its start and end and drops sessions under ten seconds (`SERVER_CHOICE_NOTES.md`).
  Since 0.64.2 a day with only marked-as-read books is not a day read; days in a row must follow the same rule.
- **7 · Where books stop** needs no sessions, so it is right on every source, Kavita and local files included.
- **10 · Year in review** is the largest piece and the most seasonal. It reads well in a year's last weeks; it can wait
  for next December.
- **13.** BookOrbit's achievements include rewards for devices used and library size, and its challenges push a book a
  month. Loop's rule is "the book leads" and "never add decorative artwork". The owner may still want days in a row
  (idea 6), which is the calm part of it.

## Ranked short list

1. **Reads of a book and "Not finished"** (idea 1, sketch 3). It fixes a known fault in the Journal, and everything that
   counts finishes (the goal, the year) depends on it. It belongs in track A's work on finish dates.
2. **Rhythm, sittings and days in a row in the Journal** (ideas 4 to 6, sketch 2). Small, no new server calls, right on
   BookOrbit and Grimmory, and it is the Journal mockup the roadmap asks for.
3. **The goal** (idea 3, sketch 2), once the server can hold its number and idea 1 is in.
4. **Today in the Library** (idea 2, sketch 1), built from pieces 2 and 3, so it comes after them.
5. **Where books stop, hours by genre, pace** (ideas 7 to 9): small additions to pages that exist. With them, two things
   seen on the live Timeline: a month as a list of days with gaps and sittings, and one sentence of conclusion per panel.
   Correcting a session (idea 15) goes with idea 1.
6. **Later:** year in review; highlights in one place (after `READER_FEATURES_PLAN.md`); pick for me.
7. **No:** achievements, challenges, scores; the AI recap.

## What this needs from track A

- Sessions for the whole account in one pull, not book by book. BookOrbit has `reading-timeline/days` (31 days a call,
  with a cursor) and `user-statistics/session-timeline` (code; not tried). Without it a new device must ask per book.
- Reads: `books/:bookId/reading-attempts` read and written, and which read a session belongs to (`attemptId` on a
  session, code).
- The goal's number: where exactly it is stored and whether a key may write it.
- The rating's scale: BookOrbit has half stars; yabai keeps a whole number (yabai: `ItemJournalEntry.rating: Int?`; what
  scale it stands for was not checked), and Loop already draws 4.5.
- Series order for "Up next" (`up-next-in-series` exists as a dashboard shelf, open; yabai can also count it itself).

## Open questions for the owner

1. Is the dashboard right as three cards in the Library (sketch 1), or do you want a Home screen of its own?
2. The goal: books a year only, or also hours or pages? Offer it on servers that cannot store it?
3. Reads: show a rating per read, or keep one rating per book?
4. "Did you finish these?": is the rule "no rating and almost no reading time" the right one to ask about?
5. Do days in a row belong in yabai at all, or is that already too much of a game?
6. Does idle time count in a sitting (the roadmap's question)?

## Not verified

- Live, only the web app on 3.14.0 was seen, on a wide window; not its phone layout, not its own phone apps, not the
  dashboard's editing mode, no dialog that changes anything.
- Every "open" route was judged by the missing `@RequireAppAttest()` mark in `main`; no call was made with a key. Whether a key needs a permission for the statistics routes was not checked.
- Grimmory: where a goal could live; whether a second finish of a book keeps the first.
- Costs are estimates; nothing was measured or built. The sketches were looked at in a browser at phone and tablet size,
  not beside the running app.
