# Phone walkthrough 2 (2026-12-13)

iPhone 16 Pro Max, iOS 27.2.1, Release build of `ios-port` at `13585089` (slices 66 to 72 in), with the user's own
data, as in walkthrough 1. Driven without the user by `ios/YabaiUITests`: walkthrough 1's `W6MeasureTests` (it now
leaves the readers through the labelled Back button and waits 15 s for the recording to attach) and the new
`W11PhoneWalk2Tests` (the checks walkthrough 1 could not do, and the items slices 66 to 72 left for the phone).
Measured with `xctrace` over the cable: App Launch, and Time Profiler attached to the running app. Screenshots are in
`phone-walkthrough-2/`; the traces stay outside the repo (`/tmp/yabai-walk2/`).

Net effect on the user's data:
- Reading progress is as before the walkthrough. Ninth House is on position 152 of `chapter10` at 0.3685, where it
  was 0.3691: the same page. The walk moved it to page 165, and `test08RestoreEpub` put it back (finding 2).
  Goodbye, Eri is on p. 78. Subway Art (PDF) has no progress row.
- The walk added 13 Journal reading sessions of about 20 s each, already synced to the servers: Ninth House,
  Goodbye, Eri and one for Subway Art. Walkthrough 1 left the same kind of rows (question 2).
- No setting was changed, and nothing was deleted, marked or signed out.

## Summary

- **The launch freeze is gone.**
  - First frame at 0.47 to 0.56 s, and the main thread is quiet from about 2.5 to 3.5 s: 0.8 to 0.9 s of work in
    all. Walkthrough 1: 22.1 s of work in the first 48 s, with a 14.1 s hang.
  - The library is fully drawn in the first screenshot, at 1.5 s; walkthrough 1 was black until 5 to 7 s.
- **The idle library is idle.** The Grimmory library left alone for 22 s used 1 ms of main thread; walkthrough 1
  used 2,839 ms in 8 s.
- **Most flows cost a half to a fifth of walkthrough 1's main thread.**
  - Lists: 0.9 s (4.2 s before).
  - Search: 2.0 s (3.5 s).
  - Filters: 1.8 s (2.9 s).
  - Journal: 0.5 s (2.1 s).
  - Comic idle: 0.09 s (1.5 s).
- **Still costly:**
  - Scrolling All books takes 30 to 32 % of the main thread (42 % before), mostly SwiftUI graph invalidation from
    scroll tracking.
  - A page turn costs 140 to 190 ms of main thread.
  - Hitches could not be recorded on this phone (see "What could not be checked").
- **The phone checks from slices 69 to 72 pass:**
  - The comic turns one page per tap in portrait (78 → 79) and two in landscape.
  - A left-edge swipe leaves both readers.
  - Rotating during a turn did not jump (1 try).
  - Three columns in All books, the Kavita grid and a series.
  - The book page carries its title when scrolled; Settings and Journal fade under the status bar.
  - Library reselect scrolls to the top.
  - The readers go idle after their panels close.
- **New problems:**
  - Major: the PDF reader is blank in portrait (finding 1).
  - Major: the EPUB's page number and saved place drift when turning back and forth (finding 2).
  - Minor: two close buttons in every reader sheet (finding 3).
  - Minor: the sort chip truncates to "Last…" (finding 4).
  - Minor: the EPUB's VoiceOver order puts the whole chapter before the bars (finding 5).
  - Minor: three speed leftovers (findings 6 to 8).

## Speed

"Main" is the main thread's Running time inside the flow's window, from Time Profiler. Flow windows come from the
tests' marks. They include XCUITest's own accessibility snapshots, which run on the app's main thread: about a fifth
of a busy window where the test queries the screen. So read the numbers as upper bounds, as in walkthrough 1.

| Flow | Walkthrough 1 | Walkthrough 2 | Main-thread frames now |
|---|---|---|---|
| Cold launch, restoring the open EPUB (App Launch) | First frame 0.64 s, black until 5–7 s; main saturated 2.3–21 s, 22.1 s in 48 s; 14.1 s Severe Hang | First frame 0.56 s; main quiet from about 3.5 s, 0.79 s in all | `EpubReaderScreenState.open` |
| Cold launch from the library (App Launch; a third run failed, see below) | – | First frame 0.47 s; main quiet from about 2.5 s, 0.88 s in all | – |
| Cold launch seen by XCUITest (`test01`) | Tab bar answered about 30 s after launch | Library fully drawn in the first shot, 1.5 s (`01-launch-library-at-1.5s.png`); tab bar answered at 7.3 s | – |
| `ready()` after launching into the open EPUB (W6) | – | 33.2 s, leaving the EPUB included; 4.8–5.1 s from the library | – |
| Idle library, Grimmory | 2,839 ms in 8 s (35 %) | 1 ms in 22 s (0 %), `test07` | – |
| Kavita library after switching to it or leaving the comic | – | 29–30 % for 4–7 s (finding 8) | Display-link-driven SwiftUI rendering with CPU text drawing (`ResolvedStyledText.TextLayoutManager.draw` 231 ms in 6.9 s); XCUITest snapshots 422 ms |
| All books, fast scroll (W6: 15 down, 15 up) | 42 % of 83.6 s | 30 %: 24.1 s in 79.4 s (the first 5.5 s not recorded) | `AG::Graph::UpdateStack::update`, `propagate_dirty`, `Subgraph::update` self time (finding 6) |
| Fast scroll after a 30 s idle (`test07`: 10 down, 10 up) | Not measured | 32 %: 18.2 s in 57.4 s | AttributeGraph self 7.2 s; ours: `LibraryMeasure.body` 240 ms, `LibraryPrefetchTask` 173 ms, `LibraryScrollTracking` 147 ms, `LibraryViewportTracker.report` → `LibraryScreenState.reportViewport` 143 ms, `coverImageUrlFor` 143 ms |
| Filters / Sort / Search ("house") | 2.9 / 0.6 / 3.5 s | 1.79 / 0.67 / 2.0 s (the recompute 86 ms) | – |
| Tab Lists | 4.2 s (`ListsScreenState.synchronize` 1.8 s) | 0.86 s | – |
| Tabs Journal / Settings / Library | 2.1 / 1.0 / 0.6 s | 0.49 / 0.52 / 0.50 s | – |
| EPUB open / idle 8 s / 6 turns / leave (W6) | 1.2 / 0.3 / 1.8 / 1.6 s | 0.79 / 0.17 / 1.84 / 1.01 s | Turns: `AppUiState.selectedItem.getter` 275 ms, `isReading.getter` 203 ms, `ReadableItem` copies, and the hidden library's `LibraryShelvesZoneState.contextActions` → `LibraryScreenState.canSelect` (finding 7) |
| EPUB, one turn (`test03`) | – | Tap 140–170 ms; swipe 40–50 ms | `AppUiState.selectedItem.getter` 51 ms, `ReadableItem` copy 24 ms, `isReading` 23 ms, `AppPendingProgressFlushCoordinator.collect` 21 ms |
| Comic open / idle 8 s / turns / leave (W6) | 1.8 / 1.5 / 2.0 / 1.0 s | 1.70 / 0.09 / 1.84 / 1.52 s | Open and leave: `Equatable` / `Dictionary ==` / `AppUiState ==` / `ReadableItem ==` |
| Comic, one turn (`test02`) | – | Tap 160–190 ms; swipe 80–95 ms; landscape tap 100–115 ms | `ComicSpreadPreviewItem.body` (the strip), `appTextStyle`, `AppFonts.face` |
| Comic leave by the edge swipe | – | 0.62 s main in 2 s; XCUITest saw the tab bar after 2.6 s | as above |
| Switch to Kavita / back to Grimmory | 2.7 / 3.6 s | 1.74 / 2.67 s | – |
| Background → foreground | 1.2–1.7 s (XCUITest) | main 0.82 s | – |
| PDF open / turn / landscape / idle 8 s / leave (`test04`, Subway Art, 106 pages) | Not checked | 0.65 s (XCUITest 4.7 s) / 68 ms / 58 ms in 6 s / 11 ms / 0.25 s (XCUITest 3.2 s) | – |
| Reader right after a panel closes | About 20 s busy in the explore runs (walkthrough 1, finding 6) | Comic 118 ms in the second after Reading settings closed; EPUB 164 ms in the 1.2 s after Contents closed, then quiet. XCUITest never waited | – |
| Settings › Kavita | Not checked | Shown in about 2.1 s plus the test's 2 s | – |

## Checks from the plan

| Check | Result | Evidence |
|---|---|---|
| Launch screen on the phone | Not seen: the first screenshot after `activate()` is at 1.5 s and already shows the library. The launch screen, if any, lasts under that | `w11-launch-*` (not committed) |
| App icon on the phone | Not checked: the app is not on the first home page, and the test does not browse the user's home screen (question 3) | – |
| Three columns: All books, the Kavita grid, a series | Pass: card x 16 / 157 / 299, 125 pt wide; the one-issue series card is 125 pt too | `03-all-books-three-columns.png`, `07-kavita-series-three-columns.png` |
| The book page title when scrolled | Pass: the header shows "Ninth House" once the hero title has scrolled out | `04-book-page-scrolled-title.png` |
| The fade under the status bar | Pass in Settings and Journal | `05-settings-scroll-edge.png` |
| The status bar under sheets | It shows under the reader sheets and Filters, and hides with the reader's bars | `06-filters-sheet-status-bar.png`, `09-comic-settings-two-closes.png`, `11-comic-after-rotate-during-turn.png` |
| First launch and its 70 s idle | See "First launch" below | – |
| VoiceOver order over the reader bars | From the accessibility tree, not VoiceOver itself. Comic: Back, title, Settings, "Volume 1", the page strip, Pages, the slider. EPUB: about 200 text elements of the whole chapter, then Back, Settings, Contents, the slider (finding 5) | `tree-w11-*-bars.txt` (not committed) |
| The edge swipe against page swipes | Pass: a swipe from inside the page turns it (comic from 75 % and 25 %, EPUB from 75 % and 12 %); a swipe from the left edge leaves the book in both readers | `test02`, `test03` marks |
| Library tab reselect scrolls to the top | Pass: Continue is hittable again 2.9 s after the tap, XCUITest's waits included | `test05` mark |
| The rare rotate-during-curl bug | Not reproduced in 1 try: a right tap at 78–79 in landscape, then portrait at once, landed on p. 78 (the turn was dropped, no jump) | `11-comic-after-rotate-during-turn.png` |
| Comic turn from p. 78 | Pass: one tap 78 → 79, back to 78; landscape shows 78–79 and turns to 80–81 | `10-comic-landscape-spread.png` |
| Landscape | Both readers lay out; the PDF renders only in landscape (finding 1) | `10`, `13`, `15` |
| A PDF left on its page | Subway Art opened on p. 1 and left on p. 1 (it never turned, finding 1) | `14`, `15` |
| A CBR | Not checked: there is no CBR on the phone or the Mac (question 1) | – |
| The Kavita settings page | Opens: server, sync, cached covers, reading defaults per library, no layout problems | `08-settings-kavita.png` |
| Hitches after the first minute | No hitch recording (below). Time Profiler: the scroll after a 30 s idle costs 32 % of main, against 30 % in the first minute; no sign of growth | `test07` |

### First launch

First launch cannot run on the phone without wiping the app's data, so it ran on a new simulator device made for
this check: an iPhone 17 on iOS 27.2, Release, no server. It was deleted afterwards; the shared simulators were not
touched.
- First launch after install:
  - "Where are your books?" was drawn by 11 s (`16-sim-first-launch-at-85s.png` shows the same screen at 85 s).
  - The app process had used 2.2 s of CPU by 11 s, then 0.1 to 0.5 % until 60 s.
  - About 1 s of CPU between 60 and 80 s, then 0 % from 85 s to 116 s.
- Second first launch on the same device, under Time Profiler for 95 s: 1.0 s of main thread in the first 5 s and
  nothing after.
- So the app does not stay busy on first launch. A one-off burst at about a minute after the first install is not
  traced.
- XCUITest's 70 s idle wait from slice 72 was not re-measured: there is no first-launch UI test, and building the
  tests for the simulator was left out. If it comes back, its cause is outside the app's CPU, for example an
  animation that the render server runs.

### What could not be checked, and why

- **Animation Hitches.**
  - The template cannot record this app on this phone.
  - Attached to the running app (`--attach yabai`), xctrace hit an assertion when saving
    (`DTKTraceTapMessageHandler.m:76`) and left a 52 KB trace with no data. This happened both when the app exited
    first and when the 200 s limit was reached.
  - Launched from xctrace, the recording disconnects as soon as `xcodebuild` connects for the UI test.
  - Each failed attempt also left 6 to 9 GB of Instruments temp files in `$TMPDIR`, and one filled the disk. They
    were removed.
  - Time Profiler attached cleanly every time.
  - For hitches, use `XCTOSSignpostMetric.scrollingAndDecelerationMetric` on the simulator (slice 68's method) or
    Instruments by hand.
- **A CBR.** None is available (question 1).
- **The icon.** It sits on a later home page (question 3).
- **Two of the three App Launch runs.** After about two hours on the cable, xctrace's own launch waited "for the
  device to boot" and timed out twice; the UI tests still ran. Two launch traces (one into the open EPUB, one into
  the library) and the screenshot launch are what there is.

## Findings

Severity and fix size as in walkthrough 1.

1. **The PDF reader shows a blank page in portrait, and taps neither turn nor toggle the bars** — major, phone.
   - Steps: Search "Subway Art" (Grimmory, 106 pages), open it in portrait.
   - Should: show page 1, turn with the side zones, and hide and show the bars with a centre tap, as the other
     readers do.
   - Does:
     - The page area is empty, while the page strip's thumbnails draw.
     - The tree has the page image (`PDF page 1`, 440×860, "100% zoom").
     - Side taps leave the slider on "Page 1 of 106".
     - Centre taps leave the bars up.
     - In landscape the page renders at once, with the bars over it.
   - Evidence: `14-pdf-portrait-blank.png`, `15-pdf-landscape.png`, the `test04` marks.
   - Not traced. Main-thread time is tiny (68 ms per tap), so nothing is stuck on it. Suspects:
     - the page view's frame or zoom in portrait;
     - the `PDFView` taking the taps before the reader's tap zones.
   - Size: small to medium.
2. **EPUB: the page number jumps when turning, and turning back does not return to the same place** — major, phone.
   - Steps: Ninth House, portrait, around `chapter10` (positions 149 to 165).
   - Should: one tap or swipe turns one screen, and the opposite turn comes back to the same page and the same saved
     place.
   - Does:
     - A swipe forward went from p. 157 to 166, and the swipe back to 165.
     - Single taps went 165 → 148, 148 → 149, 149 → 166, 166 → 165.
     - Back in portrait after landscape, the book showed 158 where it had been 157.
     - Reopening the book showed p. 160 when 165 was saved.
     - W6's three taps forward and three back, 1 s apart, run three times, moved the saved place from 152 to 157.
   - `test08RestoreEpub` put it back by tapping the slider's track at the saved percent.
   - Evidence: the `test03` and `test08` marks; the DB copies before, during and after (`page` and the CFI's
     `position` in `reading_progress`).
   - Not traced. It looks like the page label, and the saved locator taken from it, follow Readium's position at
     the chapter's edges rather than the screen shown. Also check whether quick taps queue onto a running turn.
   - Size: medium.
3. **Every reader sheet has two close buttons** — minor, phone.
   - Steps: open the comic's Reading settings, the EPUB's Reading settings or its Contents.
   - Should: one ✕ in the panel header (`AppPanelHeader`, as in Filters).
   - Does: a ✕ on a row of its own under the grabber, and another in the "Reading settings" or "Contents" header.
   - Evidence: `09-comic-settings-two-closes.png`, `12-epub-contents-two-closes.png`.
   - Likely: `AppFloatingPanel` (`YabaiUI/AppFloatingPanel.swift:112`) always draws an `AppPanelHeader` with a close
     button, even with no title, and the reader panels draw their own header inside the content.
   - Size: small.
4. **The sort chip truncates to "Last…" once the count appears** — minor, phone.
   - Steps: the Grimmory library home, sorted by Last read.
   - Should: show the whole label, as it does before the count "2,190" loads.
   - Does: "All books 2,190 · Filters · Last…".
   - Evidence: `02-all-books-header-last-chip.png`; the 1.5 s shot still shows "Last read".
   - Check what the design system says when the row is too narrow: an icon-only chip, a shorter label, or a smaller
     count.
   - Size: small.
5. **EPUB: VoiceOver reaches the bars only after the whole chapter** — minor, phone, from the accessibility tree.
   - Should: Back, title, settings, then the page; or the page and then the bars, but only the visible page.
   - Does: the tree lists about 200 text elements of the chapter first, most of them off screen (y down to
     −17,736), then Back, Settings, Contents and the slider.
   - Also:
     - The comic reads its subtitle after Settings (Back, title, Settings, "Volume 1").
     - The settings button is "Reading settings" in the comic and "Reader preferences" in the EPUB.
   - Evidence: `tree-w11-epub-bars.txt` and `tree-w11-comic-bars.txt` in the `test03` and `test02` results.
   - A check with VoiceOver itself is for the user (question 4).
   - Size: small.
6. **Scrolling All books still keeps the main thread about 30 % busy** — minor, phone.
   - Walkthrough 1: 42 %. Now 30 % in the first minute and 32 % after a 30 s idle.
   - The time is mostly AttributeGraph self time (`UpdateStack::update` 3.2 s, `propagate_dirty` 2.9 s,
     `Subgraph::update` 1.2 s in 57 s). So scroll-driven state still dirties a large part of the view graph.
   - Ours on top: `LibraryScrollTracking`, `LibraryViewportTracker.report` → `LibraryScreenState.reportViewport`,
     `LibraryMeasure.body`, `LibraryPrefetchTask`, `coverImageUrlFor` and the cover cache lookups.
   - Hitches: not measurable here (above).
   - Fix: find what each viewport report invalidates (the SwiftUI instrument on the simulator) and keep it out of
     the grid's inputs.
   - Size: medium.
7. **A page turn still re-reads the library behind the reader** — minor, phone.
   - About 150 ms of main thread per tap turn, about the same as walkthrough 1's 150 ms. The cost moved, though:
     the pending-progress collect is down to 21 ms.
   - Now: `AppUiState.selectedItem.getter` (about 50 ms a turn, copying a `ReadableItem`), `isReading.getter`, and
     the hidden library's shelves (`LibraryShelvesZoneState.contextActions` → `LibraryScreenState.canSelect` →
     `selectableItems`) re-evaluating behind the reader.
   - Fix: keep the reader's updates from invalidating the library screen while a reader is open; make
     `selectedItem` cheap.
   - Size: small to medium.
8. **The Kavita library's title marquee draws text on the CPU every frame** — minor, phone, suspected.
   - After switching to Kavita, and after leaving the comic, the library spends 29 to 30 % of the main thread for
     4 to 7 s.
   - Apart from XCUITest's snapshots (about a fifth), the time is display-link-driven SwiftUI rendering with
     `ResolvedStyledText.TextLayoutManager.draw` (231 ms in 6.9 s) and CoreGraphics glyph masks.
   - The Kavita shelves have many truncated titles. The Grimmory library left alone is at 0, so the passes end.
   - Fix: move the title as a layer (offset of a pre-rendered text) instead of redrawing it each frame. Check with
     the simulator's seeded library first.
   - Size: small.

Not findings:
- Filters counts 9 in progress and the shelf 8: one of the nine is at 0.3 %, and just-started books stay off the
  shelf by the 2026-12-13 decision.
- The book page's "More in" and "Similar" rows still showed letter placeholders 1 s after the scroll. That is too
  early to call.

## Questions

1. **CBR.** There is no CBR in the Kavita libraries on the phone or on the Mac, and making one needs a RAR tool that
   this session may not install. Do you have a CBR you could put on the phone (Kavita or Files)? Or should the CBR
   check be dropped, given that the RAR reader has its own tests?
2. **Journal sessions from the walks.** Each walk run that opens a book adds a reading session of about 20 s, and
   they sync to the servers. Walkthroughs 1 and 2 left about 30 for Ninth House and Goodbye, Eri, plus one for
   Subway Art. Should future walks avoid them (a test-only switch that pauses journaling), or is that fine? And do
   you want today's removed by hand on the servers?
3. **The icon.** Is the app on a home page or in a folder you can look at? A glance at its sharpness is enough.
4. **VoiceOver.** Could you try VoiceOver in an EPUB once: does it read the whole chapter before reaching Back
   (finding 5)?
5. **The PDF reader (finding 1).** Do you read PDFs on the phone, or mostly on the tablet? It decides whether line 74
   puts the PDF first.
