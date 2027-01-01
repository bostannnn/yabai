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
| 1 | `bookorbit/1-signin-store` | Done, `e97a2528`. A sign-in is now saved by one writer at a time, so an older request cannot overwrite a newer one. Unit tests of `data:repository`, `source:core`, `source:grimmory`, `source:kavita` and the connection tests of `app` passed on the PC, and were repeated after the PC's restart on 29 December. The review found three ways a late or cancelled request could still win; all three fixed in the one fix round, which was not reviewed again. |
| 2 | `bookorbit/2-data` | Done, `49285693`. The module `data:bookorbit`: every route of slices 3 to 6, tested against 30 recorded answers of 3.14.0 with the owner's titles and dates replaced. 44 tests and detekt passed on the PC after the restart. The review found eight things, among them two ways the key could end up in an error text and a half-read catalogue passing as complete; all fixed. Left: a download starts over after a break (the shared helper cannot resume), and `check-contract.main.kts` has not yet run against the live server. |
| 3 | `bookorbit/3-source-readonly` | Done, `88289455` (four commits from `b7a9fcb1`; `main` of 29 December merged in first). BookOrbit is a third server: sign in with an address and a key, choose libraries, see the books, open EPUB and PDF. Comics are left out until slice 5. All unit tests and the debug build passed on the PC after each round. Two reviews, both "not ready", one fix round each: see below. No change to the database. |
| 4 | `bookorbit/4-reading-state` | Done, `811eaf7a`; its fix round is the commit `815ac651` on the next branch, because slice 5 was written while slice 4 was reviewed. Progress, sittings, finished dates, re-reads, rating and note go to the server and come back; a new device rebuilds the Journal from the server. All unit tests and the debug build passed on the PC after the fix round. Review "not ready", one fix round: see below. No change to the database. |
| 5 | `bookorbit/5-series` | Done, `e6008aaf`. Comics and manga grouped by series, read page by page from the server; "Show as" per library. All unit tests and the debug build passed. Review "not ready", one fix round. No change to the database. |
| 6 | `bookorbit/6-lists` | Done, `c9e8ff98` (`faf763ab` the slice, `e10a4621` its fix round, `c9e8ff98` detekt and lint for the whole stack). Collections are shelves in Lists; Want to read is the server's status. Review "not ready", one fix round: see below. All unit tests, the debug build, detekt and lint passed on the PC on the last commit. No change to the database. |

### Slice 3: what the reviews found

Fixed: un-ticking a library would have wiped the reading position of its books; the key could show in a debug dump of
two objects; a late sign-in could overwrite a newer one; a book downloaded through the main address was not found after a
sync through the backup address; a cut-off download could be kept as a whole book; a changed cover stayed stale; the
library choice could be skipped on the first sync (Library's "Sync now", a restart in the middle of setup); a second
BookOrbit server inherited the first one's library choice (the choice now belongs to the server's `instanceId`).

Left, known:

- Reading a BookOrbit book queued an upload nothing sent: slice 4 adds the sender.
- The saved sign-in is read from the keystore at start, on the main thread, as Grimmory's is. A change for all servers.
- A book downloaded with the first build of this slice has the old file name. Nothing shipped, so no one has such a file.
- The Journal knows a book by `bookorbit:item:<number>`. After a move to a different BookOrbit server, old Journal rows
  could show another book with the same number. Needs the server's identity kept with each row. Grimmory has the same gap.
- `check-contract.main.kts` has still not run against the live server: this Mac has no Kotlin script runner.

### Slice 3: choices the owner has not seen

Codex had to choose these; each follows what Kavita and Grimmory do beside it.

- BookOrbit stands third: Kavita, Grimmory, BookOrbit, Local. A saved order of servers is kept and BookOrbit is added
  at its end. It uses Grimmory's cloud icon in the accent colour.
- The form: server address, backup address, then one field "API key", hidden like a password, with Show and Hide. No name
  and no user name. Under it: "Create it in BookOrbit under Settings, API keys. Tick Read and write, your libraries and
  Download books."
- First launch: "Books and comics from a BookOrbit server". Connection page: "Sign in with your BookOrbit API key."
  Settings: "Sign in to read your BookOrbit library here."
- Errors, in the place Kavita's and Grimmory's appear: "The BookOrbit API key is wrong or has expired. Enter a new key.",
  "API keys are turned off on this BookOrbit server. Ask the administrator to enable them.", "This address doesn't look
  like a BookOrbit server. Check the server address.", "Update BookOrbit to 3.14.0 or later to connect."
- A key without "Download books": the server's entry gets the problem dot and "'Download books' is off", and the line
  "To open books, enable 'Download books' for this API key in BookOrbit, then sync again."
- A server newer than 3.14.0: a quiet line, "This BookOrbit is newer than yabai knows. If something stops working,
  update yabai."
- "Libraries to sync": a row in the server's settings with its count ("All 3 libraries", "2 of 3 libraries"), opening a
  dialog with a round tick per library, Cancel and Sync now. All are ticked at first and one must stay. The same dialog
  comes before the first sync. A library the server gains later stays off until ticked.
- The first sync says "Getting your books from BookOrbit."
- Oldest server accepted: 3.14.0, the only version with recorded answers.

**Parked for the owner: no "Remove server".** Codex built one for BookOrbit, because neither Kavita nor Grimmory has a
way to sign out. The review found it could stop half way and leave the key in place with the books gone. It was taken
out. Whether every server gets a "Remove server", and what it deletes, is the owner's to decide.

### Slices 4 to 6: what the reviews found

**Slice 4, fixed:** a book the server merged into another lost its unsent progress and Journal rows; an offline note,
rating or "mark unread" overwrote a newer change made elsewhere; a late answer could roll a page turn back; an offline
finish uploaded a day later became two finishes; after a switch to another user's key the pending rows went into that
account (they are now set aside, as "Keep on this device" does); one failing book stopped all uploads; every sync asked
the server about every book (now only about books whose card changed or that have unsent rows).

**Slice 4, changed rule:** yabai does not put a status back after a progress write. What reading does to an on-hold or
abandoned book is the server's rule; yabai shows the result.

**Slice 4, left:** a finish day can shift when the time zone changes between reading and upload (the day would need its
own column); no slower retries after repeated failures beyond what the app already has.

**Slice 5, fixed:** a comic downloaded from one BookOrbit server could open as the same-numbered comic of another
(downloads now belong to the server's `instanceId`); a series spread over two libraries or formats fell out of filters;
a sync finishing while a streamed comic opened could leave the reader loading for good; book details and the series page
could disagree on a series' members; un-ticking then failing a sync left settings and catalogue apart; a book that
arrived incomplete in a full catalogue was treated as removed.

**Slice 5, left:** a streamed page has no size limit and its request is not stopped on fast scrolling. Both are in the
page loader Kavita uses too, and behave the same there.

**Slice 6, fixed:** a shelf whose creation got no clear answer could be created twice (now it is sent once, and the next
list of collections says whether it exists); adding to Want to read could overwrite "reading", "on hold" or any status
yabai does not know (now only an unread book is changed); a list change waiting offline could undo a newer reading
action; a removal sent again could take out a book added elsewhere meanwhile; a change made while a refresh waited for
the network could be lost; after a switch to another user's key the cached shelves of the first user stayed visible.

**Slice 6, changed rule: yabai does not delete a BookOrbit collection.** The review showed a delete could remove books
yabai cannot see (other libraries, un-ticked ones). Deleting stays in BookOrbit; Grimmory's shelves keep their delete.
The owner may want it back in a narrower form.

### Detekt and lint (29 December 2026, night)

They ran once at the end, as the rule says, and detekt had 119 findings in the code of slices 2 to 6 (81 in
`source:bookorbit`: long and branching functions, return counts, numbers without a name, long lines). One more Codex
round split the functions and named the numbers, with no baseline, no rule change and no suppression. One helper came
back with the wrong return type and was corrected by hand. The last run on the PC, on `c9e8ff98`: all unit tests of the
Android modules, the tests of `core:model`, `core:network`, `data:grimmory`, `data:kavita` and `data:bookorbit`, the
debug build, detekt and lint, all passed. `source/bookorbit/lint-baseline.xml` is new and empty, as lint wants one per
module. That refactor (63 files) was tested but not reviewed by a second session, and the app was not looked at again
after it or after slice 6's fix round.

### Slices 5 and 6: choices the owner has not seen

Codex chose these; none was drawn first. The kit's rows, folders, sheets and dialogs are reused throughout.

- **Settings › Reading defaults:** "Show as" with "Series" and "Single books", above Direction and Open as, per
  library. Books start as single books, Comics and Manga as series.
- **Library:** a BookOrbit series is a stack with "100 issues" or "12 volumes"; a comic is titled as Kavita's are.
- **Lists:** BookOrbit's collections stand as shelves next to the others, labelled "BookOrbit shelf". A shelf can be
  created, books added and removed, pinned, hidden; no rename, no order by hand, no delete. The editor says "Books and
  comics stay in the order you add them."
- **Want to read:** captions "Also saved to BookOrbit", "Also saved to Kavita and BookOrbit", "Built in · saved to
  BookOrbit".
- **Notices:** "BookOrbit shelf · Some books on this shelf aren't visible here." and "Couldn't create the shelf.
  Refresh Lists to see if it was created."

### What a slice stores (for the reading log and other work on top)

No table or column was added. Slice 4 uses what the Journal already had:

| State | Table and columns | Id of the server's record |
|---|---|---|
| Place in a book | `reading_progress`: `locatorType`, `cfi`, `page`, `percent`, `updatedAtEpochMillis`, `syncState` | The file id (`readable_items.remoteFileId`) |
| A sitting | `journal_reading_sessions`: `startedAtEpochMillis`, `endedAtEpochMillis`, `durationMillis`, `syncState` | `remoteSessionId`: the row's own id when sent (a SHA-256 of it if longer than 64 characters), the server's number once pulled |
| Started, finished, read again | `journal_reading_events`: `eventType`, `occurredAtEpochMillis`, `syncState` | `remoteEventId` = the id of the server's reading attempt |
| Unread, finished flag | `reading_progress.isFinished`, `isExplicitUnreadReset` | The book id |
| Rating (1 to 10, so 3.5 stars is 7) and note | `item_journal_entries`: `rating`, `reviewText`, `reviewedAtEpochMillis`, `syncState` | `remoteEntryId` = book id (`pending:<half-stars>` while an edit waits), `remoteReviewNoteId` = book id |
| A shelf and its books | `server_lists` (`id = bookorbit:shelf:<collection>`, `kind = ServerShelf`, `orderMode = DateAdded`), `server_list_items` (`position`) | `remoteId` = collection id |
| Want to read | `user_lists` row `list:want-to-read`, `user_list_entries` | The book's status `want_to_read` |
| Unsent list changes | `list_settings` (`key`, `value`), per server, user, list and book | |

The user id, the server's `instanceId`, the library choice, "Show as" per library and the marks that say which cards
were already read live in the encrypted sign-in store, not in Room.

### The look on the emulator (29 December 2026, evening)

The debug build of slice 6 before its fix round, on the PC's tablet emulator (2560x1600) and at a phone's size
(1080x2340), signed in to the owner's server with the `yabai-test` key. The emulator cannot reach the server, so the
Mac passed the traffic on (`adb reverse` and a small forwarder that logged request lines only).

- **First launch and sign-in:** BookOrbit is the third choice. The form takes the address and the key; the key was
  accepted and "Libraries to sync" listed the three libraries.
- **A real fault found and fixed:** the first sync stopped after the catalogue. The server refuses more than 100 rows a
  page for the series list, a series' books and a collection's books (400); the client asked for 200. Books allow 200,
  which is all the research had tried. Now 100. Also measured: book sittings allow 100 a page, the timeline 31 days.
- **Sync:** the whole catalogue is 15,821 books now (2,200 + 10,600 + 3,021; it was 5,941 at the time of the research)
  in 80 requests and about 12 seconds; with series, collections, reading state and the first covers about 260 requests
  and 25 seconds. A second sync: about 165 requests, per-book questions only for the two books that had changed.
- **Library:** the pile shows the seven books in progress with the server's percentages; Books 2,200 as single books;
  Comics 1,079 and Manga 304 as series stacks with "100 issues", "12 volumes". Search finds books and series.
- **Journal and Lists rebuilt from the server alone:** December with six days read and 1 h 47 min; Finished holds 8
  books, as the server's history does; the 34 collections are shelves.
- **Reading:** the test EPUB downloaded and opened; six page turns sent three progress writes and one sitting of 52
  seconds, source `android`. The test comic streamed (30 pages, spreads, page strip); the server got page 7 (counted
  from 0) and 26.67 %, and a sitting of 44 seconds. The server set both to "reading" by its own rule.
- **Both directions:** after the two items were reset on the server, the next sync took them out of the pile and wrote
  nothing.
- **Settings:** "Libraries to sync · All 3 libraries"; "Reading defaults" with "Show as" (Series, Single books) above
  Direction and Open as, per library, with the defaults the owner asked for.
- **Phone size:** Settings, the Library with its pile and the Lists folders lay out as the other servers' do.

Seen and not changed:

- **An EPUB's place goes up as a percentage only.** The server's `text.cfi` stayed empty, so another device opens the
  book at the same percentage, not at the same line. Grimmory's path has the same limit.
- After a set-up that was interrupted, the Library first showed "Kavita isn't connected" with only BookOrbit and Local
  in the rail; one tap on BookOrbit fixed it. Not looked into.
- In Settings, BookOrbit stood first under Sources while it was the only server connected.
- One sync failed with "Can't reach BookOrbit" when the link between the emulator and the Mac stalled. The server had
  answered everything; "Try again" worked.
- "Libraries to sync" asks again on every sync until one has finished.

Not looked at: lists written from the app (a new shelf, adding a book, Want to read), a rating or a note, a finish, a
PDF, a download for offline, the key without "Download books", a second device, anything after slice 6's fix round.

### The database

Slices 1 to 6 changed nothing in Room: no table, no column, no migration, and `screens/4a-annotations-db` (version 38)
is not merged into this stack. Later work here that needs a migration merges that branch first and takes 39.

## The joined branch (30 December 2026)

`android/bookorbit-joined`, local only: slice 6 (`d386f14c`) with the screens stack (`screens/4-highlights`, `11a6adb8`)
merged in. The merge had no conflicts; Room 38 (the `annotations` table) needs nothing from BookOrbit.

- **With the new screens.** The Journal and Days show BookOrbit sittings; a BookOrbit book has its reading log; highlights and
  notes work in a BookOrbit EPUB and are kept under `bookorbit:item:<id>` with source `BOOKORBIT`. Highlights stay on the device.
- **One Codex review** of the detekt refactor, the slice 6 fix round and the merge: one critical finding (reading from another
  account uploaded after a key switch), seven high, three medium, one low. All fixed in `f28dd76f`; the month boundary in the
  Journal (a sitting over midnight counted in both months) in `d12c8c1b`.
- **Three faults the walk found, fixed without a second review:** a saved place kept "waiting to upload" (the server answers
  `superseded` with its own copy); finish, Mark unread, finish again on one day left the server unread (`0f63eb3c`, both tried
  live on the test comic); Done in the list editor sat under the system bar (`b873e245`, `main` has the same bug).
- **Full pass on the PC on `0f63eb3c`:** 3,219 tests, 46 skipped, none failed; the debug build, detekt and lint pass. No app tests.
- **A first sync from empty** completes on the emulator: 228 requests on the tablet, 237 on the phone, about 20 seconds, no writes.
- **Known limit:** highlights are not kept apart for two BookOrbit servers or users whose books share numbers (the same holds
  for Kavita and Grimmory).
- **Not tried:** the first upload of a book never read before (only the two test items may be written); an upload after the app
  was updated in place stayed queued once and could not be repeated; PDF, downloads, a second device, a user switch, live.
- **Writes on the server** were made only to book 2351 and comic 5069 and undone on 30 December, checked by reading: both unread,
  no rating, note, place, attempts or sittings from the walk; 34 collections as before. "Last changed" times, achievements and the
  audit log cannot be put back.
- Screenshots of the walk were kept outside the repo; what looked wrong went to the orchestrator's report.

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
- From the build run: lists written from the app (a new shelf, adding and removing a book, Want to read), a rating or
  a note, a finish and a re-read from the app, a PDF, a download for offline, a key without "Download books", a second
  device, a switch between two users. All of these have unit tests against recorded answers only.
- The app after slice 6's fix round and after the detekt round: built and unit-tested, not opened.
- `check-contract.main.kts` against the live server (no Kotlin runner on the Mac).

The counts in the research sections above are of 29 December, midday (5,941 books). The Comics scan went on; in the
evening the server had 15,821.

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

### The evening look, through the app

The debug build wrote to the same two items, by reading in them. Nothing was written by hand except the undo.

| Write | Undone |
|---|---|
| Positions on both files (three writes for the book, the comic's page) | Yes, deleted; both read 0 % again |
| Session 133 on the book (52 seconds) and 134 on the comic (44 seconds), source `android` | Yes, both deleted; the book keeps its session from April |
| Status "reading" on both, set by the server on the first position | Yes, set back to unread |
| Reading attempts 26 and 27, opened by the server and closed as abandoned by the reset | Yes, both deleted |

Checked afterwards: both unread at 0 %, no attempts, reading history counts 8, 34 collections. Not put back: the "last
changed" time of the two statuses, and whatever the server's achievements and audit log made of it. No list, rating or
note was written.

The `yabai-test` key (90 days) is still valid. During this look it was once typed into the address field in clear on the
emulator and seen in one screenshot, which was deleted; it was written nowhere. Revoking it is the owner's call.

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
- **30 December, the owner:** "Let's merge to main, push with new version tag. I'll test on a device with new version
  installed". Done as 0.65.0 (versionCode 74): `android/bookorbit-joined`, the updated drawings and this plan are
  merged, `main` moved with a fast-forward and pushed with the tag. The pre-version app tests and server walks
  (`CLAUDE.md`, "Which tests to run") were **not** run: the owner asked for the version to test it on the device. The
  first install migrates the database from 37 to 38; there is no way back to 0.64.2 after that without losing data.

### Next slice, not started: highlights and notes sync with BookOrbit

Added on the owner's word, 30 December ("add to plan, don't start yet"). In 0.65.0 highlights and notes are on the
device only, which breaks the rule that the server is the source of truth. This slice closes that. It starts only when
the owner says so; the orchestrator suggests it before the iPhone port.

- **What it does:** a highlight or note made in yabai goes to BookOrbit, and one made in BookOrbit's web reader or on
  another device comes back: text, colour, note, changes and deletions. A new device rebuilds them from the server.
- **What is ready:** BookOrbit's annotation routes answer an API key (tried in the research, see "What was tried on the
  owner's server"). The `annotations` table already has `remoteId`, `remoteUpdatedAtEpochMillis`, `syncState` and
  `deletedAtEpochMillis`, empty, so no new database version is expected. Highlights already move with a book the server
  merges into another.
- **To settle first, with a live test both ways:** how each side writes a place in an EPUB (yabai stores a CFI range);
  a highlight made in one reader must land on the same words in the other. Then: which colours BookOrbit has against
  yabai's four, who wins when both sides changed one highlight, and what happens to highlights made before sync.
- **Not in it:** PDF highlights, comic page notes and bookmarks (BookOrbit has them; yabai has no screen for them yet),
  the Notebook, Grimmory and Kavita.
- **Known limit that this makes matter:** highlights are not kept apart between two BookOrbit servers or users whose
  books share numbers.
- **How it runs:** as the other slices: Codex writes, a second Codex reviews, unit tests on the PC, then test writes on
  book 2351 only, undone afterwards.

### The owner's first look at 0.65.0 on the tablet (30 December, night)

0.65.0 is released (the first release build failed on a download on GitHub's side; the second passed) and installed on
the owner's tablet. The owner's words, a first slice, "probably more"; work on it starts on 31 December with the owner,
nothing was started that night.

1. **The key's permissions.** "I can access bookorbit, it asks for me to check download books in api ket, but i've made
   api have administrative access, so it should have all permissions". To find out: what an administrative key answers
   on the route the app uses to check "Download books", and whether the app reads a missing flag as "no" where the
   server means "all". The test key used in the build was read and write plus "Download books", never administrative.
2. **Columns that scroll together.** "moving all columns together with one scroll is weird (lists, journal) - we need to
   make each column move separately based on my swaps". On a tablet the two piles of the Journal and the columns of
   Lists move as one; each should scroll on its own under the finger. A layout decision: `docs/design/system/` first.
3. **Three servers at once.** "it is all pretty chaotic when grimmory, kavita and bookorbit connected together -
   journal is doubling etc". The emulator walk had only BookOrbit connected, so this was never seen. To find out: the
   same book on two servers counted twice in the Journal (sittings, finishes, days read), and what else doubles
   (Library, Lists, in progress). The owner dropped "one book server at a time" on 29 December; this is its cost.

### After 0.65.0: what was found and what is proposed (30 December, not started)

The owner asked for research and a proposal, no code. Three read-only Codex reviews of 0.65.0 are in
`docs/plans/research/` (`0.65.0-three-servers.md`, `0.65.0-columns-and-key.md`, `0.65.0-user-facing-review.md`), each
with file and line for every claim. The orchestrator checked these claims in the code: the Journal's three queries
read every source with no filter; BookOrbit's pull compares only with its own rows; "a typical sitting" is the middle
of the reading time, not of the sittings; the finish line is a fixed 98 %; the revision that decides whether history is
pulled leaves out notes, sittings and attempts; unsent work for a book confirmed gone is deleted. BookOrbit's own web
client treats a superuser as holding every permission (its public source). Nothing was tried on the owner's tablet or
with an administrative key. **Nothing below is decided; each package waits for the owner.**

**1. The key (the owner's first finding). Cause found.** yabai allows downloads only when the key's list of
permissions names `library_download`; BookOrbit itself allows them to a superuser whatever the list says. Proposal:
read `isSuperuser` too; refresh the stored answer at the next sync, so no new sign-in; a key that was read-only and
was changed in place gets its "can only read" mark cleared when a write succeeds; a refusal with no reason no longer
says "tick Download books". About a day with tests. Not verified: what the owner's administrative key really answers.

**2. Three servers at once (the third finding). Cause found.** The Library is per server. The Journal adds all servers
together and takes each server's copy of a book for a different book; Lists does some of each. So a book read on
Grimmory whose history is also on BookOrbit gives twice the time, two sittings, two finishes, two ratings and two
reading logs; days read do not double. Three ways, cheapest first:
   - *a. The Journal gets the choice Lists already has: All, or one server.* Small, no database change. It hides the
     doubling when one server is chosen and leaves it in All.
   - *b. In All, each reading is counted once.* Two sittings from different servers at the same time on books with the
     same title and author (comics: series and number) are one sitting; the same for a finish on one day and for a
     rating. Counted on the device from what the servers sent, so a new device gets the same figures. Medium, no
     database change expected. The orchestrator's recommendation, with *a*.
   - *c. One server is the home of reading history,* and the others are places to read from. Fits only if the owner
     is moving to BookOrbit; history that lives only on Grimmory or Kavita would have to be moved there, which is a
     write to the server and a project of its own.
   The question that decides it: is BookOrbit replacing Grimmory and Kavita, or do all three stay for good?
   The review lists seventeen more places where three servers confuse (no server named on a Journal row or a
   download, two copies in Finished and in search, a rating changed on one copy only).

**3. Columns that scroll together (the second finding). It was built as designed.** The system pages say "One scroll
position" for the Journal and that a short column of Lists waits for the longest. The owner's word replaces that.
Proposal, design system first (`layout.md`, the Journal, Lists, card pile and list folder pages, and the prototype):
the header stays, each column is its own list under its own finger, each keeps its place. The Journal is one to two
days; Lists is three to five and the risky part (four places in three columns, the letter strip, folders that open
from where they lie). Suggested: the Journal first, judged on the tablet, then Lists.

**4. More faults a user would meet (25 found, the worst first).**
   - *Work that can be lost:* unsent reading, rating and review are deleted when the book is removed on BookOrbit
     (Grimmory and Kavita offer "Keep on this device"); a removal from a shelf whose answer was lost is forgotten
     without a word; highlights and notes are on the device only, nothing says so, and Delete has no undo.
   - *The server and the app disagree:* a change made on BookOrbit to a sitting, an old read or a note is not pulled
     (a new device can miss a book that has only a note); a place the server refused keeps "waiting to upload"; after
     an unexpected answer from a newer BookOrbit, reading sync stays off while Settings says "Synced"; "Everything is
     uploaded" does not count shelf changes; yabai marks a book read at 98 % where the library's own line may be 100 %.
   - *Highlights in the wrong book:* they are keyed by library and book number, not by server or account, so another
     account or a second BookOrbit can show them.
   - *Journal figures:* a sitting over midnight is whole in Days and split in Reading time; Days can say "without
     reading" over days the calendar counts; "in a row now" can be longer than "best"; "a typical sitting" can be the
     one long sitting; a re-read is folded into one reading log; comic page counts vanish after history is pulled.
   - *Reading:* a PDF or comic with a place in percent only opens at page one; an EPUB opens near, not at, the place
     on another device; a finish before midnight can move a day when the time zone changes before upload.
   - *Small:* the first sync shows no progress and starts again if interrupted; a shelf name can be blocked after a
     failed creation; "Asking Kavita" for a BookOrbit series; "Single books" for comics; no reason given why a
     BookOrbit shelf cannot be renamed or deleted; all servers share one mark in the rail.

**Proposed order** (each a Codex slice, reviewed, unit-tested on the PC; a version only on the owner's word):
   1. The key, with the losses that need no decision (unsent work kept, the forgotten shelf removal, the refused
      place, the two status lines that say too much) and the wrong texts. Small; could be 0.65.1.
   2. Three servers: the Journal's choice of server, then each reading counted once.
   3. The Journal's figures that are wrong on every server.
   4. Columns: the design system, the Journal, the tablet, then Lists.
   5. Highlights: sync with BookOrbit (the slice already planned), kept apart by server and account, undo on delete.

**The owner's answer (30 December):** "2 - probably a only", "3 - yes, fix design system and everything", "do all 5
points from proposed plan", "use codex for writing code reviewing", and Opus agents may be used for a surface review
before a merge if needed. So: three servers gets the Journal's choice of server only, not counting each reading once;
columns change the design system first and then the Journal and Lists; all five packages are built. Two build sessions
run side by side on files that do not overlap, each with Codex writing and a second Codex reviewing:
   - **Server lane** (`fix/1-key-and-losses`, then `fix/5-highlights-sync`): packages 1 and 5. It owns
     `source/bookorbit`, `data/bookorbit`, `feature/annotations`, `feature/reader-epub`, `feature/settings`,
     `feature/library`, `core/database` (Room 39 if highlights need it) and the texts.
   - **Screens lane** (`fix/2-journal-server-choice`, `fix/3-journal-figures`, `fix/4-columns`): packages 2, 3 and 4.
     It owns `feature/journal`, `feature/lists`, `core/ui-components` and `docs/design/`.
   Nothing is merged into `main`, pushed or released without the owner's word; status of each lane is in its own
   section below once it reports.

### The fixes after 0.65.0, joined (30 December, evening)

Both lanes finished and are joined on `fix/joined`, then merged into local `main` on the owner's word ("continue
watching agents and merge they work when it's ready"). Not pushed, not tagged, not on a device.

- **What is in it:** the server lane's `fix/1-key-and-losses` (`4e1ec3b2`, `3e0aac0e`), `fix/5-highlights-sync`
  (`c16e65df`, Room 39) and `fix/6-bookorbit-light-refresh` (`e5001d53`); the screens lane's
  `fix/2-journal-server-choice` (`3008fd6f`), `fix/3-journal-figures` (`ca534990`) and `fix/4-columns` (`5dfcaec2`
  the design system, `f8e7d707` the Journal, `f4735ecc` Lists). The two lanes touched two files in common
  (`AppViewModel.kt`, `UnifiedReaderScaffold.kt`); they merged without a conflict.
- **A sixth piece the owner added (30 December):** asked how often the full BookOrbit check should run and how
  Grimmory does it, the owner chose "Like Grimmory": BookOrbit refreshes by itself by the 15-minute rule and asks
  only about changed books; Sync in Settings and sign-in stay the full check. Details: "Slice 6" below.
- **Checked by the orchestrator on each commit:** only the lane's files, no detekt or lint baseline changed, no
  `@Suppress`, no server address or key, nothing under `ios/`; one new Room schema (39).
- **The full check on the joined code (the PC):** `testDebugUnitTest`, the five JVM modules, `:app:assembleDebug`,
  `:app:assembleDebugAndroidTest`, detekt and `lintDebug`: BUILD SUCCESSFUL, 3,502 tests, none failed, 46 skipped.
- **Seen on the joined build (tablet emulator, empty data):** the first-launch page, the Library, the Journal's empty
  state and Lists open; no crash. Each lane's own look is in its section and in its screenshots.
- **Not done before a version:** the review by a fresh Codex session of everything since 0.65.0, the app tests of the
  changed screens, and the walks with the pretend server. No fix round of either lane was reviewed a second time.
- **Not verified:** the owner's administrator key; the real app with the owner's three servers; how the separate
  columns feel under a finger; a highlight made in yabai seen in BookOrbit's web reader; the upgrade from Room 38 to
  39 on a device (a migration test covers it).
- **Waits for the owner:** signing in to another BookOrbit account can retire the old account's unsent work before the
  new sign-in succeeds; conflicting unsent reviews of two merged books collapse into one; Kavita's Want to read notice
  can say "saved" when it was not (outside both lanes); "A to Z" standing over two columns in Lists; a short column
  ending in empty space; the Journal's three time-zone cases; findings 10, 11, 12 to 14 and 23 (first part) of the
  review of 0.65.0. The shared design system now says each tablet column scrolls on its own: the iPhone orchestrator
  needs a note for the iPad before it builds there.

### The checks before a version (30 December, evening, on the owner's word "Pre-version checks")

Run on local `main` after the join; no release yet.

- **Review by fresh Codex sessions of everything since 0.65.0** (two readers, read-only, one for the server side and one
  for the screens): `docs/plans/research/after-0.65.0-review-server.md` (four blockers, five to fix, one for later)
  and `after-0.65.0-review-screens.md` (no blocker, seven to fix, three for later).
- **One fix round** (two Codex writers on separate folders, a failing test first for each): all four blockers and the
  twelve "should fix" findings. Commits `49b6c801` (Journal and Lists) and `8cf36dc6` (BookOrbit). One detekt finding
  after it (`ReturnCount` in `BookOrbitReconciliation.kt`) was fixed by hand. This round was not reviewed again.
- **Decided by the orchestrator in that round, for the owner to overturn:** a highlight made in 0.65.0, before sync
  existed, has no owner. It is no longer given to the signed-in account (the reviewer's first blocker: on a device used
  by two accounts one would receive the other's notes). It stays on the device, shown in its book, never uploaded,
  never waiting. Sending such highlights to BookOrbit on purpose would be a new action and a design decision.
- **Also changed for a user:** without a first full Sync the automatic refresh does nothing and Settings says "Use Sync
  in Settings to update this library"; the automatic refresh leaves a book whose file was replaced on the server to
  the full Sync; the Library takes Finished from BookOrbit's status for every format.
- **New dependency:** `feature:lists` now uses `feature:journal`, so that a finished list's time is counted by the same
  rule in both. `ARCHITECTURE_RULES.md` does not forbid it; say if it should move to a shared module.
- **Left for later, by the reviewers' ranking:** a queued Read again that Settings does not count (server 10);
  overlapping sessions across a finish (screens 8); an open Most read sheet that keeps old results (9); day and
  reading-log pages computed during composition on a very large journal (10, not measured).
- **The PC, after the round:** all unit tests, the JVM modules, the debug app and its test APK, detekt and lint: 3,520
  tests, none failed; detekt clean after the hand fix (the BookOrbit module's tests and detekt and the app build were
  run again; the whole suite was not).
- **App tests on the final code** (PC tablet emulator, fresh install, `pm clear` between classes): `LoopJournalTest`
  (3), `LoopJournalPeriodsTest` (2), `LoopJournalReviewTest` (10), `LoopListsDrawerTest` (7), `LoopListsOverviewTest`
  (2), `LoopListEditorTest` (5): 29 run, 29 passed. Before the round `LoopJournalTest.finishedDayOpensTitleWith`
  `PrivateReview` failed: the test scrolled the first list, which is now one of two columns; the test was changed.
- **Walks with the pretend server on the final code:** all 16 pass (`compact`, `grid`, `recovery`, `progress`,
  `pending`, `write`, `defaults`, `seriesEnd`, `archive`, `reader`, `stopping`, `disconnected`, `transfer`, `resume`,
  `outage`, `catalog`). Before the round `progress` failed for the same reason as the app test. The pretend server is
  Kavita's; there is no walk for BookOrbit. The pictures were not compared one by one.
- **Not run:** the phone emulator for the app tests; the app tests of `feature:journal` and `feature:reader-epub`
  themselves (`JournalDaysComposeTest`, `ReadiumHighlightRangeTest`), which need their own test packages.


### After 0.65.1: the owner's tablet, the sync test and the fix round (30 December, night)

The owner installed 0.65.1 and reported four things; the orchestrator then drove the owner's tablet (0.65.1) against the
owner's server, on the test book only, and undid every test write.

**Sync, as measured on the tablet.** Place, reading/finished, a sitting, rating and note go up within seconds. A place,
rating and note set on the server arrive with "Refresh library"; "unread" set on the server arrives only with a full
Sync (decided, the Settings text says so). A highlight's colour and note from the server arrive when the book opens; a
delete goes up at once. Not tested: a comic (every issue of the test series shows twice, the copies could not be told
apart), shelves, bookmarks, a phone.

**Fixed on `fix/after-0.65.1` (`f98f68d2`), not merged, not released.** All unit tests, detekt, lint and the app build
pass on the PC.
- A new highlight was not uploaded until "Retry now" or reopening the book: the reader saved the mark's place while the
  upload was in flight, and the uploader took that for a concurrent edit and skipped the send. Checked for real on the PC
  emulator with this build: uploaded within five seconds, once, no duplicate after reopening.
- The chapter on a reading card follows a place pulled from the server (it kept the old chapter); dropped where it cannot
  be known (Kavita's spine positions).
- Settings › Reading progress sync: "Discard unsent reading" for books that left Grimmory or Kavita, beside Keep (deletes
  only the unsent rows shown, sends nothing); no "Up to date" tick while a book waits for a choice; a waiting row shows
  the book's title, not "Book 2351".
- Lists: a Kavita or Grimmory list keeps the server's count (the overview said "Empty" for lists whose books were not
  matched locally); tab and column counts come from one figure. Not yet seen on the owner's tablet.
- Reader: the 1 dp line between the two pages of a spread is gone (the owner's choice; system page and prototype first).

**The owner's choice of the sketches (30 December, "Journal B, pile A"), built on the same branch.** Sketches:
`docs/design/after-0.65.1/`. System pages first, then code; full check passes; seen on the PC emulator with the owner's
BookOrbit data (read only) at tablet and phone size.
- Journal, Days: a finish with no sitting of that book on that day is a row with the cover, "Finished", the stars and a
  tick in the time column; under its own sitting it stays the small mark. A finish-only day keeps its star in Overview
  and Year (it was hidden). With enlarged text the stars go below the label (the coder's choice, not yet seen by the owner).
- Library: the pile has no 12-card limit; chip and pile count one deduplicated set; "5 of 33" and one line on the order
  (reading order's next book, then latest reading from any device, then saved progress, then title). Covers and colour
  load for the front card and three each side only. A series whose last issue is finished but earlier ones are not gets
  its card. On phones the fold reserves room for a two-line title so the hint is not cut.
- Not judged: how a 33-card pile feels on the owner's tablet; the Lists count fix with Kavita and Grimmory data.

**The checks before 0.65.2 (30 December, night, on the owner's word "Release 0.65.2").** One Codex review of everything
since 0.65.1 (`docs/plans/research/after-0.65.1-review.md`: 6 blockers, 13 should-fix, 2 later), one fix round by three
Codex writers, then on the final code: all unit tests, detekt, lint, 57 app tests (`LoopJournalTest`,
`LoopJournalPeriodsTest`, `LoopJournalReviewTest`, `LoopListsDrawerTest`, `LoopListsOverviewTest`, `LoopLibraryPileTest`,
`LoopCoverPileTest`, `LoopLibraryReviewTest`) and all 16 server walks pass. The fix round was not reviewed again.
- **"Discard unsent reading" for Grimmory and Kavita is held back** (the orchestrator's decision, the owner can overturn
  it). Findings 1, 2, 3 and 6: it could delete another account's unsent reading after a reconnect, take a half-loaded
  catalogue for proof that a book is gone, race with a refresh, and delete a synced review with an unsent rating. The
  code is removed; BookOrbit's own Discard is as in 0.65.1. It returns as its own piece of work with its own review.
- **Not fixed, older than 0.65.0, to go with that work:** finding 4 (a refresh clears the unsent place of a book that left
  the server), 5 (a full sync marks an absent book's unsent rating or review as sent), 9 (Keep acts on what is pending
  now, not on what the page showed).
- Fixed: 7 (a create receipt already linked to another highlight), 8 (pending progress of a missing book vanished from
  the summary), 10, 11, 12, 20 (server list counts: unknown says nothing, a confirmed zero says "Empty", one count in
  folder, search, sheet, tabs and columns), 13 (a pulled Kavita EPUB place uses its percentage; without one the page
  figure stays), 14, 15 (the pile's order and pace are worked out once per history change, off the main thread; colours
  for seven cards), 16 (the chosen card is kept by book), 17 (order inside a series), 18 (the chip counts what its tap
  opens; an unopened next book of a reading order is one more card, counted by the position only), 19 (an app test's
  matcher).

**Open, waiting for the owner.**
- "Discard unsent reading" for Grimmory and Kavita, with findings 4, 5 and 9: its own slice, not started.
- The place goes to BookOrbit as a percentage only: an ordinary page turn gives no exact EPUB position, so an exact one
  needs a change in the EPUB reader. Not started.
- The annotation's origin reads "web" on the server; the 3.14.0 contract does not show another value is accepted.
- One 31-second sitting on a real book (opened by mistake during the tablet test) is on the server and in the Journal;
  left for the owner to keep or delete.
- The `yabai-test` API key should be replaced: it was shown once in a tool output on this Mac while signing in on the
  emulator.


## Fixes after 0.65.0: the server lane

Packages 1 and 5 of the proposed order, Android only, started 30 December 2026. Codex writes, a second Codex session
reviews, unit tests and detekt run on the PC; briefs, reports, reviews and PC logs are in `/tmp/yabai-fix/s/` on the Mac.
Nothing is merged into `main`, pushed, tagged, released or installed.

### Status

| Slice | Branch | State |
|---|---|---|
| 1a | `fix/1-key-and-losses` | Done, `4e1ec3b2`. The key, and the losses that needed no decision (a to e below). Tests on the PC after the fix round: `data:bookorbit` 53, `source:bookorbit` 162, `source:core` 28, `feature:settings` 81, `app` 646, none failed; detekt clean on those five modules. Review "not ready", 16 findings, one fix round (13 fixed, 2 left, 1 moved to 1b), not reviewed again. |
| 1b | `fix/1-key-and-losses` | Done, `3e0aac0e` (f to k below). Tests on the PC after the fix round, eleven changed modules: 1,881, none failed (`data:bookorbit` 56, `source:bookorbit` 194, `source:core` 28, `feature:settings` 83, `feature:annotations` 8, `feature:library` 421, `feature:reader-core` 77, `feature:reader-epub` 185, `feature:reader-pdf` 22, `feature:reader-comics` 159, `app` 648); detekt clean on them; the app tests compile. Review "not ready", 15 findings, one fix round (13 fixed, 1 not possible with a key, 1 the Journal lane's), not reviewed again. |
| 5 | `fix/5-highlights-sync` (on top of slice 1) | Done, `c16e65df`. Highlights and notes sync, Room 39. All unit tests on the PC: 3,370, none failed; the app builds; detekt clean; lint without errors. Review "not ready", 18 findings, one fix round (all taken), not reviewed again. Seen on the emulator against the owner's server, both ways. |
| 6 | `fix/6-bookorbit-light-refresh` (on top of slice 5) | Done, `e5001d53`. The 15-minute automatic refresh that asks only about changed books: 5 requests when nothing changed, 17 for three changed books; pulls only. All unit tests on the PC: 3,403, none failed; the app builds; detekt clean; lint without errors. Review "not ready", 17 findings, one fix round (all taken), not reviewed again. |

### Slice 1a: what was built

- **a. The key.** Cause, read in BookOrbit 3.14.0's source (`api-key.authenticator.ts`, `narrowToApiKey`): for a key,
  `/auth/me` answers `isSuperuser` = "the owner is an administrator and the key has administrator access", and the
  permissions are only the boxes ticked on the key (the response builder usually sends `["*"]` for a superuser). The
  server lets a superuser download whatever the list says; yabai looked only for `library_download`. Now a superuser may
  download. The stored answer is corrected at the next sync (also when the choice of libraries is unfinished), at the
  health check and when the library chooser opens; a late answer for an old key or another account changes nothing.
  The fixture `auth-me-superuser.json` is built from that shape: **not recorded live**, the key on this Mac is the
  ordinary test key.
- **"Can only read".** No answer of BookOrbit tells a key whether it may write. So: a full sync tries the waiting writes
  once although the mark is set; the mark goes when the server accepts a write (after its answer passed yabai's checks),
  or when a library answers with the level `editor` or `owner` (a read-only key is capped at `viewer`). Being a superuser
  never clears it, and no test write is made.
- **A refusal with no reason** says "BookOrbit refused this download. Check the key and its access to this library."
- **b. Unsent work of a book that is gone.** A plain 404 does not prove deletion (BookOrbit answers the same for a book
  the key may no longer see), so Settings calls such books "not available on BookOrbit now", keeps their unsent reading,
  rating and review, and offers Keep on this device or Discard. Discard looks at the book again first and acts only on
  the records that were shown. The evidence is forgotten when the key changes or the book is back.
- **c. A shelf removal whose answer was lost** stays pending when the refresh shows the book still there; it is never
  sent again by itself; Settings shows it, and the user retries by removing the book again in Lists. A missing member
  settles a removal only when the book itself is visible to the key. Want to read got the same treatment. No line in
  `feature/lists` was needed.
- **d. A refused place.** BookOrbit's answer `superseded` (checked in full: file, 0 to 100 %, a newer time) settles the
  upload with the server's place. The two-minute rule stays for places that were only pulled.
- **e. Status.** "Uploads paused" on the server's row and a notice that reading uploads resume after BookOrbit or yabai
  is updated; the hold is **not** lifted by a good sync at the same version (the sync does not prove the route that
  failed works again). "Everything is uploaded" waits for both queues and counts shelf and Want to read changes; a
  synced library with changes waiting says "Library up to date · 2 changes waiting".
- **From the review, old faults fixed on the way:** a rating or note changed while the last one was uploading was
  overwritten; a `saved` answer carrying another device's place was taken for yabai's own; a failed or kept place could
  be deleted when the server merged two books; a finish could wait for ever after a refused place.

### Left by slice 1a, for the owner

- **Signing in to another account** can retire the old account's unsent work before the new sign-in has succeeded
  (review finding 6; `BookOrbitProgressSyncService.kt:75-85`, `AppBookOrbitCoordinator.kt:102-119`). An old fault; it
  needs its own design.
- **Conflicting unsent reviews** of two books the server merges still collapse into one.
- **Not seen:** nothing of 1a was looked at in the running app yet, and the owner's administrator key was never used.

### Slice 1b: what was built

- **f. What a sync brings.** Every sync now reads the user's paged reading history and timeline (also for libraries
  hidden from Statistics, each chosen library asked by name) and then, for each book with history, its detail (rating,
  note, reads; more than 20 reads are paged) and its exact place. BookOrbit gives a key no "changed since" for notes or
  places, so nothing can be skipped without missing a change. **Cost, pinned by a test that counts requests, not
  measured live:** for 16,000 items with history on 300 books, 687 requests with one chosen library and 691 with three
  (80 for the catalogue, 3 to sign in, history and timeline pages, 300 details, 300 places, 1 for shelves), the same on
  a first sync, an unchanged one and one with a changed sitting, old read and note. The per-book requests run four books
  at a time. Before, an unchanged sync made about 86. Whether that price is right is the owner's choice.
- **Not possible with a key:** a book whose only activity is a personal note is not found on a new device. The
  catalogue card carries no note, and BookOrbit's notebook list answers only its own apps. It needs a change in
  BookOrbit (a note list for keys, or a mark on the card).
- **g. The finish line.** The library's own threshold replaces the fixed 98 % (BookOrbit's default is 98; kept in the
  encrypted BookOrbit store by library, no database change). yabai sends progress and takes the status from the
  server; it sends a status only for Mark as read, Mark as unread and Read again. Found in review and fixed: opening a
  finished book below 10 % told BookOrbit to start a re-read, which clears the book's places there; a predicted finish
  could become an invented old read after a restart; Mark as read could be dropped for an abandoned or held book.
  Read again now keeps the place on both sides.
- **h. Places.** A PDF or comic whose place is a percentage only opens there once the length is known. **A fault that
  was not among the 25:** BookOrbit counts PDF and comic pages from 1 (its web readers save `page + 1`), yabai sent its
  index from 0, so a place moved one page in each direction. Converted at the BookOrbit boundary; highlights' pages
  stay from 0 as BookOrbit has them. Places 0.65.0 already uploaded stay one page early.
- **Comic page counts in history (finding 17, the source's side).** A pull keeps the fractions and fills the page
  count of the session's own file, read from the archive route, kept by server, account and file, never taken from
  another file or from unverified book data. The Journal derives pages from both (the screens lane).
- **i.** A shelf name is free again after a failed creation: the retry reads the server's list first, adopts a new
  shelf of the user's with that name, creates one if there is none. The library picker asks for the list each time it
  opens and keeps the cached one on failure.
- **j.** Delete on a highlight has Undo (both paths, also after the sheet closed); the Highlights sheet says they are
  kept on this device for now (goes away for BookOrbit in slice 5).
- **k. Texts.** No "Asking Kavita" for BookOrbit; "Single issues" for comics; the key's help with Settings › You ›
  API keys and both kinds of key; Want to read names BookOrbit only for a book it will take. The line why a BookOrbit
  shelf cannot be renamed or deleted is in `feature/lists` and was handed to the screens lane.

### Left by slice 1 (not done, by the brief)

Finding 10 (an EPUB's exact place across devices), 11 (time zone before upload), 12 to 14 (series labels and filters),
23 first part (progress of the first sync). None looked like an hour's work. Kavita's Want to read note has the same
fault BookOrbit's had (names Kavita for an item Kavita will skip); `source/kavita` is outside this lane.

### Slice 5, settled before any code: how each side writes a place (30 December)

Read in BookOrbit 3.14.0's source (server at `/tmp/bookorbit-read-3140`, the web client from the public repository at
tag `v3.14.0`) and tried on book 2351 only.

- **Both write a standard EPUB CFI range.** BookOrbit's web reader is foliate-js (`client/public/assets/foliate/`
  `epubcfi.js`, called without a node filter): `epubcfi(/6/<spine>!<common element path>,<start>,<end>)`, text steps odd,
  offsets in UTF-16 units, counted from `<html>`. yabai writes the same form (`EpubHighlightsCfi.kt`).
- **yabai to BookOrbit, tried.** A highlight made in the app on the emulator (51 characters in chapter 2) was stored as
  `epubcfi(/6/14!/4/34,/1:65,/1:116)`. A resolver written for this test from the CFI rules, run on the book's own file,
  returns exactly the highlighted words. Posted to BookOrbit with a key it was accepted, `positionStatus: exact`.
  **Not seen by eye in BookOrbit's web reader:** that needs the owner's sign-in.
- **BookOrbit to yabai: places agree, but two things must be built.** (1) foliate adds `[id]` assertions to steps
  (`/6/14[id154]!/4/36[p12],/1:0,/1:30`) and may end a range on an element; yabai's own check accepts bare numbers
  only, so the reader needs a real CFI parser. (2) yabai does not draw from the CFI at all: it draws from Readium's
  locator (the file, the words, and the text before and after). A highlight from the server has only the CFI and the
  words, and the words alone would land on their first occurrence in the chapter. So the app resolves the CFI in the
  chapter's file, takes the words and their surroundings from there, and builds the locator; if the words at the CFI are
  not the highlight's words, the highlight is listed but not drawn ("place not found"), never drawn elsewhere.
- **Routes a key may use** (none is closed to other apps): per book `GET/POST books/:id/annotations`,
  `PATCH/DELETE books/:id/annotations/:annotationId`; across all books `GET annotations` (paged, at most 100, filters,
  `status=active|trashed`), `POST annotations/:id/restore`, `DELETE annotations/:id` (removes from the trash for good).
- **What a change can be:** `PATCH` takes note, colour, style and star only; a place or the words cannot be changed.
  `DELETE` on the book's route moves the highlight to BookOrbit's trash; it can be restored.
- **Colours:** BookOrbit has ten, the first four are yabai's four (yellow `#FACC15`, green `#4ADE80`, blue `#38BDF8`,
  pink `#F472B6`). The other six map by BookOrbit's own table for four-colour devices (orange and gray to yellow, olive
  to green, cyan to blue, red and purple to pink); an unknown colour maps to the nearest. The server's colour is kept
  and only replaced when the user changes the colour in yabai.
- **Test writes, undone and checked:** one highlight created on book 2351, its note and colour changed, deleted, removed
  from the trash; afterwards the book's list, the active list and the trash for book 2351 were empty. Log:
  `/tmp/yabai-fix/s/writes.log`.

### Slice 5: what was built (30 December, `c16e65df`)

Highlights and notes of EPUBs sync with BookOrbit both ways. Not in it, by the brief: PDF highlights, comic page notes,
bookmarks, the Notebook, Grimmory, Kavita.

- **Whose highlight it is (finding 4).** Room 39 adds four columns to `annotations`: the owner (server and account, the
  same identity the lists use), the server's own colour, the last contents the server confirmed, and the file the place
  was written for. Another account on the same server, or the same account on another server, cannot see, count, change,
  delete or claim a highlight. Local, Grimmory and Kavita highlights have no owner, as before.
- **Highlights made before sync** are claimed once: at the first start after the update when exactly one BookOrbit
  account is signed in; if that start is signed out, at the first highlights sync with a confirmed choice of libraries.
  They are then uploaded once. One with no CFI cannot be uploaded and stays on the device.
- **Push.** A new highlight, a changed note or colour, a deletion (to BookOrbit's trash) and Undo (restore, same id) are
  sent by the full sync and when the book is opened; they follow the same "may write" rule and the same refusal marker as
  reading. An unanswered create is looked for among active and trashed highlights before anything is sent again; several
  possible matches stop automatic sending and Settings offers Keep on this device or Discard.
- **Pull.** A full sync reads the hub's active and trashed pages (100 a page); opening a book reads its list. A new
  device rebuilds every highlight this way. A highlight missing from both lists is removed only after the book's own list
  confirms it; unsent work on a book that is gone or closed to the key is kept and shown in Settings.
- **Who wins.** A newer change on the server wins over an unsent change or deletion here; a deletion on the server wins
  unless the user tapped Undo; an administrator's merge that only moved the time does not count as a change. On adoption
  the server's note, colour and style are kept; a different note here is appended below the server's and waits as an
  unsent edit. BookOrbit has no conditional write, so between yabai's read and its write a change made elsewhere in those
  moments can still be overwritten.
- **Colours.** The first four of BookOrbit's ten are yabai's; the other six are shown as the nearest of the four by
  BookOrbit's own table, and the server keeps its colour until the user changes the colour in yabai.
- **Places.** A real CFI parser (`EpubCfiRange.kt`, `EpubCfiChapter.kt`) reads foliate's form with `[id]` steps and
  ranges that end on an element. The app resolves the CFI in the chapter's file, checks that the words there are the
  highlight's words, and builds Readium's locator from them. If they are not, or the chapter holds CDATA, script,
  template or noscript (where the count of characters is not safe), the highlight is listed but **not drawn**: never on
  other words. A highlight written for another file of the book asks BookOrbit to convert it (`readerFileId`).
- **The Undo toast** was drawn over the sheet's text in slice 1b. Now the sheet closes on Delete and the toast stands
  above the bottom bar.
- **Cost.** A full sync adds `max(1, ceil(active/100)) + max(1, ceil(trashed/100))` requests, plus one per distinct book
  with unsent work that needs a look, plus the writes themselves. With 1,200 highlights and an empty trash: 13, so the
  16,000-item example of slice 1b goes from 687 to 699 (one library) and 691 to 703 (three). Pinned by tests, not
  measured live. Opening a book: one request, two when the place must be converted.
- **Review:** "not ready", 18 findings, all taken in one fix round (finding 11 by the careful way above: unsafe chapters
  are not placed). The fix round was not reviewed again.
- **New app tests, compiled but not run:** `ReadiumHighlightRangeTest` in `feature/reader-epub` (three cases).
  `EpubReaderEdgeTapSmokeTest.kt` and `SampleEpubPublicationSupport.kt` were changed so that it compiles.

### Final checks on `c16e65df` (the PC, 30 December)

`testDebugUnitTest`, the five plain Kotlin modules' `test` (with `:data:bookorbit:test`), `:app:assembleDebug`, `detekt`
and `lintDebug` in one run: build successful, 3,370 tests, none failed; detekt clean; lint without errors and without a
new baseline entry. Database tests were run twice after the bump; `39.json` did not change in the fix round.

### Seen on the tablet emulator, against the owner's BookOrbit (book 2351 only)

Screenshots: `/tmp/yabai-fix/s/seen/`. Slice 1 was seen on the build of `3e0aac0e`, slice 5 on the build of `c16e65df`,
installed over it (the upgrade from Room 38 to 39 ran on real data, no crash).

- No download warning for the test key (an ordinary key with the download box ticked); the first sync of 15,821 books
  ended normally. The administrator's key was not tried: there is none on this Mac.
- The highlight made before the update was claimed and uploaded once, with the same place and colour.
- A highlight created on BookOrbit in the web reader's form (with ids, blue, with a note) appeared in the app and is
  drawn on exactly its words; the app's own is drawn on its words beside it.
- Delete in the app: the highlight went to BookOrbit's trash at once. Delete then Undo: the same highlight (same id) is
  active on BookOrbit again.
- A colour and note changed on BookOrbit, and then a deletion there, arrived in the app when the book was opened.
- Everything the test wrote was removed and checked with GETs: both highlights deleted and purged from the trash; the
  four sittings, the read-through and the saved place that the app wrote for book 2351 while it was open were deleted.
  The book is unread again with the owner's one sitting from April. **Not put back exactly:** its status now says it was
  set by hand, with today's time. Log: `/tmp/yabai-fix/s/writes.log`.

### Not verified, and what waits for the owner

- A highlight made in yabai was **not seen by eye in BookOrbit's web reader** (it needs the owner's sign-in); the server
  accepted it as `exact`, and a resolver written apart from the app returns its words.
- No new highlight was made by hand on the final build (text selection over adb); the uploaded one was made on the
  earlier build. Highlights in chapters with CDATA or scripts, a second file of a book, and two accounts were tried only
  in unit tests.
- Nothing ran on the owner's tablet or phone; the three fix rounds were not reviewed again; no app test was run.
- For the owner to decide or know: the cost of a sync (above); a book that has only a note cannot be found on a new
  device with a key (needs a change in BookOrbit); replacing the account can retire the old account's unsent work
  (review 6 of 1a); places uploaded by 0.65.0 stay one page early; findings 10, 11, 12 to 14 and the first part of 23
  were left by the brief.

### Slice 6: BookOrbit refreshes by itself (30 December, `e5001d53`, branch `fix/6-bookorbit-light-refresh` on top of slice 5)

**The owner's words (30 December):** asked "How often should it run? How grimmory runs?", then chose option B, "Like
Grimmory: add a 15-minute automatic refresh that asks only about changed books", and "use codex for it too".

**What started a BookOrbit sync before this slice:** only taps. Sign-in, Sync in Settings and the library's two refresh
buttons ran the full sync; `BookOrbitProfile` had no `FAST_SYNC`, so the 15-minute rule skipped it, and there is no
worker.

**What is built**

- The full sync (sign-in, Sync in Settings) is unchanged, with its request counts (`BookOrbitFullPullTest` untouched).
- BookOrbit now has `FAST_SYNC`: the existing rule (`AppLibraryAutoRefreshCoordinator`: the library shows, the last
  refresh was 15 minutes ago or more, not offline, not syncing) runs a **light refresh**, and so do the library's two
  refresh buttons. With an unfinished choice of libraries the automatic refresh does nothing; a tap still opens the
  choice.
- **How it finds changes.** BookOrbit 3.14.0 has no "changed since" filter, count or ETag; it does sort the book query by
  `updatedAt` and by the user's last reading. So: `auth/me`, `libraries`, page 1 (200 books) sorted by `updatedAt`, page
  1 sorted by last reading, page 1 of the reading history. A further page of the `updatedAt` walk is read only while a
  whole page is newer than the mark kept from the last pull (the server's own times, never the device clock).
  3.14.0 does not send `lastReadAt` on a card, so reading elsewhere is seen by a changed card or by a book that moved up
  in the last-read order of those 200.
- **A changed book** gets its card saved (a new book with its series, the siblings' order as the full sync saves it) and
  the same per-book reading reconciliation as the full pull, four requests a book.
- **The light refresh only pulls** (decided after the review). It sends nothing and settles nothing. A book, shelf or
  Want to read entry with unsent or failed work is left alone and looked at again later; waiting work goes up as before
  this slice (a reader closing, the upload trigger, Sync in Settings). It removes no book, place, sitting or highlight
  and never takes a missing book for gone.
- Marks and fingerprints are saved only after the data is really written; a failure leaves the marks and keeps the books
  already done, so a retry asks only about the rest. The fingerprints sit in their own encrypted store, written only
  when they change.
- Settings: the Sync row says "Last full sync ..." and, below, what the automatic refresh brings and what waits for
  Sync. The hub's line goes by the last full sync.

**What waits for the next Sync in Settings** (accepted; the Settings line says it): a rating, note or status set by hand
elsewhere without reading; an old read added by hand; a removed or moved book; highlights of a book that is not opened;
history in libraries excluded from Statistics; a new sitting on another device that changes neither the card nor the
order of the first 200 books; reading elsewhere on more than 200 books between two refreshes.

**Proof**

- Requests, pinned by tests on the 16,000-book example (`BookOrbitLightPullTest`, `BookOrbitLightRetryTest`): unchanged
  light refresh **5**; three changed books (one new, one read further elsewhere, one metadata only) **17**; unchanged
  again 5; the full sync as before (699 and 703 with highlights).
- Storage, pinned by `BookOrbitLightStorageTest`: the fingerprint store for 16,000 books is about 739 kB encrypted and is
  not rewritten by an unchanged refresh, which writes about 2.3 kB.
- **Live, on the PC emulator against the owner's server with the test key, read-only** (network traffic of the device
  after the tap, sampled five times a second): a full Sync from Settings, nothing changed: traffic for about 18 s,
  3.6 MB received; a light refresh from the library's menu, twice: about 1 s and 1.5 s, 72 and 76 kB. These numbers show
  the ratio only; an emulator says nothing about speed on the owner's devices, and saving after the traffic is not in
  them. Nothing was written to the server: no book was opened.
- Tests on the PC, final code: all unit tests 3,403, none failed; the app builds; detekt clean; lint without errors, no
  baseline change.
- Review: "not ready", 17 findings; one fix round took all of them (1 to 5 and 11 by the pull-only decision), plus a
  short follow-up for a name clash and detekt. The fix round was **not reviewed again**.

**Not verified:** the automatic start after 15 minutes was not waited for on the emulator (the rule is covered by
`AppLibraryAutoRefreshCoordinatorTest`; the refresh itself was started from the library's menu); a light refresh with
real changes on the server was not tried live (no write was made for it); nothing ran on the owner's devices; no app
test was run.

## After 0.65.2: the six tablet findings (31 December 2026)

The owner tested 0.65.2 and chose: "Let's do 1 - 5, and add 6 to plan". Research: `research/0.65.2-tablet-findings.md`. Item 6 (the Journal's slow server tabs) is in `ANDROID_REVIEW_PLAN.md`.

Built and joined on `fix/after-0.65.1` (all unit tests, detekt and lint pass; seen on the emulator with real BookOrbit data, tablet and phone); not on main:

- **Settings says what waits** (item 1): the server row reads "1 book needs your choice" / "1 reading update waiting" / "1 reading upload failed", and the server page has a row to Reading progress sync. Kavita and Grimmory say "Rating or review" because their stored edits don't record which changed. Not seen on the emulator (nothing was waiting): unit tests only.
- **The five covers on the server page are gone** (item 2) and the count says "items". My choice, not "Recently added"; the owner can overturn it.
- **The pile's order line is gone** (item 3); only "1 of 33" stays. A series' unopened next volume says "Next in series" and "Read volume 4".
- **The book page fetches covers** (item 4, first part): related rows, the main jacket, the tag sheet.
- **The pile and its chip follow the library picked in the heading** (item 5), not Search or other filters; the chip's tap stays in that library. Inside a picked library the chip counts every pile card, so the list it opens can hold one book fewer (an unopened reading-order successor).
- **Unsent reading of a book that left Grimmory or Kavita is no longer lost** (review findings 4 and 5 of `research/after-0.65.1-review.md`): a refresh keeps its unsent place, a full sync leaves its unsent rating or review failed instead of marking it uploaded. Reviewed by a second Codex session, one fix round. Known and open: such a record is matched by server type and book number only, so after connecting a different server of the same type it could be sent to the wrong book.

**The safe Discard for Grimmory and Kavita is written but held back.** Branch `wip/discard-room40` (Room 39 to 40, owner identity, removal evidence, Keep and Discard per book). Its review, `research/discard-room40-review.md`, found seven blockers for Grimmory and Kavita and none for a BookOrbit-only device: ordinary unsent uploads can become Keep-only after the update, the migration can give one account's reading to another, a rating-only edit can delete a server review, an incomplete but successful catalogue can authorise Discard, a kept review can be uploaded later, and two accounts' records with the same book number are mixed in the reader, the Journal and Settings. Keep on this device already exists for a removed book and clears the waiting change. The owner chose on 31 December 2026: "Discard later. Ship the rest as 0.65.3 first, return to Discard afterwards." So 0.65.3 ships with Keep only; the branch stays parked until then.

**The single cover component is in** (item 4, second part): every jacket goes through `BookCover` in `feature:library-covers` with one policy (`BookCoverPolicy`), at most four downloads at once; the old per-screen wiring is gone. Reviewed (`research/cover-component-review.md`), one fix round. Left open because they were already in 0.65.2 and need measuring on the tablet: a backlog of requests after fast scrolling on a slow server, failed covers retried on every revisit, the pile's colour not following a cover that arrives in another size.

### The checks before 0.65.3 (31 December 2026, on `fix/after-0.65.1` at `93a50763`)

- All unit tests, detekt and lint pass. App tests on the emulator: 67 of 67 in ten classes (LoopJournalTest, LoopJournalPeriodsTest, LoopJournalReviewTest, LoopListsDrawerTest, LoopListsOverviewTest, LoopLibraryPileTest, LoopCoverPileTest, LoopLibraryReviewTest, LoopBookHostTest, LoopTagsTest). All 16 server walks pass. Seen on the emulator with real BookOrbit data: Library, pile in a picked library, book page, Lists, Journal days, Settings, Cached covers; phone at normal and 1.6x text.
- Review of everything since 0.65.2: `research/before-0.65.3-review.md`. Fixed in one round: a series with issues in two libraries dropped out of a scoped pile; a queued upload could settle after its book was removed; closing a reader re-saved a stored place; Keep reached from one server's row stopped the other server's uploads too; "Read volume 4.5"; BookOrbit series roots took the slow cover path. The fix round was not reviewed again.
- Knowingly open in 0.65.3: a kept record of a removed Grimmory or Kavita book is matched by server type and book number only (review 1; closed by the Discard branch); after the last library disappears and the app restarts, the record shows as waiting, not as a choice (review 6; same branch); the selected pile card resets when the library changes; the position can be clipped in a 240 dp high split window with large text.
- Not done: the version bump, main, the tag. They wait for the owner's word.

### The safe Discard after three rounds (night of 31 December 2026)

The owner asked for it to be finished by another Codex session overnight. Where it ended, on `wip/discard-room40` (three WIP commits, never merged):

- Round 2 (`573a3d19`) passed every unit test, detekt and lint. Its review, `research/discard-room40-review-2.md`, said block again: of the first 14 findings 8 fixed, 5 partly, 1 not; six new blockers (reading still reaches the wrong account when the account was changed before the update; an old rating-only edit can delete a server review; connecting a second account can make later syncs fail on a database constraint; the reader can fetch one account's book while saving for another; an ambiguous 404 can authorise Discard; removal evidence can go stale).
- Round 3 was told to make the feature smaller until it is provably safe. Its result: **no Discard at all for Grimmory and Kavita** (neither server gives an unambiguous "this book does not exist" answer), and, because Room 39 data cannot tell an unchanged login from one that was switched before the update, unsent reading from before the update would no longer upload even on an unchanged server, and downloaded files without an owner may need downloading again. Not built, not tested, not reviewed.
- My reading: the branch now delivers no Discard and would make the update worse for a user with one unchanged server. It should not be merged. What is worth keeping from it, as a much smaller change later: tie each new waiting record to the connection it was made on, so a kept record cannot be sent to another server. Waiting for the owner.

### The simple Discard (31 December 2026, after 0.65.3)

The owner, on the three rounds above: overthought. Decision: a Discard button beside Keep for a Grimmory or Kavita book that is missing after a full sync that succeeded in this run, with a confirm that names the book. No database change, no account identity, no proofs; the confirm is the guard. `wip/discard-room40` stays unmerged.

Built on `fix/simple-discard` (from 0.65.3): `DiscardUnsentReadingUseCase` in `source:core`, the rows in `feature/settings/DiscardRemovedReading.kt`. Discard deletes the unsent place with the reader's state and the waiting reading sessions; an unsent rating or review stops waiting but stays on the device (the stored row cannot tell a new entry from an edit of a synced one). A record that changed since it was shown, or whose book came back, is skipped. BookOrbit's own Keep and Discard are unchanged. All unit tests, detekt and lint pass. Not seen running: the emulator has no Grimmory or Kavita with a removed book; the owner's tablet has that case.

After a short Codex review (no blocker, two should-fix, one later, all fixed): the confirm no longer promises that a rating or review stays; Discard needs a full sync in this run and a fast refresh that changes the catalogue takes it away until the next one, with a hint under Keep; Grimmory now reports whether a refresh changed the catalogue (it said "changed" every time, which would have removed Discard after each Grimmory refresh). All unit tests, detekt and lint pass on the final code, with `LoopLibraryPileTest` and all 16 server walks. Released as **0.65.4** (versionCode 78, Room 39) on 31 December 2026. Next: the owner tries Discard on the tablet (update, Grimmory in Settings, Sync now, Reading progress sync).

### After 0.65.4: the owner's decisions of 31 December 2026

- **AI features** (`research/bookorbit-ai-features.md`): story guides, reading help and photo scans are closed to an API key. Similar books already exist on the book page, counted on the device (two shared genres or tags); BookOrbit's ranking is not taken for now. "Where were we": not decided.
- **A dashboard under the pile:** four sketches were drawn (`claude/dashboard-sketches-bd1f9b`, not merged). The owner did not like them: dropped for now.
- **On hold and Dropped** (`research/reading-statuses.md`): both states, as real server statuses. BookOrbit `on_hold` / `abandoned`, Grimmory `PAUSED` / `ABANDONED`, Kavita through two collections on the server. Set from the book or the series, filtered in the Library beside in progress and finished; such a book leaves the in-progress pile and keeps its place. No "stalled" hint for now. Checked on BookOrbit's test book 2351 with the owner's key: `PATCH books/:id/status` takes `on_hold` and `abandoned` (put back to unread). Open: Grimmory's "won't read", and whether Grimmory keeps `PAUSED` when a position is sent later. Next: a sketch of the menu, the filter and the pill for the owner, then the system pages, then code.

### Reading status as one control: 0.65.5 (31 December 2026)

The owner chose direction B of the sketch (`docs/design/sketches/reading-status/`): reading status is one control with five choices (Not started, In progress, On hold, Dropped, Finished) that replaces Mark finished and Mark unread on the book, the series, the grid menu and multi-select, with one sign per state on covers, in rows and on the Filters bars, and an icon on the status row in sheets. On hold and Dropped are real server statuses: BookOrbit `on_hold` / `abandoned`, Grimmory `PAUSED` / `ABANDONED`; kept on the device inside the existing file-type descriptor, so Room stays at 39. Marking is online only (no queue). A set-aside book leaves the in-progress pile and its count; reading on resumes it. Kavita and local books offer Not started and Finished only.

Checks: all unit tests, detekt and lint; a Codex review of everything since 0.65.4 (`research/before-0.65.5-review.md`: three blockers and seven smaller faults), one fix round for findings 1-7, 9 and 10, not re-reviewed; five app-test classes and all 16 server walks pass (one app test updated to the new cover descriptions; the walks "grid" and "progress" passed on their rerun alone). Seen on the emulator against the owner's BookOrbit on a tablet and a phone: the control, On hold set on test book 2351 and put back, the pile count, the Filters bars, the series sheet.

Knowingly open: a status set during a running Grimmory refresh can be overwritten on the device until the next sync (finding 8); search can show Not started for an active or held series (11); after a restart a paused Grimmory book resumes only from the control, not by reading on; nothing was tried against the owner's Grimmory; Dropped, multi-select and a whole series were not seen running; on the tablet's Filters two labels wrap now that five bars share the row. Not built: Kavita through two collections; the iPhone.


### After 0.65.5: four tablet findings, and 0.65.6 as the measuring build (31 December 2026)

The owner's findings on 0.65.5 and the research (`research/0.65.5-tablet-findings.md`): On hold and Dropped were missing from the All titles menu; a status change took more than five seconds to show; sittings under a minute clutter the Journal; the Journal may be recomputed without need. The owner's decision: all four, in this order: the menu, hiding short sittings, timing lines, then the two speed fixes after measuring on the tablet.

Built on `feat/after-0.65.5`: the menu reads All titles, In progress, On hold, Dropped, Not started, On this device, then the libraries (a zero count is dimmed); sittings under a minute leave the Days list while totals, the calendar and the streak still count them, and a positive total under a minute reads "<1 min"; timing lines under `LibraryPerf` and the new `JournalPerf` tag (counts and milliseconds only). All unit tests, detekt and lint pass; seen on the emulator against the owner's BookOrbit on a tablet and a phone. No Codex review of this change. Before the version: six app-test classes of the Library and the Journal (48 tests) and the walks "grid", "catalog" and "progress" pass. Released as **0.65.6** (versionCode 80, Room 39).

Known in Days: the "Started ..." line of a hidden sitting stays; a start that came from the server with no sitting shows without a time.

Next: the owner installs 0.65.6, puts one BookOrbit book on hold and back, switches the Journal's servers once in Overview and in Days; then `adb logcat -d -s JournalPerf LibraryPerf` over USB, and the two speed fixes with numbers before and after: (a) a status change shows when the server accepts it, with a pending sign and a bounded update of the book, the pile and the count, and a local failure no longer reads "server unavailable"; (b) the Journal computes only while visible, ignores status-only catalogue changes, counts once and keeps recent sources and periods.

### 0.65.7: the handle returns to all titles, and the reuse work begins (31 December 2026 to 1 January 2027)

Measuring on the tablet is paused by the owner; the timing lines of 0.65.6 stay in.

**The Library's handle.** The owner: with a view such as In progress or a filter there is no pile beside the list, and the handle does nothing but switch to the full window. Four sketches (`docs/design/sketches/library-handle/`); the owner chose D, his own idea: a pull on the handle (to the right on a landscape tablet, down on a phone) returns to All titles and takes off the view, the filters and the search, with a notice and Undo that restores the view, the filters, the search text and the place in the grid. A named library keeps its own pile; a tap is unchanged. The system pages, `layout.md` and the motion prototype were changed first. Seen on the emulator with the owner's BookOrbit on tablet and phone size: the pull, the cue beside the grip, Undo on the tablet, pulling back on the phone. Not seen running: a filtered view, a search, a named library, Undo on the phone, TalkBack. The iPhone does not have it.

**Reuse.** The owner wants agents to reuse what exists instead of writing twins, as the cover does. The audit is `research/reuse-audit.md` (30 jobs in four waves); the status and what is next stand in `CODE_PRACTICES_PLAN.md` ("Reuse, from 31 December 2026").

### 0.65.9 on the tablet, and 0.65.10: the empty launch and the slow status change (1 January 2027)

The owner connected the tablet; 0.65.9 went on over 0.65.6 (release key, data kept). Seen there: the handle's pull from In progress and from a filter, its cue and notice, Undo, the view menu with On hold and Dropped, Lists, the comic preview strip and the page picker. Two findings: in the live search panel the handle is drawn but a pull does nothing (open), and the two faults below.

**BookOrbit opened empty after a cold start** ("No books yet", no count, no pile) whenever the library was sorted by number of books, until the source was switched away and back. Older than the week's releases (0.65.6 does it too). Cause: with a sort the grid does not page from Room, the saved cold-start order holds series-container ids, which `LibrarySourceIndex.itemById` does not know, so the order resolved to nothing; and the saved order was not part of the recompute signature, so hydration did not recompute the open source. Fixed: saved orders resolve against the grid roots, an order that resolves to nothing falls back to the normal roots, the saved order is in the signature, the skeleton shows only while the source loads, and a cold-start order no longer changes Kavita's browse key (scroll position). A first version also seeded the members of the saved series at start; the review had it removed (240 roots can be tens of thousands of books, and the seed enters the repository pending uploads read).

**A status change showed after 5.2 and 5.5 s** (two runs on the tablet, 35,402 catalogue rows): write 0.05 to 0.13 s, then Room re-reads the whole catalogue (2.4 s), the snapshot and library state are rebuilt (2.4 to 2.6 s). The Journal recompute is 15 to 57 ms and is not a problem. A first fix made the data path incremental and was rejected in review (it could leave the library different from Room for good and lose progress during a sync). What shipped is the simple one: an accepted-status overlay read only by the status control, the cover mark and the search row (`AppReadingStatus`); an entry leaves when the library shows the same status, or after 30 s; while a book has an entry its status control is not enabled, so a second change cannot take the wrong write path. On the emulator with the owner's library the label changed 70 ms after the tap. **The pile, counts, filters and series marks still follow the unchanged path, about 5 s on the tablet**; making that path cheap is open and needs its own careful job. Also fixed on the way: a progress refresh that started before a status change could overwrite the new status.

Left alone, from the review (`0.65.9..0.65.10`): hydration is marked complete when the full read failed; the filter sheet shows partial counts before hydration; a truly conflicting server status can stay hidden for up to 30 s behind an overlay entry. **Measured on the tablet with 0.65.10 (1 January 2027):** tap to label 65 ms and 132 ms (two runs; before: 5.2 and 5.5 s); the library behind it still publishes after 5.1 and 5.4 s, and the status control is dimmed for that long. Two cold starts with the number-of-books sort both came up with all 3,583 titles, the count and the pile.

### The status path under a second: the plan and stage 0 (1 January 2027)

The owner chose "own table, in stages": measure first, then stages 1 to 4 with the database at version 40. The study is `research/status-speed-study.md`. Cause: On hold and Dropped are a prefix in `readable_items.remoteFileType` (and `library_grid_roots`), so one status write invalidates the observed catalogue query and all 35,402 rows are read, mapped and re-assembled. Finished and Not started of an ordinary book are progress and do not take that path.

Stages, each one job, one Codex review, one release, one measurement on the tablet: **0** timing lines that split the 2.4 s read and the 2.1 s rebuild, and time the lists (0.65.11); **1** a status or progress change no longer starts a scan of downloaded files; **2** reuse what cannot change when only a status changed (forecast about 3 s); **3** the three sources' syncs write status apart from books, same schema; **4** `reading_set_aside` as its own sparse table, version 40 with a migration (forecast 0.4 to 0.7 s); **5** self-filling lists if the tablet shows they lag. Forecasts are not measurements.

Two orderings must be tests before a stage that can hit them merges: an older bounded read never wins over Room's final equal result, and a late status-only snapshot never undoes progress a sync wrote. The second is written and `@Ignore`d ("status-speed stage 2"): it fails on today's code by inspection (`AppCatalogStateCoordinator` assigns the delayed snapshot's progress directly). Not to be done: preview publication into the repository, a list subclass with a weak reference, skipping the refresh after a sync, a second optimistic pipeline.

Each stage's release is installed on the owner's tablet for its measurement (the owner's choice of 1 January 2027 covers these installs).

**Stage 0 measured on the tablet (0.65.11, 1 January 2027, the test book, one run each).** On hold: label 37 ms; Room's re-read 2,363 ms plus 222 ms mapping; the snapshot is only 130 ms (cache load 83, scopes 42, summaries 4); then **1,940 ms pass before the recompute is scheduled** (`scheduleWaitMs`, inside the catalogue collector, none of its named steps: 18 ms together), derived 338 ms, published at about 5.1 s, lists recomputed in 941 ms and published at 5.7 s. Not started from On hold: the same shape, lists at 6.5 s. **Finished and Not started of an ordinary book, which are progress and leave the catalogue list alone: library published at 847 ms and 387 ms, lists at 1.3 s and 0.9 s**, `scheduleWaitMs` 232 and 116 ms. The file scan runs after every one of the four (295 to 825 ms).

What this changes: the unexplained two seconds are not the snapshot. They appear only when the catalogue list is a new object, as the 1.6 s `derived.sourceIndex` of a cold start does: the index over all books is keyed on the list's identity. So once a status no longer changes the catalogue (stage 4), both blocks go together and the hold path becomes the progress path, which the tablet already shows under a second. **Stage 2 as planned (reuse at the snapshot boundary on the old schema) is dropped**: it would need the identity-preserving list the review rejected. Order now: stage 1 (no file scan after a status or progress change, and the parked late-snapshot race), then stages 3 and 4, then the lists (0.75 to 1.1 s of compute per change) as stage 5.

**Stage 1 (0.65.12, 1 January 2027).** A progress or status refresh no longer lists every downloaded file: the scan runs when availability is unknown, when the last scan failed, when the account, server or library changes, for one book after the reader downloaded it, and once each time the app returns to the front (the review found that the old scan after every refresh was also what repaired a missed mark; `onAppResumed` keeps that repair). The parked race is fixed in both directions: a late catalogue snapshot resamples when the reader maps changed before delivery, and a progress refresh drops a result whose maps are no longer current (one retry). Checked by a Codex review and one fix round; all unit tests, detekt and lint pass. Left open on purpose: a change of On hold or Dropped still scans, because it changes the book rows (stage 4 removes it); the resample in `ObserveAppCatalogSnapshotsUseCase` has no bound, each retry is one summary pass over the catalogue (4 ms measured on the tablet) and it settles when the writes pause, so a long sync can delay a catalogue update until it ends: measure before changing; files of two accounts with the same ids are not told apart (older).

**Stage 1 measured on the tablet (0.65.12, 1 January 2027, the test book, one run each).** Finished: label 27 ms, library published at 418 ms, lists at 932 ms, no file scan. Not started: 28 ms, 373 ms, 981 ms, no file scan. On hold and back, which still change the book rows: label 123 and 75 ms, `scheduleWaitMs` 1,977 and 1,965 ms, the file scan still runs (493 and 849 ms), lists published at 5.7 and 6.1 s: unchanged, as expected before stage 4. Three app-test classes (17 tests) and the 16 walks pass (`compact` timed out once waiting for "Open library" on the freshly started emulator and passed alone).

**Stage 3 (1 January 2027, on `perf/status-path`, released together with stage 4).** The sync plan and writer carry a book's set-aside status as its own value (keep, clear, hold, dropped) apart from structural changes; a status-only sync writes no unchanged book rows and rebuilds no grid roots; storage and version 39 unchanged, one codec. The coder's first round also added a guard against stale server responses; the review showed it could keep an older status than the server's (a change from another device during a pull), so it was removed whole: a stale response is repaired by the next sync, as before. Upload and detail handlers are byte-identical to 0.65.12. Grimmory keeps its meaning: a book reported without hold or dropped clears the override. Left for later: an automatic resume can act on a response that a manual drop has just overtaken (review finding 7, older).

**Stage 4 (0.65.13, 1 January 2027).** On hold and Dropped live in `reading_set_aside(itemId, status)`, database version 40, `MIGRATION_39_40` (set-based SQL: copy the status of BookOrbit and Grimmory book rows, strip the six-character prefix from books and grid roots). `ReadableItem.setAside` is gone; the sparse table is observed apart from the wide catalogue query and feeds the progress summaries, so a status change keeps the catalogue list, the source index and the availability. `CatalogPublication` orders full reads, cold-start seeds and sparse observations. Checked: the reviewer ran the migration SQL twice on a synthetic v39 database of 35,404 books; on the emulator a v39 build with the owner's BookOrbit library (15,821 books, the test book On hold) was upgraded in place: no crash, the On hold view kept the test book and the two titles the server holds; after it a change to and from On hold printed no catalogue line and no file scan. Three reviews and three fix rounds. What the rounds taught: each added mechanism opened a new ordering, so the last round put 0.65.12's rules back: a Finished / Not started tap runs whole inside the per-book journal queue (status lookup in Room, server confirmation for a held book, progress, journal), the status saved with a position is taken at the save call from the published statuses, status observations from a server write under 0.65.12's comparisons, and Grimmory deletes nothing on a changed address. BookOrbit clears its statuses when a different owner or instance is saved (the old catalogue stays until the first sync, as before). Left open: status samples taken before a second server read (review 3, finding 6, as in 0.65.12); hydration can repeat a full read while a sync writes (7); before hydration the picker can miss a held book outside the cold-start seed (8); series rows in search can say Not started for a held series; the paged window's own bounded file check.

**Stage 4 measured on the tablet (0.65.13, 1 January 2027, the test book, one run each).** The upgrade to version 40 ran on the owner's data: no crash; counts before and after equal (3,583 titles, 31 in progress, 2 on hold, 0 dropped, 3,526 not started), the two held titles kept. Tap to library published: On hold 543 ms, Not started from hold 440 ms, Dropped 599 ms, Finished from dropped 691 ms, Not started 348 and 366 ms, Finished 341 ms (0.65.12: about 5 to 5.5 s for the held ones). No catalogue line and no file scan after any of them. Label 25 to 87 ms. Lists published at 0.85 to 1.24 s; their recompute alone is 690 to 740 ms on every change: that is what stage 5 would shorten. 53 app tests and the 16 walks pass on the final code.

### 0.65.14: the first-priority findings (2 January 2027)

The owner chose "fix priority 1" from the list of open findings. Built on `fix/after-0.65.13`: the status picker, the selection bar and the menu take the same effective status as the cover (a held or dropped book outside the cold-start seed is no longer treated as Not started before hydration); series rows in search and in the recent covers read the series' status from the grid's root-status map (seen on the emulator with the owner's BookOrbit: "Dead Tube (2014) · 22 volumes · On hold"). All unit tests, detekt and lint pass.

**The handle in the live search panel was not changed.** The system pages say the pull is not offered in live search (`LibraryHome/README.md:25`) and only after "Show all" (`AppSearchPanel/README.md:15`); the code follows them (`LibraryScreen.kt:361`). What the tablet showed is that the handle is still drawn there. Whether it should be hidden in live search or should work there is the owner's choice (a visual decision).

**The review of 0.65.13's last fix round** (`8ca2efd9c`, the third, until now unreviewed): same-book Finished / Not started is ordered and releases its queue on failure; nothing still expects Grimmory's removed cleanup. Its findings, none fixed here because each is as in 0.65.12 or rare and every proposed fix adds mechanism: a Not started that waits for the server's confirmation (held or dropped book only) can clear pages read in that window; after a change of Grimmory account the old catalogue stays until the first sync and an edit on it goes to the new server under the same id (as before); marking a series of 300 now does 300 single Room lookups and, for held books, single confirmations instead of Grimmory's batch, with no progress shown; an older batch can repaint a newer label for up to 30 s; On hold and Dropped are not in the per-book order, so a slow Finished of a held book followed at once by Dropped can end as Finished; reading started before the statuses are published after a cold start does not resume a held Grimmory book automatically.

**The handle is hidden in live search** (the owner's decision, 2 January 2027, in 0.65.14). The system pages (`LibraryHome`, `AppSearchPanel`) and their generators say it first: while the live search panel is open the grip is not drawn; it returns with Show all or when the search is cancelled. Code: the landscape tablet's side grip is neither drawn nor active during live search (`ParallelLibraryBody`, `LibraryPane`); the phone's top grip already was not. The sheet does not move or resize. Not done: republishing the changed pages to the artifact.
