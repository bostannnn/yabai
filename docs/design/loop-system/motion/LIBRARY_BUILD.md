# Building the Library that slides over your books

25 December 2026. The owner asked for this plan after trying the [prototype](index.html?idea=over). It covers the Library
on Android and iPhone, for Grimmory, Kavita and Local books. It was written against the code on that day. **Built so far:**
slices 1 and 2 on both (26 December 2026: slice 1 on [Android](#slice-1-on-android) and [iPhone](#slice-1-on-iphone), slice 2 on
[Android](#slice-2-on-android) and [iPhone](#slice-2-on-iphone)), and the iPhone's [trial](#the-iphones-trial) for slice 3.

The prototype shows how it looks and moves. This page says in which order to build it, what the apps already have, what
the prototype doesn't show, and how to prove that it is smooth. The other ideas (a cover that slips into its details,
sheets, lists as folders, the opening book) are separate and don't wait for this one, except lists, which use the same
header.

## What changes for the reader

- **One place to go on reading.** The books in progress lie on each other at the top. Swipe to change the book, tap to
  read.
- **The list comes up over them.** The front book gets small and becomes the bar. On the tablet the list slides sideways.
- **One heading that is a menu.** All books, In progress, Not started, On this device and, for Kavita, each of its
  libraries.
- **Finished books move out.** They get a list of their own in Lists, which fills itself.
- **A Kavita series looks like what it is:** the next issue on top, the covers of the two after it below.

| Today | Afterwards |
| --- | --- |
| Reading card with one book | The front book of the pile |
| Shelf tab In progress, and its See all | The pile, and the button with its number |
| Shelf tab Up next (comics only) | The series lies on the pile with its next issue |
| Shelf tab Finished, and its See all | The list Finished in Lists |
| "Next in …" card of a reading order | The first book of the pile, with the same words |
| Button Hide shelves | Phone: not needed, the list covers the pile. Tablet: the same button slides the list over the pane |

## Decided, assumed and open

**Decided by the owner:** no switch between In progress and Finished; finished books live in Lists only; the colour behind
the books is deep, with white text, in Paper too.
In the list Finished, a Kavita series is one entry, once all its issues are read, and a tap opens the series with its issues
(26 December 2026). Single issues don't go there one by one: a reader of weekly comics would find nothing else in it. The
Journal still counts each issue.

**Assumed until the owner says otherwise:**

- The next book of a Grimmory series does not lie on the pile, as today.
- Inside a series the unread issues come first, and the sort button changes that.

**Decided here, because the prototype left it open or a phone can't do it:**

1. **Details stay one tap away.** The prototype's front book opens on a tap and has no way to its details. Keep the ⋯ of
   today's card, beside the title. A long press does what it does on today's shelf covers: details on Android, the book's
   menu on the iPhone.
2. **Marks stay at the foot of a cover.** The prototype puts the downloaded mark at the top, where it covers titles. The
   apps moved it down for that reason (`LibraryCoverMarks`).
3. **The deep colour stands still.** Today's light drifts all the time. A colour that changes with every swipe is enough
   motion.
4. **One colour for the whole status bar.** The prototype draws the clock white and the battery dark on the tablet in
   Paper. Android gives one window one icon colour. So on the tablet the deep colour runs along the whole top edge, and
   the rail and the list start below it. In Graphite nobody will notice. In Paper the owner has to see it.
5. **At most 12 books lie on the pile,** the last read first. The button shows how many there are in all.
6. **Status stays in Filters.** The menu sets the same thing, so nothing is lost. It can go later if nobody misses it
   there.

## Rules for all slices

- Loop's plan decides who builds: at most three building sessions, and shared files (`core/ui-theme`, `core/ui-components`,
  `YabaiUI`) only through the session that owns the shared look. The iPhone half follows `IOS_PORT_PLAN.md`: a brief,
  Codex writes the Swift; a second Codex session reviews it once, before a version. State the expected usage before each slice.
- `docs/design/system/` changes first, in the same commit series: `LibraryHome`, `ListsScreen`, `AppCoverPile`,
  `tokens.json`.
- Nothing goes into the big files. `LibraryScreen.kt` has 1,056 lines, `LibraryRoute.kt` 506, `LibraryScreen.swift` 494.
  Each slice names its new files, and what it replaces is deleted in the same slice.
- Margins come from `AppLayout`, radii and sizes from `LoopLayout`. The ratchets in `DesignSystemRuleTest` may only go
  down.
- **Android is released after slice 4, not between 3 and 4:** in between, a phone would have the new header and a tablet
  the old pane. The iPhone can be released after slice 3. Slice 1 is released before or with slice 3, never after it.

## Slice 1 · Finished gets its place, the heading becomes a menu

No new look. Useful on its own, and it has to be there before the Finished shelf goes.

**The list Finished**

- A computed list beside `stalledList` in `UserListBooks.kt` and `UserListBooks.swift`: every source, newest first, with
  the stars. New `UserListKind.Finished`, never stored, so the database doesn't change. It joins
  `ListsCatalogInputs.catalogData()` in `AppListsCatalogData.kt` and `ListCatalogBooks.swift`, and it always stands last
  among the reader's own lists.
- **Trap:** Lists already folds away every list whose books are all read (`ListsCatalog.isFinished`, setting "Finished
  lists"). The new list is always all read, so it would hide itself at once. Exclude the kind there, and test it with all
  three choices of `ListsFinished`. Rename the setting's row to "Lists you have read through", or it reads as this list.
- Everywhere the code asks for `Stalled`, decide for `Finished` too, in Kotlin and in Swift: `UserListModels.kt` (nothing
  is added by hand), `ListsBrowse.kt` (not shown while empty), `UserListPage.kt`, `UserListHeader.kt`, `ListsParts.kt` and
  `bookListMemberships` (never named on a book's page).

**The menu**

- A pure function maps `LibraryFilterState` to a view and back, in a new `LibraryView.kt` and `LibraryView.swift`. In
  progress and Not started are `readingStatuses`, On this device is `fileLocations`, a Kavita library is `libraries`. No
  second state to save: browse preferences and "save as list" keep working.
- What the view sets is not counted on the Filter button and has no chip. A choice only Filters can make (Finished, or two
  statuses at once) counts as a filter, and the heading says All books.
- `LibraryGridHeading.kt` and `.swift` keep today's words and counts ("All books 1,474", "304 of 1,474", "Results 2"). A
  search has no menu.
- **One meaning of In progress.** Today there are two. The shelf leaves out a book that was only opened (`isJustStarted`),
  the filter and smart lists count it (`LibraryDerivedStateComputer.kt`, `LibraryFilterSectionsModel.kt`,
  `SmartLists.kt`). The button could say 8 and open 11 books. Use the shelf's rule everywhere. This can take a barely
  opened book out of a smart list.
- These views don't page from the database (`LibraryPagingFeature.isPageable`), exactly like the same filters today.
  Measure how long the change takes with the real library before and after.

**Done when:** a finished book appears in Finished on both apps with every setting of Lists; the menu, Filters and a saved
list agree on every count; tests cover the mapping both ways, the trap above and the one meaning of In progress.

- [x] Android
- [x] iPhone

### Slice 1 on Android

Built on 26 December 2026 and in `main` since that day, with the owner's OK. Pictures:
`output/captures/loop-library-menu/Compare.html` (local, not in git).

**What the plan left open, and what was chosen**

- The heading names the view and counts what shows: "All books 1,474", "All books 304 of 1,474" with a filter beside it
  (it said "Books 304 of 1,474"), "In progress 8", "In progress 2 of 8". A menu needs one name for the same choice, in the
  heading and in its row.
- A view that would be empty stays in the menu, greyed, so the menu never changes its shape. The one that shows can always be
  picked again.
- Kavita's libraries stand below a line, by name, when there is more than one. Filters put the biggest first; a menu that
  reorders itself as counts change would be hard to use.
- While Filters choose books for a smart list, the heading is no menu.
- "Clear all" in Filters clears the view too, because Status is one of the filters there.
- Hiding the Status or Library section of Filters (Settings, Filter chips) no longer drops what the menu set.
- Finished stands last in every order of Lists, also by name, and is not shown while it is empty. It has no "Hide finished",
  no greyed covers and no check marks: they would be on every book.

**One meaning of In progress** is `ItemProgressSummary?.readingStatus()` in `LibraryProgress.kt`: never opened or only just
opened is Not started, read to the end is Finished, the rest is In progress. A Kavita series follows `seriesReadingStatus`.
The shelf, the filter, the menu, smart lists and the list Stalled all ask it. Two kinds of books change place in smart lists
with a rule about the status: a book that was only opened moves from Reading to Not started, and a book read to its last
screen but never marked moves from Reading to Finished. Both leave Stalled, which now holds only books in progress that
were not opened for 21 days. Covers no longer say "Just started" under a book that was only opened (the owner, 26 December
2026): the words would contradict the view Not started.

**Left as it is, on purpose**

- In Kavita the Library counts series, while the shelf and smart lists count issues. The numbers differ there, as before.

**How long a change of view takes**, on the emulator with 5,000 generated Grimmory books (medians, `LibraryPerf`): choosing
the books 29.5 ms before and 28.5 ms after, the counts 1.5 and 1.3 ms. Not slower.

### Slice 1 on iPhone

Built on 26 December 2026 by Codex from the Android version, reviewed by a second Codex session, one fix round. Pictures:
`output/captures/loop-library-menu-ios/Compare.html` (local, not in git). The reports are `ios/reviews/loop-library-menu-*.md`.

The words, the counts, the greyed views and Kavita's libraries are Android's, checked with the fixtures the Kotlin tests write
(`LibraryView.json`, `LibraryReadingStatus.json`, and `LibraryFilters.json` with the new field `views`).

**What differs from Android, and why**

- **The menu is the kit's own on the iPhone too** (`YabaiUI/LoopMenu.swift`), in a system popover. The system's `Menu` sets its own
  type and has no place for a count beside a name. The popover finds its own place, closes on a tap outside, and adds a small arrow
  that points at the heading. The arrow stays the system's glass: nothing SwiftUI offers colours it. In black and High Contrast the
  menu has an edge, as on Android, that follows the system's corner (`ConcentricRectangle`).
- **VoiceOver** reads the heading as a heading and a button with its count as the value, and a row as a button that is selected or dimmed.
- **The four faults below were fixed on the iPhone first.** Android followed the same day.

**For Android, found while reviewing the iPhone.** Both apps had them, because the Swift follows the Kotlin. All four are
fixed on Android too (26 December 2026), the same way:

1. [x] **A pick in a hidden section is silent.** Hide Library in Settings › Filter chips, pick a Kavita library in the heading, then In
   progress in Filters. The library still narrows the grid, but the heading now says In progress, and no chip, number or "Clear all"
   shows it. "Save as list" takes it along. On the iPhone such a pick gets its chip and counts.
2. [x] **A finished series opens empty.** Leave the Library on In progress, then tap a series in Finished: its read issues are filtered
   out. On the iPhone a series opened from a list shows every issue, and the Library's view comes back when you leave it.
3. [x] **Counts while the library loads.** The heading holds its number back, the rows of the menu don't: they show the first few books
   and grey what is not there yet. On the iPhone the rows have no count until the heading has one.
4. [x] **A Kavita library that a sync empties while it is picked** loses its row and its check, and the heading can say its id. On the
   iPhone it keeps the row, with 0.

Two more from the reviews of the EPUB reader are fixed on Android as well: a long translation no longer covers the word it is
about (the card takes the side with more room and never grows higher than it, the text scrolls), and a note that doesn't open no
longer stops the pages after it from being saved.

Left as they are: after Android ends the app in the background, a series opened from a list gets the Library's filters again; a
search that is still open in the Library narrows such a series too. A selection that fills the page is still partly covered by
its translation: there is no room beside it.

## Slice 2 · The deep colour and the real covers

Shared files only, so the owner of the shared look builds it. Nothing visible changes in the apps yet.

- **Colour.** Deep tones beside the bright ones in `LoopAmbientField.kt` and `LoopReading.swift`. The bright ones go with
  the last reading card. The Journal is not touched: its panels have colours of their own (`LoopLight`). The start is
  `AppCoverSwatches.accent`, which is already the strongest hue; a grey cover has none and gets a neutral slate. Values,
  with white ink and 86 % for the second line:

  | Tone | Most covers | Hue 15–78 (yellow, orange) |
  | --- | --- | --- |
  | Deep, the ground | 46 % saturation, from 22 % lightness | hue −12, 68 %, from 25 % |
  | Glow, behind the cover | hue +14, 60 %, from 40 % | hue −2, 76 %, from 44 % |
  | Night, the lower edge | hue −19, 52 %, 13 % | hue −24, 56 %, 12 % |

  Deep gets darker until white text has a contrast of 8, glow until 5.8. Test it for all 360 hues, for grey, black and
  white covers, and compare Kotlin and Swift with one fixture.
- **Stack of real covers.** `comicPile` in `AppBookType.kt` and `.swift` draws the same cover three times. It gets the two
  real covers as an option, 20 % and 40 % darker, 7 units aside and 10 down each from Large on, today's 4 and 4 below
  that. Without the pictures it looks as today, so nothing jumps while they load.
- **The pile.** A new kit piece on both platforms: covers around one position, the neighbours at 80 % and 67 % and darker,
  at most five drawn. It knows nothing about books or the Library, because Lists will use it too.
- **High Contrast:** a plain raised surface, no colour, and an outline on each cover.

**Done when:** the galleries on both platforms show the pile and the colour with 20 real-looking covers in Graphite, Paper
and High Contrast, and the contrast test passes for every hue.

- [x] Android
- [x] iPhone

### Slice 2 on Android

Built on 26 December 2026. Nothing in the app shows it yet. Pictures beside the prototype:
`output/captures/loop-library-pile/Compare.html` (local, not in git). The design page is
[AppCoverPile](../../system/project/components/AppCoverPile/README.md), the values are `coverTones` in the system's `tokens.json`.

| Piece | Where | What it does |
| --- | --- | --- |
| `loopCoverTones(swatches)` | `LoopCoverTones.kt` | Deep, glow and night for a cover; `coverInk` and `coverSecondInk` for the words |
| `LoopCoverField(state, tones)` | `LoopCoverField.kt` | Draws the ground, and one book's colours turning into the next one's. One entry of `tones` per book |
| `AppCoverPile(state, coverSize)` | `AppCoverPile.kt` | The covers. The numbers are plain functions in `AppCoverPilePose.kt` and `AppCoverPileTurns.kt` |
| `rememberAppCoverPileState(count)` | `AppCoverPileState.kt` | Which book lies in front, with `appCoverPileSwipe` and `appCoverPileSemantics` as modifiers |
| `comicPile(gap, step, issues)` | `AppBookType.kt` | A stack with the next two issues' covers. `ComicPileStep.Wide` from Large on, `Close` below that |

**What differs from the plan and the prototype, and why**

- **The hue is the cover's leading colour, not its accent.** The accent is the most vivid colour, so two orange berries gave a
  green book a brown ground, and a navy one too. Now the two main colours count with 0.5 and 0.2, the accent with 0.01, each times
  its chroma to the power of 2.1 (the prototype's own weight), and hues within 30° of each other count together. A main colour
  lighter than 72 % is paper and doesn't count, and neither does one with a chroma under 0.06. Of 84 samples (60 pictures, 24 of
  them read in two ways) 80 are within 20° of the prototype, which looks at every pixel. The other four are two covers that are
  better for it: a cream one takes the teal of its sea instead of brown, a navy one stays navy.
- **Quiet covers get a quieter ground.** Below an HSL saturation of 0.4 the tones lose up to half of theirs. Sage, slate and fog
  got the same loud green and blue as a poster, and it looked painted beside them. Contrast is not affected: each tone still goes
  darker until white reads.
- **Grey, black and white get slate.** The prototype falls back to violet.
- **The colour turns evenly over the whole swipe.** The prototype brings the next colour in over the last half and changes the two
  layers at half way, so just before it the ground is all the new colour and just after it all the old one. The mix of two
  readable colours is readable too; a test holds that.
- **A flick before the last one has landed** counts from where that one was going, so three quick flicks are three books.
- **Three and four books.** Going round, a cover leaves on one side and comes back on the other. It is gone where the two sides
  meet, so four books show three at rest. Two books lie side by side and don't go round.
- **Animations off** (Android's own setting): the covers don't follow the finger and the book changes when it lets go, without
  the short fade the table in slice 3 asks for. With that setting Android ends every animation at once, fades too.
- **The soft shadow is drawn by the kit.** Compose's `dropShadow` stops at its blur radius, where a wide blur still shows: on a
  coloured ground that was a hard rectangle around each cover.

**What slice 3 should know**

- `position`, `lean` and `distance()` change with every frame: read them only in `graphicsLayer` and `drawBehind`. `front` and
  `settled` change once per book and are for the words. A swipe lays nothing out again until the book in front changes; a test
  counts it. The caller recomposes once when a swipe starts and once when it ends (`startDragImmediately`).
- `gathered` (0 to 1) tucks the neighbours in behind the front cover and fades them, for the fold: pass its progress times two.
  To make the pile smaller and move it, put one `graphicsLayer` on the whole of it.
- The touches and TalkBack are modifiers without a place of their own, for the transparent window in the grid. The covers' own
  semantics have to be cleared there. A tap on a cover at the side is not told apart from one on the front.
- `turnBy(1)` and `turnBy(-1)` are for the arrow keys, `show(0)` for entering the Library, `turnTo(book)` for the rest. When the
  number of books changes, the front one stays where it can. To keep the order while a finger is down, look at `isMoving`.
- On a tablet the colour fills the whole window and the list lies on it: the light comes from behind the list.
- `tones` needs one entry per book. A cover that isn't read yet is slate and eases into its colour.
- `LoopCoverPileTest` is the gallery and the touch test. The pictures are not in the app: copy
  `output/captures/loop-library-pile/covers/loop-*.jpg` into the debug app's cache (`adb push`, then `run-as`), and run it with
  `-e capture true`. Without them the covers are grey and the test still runs.
- **Not measured:** how smooth it is on the owner's devices. "Proof" below asks for that before slice 3 is released.

**What the iPhone needs**

- `core/ui-components/src/test/fixtures/LoopCoverTones.json` holds 421 covers with their three tones (every hue, dark, quiet, grey,
  black, white, cream, none). Copy it into the fixtures under `ios/`; the colours should be equal, or 1 of 255 apart where the
  two round differently. To write it again:
  `YABAI_IOS_FIXTURES_DIR=<dir> ./gradlew :core:ui-components:testDebugUnitTest --tests '*LoopCoverTones*'`.
- `AppCoverPilePose.kt` and `AppCoverPileTurns.kt` have no Compose in them; port them line by line with `AppCoverPilePoseTest`.
- The tints are the same in every theme, with white words. Reduce Motion can have its fade there.

### Slice 2 on iPhone

Built on 26 December 2026 by Codex from the Android version ([brief](../../../../ios/reviews/loop-pile-1-brief.md),
[report](../../../../ios/reviews/loop-pile-1-swift.md)). Nothing in the app shows it yet. Pictures beside Android and the prototype:
`output/captures/loop-library-pile-ios/Compare.html` (local, not in git). The files have Android's names in `YabaiUI`, and so have the
functions; `appCoverPileSemantics` is `appCoverPileAccessibility`.

**What differs from Android, and why**

- **The pile has its own frame clock** (`CADisplayLink`), not `withAnimation`: a finger has to catch it halfway, and the field, the
  covers and later the bar need the same position in the same frame. The spring is SwiftUI's own formula with Android's numbers.
- **Reduce Motion fades**, as the table in slice 3 asks: 90 ms out, 210 in. A touch during the fade doesn't catch it.
- **The two shadows under a cover are one picture**, drawn once for a size and reused, so a swipe has no blurs to draw again.
- **From right to left the next issues of a comic series stood on the wrong side**, already before this slice: SwiftUI mirrors an
  offset by itself, and the code mirrored it again. Fixed here, with a test that looks at the pixels.
- Two of the 24 sample covers (Тихий сад, The Slow Machine) get another hue than on Android. The tones are equal for equal colours;
  the two platforms shrink the picture differently before they read its colours.

**What slice 3 on the iPhone should know**

- `position`, `lean` and `distance()` change with every frame: read them in a small modifier or in the `gathered` closure, never in
  the body of a page. `front`, `settled` and `isMoving` change once and are for the words. A test counts the bodies.
- Keep the `AppCoverPileState` in a `@State`, and pass `count` to it and to the pile. `tones` needs one entry per book.
- An iPhone with a 120 Hz screen gives a display link 60 frames unless `Info.plist` has `CADisableMinimumFrameDurationOnPhone`, and
  ours has not. The owner's iPhone 16 has a 60 Hz screen, so nothing changes there. The key counts for the whole app.
- `-YabaiPileGallery <folder>` opens the gallery in a Debug build; `LoopCoverPileTests` is its app test. It takes the folder from
  `LOOP_PILE_COVERS`.

**Checked:** all 421 covers of the fixture (no channel differs), Android's 12 tests for the pile and the tones, catching a moving pile,
the fade, and the drawing from right to left; the gallery by eye in Graphite, Paper and High Contrast. **Not checked:** the app test, VoiceOver by
ear, a real iPhone. The code review comes with the next version ([what to look at](../../../../ios/reviews/loop-pile-3-review-brief.md)).

## Slice 3 · Phone: the pile, and the list that slides over it

The heart of it. Two sessions: Android first, then the iPhone against the finished Android version.

**What lies on the pile.** `LibraryShelvesState` already has it: `continueReading` and `nextInSeries`. A pure function
joins them: the reading order's book first, then one entry per series (the issue in progress, or else the next one),
sorted by the last reading, 12 at most. The pile keeps its order while a finger is on it. It opens at the first book each
time the Library is entered from the reader.

**Android**

- The list stays one `LazyVerticalGrid` with one scroll position. A second scrolling container for the header would break
  the fast throw, the saved positions and the alphabet rail. The first item becomes a transparent window as high as the
  header; the grid's indices don't change (`leadingContentItemCount`).
- Behind the grid lies one layer with the colour, the covers and the words. It reads the grid's offset only inside
  `graphicsLayer` and `drawBehind`. `ReadingAnchor` and `onGloballyPositioned` in `ReadingHeader.kt` go: they lay the
  header out again on every frame and can be a frame late. The same fault made the prototype's second version tear in a
  fast scroll.
- The grid is clipped at the lower edge of the bar and draws the list's ground and its round upper edge itself. The
  transparent window takes the touches: the sideways swipe, the tap, the long press, and what TalkBack reads.
- When a scroll would end half way, it goes on or back: over 42 % of the way, or by the direction of the finger.
- New files: `LibraryFold.kt` (position, snap), `LibraryPileHeader.kt` (words, window), `LibraryFoldBar.kt`. Replaced on
  the phone: `LoopReadingCard.kt`, `ReadingDepth.kt`, the zone from `LibraryShelvesZone.kt`. `brightReadingHeader()` turns
  round: light status icons over the colour, at rest and in the bar.

**iPhone**

- **The header lies behind the list, as on Android**, and is fed by `onScrollGeometryChange`: the [trial](#the-iphones-trial) decided it on
  a simulator, and the owner saw no difference on their iPhone (27 December 2026). `ReadingHeaderKey` goes.
- The sideways swipe is a `UIGestureRecognizerRepresentable`, like `AppHorizontalScrub.swift`. A plain `DragGesture` takes
  the scroll away from the page.
- `LibraryViewportTracker.swift` keeps its row numbers, so saved positions stay valid. Pull to refresh stays, in white.
- An iPad on its side gets the pile in its pane, which hides without sliding. The slide comes when somebody uses the app on an iPad. An
  iPhone is always upright outside the reader. The colour runs along the whole upper edge, as on Android's tablet.
- The old card, the tabs, the strip and the pages behind See all go in this half, because the iPhone is released after it.

### The iPhone's trial

26 December 2026, on an iPhone 17 simulator. A throwaway screen in Debug builds (`LoopFoldTrial*.swift`) slides 500 covers over a header
with the pile, in two ways. Frames and numbers: `output/captures/loop-library-pile-ios/Trial.html` (local, not in git).

| | In the page (`visualEffect`) | Behind it (`onScrollGeometryChange`) |
| --- | --- | --- |
| Frames with a gap between list, bar and cover | none in 1,458 and 1,420 | none in 1,318 and 1,404 |
| Longest pause while the header opens again, 6 returns | 158–212 ms | 20–65 ms |
| The same in an optimised build | 100–283 ms | 22–25 ms |
| Headers | two: a copy above the list for the bar | one |

**Take the one behind.** Neither shows a gap, not even in the three frames in which a throw of 6,000 points a second closes the header.
But in the page every throw back to the top stood still once or twice and then jumped, 12 of 12 times; behind it, never. It also needs
no second header that has to appear in the right frame, it is built like Android's, and an iPad's pane can use the same header. Why the
page stalls was not looked into.

- **Uncertain:** the header is in step only while `onScrollGeometryChange` arrives in the frame that moves the list. It did in every
  frame here; whether Apple promises it is not known. If a phone shows a gap, the way out is the one in the page, without its stall.
- For slice 3: read the offset in small modifiers only, as the trial does; give the list a clip at the bar's lower edge.
- **On the owner's iPhone:** the test app opens into the trial by itself, draws its own covers, and has a name and an identifier of its own, so it
  lies beside yabai and can't touch its library. At the bottom are the three swipes below and a count of late frames, for scrolling and for swipes.
  The way in the page and the marks are gone from it since the choice. From `ios/`:

  ```bash
  xcodebuild build -configuration Debug -project Yabai.xcodeproj -scheme YabaiUITests -destination 'generic/platform=iOS' \
    -derivedDataPath /tmp/yabai-fold-trial -allowProvisioningUpdates DEVELOPMENT_TEAM=<Team-ID> \
    OTHER_SWIFT_FLAGS='$(inherited) -D YABAI_FOLD_TRIAL' SWIFT_OPTIMIZATION_LEVEL=-O \
    PRODUCT_BUNDLE_IDENTIFIER=com.example.unifiedreader.foldtrial INFOPLIST_KEY_CFBundleDisplayName='Fold trial'
  ```

- Slice 3 deletes `LoopFoldTrial*.swift`, their hook in `YabaiRoot.swift` and `LoopFoldTrialTests.swift`.

### The sideways swipe, three to compare

The owner on 27 December 2026: "swiping left/right don't feel satisfactory, feels like books are stuck". The numbers agree: with the covers three
fifths apart the one under the finger ran ahead of it (1.33) and then stood still (0.18), a throw turned one book at any speed, and a touch
stopped a travelling pile. The test app has three swipes, `AppCoverPileState.swipe`: **Old**, **Deck** and **Throw**. **The owner chose Throw**
the same day; the others go with slice 3, and Android gets the same from these values. The maths is in `AppCoverPilePose.swift` and `AppCoverPileTurns.swift`, pure and tested.

| | Deck | Throw |
| --- | --- | --- |
| Under the finger | The cover moves 1:1 from the first point to the last | the same |
| Let go slower than 250 pt/s | The nearest book | the same |
| A flick | One book; two only if the finger itself went 1.25 books or more | One up to 800 pt/s, then one more for every 490 pt/s: 2 from 1,050, 3 from 1,540, 6 from 3,000. Never more than six, and no book twice |

- **The pile opens.** `spread` goes from 0 (lying as at rest) to 1 (1.02 covers from book to book) within the first half cover of the finger's way, and
  back if the finger goes back. The cover's place is given by the finger; the position is read from it (`pileAway`, the inverse of `pileOffset`).
- **The pile closes** when the last book of the way is the front one (half a book before the end), critically damped, rate 16 a second; it opens for a
  travel nobody holds at 20.
- **One spring to the landing point,** critically damped, with the finger's speed. Its rate is twice the speed over the way, so that nothing jerks or
  brakes at the moment of letting go, but at least 15 a second for one book, 8 from two books on, and at most 22.
- **Taking over:** a finger that comes down changes nothing. Once its direction is clear (10 pt; sideways if dx > 0.6 dy) it takes the pile where it is and as
  open as it is. Those 10 pt are made up for over the next 40. A second swipe counts from where the first was going; a finger that went back
  and flicks forward again only returns to its book.
- A finger that lay still for 80 ms before it lifts has no speed. A selection tick comes with each book that reaches the front in a swipe, not with VoiceOver's.
- Reduce Motion counts the finger the same way and fades. Two books still give way by three tenths at the ends.

**Values, on a screen 844 high:** header 480, bar 106 including the status bar, cover 160 × 240 becoming 34 wide. The
words are gone after a third of the way, the small title comes in the last third. The cover gets small first and moves
after that. Snap: no bounce, stiffness 190. Swipe: damping .86, stiffness 170, keeping the finger's speed. The next colour
comes in evenly over the whole swipe. On other phones the header is 57 % of the height, between 420 and
540.

**What the prototype doesn't show**

| Situation | What happens |
| --- | --- |
| Nothing in progress | A short header, about 240 high, with one line: open anything below to start |
| One book | No neighbours, no swipe, no button with a number |
| Loading | The header keeps its height, with quiet shapes; the list doesn't jump when the books arrive |
| Few books in the list | Space below them, so that the list can still come all the way up |
| Offline, checking | The pill beside the library's name, in white; a dot when there is no room. A tap still tries again |
| Not connected, empty library, error | No colour and no pile. Today's page |
| Search results, selecting books, adding to a list | The list comes up by itself and the pile takes no touches |
| Scrolled down on Android | Search takes the place of the number button, as it does today |
| Alphabet rail, back to top | As today. Back to top opens the header again |
| Large text | From 1.3 the cover gets smaller and the header higher, from 1.6 the words stand below each other. Nothing is cut off |
| Phone on its side, split screen | Below 480 high the page starts with the list up. Pull down for the pile |
| Tablet in portrait | The phone's version, the cover 200 × 300, the words at most 560 wide |
| Keyboard | Left and right change the book, Enter reads. The dock stays, as today |
| TalkBack, VoiceOver | One adjustable element: "Neon Ronin, issue 4, 42 %, 1 of 8". Actions: read, details. When the list is up, the small book is a button "Continue" |
| Reduce Motion | No travel. The header changes to the bar at half way with a short fade, a swipe changes the book with a fade |

**Done when:** a hard throw shows no gap between list, bar and cover in a recording looked at frame by frame; every row
above has a test or a picture; the frame numbers under "Proof" hold; the owner has seen it on a phone.

### Slice 3 on Android

Built on 26 and 27 December 2026: a phone and an upright tablet have the new Library, a tablet on its side keeps its pane until slice 4.
Pictures and recordings beside the prototype and the version before: `output/captures/loop-library-phone/Compare.html` (local, not in
git). The design page is [LibraryHome](../../system/project/components/LibraryHome/README.md), the values are `libraryFold` in the
system's `tokens.json`.

| Piece | Where (`feature:library` unless said) | What it does |
| --- | --- | --- |
| Sizes | `LibraryFoldMetrics.kt` | Header, cover, bar and the cover's way for a window and a text size. Plain numbers with a unit test |
| Position | `LibraryFoldState.kt` | Asks the grid where its first item is. The throw that never ends between, the way up and down, the list's round edge |
| Page | `LibraryFoldPage.kt`, `LibraryPileLayer.kt`, `LibraryPileWords.kt` | The layer behind the list: colour, covers, words. Reads the position only while drawing |
| Window | `LibraryPileWindow.kt` | The grid's transparent first item: swipe, tap, long press, keys, TalkBack |
| Bar | `LibraryFoldBar.kt`; `LibraryFoldTopBar.kt` in `app` | The small book and its title below; the library's name, the number, Search, Downloads and ⋯ above it |
| List | `LibraryFoldList.kt` | The heading that stays, room below a short list, when the list comes up by itself |
| Books | `LibraryPileModel.kt`; `LibraryPileEntries.kt` in `library-shelves`; `LibraryPileRoute.kt` in `app` | What lies on the pile and what is said about it |

**What differs from the plan and the prototype, and why**

- **The heading scrolls away with large text** (from 1.3) and in a low window, where it would take the covers' room. Otherwise it
  stays at the top with Filter and Sort, as in the prototype; the version before took both away in a long list.
- **The number button switches In progress on and off**, and is filled while it is on. It counts all books in progress, not the 12
  on the pile, and goes away below two. A picked view or filter brings the list up; another order leaves the header as it is.
- **The colour stays during a search and while books are picked.** The covers fade, the list comes up, and the search field or the
  selection bar stands on the colour. Without it the whole page changed colour twice for each search.
- **The next issue says what it is.** A book: "42 %", "Page 85 of 712", "3 h 20 min left". An issue: "Issue 4 of 11" and one part of
  the line for each issue, up to 24; unread, it says "Up next" and "7 more after it". From slice 5, brought forward because the pile
  joins the series anyway.
- **A title gets smaller before it breaks** (27 to 20), then takes two lines. The header's height doesn't depend on the book, so a
  swipe never moves the list.
- **Large text.** At 1.3 the cover keeps its size, because the header may be 640 high there. It makes room from 1.6 on.
- **A tablet on its side with text above 1.3** had no pane before either, and now gets the pile.
- **Nothing in progress, and an empty or unconnected library**, are as in the table. The colour of the first is the slate of the
  deep colours.
- **The first sync of a server** has the short header from the start: nothing is in progress in a library that is only filling, and
  the list keeps its place when its books arrive.
- **The icon of the number button** (`LoopIcons.PileN`) is Android's own until the iPhone needs it: `native-glyphs.cjs` counts
  the names both share.

**What was removed.** The bright reading header, its drift, the strip of covers above the grid and their button on a phone, with
`ReadingAnchor`, `ReadingBackdrop`, `brightReadingHeader()` and `LocalReadingScroll`. `LoopReadingCard`, the tabs, the pages behind
See all and `LoopAmbientField` are now the side pane's only; slice 4 deletes them. `ReadingHeader.kt` stays: it holds what the bar and
the page tell each other.

**What slice 4 should know**

- `LibraryPile`, `libraryPileWords`, `LibraryPileLayer`'s covers and `LoopCoverField` know nothing of the fold except
  `gathered` and one layer block (`libraryFoldedCover`). The pane can use them with its own metrics.
- `libraryListSlidesUp(width, height, fontScale)` decides which of the two a window gets. `LibraryRoute` builds the pile only where it
  is true; there `pile == null` still means the shelves.
- With a pile the grid has two leading items, the window and the heading, and without one it has today's. Every index goes through
  `leadingContentItemCount`; `LibraryFoldStart` keeps the header as it was when the view, order or library changes.
- A layer that clips to an outline also keeps touches out. The list's round edge is therefore cut with `clipPath` while drawing:
  with a layer clip nobody could touch the pile through the window.
- A scroll started inside `collectLatest` on `isScrollInProgress` ends itself. `rememberLibraryFold` starts it beside the collector.
- `LoopLibraryPileTest` (22 tests) drives the page and the bar without a server and takes the pictures: `-e capture true`, with
  `-e theme paper` or `contrast`. `LoopShelvesTest` is now the wide tablet's.

**What the iPhone should know**

- `LibraryFoldMetrics.kt` has no Compose behaviour in it, only `Dp`. Port it with `LibraryFoldMetricsTest`; likewise
  `LibraryPileModel.kt` and `LibraryPileEntries.kt` with theirs.
- The fold is one number, `progress` = scrolled / range. The cover gets small over the whole way and moves from 0.1 on; the words are gone
  between 0.03 and 0.34; the name between 0.2 and 0.5; the small title comes between 0.62 and 0.96; Search between 0.5 and 0.8.
- What brings the list up by itself also takes it back down, but only if nobody scrolled in between.
- The list's shade on the books (0.22 at rest, 0.4 when it is up) is what makes the two layers read as two.

**Checked**

- All unit tests, detekt and lint, after merging `main` with 0.54.0 and the comics and PDF work.
- App tests, once, before the merge: `LoopLibraryPileTest` (22), `LibraryFoldTest`, `LibraryShelvesTopSlotTest`,
  `LibraryShelvesZoneActionsTest`, `LibraryScreenTopContentTest`, `LoopBookRenderTest`, `LoopCatalogTest`, `LoopLibraryReviewTest`
  and `LoopIssuesTest` pass.
- Three app tests of the Library fail, and fail with the same message in the build before this slice:
  `LibraryTopBarSearchTest.existingSourceSearchStartsInSearchMode`, `LoopEmptyTest.catalogRecoveryActionsRemainDistinct` and, on the
  wide tablet, `LoopShelvesTest.fullHome`. In one run with the others, the tests after `fullHome` fail too; each passes alone.
- A hard throw up and back, a slow drag and a swipe of the pile were recorded and looked at frame by frame: list, bar and cover never
  come apart.
- The tablet on its side: the pictures with Filters open and with the shelves hidden equal the build before pixel by pixel, but for the clock. At rest
  only the light on the reading card differs, which moves.
- Ten throws through 5,000 books on the emulator, old and new build in turn, twice: 27 to 37 late frames before, 16 to 20 now (half of
  the frames within 28 to 30 ms before, 22 ms now). A comparison only; the owner's phone decides.

**Before the version with this slice:** run `LoopLibraryPileTest` at a phone's size and `LoopShelvesTest` on the wide tablet once more, and
the `grid` walk, which compares the place of the first book before and after the first sync. `LoopInstalledCatalogWalkthrough` and
`LoopInstalledLibraryTest` were adapted and compile, but need the owner's own library, so they have not run.

**Not done:** the owner's look on a phone. The design page in the published design system is not updated, only the files here.

**Seen on the way, not changed:** a phone on its side has no dock, and the library's name opens only the choice of library, so Lists,
Journal and Settings are reached there only by pulling the drawer from the edge. It was so before.

## Slice 4 · Tablet: the two layers side by side

Android only.

- `ParallelLibraryBody.kt` already gives the pane the right width: the prototype's 408 after the rail is today's 33.6 %.
  What is new is the narrow strip, 108 wide, with a small cover, the percentage and its line.
- The button that hides the shelves now slides the list. A finger can drag the list by its left edge. No bounce, stiffness
  110.
- The list moves as one layer. The columns change **once**, half way, while the lower rows are faded out. The covers of
  the first row travel to their new places. How many columns there are is still the reader's cover size
  (`libraryGridPresentation`); the prototype's 4 and 6 are only its example.
- Filters open where the pane is, as today. The pane comes back when they close. Back doesn't close them today; that
  belongs to the Search and filters step.
- The number button shows In progress in the list beside the pile, and a second tap goes back.
- Colour along the top edge, as decided above. New file: `LibrarySlide.kt`. The old card, the tabs, the strip and the
  pages behind See all are deleted here, with `recentlyFinished`, because the tablet is the last to use them. Keep the
  saved choices readable, or the first start after the update fails.

**Done when:** the slide can be turned round half way without a jump, also far down in a long list, where the first
visible book stays the first; the pane, the strip and docked Filters work at 840, 1,280 and 1,500 wide; the frame numbers
hold on the tablet.

## Slice 5 · Kavita: stacks, and the page of a series

- The next issue comes from `librarySeriesNextIssue`; the two covers below it are the two issues after that. In paged
  views they are looked up with the badges of the visible window (`LibraryWindowBadges.kt`), away from the main thread,
  and asked for in the small size. An untouched series starts at its first issue. A series of books (Grimmory) keeps its
  drawn edges.
- The page of a series is the same `LibraryScreen` with another pile: its issues, the next one in front. So it uses the
  same header, bar and slide. `LibrarySeriesReadingCard` goes. Until this slice a series
  keeps today's page.
- The line under the pile has one piece per issue, up to 24 issues. Above that it is one line with "12 of 214".
- Unread first becomes the order inside a series, with number order beside it; the choice is kept per device. The alphabet
  rail and "search in this series" stay.
- One button downloads what is left. It says how many issues and how large before it starts.
- Changing the library (Grimmory, Kavita, Local) pushes one pile out and brings the next one in: sideways on the phone, up
  and down on the tablet, no bounce, stiffness 150.

**Done when:** a Kavita library of real size scrolls no worse than today with stacks on; a manga stacks and reads from the
right; series with one, two, 24, 25 and several hundred issues look right.

## Slice 6 · Covers that travel

The last slice, and the one to drop if time or frames run out. Without it, views change with a fade.

- The pile spreads out: its covers fly to their places on the page In progress, 3 % apart, stiffness 78, and come back.
- Another view, order or filter: covers that were visible and still are travel in 0.48 s, the others appear. On the phone
  the list comes up by itself. Only for covers on the screen, never while scrolling.
- Android's paged views load afresh with every order or filter, so nothing can travel there. They keep the fade.

## Proof

Before slice 3, measure **today's** release on the owner's tablet and phone, in the same way and with the same library.
Then compare. Numbers from an emulator don't count for speed.

| What | How | Good enough |
| --- | --- | --- |
| Scrolling and folding, Android | `dumpsys gfxinfo` with `framestats`, ten throws from the top and back | Not more late frames than today |
| Scrolling and folding, iPhone | Animation hitches in Instruments, the same ten throws | No hitch that today's build doesn't have |
| List, bar and cover move together | A test that goes on frame by frame, and a recording on emulator and simulator (the tablet blocks recording) | No frame in which their edges differ |
| The column change on the tablet | A line in `LibraryPerf` around the change, 20 times, far down in the list | At most two late frames, only while the rows are invisible |
| Swiping the pile | Ten quick swipes with covers not loaded yet | No empty cover in front, no late frame from decoding |
| Three covers per stack | Memory and image requests over 500 series | Memory settles; the lower covers load only for visible rows |

If the column change fails, the list slides without changing columns until it stops, and deals the rows after that.

Tests that will change: `ParallelLibraryBodyTest`, `LibraryGridHeadingTest`, `LibraryDockScrollTest`,
`LibraryScrollRestoreTest`, `LoopAmbientFieldTest`, `LibraryShelvesStateComputerTest`, `LibraryShelfTabCountsTest`, and on
a device `LoopLibraryMotionTest`, `LoopShelvesTest`, `LibraryShelvesZoneActionsTest`; on the iPhone
`LibraryViewportTests`, `LoopReadingTests`, `LoopShelvesTests`.

## Order and size

| Slice | Needs | Size | Sessions |
| --- | --- | --- | --- |
| 1 · Finished, and the menu | nothing | Medium | 1 |
| 2 · Colour, stack, pile | nothing | Small | 1, shared look |
| 3 · Phone | 1 and 2 | Large | 2, one per platform |
| 4 · Tablet | 3 on Android | Medium | 1 |
| 5 · Kavita | 3, and 4 for the tablet | Medium | 1 |
| 6 · Travelling covers | 3 to 5 | Medium, can be dropped | 1 |

1 and 2 can run side by side: they share no files.

**Lists is next in [Loop's plan](../../../plans/LOOP_NATIVE_PLAN.md).** If the owner wants lists as folders, build slices
1 to 3 before Lists: its pages use the same pile and the same sliding list, and Finished is one of its folders. If not,
Lists can go first and take the list Finished from slice 1 with it.

## Risks

- **The change of columns on the tablet** is the step most likely not to work as drawn. The way out is under Proof.
- **Taking the shelves away touches a lot:** saved tabs, See all, cover preloading, placeholders, the first start after an
  update. That is why it happens once on each platform, in one go: iPhone in slice 3, Android in slice 4.
- **A deep colour from every cover** can look heavy with a dark library. Look at the owner's real covers after slice 2.
- **The iPhone's header follows the list by `onScrollGeometryChange`.** No frame was late on the simulator. If the owner's phone shows
  one, take the header into the page, or let a small UIKit layer follow the scroll view.
