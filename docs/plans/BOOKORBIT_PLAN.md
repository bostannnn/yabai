# BookOrbit in yabai

29 December 2026. Research and a plan. **Nothing is built; nothing is built before the owner's yes.**
Two tracks: the server (this document, track A) and what yabai's screens can take from BookOrbit (track B, the
section "Screens" at the end, left for the orchestrator).

The rule that decides (the owner, 29 December 2026): **the server is the source of truth, yabai pushes and pulls; a new
device must rebuild everything from the server.**

Evidence marks used below: **tried** = sent to the owner's BookOrbit on 29 December 2026 with an API key;
**code** = read in BookOrbit's source (tags `v3.12.0` and `v3.14.0`); **docs** = its README or `docs/`; **?** = not
confirmed. The owner's server ran 3.12.0 when the tests began and 3.14.0 a few minutes later (it was updated in
between), so most things were tried on 3.14.0.

## The answer

1. **Both: books and comics.** Every route yabai needs answers a third-party key, for EPUB, PDF and CBZ alike. None of
   them is among the routes closed to other apps.
2. **BookOrbit meets the owner's rule better than Kavita or Grimmory**: sessions with the client's times and an id,
   finish dates, re-reads as their own entries, half-star ratings, highlights, notes and bookmarks, collections. Four
   limits are real and listed under "What it cannot do".
3. **Kavita's job for comics can move.** Series, numbers, "next in series" and pages one by one work on the owner's
   Comics and Manga libraries. What does not carry over is Kavita's reading history and lists: that is a piece of work
   of its own (slice 7).
4. **Before the first line of BookOrbit code only one small prerequisite is needed** (the sign-in store's safe write,
   R5a). R15 is not needed when yabai signs in with an API key. R5b is needed for the switch from Grimmory, not for the
   first connection.
5. **The price is watching its updates.** In three weeks (3.12.0 to 3.14.0) no reading route broke, 47 other routes
   were removed or renamed. yabai can notice an update before it hurts (see "The API is not stable").

## What was tried on the owner's server

The server: three libraries, Books (2,200 books: 2,160 EPUB, 40 PDF), Comics (2,849 CBZ when counted; its first scan
was still adding files) and Manga (892 CBZ). 565 series. One user.

| Thing | Result | Evidence |
|---|---|---|
| Sign-in with an API key | `X-Api-Key: bok_…` on every call. `GET /auth/me` says `authenticationMethod: "api_key"` and the key's permissions. The owner's key reads and writes and may download | tried |
| What the key needs | Made under Settings > You > API keys: access **Read and write**, the libraries yabai should show, and one extra permission, **Download books** (`library_download`), for whole files. Nothing else: lists, covers, comic pages, EPUB content, progress, sessions, status, ratings, highlights, bookmarks and collections asked for no permission. No call in these tests answered 403 for a missing one. A key expires after 90 days unless set otherwise | tried, docs |
| Server version and identity | `GET /app-info`: version, a stable `instanceId`, and `features`, a list of capability names that is only ever added to. `GET /server-identity` needs no key: `product: "bookorbit"`, `protocolVersion: 1` | tried, code |
| Libraries | `GET /libraries`: id, name, book count, cover shape, the percent at which a book counts as finished (98 here) | tried |
| All books | `POST /books/query` (every library at once) or `POST /libraries/{id}/books`, 200 a page, sorted as asked. A card carries title, authors, series, number, unit, files with format and size, ISBN, rating, read status with its dates, percent read. **5,941 books came in 6 seconds and 6.5 MB** (31 calls from the Mac; says nothing about the tablet) | tried |
| Series | `GET /series` (565), `/series/{id}/books` with counts per unit and gaps, `/series/{id}/books/{bookId}/next` | tried |
| Volumes, chapters, issues | Each book in a series has a number and a unit: volume, chapter, issue or none. Manga: 891 of 892 are volumes. Comics: 2,828 of 2,849 have **no unit** but all but 3 have a number; 16 are issues, 5 volumes | tried |
| Whole file | `GET /books/files/{fileId}/download`, byte ranges and an ETag (the file's hash), so a download can resume | tried |
| Comic pages | `GET /cbz/files/{fileId}/pages` gives the count, `/pages/{n}` a page, numbered from 0. The page comes as it is in the archive (1988x3056, 1 to 4 MB each here); there is no size parameter | tried, code |
| Covers | `GET /books/{id}/thumbnail` (390x600, 60 KB, cacheable for a day) and `/cover` (full size) | tried |
| Progress | `PUT /reading-progress`, up to 25 files a call: percent, EPUB CFI or page. `editedAt` decides which of two writes wins (an older one comes back `superseded`). **The stored time is the server's, not the client's** | tried |
| Sessions with client times | `POST /books/files/{fileId}/sessions` with `sessionId`, `startedAt`, `endedAt`, `durationSeconds`, `endProgress`. Stored as sent. The same id sent twice is stored once. Under 10 seconds: answered 204 and **dropped**. Seconds are cut to the span between start and end. `source` may be `android`, `ios` or left out; anything else is refused | tried |
| Finish date | `PATCH /books/{id}/status` with `status`, `startedAt`, `finishedAt`. **Stored as a day**: the hour sent was dropped | tried |
| Re-reads | Reading attempts: each read is its own entry with start day, end day and outcome (completed, skimmed, abandoned). `start-reread` opens a second one; a past read can be added with its dates. A session joins the attempt open when it arrives | tried |
| Rating | `PATCH /books/{id}/personal-rating`, half stars from 0.5 to 5 (`ratingExact`; `rating` is the rounded one) | tried |
| A note on the book | `PATCH /books/{id}/personal-note`, up to 10,000 characters | tried |
| Highlights and notes | `POST /books/{id}/annotations`: an EPUB range (CFI) with text, colour and note; a PDF page with rectangles; or a note on a comic page. Edit and delete work. A delete goes to a trash; `DELETE /annotations/{id}` empties it. Created at the server's time | tried (EPUB, comic page), code (PDF) |
| Bookmarks | `POST /books/{id}/bookmarks`: an EPUB place, or since 3.14.0 a PDF page. **A comic page is refused** ("Page bookmarks require a PDF book file") | tried |
| Collections | Create, add, remove, delete. One collection mixes books and comics from different libraries. **It keeps the order books were added in** (also inside one call); a book removed and added again goes to the end. There is no call to reorder the books | tried, code |
| Want to read | A read status, `want_to_read`, beside `on_hold`, `rereading`, `skimmed`, `abandoned` | code (status write tried with `read` and `unread`) |
| What changed since a time | **No such filter.** Books sort by `updatedAt` (the book's data, not its reading state) and by `lastReadAt`; a status carries its own `updatedAt`. Books that left the server show only as missing from the full list | tried, code |
| All reading history at once | `GET /reading-history`: every finished read, 200 a page, with dates, sessions, seconds and that read's rating. Sessions for everything: `GET /user-statistics/session-timeline?year=&week=` (one week a call) and, since 3.14.0, `GET /reading-timeline/days` (31 days a call, with a cursor; 86 sessions came in the first) | tried |

## What it cannot do

- **A finish has a day, no hour.** The Journal's "Finished 23:58" has to come from the last session of that read.
- **A position's time is the server's.** Offline reading pushed later is dated at the upload. Sessions keep their real
  times, so the Journal is not affected; "last read" order on another device is.
- **Sessions under 10 seconds do not exist** on the server. yabai must treat them as sent and not show them, or a new
  device will disagree with the old one. This touches the open question "what the Journal calls finished" (the 12 and
  16 second sessions of 29 December would not be stored at all).
- **Saving a position starts a read.** The first progress write turned an unread book into "reading", dated today, and
  opened a reading attempt (tried). So a book opened by mistake in yabai is "started" on the server. A book counts as
  finished at 98 % (the library's setting), by the server's own rule.
- **A list's order cannot be changed in place.** A reordered yabai list would have to be emptied and filled again.
- **Smart collections cannot be read**: their books answer only the official apps.
- **A listed session does not carry the id it was sent with**, only the server's number. yabai matches by file and
  start time when it pulls.

## Routes closed to other apps

`docs/APP_ATTESTATION.md` (docs) and `modules/app-attest` (code): a route marked `@RequireAppAttest()` answers only the
official iOS and Android apps, proven by the phone's secure hardware. An API key is refused there outright
(`API_KEY_ROUTE_FORBIDDEN`). In 3.12.0 and in 3.14.0 alike **46 of about 1,050 routes** are closed:

- the dashboard's widgets (currently reading, streak, goal, highlight of the day) and the year in review;
- the activity pages of `user-statistics` (calendar, a day's detail, pace, session patterns);
- the notebook hub and the per-book journal (`books/{id}/journal`);
- the books of a smart collection (`smart-scopes/{id}/books`);
- annotation colour names, celebrations, read aloud with captions, the watch download;
- the AI features (story guides, reading help, photo and shelf matching, locating text).

Nothing on this list is needed for a library, reading, progress, sessions, history, ratings, highlights, bookmarks or
collections. It does limit track B: yabai cannot show BookOrbit's own statistics pages, it has to compute its own from
sessions and history, as it does today. A key also cannot manage keys, sessions of the account or passwords (docs).

## The API is not stable: what that means

The README (docs): "Backwards compatibility is maintained for released official apps, but the API is not currently a
stable public integration surface, and compatibility with third-party clients is not guaranteed."

What three weeks looked like (code, route tables of 3.12.0 and 3.14.0 compared):

- No route yabai would use was removed or changed shape. Things were added: PDF page bookmarks, editing and moving
  sessions, merging attempts, `reading-timeline`.
- 47 routes went away or were renamed, all in library statistics, personal statistics charts and story guides. The
  personal statistics kept `session-timeline` and lost most of its other open routes.
- The closed list did not grow.
- The owner's server changed version while it was being tested. Nothing announced it.

The release notes of 3.13.0 and 3.14.0 (docs) list features and name no change to the API and no removal; the 47
routes went without a word. 3.14.0's "Timeline of everything you read" is the `reading-timeline` module: `days` (a
page of reading days, each with its sittings, their start, end and seconds, the day's finishes and re-reads as
"milestones", highlights and achievements), `calendar` and `days/{day}`. It is open to a key and is the best single
call for the Journal on a new device (tried: `days` and `calendar`).

So the routes the official apps depend on are the safe ones, and yabai stays on those. A breaking update is still
possible at any time. How yabai notices and what it does:

1. **Read `GET /app-info` at every sync.** Keep in the app the newest version yabai was tested with. A newer server is
   not an error; it is remembered.
2. **Ask for features by name**, never by version number: `features` is append-only by the project's own rule (code).
   Use `reading-timeline` when it is listed, the weekly call when not.
3. **Decode leniently** (unknown fields ignored, new fields optional), with `LenientJson` from `core:network`.
4. **When a known route answers 400, 404 or an unreadable body on a server newer than tested:** say so in Settings
   ("BookOrbit was updated to 3.x; yabai was tested with 3.y"), keep reading from what is on the device, and **hold
   the unsent queue instead of dropping it**. Never guess a new shape.
5. **A contract check outside the app**: a script that runs the read routes yabai uses against the owner's server and
   compares shapes with fixtures kept in the repo. Run it before a yabai version and after a BookOrbit update. The
   fixtures also feed the pretend server of the walks and the iPhone's parity tests.
6. Optional, the owner's choice: pin the server's Docker image to a version instead of following the newest, and
   switch on `SWAGGER_ENABLED=true` so two versions' API descriptions can be compared (docs; not tried).

Other risks, unchanged from the notes: one author wrote nearly all of it; eight months old; 795 open issues.
Licence: AGPL with additional terms for copies and modified versions of BookOrbit. yabai only calls it over HTTP and
copies no code, so they do not reach yabai; the pretend server must be written from yabai's own fixtures, not from
BookOrbit's source. (A reading of the licence, not legal advice.)

## Books, comics or both, and how it maps

Both. One `SourceType.BOOKORBIT` with one sign-in; the user ticks which of its libraries yabai shows, as with Kavita.
That also covers the time of moving: BookOrbit for Books while comics still come from Kavita, or everything from
BookOrbit.

| BookOrbit | yabai |
|---|---|
| Library | A library of the source (`remoteLibraryId`) |
| Book with one primary file | `ReadableItem`: `remoteId` = book id, `remoteFileId` = file id. Progress and sessions go by file, status, rating, notes and attempts by book |
| EPUB, PDF | A book; opened from the downloaded file, as with Grimmory |
| CBZ, CBR | A comic; pages streamed, or the downloaded file. CB7 only streamed (yabai has no CB7 reader); the owner has none |
| Series, number, unit | `ComicMetadata` and a series grouping of its own (`bookorbit:series:{id}`) |
| No unit, has a number | An issue in a comics library ("#12"), a volume where the library is all volumes. To decide with the owner's eyes on the Comics library: 99 % of it is in this case |
| No unit, no number (specials, annuals) | Last in the series, as the server orders them (code) |
| Read status with dates | Finished, started, Want to read (`want_to_read`). `on_hold` has no twin: yabai's Stalled is worked out from dates, not stored |
| Reading attempt | One finish in the Journal; a re-read is a second one |
| Collection | A server shelf (`SERVER_SHELVES`); mixes books and comics |
| Rating 0.5 to 5 | yabai's rating; the half star has to survive the round trip |

Not mapped: several files per book (none on the owner's server; yabai takes the primary one), linked editions,
audiobooks, magazines, smart collections.

**One thing does not fit today's code.** A server either groups everything into series (Kavita) or nothing (Grimmory):
`SourceProfile.seriesGrouping` is one fact per server. BookOrbit needs series for Comics and Manga and probably a flat
list for Books (615 of its 2,200 books sit in 143 series, as in Grimmory). Choices for the owner: (a) group every
BookOrbit library by series, books too; (b) make grouping a fact of the library, which is a refactor of the profile
and of `LibraryDerivedStateComputer`; (c) flat for all, and comics lose their series. (b) is the right shape and the
largest.

## One book server at a time

The owner's choice: Grimmory or BookOrbit, not both.

**In code.** Both stay as servers the app knows. The rule lives in one place, a small policy in `source:core`
("these servers exclude each other"), read by the sign-in flow; not a `when` in `app`. Connecting the second one
offers "Switch from Grimmory" instead of a second sign-in. Kavita is outside the rule: it can stay beside either
while comics move. Ids do not collide, because an item id starts with its server (`grimmory:item:7`,
`bookorbit:item:7`).

**For the user who switches.** yabai finds each Grimmory book among BookOrbit's:

1. **Path.** BookOrbit gives a file's path only in the book's detail (`absolutePath`), not in the list: one call per
   book, once (2,200 calls for the owner). yabai keeps no path of a Grimmory book, and the two servers may mount the
   folder under different names, so the match is on the path's tail (folder and file name), read again from Grimmory
   during the switch.
2. **ISBN.** In BookOrbit's list (`isbn13`: 1,680 of 2,200 here). yabai does not keep ISBNs, so they too are read
   from Grimmory during the switch.
3. **Title and author**, only when exactly one book matches.

A book that matches carries over what lives on the device: the downloaded file (checked by size, else downloaded
again), membership in yabai's own lists, reader settings for that book, and the Journal's rows until the first pull
from BookOrbit replaces them. A book that does not match is listed for the user, never guessed. **Unsent progress,
ratings and sessions go to Grimmory once and are dropped if that fails; they never go to the new server** (the
owner's R5b rule of 28 December).

**What the server already did.** BookOrbit has its own import from Grimmory (docs). On the owner's server it seems to
have run on 9 December: 34 collections, 8 finished reads with dates, 13 books in progress, 5 ratings, and at least one
session dated April 2026 are there (tried: seen, not compared with Grimmory). So reading data moves server to server,
and yabai's switch only has to move what is on the device. What exactly the import carries and whether it can run
again for reading since 9 December is **not verified** and decides how much slice 6 has to do.

## Can Kavita's job for comics move

Yes for reading, with gaps for lists:

| Kavita does for yabai | BookOrbit on the owner's server |
|---|---|
| Series with volumes, chapters, issues | Yes. Units are mostly missing in Comics, numbers are there (tried) |
| Pages one by one | Yes, full size only (tried) |
| Whole file to keep | Yes, with resume (tried) |
| Want to read | A status (code) |
| Reading lists in an order the reader sets | A collection keeps the order of adding; no reorder (tried) |
| Collections of series | No: a collection holds books |
| Rating and note per issue | Yes (tried) |
| Reading time when read offline | Yes. Kavita cannot (tried here, code there) |
| Reading history pulled back | Yes, all at once (tried) |
| Only what changed | No filter; a full pull is cheap (tried) |

What Kavita holds does not move by itself: BookOrbit names no import from Kavita (docs). Ratings, reviews, reading
lists, Want to read and the history would be pushed by yabai from its own copy, with real dates where yabai has them
(slice 7). The Comics scan was still running (2,849 of about 10,600 files), so the owner should judge the series once
it is done.

## Prerequisites

| Item | Still first? | Why |
|---|---|---|
| **R5a**: a request begun before a sign-in writes the old address onto the new account | **Yes, a small part of it.** | Any new sign-in goes through `RemoteServerAddressFailover` and `EncryptedSourceSessionStore`. Needed: one writer at a time for the store, and "write the address only if the stored sign-in is still the one this request began with". Both are in `data:repository` |
| **R15**: saving a session is not atomic; a renewal and an address change overwrite each other | **No, if yabai signs in with an API key.** | A key is never renewed, so the renewal half cannot happen for BookOrbit. It stays a fault of Kavita and Grimmory in the Android review. It becomes a prerequisite only if the owner prefers user name and password (BookOrbit then issues tokens that are renewed) |
| **R5b**: unsent progress, downloads and descriptions of the old server used for the new one | **Not for the first connection; yes before slice 6** and before anyone changes their BookOrbit server or account | A first BookOrbit sign-in has nothing old under its ids. The switch from Grimmory is R5b's rule plus matching. BookOrbit makes the check easy: `instanceId` and the user's id say for certain that the server or account changed; Kavita and Grimmory have only address and user name |
| R14 | Done (shipped in 0.61.0, `22f94099`) | |

**What `review-fix/15-sessions` holds** (`6f010d60`, one "WIP, untested" commit, 32 files, +1,106 −213, 221 commits
behind `main`): the store's single writer with a commit that cannot be cancelled halfway; token renewal that saves
only if the stored pair is still the one renewed; the address write that checks the sign-in is unchanged; Grimmory
keeping renewed tokens through a sync; R14. **It no longer merges**: three conflicts (`AppNetworkChangeCoordinator`,
`RemoteSourceConnectivityStartupCoordinator`, `GrimmoryCatalogSyncUploads`), two of them because R14 shipped
separately. Its two reviews each found new faults, three blocking, all in renewal and in two sign-ins racing.

**What is left, suggested:** do not revive the branch. Take from it only the store and the address write (8 files in
`data:repository`, about 200 lines with tests), add the case of two sign-ins racing (one of the blocking findings, and
it applies to a key as well), have it reviewed once. The renewal half and Grimmory's token keeping stay in the Android
review as R15.

**Other open items BookOrbit depends on** (the Android review is paused; these are not taken here):

- "What the Journal calls finished": BookOrbit has its own answer (98 %, plus skimmed and abandoned as outcomes, and
  no sessions under 10 seconds). The owner's choice there should be made with this in view, before slice 4.
- `READER_FEATURES_PLAN.md`, "where annotations live": BookOrbit and Grimmory can both hold them (slice 8).
- iPhone R5 ("do it before BookOrbit or a second account"): the same split applies; the iPhone orchestrator decides.

## Slices, in order

Android first. Each slice is one Codex session with a brief, unit tests of the changed modules while building, and the
full checks once before a version (the 26 December rule). Sizes: S up to a day of Codex and review, M two to three, L
about a week. For scale: Grimmory is 4,780 lines of Kotlin with 5,857 of tests. iPhone: the same slice mirrored in
Swift from fixtures generated by the Kotlin; not measured, taken as the same size again; scheduled by the iPhone
orchestrator.

| # | Slice | Holds | Android | iPhone | Waits for |
|---|---|---|---|---|---|
| 0 | The owner's server | A key for yabai: read and write, download permission, an expiry the owner knows (the default is 90 days). Optional: pin the version | none | none | the owner |
| 1 | Sign-in store, the safe write | R5a's part as above | S-M | S or none: whether the Swift store already has this guard is to check | the owner's yes |
| 2 | `data:bookorbit` | A plain Kotlin client: DTOs, the calls of the table above, lenient decoding, fixtures recorded from the owner's server with titles and paths replaced, the contract-check script | M | M (`DataBookOrbit`) | slice 0 |
| 3 | `source:bookorbit`, read only | `SourceType.BOOKORBIT`, profile, icon, sign-in with address and key (the form needs a variant without user name and password), choice of libraries, catalog sync from `books/query`, covers, downloads with resume, opening EPUB, PDF and CBZ from the file, version and feature check, the pretend server for walks | L | L (`AppBookOrbit`) | 1, 2, the grouping choice |
| 4 | Reading state both ways | Push: position with `editedAt`, sessions with yabai's session id, status with the finish day, rating. Pull: statuses and ratings from the cards, positions for books in progress, `reading-history`, sessions by week or by `reading-timeline`. The Journal shows what the server holds. Sessions under 10 seconds, the finish hour, and the hold-the-queue rule | L | L | 3, the Journal's "finished" choice |
| 5 | Series and streamed pages | Series grouping for comics, units and numbers, next in series, `cbz` pages with yabai's page cache | M | M | 3 |
| 6 | Lists | Collections as server shelves: read, create, add, remove; order by re-adding or not at all (the owner's choice); Want to read as a status | M | M | 4 |
| 7 | Switch from Grimmory | The one-book-server policy, matching, carrying device data, R5b's rule, the list of unmatched books | L | L | 4, what BookOrbit's import carries |
| 8 | Move from Kavita | Push ratings, reviews, lists, Want to read and history to BookOrbit; then remove Kavita as Stump was. A plan of its own | L | L | the owner's judgement of the series, 5, 6 |
| 9 | Highlights, notes, bookmarks | Belongs to `READER_FEATURES_PLAN.md`; the server side is proven here | in that plan | in that plan | that plan |

Slices 5 and 6 do not depend on each other. After slice 3 the owner can already browse and read from BookOrbit with
nothing sent back; after slice 4 it meets the rule for books; after 5 for comics.

Rules every slice keeps (`ARCHITECTURE_RULES.md`): BookOrbit's logic in `data:bookorbit` and `source:bookorbit`;
`app` gains only registration; no new `when (sourceType)` outside the profile; no growth of the hotspot files;
`data:bookorbit` stays plain Kotlin so the iPhone's fixtures can come from it. No timing is promised: the 6 seconds
above were measured from a Mac, and a full pull at every sync has to be measured on the tablet before it is chosen
over a partial one.

## Choices for the owner

1. **Go ahead with BookOrbit as a server, books and comics, in this order?**
2. **API key or user name and password?** Suggested: key. No renewal (so no R15), can be limited to libraries, can be
   revoked alone. Cost: a sign-in form of a different shape, and the key expires (90 days unless set otherwise).
3. **Series grouping:** (a) every BookOrbit library by series, (b) grouping per library (a refactor), (c) flat.
4. **Comics without a unit:** show as issues by number?
5. **A list's order:** rebuild the collection on every reorder, or let BookOrbit lists keep the order of adding.
6. **Sessions under 10 seconds and the finish rule:** accept the server's (they vanish; finished at 98 %), which
   also answers part of "what the Journal calls finished".
7. **Pin the server's version?** The owner's server, the owner's call.
8. **Kavita:** decide after the Comics scan is done and slice 5 has been tried.

## The owner's answers (29 December 2026, evening)

- **Go ahead** with BookOrbit as a server, books and comics, in the order of the slices.
- **Accept the server's rules** for short sessions and finishing: nothing under 10 seconds, finished at 98 %.
- **Grimmory and Kavita stay as they are today. Neither is removed.** So slice 8 loses its second half (removing
  Kavita) and is no longer on the path; pushing Kavita's history to BookOrbit stays possible later.
- Proposed to the owner the same evening, **not yet confirmed**:
  - Sign in with an API key.
  - Series: slice 3 shows every BookOrbit library flat, with the series as a filter, as Grimmory does. Slice 5 then
    groups Comics and Manga by series as Kavita does and leaves Books flat (grouping per library, choice (b)).
  - Comics without a unit show as issues by number ("#12"); Manga as the volumes the server names.
  - A BookOrbit list keeps the order of adding; no reordering at first.
  - Pin the server's version and update on purpose, after the contract check.
  - With Grimmory staying: allow Grimmory and BookOrbit side by side and drop "one book server at a time", so
    slice 7 (the switch) is not needed. This reverses the owner's earlier answer and needs their word.

### Later the same evening

- **Confirmed:** sign in with an API key. Grimmory and BookOrbit side by side; "one book server at a time" is
  withdrawn, so slice 7 (the switch) is not needed.
- **Changed by the owner:** Comics and Manga must be grouped by series, never shown flat; "maybe per-library
  settings". Proposed in answer: each BookOrbit library has "Show as: series or single books", preset from what it
  holds (comics: series; books: single books) and changeable in Settings. That is grouping per library (choice (b)),
  so it moves forward: slice 3 shows the Books library only, and Comics and Manga appear with slice 5, grouped.
- **Proposed instead of "#12":** show a comic as yabai shows Kavita's today: the series, then the file's own title
  from the server, and "Volume N" for a volume. No label is invented.
- Still open: the list order (4) and pinning the version (5).

### Confirmed by the owner (29 December 2026, late)

- **Grouping per library:** each BookOrbit library has "Show as: series or single books", preset from what it holds.
  The owner wants the setting **next to the per-library reading direction (left to right, right to left) in
  Settings**. Books first (slice 3); Comics and Manga appear grouped with slice 5.
- **Comics are shown as Kavita's are today:** the series, then the file's own title, "Volume N" for a volume.
- **A BookOrbit list keeps the order of adding;** it is not reordered in yabai.
- Open: pinning the server's version (the owner's server).

So the path is slices 1 to 6, then highlights and bookmarks in the reader-features plan. Slice 7 is dropped, slice 8
is off the path.

## The build run (started 29 December 2026, the owner away)

The owner's words: "Can you orchestrate codex and opus agents to build and review this new feature?" and, asked
beforehand: **slices 1 to 6; Codex only** (Codex writes, a second Codex session reviews, no Claude agents); test on
the **PC emulator** (a signed build for the tablet goes through GitHub now, so nothing is installed on the tablet in
this run); test writes go to **the owner's own account, on the same two items** (book 2351, comic 5069), undone
afterwards.

- Orchestrated from the session in the worktree `bookorbit-server-2a0685`. One slice at a time, each on its own
  branch stacked on the last: `bookorbit/1-signin-store`, `bookorbit/2-data`, `bookorbit/3-source-readonly`,
  `bookorbit/4-reading-state`, `bookorbit/5-series`, `bookorbit/6-lists`. Nothing is merged into `main`, pushed,
  tagged, released or installed.
- Codex: `STEFANIA_MEMORY=off codex exec -C . -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c
  model_reasoning_effort=high -o <report> "<brief>"`. Briefs, reports, logs and reviews: `/tmp/yabai-bookorbit/` on
  the Mac.
- Per slice: brief, Codex writes, the unit tests of the changed modules on the PC (`tools/pc-gradle.sh`), one Codex
  review of the diff, one fix round, commit. At the end, once: all unit tests, detekt, lint, and a look at the
  running app on the PC emulator against the owner's BookOrbit.
- Android only. The iPhone follows by its own orchestrator.

### Status of the run

| Slice | Branch | State |
|---|---|---|
| 1 | `bookorbit/1-signin-store` | started |

## Not verified

- User name and password sign-in, token renewal (code only; no password was entered anywhere).
- PDF highlights and PDF page bookmarks (code); EPUB bookmarks and highlights were tried only with a made-up place.
- `want_to_read`, `on_hold`, `skimmed`, `abandoned` as written values (code).
- Which routes the official apps use, which is what the README's promise covers (their source was not looked for).
- What BookOrbit's Grimmory import carries, and whether it can run again.
- CBR and CB7 pages (the owner has only CBZ); books with several files; a key limited to some libraries.
- The API description at `/api/docs-json` (needs `SWAGGER_ENABLED=true`).
- Anything on the tablet or the phone: speed of sync, of page streaming, of covers.
- The iPhone's cost; whether the iPhone already has R5a's guard.
- How the owner's series look once the Comics scan is complete.

## Writes made on the owner's server (29 December 2026)

One EPUB in Books (book 2351) and one CBZ in Comics (book 5069), both unread before, with no position, rating, note,
highlight, bookmark or reading attempt. The book had one session from April 2026; it was not touched.

| Write | Undone |
|---|---|
| Positions on both files (one more write to the book's file was refused as older, as meant) | Yes, deleted; both read 0 % with no time again |
| Sessions `yabai-test-s1` (book, sent twice, stored once) and `yabai-test-s3` (comic); `-s2` was dropped by the server and `-s4` refused | Yes, both deleted |
| Comic: rating 3.5; status read with dates; a re-read; a past read. The position writes had already opened one reading attempt on each item | Yes: rating cleared, the four attempts deleted, both statuses set back to unread without dates |
| Book: one highlight with a note (edited once), one bookmark, a personal note `yabai-test`. Comic: one page note. A bookmark on the comic was refused | Yes: deleted, the two highlights also removed from the trash, the note cleared |
| Collection `yabai-test` with four books (the two above and two more comics; only their membership) | Yes, deleted |

**Achievements, found afterwards and not undone.** The writes made the server work out the account's achievements.
About sixteen carry 29 December 12:04 to 12:05 UTC as their date. Some exist only because of the tests ("Bookmarked",
"Curator" from the collection, "Full Orbit" from the session sent as `android`, probably "First Verdict" and "Two
Worlds"); others the account had earned already and they were only stamped now (library size, genres, "Finish your
first book"). The only route that removes achievements, `POST /achievements/reset`, clears all of them, also those
from 8 to 12 December, so it was not called. The owner decides whether to reset. For yabai it means: its writes will
award achievements like any other client's.

**What else could not be put back:** the "last changed" time of the two statuses now says 29 December 12:05 UTC (they said
9 December and earlier the same day), the book's personal note has such a time where it had none, and the server's
audit log lists these actions under the key's name. Checked afterwards: reading history counts 8 again, no highlights, no `yabai-test` collection, no session
in that week.

## How this was read

BookOrbit's source as shallow, sparse checkouts of `v3.12.0` and `v3.14.0` outside the repo, nothing from them run;
a route table made from its controllers by a small script; the live calls with `curl` from the Mac, the address and
key only as environment variables. Earlier research: `docs/plans/SERVER_CHOICE_NOTES.md` on
`claude/sleepy-jemison-79496f`; this plan confirms its BookOrbit column and corrects two lines of it: a collection
does keep an order (of adding), and 3.12.0 had no call to change or move a session (3.14.0 has).

## Screens (track B)

Joined by the orchestrator on 29 December 2026 from `docs/plans/BOOKORBIT_IDEAS.md` (the full research, the comparison
of BookOrbit's Timeline with the Journal, and the reasons) and its three sketches in `docs/design/bookorbit-ideas/`
(made-up numbers and fixture books).
**Proposals only: no screen is decided, and a visual decision changes `docs/design/system/` before code.**

**Redrawn on 29 December, evening, in the current look:** eleven pages in `docs/design/bookorbit-ideas/` (written by
its `build.py`; serve `docs/design` with `python3 -m http.server --directory docs/design` and open `/bookorbit-ideas/`),
phone and landscape tablet, Graphite and Paper. The first three Loop 1.0 sketches are gone. Looked at by the
orchestrator: the dashboard and the reading log pages, in Graphite, show the pile on the book's colour and the four-tab
dock; the other nine pages and Paper were not looked at. `BOOKORBIT_IDEAS.md` was rewritten for the owner's answers
of that evening and opens with six questions for the owner, each with a recommendation. The dashboard is now drawn
four ways (nothing new; a strip of three figures on the Library's colour; a Home of its own; a Now card on top of the
Journal). The table below is the first round's and keeps its numbering; where it differs from `BOOKORBIT_IDEAS.md`,
that file is newer.

The principle both tracks reached separately: **yabai takes BookOrbit's records, not its statistics.** The ready-made
statistics pages are among the 46 closed routes or changed within three weeks; sessions, reads, progress and ratings
are open and tried. The Journal keeps counting on the device from what it pulls, so the same figures work on Grimmory
and a new device shows the same numbers.

| # | Screen piece | Sketch | Needs from the server | Rides with | Android | iPhone |
|---|---|---|---|---|---|---|
| B1 | **Reads of a book**: each reading its own record, re-reads, "Not finished", "Did you finish these?", correcting a finish | `reads.html` | Reading attempts, read and written (tried) | Slice 4; it is the answer to "what the Journal calls finished" | M | M |
| B2 | **Rhythm by weekday, sittings, days in a row** in the Journal | `journal.html` | Sessions with real times (tried); counted on the device | Any time after the design is accepted; needs no BookOrbit code, right on Grimmory too | S each | S each |
| B3 | **Reading goal** with pace | `journal.html` | One number on the server. **Not verified**: where it is stored and whether a key may write it | After B1 (a goal is only as honest as the finishes) | S, plus the number's sync | S |
| B4 | **Today in the Library**: This week, Goal, Up next beside Continue reading. No new tab | `home.html` | Sessions, the goal, next in series (tried) | After B2, B3 and slice 5 | M | M |
| B5 | Where books stop, hours by genre, pace per book, a month as a list of days with gaps, one sentence of conclusion per panel | none yet | Sessions and progress | Later, small additions | S each | S each |
| — | Later: year in review; all highlights in one place (after `READER_FEATURES_PLAN.md`); pick for me | | | | | |
| — | Not recommended: achievements, challenges, "reading DNA", scores, the AI recap | | | | | |

What each track answered for the other:

- Track B asked for all sessions in one pull: `reading-timeline/days` and `calendar` answer a key (tried by track A;
  the orchestrator's own check on 3.14.0 got 200 on both).
- Track B asked for reads read and written: tried, including a re-read and a past read with its dates.
- Half stars: BookOrbit stores 0.5 to 5; yabai keeps `ItemJournalEntry.rating: Int?`. Whether a half star survives the
  round trip is to check in slice 4.
- **Pages are a gap.** A BookOrbit session carries percent, not pages, and no comic on the owner's server has a page
  count in its details. The Journal's pages must come from yabai's own count or the `cbz` pages route.
- **The owner's BookOrbit holds little of the Journal today**: 15 hours and 44 days read in 2026 there, against 75
  hours and 165 finishes in yabai's Journal (seen live by track B). By the owner's rule the rest has to be pushed:
  that is slices 7 and 8, and until then a new device would rebuild less than the old one shows.
- An imported read lists some sessions twice (seen live): probably Grimmory's sessions without an id, carried over by
  BookOrbit's import. To look at before slice 7.
- BookOrbit cuts days in UTC until the account chooses a time zone; the owner's is not set. Reading past midnight then
  lands on different days in BookOrbit and in yabai.
- yabai's writes award BookOrbit achievements like any client's (found by track A's tests, see "Writes made").
- `dashboard/widgets/batch`, which track B read as open in code, answered 404 to a plain `GET` with the key (the
  orchestrator's check; the method was not looked up). Nothing proposed depends on it.

### The joined order

The server slices run as the owner set them the same evening ("The build run" above): 1 to 6 on Android, slice 7
dropped, slice 8 off the path. The screen pieces are **not** part of that run. Each waits for its mockup in the current
look and the owner's word:

1. B1 (reads of a book, "Not finished") belongs with slice 4's data, which the run builds without new screens; its
   screen follows once accepted.
2. B2 (rhythm, sittings, days in a row) waits for nothing on the server.
3. B3 (goal) after B1, and once it is known where the goal's number lives and that a key may write it.
4. B4 (the dashboard question) after B2 and B3.

The iPhone follows each slice after Android, from fixtures generated by the Kotlin; whether the iPhone orchestrator or
this plan's orchestrator runs it is the owner's to say.

### Orchestrator's log

- **29 December 2026, afternoon.** Research in two sessions, read and spot-checked (the key signs in; `reading-timeline`
  answers a key; the test collection is gone and the test book is unread again). Joined here.
- **Evening.** The owner gave the go-ahead and answered the choices directly in the server session (above). They saw
  that the sketches used Loop 1.0; a third session wrote the design reference and archived the older studies
  (`claude/design-system-current-e6fb24`). Checked by the orchestrator (no code, no `ios/`, no token value changed;
  nothing live links to the moved folders; `:core:ui-components:testDebugUnitTest` passed on the PC) and merged into
  local `main` as `0737c60b`, since the owner called it done and every new session is cut from `main`. Not pushed.
- **The owner left for a few hours** with: the server session builds slices 1 to 6 with Codex; the ideas session redraws
  in the current look and looks further. Nothing else is merged into `main`; the BookOrbit documents and code stay on
  their branches until the owner is back.
- Waiting for the owner: the achievements stamped by the tests (reset or keep); pinning the server's version; the
  account's time zone on BookOrbit; the dashboard question; the book face in `tokens.json` (Crimson Pro, reported as
  agreed, touches the iPhone's generated tokens, so not done here); who runs the iPhone's slices.
- **29 December, about 16:40. A second build run, for screens.** The owner, away: "can you select the best ideas from
  session which researches bookorbit and start implementing them while i am gone? I think journal, reading log and
  hightlights are safe bet to start". Chosen by the orchestrator, Android only, Codex writes and reviews, nothing merged:
  1. `screens/1-journal-figures`: rhythm by weekday and hour, sittings, days in a row, one sentence per panel.
  2. `screens/2-journal-days`: a month as a list of days with sittings and gaps.
  3. `screens/3-reading-log`: a book's reading log, read only.
  4. `screens/4-highlights`: EPUB highlights kept on the device in the shape the servers take; no sync yet.
  Why these: 1 to 3 are counted from sessions the Journal already holds, need no server call and no database change, and
  are right on every server with real session times. Left out on purpose: "Not finished", "Read again" and date changes
  (they need reads as records, which server slice 4 brings), the Journal's Books view (the same), the goal (where its
  number lives is not verified), the dashboard (the owner's choice between four forms). Highlights need a Room
  migration (see the next entry for who takes which version). The mockups are not
  accepted; the owner judges the built screens. Status of that run: `docs/plans/SCREENS_FROM_BOOKORBIT_PLAN.md` on its
  branch (session local_17d27a88-a931-42d5-a42b-ba8239b8405f).
- **29 December, evening. Room versions and where the runs stand.** Version 38 goes to highlights: one `annotations`
  table on a database-only branch, `screens/4a-annotations-db`, cut from `main`. The server run takes 39 onwards and
  merges that branch first, so the migrations chain whichever run lands first; this replaces "the server run owns 38".
  The screens run does not touch the five files the server run changed (`ReaderDocument.kt`, `ReaderOpening.kt`,
  `CatalogSourceTypes.kt` and the two source guard tests). By the branches: server slices 1 to 3 are committed
  (`bookorbit/3-source-readonly`), slice 4 is with Codex; screens slices 1 to 3 are committed
  (`screens/3-reading-log`), the highlights table is with Codex. Not done: the orchestrator has not read any of these
  diffs yet, nothing is merged, nothing is pushed.
- **29 December, late evening. The screens run is finished: four slices on local branches.** `screens/1-journal-figures`
  `01326919`, `screens/2-journal-days` `ceb8cdd7`, `screens/3-reading-log` `26521658`, `screens/4a-annotations-db`
  `11d0c549` (from `main`), `screens/4-highlights` `9cd98723` with its plans in `11a6adb8`. Its report: 2987 unit tests,
  detekt and lint pass on the PC; highlights were seen in the real debug app on the PC emulator (tablet and phone,
  Paper). What the orchestrator checked itself: which files each slice changed (nothing under `ios/`, no token, none of
  the server run's five files, the padding baseline only went down, no address or key), and two of the highlight
  screenshots. Not checked by the orchestrator: the code line by line, the tests, the Journal screens running. Open in
  highlights: the fix round (13 of 18 review findings) was not reviewed again; five findings were left; dark page
  colours, continuous scroll, Delete, rotation and a server book were not tried. The Journal keeps Month / Year (the
  owner's word of 28 December) and adds Overview / Days beside it; Books, the goal and "Where books stop" are not
  built. The choices made without the owner, 1 to 27, are in `docs/plans/SCREENS_FROM_BOOKORBIT_PLAN.md` on
  `screens/4-highlights`. Nothing is merged, pushed or installed; the owner judges the screens first.
- **29 December, the owner on the order of the two apps:** "let's finish android, finalize it and port to ios next".
  So no iPhone slice starts until Android is finished and the owner has judged it; the iPhone orchestrator keeps
  `ios/` until then. The same day the owner asked the ideas session for two things: the drawings brought in line with
  what was built, and a ranked list of what else BookOrbit's data can add to the Journal.
- **29 December, the owner on more for the Journal:** the ideas session listed eleven more panels (J1 to J11 in
  `BOOKORBIT_IDEAS.md` on `claude/bookorbit-ideas-0c82dc`, `5864e5bf`, not merged here; the drawings there now carry
  Built, Not built and Proposed stamps). The owner: "J5 and J6 sounds interesting" (pace over time, time to finish;
  both counted on the device) and "let's finishing building on androud what is currently is building before adding
  anything new". So nothing new is started; J5 and J6 go first when the Journal is taken up again. The session's three
  questions are not answered.
- **29 December, 23:15. The server run is finished: slices 1 to 6 on local branches**, tip `bookorbit/6-lists`
  `d386f14c` (the server run's own account of slices 4 to 6 is in this file on that branch). Its last full pass on the
  PC ended `BUILD SUCCESSFUL` (the orchestrator read the log's last lines, not the test reports). Checked by the
  orchestrator: 303 files against `main`, nothing under `ios/`, no token, no Room schema, no detekt config change, no
  `@Suppress` added, no address or key; two new baselines, both empty. Not checked: the code line by line. Open:
  the detekt refactor (63 files, commit `c9e8ff98`) came after the reviews and was not reviewed; each slice had one
  fix round that was not reviewed again; from the app only sign-in and the first sync were tried on the owner's
  server, and no write; PDF page numbering; a finish day when the time zone changes before upload. The test key's
  tail was on a screenshot once (deleted): the owner decides whether to revoke it. **The 18:10 to 20:04 gap:** the
  server session was not woken when Codex ended and the orchestrator had no check of its own; since then a
  background watch wakes the orchestrator on a new commit or ten quiet minutes.
- **Joining the two stacks** is not done. Both change `JournalSheet.kt`, `app/build.gradle.kts`,
  `settings.gradle.kts` and this file; the server stack has no migration, so Room 38 (highlights) joins cleanly.
- **Correction to the entry above (23:30, from the server run's final report, not seen by the orchestrator):** more
  was tried on the owner's server than "sign-in and the first sync, no write". On the PC emulator: a full sync of
  15,821 books in about 25 s, the Journal and Finished rebuilt from the server, an EPUB (book 2351) and a comic (5069)
  read in the app with position and sittings sent, a reset on the server coming back, comics as series, a streamed
  comic, "Show as", 34 collections as shelves. The writes were undone and checked by that session. Never tried from the
  app: creating a shelf, adding or removing a book, Want to read, a rating or note, a finish, a PDF, an offline
  download, a second device, two users. The app was not opened after slice 6's fix round or the detekt refactor.
  An EPUB's place goes up as a percentage only. Parked for the owner: "Remove server", deleting a BookOrbit shelf,
  pinning the server's version, Codex's wording and look in slices 3, 5 and 6, the test key.
- **30 December, 02:30. Android is joined and walked; it waits for the owner.** On the owner's "yes" the server
  session joined both stacks on the local branch `android/bookorbit-joined` (merge `7aae9cd3`, no conflict; tip
  `ff701507`, whose copy of this file holds that session's own account). One Codex review of the late refactor, slice
  6's fixes and the join: the refactor changed no behaviour; one critical and seven high findings elsewhere (another
  account's rows uploaded after a key switch, six unsafe retries or overwrites, highlights lost when the server merges
  two books), all in one fix round `f28dd76f`. A sitting over midnight at a month's end counted in both months: fixed,
  test first (`d12c8c1b`, orchestrator's decision, the rule is "the period it starts in"). The walk found three
  faults, all fixed: a saved EPUB place kept "waiting to upload", finish / Mark unread / finish on one day left the
  server unread (`0f63eb3c`), and Done in the list editor under the system bar, which `main` has too (`b873e245`,
  an inset, no change of look). Its report: 3,208 unit tests without a failure. Checked by the orchestrator: the last
  pass's log ends `BUILD SUCCESSFUL`; 452 files against `main`, nothing under `ios/`, no token, one schema (38), no
  `@Suppress`, no detekt config change, no address or key; books 2351 and 5069 on the server have no rating and no
  dates, 34 collections, no `yabai-test`; three of the 70 screenshots (Journal Overview and comics on a tablet, Days
  on a phone), which are in the current look. Not checked by the orchestrator: the code line by line, the test
  reports. Open: the fix rounds after the review were not reviewed again; a finish day when the time zone changes
  before upload; no slower retries; streamed pages without a size limit (as Kavita); an EPUB's place as a percentage
  only; highlights are on the device only and not kept apart between two servers with the same book numbers; PDF,
  an offline download, a second device and two users never tried live; nothing ran on the owner's tablet or phone;
  no app tests or server walks (they come once before a version). The owner has not judged any screen.
