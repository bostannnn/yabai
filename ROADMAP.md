# Roadmap

The index of open work, rewritten 2026-12-12. One entry per live plan in `docs/plans/`, with what is next in it.
The plan's own status section is the detail and wins over this file. When a plan is finished, move it to
`docs/archive/` and drop its entry. The old April 2026 roadmap is `docs/archive/ROADMAP_2026-04.md`.

## Features

- **Reader features** ([`READER_FEATURES_PLAN.md`](docs/plans/READER_FEATURES_PLAN.md)): highlights and notes,
  bookmarks, search in the book, read aloud, export. Nothing built. Next: design-system mocks for highlights, and
  decide which module owns the annotations.
- **Servers** ([`SOURCE_REFACTOR_PLAN.md`](docs/plans/SOURCE_REFACTOR_PLAN.md)): steps 1-4 shipped (0.48.0,
  0.49.0), Stump removed (0.50.0). Step 5 (BookOrbit) is paused until the iOS port is done.

## Polish and design

- **Loop redesign** ([`LOOP_NATIVE_PLAN.md`](docs/plans/LOOP_NATIVE_PLAN.md)): the look and the motion for Android and iOS. The
  prototypes are `docs/design/loop-system/screens/Yabai.html` and `docs/design/loop-system/motion/index.html`. Built and released
  up to 0.55.0: Library, Book details, EPUB, the shared look, Journal, Settings and sources, the Library menu, search and
  filters, the new Library with its pile, Kavita's stacks and series, Lists as folders, comics and PDF, and on Android the first
  movements on trial. Next: the owner judges it on their devices; the iPhone's build with what the Android reviews changed.
- **Android polish after 0.55.0** ([`ANDROID_POLISH_PLAN.md`](docs/plans/ANDROID_POLISH_PLAN.md)): what the owner found weird
  on their tablet: the status bar, the rail, the pile on a series, smaller faults. In 0.56.0: one back layer with the rail on
  it, the pile only on the unfiltered Library, Filters from the right. In 0.57.0: the list's handle with four widths, the strip
  of all books in progress, Sort as a menu, quieter commands and captions. Paused by the owner on 27 December. Open: a gap
  in the coloured card, portrait on a tablet, keep or drop for the three movements on trial, six loading faults shared with
  the iPhone.
- **iPhone review after build 34** ([`IOS_REVIEW_PLAN.md`](docs/plans/IOS_REVIEW_PLAN.md)): the review of 27 December 2026 for
  speed, races, errors, visual differences and refactor candidates. Two rounds of fixes, the fix round of the review before the version and two fixes
  for the start are on local `main` and, as build 36, on the owner's iPhone since 28 December (not pushed). Its fresh
  start does about half the work of build 34's. After it, on local `main` only: Remove download deletes at once (R13) and the
  Library no longer rebuilds at every step of a sync. Next: build 37 with both, prepared by the iPhone's
  orchestrating session. R5 (signing a source in to another server or account carries the old one's data over) is scoped and
  postponed: do it before BookOrbit or a second account.
- **Journal's four panels and the per-book Reading log**: planned with Shelf (`docs/archive/SHELF_REDESIGN_PLAN.md`), not
  drawn in Loop yet. They need a Loop mock before they are built.
- **Polish pass** ([`UI_POLISH_PLAN.md`](docs/plans/UI_POLISH_PLAN.md)): steps 1-4 built. Left: 5 (the
  new-list dialog and editors), 6 (Library and other filter chips, not started), 7 (Journal grid, half built).
- **Redesign** ([`UI_REDESIGN_PLAN.md`](docs/plans/UI_REDESIGN_PLAN.md)): long tracker. On 2026-12-12 it still
  showed 37 unchecked and 43 half-done boxes. Some are likely stale (section 2, typography and icons, is unchecked,
  yet Manrope and Material Symbols are in). Clean up its boxes before working from it. Open by design: 7 (reader
  menus), "Not yet designed", "Open questions".

## Code health

- **Android review after 0.57.0** ([`ANDROID_REVIEW_PLAN.md`](docs/plans/ANDROID_REVIEW_PLAN.md)): the review of
  27 December 2026 for performance, races, errors, visual inconsistencies and refactor candidates. Two rounds of fixes are
  in 0.58.0 (its Phase 2 log), released without the pre-version check. Round 3 (data loss and wrong state, and the
  download queue's limit) is in 0.59.0, with its pre-version check; its sign-in piece is held back. Next: redo the sign-in piece; judge the performance pieces on the tablet; the owner's open decisions (the rest of P2, G-B, R5b, R7, the design items).
- **Code practices** ([`CODE_PRACTICES_PLAN.md`](docs/plans/CODE_PRACTICES_PLAN.md)): steps 1-5 done. Next: step 6
  (move behaviour out of `app`), then step 7 (security and release hardening: cleartext traffic, the Kavita API key in
  URLs).
- **Library paging** ([`LIBRARY_DB_PAGING_PLAN.md`](docs/plans/LIBRARY_DB_PAGING_PLAN.md)): next is M3, dropping
  `AppUiState.items` (the heap win). `items` is still in `AppUiState` on 2026-12-12.
- **App review** ([`APP_REVIEW.md`](docs/plans/APP_REVIEW.md)): every P0 and P1 item is fixed. Left as of its last
  status (2026-10-21): P2 #26-#35, P3 #36-#40, and the "Unfinished features" list. Many releases have shipped since,
  so check each item against the code before fixing it. Stump items no longer apply.

## Ideas not planned yet

- On-device neural voices for read aloud (`sherpa-onnx` with Piper or Kokoro), after the system-voice version.
- PDF text (search, highlights, read aloud): Android 15's `getTextContents` or Readium's PDFium adapter.
- "Open with" from a file manager, RAR5 CBRs, and PDF swipe and continuous mode (from the app review's
  unfinished features).
