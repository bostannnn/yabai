# Settings

The settings hub and its pages, on the frame in Layout and spacing.

- **The hub** starts with its name, Settings, in the display face, then its first group, Appearance. It has no bar on any window.
- **Expanded: two panes on one top line.** The hub is the 320 list pane on the gutter; the open page follows 24 later and is at most 800 wide. The page starts with its name on the line of the hub's "Settings", a hairline under it, then its first line; a page opened from another has Back before the name.
- **Gutter 24** from Medium, 16 on phones; the panes are a gutter apart. A page has one left edge: its name, group labels, icons, words and hairlines all start on it. A row's touch area and its selected wash reach 8 past that edge.
- A page opened on Compact or Medium shows Back and its name in the bar, and the bar has no glass until something scrolls under it.
- **On the iPhone** (decided 2026-12-07):
  - The Settings tab is the hub, with no buttons at the top; a page is pushed with Back and its name, and the system's back swipe leaves it.
  - **Theme:** the Device group holds one entry, System, which follows the phone's appearance: Paper in light, Graphite in dark. There is no dynamic colour.
  - **About** holds Version (a plain row, no update check) and Open-source licenses. Check for updates daily is gone, with the updater.
  - **Source order** orders the Library tab's source menu. It and Filter chips reorder by the drag handle.
  - **The sign-in form** is one column; the password field offers the system's saved passwords.
- The open page is marked by the selected hub row (Loop's wash) as well as by its name.
- **Theme.** A switch, Follow device appearance ("Paper by day, Graphite by night"), then tiles of one height in groups: Dark, Light, From this device (the wallpaper's colours). A tile is the theme itself: "Aa" in its accent on its ground. The one in use has the accent's ring and a check; while the device decides, its two tiles say "by day" and "by night". Picking a tile turns the switch off.
- **A server's problem is said in plain words**, with what still works or what to check: "Can't reach Grimmory. Showing what's on this device." The raw error is behind Details.
- **The sign-in form** starts empty. A grey example address shows the form an address takes; no build carries a real one.

## The hub

- **Every row says its value**, not what its page is for: a server's row its state ("Synced 09:12", "Synced yesterday", "Offline", "Checking", "Syncing", "Not connected") after the status dot (`AppSettingsRow(supportingTone)`: Good while connected, Neutral otherwise); Filter chips how many each library shows ("8 in Kavita, 6 in Grimmory"); Source order the order ("Kavita, Grimmory, Local"). Nothing claims which source opens on launch: launch restores where you were.
- **Groups:** Appearance (Theme); Sources (one row per server, then Reading progress sync, which is about those servers); Library (Filter chips, Tags, Source order); About (Version, Check for updates daily, Open-source licenses).

## A server's page

Connected, top to bottom:

- **Server.** One row: the address as the title, "account · backup address" under it, then the `AppStatusPill` (Connected, Offline, Checking) and a tonal Edit that opens the form in place (Done closes it). A connection or sync error shows as one plain line above the group, with Details for the raw one. There is no second Server group at the bottom.
- **Library.** Sync: "Synced today, 09:12" (the step and an `AppProgressBar` while it runs), a filled **Sync now**, and on Kavita a ••• with Fast sync. Cached covers: its line, a tonal **Preload** (Cancel while it runs), and a ••• with Remove cached covers. One button per row; the destructive one only in •••.
- **Failed covers** are one row under Cached covers, `error` icon: "3 covers didn't download", the first two titles "and 1 more", and a text **Retry**. No raw error lines.
- **Reading defaults.** One row per library: Left to right / Right to left, then Paged / Scroll (`AppSegmentedRow`s beside the name from 640 wide, stacked under it below). One line under the group, flush with the panel's edge like the group label: "Comics in each library open this way, unless you picked something else for a book or a series in the reader."

Not connected, the page is the sign-in form alone.

## Reading progress sync

What waits to upload, and why. With nothing waiting, one row says "Everything is uploaded".

- **Waiting uploads.** An `AppStatusPill` with how many and since when (`error-container` once one failed), "Last tried …", then Retry now, the page's one filled button. Then a group per server, a book's uploads of one kind on one row, "Waiting" or "Failed" at the end, and the server's last error under the group.
- **Books no longer in your library.** An upload whose book is no longer in the app's copy of its server's library can't go anywhere: the server removed the book, so no retry helps. Those leave the count and the server groups for their own group, last on the page, "No longer in your library": one row per book, "Grimmory · Progress, 2 reading sessions", nothing at the end. Under it one line says why, and a tonal **Keep on this device** stops the uploads and keeps everything: the journal keeps the sessions and the entry, the progress stays, and the app stops trying. Nothing is deleted, so it needs no confirm. A server whose library the app holds no books from (signed out, never synced) proves nothing, so its uploads stay waiting.
- **The hub row**, last in Sources, says what is waiting ("1 item waiting to upload", in `error` once one failed); with only gone books, "1 book no longer in your library"; otherwise "Up to date".
