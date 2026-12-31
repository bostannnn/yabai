# Settings

The settings hub and its pages, on the frame in Layout and spacing.

- **The hub** starts with its name, Settings, in the display face, then its first group, Appearance. It has no bar on any window.
- **Expanded: two panes on one top line.** The hub is the 320 list pane on the gutter; the open page follows 24 later and is at most 800 wide. The page starts with its name on the line of the hub's "Settings", a hairline under it, then its first line; a page opened from another has Back before the name.
- **Gutter 24** from Medium, 16 on phones; the panes are a gutter apart. A page has one left edge: its name, group labels, icons, words and hairlines all start on it. A row's touch area and its selected wash reach 8 past that edge.
- A page opened on Compact or Medium has Back in a tonal circle and its name beside it in the heading face (`headlineMedium`, 28 sp; smaller only when a long name or larger text needs it), in the bar. The bar has no glass until something scrolls under it.
- **On the iPhone** (decided 2026-12-07):
  - The Settings tab is the hub, with no buttons at the top; a page is pushed with Back and its name beside it, as large as on Android, and the system's back swipe leaves it.
  - **Theme:** the Device group holds one entry, System, which follows the phone's appearance: Paper in light, Graphite in dark. There is no dynamic colour.
  - **About** holds Version (a plain row, no update check) and Open-source licenses. Check for updates daily is gone, with the updater.
  - **Source order** orders the Library tab's source menu. It and Filter chips reorder by the drag handle.
  - **The sign-in form** is one column; the password field offers the system's saved passwords.
- The open page is marked by the selected hub row (Loop's wash) as well as by its name.
- **Theme.** A switch, Follow device appearance ("Paper by day, Graphite by night"), then tiles of one height in groups: Dark, Light, From this device (the wallpaper's colours). A tile is the theme itself: "Aa" in its accent on its ground. The one in use has the accent's ring and a check; while the device decides, its two tiles say "by day" and "by night". Picking a tile turns the switch off.
- **A server's problem is said in plain words**, with what still works or what to check: "Can't reach Grimmory. Showing what's on this device." A server that answers with a fault of its own (5xx) reads "Kavita isn't working right now." The raw error is behind Details.
- **The sign-in form** starts empty. A grey example address shows the form an address takes; no build carries a real one.

## The hub

- **Every row says its value**, not what its page is for: a server's row its state ("Synced 09:12", "Synced yesterday", "Offline", "Checking", "Syncing", "Not connected") after the status dot (`AppSettingsRow(supportingTone)`: Good while connected, Neutral otherwise); Filter chips how many each library shows ("8 in Kavita, 6 in Grimmory"); Source order the order ("Kavita, Grimmory, Local"). Nothing claims which source opens on launch: launch restores where you were.
- **Groups:** Appearance (Theme); Sources (one row per server, then Reading progress sync, which is about those servers); Library (Filter chips, Tags, Source order); About (Version, Check for updates daily, Open-source licenses).

**Owner’s decision, 31 December 2026.** Kavita and Grimmory say “Synced 18:36”. BookOrbit says “Full sync 19:21” for the last full sync, even after a later automatic refresh. Append that server’s unsent reading after a middle dot. Count each missing book once, then failed uploads, then queued updates. For example, “1 book needs your choice · 1 reading upload failed · 2 reading updates waiting”. Use “2 books need your choice”, “2 reading uploads failed” and “1 reading update waiting” as appropriate. Name list edits separately.

## A server's page

Connected, top to bottom:

- **The server** (Loop's card). The source's mark (`SourceMark`: its icon on a 44 tile of its own colour, Grimmory in the accent, Kavita in the highlight, Local in the positive green), the address, and under it the state's dot with "Connected · reader · backup books.example.com". A pencil at the end opens Edit account. A connection or sync error stands above it as one plain line, with Details for the raw one.
- **Library** (owner’s decision, 31 December 2026). Show the catalogue count beside the heading, “1 item” or “15,821 items”. Each comic issue counts separately. Omit the cover strip here. Keep the previews in first sync, the source picker and Cached covers.
- **Reading progress sync** (owner’s decision, 31 December 2026). Only when this server has outstanding uploads or choices, place one `AppSettingsRow` immediately below **Sync now** with the same wording as the server row. It opens Reading progress sync with only this server’s queue, choices and counts. Back returns to this server.
- **Rows.** **Sync now** does it on a tap: "Synced today at 09:12" under it, or the step and an `AppProgressBar` the row's width while it runs. Kavita adds **Fast sync**, a row of its own ("Only what changed on the server lately"), not a hidden •••. **Cached covers** and **Reading defaults** open pages and have a chevron. When covers failed the row says so in `alert` ("2 covers didn't download"); while they load it carries the bar.

Not connected, the page is the source's mark, one line that says what signing in brings, and the form.

**Pages opened from it** stand in the same pane (pushed on a phone), with Back to the server's page; the hub keeps the server's row selected. None of them is a sheet: a form, a list of failures and a row of choices per library each need the room.

- **Edit account.** The sign-in form with the saved values, one column, at most 480 wide, then Reconnect. Leaving without reconnecting puts the saved values back. A successful reconnect returns to the server's page.
- **Cached covers.** "34 of 36" in the figure style beside a fan of three covers, "Loaded in the last run", and the meter, a tick per cover (36 at most). Then the covers that failed, each with its reason, Retry failed covers, Preload covers, and Remove cached covers in `danger`. With no run to report, explain what preloading is for. Below the actions, count files separately from the last run, for example “600 files on device, including originals and thumbnails.” Keep the three previews cache-only after removal until the user leaves this page or starts a preload.
- **Reading defaults.** One line on top, "Comics in each library open this way, unless you picked something else for a book or a series in the reader.", then per library its name, Direction (Left to right / Right to left) and Open as (Paged / Scroll), side by side from 640 wide.

## First launch and adding a server

"Where are your books?", a server's sign-in, connecting, what went wrong and the first sync are one page frame (`SourceStartPage`).

- **Expanded: two columns**, centred on the height. The statement stands at the start (the source's mark, the headline, one line in the synopsis face), what you do about it at the end: the choices, the form, or the actions, at most 440 wide.
- **Compact and Medium: one column.** A short state (Connecting, Can't connect, Your first sync, Your library is here) and the choices sit in the middle of the height; the form starts at the top, so the keyboard never moves it.

## Source order

Each row has its place ("01"), the source's mark, its name and what is in it ("36 books", "Not connected"), arrows for one step and the drag handle.

## Reading progress sync

What waits to upload, and why. With nothing waiting it says "Up to date" and "Everything is uploaded".

- **Waiting uploads.** "3 pending" in the heading style, "Since 30 Oct · Last tried today at 09:14" under it and Retry now at the end, in the accent (green is for what went well). Then a group per server: a book's uploads of one kind on one `AppBookRow` with its cover, "Waiting" or "Failed" at the end, and under the group the server's last error in plain words, the raw one behind Details.
- **Upload details** (owner’s decision, 31 December 2026). Name a Journal edit “Rating”, “Review” or “Rating and review” when field receipts identify the edit. Otherwise say “Rating or review”, even when a value is present. Reading events appear as “Reading status”. Show six grouped rows per server. “and N more” opens the rest of that server’s queue in place.
- **Books no longer in your library** (30 December 2026). Show one row per book with its saved cover and a line like “Grimmory · Progress, 2 reading sessions”. Use the catalogue title for highlights too. Match books by ID. A server with no books here may still be loading or signed out. Keep its uploads waiting until removal is known.
- **Keep on this device** stops uploads only for the book IDs shown in its group and keeps their reading on this device. The general Reading progress sync row opens all servers. Each Keep button there names the distinct book count and the servers in its group, for example “Keep on this device · 2 books from Kavita and Grimmory”. BookOrbit’s unavailable uploads have their own group with Keep and **Discard unavailable BookOrbit uploads**. Its confirmation mentions reading and highlights.
- **Discard** (owner’s decision, 31 December 2026). For Grimmory and Kavita, offer Discard directly below Keep for books missing after a successful full sync this run. If a fast refresh changes the catalogue, hide Discard for that server until the next successful full sync. Only when a book needs a choice and awaits full sync confirmation, show this line under Keep. “Run Sync now on the server's page to make Discard available.” Use the same settings row as BookOrbit, one per book. When several books are shown, name the book and server under each Discard action. Hide it while loading, after a failed sync and for ordinary waiting or failed uploads. The confirmation names each affected book as shown and lists only its unsent changes on this device (place, rating or review, reading time). For a rating or review, say “This cancels the unsent rating or review upload. A later sync may replace or remove it on this device.” Use **Cancel** and destructive **Discard**. A server page acts only on that server’s displayed books.
- **Counts.** The server row, Reading progress sync row and page count each waiting upload and each unavailable book once. With both, say “5 changes waiting” on the shared Reading progress sync row and “5 waiting” above “3 to upload · 2 books need your choice” on the page. Retry applies to uploads only. With just removed books, say “1 book no longer in your library” on the shared row and “1 book needs your choice” on the page. Reserve the green check for a completed check with no waits, choices or warnings.
