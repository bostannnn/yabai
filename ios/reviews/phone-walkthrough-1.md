# Phone walkthrough 1 (2026-12-12)

iPhone 16 Pro Max, iOS 27.2.1, Release build of `ios-port` at `d7921790` (slice 65 in), with the user's own data:
Kavita 17,403 CBZ in four libraries, Grimmory 2,150 EPUB and 40 PDF, 19,593 items in all, 442 reading-progress rows.

The walkthrough was driven without the user by a UI test target added for it (`ios/YabaiUITests`, scheme
`YabaiUITests`; the app target's code is unchanged). It was measured with `xctrace` (App Launch, Time Profiler,
Animation Hitches) over the cable. Each finding says where it was seen: **phone** (the user's data) or
**simulator** (iPhone 18 Pro Max simulator, Release, no server, used for first launch only). Screenshots are in
`phone-walkthrough-1/`; the traces stay outside the repo (`/tmp/yabai-walk/`).

Net effect on the user's data: none, apart from the two books opened. Ninth House (EPUB) ends on p. 151 of 408 and
Goodbye, Eri (comic) on p. 78 of 202, where they started, but both now show "last read today". No setting was
changed, nothing was deleted, marked or signed out.

## Summary

- **The app is frozen for about 19 s after every cold launch** with a library this size. The main thread runs
  flat out from 2.3 s to about 21 s. Of that, 14 to 16 s is `LibrarySourceIndex.build`, which is quadratic: each
  append to a per-source array copies the whole array through `ModelOrderedMap`'s get/set subscript. The Hangs
  instrument logs one 14.1 s Severe Hang, then 2.8 s and 1.6 s more. The screen is also black until about 5 to 7 s,
  because there is no launch screen. This is the one blocker.
- After that, it works but keeps the main thread busier than it should:
  - The shelf title marquee keeps the idle library about 35 % busy, and it keeps running behind other tabs.
  - Scrolling All books re-evaluates the library screen on scroll frames: 42 % of the main thread, a 250 ms hitch,
    and a 2.1 s stall in the first 4 s.
  - Every keystroke in Search recomputes the whole library state.
  - Opening Lists costs 1.8 s in `ListsScreenState.synchronize`.
  - Each page turn costs about 150 ms collecting pending progress.
  - Readers open in about 3.2 s, leave in 2 to 3 s, and come back from the background in about 1.2 s.
- **Logic:** in portrait, the comic reader turns two pages per tap while showing one, and its page strip pairs
  pages. In the EPUB, a swipe from the left edge turns back instead of leaving the book.
- **Design drift:**
  - All books starts at Large (2 columns), not Small (3), and a series page uses 2 columns, not 3.
  - Search is a fifth tab inside the bar, not the separate round button.
  - The status bar stays while reading.
  - There is no app icon.
- Most screens match the design system: Filters, Sort and view, Downloads, the source and ••• menus, the cover's
  context menu, the book page, the Kavita home, Lists, Journal (month, year, a day's sheet), Settings and its pages,
  both readers' panels, and first launch on the simulator.

## Speed

Two passes over the same flows (`W6MeasureTests`). The Animation Hitches recording (`m-hitches2`) lost its data
stream at 61.7 s, so its hitches cover only launch, the idle library and the first 4 s of the grid scroll. The Time
Profiler recording (`m-tp`) covers the whole run. "Main" is the main thread's Running time inside the flow's window.
Flow times are XCUITest times: they include its own wait for the app to go idle and the test's fixed sleeps, so
read them as upper bounds.

| Flow | What was measured | Numbers | Culprit frames (main thread) |
|---|---|---|---|
| Cold launch (3 runs) | First frame; main-thread busy; hangs | First frame about 0.64 s, but black until 5–7 s (`01-launch-black-t4s.png`, `02-library-home-t7s.png`). Main thread saturated from 2.3 s to about 21 s: 22.1 s of Running in the first 48 s. Hangs: 14.1 s Severe, then 2.8 s, 1.6 s, 0.3 s. One hitch of 14,085 ms. XCUITest could query the tab bar about 30 s after launch. | `AppCatalogStateCoordinator.observeCatalog` (16.7 s incl.) → `AppLibraryStateRecomputeCoordinator.updateState` → `LibraryDerivedStateComputer.computeQuick` (14.9 s) → `Caches.sourceIndexFor` → `LibrarySourceIndex.build` (13.8–16.0 s); inside it `_ArrayBuffer._consumeAndCreateNew` 7.0 s and `ModelOrderedMap.subscript.setter` 6.4 s. Also `ReadableItem ==` 3.4 s, `AppUiState ==` 1.2 s, `RemoteItemScopeIds.of` 1.0 s, `makeState` 1.0 s, `buildContextualLibraryFilterFacets` 0.9 s. Off the main thread: `AppStateHydrator.hydrate` about 1.4 s, `ReadableItemEntity.toDomainOrNull` 1.2 s. |
| Idle library (`m-tp`, 8 s) | Main busy | 2,839 ms (35 %). In `m-hitches2` the same window was 51 ms: it depends on whether a shelf title is scrolling | `LibraryCoverActionCard.body` 389 ms, `appMeasuredTextLines` 331 ms, `LibraryCardMarqueeState.run` (finding 13) |
| All books, fast scroll: 15 swipes down, 15 up | Main busy; hitches (first 3.7 s) | 83.6 s flow, main 34.8 s (42 %). Hitches in the first 3.7 s: 34, 546 ms in all, worst 250 ms ("expensive render, 57 offscreen passes"); one 2.1 s Severe Hang, 0.4 s Microhang | Mostly SwiftUI graph updates (`AG::Graph::UpdateStack::update` 2.9 s self, `propagate_dirty` 2.0 s). Our frames: `LibraryScreen.grid(columns:)` 2.7 s incl., `LibraryScreenState.availableSortModes` 0.8 s, `libraryIntegerLabel` 0.4 s, `ReadableItem` copy/destroy 0.8 s, `BookMetadata ==` 0.4 s (finding 18) |
| Filters open → close | Flow; main | 9.5 s incl. 3 s of sleeps; main 2.9 s | `LibraryFilterSheetState.updateTagContext`, `LibraryFilterSheet.body`; the marquee keeps running underneath |
| Sort and view open → close | Flow; main | 6.3 s incl. 2 s; main 0.6 s | – |
| Search: open, type "house", close | Flow; main | 12.8 s incl. 3 s; main 3.5 s | `AppViewModel.onLibrarySearchQueryChanged` → full `AppLibraryStateRecomputeCoordinator.updateState` 1.8 s for 5 keystrokes (finding 19) |
| Tab Lists | Flow; main | 7.6 s incl. 2 s; main 4.2 s | `ListHosts.update` → `ListsScreenState.synchronize` 1.8 s (finding 20) |
| Tabs Journal / Settings / Library | Flow; main | 5.0 / 5.0 / 4.7 s incl. 2 s; main 2.1 / 1.0 / 0.6 s | The Library tab's marquee (`LibraryCoverActionCard.body`) runs behind the Journal and Settings tabs |
| EPUB open (Continue on the reading card) | Flow; main | 3.2 s; main 1.2 s | `AppLibraryProgressRefreshCoordinator.refresh`, `AppOwnerSync.refreshAvailability` |
| EPUB idle, 8 s | Main | 0.3 s | – |
| EPUB page turns (3 forward, 3 back) | Main | 1.8 s over 6 turns | `PendingProgressObserver` → `AppPendingProgressFlushCoordinator.collect` 0.9 s, inside it `ModelStringMap.init(_:uniquingKeysWith:)` 0.7 s: about 150 ms of main thread per turn (finding 21) |
| EPUB leave (Back arrow) | Flow; main | 2.9 s; main 1.6 s. About 20 s in the explore runs, after its panels had been opened (finding 6) | `AppLibraryProgressRefreshCoordinator.refresh` → `updateState` 0.7 s, mostly `ReadableItem ==` |
| Comic open / idle 8 s / 4 turns / leave | Flow; main | 5.1 s / 8 s / 6.7 s / 1.9 s; main 1.8 / 1.5 / 2.0 / 1.0 s | Turns: the same `AppPendingProgressFlushCoordinator.collect` (0.5 s). Idle: `ReadableItem ==`, `Array ==` |
| Switch source to Kavita / back to Grimmory | Flow; main | 8.0 / 8.6 s; main 2.7 / 3.6 s | The marquee; `AppFonts.face(size:weight:)` 0.2 s |
| Book page (long-press a cover › Book page) | XCUITest, tap → shown | 4.4 s incl. 2 s sleep | – |
| Settings pages (Theme, Grimmory, Reading progress sync, Filter chips, Tags, Source order, Translation) | XCUITest, tap → shown | 3.8–4.4 s each, incl. 2 s sleep | – |
| Background → foreground | XCUITest, until tab bar | 1.2 s (1.7 s in the measured run, after 8 s on the home screen) | – |

## Findings

Severity: **blocker** (unusable or loses data), **major** (wrong behaviour or a clear design break), **minor**.
Fix size: **small** (an afternoon) or **medium** (a slice or part of one).

1. **Cold launch freezes the app for about 19 s** — blocker, phone.
   - Steps: launch with the user's library (19,593 items).
   - Should: be usable within about a second of the first frame. The Android app builds this off the main thread.
   - Does: the main thread is saturated from 2.3 s to about 21 s; taps don't respond.
   - Evidence: three recordings (App Launch, Time Profiler, Animation Hitches); see the Speed table.
   - Cause (confirmed by profile):
     - `LibrarySourceIndex.build(libraries:items:)` (`FeatureLibrary/LibrarySourceIndex.swift:48`) does
       `raw[item.sourceType, default: []].append(item)`.
     - `ModelOrderedMap` (`CoreModel/ModelStringCollections.swift`) has only a get/set subscript, no `_modify`, so
       every append copies the array: quadratic over 17,403 Kavita items.
     - It runs on the main thread because `AppCatalogStateCoordinator.observeCatalog`
       (`AppCore/AppCatalogStateCoordinator.swift:89-110`) applies the merge inside `MainActor.run`.
   - Fix:
     - Build the per-source arrays in a plain `Dictionary` and wrap the result once, or add a `_modify` accessor.
       That alone should cut the 14 s to milliseconds.
     - Second step: move `computeQuick` off the main actor.
     - Also worth a look: the `ReadableItem ==` and `AppUiState ==` comparisons (4.6 s together).
   - Size: small for the index, medium for moving the recompute.
2. **No launch screen: black for 2 to 5 s** — major, phone.
   - Should: show the launch splash (`AppLaunchSplash` in the design system).
   - Does: the home screen, then a black screen from about 2 s, the library from about 7 s.
   - Evidence: `01-launch-black-t4s.png`, `02-library-home-t7s.png`.
   - Likely: the app target sets `INFOPLIST_KEY_UILaunchScreen_Generation = YES` with no `UILaunchScreen` content
     (`ios/Yabai.xcodeproj/project.pbxproj:263,290`).
   - Size: small.
3. **Comic reader turns two pages per tap in portrait while showing one** — major, phone.
   - Steps: Goodbye, Eri at p. 78, portrait, Auto spread; tap the right zone.
   - Should: show p. 79 (`layout.md`, The iPhone: "Auto is one page in portrait").
   - Does: goes to p. 80. The page strip shows pairs (74–75, 76–77, 78–79…) and highlights "80–81".
   - Evidence: `09-comic-p78-strip-pairs.png`, `10-comic-one-tap-to-p80.png`.
   - Cause:
     - Strip, confirmed: `FeatureReaderComics/ComicPagePreviewStrip+Views.swift:52` calls
       `shouldUseDoublePageSpreads` with the strip's own size (about 440×90). Width > height, so Auto means two pages
       (`ComicsReaderSpreadLayout.swift:101-110`). The reader entry passes the full screen size
       (`ComicsReaderEntry+Views.swift:52`).
     - The turn: suspected to come from the same pairing reaching the page-turn index; not traced.
   - Size: small.
4. **EPUB: a swipe from the left edge turns back instead of leaving the book** — major, phone.
   - Should: leave the book ("A swipe that starts at the screen's left edge leaves the book", `layout.md`).
   - Does: turns to the previous page; this moved the book from p. 151 to p. 150 twice during the walkthrough (both
     restored).
   - Evidence: `13-epub-left-edge-swipe.png` and the W5 restore runs.
   - Likely: the EPUB page's own pan or tap zone takes the edge before `AppScreenHost`'s edge swipe (`YabaiUI/AppScreenHost.swift`).
   - The comic reader was not tried with an edge swipe.
   - Size: small to medium.
5. **All books starts at Large (2 columns)** — major, phone.
   - Should: start at Small, three columns, on the iPhone (`layout.md`, Covers).
   - Does: Sort and view shows "Cover size Large"; the grid has two columns.
   - Evidence: `03-library-home.png`, `04-sort-cover-size-large.png`.
   - Cause: `defaultLibraryGridCellSizeDp = 176` (Large, the Android default) in
     `FeatureLibrary/LibraryGridConfiguration.swift:76`, used by `AppCore/AppUiState.swift:101`.
     `LibraryScreenState` starts at Small, but the app state overrides it.
   - Unless the user set Large (question 1).
   - Size: small.
6. **Readers stay busy after their panels are opened** — minor, phone, suspected.
   - Steps: in the explore runs (bars toggled, settings and dock panels opened), XCUITest waited about 20 s for
     the app to go idle before each next step.
   - Leaving then took about 20 s until the tab bar answered.
   - In the measured run (panels not opened) the reader went idle within 1 to 2 s, and leaving took 1.7 to 2.9 s.
   - So something in a panel keeps animating or re-rendering after it closes. Suspects: the dock's page strip, the
     slider.
   - Not traced (the recording had stopped by then).
   - Size: unknown.
7. **Series page shows issues in two columns** — minor, phone.
   - Should: three columns (`layout.md`).
   - Does: two, at the Large cover size.
   - Evidence: `08-series-two-columns.png`.
   - Probably the same default as finding 5: the series grid follows the library's cover size.
   - Size: small.
8. **Search is a fifth tab inside the bar** — minor, phone.
   - Should: the system's separate round search button beside the tab bar (`layout.md`, Navigation).
   - Does: Search sits as a fifth item inside the bar (`03-library-home.png`). It opens the app's own full-screen
     panel with the field at the bottom, and the tab bar hides while it is open (`06-search-panel.png`).
   - `YabaiUI/AppTabBar.swift:39` already uses `Tab(value: .search, role: .search)`, so the system should split it
     out. Why it doesn't on iOS 27.2 is not known (the custom template icons are suspected).
   - The search results looked right (`07-search-results.png`).
   - Size: small to medium.
9. **The status bar stays visible while reading** — minor, phone.
   - Should: hide while reading and return with the bars (`layout.md`, The readers).
   - Does: the EPUB with its bars hidden still shows the clock and battery (`12-epub-no-bars-status-bar.png`).
   - Cause: `FeatureReaderCore/ReaderHost+Views.swift:150` hides it only when `isImmersive`, which follows the
     reader's chrome setting (Android's immersive option) rather than the iPhone rule.
   - Size: small.
10. **Reader bars are invisible to accessibility** — minor, phone.
    - Back, settings (Aa), contents and the page slider have no accessibility elements; only
      `epub-reader-viewport` and a Toolbar show in the tree.
    - VoiceOver users can't leave a book, and UI tests must tap by coordinates.
    - Likely the reader's glass bars in `FeatureReaderCore` (the top and bottom bar views).
    - Size: small.
11. **No app icon** — minor, phone. The home screen shows the blank placeholder icon. Size: small (an asset).
12. **Shelf covers are taller than their frames** — minor, phone, suspected from the accessibility tree.
    - Shelf images report 96×171 inside a 96×144 button, so covers are cropped at the top.
    - Not visible as a defect in the screenshots at normal size.
    - Size: small.
13. **The shelf title marquee keeps the main thread about 35 % busy, even behind other tabs** — major (battery), phone.
    - `LibraryCardMarqueeState` (`FeatureLibrary/LibraryCoverActionCard.swift:6-35`) ticks every 16 ms through an
      `@Observable` value.
    - Each tick re-runs the card body and `appMeasuredTextLines` (`YabaiUI/AppTextMeasurement.swift`).
    - Measured:
      - 2.8 s of main thread in 8 s of idle library (`m-tp`); 26 % right after launch (launch run 2).
      - Its frames keep showing while the Journal, Settings and Filters screens are in front.
      - In one run (`m-hitches2`) the idle library was quiet, so it depends on whether a shelf title is long enough
        to scroll.
    - Should: animate with a render-side animation (an offset driven by `TimelineView` or a repeating animation),
      measure the text once, and pause when the tab or the card is not visible.
    - Size: small.
14. **Tapping the selected Library tab doesn't scroll to the top** — minor, phone, suspected. A tap on Library
    after a long scroll left the grid where it was; iOS apps usually scroll to the top on a reselect (the Android
    behaviour was not checked). Size: small.
15. **Simulator first launch: each server row is four accessibility elements** — minor, simulator.
    - Icon, title, subtitle and chevron are separate buttons instead of one row.
    - The first tap on Kavita did not open its Connect page within 2 s (suspected; Grimmory's opened at once).
    - XCUITest also waited about 70 s for this screen to go idle, which suggests an endless animation.
    - Evidence: `21-sim-first-launch.png`.
    - Size: small.

16. **Scrolled content shows under the status bar** — minor, phone.
    - Steps: scroll Settings (or Journal) down.
    - Should: the top edge blurs or fades under the status bar, as the system's scroll-edge effect does on other
      top-level screens.
    - Does: section headings and calendar cells show plainly behind the clock and the battery.
    - Evidence: `32-settings-under-status-bar.png`.
    - Likely: the top-level screens in `AppScreenHost` (`YabaiUI`) don't apply a scroll-edge effect.
    - Size: small.
17. **The scrolled book page leaves an empty grey band at its top** — minor, phone, suspected.
    - Steps: open the book page and scroll down.
    - Does: the header's glass area stays as an empty band under the handle, with only the Close button.
    - Evidence: `26-book-page-scrolled-empty-band.png`, beside `25-book-page.png`.
    - Should: per the sheet rule (`AppPanelHeader` under the handle), probably carry the book's title once the
      cover block has scrolled away. Check the book page's guideline.
    - Size: small.

18. **Scrolling All books re-evaluates the library screen** — major, phone.
    - Steps: fast swipes on the All books grid.
    - Does: the main thread runs 42 % of the scroll (34.8 s in 83.6 s), mostly SwiftUI graph updates
      (`AG::Graph::UpdateStack::update`, `propagate_dirty`). Hitches: a 250 ms frame ("expensive render, 57 offscreen
      passes") and a 2.1 s Severe Hang in the first 4 s.
    - Our frames inside it: `LibraryScreen.body` → `scrollContent` → `grid(columns:)` (2.7 s),
      `LibraryScreenState.availableSortModes` (0.8 s), `libraryIntegerLabel` (0.4 s, the count re-formatted),
      `ReadableItem` copies (0.8 s), `BookMetadata ==` (0.4 s), `LibraryFilterRow.init`.
    - Suspected: state the scroll changes (position, the scroll-to-top button, the minimising tab bar) is read high
      in `LibraryScreen`, so the whole screen re-runs. The sort modes and labels are recomputed in `body`, not cached.
    - Size: medium.
19. **Every keystroke in Search recomputes the whole library state** — minor, phone.
    - `AppViewModel.onLibrarySearchQueryChanged` → `AppLibraryStateRecomputeCoordinator.updateState`: 1.8 s of main
      thread to type "house" (about 360 ms a key).
    - Should: debounce, or filter only the search results off the main thread.
    - Size: small.
20. **Opening the Lists tab costs 1.8 s on the main thread** — minor, phone.
    - `PhoneFrame.update` → `ListHosts.update` → `ListsScreenState.synchronize` (1.8 s); 4.2 s of main thread in
      the switch.
    - Suspected to rebuild every list's books from the full catalog each time.
    - Size: small to medium.
21. **Each page turn costs about 150 ms of main thread** — minor, phone.
    - `PendingProgressObserver.run` → `AppPendingProgressFlushCoordinator.collect` → `ModelStringMap.init(_:uniquingKeysWith:)`:
      0.9 s over six EPUB turns, 0.5 s over four comic turns.
    - The map seems to be rebuilt from the whole catalog on every progress change.
    - Should: build it once, or do the work off the main thread.
    - Size: small.

Looked right:
- Library home: reading card, shelves, "All books 2,190" (`03-library-home.png`).
- Filters, a full-height sheet with "Show 2190 books" (`05-filters.png`; Android has no thousands separator
  there either).
- Sort and view, half height.
- Downloads, empty state (`19-downloads.png`).
- The source menu (Kavita, Grimmory, Local) and the ••• menu (Import a file, Refresh library, Select).
- The Kavita home, and the series page with its title moving into the bar on scroll.
- Both readers' bars, settings panels and docks (`11`, `14`, `15`); the EPUB's strips ("10. Last Fall",
  "151 / 408", "22 left").
- Lists (`18-lists.png`), Journal with real data (`16-journal.png`), Settings (`17-settings.png`).
- The cover's context menu (Book page, Download, Add to list, Mark finished, Select; `24-cover-context-menu.png`).
- The book page as a full-height sheet: cover block, Mark finished / Download / Add to list, About, tags, details,
  "In your lists", and Continue pinned to the bottom (`25-book-page.png`).
- Journal Year (`27-journal-year.png`) and a day's half-height sheet (`28-journal-day-sheet.png`).
- Settings pages:
  - Theme (`29-settings-theme.png`) and Translation (`30-settings-translation.png`: Into English, DeepL or This
    iPhone, the language list).
  - Filter chips per source (`31-settings-filter-chips.png`), Tags, Source order.
  - Reading progress sync ("Everything is uploaded").
  - The Grimmory server page (Edit, Sync now, Preload covers). Its screenshot isn't in the repo because it shows
    the server addresses.
- Background and foreground.
- On the simulator: first launch, Connect Grimmory and the empty library (`21`–`23`).

## What could not be checked

- **The Kavita settings page**: the test didn't find its row on that pass. Grimmory's page, which it mirrors, was
  checked. Also not opened: Open-source licenses.
- **Hitches after the first minute.** The Animation Hitches recording lost its data stream after 61.7 s (every
  table stops there; xctrace also crashed once when stopped with Ctrl-C). The Time Profiler pass covers main-thread
  time for every flow, but frame hitches are counted only for launch and the start of the grid scroll.
- **PDF** (none in progress on the phone, 40 on Grimmory; not opened to keep the user's data as it was), **CBR**
  (none on the phone), **local import** (needs a file).
- **Connecting a server, signing out, marking read or unread, deleting, editing lists**: they change the user's
  data or need credentials.
- **Landscape**, **the comic edge swipe**, **text selection and translation in the EPUB**, **Add to list**.
- **Feel**: hitches were counted, not felt. Scrolling under XCUITest is not a person's thumb.

## Questions for you

1. Did you set All books to Large (2 columns) yourself, or has it always been like that? If it was never changed,
   it's finding 5.
2. After a cold start, does the library feel frozen for about 20 seconds, or do you open the app mostly from the
   background?
3. Reading a comic in portrait, does one tap skip a page for you (78 → 80)?
4. In a book, should a swipe from the very left edge always leave it, even if you only wanted to turn back? The
   design says yes; today it turns back.
5. Is Search as a fifth tab acceptable to you, or do you want the system's separate round button as designed?
6. Shelf "In progress 8" vs Filters "In progress 9": the ninth is the book in the reading card. Is that what you
   expect, or should the shelf count include it?
7. The reader's immersive option: should the status bar hide while reading on the iPhone regardless of it (as the
   design says)?

## The UI test target

`ios/YabaiUITests` is test-only: XCUITest files driving the installed app by bundle id, plus the shared scheme
`YabaiUITests`. Files: `WalkSupport.swift`, the walks `W1`–`W8`, `W5` (restores the EPUB page) and `W7` (simulator).
It needs the device unlocked, and `W6`/`W8` expect the user's library. It is not part of `kit-test.sh`.
