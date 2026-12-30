# Roadmap

30 December 2026. Android **0.65.2** (versionCode 76, Room 39) is tagged: highlights upload as soon as they are made, the reading pile reaches every book in progress, a finish without a sitting shows with its cover, server lists show real counts, no line between the pages of a spread; held back after review: "Discard unsent reading" for Grimmory and Kavita (`docs/plans/BOOKORBIT_PLAN.md`). Before it **0.65.1** (versionCode 75), with the fixes after 0.65.0: an administrator key, unsent work kept, the Journal's choice of server and corrected figures, columns that scroll on their own, highlights and notes sync with BookOrbit and its automatic refresh; the owner tests it on the tablet. The owner's iPhone has **build 41**, whose checks for the version passed.

## Live plans

Design work of any kind starts at [docs/design/README.md](docs/design/README.md): the current look, its sources, and what is out of date.

- [Android polish](docs/plans/ANDROID_POLISH_PLAN.md) — The frame and Library shipped in 0.56.0 and 0.57.0. Round 3 (six things from the tablet) is in 0.60.0. Round 4 (a list's page as the sheet alone, two piles in the Journal, Remove download with Undo, three data fixes, the cheaper Journal light) shipped in 0.61.0. Round 5 (the piles end with the last card on top, the period row stays) shipped in 0.62.0; round 6 (the Year's pile fixed, Lists pile on a tablet too) shipped in 0.63.0. Search without its own tab (three joined buttons in the Library, Lists' own field) and the background preparation of libraries shipped in 0.64.0 and 0.64.1; 0.64.2 fixes the Journal's cards after turning periods and stops marked-as-read days counting as days read. Next the owner tries it and judges the three movements, the gap and portrait layout. Full width for Lists and a mockup of the Journal deck are still open.
- [Android review](docs/plans/ANDROID_REVIEW_PLAN.md) — Rounds 1–2 shipped in 0.58.0 and round 3 with the queue limit in 0.59.0. Round 4 and the fix round of its review shipped in 0.61.0. With 0.61.0 the Journal's light costs 40 to 46% of a core (it was 61%); a second round and the pile's end (round 5 of the polish plan) shipped in 0.62.0. Next: measure the light again with 0.62.0 on the tablet. Then redo sign-in (R5a, R15). The rest of P2 and the design choices wait for the owner. Paused 29 December: the Journal and the servers as the source of truth (Kavita stores no reading time for offline reading; choices listed in the plan under "Open: what the Journal calls finished"). Open since 31 December: the Journal's server tabs are slow to switch; measure on the tablet first (its last section).
- [Loop](docs/plans/LOOP_NATIVE_PLAN.md) — All six Library slices were out on Android by 0.55.0. Next the owner judges the screens and motion on both devices. Check scrolling, TalkBack and VoiceOver.
- [iPhone port](IOS_PORT_PLAN.md) — Integrated. The iPad still needs the tablet changes. Renew signing between 31 December and 2 January.
- [iPhone review](docs/plans/IOS_REVIEW_PLAN.md) — R13 and the Library sync fix are on the owner's phone since build 37. Search without a tab is on the owner's phone since build 40. Build 41 (29 December) has the eight fixes of the review before the version and search that ignores accents. Driven and measured on the phone the same day: no freezes, small stutters when Lists scrolls fast. R5 is scoped and postponed: do it before BookOrbit or a second account.
- [Reader features](docs/plans/READER_FEATURES_PLAN.md) — Start with Loop mockups for EPUB highlights and notes. Decide where annotations live and whether they sync. Bookmarks, in-book search, read aloud and Markdown export follow.
- [Code practices](docs/plans/CODE_PRACTICES_PLAN.md) — Steps 1–5 are done. Finish step 6 with the comic engine, routes, list mirroring and large coordinators in `app`. Step 7 covers cleartext, keys in URLs, logs and release builds.
- [Library paging](docs/plans/LIBRARY_DB_PAGING_PLAN.md) — M3 is open. Move selection and item lookups off the full catalog before dropping `AppUiState.items`.

**Loading.** Three of the six fixes shipped in 0.58.0 — cover cleanup, file checks and phone Search from Lists.
Left are the Settings tag count (P19), the Journal deck (V2) and replaced Kavita covers (E10).

**Decisions from the iPhone review.** On changing accounts or servers, try once to send progress and ratings
to the old server, then drop what failed (Android R5b). Remove download deletes at once and Undo downloads
again (R7). The owner confirmed R7 for Android on 28 December and it is built on the review's branch; R5b is postponed with the iPhone's R5.

## BookOrbit

- [BookOrbit](docs/plans/BOOKORBIT_PLAN.md) — On Android since 0.65.0 (30 December): BookOrbit as a third server beside
  Grimmory and Kavita (sign-in with an API key, books and comics, reading state both ways, collections as shelves),
  checked on the emulator against the owner's server (3.14.0). In 0.65.1 (30 December): the fixes
  after 0.65.0 (an administrator key, unsent work kept, the Journal's choice of server and corrected figures, columns
  that scroll on their own, highlights and notes sync, an automatic refresh). The checks before a version ran. Next:
  the owner tries it on the tablet; then the iPhone port. Open: what the plan lists under "Not verified", and the choices parked for the owner.
- [Screens taken from BookOrbit](docs/plans/SCREENS_FROM_BOOKORBIT_PLAN.md) — In 0.65.0 on Android: the Journal's
  rhythm, sittings and Days view, a book's read-only reading log, highlights and notes in the EPUB reader (on the
  device only for now). Next: the owner judges them. Highlights and notes sync with BookOrbit is in 0.65.1. Then the parked ideas
  ([research](docs/plans/BOOKORBIT_IDEAS.md): J5 pace over time and J6 time to finish first).

## Ideas without a date

- Journal needs a Loop mockup for session lengths, pace, time to finish, time by genre and the per-book Reading log. Decide whether idle time counts.
- Accounts could offer sign-out, server removal and direct Kavita API-key sign-in. Decide where to show the server name.
- Books could share a default EPUB typeface and size. Neural voices could follow system read aloud.
- Comics could split wide pages, turn pages while zoomed and let readers pinch to zoom in Scroll.
- Android PDF could gain swipe, right-to-left reading, spreads and Scroll. Text needs a choice between Android 15 and PDFium.
- Files could open from a file manager. RAR5 comics need reader support and a clearer error until then.
- Downloads could resume partway through a file. A storage page could help clear copies left after a book disappears from the server.
- Search by meaning could work on device. The old Browse page is gone.
