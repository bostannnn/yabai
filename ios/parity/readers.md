# Parity checklist: readers and translation

First pass from a read-only survey of the Android code on 2026-12-06. It may be wrong or incomplete in places:
the slice that ports an area re-reads the owning Kotlin module and corrects this file. Tick a line only when it
is verified on the phone. `(inferred)` marks what the survey did not read directly.

**Stump is removed (2026-12-11, line 63).** The servers are Kavita and Grimmory. Lines below that name Stump are kept as written: read "Kavita/Stump" as Kavita, and a Stump-only line is void. A stored Stump row (catalog, download, shelf, journal, preference) is hidden and kept on disk by the unknown-source guard, with no crash.

Paths are relative to the repo root. Short prefixes used below:
- `core/` = `feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/`
- `comics/`, `pdf/`, `epub/`, `prefs/`, `tr/` = the same `src/main/java/.../feature/<module>/` path in each module
- `app/` = `app/src/main/java/com/example/unifiedreader/`

## 1. Shared reader frame (reader-core)
- [ ] Every format goes through one host. It picks the first factory that supports the item. Each factory declares its chrome as Immersive or Standard; Standard adds a plain top bar inside the system-bar insets. `core/ReaderHost.kt`
- [ ] Immersive mode: system bars are hidden while a reader is open and come back by swipe as transient bars. They return as soon as the reader *starts* leaving (Back, or a back gesture let go), so they slide in with the transition. The window stays edge to edge. `core/ReaderHost.kt` (`ReaderWindowEffect`)
- [ ] Top bar: 56 dp, 28 dp corner glass pill. Back ("Back to library") on the left. Title centred at 15 sp SemiBold, kept clear of a 42 dp button on each side. Optional second line at 12 sp SemiBold. End actions on the right. `core/ReaderChrome.kt`
- [ ] Dock: the same glass pill. Optional strip above (comics/PDF thumbnails, 10 dp top padding), then a 60 dp row: panel button, percentage, slider, position. `core/ReaderChrome.kt`
- [ ] Bar buttons are 42 dp round. A button that opens a panel is filled while its panel is open, and pressing it again closes the panel. `core/ReaderChrome.kt` (`ReaderBarButton`)
- [ ] Frame layout:
  - Bars are inset 12 dp (8 dp on Compact windows, under 600 dp) inside the safe-gesture insets.
  - While a panel is open, a scrim dims the page only; the bars stay usable.
  - Panels sit in the measured space between the bars, 10 dp clear of each. One panel at a time.
  - A panel closes by its button, its ×, a tap on the scrim, or Back.
  - On phones panels become bottom sheets, full width and at most 70% of the height; the dock slides away while one is open and the top bar stays.
  - Panel widths: Contents 360, Pages 380, Settings 400 dp.
  - `core/ReaderChrome.kt` (`ReaderChromeFrame`, `ReaderPanel`, `ReaderChromeDefaults`)
- [ ] Dock progress slider:
  - 8 dp track filled in the accent, chapter ticks 2×14 dp, knob 4×20 dp, touch height 32 dp.
  - Ticks change colour depending on whether they sit on the fill or on the bare track.
  - A tap seeks at once. During a drag the fill follows the finger, but the reader only moves on release.
  - In RTL the slider is mirrored: fill from the right, the right edge is the book's start.
  - Labels are 13 sp SemiBold with tabular figures.
  - `core/ReaderDockProgress.kt`
- [ ] Panel footer: hairline, then "Chapter 3 of 12" / "Pages 4–5 of 24" on the left and the percentage on the right, with optional content below. `core/ReaderPanelFooter.kt`
- [ ] Chrome visibility (`ReaderOverlayState`):
  - Visible when a book opens; a middle tap toggles it.
  - The state survives recreation (saver).
  - Auto-hide exists (`autoHideDelayMillis`), but all three readers pass 0, so it is off.
  - `core/ImmersiveReaderOverlay.kt`
- [ ] Overlay layers:
  - The page indicator (page numbers) shows only while the chrome is hidden and fades out as the chrome appears.
  - A `sheet` slot (the note card, the translation card) draws above the page but below toasts, without leaving the immersive window.
  - Toasts sit 12 dp above the dock while the bars show, otherwise 44 dp up, clear of the page number.
  - `glass` is a flag; the chrome blurs the pages behind it.
  - `core/ImmersiveReaderOverlay.kt`
- [ ] Tap zones (all three readers):
  - Left and right zones are each min(25% of width, 160 dp); the middle opens the menu.
  - Phones keep a quarter on each side. On tablets only about an inch at each edge turns the page.
  - An unmeasured (zero-width) page has only a middle.
  - `core/ReaderTapSide.kt`
- [ ] Page numbers (when the chrome is hidden):
  - Each label is centred at a fraction of the width (one per page of a spread) and clamped on screen.
  - Tabular figures. No pointer input, so taps pass through to the page.
  - Two styles: plain text on paper (EPUB), or a pill for full-bleed art (comics/PDF: black 60%, white 92% text, 12 dp from the bottom).
  - The shared settings row is "Page number" Show/Hide.
  - `core/ReaderPageNumbers.kt`
- [ ] Opening layer (covers every reader until its first page is drawn):
  - Background is the colour the book opens on: EPUB page colour, comics canvas, or the app background for PDF.
  - Cover 132×198 dp (112×168 on phones) with a 6 dp corner and shadow, placed a little above centre.
  - Title 22 sp Bold over the author or the comic's issue.
  - A 120×3 dp line whose brighter third (34%) slides across every 1.2 s.
  - After 600 ms, words appear in a reserved 36 dp line: "Getting it from {Source}…", "Opening…", "Finding your page…".
  - It takes no taps, but Back still leaves. It fades out over the page once the reader reports Open.
  - `core/ReaderOpeningLayer.kt`, `core/ReaderOpening.kt`
- [ ] Error screen:
  - Reader top bar, then an empty state in the page's colours: "Couldn't open this book" and the reason.
  - Actions: Try again or Download again (filled), plus Back to library (tonal).
  - Reasons: server unreachable (named), server not connected, local file gone (no retry), download gone, not readable, no comic pages, no PDF pages, PDF damaged/locked, unsupported format ("yabai can't open X files" / "It reads EPUB, PDF, CBZ and CBR."), unknown.
  - Action rules: Download again for a broken download (gone/unreadable/no pages/PDF unreadable). Try again only for unreachable, not connected, or unknown.
  - `core/ReaderOpening.kt`, `core/ReaderOpeningLayer.kt`
- [ ] Download again: removes the broken files, queues a fresh download, waits ("Getting it from Kavita…"), then retries. `core/ReaderOpening.kt` (`ReaderDownloadAgain`), `app/AppRemoteDownloadController.kt`
- [ ] Shared document loader: uses the URI if given, otherwise a provider that may fetch the file from the server. A new attempt number re-asks (Try again). Maps errors to failure reasons. `core/ReaderDocument.kt`
- [ ] Session lifecycle:
  - `onStart` runs on appear and on each return to the foreground.
  - `onLeave(Close|Stop|Dispose)` runs on Back, going to the background, or disposal; it records journal time and saves the position.
  - Back = leave, then navigate back.
  - `core/ReaderSessionLifecycle.kt`
- [ ] Journal reading-time tracker: a start timestamp; `flushAndReset` records the start/end, page, percent and page count. `core/ReaderActiveSessionTracker.kt`
- [ ] Background-work gating:
  - Background work waits while a reader is open, and for a 2.5 s grace period while one is opening.
  - Best-effort work also waits for visible page loads.
  - A reader back on the same book within 10 s (activity recreated) continues the same visit.
  - `core/ReaderWorkCoordinator.kt`
- [ ] Progress and session store contract:
  - Progress: locator type, page, CFI/locator JSON, percent, isFinished, explicit unread reset, sync state, updatedAt.
  - Session: page count plus a string preferences map.
  - Chapter keys `reader.chapter` ("i/n"), `reader.chapterTitle`, `reader.chapterStarts` let the library name the chapter without opening the book.
  - Writes are queued, with a non-blocking flush request.
  - `core/ReaderSessionStore.kt`, `core/ReaderSessionCodec.kt`, `app/RoomReaderSessionStore.kt`
- [ ] Open modes: Default restores the saved position; StartFromBeginning is used for the next book in a series or list. `core/ReaderOpenMode.kt`
- [ ] Zoom (comics and PDF):
  - Scale 1–4× (PDF 5×); double tap toggles 1×/2× at the tap point; animations last 220 ms.
  - Focal pinch, one-finger pan when zoomed, spline fling.
  - At a pan edge the leftover movement is handed to the pager.
  - The normalized pan position is kept across layout changes (rotation).
  - Accessibility: "N% zoom" state, plus Zoom in / Zoom out (×1.5) / Reset zoom actions.
  - `core/ReaderZoomViewportState.kt`, `core/ReaderZoomGestures.kt`
- [ ] Page curl engine (shared by comics and EPUB):
  - A cylinder fold with shadows; the leaf is hinged at the spine (spread) or at the reading-start edge (single page).
  - Forward turns lift the current page. A single-page backward turn brings the previous page back over the current one.
  - The edge catches up with the finger (at most 2× its speed).
  - Commit if more than 25% turned or the flick exceeds 1 page width per second.
  - Settle takes 140 ms + up to 220 ms. A tap turn takes 380 ms, grabbed at 82% height, with a corner lift slope of 0.22 for off-centre grabs.
  - Turns are serialized; a quick second swipe is queued, not dropped.
  - Long presses and text selection stay with the content.
  - `core/curl/*.kt`
- [ ] Page turn style is Slide or Curl, saved by name; the default is Slide. `core/curl/PageTurnStyle.kt`
- 2026-12-08 (slice 13): the logic of section 1 is ported into `FeatureReaderCore`: tap sides, page-number placement,
  dock progress direction, the opening steps, failures, words, reasons and error actions, the document loader and its
  error mapping, the journal tracker, background-work gating, the session store contract with the chapter keys, open
  modes, the zoom viewport state (focal zoom, pan hand-off, normalized restore, the 220 ms tween and the spline fling),
  `PageCurlMath`, `PageCurlTurn` and the turn style; 45 Kotlin tests faithful. Not ticked: nothing ran on the phone.
  The screens, the gestures, the session lifecycle hooks, the curl shader, surface, drag gesture and drag session are
  line 49. Correction to the zoom bullet: Android's fling block also runs on the first frame at time 0, consumes
  nothing and cancels itself, so the fling may never move on Android (ported as is; Open questions).
- 2026-12-08 (slice 49): the screens of section 1 are ported: bars, dock and panels in the phone frame (safe area,
  70% sheets, the right-edge sheet in landscape), the opening layer, the host and work lease, the session lifecycle,
  page numbers, the dock progress, the zoom and curl gestures, and the curl shader in Metal with its surface and
  drag session; all 52 Kotlin tests of `feature:reader-core` run in Swift. Not ticked: nothing ran on the phone (no
  app target before lines 45 and 46). iPhone-only: status bar with the bars, the left-edge leave and the content
  swipe switched off (Decisions, 2026-12-08, slice 49).

## 2. Comics reader (CBZ/CBR, Kavita/Stump/Grimmory pages)
- [ ] Modes: Paged (horizontal pager) or Scroll (vertical webtoon list). Switching re-anchors on the current page and clears paged resume state. `comics/ComicsReaderState.kt`, `comics/ComicsPagedReaderSurface.kt`, `comics/ComicsContinuousReaderSurface.kt`
- [ ] Spreads ("Pages" setting: Auto / Single / Spread):
  - Auto gives two pages when the width is ≥700 dp or the screen is landscape.
  - Never in scroll mode, and never with fewer than 2 pages.
  - `comics/ComicsReaderSpreadLayout.kt` (`shouldUseDoublePageSpreads`)
- [ ] Spread building rules:
  - The cover (page 0) is always alone.
  - A wide page (aspect ratio ≥ 1.15, from metadata) is always alone.
  - A normal page right before a wide page is alone.
  - An odd last page is alone.
  - RTL reverses the display order but keeps the resume page as the left/earlier page.
  - Labels: "4-5 / 8" or "5 / 8".
  - `comics/ComicsReaderSpreadLayout.kt`
- [ ] Spread page metadata is loaded lazily: only what the current spread prefix needs is required, a warm lookahead loads in the background, up to 3 retries 750 ms apart. `comics/ComicSpreadPlanning.kt`, `comics/ComicSpreadPlanState.kt`
- [ ] Stitched-spread detection: if both halves are within 5% in size and the average colour difference along the joining edges (24 samples) is ≤ 0.08, the second page is overlapped by 1 dp to hide the seam. `comics/ComicStitchedSpreadDetection.kt`
- [ ] Fit (paged only): Fit screen / Fit width / Fit height, mapped to Fit / FillWidth / FillHeight. Fit width pans vertically without taking horizontal paging. `comics/ComicsReaderState.kt` (`ComicPageFitMode`)
- [ ] Reading direction:
  - LTR/RTL, shown in words as "Left to right" / "Right to left" inside the settings panel.
  - RTL mirrors the tap zones, swipe direction, spread order, curl hinge, and slider.
  - Scroll-mode progress is always drawn LTR.
  - `comics/ReaderTapAction.kt`, `comics/ComicReaderProgressOrientation.kt`
- [ ] Taps: side zones go to previous/next by direction, the middle toggles the chrome. When zoomed, every tap toggles the chrome. `comics/ReaderTapAction.kt`, `comics/ComicsReaderGestures.kt`
- [ ] Page curl for comics:
  - Only when the style is Curl, mode is Paged, API 33+ (shader), not zoomed, and both current and adjacent composites are ready; otherwise the slide pager is used.
  - The whole surface, letterbox included, can start a curl.
  - Spreads are rasterized on the reader canvas and prewarmed two spreads ahead, with old ones pruned.
  - A layout change between single page and spread, or mismatched page bounds, curls the whole viewport instead of one leaf.
  - Preparation times out after 5 s, leaving the current page; a failure never silently switches to slide.
  - `comics/ComicPageCurl*.kt`, `comics/ComicSpreadRasterizer.kt`
- [ ] Opening: the opening layer stays until the current page is drawn, 6 s at most. With no pages yet: "still inspected/not ready" keeps the opening, anything else is a failure. `comics/ComicsReaderEntry.kt`, `comics/ComicPagesState.kt`
- [ ] Chrome:
  - Top bar: the issue ("Neon Ronin #2") over its place ("Neon Ronin · issue 2", its own title, "Volume 1", a year-like volume shown as a year, or the file name). Kavita's "Chapter -100000"-style generated names are dropped. Settings button (Tune icon) at the top end.
  - Dock: the page strip, then Pages button, %, slider, "2–3 / 8".
  - `comics/ComicsReaderChrome.kt`, `comics/ComicReaderDisplayTitle.kt`, `comics/ComicPagesPanel.kt`
- [ ] Preview strip in the dock:
  - Thumbnails 110 dp tall in portrait, 96 in landscape, 70 on phones.
  - Spreads are paired with a 4 dp gap. Width is 2:3 until the page's size is known, then its own ratio clamped 0.4–1.4 (2.4 for wide pages).
  - The current item has a 2 dp accent ring and labels; tapping jumps there. The strip stays scrolled to the current item.
  - Prefetch radius ±6. Thumbnail loading starts 2.5 s after the first page shows (immediately for the Pages panel). An unavailable thumbnail retries after 300 ms.
  - `comics/ComicPagePreviewStrip.kt`
- [ ] Pages panel: start edge, "Pages", "<issue> · 8 pages", 3 columns of 2:3 thumbnails 12 dp apart, the on-screen page or spread ringed 2.5 dp, opens one row above the current page, footer "Pages 4–5 of 8 · 50%". A tap jumps and closes the panel. `comics/ComicPagesPanel.kt`
- [ ] Settings card ("Reading settings", top end under its button):
  - Rows: Layout, Direction, Pages, Page turn, Fit, Page number.
  - Pages, Page turn and Fit are disabled (not hidden) in scroll mode, so the card keeps its height.
  - `comics/ComicsReaderPreferencesSheet.kt`
- [ ] Persistence:
  - Every change is saved 250 ms after it settles, and on leave.
  - Saved: page, finished flag, resume anchor/segment/scroll offset, and mode/direction/fit/spread/turn style.
  - Remote items are saved DIRTY, local items CLEAN.
  - `comics/ComicsReaderEntry.kt`, `comics/ComicsReaderSessionAdapter.kt`, `comics/ComicsReaderSessionCodec.kt`
- [ ] Finished rule: Paged = on the last page (a split half only on its terminal half). Scroll = the last page at full offset. A settled final spread stores the last visible page. `comics/ComicsReaderState.kt` (`isComicProgressFinished`), `comics/ComicReaderCompletion.kt`
- [ ] End of book: reaching "finished" once (after the initial restore) requests completion. Swiping forward past the last spread also does:
  - a single finger, more than max(touch slop, 48 dp), horizontal at least 1.2× the vertical, decided on release;
  - in scroll mode, a user overscroll past the end of more than 24 px.
  - Both save the book as finished, then open the Finished screen with "Read next".
  - `comics/ComicTerminalSwipeNavigation.kt`, `comics/ContinuousComicEndNavigation.kt`
- [ ] Webtoon:
  - Content width = min(width − 32, clamp(height × 0.68, 420–760 dp)).
  - Placeholders use the page's aspect ratio, else max(width × 1.4, 85% of the viewport, 320 dp).
  - Prefetch +2 / −1 pages.
  - The position is the page at the top of the viewport; only scroll-produced positions are saved.
  - `comics/ComicPagePrefetchWindow.kt`, `comics/ComicsContinuousReaderSurface.kt`
- [ ] Image decoding:
  - Decode to at most 4096 px long edge / 16 MP. Previews 220 px long edge / 90k px, JPEG quality 82.
  - Memory LRUs: bitmaps 1/8 of the heap (16–96 MB), page bytes 1/32 (8–32 MB), previews 1/32 (4–24 MB), preview bytes 1/64 (2–16 MB), 256 metadata entries.
  - Concurrency: 3 visible, 3 metadata, 2 prefetch, 2 preview loads, 1 preview prefetch.
  - Paged prefetch window ±4 pages.
  - `comics/ComicPageImageDecoders.kt`, `app/ComicPageMemoryCaches.kt`
- [ ] Disk preview cache: SHA-256-named files, atomic temp+move writes, trimmed oldest-first to 256 MB. `comics/PersistentComicPagePreviewStore.kt`
- [ ] Memory pressure: moderate pressure / UI hidden drops previews and pages more than 1 from the current one; critical / background clears everything. `app/ReaderMemoryTrim.kt`
- [ ] Archives:
  - Accepted images: jpg, jpeg, png, webp, gif, avif, bmp, heic, heif. Dotfiles and `__MACOSX` are skipped. Pages are in natural sort order.
  - Solid RAR archives are extracted once in order into a cache.
  - `app/ComicArchiveCodecs.kt`, `app/LocalDocumentSupport.kt`, `app/LocalComicPageLoader.kt`, `app/RemoteComicPageSource.kt`

- iOS note (slice 14, 2026-12-09): the logic of this section is in `FeatureReaderComics` (spreads, planning,
  curl geometry and composites, decoders, preview store, state, session codec); the boxes stay open until the
  screens (line 50) run on the phone. Decoding is ImageIO, the caches' budget a fixed 512 MiB (`IOS_PORT_PLAN.md`,
  Decisions 2026-12-09). Memory pressure (`app/ReaderMemoryTrim.kt`) and archives are later lines (36, 25).
- iOS note (slice 26, 2026-12-09): the server page source (`app/RemoteComicPageSource.kt`), the memory caches and
  load limits (`app/ComicPageMemoryCaches.kt`, same sizes and concurrency), the prefetch jobs and the memory-trim
  rules (`app/ReaderMemoryTrim.kt`) are in `FeatureReaderComics`. iOS has no trim levels: backgrounding drops
  previews and pages more than 1 away, a memory warning clears everything (`IOS_PORT_PLAN.md`, Decisions 2026-12-09,
  slice 26). Boxes stay open until a real server source (lines 40, 42) and the app's hookup (36, 46) run on the phone.
- iOS note (slice 25, 2026-12-10): the archive engine is in `FeatureReaderComics`: the imported-comic page source
  (`app/LocalComicPageSource.kt` over `app/ArchiveComicPageSource.kt`), the page loader (`app/LocalComicPageLoader.kt`),
  the CBZ codec on Readium's ZIPFoundation and the CBR codec on UnRAR (Unrar.swift), the solid-RAR extraction cache
  (same folder name, marker and keep-two rule), the image-name filter and natural page order, and the downloaded
  entry cache and invalidation dispatcher. Corrections: iOS has no content-URI copy cache (archives are always the
  app's own files), and it opens RAR 5 comics, which Android (junrar) cannot (`IOS_PORT_PLAN.md`, Decisions
  2026-12-10). The Archives box stays open until import (line 27) and the app's hookup (36, 46) run on the phone.
- iOS note (slice 50, 2026-12-09): the screens are in `FeatureReaderComics` too (pager, spreads, zoom, curl,
  scroll mode, chrome, strip, panels); the 30 Android instrumentation tests run on the Mac. The boxes stay open
  until a real page source (lines 25, 26, 36) and the app target let them run on the phone. On the iPhone the strip
  shows only in portrait, the title is one line in landscape, and scroll mode drops the 32 of side margin.

## 3. PDF reader
- [ ] One page at a time, rendered to a bitmap on the IO thread. First render at 2200 px long edge; after zooming it re-renders at 2200 / 3200 / 4096 px buckets after a 180 ms debounce. A failed re-render keeps the previous image. `pdf/PdfReaderEntry.kt`
- [ ] Zoom up to 5×, double tap 2×. Taps use the shared zones (always the middle while zoomed). No swipe page turns (inferred: no drag-to-turn found). `pdf/PdfReaderEntry.kt`
- [ ] Chrome: title over the primary author; Previous/Next page buttons at the top end (Previous disabled on page 1). Dock: thumbnail strip (rendered at 420 px, 0.73 aspect, LRU of 64 that recycles bitmaps), %, slider, "n / N". No panels and no settings panel. `pdf/PdfReaderChrome.kt`
- [ ] Restore and finish:
  - Opens at the saved page unless that progress is finished (then page 0) or the mode is StartFromBeginning.
  - Saves only after the user has navigated, with percent = (page + 1) / N.
  - Next on the last page saves finished, flushes, and requests completion.
  - `pdf/PdfReaderEntry.kt`
- [ ] Page-number pill while the chrome is hidden. Opening is held until the first page renders. Failures: no pages / unreadable or locked / file gone. `pdf/PdfReaderEntry.kt`
- [ ] iPhone only, not in the Android app (decided 2026-12-07, `docs/design/system/project/layout.md` "The iPhone"): a swipe turns the page while not zoomed; in landscape the page fits the width and scrolls down, a turn landing on the next page's top.
- iOS note (slice 51, 2026-12-09): ported in `FeatureReaderPDF` with PDFKit (one page into a `CGImage`, never
  `PDFView`); the Kotlin's 3 tests run in Swift. Corrections found while porting: Android shows a page's crop box
  intersected with its media box, not the media box, and sizes the bitmap from integer page sizes. The boxes stay
  open until the app target gives the reader a real document and it runs on the phone. Going back in landscape also
  lands on the previous page's top (`layout.md`).

## 4. EPUB reader (Readium)
- [ ] Opening:
  - Copies the URI to the reader's own file, then opens it with Readium. A copy failure means the file is gone; a Readium failure means "not readable".
  - Waits for the session store and the page-colour store to hydrate first.
  - Stays "Finding your page" until the navigator reports its first location.
  - `epub/EpubPublicationOpener.kt`, `epub/EpubReaderEntry.kt`
- [ ] Locator restore:
  - The saved locator's href is resolved against the reading order (exact match, or suffix match either way). A `#fragment` in the href is moved into the locator's fragments, otherwise Readium goes silent for the whole session.
  - A PAGE locator (from Kavita) opens that reading-order index at its start; otherwise falls back to the saved progression.
  - The reading-order index is stored inside the locator JSON (`readingOrderIndex`).
  - `epub/EpubRestoredLocator.kt`, `epub/EpubReaderSessionCodec.kt`
- [ ] Progress saving:
  - Locations reported before the user touches or navigates are not saved (they would stamp the book as read now, over another device's newer progress).
  - A book that never showed does not re-save on close.
  - EPUB is always saved DIRTY.
  - Finished = the last page of the last resource (paginated), or the last resource scrolled to the bottom (scroll mode).
  - Book end then saves finished + 100% and requests completion. A Next tap at the end also requests completion.
  - `epub/EpubReaderEntry.kt`, `epub/EpubReaderProgressFlush.kt`, `epub/EpubNavigatorSurface.kt` (`isEpubBookEnd`)
- [ ] Dock: Contents button; % where the last page reads 100% and earlier pages are capped at 0.994 (99%); slider with chapter ticks (seek on release); "p. 37 / 412". Top bar second line: "Chapter · Author", never the page. Aa button at the top end. `epub/EpubReaderChrome.kt`, `epub/EpubProgressLabels.kt`
- [ ] Table of contents:
  - Start panel: "Contents" and "<book> · N chapters".
  - 48 dp pill rows, 22 dp indent per level. The current entry is filled with "40% through"; entries already read are muted with a check; page numbers sit in a fixed tabular column.
  - Opens scrolled two rows above the current entry. Footer: "Chapter k of n", %, and a 6 dp bar.
  - What counts as a chapter: top-level entries, or the children of a top-level entry that wraps most of the contents (FB2 conversions).
  - `epub/EpubTableOfContentsSheet.kt`, `epub/EpubTableOfContentsModel.kt`
- [ ] Settings panel, Text section:
  - Typography Original (publisher styles) / Custom.
  - Font picker on a second page, with back.
  - Text size 80–240% in 0.1 steps with − / + buttons.
  - Line height slider 1.1–2.2× in tenths.
  - Alignment: Default / Left / Justified.
  - In Original mode all custom values are left unset in Readium.
  - `epub/EpubReaderPreferencesPane.kt`, `epub/EpubReaderPreferencesModel.kt`
- [ ] Fonts: Serif, Sans, Monospace, OpenDyslexic, AccessibleDfA, iA Writer Duospace (Readium built-ins), plus bundled Atkinson Hyperlegible, Literata, Source Serif 4, Libre Baskerville, Crimson Pro, Cormorant Garamond, Merriweather (asset TTFs injected as @font-face). `epub/EpubReaderSessionCodec.kt`, `epub/EpubNavigatorConfiguration.kt`
- [ ] Spacing steps: Margins Narrow / Normal / Wide (0.5 / 1 / 2); Paragraph spacing None / Small / Medium / Large (0 / 0.5 / 1 / 1.5 rem); Indent (0 / 1 / 2 / 3 em). Old slider values snap to the nearest step. `epub/EpubReaderPreferencesModel.kt`
- [ ] Page section:
  - Page colour: Paper, Sepia, Grey, Dusk, Black, shown as 44 dp "Aa" swatches with a 2 dp ring on the chosen one.
  - Picking one sets the book's own override and saves it as the global "last picked".
  - A book without its own colour opens on the last pick (before any pick: Paper on a light app theme, Black on a dark one). Legacy Light/Dark map to Paper/Black.
  - Readium gets the page and text colours, and LIGHT or DARK by lightness.
  - Plus the "Page number and chapter" Show/Hide row.
  - `epub/EpubPageColors.kt`, `prefs/ReaderPageColorPreferencesStore.kt`
- [ ] Layout section:
  - Pages Auto / Scroll / Page / Spread. Auto means portrait = Page, landscape = Spread, re-evaluated on rotation.
  - Spread maps to Readium Spread.ALWAYS with 2 columns.
  - Page turn Slide / Curl.
  - Tablets show sections in one column; the phone sheet shows tabs. Back leaves the font page before closing the panel.
  - `epub/EpubReaderEntry.kt` (`defaultEpubLayoutMode`), `epub/EpubReaderPreferencesSheet.kt`
- [ ] Preferences are per book (session map `epub.*`), including override flags for theme and layout. `epub/EpubReaderSessionCodec.kt`
- [ ] Page frame:
  - Strips above and below the text in the page colour: 56 dp, or 40 dp on Compact.
  - Top strip: the chapter line (on a spread, the book title over the first page and the chapter over the second, mirrored for RTL). Hidden on a chapter's first page.
  - Bottom strip: the page number, one under each page of a spread.
  - Shows and hides with the page-number setting.
  - `epub/EpubPageFrame.kt`, `epub/EpubPageNumbers.kt`
- [ ] "Left in chapter" corner:
  - At the bottom outer corner, 48 dp in (the start corner for RTL, under the last page of a spread).
  - Reads "6 left in chapter", "6 left" on Compact, or "End of chapter".
  - Counts page turns, a spread counting as one: exact in the open file, later files estimated at the open file's pages per position.
  - Hidden in scroll mode and in books without contents.
  - `epub/EpubChapterPagesLeft.kt`, `docs/design/system/project/layout.md`
- [ ] Spread margins:
  - On windows ≥1088 dp, a spread gets painted side strips of 32 px × Margins, and Readium's gutter is set to the same value, so the middle equals one outer edge (32 / 64 / 128 dp).
  - Changing it rebuilds the navigator.
  - The line-length cap = 40 rem × text size when the size is above 100%.
  - `epub/EpubSpreadMargins.kt`, `epub/EpubNavigatorSurface.kt`
- [ ] Taps: shared zones, mirrored for RTL books. Taps on the strips and side strips (outside Readium's view) use the same zones across the full width. `epub/EpubTapAction.kt`, `epub/EpubNavigatorSurface.kt`, `epub/ReadiumEpubNavigatorHost.kt`
- [ ] Footnotes:
  - Links Readium marks as noterefs show as a card.
  - Other anchor links are checked by parsing the target: `epub:type`, DPUB role, a note class, a numbered id (fn12, _ftn4, not fnref), or text starting with a marker ("12.", "[3]", "*"), at most 2000 characters. Anything else navigates.
  - The card rises from the bottom: at most 560 dp wide and 45% tall, 28 dp top corners with a handle, the page's raised colour over a 12% scrim of the text colour.
  - Heading "Note 12" (the number moves out of the text); the body uses the book's font and size.
  - Closes by a tap, a swipe down (past 96 dp or 1200 px/s; nested scroll first), or Back.
  - `epub/EpubFootnotes.kt`, `epub/EpubFootnoteSheet.kt`
- [ ] Go to note (note in another file):
  - A pill on the card. It navigates there and highlights the note for 1.6 s (after 300 ms).
  - A toast "Back to page N" with Back for 6 s; system Back also returns while still in the note's file.
  - While at the note, no progress is saved and Finished is not opened; closing the book keeps the original page.
  - `epub/EpubNoteReturn.kt`
- [ ] Links:
  - Same-file anchors are intercepted by injected JavaScript, because the WebView would otherwise jump by itself.
  - External http/https/mailto links open in another app; other schemes are ignored.
  - `epub/EpubSameFileLinks.kt`, `epub/EpubFootnotes.kt` (`openEpubExternalLink`)
- [ ] Selection:
  - A custom toolbar with Translate (only when open-on-select is off) and Copy.
  - Selection fill is see-through blue `rgb(91 134 196 / .45)` via `--RS__selectionBackgroundColor`.
  - There are **no user highlights, bookmarks, or annotations** in the codebase (only the temporary note mark).
  - `epub/EpubSelectionMenu.kt`, `epub/EpubSelectionHighlight.kt`
- [ ] EPUB page curl: needs Curl style, paginated (not scroll), not fixed layout, API 33+. It snapshots the current page, moves Readium underneath without animation, waits for the new page (2 s timeout cancels), then curls between the two snapshots. On a spread the outgoing half turns. The curl's back is the page colour (the raised colour on dark pages). `epub/EpubPageCurlLayer.kt`, `epub/EpubPageCurlGeometry.kt`
- [ ] The chrome opening a panel closes the other panel. Hiding the chrome closes both panels. A footnote or translation hides the chrome. `epub/EpubReaderEntry.kt`

- iOS note (slice 52, 2026-12-09): the logic is ported in `FeatureReaderEPUB` on plain models of the Readium types
  (tested on the Mac) with an iOS-only adapter to the Readium Swift toolkit 3.11.1; the module's 110 Kotlin tests
  run in Swift (4 disabled by name for line 53). Corrections found while porting: Android's note fallback goes
  through `Html.fromHtml` (TagSoup), which decodes every HTML 4 named entity and respects quoted attributes; Readium
  Swift's `DefaultPublicationParser` needs a PDF factory, so the port opens EPUBs with `EPUBParser` alone (no
  non-EPUB fallbacks). The boxes stay open until line 53 builds the screens and a real book runs on the phone.
- iOS note (slice 53, 2026-12-10): the screens are in `FeatureReaderEPUB` over a navigator protocol, with the
  Readium Swift binding iOS-only; the 6 instrumentation tests run on the Mac over a fake navigator. Mappings: curl
  snapshots draw the whole navigator view (`drawHierarchy`), not `WKWebView.takeSnapshot`; Readium Swift has no
  `useReadiumCssFontSize`, so the binding removes ReadiumCSS's font-size rule and scales text through WebKit; the
  bundled fonts come from a directory the app supplies (line 45); the translation card and sheet are line 57's.
  Corrections found while porting: taps use the navigator's resolved reading progression (an AUTO book in Arabic is
  right-to-left), not the publication's metadata; a note Readium recognizes uses the content Readium supplies; a
  hydration failure is "not readable", with no Try again. The boxes stay open until a real book runs on the phone.

## 5. Reader preferences storage (DataStore)
- [ ] Comic reader mode and reading direction inherit item override → series override → library default → Paged/LTR.
  - Saving normalizes: an override equal to the inherited value is removed.
  - A reconciliation plan clears stale overrides after a parent changes.
  - Series key = `libraryId::seriesKey` (Kavita/Stump only; Grimmory and Local have none). DataStore keys are base64url-encoded.
  - `prefs/ComicReaderMode*.kt`, `prefs/ComicReadingDirection*.kt`, `core/model/.../DomainModels.kt` (`comicSeriesPreferenceKey`)
- [ ] Global stores: page number visible (`page_number_visible`, default on) and last picked page colour (`last_picked`). Fit, spread, turn style and resume position live in the per-book reader session. `prefs/ReaderPageNumberPreferencesStore.kt`, `prefs/ReaderPageColorPreferencesStore.kt`, `app/ReaderDisplayPreferencesModule.kt`
- 2026-12-08 (slice 12): the storage and resolution logic of both bullets is ported into `FeatureReaderPreferences` over UserDefaults (`CoreCommon/PreferencesDataStore.swift`), with the same DataStore names, keys and base64url key encoding; tests faithful. Not ticked: nothing ran on the phone, and the readers that use it are lines 14, 50 to 53.
- 2026-12-12 (slice 32): the app-side reconciliation (`AppComicReaderModeController`, `AppComicReadingDirectionController`:
  stale overrides cleared when the catalog or the preferences change, selections written in call order) is ported into
  `AppCore`. Not ticked: not wired until line 38.

## 6. Translation (EPUB only)
- [ ] Engines:
  - ML Kit on device: languages are about 30 MB downloads (Wi-Fi or mobile data); English is built in and can't be removed; one translator is kept open for the last pair.
  - DeepL with the user's own key: a free key (ends ":fx") uses api-free.deepl.com, otherwise api.deepl.com. All texts go in one request, with the sentence as context. Targets EN-US / PT-BR / ZH-HANS. Errors: 403 = key refused, 456 = quota.
  - `tr/TranslationEngine.kt`, `tr/DeepLClient.kt`
- [ ] Fallback: DeepL is used only when it is picked, a key is saved, and it knows both languages. If it fails, the device translates and the card says why; if the device lacks the languages too, the card fails. `tr/TranslationService.kt`, `tr/TranslationCopy.kt`
- [ ] Selection rules:
  - 1–3 words open an anchored card at the words; longer selections or Open full open the sheet (end panel).
  - With "Open when I select text" on, the card opens by itself and follows the handles (once the finger lifts and the selection rests 300 ms; the toolbar must stay closed 250 ms for the selection to count as gone), staying a card at any length.
  - The sentence is extracted around the selection (max 400 characters).
  - Tapping the page, or closing the card, clears the selection.
  - `tr/TextSelectionTranslation.kt`, `tr/ReaderTranslationOverlay.kt`, `epub/EpubSelectionMenu.kt`
- [ ] Card and sheet content:
  - From/To pills with swap; × on the card.
  - Selected text, the translation (24 SemiBold for a word; scrolling past 320 dp), "In this sentence" with the translated sentence.
  - Footer: "Translated on this device" + Copy + Open full (card); Copy translation + "Open in…" via ACTION_PROCESS_TEXT-style share (sheet).
  - A provider chip whose menu sets the provider for later cards too.
  - Download prompts and errors use the TranslationCopy strings.
  - `tr/TranslationPanelContent.kt`
- [ ] Language picking:
  - From = the user's pick, else the book's language, else English.
  - To = the user's language, but if that is the book's own language, the other language used last, then English; if nothing is left, the card asks "Pick a language".
  - Tags normalized: en-GB→en, zh-Hant→zh, ISO 639-2 library codes such as "ger".
  - Menu: on-device languages and downloadable ones, with search.
  - `tr/TranslationLanguages.kt`, `tr/TranslationLanguageMenu.kt`, `tr/TranslationSession.kt`
- [ ] Storage:
  - DataStore "translation": target_language, other_language, open_on_select, provider.
  - DeepL key encrypted with AES/GCM in the Android Keystore (alias `yabai_deepl_key`); a wiped keystore reads as no key.
  - Settings shows the key hint "••••3f2a:fx", plan, and monthly usage. "Check and save" validates the key through the usage endpoint before saving; Remove key is offered.
  - `tr/TranslationPreferences.kt`, `tr/DeepLKeyStore.kt`, `tr/DeepLAccount.kt`, `tr/DeepLKeyDialog.kt`, `tr/TranslationSettingsContent.kt`
- 2026-12-08 (slice 18): the logic of this section is ported into `FeatureTranslation` (engine protocol, service, session, languages, selection rules, preferences, DeepL client and account, key store, copy); the 31 Kotlin tests are faithful. iOS differences: Apple's Translation framework replaces ML Kit (languages download through the system's prompt, the size is Apple's, and iOS cannot remove a language from the app); the DeepL key is in the Keychain, not AES in the Keystore. Not ticked: the card, sheet, menu and settings screens are line 57, and nothing ran on the phone.
- 2026-12-12 (slice 57): the card (`AppAnchoredCard` at the words), the sheet (`AppFloatingPanel`), the language menu with search, the provider chip and its menu, the DeepL key dialog and the Settings › Translation content are drawn in `FeatureTranslation`, with Apple's download prompt through `SwiftUITranslationModelPreparer`. iOS differences: the wording says iPhone, not tablet; no download size; no Remove in Settings (a caption points to the iPhone's Settings, and the installed list is reread on return); Open in… is the system share sheet with the translated text. Not ticked: nothing is wired into the reader before line 45, and nothing ran on the phone.

## 7. App-level reader orchestration
- [ ] Before opening a downloaded remote book: EPUB and PDF pull server progress first (at most 2 s), because they restore only once; comics open at once and follow a pull that lands later. Streamed remote books sync before opening. `app/AppReaderCoordinator.kt`
- [ ] Completion: a reader requests completion → the Finished screen over the reader (rating saves on tap, note saves on close). "Read next" = the next unread book in the list it was opened from (if the list holds it), else in the series, opened with StartFromBeginning. The list context survives process death. `app/ReaderFinishedHost.kt`, `app/AppReaderCompletionOrder.kt`, `app/AppReaderNextItemResolver.kt`, `app/AppReaderListContextSaver.kt`
- 2026-12-12 (slice 36): the open (access decision, the 2 s pre-open pull, content preparation), close and completion
  ("Read next" from the list, else the series) are ported into `AppCore` with the composite and downloaded comic page
  sources. Not ticked: not wired until lines 38 and 46. (Slice 34 ported the book-end hold and the 1.5 s flush.)
- [ ] Book-end hold: progress at the end (finished, or ≥99.5%) of a book still open is not uploaded until the reader leaves, because turning back from the end is not finishing. The pending-progress flush is debounced 1.5 s. `app/ReaderBookEndHold.kt`, `app/AppPendingProgressFlushCoordinator.kt`
- [ ] Re-saving an identical page never re-stamps the timestamp or sync state. `comics/ComicsReaderSessionAdapter.kt`

## (a) Android-specific mechanisms that need a different approach on iOS
- Curl shader: AGSL `RuntimeShader`, API 33+ (`core/curl/PageCurlShader.kt`, `PageCurlSurface.kt`) → Metal shader / CIFilter, or UIPageViewController `.pageCurl`; the custom geometry and commit rules would need re-implementing.
- EPUB curl snapshots: software `View.draw` capture of the WebView (`captureForPageCurl`) → `WKWebView.takeSnapshot`. Readium Swift exposes different pagination callbacks (no `PaginationListener` pageIndex/totalPages).
- Readium is hosted as a Fragment, plus the restore-factory crash workaround (`epub/EpubNavigatorFragmentRestore.kt`); the WebView is forced to a hardware layer for glass on Android 15+ → not needed on iOS; the glass flag/blur needs a UIKit/SwiftUI material.
- Injected JavaScript (same-file links, blank second column, scrolled-to-end, column count, body padding) and the `--RS__` CSS override → port via Readium Swift's user scripts / `evaluateJavaScript`; check the same CSS variables.
- PDF: `PdfRenderer` and Bitmap buckets → PDFKit (`PDFView` or `PDFPage.thumbnail`/draw). Keep the single-page-with-tap-zones UX rather than PDFView's continuous scroll.
- Bitmap and LruCache sizing from `Runtime.maxMemory()`, `ComponentCallbacks2` trim levels → NSCache/ImageIO downsampling plus `didReceiveMemoryWarning`.
- junrar solid-RAR extraction and ZIP → Readium's ZIPFoundation 3.0.2 and Unrar.swift 0.5.4 over UnRAR 7.23, with the solid extraction cache kept (slice 25, 2026-12-10).
- `WindowInsetsControllerCompat` immersive mode → `prefersStatusBarHidden` / `prefersHomeIndicatorAutoHidden`.
- DataStore → UserDefaults; Room session store → SQLite/SwiftData; Android Keystore AES → Keychain.
- ML Kit translate has an iOS SDK, but the port uses Apple's Translation framework instead (decided 2026-12-08, slice 18); the share hand-off (ACTION_SEND text/plain) → UIActivityViewController. The custom ActionMode toolbar → `UIEditMenuInteraction` / Readium Swift's `editingActions`.
- Lifecycle ON_START/ON_STOP → scenePhase.

## (b) Non-obvious rules found only in tests or comments
- Never save positions produced by opening or settling: comics skip identical re-saves, EPUB requires a touch first, PDF requires `userNavigated`, and an EPUB that never showed doesn't flush. All to avoid overwriting newer progress from another device.
- A comic resume position saved with a different page than the synced progress is dropped. An explicit unread reset suppresses both the saved page and the resume position.
- Split wide pages (`splitWidePages`, Left/Right half segments) are stored and restored but never offered in the UI, and resume segments are sanitized to Full (test "legacy split resume segment is sanitized away"). Vestigial.
- A finished PDF reopens at page 1. EPUB's last page shows 100%; no earlier page rounds up to it.
- The EPUB book end is the last page of the last resource, not where Readium's last position starts.
- The comics terminal swipe ignores pinches (multi-pointer) and short drags.
- Panel rows that don't apply are disabled, not hidden, so panels keep their height.
- The footnote XML parser strips the DOCTYPE and hardens against XXE; an unsupported hardening switch is skipped.
- Readium's own opaque selection colour made Dusk and Black text unreadable (1.0:1); the custom fill keeps 5.4:1 or better on all five colours.
- Old values from before the steps were introduced snap to the nearest step; legacy theme and layout values do not imply an override.

## (c) Could not determine / not fully read
- Exact Kavita/Stump/Grimmory EPUB progress mappings (CFI vs readingOrderIndex) beyond the codec; the sync services were not read in depth.
- Internals of the comics curl composite cache and preview-strip loading states (e.g. how the strip auto-scrolls); `RemoteComicPageSource` streaming priority details.
- EPUB scroll-mode chapter line, fixed-layout EPUB behaviour beyond "no curl", and RTL heads: noted as "not seen" in UI_REDESIGN_PLAN.md and not verified in code here.
- Whether PDF supports pan or fling page turns while unzoomed (I found only taps, buttons, strip and slider).
- Accessibility (TalkBack) strings beyond the zoom actions, "Close note" and the pages-left description.
- The theme colour values of `ReaderPageColor` (they live in `core:ui-theme`, outside the listed modules; not read).
