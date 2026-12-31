# Reading statuses on the three servers, and "on hold" / "dropped" in yabai

Research, 31 December 2026. No code, no sketches. Sources: BookOrbit 3.14.0's source and one `GET` on the owner's server;
Grimmory's public source; for Kavita, the routes yabai's client uses and general knowledge of Kavita (its source
could not be read in this session); yabai's code on `main` (0.65.3). Nothing was written to any server.

## The short answer

- **BookOrbit** has "on hold" and "abandoned" as real statuses the user sets, and yabai's client can already write them.
- **Grimmory** has "paused", "abandoned" and "won't read", set through one route yabai does not call yet.
- **Kavita** has no reading status at all, only progress. A collection on the server would have to stand in.
- **yabai** knows three states and works them out from progress alone. It ignores the servers' statuses, except "read", so a
  book put on hold on the server still counts as in progress in the pile.
- **"Stalled"** is not a status anywhere. BookOrbit works it out: in progress and not read for 14 days.

## What each server has

### BookOrbit

Per book, one of eight: `unread`, `want_to_read`, `reading`, `on_hold`, `rereading`, `read`, `skimmed`, `abandoned`. Each
carries who set it (`auto` from progress, or `manual`), a start day and a finish day.

- **Who sets it.** The server moves a book to `reading`, `rereading` and `read` from progress. `want_to_read`, `on_hold`,
  `skimmed` and `abandoned` are set by the user. Reading a book after it was put on hold resumes it; a position saved before
  the hold does not undo it.
- **Read:** `readStatus` on every book. **Write:** `PATCH books/:id/status`, and `POST books/bulk-set-status` for many. Both
  are open to an API key that may write. yabai's client already has the call with all eight values, and uses it for `read`,
  `unread` and `want_to_read`.
- **A series** has no status of its own. Each volume shows as read, reading, unread or missing, worked out from its books.
- **Stalled** is worked out for the "nightstand" statistic: last read more than 14 days ago. It is not stored and cannot be set.

### Grimmory

Per book, one of nine: `UNREAD`, `READING`, `RE_READING`, `READ`, `PARTIALLY_READ`, `PAUSED`, `WONT_READ`, `ABANDONED`, `UNSET`.

- **Read:** `readStatus` on a book. **Write:** `POST /api/v1/books/status` with a list of book ids and one status. yabai reads
  the field and never calls the route.
- **A series** shows a status worked out from its books (any reading, re-reading or paused book makes it "reading").
- Whether Grimmory moves a book to `READING` by itself when progress arrives was not confirmed.

### Kavita

No reading status. Kavita keeps pages read per chapter and derives unread, in progress and read from them. The user can mark
a series or volume read or unread, and has a Want to Read list, reading lists and collections. A series' "status" in Kavita
(ongoing, completed, hiatus, cancelled) describes publication, not your reading.

## What yabai does today (Android)

- Three states: not started, in progress, finished (`LibraryReadingStatus`). One function decides, from progress only: nothing
  or only opened is not started; marked finished, or 99.9% and more, is finished; everything else is in progress.
- A series shown as one title is in progress once any of its issues is begun or read and not all are finished.
- The in-progress pile, the Library's heading count, the Filters and smart lists all use that one answer. So the "33 in
  progress" are 33 titles with some progress and no finish, whatever a server says about them.
- From BookOrbit's status yabai takes only `read` (finished) and `unread` (no progress). `on_hold`, `abandoned` and `skimmed`
  are read from the server and then ignored. From Grimmory it takes "read" only; in smart-list rules `PAUSED` counts as in
  progress, and `WONT_READ` and `ABANDONED` are not mapped at all.
- Writes: "Mark as read / unread" writes progress, plus `read` or `unread` on BookOrbit. Want to read is written to BookOrbit
  (the status) and Kavita (its list). Nothing else.
- **iPhone:** the same three states and the same Grimmory mapping; no on-hold or dropped handling was found there either.

## The gap

| | On hold | Dropped | Stalled |
|---|---|---|---|
| BookOrbit | `on_hold`: read and write, call exists | `abandoned`: read and write, call exists | worked out, 14 days |
| Grimmory | `PAUSED`: read today, write needs one new call | `ABANDONED` (and `WONT_READ`): the same | none |
| Kavita | none | none | none |
| Local files | no server | no server | none |

Where the server has the status, the server stays the source of truth and a new device gets it with the library. On Kavita
there is nothing to store it in. The choices there:

1. **Two collections on the server**, "On hold" and "Dropped", that yabai fills and reads. They hold series, which is what
   the owner wants to set aside, a new device rebuilds from them, and they also show in Kavita's own web app as ordinary
   collections. yabai already edits Kavita collections.
2. **Nothing on Kavita**: the state is offered only where a server has it.
3. Keeping it on the device is against the owner's rule and is not proposed.

## Recommendation: the smallest useful version

1. Two more states in yabai, **On hold** and **Dropped**, read from the server: BookOrbit `on_hold` and `abandoned`, Grimmory
   `PAUSED` and `ABANDONED`.
2. A book in either state **leaves the in-progress pile and its count**, keeps its progress, and is found under its own
   filter. Opening it and reading on puts it back in progress.
3. Set from the book's menu, beside Mark as read: **Put on hold**, **Drop**, **Resume**. On a series it applies to the
   series' started, unfinished books in one go.
4. **Stalled is a hint, not a state**: "not read for 14 days" on a book in the pile, with the two actions next to it. Nothing
   is stored, so nothing can drift between devices.
5. Kavita in a second step, with the two collections, if the owner's set-aside series live there.

**What it does to "33 in progress".** Nothing by itself: the 33 stay until the owner sets some aside. Books already on hold or
abandoned on BookOrbit or Grimmory would leave the count at once. After that the pile counts only what is really being read.

## For the owner to decide

1. One state or two: is "On hold" enough, or "On hold" and "Dropped" both?
2. Kavita: the two collections on the server, or no such state for Kavita?
3. The stalled hint after 14 days without reading: wanted, and is 14 the number?
4. Grimmory's "Won't read": show it as Dropped, or leave it alone?

## Not verified

- Which server the 33 are on; that decides how much the Kavita step matters.
- Grimmory and Kavita were not called. Grimmory's statuses and route were read in its source, not tried. Kavita's part is
  not confirmed in its source: that it has no reading status rests on yabai's client using none and on what is known of Kavita.
- Whether Grimmory keeps `PAUSED` when yabai later sends an older position, as BookOrbit does. If it does not, a paused book
  could come back by itself.
- How many of the owner's BookOrbit books are on hold or abandoned now: counting them needs a `POST` query, and this task
  allowed `GET` only. The test book's status was read: unread, set by hand.
- No write was made, so setting `on_hold` through the key was not tried; the route is the one yabai already uses for `read`.
- The iPhone was checked by a search, not by reading its status code in full.
