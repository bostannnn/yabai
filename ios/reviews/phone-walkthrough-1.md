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
- After that, the app is light. The idle library uses about 0.6 % of the main thread. Readers open in about
  3.3 s, leave in 1 to 3 s, and come back from the background in about 1.2 s.
- Scrolling All books has hitches: one frame of 250 ms ("expensive render, 57 offscreen passes") and a 2.1 s
  stall in the first 4 s of fast scrolling.
- **Logic:** in portrait, the comic reader turns two pages per tap while showing one, and its page strip pairs
  pages. In the EPUB, a swipe from the left edge turns back instead of leaving the book.
- **Design drift:**
  - All books starts at Large (2 columns), not Small (3), and a series page uses 2 columns, not 3.
  - Search is a fifth tab inside the bar, not the separate round button.
  - The status bar stays while reading.
  - There is no app icon.
- Most screens match the design system: Filters, Sort and view, Downloads, the source and ••• menus, the Kavita
  home, Lists, Journal, Settings, both readers' panels, and first launch on the simulator.

## Speed

Times from `xctrace` unless marked XCUITest. XCUITest times include its own wait for the app to go idle and the
test's fixed sleeps, so read them as upper bounds. The Animation Hitches recording (run `m-hitches2`) lost its
data stream at 61.7 s: every table, including the time profile, stops there, so only launch, the idle library and
the first 4 s of the grid scroll have trace data. The later flows have XCUITest times only. A Time Profiler pass
over them was planned but could not run (see "What could not be checked").

| Flow | What was measured | Numbers | Culprit frames (main thread) |
|---|---|---|---|
| Cold launch (3 runs) | First frame; main-thread busy; hangs | First frame about 0.64 s, but black until 5–7 s (`01-launch-black-t4s.png`, `02-library-home-t7s.png`). Main thread saturated from 2.3 s to about 21 s: 22.1 s of Running in the first 48 s. Hangs: 14.1 s Severe, then 2.8 s, 1.6 s, 0.3 s. One hitch of 14,085 ms. XCUITest could query the tab bar about 30 s after launch. | `AppCatalogStateCoordinator.observeCatalog` (16.7 s incl.) → `AppLibraryStateRecomputeCoordinator.updateState` → `LibraryDerivedStateComputer.computeQuick` (14.9 s) → `Caches.sourceIndexFor` → `LibrarySourceIndex.build` (13.8–16.0 s); inside it `_ArrayBuffer._consumeAndCreateNew` 7.0 s and `ModelOrderedMap.subscript.setter` 6.4 s. Also `ReadableItem ==` 3.4 s, `AppUiState ==` 1.2 s, `RemoteItemScopeIds.of` 1.0 s, `makeState` 1.0 s, `buildContextualLibraryFilterFacets` 0.9 s. Off the main thread: `AppStateHydrator.hydrate` about 1.4 s, `ReadableItemEntity.toDomainOrNull` 1.2 s. |
| Right after the catalog settles (launch run 2, 22–31 s) | Main busy | About 26 % busy for at least 9 s | `LibraryCoverActionCard.body` 366 ms, `appMeasuredTextLines` 315 ms, `LibraryCardMarqueeState.run` (shelf title marquee) |
| Idle library, later (run `m-hitches2`, 50–58 s) | Main busy over 8 s | 51 ms (0.6 %) | none |
| All books, fast scroll (first 3.7 s traced) | Hitches; hangs | 34 hitches, 546 ms in all, worst 250 ms ("expensive render, 57 offscreen passes"). One 2.1 s Severe Hang (main thread Running on a P core the whole time; most samples lost, so not attributed) and a 0.4 s Microhang. XCUITest: 30 fast swipes took 83 s. | Partial: `LibraryScreen.grid(columns:)`, `LibraryFilterRow.init`, `LibraryScreenState.availableSortModes`, `LibraryGridCoverCard.body`, `SourceCoverRepository.cachedCover` |
| Filters open → close | XCUITest | 9.5 s incl. 3 s of sleeps | – |
| Sort and view open → close | XCUITest | 6.1 s incl. 2 s | – |
| Search: open, type "house", close | XCUITest | 11.1 s incl. 3 s | – |
| Tab switches | XCUITest, incl. 2 s sleep | Lists 7.8 s, Journal 5.0 s, Settings 4.9 s, Library 4.8 s | – |
| EPUB open (Continue on the reading card) | XCUITest, tap → viewport exists | 3.3 s (3.6 s in an earlier run) | – |
| EPUB leave (Back arrow) | XCUITest, until tab bar | 2.9 s here. About 20 s in the explore runs, after its panels had been opened (finding 6) | – |
| Comic open | XCUITest | about 3.4 s | – |
| Comic leave | XCUITest | 1.7 s | – |
| Switch source to Kavita / back to Grimmory | XCUITest, menu → reading card | 8.0 s / 8.4 s | – |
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
13. **The shelf title marquee re-measures text every frame** — minor, phone.
    - `LibraryCardMarqueeState` (`FeatureLibrary/LibraryCoverActionCard.swift:6-35`) ticks every 16 ms through an
      `@Observable` value.
    - Each tick re-runs the card body and `appMeasuredTextLines` (`YabaiUI/AppTextMeasurement.swift`).
    - It costs about 0.7 s of main thread per 9 s while titles scroll (launch run 2). Later in the idle library it
      was quiet.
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
- Background and foreground.
- On the simulator: first launch, Connect Grimmory and the empty library (`21`–`23`).

## What could not be checked

- **The book page** (long-press a cover › Book page) and the **Settings sub-pages** (Theme, Kavita, Grimmory,
  Reading progress sync, Filter chips, Tags, Source order, Translation) on the phone. The test for them is ready
  (`W8RemainingTests`), but the runner could not be installed: the phone ran out of storage ("No space left on
  device"; yabai itself uses 136 MB). Translation's top page and the Settings list itself were seen
  (`17-settings.png`: "Into English · 25 languages on this iPhone").
- **A Time Profiler pass over the later flows** (Filters, Sort, Search, tabs, readers, source switch). The Animation
  Hitches recording lost its data stream after 61.7 s (every table stops there; xctrace also crashed once when
  stopped with Ctrl-C). A second recording needs the runner installed again, which the storage blocked.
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
