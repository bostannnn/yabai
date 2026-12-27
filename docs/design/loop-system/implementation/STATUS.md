# Loop implementation log

[Native comparison gallery](native/index.html) · [Roadmap](ROADMAP.md) · [Coverage](coverage.csv) · [Theme contract](../foundations/THEMES.md) · [Design evidence](../checks/README.md)

## Comics and PDF

26 December 2026 · [The plan from here, stage 5](../../../plans/LOOP_NATIVE_PLAN.md#the-plan-from-here) · Built on Android and iPhone, awaiting the owner's review. Open `output/captures/loop-comics-pdf/Compare.html` (Android: landscape tablet and phone, before, now and Loop) and `output/captures/loop-comics-pdf-ios/Compare.html` (iPhone: before, now, Android and Loop) in the working tree. The rules are in the design system's [Comics and PDF in the reader](../../system/project/components/ReaderPages/README.md).

- **One set of controls.** The EPUB reader's bars, dock, slider, panels and settings moved into `feature:reader-core`, unchanged, and comics and PDF now use them. The older bars are gone.
- **The page strip** marks the page you are on with a ring around picture and number, glides to it, and fades out at the ends. Pages you see side by side are one tile. The whole tile takes a tap; before, a tap on the number did nothing.
- **The slider** moves the strip and the numbers while you drag; the page turns when you let go. On the last page a ✓ slides in and finishes the book.
- **Pages** has four columns on a tablet and opens at your page. The strip folds away meanwhile, so the grid gets the height. PDFs have it too now.
- **Comic settings** use Loop's panel. While it is open the comic is a small live copy beside it, so spreads, direction and fit are seen at once. The copy is sized by the page, not by the screen with its black bars.
- **A tap between a bar's buttons** stays on the bar, in all three readers. It used to reach the page underneath and turn it.
- **Zoomed in,** a pill shows a small map of the page, the page number and Whole page, the way back. Comics have it too.
- **Behind a PDF page** is the near-black surround comics have. In Paper a white page had no edge before.
- **Kept or changed on purpose.**
  - Loop's strip shows every page by itself; ours pairs a spread ("2–3"), because that is what a tap opens, and keeps the pages' own shapes.
  - Loop's percentage counts the first page of a spread (20% on 2–3 of 10); ours the last one you see, so the end of an issue reads 100%.
  - A comic's bars stay dark in the light themes, as before, because the page around them is.
  - Loop repeats the ring in ink inside the picker and in the accent in the strip; ours is the accent in both.
  - Loop keeps the ✓ on every page. Ours shows on the last page only, as in EPUB: a tick within reach on every page finished books by accident.
  - Loop shows only the page number over a zoomed page. The pill is ours: without it nothing on the screen said how to get back.
  - Under the title stands the writer (or the issue's own title, or the volume), not "Star Courier · issue 2" under "Star Courier #2".
- **Values for the iPhone.** Bars: 14 from the sides, 47 from the top on a phone (32 on a tablet), 22 from the bottom, 56 high, corner 26. Tile: padding 4, corner 9, picture corner 5, number 12/690, ring 2, gap 8, strip padding 6 at the sides and 9 on top, end fade 22. Pictures 66 high on phones, 97 on tablets; two pages of a spread 1 apart. Picker: gap 10, padding 18, 440 wide with three columns, 560 with four from 840; on a phone 73% of the height from the start, with the footer. Settings: 395 wide or 61% of a phone's height; the miniature is the page scaled into the space that is left (8 from the edges on phones; 16 beside a tablet's panel), moved as one layer, never laid out again. In Scroll only Direction stays beside Layout. Zoom pill: the bars' glass, map 30 high, number 13, 1 pt divider, "Whole page" in the accent. Slider position = page index / (pages − 1), percentage = (last page in sight + 1) / pages. Canvas: the theme's `readerCanvas`, near-black everywhere (dark themes: their lowest surface, #0B0D0F in Graphite; light themes: their scrim, #1B1C1F in Paper).
- **On the iPhone** everything above is built the same way, from the same values. The EPUB reader moved onto the shared controls and looks as before. What differs, on purpose:
  - In landscape there is no strip, a PDF page fits the width and scrolls, and Pages and the settings come in at the right edge, 360 wide. The page grid keeps three columns there.
  - A swipe turns a PDF page while it is not zoomed, and a swipe from the left edge leaves the book.
  - The page stays clear of the camera; the status bar goes with the bars.
  - Finish is not there at all for VoiceOver until the last page. A step of the slider with VoiceOver is one page or spread, and "Reset zoom" does what Whole page does.
- **Found on the iPhone by running it, fixed.** With a comic in Scroll, a touch of VoiceOver on the new bars found the page below instead of the buttons. The bars were one accessibility group that reached above the safe area; without the group each button is found. Never in `main`.
- **Left.** Motion was not judged on a device. In Scroll with Right to left the strip runs from the right and the slider from the left, on both platforms. The shared panel dims the page by 22% also while the settings are open; Loop keeps it bright there. On a phone with a camera cutout the top bar stands 47 below the cutout, where Loop's 47 includes it, in EPUB too. A double page is paired with its neighbour in the strip ("12–13") until the reader has met it once.

## Covers that travel

27 December 2026 · [Slice 6](../motion/LIBRARY_BUILD.md#slice-6-on-android) · Built on Android, on trial until the owner has judged it on their tablet. Open `output/captures/loop-covers-travel/Compare.html` in the working tree (phone and landscape tablet, Paper and Graphite, beside the [prototype](../motion/index.html)). The rules are in the design system's [LibraryHome](../../system/project/components/LibraryHome/README.md), the numbers for the iPhone are `coverTravel` in [tokens.json](../../system/project/tokens.json).

- **The pile spreads out.** The button with the number of books in progress sends the covers of the pile to their places in the grid of In progress; Back, or the button, brings them into the pile again. On a phone and on the tablet.
- **Another order, view or filter.** Covers that were on the screen and still are travel to their new place in 0.48 s, the others appear. Only in grids that keep their books.
- **To switch it off:** `PileSpreadEnabled = false` in `LibrarySpread.kt`. The button then changes the page with the fade it had. The covers that travel to another order are apart from it (`LibraryGridDeal.kt`).
- **Kept or changed on purpose.**
  - In the prototype In progress is a page of its own on a phone, with a title and a Back button. In the app it stays a view of the Library, so the list slides up under the covers instead.
  - The prototype has no flight on the tablet, its grid only changes. The app has one there too.
  - Only covers fly whose place is on the screen, at least a fifth of it. The pile's books on the left are the last ones of In progress, so they mostly stay.
  - On a phone the button always opens In progress at its first book. It used to open where you had left it, and the covers can't fly to a place far down. A wide tablet still opens it there; then nothing flies and the grid shows at once.
  - Back brings the covers home only when the button led to In progress, and to the view it was pressed in. Chosen in the heading's menu, it keeps the Back it had.
  - A series and a list have no such button (theirs is Download), so nothing spreads there. Covers do travel there with another order.
  - A server's whole library loads its pages afresh with every order and filter. It changes as it did before.
- **Found by running it, fixed.** A picture of the old grid, meant to fade out, came back cut off now and then; the old covers fade themselves now. The list jumped up under the covers from the second time on. The place of a cover in the second row wasn't known yet on a phone, so only two covers flew; it is worked out from the first row now.
- **A list's flight out of its folder** uses the same parts now (`AppCoverFlight` in the kit). Three findings of the review went with it: a swipe back takes a list that is still opening from where it is; the flight lets go of a page that has left; and a list that stands in Recent and in its section opens from the folder you touched, while the other one stays.
- **Small faults, fixed.** The grid counts a manga's "4 volumes" (series that are stored already say so after the next sync); a series with one issue says "The only issue"; a warning of lint about the log.
- **Looked at,** ten times slower: phone and landscape tablet, Paper and Graphite, there and back; turned round half way in both directions; the details of a book opened while covers were in the air (the flight ends, then only that book's cover travels); another order on the tablet; animations off; a list that stands in two sections.
- **Not checked:** how smooth it is, which only the owner's devices can tell; TalkBack by ear; High Contrast; a real swipe back on a list that opens (Android 13 has none; a unit test covers it); a Local library and the page of a series in the running app, whose grids take the same way as In progress; right-to-left languages.
- **Android checks.** Together with `main` and its fixes after the review: all unit tests (2,590, 46 skipped, none failed), detekt and lint pass, without a new baseline entry.
- **App tests before the version:** `LoopLibraryPileTest`, `LoopCoverPileTest`, `LoopLibraryMotionTest`, `LoopIssuesTest`, `LoopListsDrawerTest`, and the walks `catalog` and `resume`. No new app test was written.

## The book opens

27 December 2026 · [The plan from here, stage 5](../../../plans/LOOP_NATIVE_PLAN.md#the-plan-from-here) · Built on Android, on trial until the owner has judged it on their tablet. Open `output/captures/loop-book-opens/Compare.html` in the working tree (phone and landscape tablet, Graphite and Paper, beside the [prototype](../motion/index.html?idea=open)). The rules are in the design system's [AppBookFilm](../../system/project/components/AppBookFilm/README.md), the numbers for the iPhone are `bookFilm` in [tokens.json](../../system/project/tokens.json).

- **What it does.** From Continue, the front cover of the pile, a cover in the grid and Read on the book page, the cover rises, its board swings round the spine, title page and two leaves follow, and the right-hand page grows into the reader. Back closes the same book into the same place. Opening and closing can be turned round at any moment.
- **To switch it off:** `BookFilmEnabled = false` in `AppBookFilm.kt`. Every book then opens with the fade it had.
- **The page is the reader itself,** drawn through the turning sheet, not a picture of it. So no bitmap of the page exists, an EPUB, a PDF and a comic all show their real first page, and a slow book shows blank paper in the reader's own colour until it comes.
- **Opening doesn't take longer.** The time from the tap until the reader has its page, median of 5 (comic: 10), debug builds on the emulator, before and after:

  | | Phone | Tablet |
  |---|---|---|
  | Comic | 136 → 122 ms | 130 → 114 ms |
  | PDF | 235 → 175 ms | 225 → 173 ms |
  | EPUB | 354 → 348 ms | 354 → 350 ms |

  The EPUB had single slower openings after the change (up to 780 ms on the phone, 475 on the tablet; 367 at most before on the tablet). The film itself ends 0.95 s after the tap, and 0.67 s on the first page of a comic or a PDF. So the words are at full size later than with the short fade before: that is what the owner judges.
- **Kept or changed on purpose.**
  - 0.9 s to open and 0.6 back, where the prototype takes 1.6 and 1.1.
  - The library stays where it is and gets darker. In the prototype its parts slide away and the book's colour fills the screen; here you see at every moment where the book will go back to.
  - On the first page of a comic or a PDF the cover doesn't turn: under it would lie the same picture. It dissolves while it grows.
  - On a black page the leaves are a little lighter than the page. In the prototype they are light paper and turn black at the end.
  - The leaves carry the title and grey lines, not the book's words: they are not known yet.
  - Manga opens from the other side when the reader is set to Right to left. The mark a file carries for it (ComicInfo) isn't read by the app, so such a file opens like any other comic until you set the direction once.
  - Opened from a search result, a book rises from its cover on the shelf under the search, if it is on the screen.
  - From the book page the cover rises from there. The same cover also stands in the pile behind the page, and stays there.
  - The space around a PDF page while it opens is near-black, as in the reader itself. It was the app's ground.
- **Found by running it, fixed.** The cover came back blank: Android throws away the drawing of a layer that no frame shows, so the film draws it into nothing while it can't be seen. The cover appeared mirrored for a moment before it stood upright, because the whole book is turned and the board's own angle doesn't tell which side you see. A dark frame stayed in the pile where the cover had been. A tap on another cover while a book was closing opened the closing book again; now only a tap on the book does.
- **Looked at,** in a build ten times slower: EPUB, comic and PDF on the phone, EPUB and comic as two pages on the tablet, both ways, in Paper and Graphite; Right to left; the book page's Read; Back while it opens; a tap on a closing book; High Contrast and animations off (the fade).
- **Not checked:** how smooth it is, which only the owner's devices can tell; a real swipe back (the emulator is Android 13, so the steps of the gesture were sent by hand); TalkBack by ear; a link, Recents or a notification as the way in; a server's book on a slow line.
- **Android checks.** Together with slice 5 from `main`: all unit tests (2,522, 46 skipped, none failed), detekt and lint pass, without a new baseline entry.
- **App tests before the version:** `LoopReaderReviewTest`, `LoopReaderCompletionTest`, `UnifiedReaderAppFlowTest`, `LoopCoverPileTest`, `LoopLibraryPileTest`, and the walks `reader` and `resume`. No new app test was written.

## A cover slips into its details

27 December 2026 · [The plan from here, stage 5](../../../plans/LOOP_NATIVE_PLAN.md#the-plan-from-here) · Built on Android for the tablet; a phone already opened the details out of the cover. The rules are in [AppSideSheet](../../system/project/components/AppSideSheet/README.md), the [prototype](../motion/index.html?idea=detail) is its drawing. Pictures: `output/captures/loop-cover-details/Compare.html` in the working tree.

- **What it does.** The cover you touched, in the pile, in the grid or on a list's page, leaves its place and lands at the head of the details. Closed, or dragged away, it flies home.
- **Different from the prototype on purpose.** There the cover stands above the title and the text comes up over its lower edge like a pocket. Here it keeps its place beside the title, where the details of a book have been since Loop's book page: more of the page is in view without scrolling.
- **Found by running it, fixed.** The details of a Kavita series showed the server's cover, the first issue, while its stack in the grid shows the one to read next: in flight the picture changed. The details now show the same stack. "In your lists", "More in this series" and "Remove" stood 5 to the left of the rest of the panel. On the phone the soft shadow of every sheet lay over the top of the page, in the sheet's size, instead of around the sheet: Material slides a sheet inside a frame that stays at the top of the window, and the shadow was drawn around that frame. When a book's details closed, it darkened the page for a moment. It now rides with the sheet, so the page behind an open sheet is a little lighter than before.
- **Looked at,** on a landscape tablet at a tenth of the speed: from the pile, from the grid, a series, closing with the cover scrolled away, a drag that is let go, and Read from the details (the book opens from there as before). On a phone: the details open and close as before.
- **Not checked:** how smooth it is on the owner's tablet, and TalkBack by ear.

## Lists as folders

27 December 2026 · [The plan from here, stage 4](../../../plans/LOOP_NATIVE_PLAN.md#the-plan-from-here) · Built on Android, awaiting the owner's review. Open `output/captures/loop-lists/Compare.html` in the working tree (phone and landscape tablet, Graphite and Paper, beside the [prototype](../motion/index.html?idea=lists)). The rules are in the design system: [AppListFolder](../../system/project/components/AppListFolder/README.md) and [ListsScreen](../../system/project/components/ListsScreen/README.md); the numbers for the iPhone are `listFolder` in [tokens.json](../../system/project/tokens.json).

- **The drawer.** Every list is a folder in the colour of its first book, with its name, one line and three real covers. On a phone they lie in one pile and slide over each other; on a tablet each place has its column. Finished is the last of your lists. An empty list is a quiet surface with three outlines.
- **Opening.** The folder you touch grows to the whole screen, its covers and its name fly to their places, the sheet with the books comes up. Back is the same way in reverse, and a swipe back moves it with the finger. With animations off it simply changes.
- **The page.** The colour of the first book at the back, the books on a sheet in front. All that Lists could do is still there: search, sort, kinds, What Lists shows, New, the editors, moving, adding and removing books, selecting, the servers' lists and the offline states.
- **Kept or changed on purpose.**
  - The pile keeps four edges at most. The prototype's grows by 8 for each list: with 40 lists it would fill half a phone. So only the folders on the screen and five under them exist, 400 lists cost what 10 do, and no number is needed from which the drawer gives up the overlap.
  - On a phone All has no headings, because a folder's line says where the list lives. The rows that ended with See all are gone; the tabs do that.
  - The reading order under way is one slim row, not a card: the page it leads to shows the rest.
  - The search field stays under the title, and results, Read through, Hidden and the picker for several lists stay rows.
  - A name may take two lines. With larger text a folder's height and the distance to the next one both grow, by 64 at double size and evenly up to there, so the words never run under the next folder.
  - An empty folder is the plain raised surface with a hairline, the outlines of three books and "Empty · Your lists"; no colour, the same shadow as the others.
  - On a phone the servers' lists lie in the same pile: pinned ones first, then yours with Finished last, then each server's, the ones opened lately first. On a tablet each place has a column with its heading.
  - Under a tab (Your lists, a server) Recent and the main list are piles of their own, each with its heading. There are no letter headings between folders; a letter on the strip brings its first folder to the front.
  - Finished's stars are under the books on its page, not on the folder.
  - A list you open keeps its place in the drawer until you leave Lists. By "opened last" it would jump to the front while its page is open, and Back would lead somewhere else.
  - The folder's corners become square as it nears the edges. The prototype's grow from 26 to 46 on a phone, for a screen with round corners: the iPhone keeps that.
  - The page keeps the Library's cover size, so on a phone the first books are two or three in a row, as you set it.
- **On the iPhone** (27 December 2026, awaiting the owner's review; open `output/captures/loop-lists-ios/Compare.html` in the working tree) the same rules and numbers hold. What is different there:
  - At the accessibility text sizes the covers go under the words, a folder is as high as its content and the folders no longer overlap.
  - The page has the Library's two layers since the same day; open `output/captures/loop-list-page-ios/Compare.html` in the working tree. An iPhone and an upright iPad: the header stands still, the sheet goes over it, the bar takes the name. An iPad on its side: the pile, one row over the covers and one line under it. Different from Android: + for Add books stays in the bar; the pane hides to the Library's bar, not to a strip; beside the rail the colour begins under the clock, so the clock is dark on the pale page in Paper; the pile has no Read button, you tap the book, as in the iPad's Library.
  - Edit and "Keep the next 3 downloaded" are in the page's ⋯ menu, so the header holds only what you read.
  - On its way the name stays inside the growing window. The prototype lets it run ahead, which in Paper puts white letters on a pale page.
  - The swipe from the edge also ends selecting, and leads from one place back to all lists.
  - The Lists title had almost no room above the search field; the list came to rest past its own top space.
- **The page got the Library's layers** the same night. Open `output/captures/loop-list-page/Compare.html` in the working tree.
  - On a landscape tablet the list's books lie in the Library's pile beside the covers, and the pane folds to the strip. On a phone and an upright tablet the header stands still and the sheet goes up over it. An empty list shows the outlines of the covers to come.
  - The Library lends its parts through one door, `LibraryBooksBeside` (pile, slide, strip, the row over the covers) and `observeLibraryDock`; nothing was copied. `LibraryBesideFrame` gives the page its columns, its row (`Commands`) and the row while books are picked (`Selection`).
  - The names of lists were in Android's own font; they are in Manrope now, on the folder and on the page (`AppListFolderDefaults.nameStyle`).
  - Ten times slower the opening showed four faults, all fixed: the strip over the rail and the clock took the colour before the page got there, the name crossed the dark colour in dark letters, and a pale edge stood around the folder at the end (`flightWindow`).
  - On the way: while books are added to a list on a tablet, "Adding to …" stands where "All comics" was squeezed onto two lines; the keyboard of a search leaves when a list opens; the clock stays readable over the selection bar; the header calls a book begun when the Library does, after its first page.
  - Looked at on the PC's Android 13, tablet across and upright and phone, in Paper, Graphite and High Contrast, and on the phone at 1.5 times the text. **Not checked:** a list that holds series in the running app, TalkBack by ear, and how smooth it is on the owner's tablet.
- **Found and fixed: a folder that wasn't there.** After a jump to the end of the drawer one folder could be missing and stay missing, now and then. Compose gives all layers one shared scope. While a folder that was laid out ahead of time read how far the drawer is scrolled, a hidden folder could be laid in between, and its transparency stayed behind in the scope. So a `graphicsLayer` block that reads state must read first and then write every value, also the ones that are "still at their default". In four logged runs this happened five times, and every folder was drawn. `LoopListsDrawerTest#noFolderIsMissingAfterAJump` looks for the gap.
- **Android checks.** The full unit suite (2,439 tests, 46 skipped, none failed), detekt and lint pass, without a new baseline entry. On an Android 13 emulator `LoopListsDrawerTest` passes at phone and at tablet size, and the walks `catalog` and `write` pass on the phone. **Not checked:** TalkBack by ear, High Contrast in the running app, the largest text sizes, and the owner's own devices.
- **App tests before the version:** `LoopListsDrawerTest`, `LoopListsOverviewTest`, `LoopListsReviewTest`, `LoopListEditorTest`, and the walks `catalog` and `write`.

## Search, filters and sort

26 December 2026 · [The plan from here, stage 2](../../../plans/LOOP_NATIVE_PLAN.md#the-plan-from-here) · Built on Android and iPhone, awaiting the owner's review. Open `output/captures/loop-search/Compare.html` (Android, phone and landscape tablet) and `output/captures/loop-search-ios/Compare.html` (iPhone beside Android and Loop) in the working tree. The rules are in the design system's [Filters](../../system/project/components/LibraryFilters/README.md), [Search](../../system/project/components/AppSearchPanel/README.md) and [Sheets](../../system/project/components/AppSideSheet/README.md) pages.

- **Filters** opens in Loop's order: reading status as three columns, then genres as pairs of covers, Library and Format as chips, then one row per longer section with what is picked in it. The captions "Which books" and "What kind" are gone, and so are the language check rows on the first page. The covers beside the title are the books you would get.
- **A long section** (authors, series, places) has larger rows with three covers and the count. Series say how many you have read. Length has two large numbers over bars and a thin slider.
- **Search** shows your last six books with how far you are. Results are larger, with the same words ("71% read"), an arrow and hairlines. A tag or a genre that fits is a row with its covers, in place of a chip.
- **Nothing left, no matches:** one look everywhere, a large title, one sentence and the way back.
- **Covers that were letters.** A cover was only fetched once the Library's grid had shown that book, so Search and Filters could stand there with letters. They fetch what is missing now.
- **Sort and display** has the same headings, choices and spacing as the rest. A saved filter shows its name in the reading serif, what it asks for line by line, and how many books it finds.
- **Back on a tablet** closes an open filter page, then the Filters pane, then leaves the Library. Before, it left the app while the pane was open.
- **Sheets come from their edge,** in the whole app: from the bottom on a phone, from the right on a tablet, on Loop's springs. The page behind steps back with round corners and follows your finger when you drag the sheet away, from about a fifth of the way on; the rows arrive just after the sheet. A sheet over a sheet pushes the lower one back. The book page on a phone is the exception: it opens out of its cover and stays still under Add to list. The dimming stays at 22% without blur. With animations off a sheet only fades. Over an open book, and in High Contrast, the page stays still.
- **Even spacing in Filters** (item 2 of the [polish plan](../../../plans/UI_POLISH_PLAN.md)): every section ends in the same space, and seven literal paddings left the design baseline.
- **Kept or changed on purpose.**
  - The books change with every tap, so a range has Done where Loop has "Apply range"; it applies when you let go of the handle. Four plain lengths (Short to Very long) stand above the exact pages.
  - Places are ordered by size with share bars, and periods stand on a timeline. Long lists keep the letter rail of the Library. An order you set in Settings › Filter chips still wins over Loop's.
  - "Showing 8 of 36 books" stays under the title of Filters. On a phone "Save as list" appears once something is picked.
  - Search keeps "Show all 14 in All books" and at most three tag rows. On a tablet it opens at its button, not in the middle, and shows six recent books in one row, so that they stay in sight above the keyboard.
  - Sort keeps the order of its options, Cover size and Cover shape.
- **On the iPhone** the pages, the order, the words and the counts are Android's; the Kotlin tests write the cases that the Swift tests check. `AppTileGrid`, `AppCoverStack` and `AppLetterGrid` are gone here too. What differs, on purpose:
  - Search stays a page, with its field at the top.
  - The page behind a sheet comes to rest under the clock; at the top of the screen, as on Android, its edge cuts through the clock. Page and sheet are drawn once and moved by the system on one clock, so nothing is laid out while they move, and the page takes touches again as soon as a sheet starts to leave.
  - Reduce Motion gives a short fade. The page also stays still with Increase Contrast, not only in High Contrast.
  - The four lengths stand in one row or two by two. While the number pad is open the number of books stands above Done, because the pad covers its usual place.
  - A suggestion from a section you have hidden works: the pick gets its chip. On Android such a suggestion is not offered.
  - A letter rail in a low window shows every second or third letter and still reaches all of them.
- **Found on the iPhone by running it, fixed.** Dragging a sheet away with the finger on a button also pressed the button: a drag from the sort list turned the order around. The released app has this fault. After a number was typed in Length, the Library's bar could end up under the clock (never in `main`).
- **Put off here, fixed on Android on 27 December 2026, still open on the iPhone:** a series can say "All 1 read" for an unread book when Format is filtered; a genre spelled with different capitals shows 2 books and finds 1; Short and Very long together show no pick, but still hide books without a page count. On Android the suggestion from a hidden section, which did nothing, is not offered any more.
- **iPhone speed.** With 10,000 books and 5,000 authors, in a debug build on the Mac, the first version of this change held the main thread for 50 ms when Author opened, 124 for one pick and 52 for a letter in a search; now it is under 3 ms, and the work is done beside it. On an iPhone 17 simulator Sort opens and closes at 13–17 ms a frame, and every sheet closes at about 17. **Filters opens less smoothly than before:** 15–20 ms a frame at first, 25–35 in the last third, when its covers fill the screen; without covers it was 15–20 throughout. Keeping the page still, dropping the fade of the rows and dropping the shadow changed nothing, and the app is almost idle meanwhile, so it is most likely the simulator's drawing. Judge it on the owner's iPhone.
- **iPhone checks.** The whole package passes outside Codex's sandbox (4,128 tests in 28 targets, no failures, the 9 long-known theme differences). A second Codex session reviewed the change ([19 findings](../../../../ios/reviews/loop-search-4-review.md): 15 fixed, 3 put off, 1 left as designed). On an iPhone 17 simulator (iOS 27.2) `testCatalogFacets`, `testCatalogAlphabet`, `testZZWalkSaveFilters` and `testEpubSheets` pass. Every page was looked at in the running app: Graphite, the main ones in Paper and with accessibility text, plus a sheet dragged half way, a sheet over a sheet, Reduce Motion, Increase Contrast and a library that was only just connected. **Not checked:** a real iPhone, VoiceOver by ear, High Contrast in the running app, the largest text sizes, the docked panel on an iPad, Set in and When outside rendered pictures.
- **Found on Android by running it, fixed.** On a phone a sheet that closed while the keyboard was up left its dimming behind and did nothing: Material keeps its sheet above the keyboard, so it is "down" at the keyboard's top edge (`BottomRise` in `BottomSheetMotion.kt`). Never in `main`.
- **Android speed.** Opening is as quick as before. With 5,000 books, on the emulator at phone size, three runs of seven openings for each build: the first picture of Filters after 93–99 ms (before 95–100), of Sort after 67–84 ms (the same). The moving page has a small price: of the first 36 steps a sheet skips 5.6 on average in Filters (before 5.1) and 4.8 in Sort (before 4.2). The first version skipped about 8 and 6, because the page and the sheet are two windows and one late frame made each wait for the other. So the page now rests at 80% of the way and moves in every second frame. How it feels on the owner's tablet is not measured; if a sheet ever feels heavy there, `stepsBackForSheets()` in `UnifiedReaderRoute.kt` is the one line that moves the page.
- **Android checks.** The full unit suite (2,320 tests, 45 skipped, none failed), detekt and lint pass. The nine app tests of `LoopCatalogTest` and `LoopFacetTest` pass on an Android 13 emulator at phone and at tablet size; two of them had fitted only one of the two sizes, and `showAllFromRecentUsesFullCountAndCloses` no longer expects "Show all" with nothing typed. Drag, Back and Close were tried by hand on Sort, Downloads, More options, the source picker, a book, New list, Add to list over a book and both Journal sheets on the phone, and on Sort, a book, New list, Add to list and the Journal sheets on the tablet; with animations off on Sort and the Journal. Looked at in Graphite and Paper at both sizes, and at 150% text on the phone. **Not checked:** High Contrast and TalkBack in the running app, the sheets of an open book, tag sort and the update dialog (they use the same shared sheet), and the owner's own tablet.
- **Seen and left,** the same in `main`: with a hardware keyboard on Android 13 the thin keyboard strip takes every Back while a text field has the cursor, so Search closes with its × or a tap beside it. With the on-screen keyboard Back closes the keyboard, then Search. Faults of the Library's heading menu that the iPhone session found (a pick in a hidden section shows no chip, a finished series opens empty) are not part of this step; they were [fixed on their own](../motion/LIBRARY_BUILD.md#slice-1-on-iphone) on 26 December.

## Settings and sources

25 December 2026 · [Finishing plan, step 3](../../../plans/LOOP_NATIVE_PLAN.md#finishing-plan) · Built on Android and iPhone, released in 0.53.0, awaiting the owner's review. **The Codex review of the iPhone part is still open;** the owner had it merged without waiting ([brief](../../../../ios/reviews/loop-settings-review-brief.md)): Claude wrote that Swift, by the owner's choice, while Codex was out of usage. Open `output/captures/loop-settings/Compare.html` in the working tree. The rules are in the design system's [Settings page](../../system/project/components/SettingsScreen/README.md).

- **A server's page.** The source's mark and address, the library with its covers, then the actions as rows: Sync now, Fast sync (Kavita), Cached covers, Reading defaults. The row menus and the form that opened in place are gone.
- **Pages instead of sheets.** Edit account, Cached covers and Reading defaults open over the server's page, with Back to it. Leaving Edit account without reconnecting puts the saved server back.
- **Cached covers** shows the last run as a figure, a fan of covers and a meter, then each cover that failed with its reason.
- **Adding a source** is one page frame: what it is on one side, what you do about it on the other, one column on a phone. Connecting, a failure, the first sync and the arrived library all use it.
- **Reading progress sync** lists books with their covers and says an upload error in plain words, with Details for the raw one.
- **Source order** has place numbers and the source's mark. **Licences** say what each part is. **Version** says its state first ("Up to date", "0.13.0 is available").
- **Opened pages** have a 28 sp name beside Back on a phone; a long name or larger text shrinks it before anything is cut.
- **Kept from the app, on purpose.** The status dot on source rows, the drag handle beside the arrows, the system's file picker, Show and Hide in words on the password, one Keep button for all books that left the server. Cached covers never shows a size, because the app does not know it.
- **A fault fixed on the way.** A half-typed address in the account form could leave the library saying the server isn't connected. Now the saved server comes back however you leave the form; turning the device keeps what you typed.
- **On the iPhone** the pages are the same, in one column. Found by running the app and fixed: quick typing in the server form lost letters, the server's page could keep showing the sign-in form after Back, and at the largest text size words broke in two. The first of these is in the released app too. The Settings tab, tapped on Edit account, left an empty page; now it shows Settings. **The app could freeze for good** when a page closed while its covers were loading; 0.52.2 has this fault too, and the fix is a commit of its own (`34ade99a`).
- **On both,** Reading defaults no longer leaves the server's page during a sync or after one that failed.
- **iPhone checks.** The whole Swift package passes (4,024 tests in 28 targets). Of the walks of the running app against a test server, 16 passed on the final code; 2 failed because of the test setup and a busy Mac and were not repeated, and 2 were not run ([list](../../../../ios/reviews/loop-settings-swift.md)). The scenes were looked at in the running app on a simulator: Graphite, and the main ones also in Paper, High Contrast and at the largest text size.
- **Android checks.** The full suite passes (2,267 unit tests, 43 skipped, none failed) with detekt and lint. On an emulator (Android 13), 22 on-device tests of adding a source, the account, import, downloads, app updates, tags and notices pass at tablet and at phone size, and 8 walks against a test server at phone size. Every page was looked at in the running app, on the tablet and the phone: Graphite, Paper, High Contrast, and text at 1.5 to 2 times. A sync of 35 series, a batch of 37 downloads and a restart in the middle of it worked. The owner's tablet and TalkBack are not checked.
- **Found by running it, fixed.** Resizing the window with little room for a cover's menu crashed the app (the released app has this fault). A server's own fault showed its raw text ("503"). Volumes of one series looked the same in Downloads, because the title was cut before the number.
- **Seen and left,** for later: the Settings list returns to its top after a page you opened from further down, and Back from Settings on a tablet leaves the app. Both are the same in `main`.

## Journal

25 December 2026 · [Finishing plan, step 3](../../../plans/LOOP_NATIVE_PLAN.md#finishing-plan) · Built on Android and iPhone, awaiting the owner's review. Open `output/captures/loop-journal/Compare.html` in the working tree. The rules are in the design system's [Journal page](../../system/project/components/JournalScreen/README.md).

- **Light.** Every panel has its own dark light, the same in every theme (`LoopLight`), with text colours that go with it. In Paper the panels stay dark on the light page. High Contrast draws them black with an outline.
- **Order.** Reading time across the page, the days beside Ratings over Pages, What you read beside Finished, then the year's Reading time by month beside Most read. The group headings, the summary band and the chips "Time by title", "Stacks" and "By category" are gone: each panel leads with its own figure, and See all or Details opens the same sheets.
- **Better than the mockup, on purpose.** The days read are brighter the longer you read and always clearly brighter than empty ones. Pages and time by month are curves that stop today. The hour scale uses round steps (4h, 2h, 0). Times are written out. Covers replace the long list of rows.
- **Empty states.** A new journal and an empty period show one lit panel with the outline of a day's hours, instead of text at the top of an empty page.
- **Phone on its side.** The period stands beside the menu button; before, the button took a row of its own.
- **Code.** `JournalStatsContent` was one function of 170 lines. The period choice (`JournalSelection`), the panels of a period (`JournalPage`) and the empty states are now apart, and nine entries left the module's detekt baseline.
- **Scrolling never rates a book.** On both platforms a swipe up or down that began on the rating stars used to set a rating (sent to the server for Kavita and Grimmory books), and on the iPhone a swipe that began on the hour chart did not scroll the page. Both faults were in the released app. Now the first ten points decide: sideways picks an hour or a rating, up or down scrolls. The stars in Book details and on the Finished screen use the same code.
- **Android checks.** The full suite passes (2,257 unit tests, 43 skipped, none failed) with detekt and lint; 107 of them are the Journal's. 12 on-device tests of the Journal and 6 of the rating stars pass on an emulated tablet (Android 13). Seen in Graphite, Paper and High Contrast on a landscape tablet, and in Graphite on a phone upright, on its side and with text at 1.3. The on-device walkthroughs that need a test server (`LoopJournalListsWalkthrough`, `LoopInstalledCatalogWalkthrough`) follow the new panels but were only compiled. TalkBack and the owner's tablet are not checked.
- **iPhone checks.** 182 Journal tests and 211 tests of the shared interface pass (9 long-known theme differences). A second Codex session reviewed the change and found 14 problems, all fixed ([review](../../../../ios/reviews/loop-journal.md)). On an iPhone 17 simulator (iOS 27.2) with a year of sample reading I looked at a month and a year, five of the sheets and the book page in Graphite, the month and its sheets in Paper, and the month at the largest text size. High Contrast and OLED were only seen as rendered pictures. Running the app showed what the pictures could not: black book pages, uneven title heights, the two swipe faults above and titles split inside words at the largest text. All are fixed. Three Journal walkthroughs pass on the simulator. A real iPhone and VoiceOver are not checked.

## EPUB notes, translation and recovery

25 December 2026 · [Phase 3.5 and 3.6](../../../plans/LOOP_NATIVE_PLAN.md#phase-3--epub-reader) · Built on Android and iPhone, awaiting the owner's review. Open `output/captures/loop-epub-35/Compare.html` in the working tree: before, now and Loop for 20 scenes. The rules are in the design system's [Opening, notes and recovery](../../system/project/components/ReaderStates/README.md) and [Translation](../../system/project/components/ReaderTranslation/README.md) pages.

- **Notes.** A note's text sits straight on the sheet, no box inside the box. After Go to note a pill, "Back to page 3", stays at the bottom for as long as you are among the notes, in the dock's place or just above the dock; it was a message that left after six seconds. A note opened from the notes still leads back to the text; before, that lost the page you came from.
- **Page count.** What is left counts from the last page you can see: "3–4 / 11 · 7 left", and "1–2 / 2 · 0 left" on the last spread, which said "1 left". The dock reads 100% there too. A phone on its side shows one column, and the line now counts one page there; it said "1–2 / 7". Loop has no such line, so this is the owner's to veto.
- **Translation.** The card at the word sits on the same surface as every other panel and stands clear of the handles and the system's Copy menu. On a phone on its side it opens beside the word, where it used to cover it. On Android the handles are the selection's own blue, not the platform's teal. "Translate with" replaces "Provider". When a language must be downloaded or a translation fails, the way forward comes first, and another service or app below it. The language list keeps its height while you search, and the status bar stays hidden. On the iPhone one word used to open a sheet that could cover it, and the languages were a small menu; it now has the same card and the same Choose language sheet as Android, searchable by a language's own name.
- **Opening.** The cover stands alone while a book opens. After 600 ms the words say what is taking time, with Back under them. The reader's bar no longer flashes up over a book that opens at once.
- **Recovery.** A missing or damaged file, a signed-out server and a server that doesn't answer share one screen: two columns from 840 wide, one centred column below, and one button named for what it does. Signed out offers Reconnect everywhere, and it opens the server's own sign-in. When the session ended while the reader was opening a book it also said Try again, which could not work, and on the iPhone Reconnect led to the server's settings page. The head is the round Back and "Reader" of every opened page, not an empty reader bar.
- **Finished.** On Android tablets the card takes the cover's colours; phones keep Loop's neutral sheet. A finished list writes its reading time out, "3 h 45 min".
- **Better than the mockup, on purpose.** One word translates in a card beside it, so the page stays readable; Loop opens a sheet. The full translation keeps the original above it. Copy stays in the system's own menu. The note is marked with a quiet wash, not the browser's yellow. The wide Finished card keeps its two columns, and a finished list stays a sheet at the side.
- **Finished opens on the next turn.** The owner's choice on 25 December 2026, as in Loop; until then it opened as soon as the last page came into view. The last page stays open to be read. A tap or a swipe onward finishes the book, in Scroll a pull up from the end does, and ✓ in the dock still does. A swipe counts only when one finger comes down on the last page and moves at least 48 on, so the swipe that reaches that page never closes the book. Leaving on the last page still marks the book finished, as before. Seen on an emulated tablet and phone in Slide, Curl and Scroll, and on an iPhone simulator in pages and Scroll; the full suites pass (2,270 Android and 4,022 Swift tests). Right-to-left books and enlarged fixed-layout pages are covered by code and unit tests only, not looked at. PDF always worked this way.
- **Comics follow the same rule.** The owner's choice the same day. The last page stays open; the next tap or swipe finishes, and in Scroll a pull up that begins at the end of the strip. The pull that brings the end up only stretches it. A finished comic closed with × or Back stays on its last page, and the next turn opens Finished again. Two older faults showed up on the way and are fixed. On iPhones with a notch or Dynamic Island the strip did not know its own end: it stood at the bottom of page 4 and said "3 / 4". On Android in Curl a swipe on from the last page that ended on the left also turned a page back behind Finished. The cause was wider: on Android any swipe that nothing took counted as a tap where the finger lifted, so in Curl a swipe back on the first page turned forward, and a swipe up or down near an edge turned a page. A finger that has moved is no tap now, as on the iPhone (`ComicsReaderGestures.kt`, `ComicPageTapTest`). Walked on an emulated phone and landscape tablet and on an iPhone simulator, in Slide and Scroll, on Android also in Curl, right to left (by hand, phone) and through a reading order of two issues (phone). The full suites pass (2,273 Android and 4,024 Swift tests), with detekt, lint and both builds.
- **Known, not fixed.** On the iPhone's Finished sheet the cover's shadow is solid black and cut off at the top and left (`JournalFinishedScreen.swift`, `AppBookType.coverShadow` drawn without opacity inside a clipping scroll view).
- **Android checks.** The full suite passes on the final code (2,263 unit tests, 43 skipped, none failed) with detekt, lint and both builds. The five on-device classes of the reader pass on an emulated phone (23 of 23, Android 13) and on a landscape tablet (22 of 23: `LoopRecoveryTest.retryUploadsAndMoveFiltersIndependently`, a Settings test, failed there before this change too). Looked at in Graphite, Paper at 1.3 text and High Contrast, on a tablet, a phone and a phone on its side. Two of the walkthroughs assume a taller window than a phone on its side and stop early there.
- **iPhone checks.** The whole Swift package passes (4,013 tests, no failures beyond the recorded known issues). On an iPhone 17 simulator (iOS 27.2) the seven reader walks for selection, notes, translation and files that can't open pass on the final code, and the walks against a test server (signed out, server away and back, a damaged download, Finished to the next issue) passed. Looked at in Graphite, Paper at the largest text size, Increase Contrast and on its side.
- **Not checked.** Codex reached its usage limit, so the last iPhone fixes were written and reviewed here, without a second reader. The one-page count for Spread on an iPhone on its side is built but not seen. TalkBack, VoiceOver, real downloads from the translation services and the owner's own devices are not checked.

## Shared look

24 December 2026 · [Finishing plan, step 2](../../../plans/LOOP_NATIVE_PLAN.md#finishing-plan) · Awaiting visual review. Open `output/captures/loop-shared-2/Compare.html` in the working tree. It shows version 0.52.0, the revised app and Loop for each screen.

- **Text.** `docs/design/system/project/tokens.json` holds Loop's sizes, line heights, weights and letter spacing. Both apps read their styles from it. On Android the family maps the named weights to Loop's (510, 560, 690, 780 and 800).
- **Icons.** `AppIcons` names the meaning and `LoopIcons` holds the drawing, generated by `native-glyphs.cjs`. The Material Symbols drawables are gone. More is ⋯ on both platforms. The phone dock uses Loop's list and clock, the tablet rail its stacked pages and open book. Sort and rule fields have their own icons: author, date, clock and issues.
- **Rows and groups.** Settings rows and form groups sit on the ground between hairlines. A selected row has the 13% accent wash, a 16-unit radius and the accent on its title and icon. In Blueprint, Terminal 95, VHS Night and Panel Pop the small grey text on that wash fell below 4.5:1, so `mutedOnWash` adds some ink. A test covers every theme on every surface.
- **Panels.** Panels use Loop's soft surface, 6% ink over the canvas.
- **Follow device.** It now means Paper by day and Graphite by night, and switches live. Wallpaper colours are a separate theme on Android 12 and later. A reader who had Follow device on keeps it and sees the new colours.
- **Empty top bars.** Journal and Settings no longer show an empty glass bar on the tablet while content scrolls.
- **Android checks.** All 2,220 unit tests ran (43 skipped, none failed), with detekt, lint and the debug build. On an emulated landscape tablet (Android 13) I compared Settings, Theme, a source account, Journal, Library, Filters, Sort, Downloads, Library options, Lists and list pages with Loop in Graphite, and Settings, Theme and Journal in Paper while the device switched between light and dark. After that run the phone dock icons changed and the drag handle went back to 40 dp. The kit, navigation, settings and app tests passed again. Android phones, other themes on every screen and a real tablet are not checked.
- **iOS checks.** The whole Swift package passes (3,926 tests, no failures beyond the recorded known issues). A second Codex session reviewed the change and found 11 problems, all fixed ([review](../../../../ios/reviews/loop-shared-look.md)). On an iPhone 17 simulator I compared Library, Sort, Settings, Theme, Lists and Journal with Loop in Graphite and looked at the Settings pages, a list page and a comic. The Settings accessibility audit and walkthrough passed. Two older UI tests fail for reasons outside this change: `testListsVisibility` looks for a "Date added" button that the list page already called "Sort", and `test7LibraryAccessibility` needs an imported file. A real iPhone, VoiceOver and Increase Contrast are not checked.

### Fixes after the UX review

25 December 2026 · A [review of the whole step](reviews/shared-look-ux-review.md) on both apps found 25 things, judged by "good design and UX come before a 1:1 match". Its first table says what became of each. The larger changes:

- **Library.** Captions carry ⋯ and the rating, so covers are never written over. On the landscape tablet the toolbar becomes the selection's tools in place, so nothing moves under the finger. Sort shows its order ("A–Z", "Newest first") and a second tap reverses it. Books that can't be opened offline fade to 60%.
- **Search** looks in the whole source, whatever the filters hide. **Filters** use names, and values and sections keep their place and dim when they would leave nothing.
- **Panels** open under the bar that holds their button, on its side.
- **Lists.** Picking books for a list survives a change of source. An empty list is one invitation with cover outlines. Buttons are at most 360 dp wide on wide windows.
- **Settings.** Every page has its name, one text edge and one hairline edge. An unreachable server is said in plain words, with the raw error behind Details.
- **Readers.** ✓ shows only on the book's last page. The three Android readers share Loop's reader glass. A comic's page is near-black in every theme, so its bars are dark in every theme.
- **Portrait tablet** has the dock and no ☰.
- **Differs from Loop on purpose:** ⋯ in the caption, no ⋯ on the small shelf, the sort's direction, the dark comic bars in light themes, a stronger empty check circle on light themes.

- **Android checks.** All 2,257 unit tests pass (43 skipped), with detekt and lint; the on-device tests compile but were not run. Two detekt baselines were re-keyed for changed signatures, and Library's shrank from 197 entries to 179. Every item was looked at on an emulated tablet (Android 13) in Paper and Graphite, upright and on its side, some at font scale 1.3 and in High Contrast, plus Library, Search, Settings and selection in two phone sizes. The last two changes, the steady order of filter values and the stronger empty check circle, are covered by tests and were not looked at. TalkBack and the owner's tablet are not checked.

- **iPhone checks.** The whole package passes (4,001 tests in 28 targets) and the app builds. Looked at on an iPhone 17 simulator, iOS 27.2, mostly in Paper: Library, filters, sort, search, Settings, sign-in with an unreachable address, Theme, Lists, adding books, and the three readers. Library, Lists and Settings were also seen at the first accessibility text size. Offline covers and picking across two sources need a server, so tests only. VoiceOver, landscape and a real iPhone are not checked.

## Continue reading spacing

21 December 2026 · [Phase 1.2](../../../plans/LOOP_NATIVE_PLAN.md#first-review--library) · Awaiting physical device review. Open `output/captures/loop-card-12/Compare.html` locally. Compare *Семья вурдалака* at 1%, chapter 1 of 13, with the full author name Алексей Константинович Толстой.

The title block and author are separated by 10 pt on iOS, 10 dp on Android and 10 px in [Loop](../screens/Yabai.html?view=library&mode=graphite). Leave at least 12 units between the last author line and the chapter or page. The native cards allow a third author line when needed. The prototype now lays out these elements in sequence and measures the landscape card before positioning the shelf.

The 390 dp emulator reported gaps of 4 and 0 dp before, then 10 and 12 dp. On the 390 px Loop phone, the chapter previously started 20.5 px before the end of the author block. It now starts 12 px below it. The comparison also covers the iPhone 16 Pro Max simulator, a 375 pt content width, enlarged text, a 360 dp Android phone and both Loop tablet orientations.

The recordings use local fixtures with the native reading card and the same cropped jacket in Chrome. The iPhone fixture simplifies the toolbar and catalog. The comparison videos align scroll gestures and compress emulator delays. Original recordings are linked in the gallery.

## iPhone shelf tabs

20 December 2026 · [Phase 1.3](../../../plans/LOOP_NATIVE_PLAN.md#first-review--library) · Awaiting visual review on a physical iPhone. Open `output/captures/loop-shelves-13/Compare.html` locally. The recordings use the native SwiftUI shelf and shelf browser in a simulator test host with Loop artwork and the reported counts of 16, 21 and 154. The surrounding catalogue and navigation are omitted.

On the 440 pt iPhone 16 Pro Max simulator, XCTest reported the right edge of Finished at 392.3 pt before the fix and 337 pt after it. See all begins at 379 pt in both cases. A 13.3 pt overlap became a 42 pt gap between tap areas. Each button is 44 pt high at the default text size.

The shelf header measures its labels and counts in the space left by See all. It reduces horizontal padding first. Counts fit beside the labels at widths of 375, 390, 402 and 440 pt. At 320 pt the counts sit under the labels. At accessibility sizes See all has a separate line. The narrow samples use constrained widths on the same simulator. The covers still scroll independently of the heading.

The [Loop Library](../screens/Yabai.html?view=library&mode=graphite) shows In progress and Finished. [Reading shelves](../screens/Yabai.html?view=next&mode=graphite) adds Up next. The app keeps direct access to Up next. The close-up video shows switching to Finished and back at half speed. The full sequence compares both routes to Up next. XCTest verified the native selection and the 21-item shelf after tapping See all. The simulator build and 87 focused Swift tests passed. Android was unchanged.

## Backgrounds and visual depth

**iPhone delivery · 20 December 2026.** The installer built Release 26 from a clean checkout of `b0b404a5`, verified signing and the provisioning profile, updated build 25 in place and read back build 26 from the paired iPhone. Visual approval and physical motion checks remain open.

20 December 2026 · [Phase 0.5](../../../plans/LOOP_NATIVE_PLAN.md#phase-05--backgrounds-and-visual-depth) · Awaiting visual review. Open `output/captures/loop-depth-05/Compare.html` in the working tree. Compare build 25 source (`4672a0fa`), the revised app and the [Loop prototype](../screens/Yabai.html?view=text&mode=graphite&paper=Black). Motion covers Text → Spacing → Page → Done, Filter and Sort, and opening, scrolling and closing Book details. On the tablet, switch between the full screen and panel close-ups.

| Graphite reading settings on Black paper | Before | After | Loop |
|---|---|---|---|
| iPhone 17 · 8% → 80% down the panel | `#23232A` → `#23232A` | `#1B1C21` → `#101214` | `#1B1C21` → `#101214` |
| Android tablet · 8% → 80% | `#26282A` → `#26282A` | `#1B1C21` → `#101214` | `#1B1C21` → `#101214` |
| Mean absolute channel difference from Loop · iPhone | 16.11 | 0.03 | 0 |
| Mean absolute channel difference from Loop · tablet | 18.78 | 0.06 | 0 |

The gallery samples 88 clear areas from 6% to 93% of the Text sheet height, 11 logical units inside its left edge. Each sample is the median sRGB color in a 4 × 4 pt or dp box. The maximum difference after the change was one level out of 255 per channel. This measures the background along one line. It excludes text, controls, shadows and the rest of the screen.

The Book details header also stayed the same color before and after scrolling. A 4 × 4 sample at screen coordinates (14, 108) on iPhone measured `#1C1D22` in the revised app and `#1C1C22` in Loop. At (738, 74) on Android it measured `#1C1D21` and `#1C1D22`. At the same horizontal positions and a height of 484, all four measured `#101214`.

- **Surfaces.** Sheets start with 70% raised color over the canvas and fade to the canvas at 46% along a 168° slope. Reader tabs have a separate 167° gradient. Edges and shadows move with the panel, and the light stays in place when content scrolls. The tablet rail has a subtle highlight. Docked filters remain flat. The app canvas, cover lighting and reader paper remain independent.
- **Platform choices.** The native reader keeps tabs at a stable height. Native overlays retain the single 22% dim layer without blur from 0.4.1. Loop varies height and backdrop by screen. OLED and High Contrast keep solid native surfaces and stronger edges. Paper reverses the light transition.
- **Evidence.** The gallery covers 12 Graphite states on an iPhone 17 simulator and the same 12 on a landscape Android 13 emulator. Android also shows Paper, OLED and High Contrast. The iPhone simulator stalled on the first theme change. The reader shows the same chapter of Glass Meridian. Book details uses a long Kavita title on iPhone and Glass Meridian on Android and in Loop. The revised iPhone clip begins with Quick actions already open. The videos align equivalent actions and hold settled frames between steps. Dropped frames under load limit timing comparisons. Physical device performance remains unverified.
- **iOS checks.** The simulator build, primary capture runs and 50 focused Swift tests passed. Tests cover gradient placement, shadows, solid theme fallbacks and the pinned header while scrolling. OLED and High Contrast still need visual checks on iPhone.
- **Android checks.** All 634 unit tests passed. The emulator passed 10 reader checks and 9 Book details checks. The final compact Android reader shadow adjustment passed the debug build, shared UI tests and Detekt. It does not affect the tablet recording and still needs a phone check.
- **Comparison checks.** The native palette check passed for 11 app palettes and five reader papers. Chrome verified 27 states, 163 local links, playback, frame stepping and tablet close-ups. The gallery fit widths of 390, 768 and 1480 pixels.

## EPUB typography and paper

20 December 2026 · [Phase 3.4](../../../plans/LOOP_NATIVE_PLAN.md#phase-3--epub-reader) · Awaiting visual review. Open `output/captures/loop-epub-34/Compare.html` in the working tree for 34 states and two motion sequences per platform. The baseline includes the local Phase 3.3 changes. The main walkthrough compares the same chapter with the [live Loop reader](../screens/Yabai.html?view=epub&mode=graphite&paper=Black). The extra native checks use a styled book, different app themes and larger text. Choose **Motion** to play the steps side by side or **Overlay** to compare placement.

| Glass Meridian · Chapter 5 · approximate image measurements | Before | After | Loop |
|---|---:|---:|---:|
| iPhone 17 · Text / Page panel heights in pt | 533 / 533 | 516 / 516 | 516 / 367 |
| Android tablet · Text / Page panel heights in dp | 602 / 602 | 514 / 514 | 514 / 322 |
| iPhone · width of “Chapter 5” in Sans at 100% → 150% in pt | 69.0 → 154.7 | 71.7 → 107.7 | 74.7 → 111.0 |
| Android · same label in dp | 67.0 → 100.5 | 89.5 → 134.5 | 74.5 → 111.5 |

- **Text.** The 13 font choices have previews. Custom starts at 1.45 line height, a Small paragraph gap and no indent. Text size moves in five percentage points from 50% to 200% and line height in steps of 0.05 from 1.10 to 2.20. Existing sizes up to 240% survive until the reader changes size. The publisher test restored the book’s monospaced text, centered italic title and indents. Switching back recovered the custom preferences.
- **Scale.** On iPhone the old WebKit path applied scale twice. At 150%, the measured width ratio went from 2.24× to 1.50×. Loop measures 1.49×. The Android WebView now loads the app’s Manrope file for Sans. The APK includes the font as both an Android resource and a web asset. On the wide single page the base body size is 20 px alongside Loop’s 20.32 px. Loop uses a separate 16 px chapter label while the EPUB uses a regular paragraph. The iPhone’s default Georgia heading wraps one line earlier than Loop’s browser serif.
- **Paper.** All five paper and ink pairs match the Loop tokens. Changing the app from Graphite to Paper kept Sepia on iPhone and Black on Android. Both platforms restored the same screenshot after reopening at Sans 150%, Wide margins, Sepia and hidden page numbers. iPhone reopened from Library. Android recreated the reader against the same test store. Loop resumed within the same browser session.
- **Passage.** In a longer chapter the Android WebView kept its page offset when scaling, losing the passage. The paginated preview now tracks the first visible line through reflow. “An island appeared between them” stays on screen at 150%. On iPhone the line beginning “There were thirty of them” remains visible. Both platforms reproduce the original screenshot byte for byte at 100%. See `compare/tablet-passage.png` and `compare/iphone-passage.png`. The Android walkthrough starts on the first page of the chapter and precedes this fix and the Contents checks.
- **Android navigation.** Compact settings worked at 720 × 320 and 800 × 360 dp. The broader reader suite caught a crash while revealing the active Contents row in a short window. It now requests scrolling on the next layout pass. The 100% tablet test also caught a chapter jump where the book moved but the title and progress stayed on the previous chapter. The continuous reader retries the location update when the chapter returns after WebView measurement.
- **Motion.** Phase 0.4.1 keeps the native tabs stationary with a single 22% dim layer. Loop changes panel height to fit each tab. Readium paginates large text while Loop scrolls inside the excerpt. The recordings shorten waits and hold settled frames to line up actions. They do not measure physical device performance.
- **Checks.** The simulator build and 269 focused iOS tests passed. Android debug and test builds, Detekt, 250 unit tests and ten emulator tests passed. The palette check covers 11 app palettes and five papers on both platforms. Checked 34 gallery states and 180 local links in Chrome, including playback and resizing at 390, 768 and 1480 pixels. Physical devices, assistive technology and a wider range of publisher styles still need review.

## EPUB pages and spreads

20 December 2026 · [Phase 3.3](../../../plans/LOOP_NATIVE_PLAN.md#phase-3--epub-reader) · Awaiting visual review. Open `output/captures/loop-epub-33/Compare.html` in the working tree. The baseline includes the local Book details changes. The gallery compares that build, Phase 3.3 and the live [Loop reader](../screens/Yabai.html?view=epub&mode=graphite&paper=Black). Use **Motion** for page turns and layout changes, **Overlay** to compare placement and **Stack** for full-width tablet pages.

| Glass Meridian · Chapter 5 on Black paper · distance from the top | Before | After | Loop |
|---|---:|---:|---:|
| iPhone 17 · first visible text in pt | 108.7 | 88.7 | 89.7 |
| iPhone 17 · center of page number in pt | 819.7 | 842.3 | 841.7 |
| Android tablet · first visible text in dp | 61.0 | 89.0 | 89.5 |
| Android tablet · center of page number in dp | 772.2 | 772.8 | 767.8 |

- **Pages.** Both readers have illustrated Auto, Scroll, Page and Spread choices, Slide and Curl controls and a centered page number with the remaining count. A range appears when the two columns have distinct publication positions. Scroll keeps the agreed text-only view. Native progress at the start of Chapter 5 is 40%. Loop uses 50% and assigns a page to each excerpt. Text size and wrapping still differ. Review typography in 3.4.
- **iPhone.** Auto keeps a single page in the short landscape window. Explicit Spread puts the text into two columns. An excerpt can continue across both. The simulator rotated between 402 × 874 pt and 874 × 402 pt. The Loop comparison resizes its phone view and some text extends below the frame. The outer landscape margins now accept page turns.
- **Android.** At 1280 × 800 dp, Auto can show facing pages. Readium renders adjacent chapters together when each fits a single column. Longer documents keep their own pagination. Taps and Slide swipes both turned 5–6 → 7–8 → 5–6. The swipe commits on release. Previous skips two chapters only for a pair already visited. Checked the final pair 9–10 and saved completion. The gallery crops the portrait window to the book area and links to the full emulator screenshots.
- **Passage.** Page → Spread → Scroll → Page returned byte-identical starting and ending screenshots on each platform. Android used to move from 25% to 50% of the extended chapter. It now returns to 25%. On iPhone the line beginning “By noon” stays visible and returns to the top of the original page. See `compare/passage.png` and `compare/iphone-passage.png`. In the separate Arabic book, left-edge taps advance and right-edge taps return on both platforms. Loop has no matching Arabic scene.
- **Checks.** iOS simulator build, 219 EPUB tests and nine UI guardrails passed. Android debug and test builds, Detekt, 248 unit tests and nine emulator tests passed. Checked 33 gallery states and seven motion clips in Chrome at widths of 390, 768 and 1480 pixels. The two main reels compare Before, After and Loop. The separate Android swipe clip compares two iterations within 3.3.
- **Review limits.** The recordings align actions and shorten some waits. Rebuilding the reading surface can briefly hide text. The iPhone clip keeps the reloads visible. Simulator, emulator and browser captures cannot establish device frame rates. Check physical page turns, selection across columns, larger text, screen readers and real library books before closing this phase. Phase 3.2 and Book details still await review.

## Book details

20 December 2026 · [Phase 2](../../../plans/LOOP_NATIVE_PLAN.md#phase-2--book-details) · Awaiting visual review. Open `output/captures/loop-book-2/Compare.html` in the working tree. Each of the 14 states compares the local Phase 1.7 build, Phase 2 and the rendered [Loop prototype](../screens/Yabai.html?view=book&mode=graphite) on both devices. In Motion, switch between the opening and scrolling sequence and Add to list. The gallery supports frame stepping, speed changes, the full tablet screen, and a draggable overlay for stills.

| Glass Meridian · approximate screenshot measurements | Before | After | Loop |
|---|---:|---:|---:|
| iPhone · jacket height in pt | 240 | 237 | 238 |
| iPhone · Continue height in pt | 52 | 56 | 56 |
| iPhone · Continue top in pt | 857 | 853 | 876 |
| Android tablet · jacket height in dp | 300 | 294 | 294 |
| Android tablet · Continue height in dp | 52 | 56 | 56 |
| Android tablet · Continue top in dp | 652 | 647 | 704 |

- **Reading.** The upright jacket and serif title share the opening row. Progress and read status sit above the available actions. Continue shows the known page, with the full position available to assistive technology. A serif synopsis and linked metadata scroll above the pinned action. Back steps through related titles. Close returns to Library.
- **Lists and issues.** Add to list identifies the destination on each row and shows the position of a book in a reading order. Series details show partial offline availability and separate Direction and Open as choices. A cached issue opens Downloads from On device. Removal stays separate. Search within the series by title or number.
- **Devices.** iPhone 16 Pro Max simulator, iOS 27.2, 440 × 956 pt at 3×. Android 13 landscape emulator, 1280 × 800 dp at 2×. The book grid matched its original position after dismissal on both. System Reduce Motion on iOS and zero animator scale on Android were also exercised. Additional captures show larger text and the compact Android layout.
- **Verification.** Android debug and test packages built. Detekt and 840 JVM tests passed. Eleven emulator checks passed with motion enabled and again at zero animator scale. The compact capture used 140% type. Checks for series controls, issue browsing, cancellation and confirmed removal passed on rerun. The iOS app built and 57 focused checks passed after the last route change. A navigation test verified that a series survives an issue refresh, opening a related issue and returning to the same grid. The native tests checked the related cover after Back within 2 pt and the Library cover after dismissal within 1 pt.
- **Method.** Both native runs used production views with synthetic catalogue and list data, Graphite styling and Loop sample artwork. Video clips align equivalent actions, trim pauses and hold settled frames. The simulator, stepped Android test clock and Chrome recorder can skip frames. Use the clips for visual review only. The gallery includes source frames and individual recordings. The cut timings and capture harnesses are in the local `edit/` folder.
- **Differences to review.** Keep the approved dim backdrop and native cover motion. Loop slides and fades the panel. Native safe areas and the Android taskbar lift the footer. iPhone stacks three or more metadata links vertically to avoid overlapping touch targets. Loop packs them into the available width. The native catalogue sorts Glass Meridian second in its series. Loop places it first. Sample lists and supported source actions vary. Comics use Kavita in the app. The Android baseline sample cached issue 1 and included an extra All books heading. The revised sample caches issue 2 to demonstrate On device. The gallery also links to the same issue before download.
- **Open checks.** Review the 14 states and transitions. Verify physical-device timing, interactive cancellation, rotation and VoiceOver or TalkBack focus. Check list persistence and sync with a test server. The comparison stops at confirmation for the local PDF.

## Library motion and recovery

20 December 2026 · [Phase 1.7](../../../plans/LOOP_NATIVE_PLAN.md#first-review--library) · Awaiting visual review. Open `output/captures/loop-library-17/Compare.html` locally. Before is the working build after 1.5–1.6. After adds 1.7. The gallery pairs both with [Loop](../screens/Yabai.html?view=library&mode=graphite). Each platform has three videos covering scroll and return, retry without a cache, and reconnect with cached books. The 27 still comparisons include both empty and loading states.

| First cached cover from screen top | Before · Offline → Checking → Online | After · Offline → Checking → Online |
|---|---|---|
| iPhone 16 Pro Max · 440 × 956 pt · 3× | 232 → 232 → 192 pt | 192 → 192 → 192 pt |
| Android 13 landscape · 1280 × 800 dp · 2× | 200 → 200 → 98 dp | 98 → 98 → 98 dp |

- **Recovery.** With no cache, the captured error screens offer a single Try again action. The loading grid uses a softer surface. Empty states follow the prototype’s type and action sizing. With a cache, the status sits beside the source where it fits on iPhone and in the joined catalogue toolbar on wide Android. Both keep the books visible during retry. Review those differences against Loop, which places the badge over the reading card and temporarily replaces the books with placeholders.
- **iPhone.** Long press → Book page now uses the selected cover as the origin. The book panel lays out while its transparent host mounts, then animates when the host appears. Dismissal requests accessibility focus on the original book. Both simulator walkthroughs returned to the same position within each run (x16, y407.33 pt with motion and x16, y382.67 pt with Reduce Motion). The build and 732 focused Swift tests passed with nine previously recorded theme issues.
- **Opening timing for review.** [Loop](../screens/flows/shell.js) moves the panel 12 px over 190 ms. For the larger cover zoom, the iPhone build uses 320 ms on entry and 190 ms on dismissal. The regular comparison aligns menu selections and shows the wait for the native presenter. The quarter-speed clip aligns the first visible panel movement. The simulator dropped some frames. The separate Reduce Motion recording shows no zoom.
- **Android.** Both emulator tests passed with normal motion and with the animator duration scale set to zero. Back restored the exact grid tile bounds and keyboard focus on More actions. The retry test checked cached cover bounds, loading semantics and the local import callback. Debug builds, Detekt and 295 JVM checks passed.
- **Method.** Graphite, Large covers and default text. iOS 27.2 used 36 Kavita titles for scrolling and a separate native Library fixture with six Grimmory titles for recovery. Android used 12 titles. Loop used 36 illustrated titles in Chrome. The videos align equivalent actions, trim pauses and hold settled frames. The iPhone cached retry clips start with a one-second hold of each Offline screenshot. Responses are simulated and Android uses a stepped Compose test clock. These clips show visual behavior only.
- **Open checks.** Review the native menu and badge placement, cached retry behavior and the approved 22% backdrop against Loop. Verify VoiceOver, TalkBack, real outages, gesture cancellation and performance on physical devices.

## Library controls

20 December 2026 · [Phase 1.5–1.6](../../../plans/LOOP_NATIVE_PLAN.md#first-review--library) · Awaiting visual review. Open `output/captures/loop-library-15/Compare.html` in the original working tree. The local gallery compares commit `d736e5ea`, the working builds and the rendered Loop prototype in 11 states. All use Graphite, Large covers and standard text. The apps use generated covers. Loop uses 36 illustrated Grimmory titles.

- **iPhone.** On an iPhone 16 Pro Max simulator (iOS 27.2, 440 × 956 pt, 3×, 36 Kavita titles), scrolling past the grid heading removed Sort and display from More. Both entry points now share screen state. The screenshots before opening More and after dismissing Sort were identical. Selection puts the grid directly under the pick count in the unfiltered Library. Filtered results keep their scope visible. After a further fix to Back to top, the selected first book and all pixels below the status area matched the pre-scroll view.
- **Android.** On the Android 13 landscape emulator (1280 × 800 dp, 2×, 12 titles), the grid begins at x504 instead of x512. The 219 dp Filter and Sort group keeps its width with one applied filter. Docked Filters puts Save as list in the header and Clear all beside the choices. The first cover kept its bounds through opening and closing Filters. The gallery labels the earlier preview recording. The two docked screenshots match the final build.
- **Checks.** Both debug builds passed. The full serial Swift run reported 3,874 tests with nine known theme issues. One Search assertion failed in parallel and passed both in isolation and in the serial run. Four iPhone 17 UI regressions passed, including large text and Sort after scrolling. Android passed 295 Library and UI component JVM checks, Detekt and three emulator tests covering the catalogue, shelves and source rail.
- **Review next.** The app replaces the iPhone dock with selection actions while Loop shows both. Compare that difference, the extra native metadata and the Android taskbar inset. Check rotation into stacked content, larger Android type, screen reader focus and physical devices. See [1.7](#library-motion-and-recovery) for motion and recovery.

## Sheet stabilization

**Build 23 · Direct Library buttons, 20 December 2026.** The owner reported sliding dimming on iPhone 16 Pro Max. Build 22 passed More → Sort but the direct Filter and Sort buttons above the grid used a separate presentation path. On the matching simulator, the first 5% drop in the green channel across four samples of the bright card spanned 93–100 ms on four openings. The dim layer now belongs to the presenting window, outside the moving modal. All four samples crossed the threshold in the same recorded frame on each retry. Close, swipe, outside tap, Details, Downloads and More → Sort → Back passed. Three Swift targets completed 726 tests with nine previously recorded theme expectations and no unexpected failures. The installer verified build 23 on the paired phone. The owner confirmed that the direct Filter and Sort openings now look right on iPhone 16 Pro Max. See Phase-0.4.1/Filter-Sort/Compare.png and the two recordings beside the local gallery.

20 December 2026 · [Phase 0.4.1](../../../plans/LOOP_NATIVE_PLAN.md#phase-041--sheet-stabilization) · iPhone build 22 installed and verified in place. The update includes the local changes following build 21. The Android debug APK built successfully.

- **iOS motion.** Sort and display opens inside the existing More sheet. Back returns to the menu. The book zoom applies only to the foreground. An iPhone 17 Simulator recording shows a stationary backdrop. A 137 pt drag at the top of Book details dismissed it. Empty Downloads produced identical screenshots before and after an upward pull.
- **EPUB.** In a 402 × 874 pt window the tab row stayed at y = 442 pt across Text, Spacing, Page and Layout. The Font chooser returned to settings. An upward drag expanded Contents. The grabber then tracked a single 580 pt pull through the collapsed position to dismissal. Chapter 5 stayed visible.
- **Android.** Short windows reclaim the space previously reserved for hidden bars. At 720 × 320 dp, Text settings and three complete chapter rows fit. At 800 × 360 dp, Page settings and four rows fit. On the 1280 × 800 dp tablet, opening Details → Add to list → New list held the same cover sample at 83.3 versus 106.7 before opening. The background stayed at 22% dimming through all three levels. Back restored the Library.
- **Regression coverage.** Eight Swift test targets ran 1,618 tests with nine previously recorded theme expectations and no unexpected failures. Android passed 554 focused JVM tests and Detekt for the six affected modules. EPUB instrumentation passed at 720 × 320, 412 × 875 and 1280 × 800 dp. Unit and source checks cover interrupted dismissal, Journal confirmation sequencing, protected validation and wide panel sizing. Local evidence is in Phase-0.4.1/index.html next to the Phase 0.4 gallery.
- **Remaining.** Check drag smoothness on physical devices, Android predictive Back cancellation, interrupted Search, live DeepL validation, Journal removal on device, iPad and accessibility settings. The installation check confirms the signed build number.

## Unified sheets and overlays

20 December 2026 · [Phase 0.4](../../../plans/LOOP_NATIVE_PLAN.md#phase-04--unified-sheets-and-overlays) · [Sheet guide](../../system/project/components/AppSideSheet/README.md) · [Loop Contents](../screens/Yabai.html?view=chapters&mode=graphite) · [Loop settings](../screens/Yabai.html?view=text&mode=graphite)

- **Decision.** Loop varies its backdrop between Library, Contents and reading settings. Yabai now dims the background by 22% without blur for modal sheets. One presenter per platform owns the surface, outline, handle, insets and dismissal. The dock, floating reading bars, docked tablet filters, alerts and system pickers retain their own behavior.
- **Reader.** On iPhone the old settings sheet left a 34 pt strip of black below it. The new sheet reaches the last pixel, as does Contents. Android compact windows already reached the bottom. They now use the same header and handle for both panels. On Android tablets, Contents opens at the leading edge and reading settings at the trailing edge. Fonts stays within settings. The footnote and translation panels also use the shared presentation.
- **Review.** Open Phase-0.4/Compare.html beside the exported plan. It includes the original Loop screens, native captures and before/after views. The book is Glass Meridian, Chapter 5, Graphite theme and Black paper. Loop shows Done and the app applies settings immediately with Close. Font controls, chapter percentages and Library fixtures still differ.
- **iOS checks.** The iPhone 17 Simulator passed three walkthroughs covering the reader, Library, Sort and OLED Reader. With Continue reading hidden, More fit its four actions in 402 pt. Closing More restored the Library. The final build also passed the 192-item Library regression. With Continue reading hidden, the first cover kept its position within 1 pt after visiting Journal and again after Downloads → Browse library. Both reader sheets returned to the original passage with identical pixels. The Swift package run passed 492 tests across 79 suites. One Android-only activity restoration case was skipped. The header image regression allows a maximum difference of three levels per 8-bit channel for antialiased glyphs and checks the total difference across the header.
- **Android checks.** All 208 focused unit tests passed across EPUB (130), shared components (47) and translation (31). Changed modules passed Detekt and the debug builds succeeded. All nine EPUB instrumentation tests passed at both 1280 × 800 dp and 402 × 874 dp on the same Android 13 emulator. The checks cover panel placement, bottom clearance, active chapter and progress after dismissal. Back from Fonts restored the previous screen pixel for pixel. Android OLED coverage is a palette test.
- **Nested presentation.** A child modal reuses the existing backdrop. The final nested-dialog changes were checked with component tests and builds after the reader captures. The emulator sessions covered Fonts within settings. Verify a separate second modal such as a translation language picker on a device.
- **Gallery.** The offline comparison includes 37 views across three window sizes. It passed desktop and mobile checks for switching, zoom, keyboard navigation and before/after controls. The 71 embedded screenshots match the exported originals.
- **Remaining.** Review dismissal speed and transitions on physical devices. Larger accessibility sizes, screen reader focus, right-to-left layouts, keyboard and reduced motion need a full walkthrough. Verify real footnote links and translation flows separately in 3.5. Build 20 on iPhone predates this implementation.

## EPUB controls and Contents

20 December 2026 · [Native plan](../../../plans/LOOP_NATIVE_PLAN.md#phase-3--epub-reader) · [Loop controls](../screens/Yabai.html?view=chrome&mode=graphite) · [Loop Contents](../screens/Yabai.html?view=chapters&mode=graphite)

- **3.2 implementation.** Tap to reveal the book title, chapter number and title, settings, Contents, percentage, seek slider, position count and Finish. The bars overlay the book. A second tap or scroll hides them. The iPhone uses a bottom sheet and the landscape tablet uses a 440 dp left panel. The current row has a highlighted title and book icon.
- **Progress for review.** Loop shows 50% for Chapter 5 of 10. Both native apps start at 40% because four of the ten documents are complete. Progress uses the EPUB location so the percentage can change within a chapter. The slider previews the destination while dragging and seeks on release.
- **Walkthrough.** In Glass Meridian both readers opened at 5 / 10. After scrolling, Chapter 5 remained active at 44% on iPhone and 43% on Android. Choosing Chapter 6 moved to 50% and 6 / 10. Seeking into Chapter 8 landed at 74% on iPhone and 70% on Android. The header, highlighted chapter and position agreed. On each device the book, controls and Contents captures matched their respective saved frames byte for byte after reopening. Loop can retain the prior scroll offset after a jump, so the Chapter 6 reference starts from the top of Chapter 5.
- **Nested headings.** Nested Meridian has nine top-level chapters and ten documents. Its sixth document is a subsection of Chapter 5. Both lists indent the long title, wrap it and select the child. The compact header truncates it.
- **Verification.** Both debug builds passed. iOS passed 207 EPUB tests, nine design checks and two simulator walkthroughs. Android passed 130 EPUB unit tests, 44 component tests, Detekt, UI checks and eight emulator tests including completion persistence. The Phase 3.1 book-only starting frame is unchanged on each platform.
- **Review.** Open Phase-3.2/Compare.html alongside the exported plan. Captures use Graphite with Black reader paper on an iPhone 17 Simulator in portrait and Android 13 tablet emulator in landscape. The bars can cover part of the text while visible. Check physical devices, larger type, right-to-left layouts and nested links within a single document separately. Pages and spreads follow in 3.3, typography in 3.4 and the existing completion sheet in 3.6.

## EPUB continuous reading

20 December 2026 · [Native plan](../../../plans/LOOP_NATIVE_PLAN.md#phase-3--epub-reader) · [Loop reference](../screens/Yabai.html?view=scroll&mode=graphite)

- **3.0 baseline.** The same ten-document Glass Meridian sample started at Chapter 5 in both apps. The iPhone had a 102 pt top inset and a 74 pt bottom inset. On the tablet the 56 dp strips at each end remained even with numbers disabled. A vertical swipe could not leave a short Android chapter.
- **3.1 implementation.** On iPhone the existing continuous scroll view spans the window. Chapter boundaries and book-end clearance move with the text. On Android a bounded window of neighbouring Readium views moves together under a single drag. Existing paged and fixed-layout paths remain separate.
- **Interaction decision.** The owner requested book-only reading with progress and menu controls on tap. Both platforms hide the page count in reflowable Scroll, including when page numbers are enabled for paged books. Open the controls to see the progress slider, percentage and page number. Start scrolling or tap again to dismiss.
- **Verification.** Both debug builds passed. The iOS run passed 205 EPUB tests and nine design checks. The simulator tracked Chapters 5 → 6 → 7 → 6 → 5. Android passed 128 EPUB unit tests, Detekt and seven emulator tests. Its recording shows Chapters 5 → 6 → 5. On each platform the reopened passage matched its saved frame, toggling page numbers left the book unchanged, and the paged screenshot matched Phase 3.0 pixel for pixel.
- **Further checks.** On iPhone the existing Finished sheet can appear as soon as the last short chapter comes fully into view. After dismissal the last line is clear. Review when to offer completion in 3.6. On Android the new scroll path depends on the Readium pager hierarchy and measured neighbouring documents. Recheck it when upgrading Readium.
- **Review.** Compare Chapter 5 into Chapter 6 and back on the iPhone 17 Simulator in portrait and Android 13 tablet emulator in landscape. The galleries are saved as Phase-3.0/Compare.html and Phase-3.1/Compare.html alongside the exported plan. Physical devices, larger real-world books and broader accessibility checks remain open. Controls and Contents design are tracked under 3.2.

## Phase 0.3 fidelity review

The local checkpoint `76410b7c` preserves the first implementation and the [review plan](../../../plans/LOOP_NATIVE_PLAN.md#fidelity-pass). The current revision uses the rendered [Loop Library](../screens/Yabai.html?view=library&mode=graphite) and the [interactive specimens](../components/specimens.js). On 20 December 2026 the owner accepted this revision after the installer verified build 18 on the paired iPhone. Android evidence comes from emulators. The flatter iPhone Library controls are acceptable for now. The next priority is the [EPUB reader](../../../plans/LOOP_NATIVE_PLAN.md#phase-3--epub-reader). Library 1.1–1.4 still need screen review and 1.5–1.7 remain deferred.

### Reference and implementation

| Area | Measured reference and revision |
|---|---|
| Artwork | The two apps share all 70 paths from the live icon gallery plus the four shelf and pane states from `updatePane6`. The mast uses 1.85-unit strokes and a 3.4-unit More stroke on a 24-unit viewBox. Most sheet icons use 1.75, catalogue actions 1.9, primary actions 2.1, selection 2.7 and the switch 3. Keep the larger native hit targets. |
| Downloads | The visible toolbar button is stable. In Graphite, five sets of job data produced byte-identical Library captures on each device. The reference uses Queued to show work without a percentage. All 11 palettes override the queue ring. The apps expose current transfer status through assistive technology and Downloads. |
| Jackets | Show one leading mark in priority order, starting with the issue count, then the non-local download arrow, then a completed score. Leave an unscored finished jacket unmarked. Keep the Android trailing action above Tiny and the iPhone context menu. Separate reading progress from transfers. The 3-unit reading strip uses primary on surfaceContainerHigh. |
| Choices | The reference uses an underlined view tab, a separate illustrated layout choice, a 24-unit circular check, and a 47 × 28 switch with a 22-unit thumb. The native controls keep platform accessibility actions. |
| Fields and actions | Compare name, description, search and selected rows in List details. Compare the 52-unit primary, transparent secondary, destructive link, disabled treatment and heading in Actions. The compact notice is an inverse surface with 16-unit corners. Preserve the native timers, dismissal, accessibility announcements and action callbacks. |
| Library | Filter and Sort share a capsule, with separate actions and a 1 × 16 divider. The active tint comes from Loop's catalogue palette. Check phone options as a sheet and tablet options as a panel. On a landscape tablet, Filters occupies the reading side while results remain visible. Review the full filter editor in phase 5. |

### How to check

Run `node docs/design/loop-system/implementation/native-glyphs.cjs --check` and `node docs/design/loop-system/implementation/native-palettes.cjs ios` from the repository root. To regenerate, omit `--check` for the glyphs and append `--write` for the palettes. The native glyph generator reads the prototype's path literals and the shelf direction paths. Review the renderer when its CSS or SVG structure changes. Preserve the independent Loop reference.

For the comparison use Graphite with standard type, 402 × 874 pt on iPhone, 390 × 796 dp on Android phone and 1280 × 716 dp on landscape Android tablet. Use the Android `LoopPrimitivesTest` and the simulator-only iOS host built by `ios/scripts/loop-controls.sh`. Keep the synthetic libraries and sample art consistent between runs. Reference screenshots use two device pixels per logical unit. SwiftUI uses three and Compose uses two.

The Library controls panel combines actual controls with review-only labels, sample jobs and fixed spacing. The sheet panels use test-only host sizes and backdrops. Their entries are separate from the production Library walkthroughs. Check both panels and full screens. Compare the controls within each host, accounting for the visible OS bars, keyboard and different blur behind the panels. The sheets in the test fixtures do not establish full-screen visual approval.

### Verification and remaining differences

- **Reference.** Checked the 70 live glyph paths and four shelf variants, 11 palettes with 15 colour roles, generated component documentation and relative plan links. The prototype is unchanged. The review includes 92 full Loop captures and 130 detail crops with measurements. In the comparison gallery the three-column view uses the iPhone reference. Use the Android phone tab to check Android-specific actions.
- **Android.** 468 targeted unit tests passed across seven modules, Detekt passed on eight and 11 emulator cases passed. The tablet filter heading correction passed a repeat of Library checks. After correcting the arrow and star, 289 Library and component tests, both Detekt checks and the control panel case passed again. The downloaded badge measures 21 × 21 dp and the rating 34 × 21 dp. The rating numeral is about 1 dp narrower. Android keeps the Tiny overflow action below the jacket. The layout choices use equal widths.
- **iOS.** Five iPhone 17 Simulator checks passed, including shelf and grid actions, five densities, large text, selection and the accessible Book actions menu after scrolling. The Swift package run flagged two failures. Restoring the reader header to 64 pt resolved the first and all 308 comic tests passed. The scrolling-title timing check failed twice in parallel, passed alone and passed in the serial run of all 424 Library tests. The 171 YabaiUI tests passed with nine known issues. The timing check remains sensitive to concurrent load.
- **Still open.** Review the typography, segmented widths, sheet materials and insets, Android shelf actions, filters and active states. The iPhone focus capture does not show a caret or software keyboard. The status bar is dark during the hidden-shelves transition. The automated checks used synthetic libraries, simulators and emulators. They did not exercise a physical device, a live transfer or a screen reader. Check pressed, validation, failure and retry states in their owning flows. Review the dock, shelf membership, Continue reading and grid when Phase 1 resumes. These follow-ups do not block the reader.

## 20 December 2026 · Phase 0.3 · Shared components

[Plan](../../../plans/LOOP_NATIVE_PLAN.md#phase-03--shared-components) · [Component examples](../components/specimens.js) · [Library](../screens/Yabai.html?view=library&mode=graphite)

Local changes on `ea7881d7`. Review the shared controls before Library 1.5 and 1.6. Visual approval remains open. The comparison uses the Graphite palette. Loop's Actions, Selections and List details sheets come from the offline prototype at 390 × 844. The Library panel groups actual Loop controls from the toolbar, grid, Select books and loading examples. It combines phone and tablet controls for review. The apps use test-only panels with production controls. The Library screen comparisons use the same devices, sample libraries and densities as 1.3–1.4.

| Component | SwiftUI | Compose | Review |
|---|---|---|---|
| Icons and toolbar | `AppIcons`, `ReadingAction`, `LoopDownloadsButton` | `AppIcons`, `LoopIconButton`, `DownloadsToolbarButton` | Draw the phone section and tablet pane arrows in the direction of the action. Generate iOS paths from the same vector sources. Keep the accessible shelf and transfer labels. |
| Covers | `LoopJacketMarks`, `LoopCoverBadge` | `LibraryCoverMarks`, `LoopCoverMark` | Check light and dark art. Keep transfer status, score, selection and the Android Details target distinct. |
| Actions and progress | `AppButton`, `AppTextButton`, `LoopPrimaryAction`, `AppProgressBar` | `AppButton`, `AppTonalButton`, `AppTextButton`, `LoopPrimaryAction`, `AppProgressBar` | Use a prominent primary action, quiet secondary action and danger ink. Reading progress stays beneath the jacket. Transfer progress belongs to Downloads. |
| Selection and filtering | `LoopViewTab`, `AppSegmentedRow`, `LoopMembershipRow`, `AppSwitch`, `AppChip` | `LoopViewTab`, `AppSegmentedRow`, `LoopMembershipRow`, `AppSwitch`, `LoopFacetButton`, `AppChip` | Distinguish tabs from preferences and multi-select rows. Keep the separate Library shelf selector. Check the filter editor in phase 5. |
| Forms | `LoopNameField`, `LoopDescriptionField`, `AppSearchField` | `AppTextField`, `AppSearchField` | Single-line input, multiline description and rounded search retain separate treatments. Check validation, keyboard and saved drafts with their owning screens. |
| Menus, feedback and navigation | `AppMenuItem`, `AppPanelHeader`, `AppSheet`, `AppToast`, `AppTabBar` | `AppSettingsRow`, `AppPanelHeader`, `AppSheet`, `AppToast`, `SourceNavigationDock` and rail | Reuse existing hosts. Review dismissal, feedback, retry, dock and rail interactions in each flow. The component samples cover only the visible rows and controls. |

**Intentional differences.** In Loop the Graphite toolbar overrides the queue ring. Busy and failed captures look identical. Both apps keep a visible signal. iOS shows a full activity ring and announces the percentage when available. Android shows determinate progress when known. Loop’s Small grid omits an unrated finished mark and displays just one leading badge. Preserve native status information and existing book actions. The review panels group multiple states of the same button for comparison.

**Reproduction.** Run `com.example.unifiedreader.LoopPrimitivesTest` in the Android instrumentation target. For matching artwork copy the six JPEGs from `docs/design/loop-system/screens/base/covers/` to the debug app’s private cache as `loop-<id>.jpg`. Without these images the tests use generated covers. On iOS use `LOOP_DERIVED_DATA=/path/to/derived-data ios/scripts/loop-controls.sh` after building the Debug simulator app. The iOS catalogue is a separate simulator entry point guarded by `LOOP_CONTROL_SPECIMENS`. The app has no new route. For artwork use Loop sample jacket IDs 6, 31, 5, 1, 3 and 9. Run `python3 ios/scripts/gen-icons.py --check` and `python3 ios/scripts/test-gen-icons.py` after vector changes.

**Android checks.** Built the debug app and test APK. All 466 selected JVM tests passed across the Library app subset, Library, shelves, navigation, downloads, UI components and UI theme. Detekt passed for those seven modules. The new contrast test covers 11 palettes, including Panel Pop’s darker selected text. Android 13 emulators passed four panel tests, the phone dock test and the landscape Library test. The tests exercise Downloads callbacks and accessibility descriptions, actions, choices, typing, filtering, menu, shelf visibility and dock behavior. The first phone screen capture timed out during redraw and passed on retry. The native panel host uses a plain Graphite surface. Android menu captures include system bars.

**iPhone checks.** Xcode 27.3 built the app for the iPhone 17 simulator on iOS 27.2. Both Library walkthroughs passed. A repeat of the commands test supplied a clean menu capture. The first package run picked up earlier UI objects for the icon count and rating tests. Rebuilding the UI product resolved those failures and exposed stale size expectations for search and menu controls. The revised tests check the 46 pt search default, the explicit compact override and the 52 pt menu action. All 169 focused UI tests passed with nine known issues. The full rerun against the built products reported 3,842 tests across 28 runs, 34 skips, nine existing theme issues and no unexpected failures. The shared icon generator check and eight generator tests passed.

**Comparison review.** Verified all ten gallery views at 390 and 1440 px, including zoom and native before and after comparisons. The isolated panels show sample data. The switch and some glyphs remain platform-specific. The existing iOS filter checkbox and standalone filter chips also differ from the Android versions. Keep those differences visible in phase 5.

**Library follow-up.** Review the iPhone More popup against Loop’s sheet in 1.5. The scrolled Android phone search hint can truncate the source name. Check the tablet toolbar and filter placement in 1.6. Loop replaces the reading pane with filters, while the app adds a panel to the right of the catalogue. The Android fixture has less filter metadata. Preserve the active filter and navigation state when revisiting that layout. Physical devices, live transfers, exhaustive theme screenshots and assistive-technology walkthroughs remain unverified.

## 20 December 2026 · Phase 1.3 and 1.4 · Library shelves and grid

[Library plan](../../../plans/LOOP_NATIVE_PLAN.md#first-review--library) · [Loop Library](../screens/Yabai.html?view=library&mode=graphite) · [Small on iPhone](../screens/Yabai.html?view=small&os=iOS&size=0)

Local debug builds on `ea7881d7` with working-tree edits. The previous section’s native layout and Continue reading captures provide the baseline. Chrome rendered the offline Loop prototype at the same logical sizes, using synthetic titles, earlier jacket crops and progress. Loop supplies its own system bars and reading estimates. The density series uses the built-in shelf visibility control. The original prototype is unchanged.

| Device · Graphite | Data and default density for this comparison | What to compare |
|---|---|---|
| iPhone 17 simulator · iOS 27.2 · 402 × 874 pt | Three Local titles · Small | Three whole shelf jackets with centred captions, three grid columns, the final row and See all |
| Android 13 phone emulator · 390 × 796 dp | Twelve Grimmory PDFs · Large | Three shelf jackets, two grid columns, Details, long press and dock clearance |
| Android 13 landscape emulator · 1280 × 716 dp | Same twelve PDFs · Large | Four jackets across the reading pane and four across the catalogue |

**Shelves.** Keep In progress, Up next and Finished in that order. The apps omit empty tabs. See all opens the selected shelf and includes the book from Continue reading. The native iPhone strip includes that book. The Android preview omits the duplicate when other books are in progress and keeps the single-book case actionable. Each horizontal strip remembers its own position during tab switches. The phone samples fit three whole covers. Loop uses 135-unit covers and leaves part of the next one visible when the strip overflows.

**Grid.** Read progress below the cover. Android puts Details in a 48 dp target on the jacket and keeps Book actions on long press of that target. The separate selection gesture remains on the cover. On iPhone the context menu and accessibility actions remain available at every density, with a separate quick-actions shortcut on titled cells. The Loop iPhone scene omits that shortcut. The size setting still controls the catalogue and See all independently of the home shelf.

**Metadata.** Up next now identifies the preceding book or comic issue instead of its author. A missing finish timestamp shows Finished. Phone grids retain the selected density as text grows, reducing the column count when needed. Some very long captions truncate visually. The generated cover layout reserves space above the title for Android actions. Docked filters leave enough room for the four small shelf covers to show titles in the landscape fixture.

**Android checks.** The app and instrumentation APKs assembled. The six selected unit-test groups passed 395 tests, including the spacing checks, and targeted Detekt passed. Ten emulator runs covered eight methods. Standard and 135% text used all five grid sizes with a long Cyrillic title. Tests covered independent tab positions, See all grid and list positions, cover actions, returning to the same book, single-item clearance and scrolling an 80-item High Contrast tablet catalogue. The Android browser harness omits the surrounding dock. Early emulator redraw and window-focus failures passed on rerun. The main phone images precede the final adjustment for the single-book hint and very narrow generated covers. The final build passed both affected cases and tablet scrolling.

**iPhone checks.** Six simulator walkthroughs passed across runs, including the dock and last row, the context menu, See all, all five sizes and accessibility text. The initial density walkthrough missed the More menu before Sort and display. The corrected test passed. Small uses two columns at accessibility sizes in the catalogue and See all, keeping words intact in the sample. The first Swift build overlapped the grid change and the compiler did not see the new sizing method. The rebuilt Library and LibraryShelves test targets passed with 424 and 82 tests reported, including six new tests. Four were explicitly skipped, two benchmarks and two device-only checks. The full Swift test rerun with the rebuilt binaries passed with 3,838 tests reported across 28 runs, 34 explicit skips and nine existing known issues. The iPhone fixture has no queued or finished books. Those shelves use package tests.

**Review open.** The offline gallery has 34 verified views including the earlier native screens, matching Loop scenes, all five phone cover sizes and large text. Compare the three-cover phone previews and the extra actions on the native tiles before deciding whether to change them. The toolbar and wider tablet review are next. No physical devices, live servers, real user libraries or interactive screen readers were exercised. Simulator and emulator timings under parallel build load do not establish device performance.

## 19–20 December 2026 · Phase 1 · Library layout and Continue reading

[Plan, sections 1.1 and 1.2](../../../plans/LOOP_NATIVE_PLAN.md#first-review--library) · [Library design](../../system/project/components/LibraryHome/README.md)

The comparison uses local debug builds on `ea7881d7` with working-tree edits. The Phase 0 captures are the baseline. The reference reuses the measured Loop windows and sample data from that comparison. The app preserves saved grid sizes and shows a time estimate only when available. Original Loop scenes use different books.

| Graphite, standard text | Phase 0 | This pass | Loop |
|---|---:|---:|---:|
| iPhone, 402 × 874 pt, header bottom | 395 | 330 | 324 |
| Android phone, 390 × 796 dp, header bottom | 337 | 325 | 324 |
| Android tablet, 1280 × 716 dp, reading card top | 164 | 98 | 98 |
| Android tablet, first grid row top | 176 | 98 | 98 |
| Android tablet, reading card height | 225 | 264 | 264 |

- **Android.** Wide landscape windows combine Search, shelf visibility and catalogue actions in one fixed row. The original toolbar handles narrower windows, larger type, docked filters and connection status. The rail and reading pane remain independent of grid scrolling. The Graphite fixture uses 12 Grimmory PDFs, Large covers and The Salt Orchard on page 66 of 200. The High Contrast scroll case has 80 entries. All Android captures use the native Compose test harness on an Android 13 emulator.
- **Android checks.** All 390 selected JVM tests, five module Detekt checks and ten instrumentation tests passed. The wide Library checks the Search callback and alignment of controls. A separate panel test covers Search itself. Earlier emulator capture and search timeouts passed on retry. Tablet images precede the last phone spacing adjustment. The final APK passed the tablet home and search checks.
- **iPhone.** The iPhone 17 simulator on iOS 27.2 used the same three Local books and Small grid. The live safe area leaves the header six points taller than Loop. The first grid starts at 729 pt. The reading card has no time estimate for Signal Flags in this fixture. A 40 pt glass shape reduced the measured tap target below 44 pt, so the final toolbar uses 48 pt controls. All four native walkthroughs passed, including large text, return from Details, shelf visibility, menus, dock hiding and the final row.
- **Reading card.** The 124-unit phone jacket and 133-unit landscape Android jacket scale down as available width shrinks. Both apps support a stacked layout at large text sizes. The title, byline and location have distinct weights. The position marker is round. The tint follows the actual cover, including generated jacket colours, and neutral artwork keeps a silver or ivory field.

**Swift checks.** The final package run succeeded across 28 targets with 3,832 tests reported, 34 skips and nine existing known issues. Five new tests cover reading-card geometry, large type, long titles, estimated time and jacket colours. A focused scroll rerun also passed after shortening the test drag to avoid overshooting the jacket under load. The pixel and tap-target assertions remain in place.

**Review open.** The two native platforms keep their own safe areas, source controls, selection and navigation. The current book stays in the native shelf. Shelf order, generated initials on small Android jackets, menu placement and grid captions belong to the next review. Physical devices, production account data and live screen-reader operation remain unverified.

## 19 December 2026 · Phase 0 · Library foundations and navigation

[Native plan](../../../plans/LOOP_NATIVE_PLAN.md) · [Phone Library](../screens/Yabai.html?view=small&mode=graphite&os=iOS&size=0) · [Tablet Library](../screens/Yabai.html?view=library&mode=graphite&os=Android&size=2)

The local before and after comparisons use `ea7881d7` with working-tree edits. No release or physical installation. The comparison viewer pairs native captures with a temporary copy of Loop populated with the same book titles, progress, sample jackets, grid density and logical window dimensions. The original scenes keep their own books and status bars. Date and time estimates in Loop are illustrative.

- **Loop.** Library hides the floating tabs and Search after 24 px down, then restores them after 8 px up or at the top. Keyboard focus, High Contrast and reduced motion keep the controls available. The landscape rail stays put. All 16 focused dock scenarios and 32 general walkthroughs passed in local Chrome.
- **iPhone.** Debug YabaiUITests, iPhone 17 simulator on iOS 27.2, 402 × 874 pt at 3×, Graphite, standard text, three Local books and Small covers. The native system glass tab bar keeps the platform’s Search placement. All three shelf jackets fit, with centred captions, and the full-width grid titles can wrap above the action menu. Scroll tracking uses the settled viewport offset so that hiding the bar cannot immediately trigger its return. VoiceOver, Switch Control, reduced motion and High Contrast keep the dock visible.
- **iOS checks.** The Library commands and scrolling walkthroughs passed, including content under the former bar, last-row reachability, upward return and switching tabs. The earlier native Search and tab navigation walkthrough also passed. The two focused regressions for dock direction and tablet shelf height passed in the full Swift suite. Hands-on VoiceOver, physical devices and performance remain open.
- **Android.** Native Compose debug APK `7d29a01c93e5` (SHA-256 prefix), Android 13 emulator at 2× and standard font scale. The fixture has 12 generated Grimmory PDFs, Graphite and Large covers. At 1280 × 716 dp the reading pane leaves room for four catalog columns. At 390 × 796 dp the phone fits three shelf covers, Filters and the current order above the dock. Small placeholder jackets use the existing single-letter fallback. The full dock and Search hide together and return without resizing the grid. High Contrast tablet scrolling used a separate 80-item library.
- **Android checks.** Both debug APKs assembled. All 375 targeted unit tests, five module Detekt checks and five instrumentation tests passed. These exercise the native Library components with test data. Full production routing, physical devices, live servers and interactive TalkBack remain unverified.

**Swift suite.** The final rerun passed across 28 targets with 3,827 tests reported, 34 skips and nine known theme issues. An earlier run had one failure in `SetupImportNavigationTests.cancelAndRetryIgnoreTheOldCompletion`. It passed in isolation and again in the complete run on the same build. No import code changed.

**Review open.** The next Library pass should address the reading card, toolbar height, shelf order, cover actions and differences in tint between generated and real covers. Check motion, accessibility and performance on devices before accepting the screen.

## 16 December 2026 · Library behind the iPhone glass tabs

[Expanded tabs](native/acceptance/iphone/walk113-banner-start.png) · [Partial scroll](native/acceptance/iphone/walk113-banner-partial.png) · [Last row](native/acceptance/iphone/walk113-library-last-row.png)

Commit `12d4b5aa` includes the fix after build 15. The Library header clipped its entire content at the bottom safe area. Letting the scroll view handle clipping kept the title below the toolbar and exposed the covers under the native glass. The previous walk112 Library screenshots show the earlier clipping.

On the iPhone 17 QA simulator, both the scrolling and accessibility sheet walkthroughs passed. A pixel check now looks for the burgundy jacket between the minimized buttons. The final row and Back to top remained reachable. All 25 focused layout, scroll and viewport tests passed. The paired iPhone still had build 15 at handoff.

## 16 December 2026 · Build 15 installed and Android release upgrade verified

[Native walkthrough](native/acceptance/index.html?show=walk112#library) · [Journal](native/acceptance/index.html?show=walk112#month) · [Published Android upgrade](native/acceptance/index.html?show=walk112#version) · [Test record and rollback](native/acceptance/checks.md) · [Measurements](native/acceptance/verified-112.json)

- **iPhone** The paired iPhone 16 Pro Max updated in place from 14 to 15. CoreDevice reported 15, the installer inputs matched the current sources and VoiceOver was off. The development profile expires on 19 December at 20:03:52 MSK. The system Liquid Glass tabs are back by owner request. Journal has animated ribbons, calendar light and interactive hourly bars. The Library field spans the top of the screen until the book scrolls away. Both clients use cover swatches before theme fallback and animate a stronger highlight over neutral covers.
- **Physical checks** Build 14 reproduced the blue-purple field over a black jacket. A ten-second Library trace recorded four short hitches and no potential hangs. VoiceOver focus moved across books after the introduction. The owner could not confirm the speech. VoiceOver was restored after both checks.
- **Regression coverage** The simulator showed a silver and ivory field on a black cover, continuous color during scroll, tab minimization, repeated Search, Journal hour selection by tap and drag, and clearance at the bottom of Library. The banner changed between captures with motion enabled and stayed pixel-identical under Reduce Motion. YabaiKit finished with 3,790 passes, 34 skips and nine existing theme precision findings across 28 targets after a timing-sensitive test was rerun.
- **Android development build** Seven palette tests, both module Detekt checks and three emulator tests passed. The black PNG rendered with silver light. The no-image fixture retained its theme fallback.
- **Android release upgrade passed** A disposable API 33 emulator used the real in-app updater from published 0.49.0 to 0.50.0. The signed APKs matched the public assets. The install identity, library, 75% progress, theme and update preference survived. After a cold start Continue opened page 3 of 4. These releases predate the local Loop work.
- **8.1 remains partially verified** The phone was locked after installation. The personal cover and frame performance on build 15 still need an unlocked run. Audible screen-reader feedback, physical Android checks and the three compact Downloads audit warnings remain open. No release was published.

## 16 December 2026 · Release 14 installed on iPhone

The owner lifted the iPhone installation hold. At 22:01 MSK the installer verified build 14 on the paired iPhone after an in-place update from build 13. The recorded build inputs match the reviewed iOS sources. The development profile expires on 19 December 2026 at 20:03:52 MSK. This verifies installation only. Physical accessibility and performance checks and the Android release upgrade remain separate.

## 16 December 2026 · Acceptance with installation on hold

[Downloads against Loop](native/acceptance/index.html?show=walk111#clear) · [Test record and rollback](native/acceptance/checks.md) · [Measurements and hashes](native/acceptance/verified-111.json)

**No phone installation attempted.** This supersedes earlier instructions to retry Release 14. The last confirmed phone build is 13. Only the QA simulator, host tests and read-only device checks were used. The newest production changes in this pass are in the Android updater.

- **Live Kavita interruption passed on both clients.** A disposable Kavita 0.9.1.4 server served a 211,689-byte chapter. After a disconnect at 65,536 bytes, both clients rejected the short response and recovered a byte-identical file on retry twice. This exercised the actual Android JVM and Swift networking code against a local provider.
- **Android updater** Fixed a lost confirmation during activity recreation, a failed launch that left the app stuck installing and a late cancellation that could break a retry. All 50 updater cases passed. The published 0.49.0 and 0.50.0 APKs passed digest, signature, identity and forward eligibility checks. Android Debug assembly and instrumentation compilation passed.
- **Downloads on iPhone** The title, explanation and Browse library action were fully visible at all 12 text sizes on both iPhone 17 and iPhone 16 Pro Max simulators. Apple Vision independently read all four labels in 24 screenshots. The supplemental compact XCTest audit still reports three warnings, including on a diagnostic sheet with plain system controls. The expanded and accessibility-size audits pass. The raw report remains reproducible. No experimental iOS layout change was retained.
- **8.1 remains partially verified.** CoreDevice reported the iPhone unavailable and there was no connected physical Android device. Hardware speech, gestures and performance need reachable devices. System confirmation, signed Android release replacement and data retention need an actual upgrade after the installation hold ends.

## 16 December 2026 · Headings, Browse library and Android upgrade

[Native comparisons](native/acceptance/index.html?show=walk110#library) · [Browse result](native/acceptance/index.html?show=walk110#focus) · [Test record and rollback](native/acceptance/checks.md)

**Release 14 is ready locally and remains uninstalled.** The in-place installer stopped before writing to the phone. CoreDevice returned 1011 repeatedly, including after the latest rebuild. The iPhone was paired with no USB or wireless connection. Release 13 remains the last confirmed installation. The refreshed Release 14 includes the Browse and heading fixes. Signature, version and paired-device profile checks passed. The input digest is `cc8208a4e08390417ca94030616ac5cf3cb4e23ed9bbb3acc05cc5cd3bd39a86`. Its profile expires on 19 December 2026 at 20:03:52 MSK. Retry the installer with the iPhone connected and unlocked and verify the installed version.

- **Both platforms** Browse library from a series now opens the selected source's catalog. The two native walkthroughs returned to Kavita's five titles. Close preserved the series on iPhone. The Continue reading action now doubles as a heading when there is no separate pane heading.
- **iPhone simulator** The Headings rotor originally skipped Continue reading. The corrected captures show Continue reading, All titles, then Continue reading again. VoiceOver was restored to its original state. The final YabaiKit run had 3,785 passes, 33 skips and no unexpected failures across 28 targets. Nine existing theme precision findings remain.
- **Android emulator** TalkBack now speaks the title and Filters once each and gives explicit open actions for Filters and sort. The [before](native/acceptance/talkback-110-title-before.wav) and [after](native/acceptance/talkback-110-title.wav) recordings use the same resumed book. A real in-place Debug 54 to 55 package upgrade preserved the interrupted queue, recovered the exact archive and opened page 3 offline. The project version stayed at 54. The 236 Library tests, 34 updater tests, navigation regression, six fixture checks and affected Detekt checks passed.
- **Open** The supplemental iPhone compact Downloads audit still reports three unidentified text-clipping warnings. Page sizing had no effect and was reverted. Physical VoiceOver speech and rotor use, device performance, live-provider interruption and the actual release update flow remain unverified. The gallery adds 29 manually inspected frames across nine scenarios and seven emulator audio clips. The wider inventory of 192 Android and 175 iPhone primary captures spans builds.

## 16 December 2026 · Restarted downloads and large text

[Compare the nine scenarios](native/acceptance/index.html?show=walk109#downloads) · [Large-text Library](native/acceptance/index.html?show=walk109#focus) · [Screen reader focus](native/acceptance/index.html?show=walk109#clear) · [Test record](native/acceptance/checks.md)

**Release 14 remains uninstalled.** CoreDevice returned 1011 on repeated attempts. The paired iPhone had no available connection over USB or wireless. The cached Release 14 signature, version and device profile passed verification. Release 13 remains the last confirmed installation. The local fixes below came after Release 14 was built and are separate from that binary.

- **Recovery on both platforms** Stopped each app at 62% of the same download, relaunched with retained data and verified the completed archive byte for byte. Android resumed automatically. The iPhone test account needed a fresh sign-in because its isolated credential store exists only in memory. Both opened the saved book offline.
- **Android** Fixed the disappearing Filters button at 180% text size. Filters and Sort wrap together below the heading when space runs out. At 100% they still share the heading row. TalkBack reached Filters and opened it, then reached Browse library in the separate Downloads check. Both compact walkthroughs passed. The manual connection interruption, Retry and offline reading check passed again.
- **iPhone simulator** Fixed a split Downloads heading and a Browse button overlapping the home indicator at maximum text size. The final strict checks passed at Accessibility Large and maximum text on the iPhone 17 simulator. The iPhone SE also passed at maximum size after scrolling to Browse on both visits. The standard sheet, Filters and Book details walkthrough passed.

The [comparison gallery](native/acceptance/index.html?show=walk109#clear) adds 38 frames across nine scenarios. The inventory of 192 Android and 175 iPhone primary captures spans builds.

**Remaining checks.** The extra clipping audit still reports three compact Downloads warnings without identifying the affected elements. Retain the finding despite the visible labels and passing geometry checks. Installation and readback, physical VoiceOver speech and rotor behavior, hardware performance, live-provider interruptions and the actual release upgrade remain open. The next phone check needs the paired iPhone connected and unlocked. The existing profile expires on 19 December 2026 at 20:03:52 MSK.

## 16 December 2026 · Loading, Book actions and Downloads

[Compare the 13 scenarios](native/acceptance/index.html?show=walk108#quick) · [Accessibility and recovery](native/acceptance/index.html?show=walk108#clear) · [Measurements and limitations](native/acceptance/checks.md)

**Release 14 is built and verified locally.** CoreDevice returned error 1011 before the installer could query the installed apps. The phone is paired with an unavailable tunnel. Release 13 is the last verified installation. The refreshed Release 14 passed signature, bundle version, team and paired-device profile checks. Its inputs match the working tree. The profile expires on 19 December 2026 at 20:03:52 MSK. Retry the in-place installer with the iPhone unlocked and connected, then verify the installed version.

- **Android** Fixed the brief blank covers during image loading. The first card stayed anchored as actual artwork arrived. The larger jacket and serif title now match the hierarchy in Book actions. The final Debug build, test APK, app and Library Detekt checks and 236 Library tests passed. Two local package tests verified refusal and staging without installing a package or granting permission.
- **iPhone simulator** The first card starts at the same origin as the loading group and stays put. Book actions now aligns the larger cover with the header and uses the kit's disclosure rows. Short Downloads queues fit their contents. Large text and VoiceOver open fully. The interrupted download reached 62%, recovered and reopened offline at page 2 of 4. VoiceOver reached Browse library in six focus positions and the test restored the original setting.
- **Launch** With the other builds and test devices stopped, the iPhone Debug simulator averaged 2.900 seconds to first frame and 4.591 seconds to responsiveness in separate three-run samples.
- **Evidence** Added 35 supplementary frames, including before and after comparisons. All 1,404 image paths decoded. The primary inventory still covers 192 Android and 175 iPhone scenes across builds. This pass revisited 13 of those scenarios.

**Remaining checks.** Expanded Downloads, Filters, Book details and the large-text geometry tests passed. XCTest's additional clipping audit still flags three labels at each of two sizes, even though the screenshots show complete text. Retain the finding. Physical iPhone performance, VoiceOver speech and rotor behavior, live-provider interruptions and a real release upgrade are still unverified.

## 16 December 2026 · Release 14 and interrupted transfers

[Compare the six scenarios](native/acceptance/index.html?show=walk107#downloads) · [Test record and limits](native/acceptance/checks.md)

**Release 14 built and verified. Installation is blocked.** The paired iPhone reported an unavailable connection and CoreDevice error 1011 on repeated queries. The installer stopped before changing the device. Release 13 is the last verified installation. The local Release 14 binary passed signature, version, device coverage and source checks. Its profile expires on 19 December 2026 at 20:03:52 MSK. Retry the in-place installer when the iPhone is unlocked and connected, then read the installed version back.

- **Android** Replaced a raw stream error with “Connection interrupted”. The emulator showed 62%, retried a truncated file and restored page 3 of 4 offline after a cold launch. The real Android permission screen opened and returned with permission still off. The test issued no installation request. All 68 Downloads tests passed. The Debug APKs built and Detekt passed.
- **iOS** The Downloads button now owns its progress value. A single tap at 62% opened the sheet without an overlapping accessibility target. Retry completed and page 2 of 4 reopened offline after process termination. The Swift run covered 941 cases with four skips and nine expected theme differences. A separate run passed the opt-in launch benchmarks. The Library sort controls use the mounted theme at all three tested widths. The Search regression check now measures the header and field together.
- **Launch and proof** Six Android cold starts restored the selected tab. On iPhone the direct simulator captures showed books within the first two seconds on relaunch. The XCTest responsiveness measurement averaged 10.078 seconds. Check responsiveness on hardware. The gallery adds 21 views to six existing scenarios. It still has 367 distinct app primary images across builds. The updated index covers 1,369 linked image paths.
- **Still open** Physical installation and readback, spoken VoiceOver and rotor testing, phone performance, interruptions on actual provider infrastructure and release-only updater installation. The medium-height iPhone Downloads sheet still has extra space and the previously recorded raw clipping warning. Keep the existing rollback guidance and preserve user stores.

## 16 December 2026 · Phone install and acceptance checks

[Compare devices and motion](native/acceptance/index.html?show=walk106#library) · [Reader restoration](native/acceptance/index.html?show=walk106#cbz) · [Test record and limits](native/acceptance/checks.md)

**Release 13 installed on the paired iPhone.** The installer read the version back after upgrading build 12 in place. The profile expires on 19 December 2026 at 20:03:52 MSK. The changes from the subsequent walkthroughs are local and are not in that installation.

The full inventory still has **192 Android and 175 iPhone app captures**, including 175 shared scenarios. These counts span builds. The device menu contains supplementary views of the same scenes. The Loop menu provides the tablet designs for Library, Filters, Book Details, Lists and Journal Year.

- **Android** Verified large-text shelf labels, tablet rotation, docked Filters, interrupted reading, the EPUB chapter panel, cover failure counts, series completion and a two-issue reading order. Both cold launches of the local comic returned to page 3 of 4. Debug and test APKs built. Seven Detekt tasks and 205 focused tests passed. A later grid run verified separate 48 dp targets for the last book menu and Back to top at 510 dpi. TalkBack announced the empty result and advanced through [six targets](native/acceptance/index.html?show=walk106#filters) without leaving Filters.
- **iPhone simulator** Fixed a cold-launch race that could leave the restored reader on an error page. A new UI test resumed the exact page and artwork at 24 of 40. Finished now shows a review field alongside the rating. The manual list test followed Read next from a comic into the correct EPUB. The reader, Contents, expanded Downloads, Filters and Book Details passed the focused accessibility audits. VoiceOver moved through four controls in order and was restored to off. System Reduce Motion stopped the background animation. The Swift run passed 752 cases, with four skips documented in the test record.
- **iPad simulator** Checked Library, Filters, a 540-point trailing Book Details panel, Want to read, the book chooser, Lists and Journal at standard and enlarged sizes. Fixed a split word in the reading card and a clipped portrait Journal after rotation. All six final flow and text-size combinations passed. A separate Accessibility Large test verified ambient motion and identical frames with system Reduce Motion enabled. The iPad gallery includes 32 reviewed frames.
- **Both platforms** The [cover meter](native/acceptance/index.html?show=walk106#coverfail) uses actual image request counts, separates them from failed title counts and does not claim a cache size. Both catalog and series walkthroughs passed. [Read next](native/acceptance/index.html?show=walk106#end) opened issue 2 at page 1 of 4.

The gallery links 96 frames from this pass across 18 scenarios. The offline checks verified all 367 distinct app primaries and decoded 1,348 image paths. The disposable simulators and emulator are shut down.

**Limits and next checks.** XCTest still flags clipping at medium height in Downloads. The screenshots show complete labels, and all four frames passed the new size and visibility comparison against the expanded sheet. Physical iPhone speech, rotor behavior and performance, live server interruptions and release-only installation behavior remain unverified. The comparison gallery preserves observed visual differences, including synthetic cover art and the review sync warning. Keep the existing data stores and use the feature-level rollback notes in the [test record](native/acceptance/checks.md).

## 15 December 2026 · Recovery and edge cases

[Compare the installed screens](native/acceptance/index.html?show=walk89#shelferror) · [Before and after](native/acceptance/index.html?show=before#language) · [Per-screen findings](native/acceptance/review.csv) · [Checks and limitations](native/acceptance/checks.md)

**Android 192/192 · iPhone simulator 175/175 · shared 175/175.** This closes the missing phone screenshots in the earlier reports. There are 192 design scenarios, including 17 Android-only updater states. The 367 primary app screenshots are distinct. Coverage records whether a screen was reached and compared with Loop. The findings still describe layout and behavior differences.

- Both apps now distinguish loading from an empty library, keep primary actions reachable, open a separate Reading defaults sheet, group failed cover requests by title and show actionable download and sync recovery. Rejected list edits keep the draft and leave Done accessible. Reader failures distinguish lost connections from rejected sessions.
- Android now has a searchable translation language sheet, a clearer stopping state and a usable first-sync recovery path. The walkthrough reached the populated rating queue and opened issue two from Finished.
- iPhone changes include saved-list editing, Journal, translation controls and error placement. A follow-up series walk exposed a navigation freeze when starting a downloaded issue. The active Library or Series page now owns reader navigation. The retest reached Finished and opened Headlands on page 1 of 4.
- Android Debug and instrumentation builds, focused Detekt checks and 380 focused unit tests passed. The unsigned iPhone simulator build passed. The final focused Swift run had 1,235 passes and seven skips. See the latest test record for reruns, skips and fixture details.
- Remaining acceptance work includes real VoiceOver and TalkBack output, current tablet layouts, physical-device behavior and live service or installer behavior. These need separate validation. The new walkthroughs used disposable devices and local fixtures only. The working changes are local on main at `ab43e50b`. This pass did not update a physical phone, publish a build or change a real account.

## 15 December 2026 · Parallel catalog and recovery walkthroughs

[Before and after](native/acceptance/index.html?show=before#comic) · [Compare 69 scenarios from this pass](native/acceptance/index.html?show=walk85#rule) · [Both platforms](native/acceptance/index.html?show=both#readtime) · [Remaining routes](native/acceptance/remaining.csv) · [Results and rerun instructions](native/acceptance/checks.md)

The gallery has installed-app primary images for 123 Android and 132 iPhone scenarios. Shared coverage rose from 62 to **118 of 175**. Another **57 shared scenarios** need at least one platform capture. Of the 57, 39 need both apps, 14 need Android only and four need iPhone only. The Android Version screen has been captured. The remaining 16 Android-only updater states still need app walkthroughs. The counts measure screen coverage. Visual acceptance remains open. This pass retained 137 frames, including intermediate images where another run replaced them. Work is local on main at `ab43e50b` plus working changes. No physical phone installation or publishing in this pass.

- **Android** Restored two Large columns alongside the alphabet rail, fixed the truncated list selection title, isolated onboarding controls from the covered Library and verified login, sync and download recovery against the loopback fixture. The Version row now opens a dedicated settings screen with the installed version, existing update controls and available release notes.
- **iPhone** Checked long metadata and the empty description state, narrowed the page-range presentation, repaired inline Lists search and stopped the floating dock covering Save list. The chart test now checks the total after a navigation-only test missed blank hourly and monthly sheets. Both chart bodies were verified in the rerun. Selection now sits above the manual list grid, Done spans the editor footer and series reading choices come before About.
- **Both** Smart list drafts expose real rule choices and sample covers. Selection counts fit on compact screens. Journal aligns reading durations at right, adds hour guides and offers Open library on first visit. Partial series downloads now report the count of distinct local issues when the catalog is complete. Book details reserve space for active notices and clear an obsolete download shortcut after completion. Adding a source shows a labeled back bar, retry states, and a real cover preview and count when the catalog is available.
- **Verification** Android passed 483 feature tests, six app toast tests and six Detekt checks. The combined Swift run recorded 855 passing tests and seven skips. Both Debug products built. The iPhone simulator also completed login and sync recovery, a held chapter download, Stop, Retry, On device, and account and cache navigation in one 70.7-second UI test. The first run reached the library API and could not establish the stored session. The successful unsigned Debug run used the in-memory fixture store. It does not establish that device Keychain persistence works. The first attempt to open the active queue missed Stop. The final rerun targeted the active download button after the count changed and reached Stop on the first tap.
- **Next** Follow the per-platform queue for the remaining book states and library filters, Journal layouts and populated lists, multiple simultaneous transfers, offline and library recovery, translation, reader errors and Android updater states. Recheck larger sizes and assistive technology. Installation, spoken output and end-to-end account persistence require their own evidence.

## 15 December 2026 · Sources, books and reader walkthrough

[44 scenarios from this pass](native/acceptance/index.html?show=walk84#switcher) · [Installed apps side by side](native/acceptance/index.html?show=both#remove) · [Remaining routes](native/acceptance/remaining.csv) · [Verification](native/acceptance/checks.md)

**Visual acceptance remains open.** On local main at `ab43e50b` with working changes, the gallery now has installed-app primary images for 70 Android scenarios and 70 iPhone scenarios. The overlap rose from 37 to 62 of 175 shared scenarios. Of the 192 total, 113 shared scenarios need another platform capture or both, and 17 Android-only scenarios still need app walkthroughs. Coverage tracks evidence, not visual approval.

- **Android** Walked the cached Grimmory catalog and two imported books on an API 33 emulator. Checked source switching and reordering, signed-in and empty account pages, shelf size and layout, book actions, EPUB settings, local comic completion and cancellation of removal. Fixed the missing no-banner source control, the one-column Large shelf, repeated chapter text and the missing Manrope 800 weight.
- **iPhone** Started with a clean iPhone 17 simulator, then used offline EPUB, PDF and CBZ fixtures. Verified the source sheet, settings, theme picker, options, filters, book page, lists, reader controls and cancellation. Fixed low contrast in sheet headings, added inline book actions alongside long press and matched shelf sizing to Library. Connected account artwork is still unverified here.
- **Both** Updated source previews and controls, display options, typography sliders and step buttons, finished-book layout and removal actions. Preserved the native step sizes, confirmation and account behavior. No device build or release was installed on the user's phone during this pass.
- **Next** Walk through the book edge cases, populated series, facets, Journal and smart lists. Exercise connected accounts, transfers and recovery on disposable services. Recheck the new layouts on larger screens, at large text sizes and with screen readers. The live-server, platform-only update and physical-device checks remain separate.

## 15 December 2026 · Installed app walkthrough on both platforms

**The redesign review remains open.** On local main at `ab43e50b`, this pass compared 58 distinct scenarios from installed Debug builds against Loop. 43 had new Android primary images, 41 had new iPhone primary images and 26 had both in this pass. Earlier app captures bring the gallery to **37 of 175 shared scenarios with an app image on both platforms**. The other 138 shared scenarios still need one or both app captures. All 17 Android-only scenarios also remain outside that count. These figures measure the source of the images. They do not certify visual parity.

[This walkthrough](native/acceptance/index.html?show=walk#library) · [Both platforms in app](native/acceptance/index.html?show=both#bulk) · [Remaining routes](native/acceptance/remaining.csv) · [Verification and caveats](native/acceptance/checks.md)

- **Android** Reached the offline Grimmory library, book page, lists, settings, Journal, search, EPUB reader and local PDF through the installed app. Fixed the oversized overview tiles and the one-column Large breakpoint in Library and list pages. Tightened the reading banner, kept Search available across phone tabs and expanded the phone search sheet. Confirmed ambient changes with paired frames. A two-title selection exposed a stretched preview during iteration. The final sheet shows both jackets and both actions.
- **iPhone** Started without data on iPhone 17, imported real PDF, EPUB, CBZ, CBR and CBL fixtures, and recovered from an invalid archive. Checked the book menu, lists, Journal, Search, settings, reader controls, endnote return, right-to-left paging and text selection. The first Local selection run closed immediately because imported items were ineligible. The fixed run selected five books and showed the first four covers and both status actions. The physical phone still has Release 12 from before these changes.
- **Both** Local selection now supports lists and status without offering downloads. Membership uses the real list jackets. New list uses a bottom sheet with destination choices and a fixed action. Search keeps its action above the keyboard where space permits. Journal emphasizes the time values and uses Graphite’s violet background. Imported content, preferences and account state stayed separate from the fixtures.
- **Next** Prioritize the mismatched source switcher, account and book-action presentations, then walk through connected catalog, series, transfer and recovery states on disposable fixtures. Check the same layouts on larger screens, enlarged text, assistive technologies and reduced motion. The existing physical-device and network checks from 8.1 remain open. No signing, publishing or physical installation in this pass.

## 14 December 2026 · Release 12 verified on iPhone

The local installer updated the paired iPhone in place and read back **Release 12**. It includes the previous review fixes. The existing profile expires 19 December at 20:03 MSK. The changes from the following acceptance checks remain local and came after this install.

[Screens and findings](native/acceptance/index.html#library) · [Test results](native/acceptance/checks.md) · [41 additional frames](native/acceptance/runtime.csv) · [Working files](native/acceptance/files.txt)

- **iPad** Settings now uses a natural heading height and exposes Version as one labeled value. In wide landscape windows at enlarged text sizes, the reading card and shelves now scroll beside the catalog. Filters stays reachable on dismissal. Standard and enlarged app checks passed. The PDF test measured the rendered text through zoom, pan and reset. The reader retained page two across relaunch and rotation.
- **Android** The tablet rail now fits Grimmory at 160% text size. TalkBack focus and activation worked from Settings into Local and Filters. The next swipe went to Last read. Panel entry needs more work. The emulator passed 12 recovery, update, import and motion tests and three overlapping navigation and motion tests with animations disabled. The rebuilt app passed Detekt and 78 focused unit tests.
- **Both clients** canceled a local HTTP stream after data arrived and replaced the partial file with the exact expected bytes on retry. The network and Downloads runs passed 73 Kotlin and 161 Swift tests, with one optional skip per platform. This leaves real background queue recovery open.

The gallery validated 192 Android and 175 applicable iOS records and decoded 671 distinct images. Android now has 12 primary app captures, 173 Compose hosts and seven earlier captures. The additional tablet images are linked alongside the original evidence. The 84-scene historical queue is unchanged.

**8.1 remains open.** Verify spoken VoiceOver and TalkBack, Android panel focus, deeper catalog restoration in split windows, cold-open latency, saved-filter naming, all alternate Journal layouts, live reconnection and interrupted background work, provider recovery, remote list writes and ordered reader transitions. The PDF controls remain visible during zoom. No live accounts, signing settings, remote branches or published builds changed.

## 14 December 2026 · Release 11 on the phone and the next 84 comparisons

**Release 11 was installed in place and verified on the paired iPhone.** Its signing profile expires 19 December at 20:03 MSK. The changes from the subsequent comparison pass are in the local working copy on main. They have not been installed on the phone.

[Compare screens](native/acceptance/index.html#options) · [84-scenario queue](native/acceptance/review-84.csv) · [Per-platform findings](native/acceptance/review.csv) · [Tests and open checks](native/acceptance/checks.md)

- **Library and accounts** now use a Library options sheet and a cached-cover detail sheet with actual job progress, failure reasons and recovery actions. Android adds a shortcut by holding a book’s three-dot control. On iOS, the source badge remains legible over the reading header and shows Offline · Retry.
- **Journal and Lists** correct the Android jump from an empty year, shorten iOS rating labels and keep server list sorting visible on both phones. Both platforms imported a local CBL reading order and retained missing entries.
- **Readers and translation** now show graphical margins and more distinct translated results. Android trims unused space in translation sheets. iPhone tests exposed clipped comic choices and the system Copy menu covering the translation target. The reader now gives those controls more room.

The gallery has an image for every applicable scene. **192 Android, 175 iOS, 175 pairs.** Android includes 11 app captures, 173 Compose host captures and eight earlier frames. iOS includes 34 iPhone app scenes, one iPad scene, one isolated simulator panel, 130 SwiftUI views mounted on the Mac and nine earlier captures. The 17 platform-specific scenes apply only to Android. The gallery’s **Latest 84 scenarios** filter selects the original gaps.

Android assembled the debug app and test APK, passed Detekt and passed 885 focused unit tests. The initial focused Swift run passed 1,687 tests. The final Swift rerun passed 416 overlapping and new checks. All ten selected iPhone app tests passed across the initial run and targeted reruns.

**8.1 remains open.** Captures document visible behavior. Outstanding checks include the full Stacks alternative, the saved-filter naming flow, large text, physical VoiceOver and TalkBack, live reconnect, interrupted transfers, server-write recovery, provider downloads, ordered reading transitions and more tablet coverage. Android hands the selected source text to its system text handler. iOS shares the translation. That difference is preserved.

## 14 December 2026 · Release 10 on the phone and subsequent fixes

**The paired iPhone reported Release 10** after the in-place update with the earlier Library, Search, Downloads and Tags changes. The signing profile expires 19 December at 20:03 MSK. The changes below are in the local working copy of main at `ab43e50b` and came after this installation.

[Tablet Library](native/acceptance/index.html#library) · [Place](native/acceptance/index.html#place) · [Time](native/acceptance/index.html#era) · [Pages](native/acceptance/index.html#pages) · [iPad Lists](native/acceptance/index.html#lists) · [Lists search](native/acceptance/index.html#listsearch) · [New list](native/acceptance/index.html#newmenu) · [Translation](native/acceptance/index.html#translation) · [Key rejection](native/acceptance/index.html#badkey) · [Test details](native/acceptance/checks.md)

- **Library** moves the tablet heading and Details above the art, with four covers across the reading pane. Android moves Hide shelves into the toolbar. The phone retains its scrolling strip. Native search and catalog controls still differ from the landscape reference.
- **Filters** adds dedicated completion actions, cover and count rows and a range histogram using Loop colors. Short Android sheets shrink to fit. SwiftUI range labels have room above the fields.
- **Lists** improves search result legibility and membership text, selection, visibility settings and the three New choices. The iPad grid now follows the saved cover size. The Android menu now handles each choice once on tap.
- **Translation** separates language and service selection, groups available languages, and retains masked, editable key entry after a refusal. Local fixtures exercised rejection without contacting a provider.

The [192-scene ledger](native/acceptance/review.csv) links 118 Android and 121 of 175 applicable iOS scenes. There are 91 pairs, up from 79. The iOS primary images comprise 19 iPhone simulator views, one iPad simulator view, 91 SwiftUI renders on Mac and 10 earlier captures. The 12 new comparisons use feature hosts, with separate tablet evidence. A paired image records a comparison and does not indicate acceptance.

**Verification** covered 450 Android unit tests, Detekt, eight Compose phone tests and one tablet test, 834 Swift tests and a follow-up of 131 overlapping and new checks. Four iPad simulator tests passed across two builds. The separate motion checks showed a moving reading card and stable shelves on iPad and at Android 1×. Android 0× and the emulator’s unset scale stayed still. Recheck the default on hardware and investigate XCTest’s repeated waits for animations. The [offline gallery](native/acceptance/index.html) decoded 479 images.

**8.1 remains open.** Continue with the remaining 74 Android and 54 applicable iOS scenes lacking captures. High-priority checks include bulk ordering, account and interrupted transfer recovery, additional reader formats, large type, VoiceOver and TalkBack. Revisit provider-backed persistence, actual jacket artwork, full app routing and keyboard behavior before release.

## 14 December 2026 · Build 9 on the phone and subsequent fixes

**The paired iPhone has Release 9.** The installer verified it after an in-place update. Its profile expires 19 December at 20:03 MSK. The changes below were made after that installation in the local working copy of main at `ab43e50b`. No later build was installed on the physical phone. No branch changes, commits, pushes or signing configuration edits were made.

[Compare Search](native/acceptance/index.html#search) · [Results](native/acceptance/index.html#results) · [Filter reset](native/acceptance/index.html#none) · [Empty Library](native/acceptance/index.html#empty) · [Downloads](native/acceptance/index.html#clear) · [Tags](native/acceptance/index.html#tags) · [Test record](native/acceptance/checks.md)

- **Android and iOS** now show recent covers with a scoped Show all action, use the catalog column count for loading, and separate import, connection, retry, sync and filter recovery. The Downloads sheet can reveal retained offline books after queue history is cleared. Tag classification keeps all supported regions, per-tag shortcuts and a fixed Done action.
- **Android** keeps the search footer accessible with the keyboard open. The capture review exposed a low-contrast Suggestions heading, oversized loading placeholders and clipped applied filters. Follow-up captures show the revised states.
- **iOS** computes the blank search preview from Settings and Journal as well as Library. The updated iPhone simulator run opened and cleared results, then reopened Search with recent books and the keyboard visible. It also read a PDF in both orientations and navigated an EPUB to the final chapter. One earlier EPUB opening exceeded 15 seconds. The repeat passed within that window. Cold-start timing remains open.

The [192-scenario ledger](native/acceptance/review.csv) now links images for 106 Android and 110 of 175 applicable iOS scenarios. There are 79 pairs, up from 70. Of the iOS entries, 19 have simulator images, 80 use SwiftUI on Mac and 11 use earlier captures. Of the Android entries, 98 use Compose hosts and eight use earlier captures. The 17 APK updater scenes remain Android-only. Host images can show only part of a route.

**Acceptance remains open.** Next, check the installed app on iPad and Android tablet, mixed search suggestions, long labels and large type, VoiceOver and TalkBack, startup under load, live transfer recovery and provider-backed persistence. There are 86 Android and 65 applicable iOS entries without captures. Keep the prior evidence below as a record of earlier builds.

## 14 December 2026 · Review of all 192 scenarios on main

[Compare the screens](native/acceptance/index.html#library) · [Platform findings](native/acceptance/review.csv) · [Builds, test counts and limitations](native/acceptance/checks.md) · [Native file list](native/acceptance/files.txt)

**Acceptance remains open.** Each reference has an entry for both platforms. Android has linked imagery for 97 of 192 states, including 88 Compose host comparisons and nine earlier captures. iOS has linked imagery for 102 of 175 applicable states, including 18 installed simulator comparisons, 73 SwiftUI renders on Mac and 11 earlier captures. The 17 Android updater states do not apply on iOS. Only 70 scenarios have imagery for both platforms. Some comparisons cover part of the state or share an image. None of these counts is a sign-off.

Both implementations now live in this checkout. The roadmap and generator resolve Swift owners under `ios/YabaiKit/Sources`. This is a local working copy of main at `ab43e50b`, with previous edits retained. The physical iPhone remains on the earlier build. No signing, commit, push or CI run was performed for this pass.

### Changes compared with Loop

- **Foundations and Library** — The [Appearance selector](native/acceptance/index.html#themes) compares all eleven fixed themes using native book sheets. [Library](native/acceptance/index.html#library) includes a second Android animation frame. A pixel check found movement across the toolbar and reading pane while the sampled shelf remained stationary. On both platforms [Search](native/acceptance/index.html#miss) has a scoped header, top field and prominent reset when there are no results. Recent results still use rows. The [filter order](native/acceptance/index.html#chips) screen separates source choice from hiding and moving a facet.
- **Journal** — [Year](native/acceptance/index.html#journal), hour details, day and month links, ratings and finished books now have dedicated controls. Reading time for sessions spanning midnight is allocated to each day. Further work includes the category breakdown, score distribution and completed-list view.
- **Lists** — The [list header](native/acceptance/index.html#manual) uses overlapping jackets, a contextual reading action and explicit selection. Tablet spacing, long captions, editor dialogs and end-to-end server writes need more review.
- **Sources and downloads** — [First sync](native/acceptance/index.html#pending) explains the next action. Both apps show source badges. Failed connections remain editable in place. [Transfer captures](native/acceptance/index.html#downloads) cover waiting, stopping, cancelled and finished work. Native history still groups cancelled items with completed transfers. The reference uses Needs attention.
- **Readers** — Chapter numbers, typography, spacing, comic settings, linked notes and [recovery](native/acceptance/index.html#lost) use native controls. An iPhone run exposed reader controls through an error cover. The revised host hides the controls behind the overlay, centers the opening cover and exposes Back during loading. Initial EPUB pagination allows 30 seconds for a first measurement. Previously the deadline was 10 seconds. [The simulator rerun](native/acceptance/index.html#chapters) reopened the same EPUB and selected the final chapter. Full-screen immersion and translated-text handoff still need review.
- **Updates** — [Release and failure sheets](native/acceptance/index.html#update) use shared controls on Android. The test drives local states and checks Hide separately from Cancel. Version information is still inline. System installation and permission changes were excluded.

### Validation and next work

Android debug and test packages and detekt passed. The nine selected JVM reports have 818 passing tests. The main instrumented run passed 37 tests. The search rerun passed six. A separate three-test Journal run passed after two concurrent screenshot timeouts. Swift passed 1,552 selected macOS tests. The subsequent reader pass reran 336 checks including one new slow-open regression. The unsigned iOS test build succeeded. The installed iPhone rerun passed EPUB resume, local panels and search. A keyboard tutorial is visible in the search screenshots. A second clean installation passed onboarding, [first-time EPUB import](native/acceptance/iphone/fresh-epub.png), [chapter navigation](native/acceptance/iphone/fresh-contents.png) and return to Library. Both temporary runtimes were stopped.

**Next on Android** — Capture the production routes for the new host-only cases, especially source recovery, selection, lists and the reader. Compare the outstanding 95 states, including unavailable-server routes, named filters, tags and translation.

**Next on iOS** — Check the outstanding 73 states and move Mac-only comparisons to installed iPhone and iPad flows. Verify the active single-book row, keyboard dismissal, large text and the tablet layout. Compare live cover, sync and account data with the design before changing provider-dependent actions.

**Both** — Repeat spoken feedback with TalkBack and VoiceOver, reduced motion, backgrounding, interrupted transfers, provider recovery, upgrade and restoration. Keep Signal and Stacks as alternatives. Review the remaining exceptions and local file inventory before integrating. The earlier acceptance logs below refer to their own binaries.

## 14 December 2026 · Build 8 and the following local changes

[Downloads](native/loop-fixes/index.html#downloads) · [Filters](native/loop-fixes/index.html#filters) · [Ordering](native/loop-fixes/index.html#order) · [Test record and reproduction](native/loop-fixes/checks.md)

**Physical iPhone** — The installer built Release 8 from the previous local correction pass on main and verified build 8 on the paired iPhone. The profile expires on 19 December at 20:03:52 MSK. The newer changes below are in the working directory. They have not been installed on the physical phone or pushed.

### 5.4 · Transfers

- Both apps put Stop in the active ring and show the current file, transfer amount, queue, attention and history actions. Finished includes cancelled items. Clearing history remains separate from deleting files. A file with an unknown total has no invented percentage. The toolbar now includes the known fraction of the current file in the existing file-weighted run. Samples from a different item and files already counted are excluded.
- **Android** — The installed emulator shows the empty queue. The production sheet in the Compose test host showed 33% for one of three files, Stop, Retry, Read and Clear history. A separate local HTTP check found the Ktor response scope lost the progress listener. Capturing it before execution in the shared Kavita and Grimmory path restored byte reporting. The bounded response, half-body disconnect, overwrite on retry and unknown length passed after the change.
- **SwiftUI** — The mounted queue fixture shows 6.4 of 14 MB and 46%. The same test switches to an unknown total and verifies sample cleanup. The queue tests separately cover interruption during cancellation, reopening while offline, resuming only missing items and retry. A fixture cannot establish an end-to-end remote account result.

### 2.4 and 2.3 · Filters and ordering

- Both platforms use counted format and library choices and a two-column genre picker with covers from available catalog metadata. The large-type layout can use one column. Sort and display previews the same shelf or grid book at five sizes. Empty and missing-cover fallbacks remain available. No persisted filters or preferences were migrated.
- **Android** — Compared the installed app with Loop. The offline catalog showed 36 titles. Choosing Fantasy reduced the result to eight, with counts of two unstarted, three in progress and three finished. Clear all restored the grid. The size selector used the first available jacket. Additional local and source-specific fields affect the order and number of visible controls.
- **SwiftUI** — Compared the mounted facets and sort sheets with Loop. The fallback covers and selected states render. A heading render check caught a seven-point shift after joining the controls. Restored the original spacing around the central hairline.
- **iPhone simulator** — The latest app opened an empty queue, showed the jacket fallback for Island Hours in the five-size preview, filtered three local books to one in-progress PDF and cleared the selection. Compared with Loop and the installed Android captures. The Save as list action appears when filters are applied. The available sections and the order of sort fields still follow the source.

### 2.2 and 2.4 · Landscape Android

[Compare the installed app before, during and after the tablet fix](native/loop-fixes/index.html#tablet-filters). Opening Filters had removed the entire reading pane. On a 2560 × 1600 emulator at 320 dpi the revised layout keeps the book beside the results and dock. It reserves 400 dp for the catalog before placing the reading pane beside it. Smaller windows and large type keep a stacked layout. An intermediate capture exposed an orphaned final letter in Glass Meridian. The revised narrow card fits the title on two lines. Choosing Fantasy showed eight titles beside the active book. The shelf strip disappears while filtering. Clearing restored all 36 titles and the strip. A new width test covers fit, insufficient width, portrait and large type. The toolbar position, density and source controls still differ from the tablet reference.

### 6.2, 6.4 and 6.5 · Readers

The clean iPhone simulator completed onboarding, PDF import and rotation, and CBZ page navigation. The initial EPUB run exposed a real error view despite a matching chapter title. When the saved book was restored, the first Back tap during loading did not leave the reader. A separate [resume check](native/loop-fixes/index.html#resumed) on the rebuilt app verified chapter pixels below the controls, Contents, the last chapter, completion and return to Library. Test setup now waits for page finding to settle before leaving a restored reader. A second [clean import from Files](native/loop-fixes/index.html#clean) passed, including chapter text and navigation. The reason for the earlier failure is still unknown. No reader timeout was changed.

### Build and test totals

The final Android debug and test packages built. Static analysis passed. Across the latest results for nine JVM suites, 688 tests passed and 11 optional exports were skipped. All 24 Android instrumentation tests passed again after the tablet layout changes. The final targeted Swift run passed 569 tests, including the same local HTTP disconnect, known-size retry and unknown-size stream as Android. See [test details](native/loop-fixes/checks.md) for reproduction and the distinction between mounted views and device captures.

### Remaining checks

Full visual acceptance and 8.1 remain open. Check the toolbar and sheet together during an authenticated download on each platform, stop and resume in the full app, check both tablet layouts at accessibility sizes, and verify spoken feedback with VoiceOver and TalkBack. Earlier remaining work on Journal, Lists, Settings, Android document recovery and theme coverage still applies. The following entries are historical snapshots.

## 14 December 2026 · Local corrections after the independent review

[Compare the native captures with Loop and switch between motion frames](native/loop-fixes/index.html) · [Local change and test record](native/loop-fixes/checks.md) · [Original review](native/build-7/review.html)

These changes are in the main working directory after ab43e50b. Build 7 on the physical phone has not changed. This pass addresses the specific gaps in the review. The 33 roadmap steps and 192 prototype starts are still a checklist. No blanket visual acceptance is implied.

### Library first

- **Android** — The installed app exposed a second opaque background in LibraryRoute. The production components looked correct together in a test host, but only the status strip moved in the app. Removed that layer. The source, offline state, circular actions and system icons now use dark ink over the bright header. The field extends behind the toolbar to the bottom of the current book, and the in-progress strip, joined Filter and Sort controls and dock stay separate. The gallery shows the old strip and two new full-window captures from the offline app.
- **iPhone** — A single field behind the top safe area, source controls and reading card replaces the detached banner. It uses three moving lights and keeps the jacket, typography and progress stationary. The shelf toggle, compact selection, joined controls and icon dock use the existing navigation and preferences. Kept the prior decision to include the active book in shelf order. The screenshot with one PDF therefore repeats the title below the header. Search and tab reselection use the existing routes.
- **Measurement** — Two dark-appearance iPhone captures about two seconds apart changed 57,834 of 59,000 pixels in a toolbar sample and 308,020 of 340,200 in the reading pane. All 40,400 sampled shelf pixels were unchanged. In the installed Android app 48,925 of 48,925 toolbar pixels and 204,727 of 226,800 pane pixels changed. All 31,500 shelf pixels were unchanged. These are sample comparisons, not frame-rate or battery measurements. Android's automated inactive and high-contrast checks also passed.
- **iPad** — Enabled the tablet device family. First launch, import, PDF rotation and page navigation passed. A landscape test opened and closed the docked filter panel while the reading card remained hittable. The first comparison showed a bottom dock where the wide design uses a rail. Added the rail on wide windows and verified the rebuilt app could switch to Lists and back to Local. The narrow and large-text layouts retain the dock. The gallery includes captures before and after the change.

### Remaining reviewed routes

| Roadmap | iOS | Android | Further comparison |
|---|---|---|---|
| 0.1 and 7.1 | Settings title, theme dot, device switch and named specimens. System resolved to Paper and Graphite in tests. | Settings title, theme dot, device switch and named specimens. System Dynamic remains available. | Check mixing of existing and Loop colors in secondary views, every palette, tag editing and temporary filters. Reader papers remain independent. |
| 2.3 and 2.4 | Joined order controls and shared docked filter content. | Joined controls, tested ordering and filter selection. | Size previews, genre and format presentation still differ. Compare more real catalogs. |
| 3.1 | New curved hourly chart and tinted calendar on real PDF session data. | Compared a real offline month and tested the year. | Check year and large-text layouts and palette intensity. |
| 4.1 | Large heading, search affordance and underlined places. Search still opens the native search route. | Heading, inline search and places checked in installed app with offline lists. | Check hidden places and remote-list return paths. |
| 5.4 | Streamed byte samples feed active transfers. The persistent queue still tracks completed files. | Matching transient byte feedback, with cancellation and file-count fallback tests. | The captured queue shows file counts. Verify a slow known-length and an unknown-length response in both apps and interrupt them. Active-row styling and the toolbar aggregate remain different from the reference. |
| 6.6 | Removed only the test app's local PDF copy, chose the original in Files, and verified the reader reopened on page 2 of 4. | Verified the missing-copy prompt and the Choose file callback. | Exercise Android's external picker through reimport. Repeat the archive and EPUB pass on the current Android binary. |

The final iPhone rebuild passed the Library audit, tab and shelf checks, a malformed CBZ with picker cancellation, CBR and CBZ page selection, and EPUB chapter navigation. [Reader evidence](native/loop-fixes/index.html#formats) includes the error action, thumbnails, second comic page, first chapter, contents and finish sheet.

### Acceptance 8.1 remains open

The iPhone automated audit covered descriptions, traits, hit regions and text clipping on Library. It cannot certify VoiceOver speech or rotor behavior. Repeat spoken navigation with VoiceOver and TalkBack, check Reduce Motion on installed builds, and complete interruption, remote account and format cases on controlled fixtures. No live account was connected. No commit, push, CI run, signing, release or physical phone installation was performed during this pass.

## 14 December 2026 · Build 7 on iPhone

[Independent feature review](native/build-7/review.html) · 33 steps with links to the native source and 192 design starts. Nine steps on iOS and six on Android have confirmed gaps. Android Lists is also partial. Wiring an interaction does not establish that its screen matches the reference. These findings supersede earlier visual completion claims.

**Visual acceptance remains open.** [Four comparisons and motion evidence](native/build-7/index.html) show what the merged simulator build actually rendered. The in-place iPhone installation verified version 0.1.0 build 7 and its source fingerprint matches `ab43e50b`. GitHub main received the same commit.

[Android CI](https://github.com/bostannnn/yabai/actions/runs/49274582815) passed both jobs. [iOS CI](https://github.com/bostannnn/yabai/actions/runs/49274582824) passed the unsigned iPhone build and simulator smoke test. The first Swift job could not acquire a runner. The [retry](https://github.com/bostannnn/yabai/actions/runs/49274582824/job/151610660365) ran 3,741 tests and failed at a single unexpected assertion in AppViewModelLibraryTest.swift line 665. The cache removal message was nil. This same test passed in the full local run and alone on a second local run. A timing issue between task completion and UI publication is plausible but unconfirmed. This differs from the local preferences synchronization failure. No assertion was weakened or skipped.

The user reported that the Library banner stops below the top edge and the background appears static. The iOS implementation renders a rounded reading card within LibraryScreen's scroll padding and keeps LibraryPhoneTopBar separate. Its glow only covers the card. The intended full-width header, integrated controls and moving background are missing. Lists, Settings and Theme also retain earlier layouts. Successful interaction tests did not establish visual fidelity. The earlier component host check only established that some pixels changed.

Two 1206 × 2622 iPhone simulator captures about a second apart were decoded in sRGB. In the toolbar rectangle [370,842) × [185,310) every pixel stayed fixed. In the card rectangle [160,682) × [918,968) 23,960 of 26,100 pixels changed by at most 2 levels per channel. These measurements do not establish the phone's motion settings. Check the full header at rest, while scrolling and with Reduce Motion enabled before accepting 2.1 or 2.2.

## 14 December 2026 · Local main integration

The iOS port was already in main through `a9fb2de6`. The native Loop changes were uncommitted in two checkouts. Local commit `ab43e50b` integrates them on top of `7eb0e2ff`. It includes 148 Android paths, 142 iOS paths and six small offline test documents with binary Git attributes. The iOS walkthrough checkout remains at `220f4a1b` with its edits intact. The design explorations, prototype and evidence archive stay local. No push, signing or release.

- **Android** — The offline debug app, debug Android test APK, Detekt and debug unit test tasks succeeded. The 23 Gradle test tasks produced 304 XML reports with 1,793 tests, no failures, no errors and no skips. This pass did not repeat the emulator runs recorded below.
- **iOS integration** — Resolved 28 overlapping Swift files against the current port. Keep the active book in shelf order, the pinned title after scrolling, native page and spread adjustments, the cancellable setup import, the late hydration refresh and the guarded download worker. In particular, a late successful response may not advance an entry paused for connectivity. The earlier Loop test expected that write. The merged regression checks verify the pause, cleared current item, unchanged progress and no second download.
- **Swift package** — The first serial run exercised 3,741 tests across 28 targets. Four targets required attention. After rebuilding a stale macOS test bundle missing Crimson Pro, reconciling the two older Loop expectations and retaining the newer worker, the seven-target rerun exercised 1,014 tests. The only remaining unexpected failure was `LibraryPreferencesAdditionsTest.startupBatch` at line 86. A separate CoreCommon run under a temporary preferences home reproduced it. A standalone Foundation probe without Yabai read the UUID-scoped value back successfully but returned false from `UserDefaults.synchronize()`. This matches the environment limitation documented in `ios/AGENTS.md`. The nine known theme issues remain marked as known in the existing suite.
- **iPhone 17, iOS 27.2** — Unsigned Debug simulator build with the repository's iPhone family setting. On a new disposable simulator, seven Loop cases passed together in 492.7 seconds. These covered the setup audit, both connection forms without submitting credentials, skipping setup and relaunching, picker cancellation, tabs and settings, PDF import and rotation, page restoration and the reader audit. The Graphite library showed Field Notes at page 2 of 4 and 50%. The final rebuild, with the original main download worker restored, passed the Library accessibility audit in 28.1 seconds. The package rerun separately verified the worker.


**Next checks** — 8.1 remains open. Repeat the startup preferences test in a host session with working preferences synchronization. The earlier iPad, Android emulator and additional format runs below predate integration. Repeat those on the merged build for release acceptance, along with spoken VoiceOver and rotor verification. The iPhone tests checked the accessibility tree and interactions. They did not validate spoken output.

## 14 December 2026 · Accessibility, recovery and local formats

[TalkBack](native/index.html#talkback) · [Picker recovery](native/index.html#picker-focus) · [EPUB](native/index.html#talkback-book) · [Android comics](native/index.html#android-archives) · [iPhone audits](native/index.html#ios-audits) · [iPhone imports](native/index.html#ios-formats)

**8.1 remains open.** [All 14 iPhone cases](native/iphone-acceptance.txt) passed together on a fresh install in 436 seconds. [Final captures](native/index.html#final-phone) include the PDF reader audit, damaged import, both comic formats and EPUB. Android passed 464 unit and 9 instrumentation tests. Swift passed 879 distinct package tests with 11 skips. These checks use a disposable iPhone 17e simulator on iOS 27.2 and a temporary read-only API 33 Android emulator at 390 × 844 dp. This pass did not repeat the preceding tablet runs. There were no real accounts, physical devices, live servers, signing changes or installs outside test runtimes.

### Screen readers and recovery

- **TalkBack 14.2.0.618048417.** Verified the bound service and touch exploration, then sent gestures through the emulator input device. The green focus ring moved through Kavita, Grimmory, Files and Not now. Double-tap reached Library. Focus moved from All books to Filters. Back from the picker returned to Import a file, then swipes reached Connect a server and navigation. The damaged CBZ offered Choose file. The first attempt timed out with the message. Activating the action in time brought back Files. The two-chapter EPUB reached Contents, Late crossing, completion and reading settings. Audio was off. The gallery shows observed focus and actions only.
- **VoiceOver preparation.** XCTest checked descriptions, traits, hit regions and text clipping on the actual simulator UI. The available simctl accessibility controls did not provide spoken VoiceOver or rotor gestures. These checks cannot establish speech quality, rotor order or switch control behavior.
- **Reading position.** The iOS audit flagged the small standalone percentage, then the page counter. Both remain visible. The track now exposes a single adjustable control with the position and the displayed percentage. A fixed 1% step could stay on the same PDF or comic page. VoiceOver adjustment now targets the adjacent page, with bounds, and retains 1% for EPUB. Android gives the slider the discrete seek range and the displayed percentage, avoiding a separate percentage announcement. Its input and drawing helpers are split, removing the old LongMethod exemption. Drag, tap and RTL mapping remain separate from accessibility adjustments. The TalkBack EPUB walkthrough predates this slider change. The final Android build passed the Compose SetProgress and mirrored tap checks.
- **Interrupted downloads.** Both versions reproduced two failures. A late I/O error replaced a connectivity pause or cancellation with Failed. Both workers now record failure only while the entry is Running and consult the stored result otherwise. Finishing an in-flight file after a pause records that file and stops before requesting another. A canceled task whose provider wraps cancellation as an I/O error returns the entry to the queue. An ordinary failure still records the error and retains the first completed file.
- **Durability.** Each platform stopped a three-book download during the second book, closed the database, reopened it offline and verified zero work scheduled, then reopened it online and verified one scheduled entry. Only books two and three were requested on resume. This uses Room or GRDB on disk with controlled providers and schedulers. It exercises file-level restart. It does not measure byte progress, retry a partially written network stream, or exercise OS background scheduling. The repository suites cover primary/backup address selection, the saved address and unauthorized request handling with test doubles.

### Documents

Use [Field Notes](native/fixtures/Field%20Notes.pdf), [Island Hours](native/fixtures/Island%20Hours.epub), [Tidal Atlas](native/fixtures/Tidal%20Atlas.cbz), [Moon Atlas](native/fixtures/Moon%20Atlas.cbr) and [Damaged](native/fixtures/Damaged.cbz) at the root of On My iPhone on a fresh simulator named `Loop QA …`. The two-chapter EPUB and four-page comics are synthetic. Damaged contains 14 bytes of plain text. Both readers rejected it and reopened Files on explicit retry.

The Android reader opened CBZ and [Lunar Atlas](native/fixtures/Lunar%20Atlas.cbr). Its CBR entries run from page 4 down to 1 in the archive. The reader displayed 1 first, then 2 via the strip. After force-stop, the reading card showed 50% and reopened page 2. Moon Atlas has the same images and an end header without the skip flag. The iPhone accepted it. Android rejected it, and the project's junrar 7.5.5 reproduced Invalid End Archive Header independently. The standard end header in Lunar Atlas extracted all four entries. No validation was relaxed. Keep the two fixtures distinct for compatibility review.

### iPhone findings

The simulator build used the iOS checkout at 220f4a1b with the family override for testing only. Android remains at cbc663eb. Both have uncommitted changes. Setup, Library, Settings and the PDF reader use the native XCTest audit. The handler returns every issue to XCTest. The startup headline and reading-card title now use their fonts’ natural metrics. The source rows give the description the full available width. The reader heading can use two lines when there is no subtitle. A title and subtitle form one accessibility heading.

The first comic test checked that Pages appeared. Strengthening it to choose page 2 revealed that the panel only contained the header and two Close buttons. SwiftUI’s ViewThatFits treated the header, grid and footer as separate alternatives. Reader content with its own header now supplies a single layout with space for its scroll view. The kit still provides the standard panel for callers that supply a title. The tests check one Close button, page 2 in both archives, and chapter selection in EPUB. The [before and after captures](native/index.html#ios-pages) show the four numbered thumbnails, the actual second page and its progress. The [Loop picker](../screens/Yabai.html?view=picker&size=0) and [chapter panel](../screens/Yabai.html?view=chapters&size=0) guide the comparison. Counts, page art, grouping and completion come from the native readers. No rating or note was submitted.

The initial fresh run passed 9 of 14. It exposed three clipping findings and both missing grids. A targeted light appearance rerun after the panel changes passed 8 of 9, with only the reader title still flagged. Both comics rendered the second orange page and the final EPUB chapter reached completion. The gallery preserves light appearance examples from this rerun.

After further work on the heading, the full Graphite sequence passed 13 of 14 cases in one fresh run. The PDF reader still reported Text clipped on Field Notes. The first EPUB screenshot in this sequence showed the toolbar before the text painted, although the app's accessibility tree already contained the chapter. The later chapter and completion screen rendered. The simulator test now waits for visible ink in the known first-chapter region before opening Contents. The light appearance run showed the first chapter.

The taller reader title still failed the audit. The final change uses AppAutoSizedText with centered placement, the original type style and a 90% alternative before truncation. It retains the full accessible label. In a separate fresh setup and PDF import, both workflows passed before the title fix. With the saved PDF in place and the disposable simulator set to dark appearance, the rebuilt reader audit and the stronger EPUB case both passed. The [captures](native/index.html#ios-dark-reader) show the first text, contents and completion. The change to EPUB is test synchronization only. No claim is made about time to first paint. The same build then passed all 14 cases in one fresh run. The four accessibility audits passed with no exclusions in the selected categories.

Run from the iOS checkout’s `ios` folder. Choose a new result path per run and an isolated simulator with the name prefix and fixtures above.

```sh
xcodebuild -project Yabai.xcodeproj -scheme YabaiUITests -configuration Debug -destination "platform=iOS Simulator,id=$SIM_ID" -derivedDataPath "$TMPDIR/loop-qa" -disableAutomaticPackageResolution -skipPackageUpdates -jobs 2 -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO TARGETED_DEVICE_FAMILY=1,2 -only-testing:YabaiUITests/LoopAcceptanceTests -resultBundlePath "$RESULT" test
```

The focused invocation used the same build command with these two selectors in place of the class selector.

```text
-only-testing:YabaiUITests/LoopAcceptanceTests/test7ReaderAccessibility
-only-testing:YabaiUITests/LoopAcceptanceTests/test8ReflowableBook
Executed 2 tests, with 0 failures (0 unexpected) in 95.446 (95.454) seconds
** TEST SUCCEEDED **
```

For the final run, the simulator returned to light appearance, the disposable debug install was removed, and the same built products ran with the class selector and `test-without-building`. The app selected Graphite through Settings during the test.

```text
Executed 14 tests, with 0 failures (0 unexpected) in 436.273 (436.288) seconds
** TEST EXECUTE SUCCEEDED **
```

### Changes for review

Android changes are in the main checkout. Swift changes are under `ios/` in the existing iOS checkout.

| Area | Android | iOS |
| --- | --- | --- |
| Download workers | RemoteDownloadWorkerRunner.kt, DownloadRecoveryTest.kt, test helpers in RemoteDownloadQueueControllerTest.kt | RemoteDownloadWorkerRunner.swift and DownloadRecoveryTest.swift |
| Reading position | ReaderDockProgress.kt and ReaderDockProgressTest.kt, PdfReaderChrome.kt, ComicsReaderChrome.kt, reader-core/detekt-baseline.xml | AppReaderProgressTrack.swift, ReaderDockProgress.swift, ReaderDockProgress+Views.swift, ReaderDockProgressTest.swift, PdfReaderChrome+Views.swift and ComicsReaderChrome+Views.swift |
| iOS layout | No Compose change needed for the SwiftUI measurement and sheet issues | LoopBookControls.swift, SourceStartFlow+Views.swift, LoopReadingCard.swift, ReaderChrome.swift, AppAutoSizedText.swift and AppFloatingPanel.swift |
| iOS simulator checks | The Android app uses TalkBack and existing instrumentation | LoopAcceptanceTests.swift and LoopFormatTests.swift |

Six new download regressions on each platform cover the same outcomes. The Android download module has 55 unit tests. The six new cases use native coroutine cancellation and Room on Android, Swift task cancellation and GRDB on iOS. The new reader test on each platform covers the platform's seek contract. Existing platform-specific cases are retained. The SwiftUI kit owns the sheet and its accessibility traits. Compose keeps its own gestures. There is no new persistence or migration.

**Port plan suggestion.** Mark file-level queue restart and failure precedence covered with controlled sources. Note native reader range differences and the two CBR fixtures. Keep assistive technology, background, server and tablet acceptance open. The port plan itself is unchanged.

### Repeating the checks

Android unit test XML reports **464 passes**, zero skipped or failed. These are the latest results per module, including overlapping Gradle reruns only once. Downloads 55, repository 9, app 119, reader core 4, EPUB 110, comics 133, PDF 3 and translation 31. The three instrumentation classes ran against the debug APK on the read-only emulator. The controlled import tests inject a lost grant and cancellation.

```text
./gradlew --offline --max-workers=1 :feature:downloads:testDebugUnitTest :feature:downloads:detekt :app:testDebugUnitTest --tests '*RemoteDownload*' --tests '*SourceConnectivity*' --tests '*RemoteSourceConnection*' --tests '*AppPendingRemoteSync*' :app:assembleDebug --continue
BUILD SUCCESSFUL in 1m 46s
./gradlew --offline --max-workers=1 :feature:downloads:testDebugUnitTest :feature:downloads:detekt :data:repository:testDebugUnitTest --tests '*RemoteServerAddressFailover*' --tests '*RemoteAccessSessionSupport*' --continue
BUILD SUCCESSFUL in 26s
./gradlew --offline --max-workers=1 :feature:reader-core:testDebugUnitTest --tests '*ReaderDockProgress*' :feature:reader-core:detekt :feature:reader-comics:detekt :feature:reader-pdf:detekt :app:assembleDebug :app:assembleDebugAndroidTest --continue
BUILD SUCCESSFUL in 14s
./gradlew --offline --max-workers=1 :feature:reader-epub:testDebugUnitTest :feature:reader-comics:testDebugUnitTest :feature:reader-pdf:testDebugUnitTest :feature:translation:testDebugUnitTest :app:testDebugUnitTest --tests '*RemoteDownload*' --tests '*SourceConnectivity*' --tests '*RemoteSourceConnection*' --tests '*AppPendingRemoteSync*' --tests '*ImportedComicArchiveRepositoryTest' --tests '*RarComicArchiveCodecSolidTest' --tests '*SolidRarExtractionTest' --tests '*ComicArchiveSupportTest' --tests '*LocalDocumentComicWriterTest' --tests '*AppReaderCompletionOrderTest' --tests '*AppProgressSyncStartupRetryCoordinatorTest' --tests '*AppPendingProgressFlushCoordinatorTest' --tests '*SourceStartRequestRestoreTest' --tests '*ReadableAccessResolverTest' --continue
BUILD SUCCESSFUL in 1m 27s
adb -s "$device" shell am instrument -w -e class "com.example.unifiedreader.LoopSourceFlowTest,com.example.unifiedreader.LoopImportTest,com.example.unifiedreader.LoopRecoveryTest" com.example.unifiedreader.test/androidx.test.runner.AndroidJUnitRunner
OK (9 tests)
```

**Swift package checks.** 879 distinct passes and 11 skips. The first run passed 224 tests. The serial document and reader rerun passed 641 including the same nine architecture tests. The final panel, reader chrome and slider rerun passed 36, of which 23 were additional. An earlier concurrent run stalled inside a local import on the Mac and was stopped. The same selection completed serially. The skips cover Android activity restoration, URI caches, a summary mapped to AppCore, an actual scene stop and live Metal touch capture. The package logs below include skips in their reported totals.

```text
scripts/kit-test.sh --jobs 1 --filter 'FeatureDownloadsTests|SourceConnectivity|AppProgressSyncStartupRetryCoordinator|AppPendingRemoteSync|RemoteSourceConnection|AppPendingProgressFlushCoordinator|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest|RemoteServerAddressFailoverTest|RemoteAccessSessionSupportTest|TokenRefreshTests|AccessFixRoundOneTests|ReaderDockProgressTest'
✔ Test run with 9 tests in 3 suites passed after 0.761 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.001 seconds.
✔ Test run with 94 tests in 14 suites passed after 0.843 seconds.
✔ Test run with 47 tests in 5 suites passed after 0.021 seconds.
✔ Test run with 1 test in 1 suite passed after 0.004 seconds.
✔ Test run with 69 tests in 10 suites passed after 0.099 seconds.
scripts/kit-test.sh --jobs 1 --no-parallel --filter 'DataLocalTests|FeatureReaderComicsTests|FeatureReaderEPUBTests|FeatureReaderPDFTests|FeatureTranslationTests|AppReaderCompletionOrderTest|SourceStartRequestRestoreTest|ReadableAccessResolverTest|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest'
✔ Test run with 9 tests in 3 suites passed after 4.606 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.004 seconds.
✔ Test run with 92 tests in 12 suites passed after 1.832 seconds.
✔ Test run with 36 tests in 6 suites passed after 12.096 seconds.
✔ Test run with 156 tests in 27 suites passed after 0.646 seconds.
✔ Test run with 289 tests in 41 suites passed after 1.817 seconds.
✔ Test run with 54 tests in 7 suites passed after 6.923 seconds.
✔ Test run with 14 tests in 2 suites passed after 0.015 seconds.
scripts/kit-test.sh --jobs 1 --no-parallel --filter 'AppFloatingPanelLayoutTest|EpubPanelExpansionAddedTest|PartTwoFixRoundOneTest|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest|ReaderDockProgressTest|ReaderCoreScreensRenderTest|ReaderChromeDefaultsTest'
✔ Test run with 23 tests in 6 suites passed after 2.510 seconds.
✔ Test run with 13 tests in 3 suites passed after 0.659 seconds.
```

### Remaining acceptance and rollback

| Scope | Still to check |
| --- | --- |
| iOS | Spoken VoiceOver, rotor and escape, keyboard, accessibility type beyond XXXL, interrupted Files access, scene suspension during a turn, Reduce Motion, resizable iPad windows, tablet versions of the new panel and archive checks. The target still specifies iPhone. |
| Android | Listen to TalkBack announcements, test the revised slider with TalkBack itself, accessibility font extremes and multiwindow. Exercise process death during a picker read and actual provider grant revocation. Check RAR variants unsupported by the current codec without bypassing validation. |
| Both | Run controlled slow streams and connectivity transitions through the real transport and OS schedulers, with isolated test servers and accounts. Verify partial writes and retry across process death. Repeat larger and encrypted documents, publisher styles, reflow and anchors, spread and continuous modes, offline translation models, sharing and the other open scenarios below. |

**Rollback.** Keep the UI kit and reader callers together when reverting presentation changes. The worker changes can be reviewed and withdrawn independently of presentation. Retain the queue database, imports, reader progress and preferences. No migrations, distribution or release actions were performed.

## 13 December 2026 · Runtime acceptance follow-up

[Simulator walkthrough](native/index.html#runtime) · [PDF regression](native/index.html#runtime-pdf) · [Larger text](native/index.html#runtime-type) · [Android runtime](native/index.html#android-runtime) · [Tablet recovery](native/index.html#android-recovery) · [Four-page test document](native/fixtures/Field%20Notes.pdf)

**8.1 remains in progress.** The current evidence includes 12 simulator UI case passes across successive builds, 1,022 distinct Swift package passes and 16 skips, 151 focused Android unit passes and the emulator runs below. This section supersedes the earlier simulator gap. The sections below are a history of earlier builds. The checks use disposable simulators, an ephemeral Android emulator and synthetic documents. No live credentials, device changes, release, signing changes or updater installation.

### Findings and corrections

- **PDF on iOS.** Both simulators initially showed a blank page behind a working counter and thumbnail strip until rotation. Geometry had arrived before the bitmap and an empty layout discarded the viewport size. PdfReaderScreenState now preserves it. AddedPdfPhoneTest exercises delayed rendering and resizing during a page turn. The UI test samples the actual paper behind the controls, in addition to checking page numbers.
- **Restoring progress on both platforms.** A relaunch on iPhone showed the local book as unread even though a read-only check of the simulator's database showed page index 1, four pages and 50% progress. The catalog could publish before the reader loaded its persisted sessions. ObserveAppCatalogSnapshotsUseCase now samples again on reader hydration. Individual page turns still do not rebuild the catalog. Both tests cover delayed progress and session data using a four-page PDF.
- **iOS layout.** The empty library stacks actions when titles would wrap. Settings uses the kit's reading width on the tablet. The translation description refers to this device and System describes Paper and Graphite. iPad supports rotation outside the reader. iPhone keeps its portrait library and allows reader rotation. The app target still specifies iPhone. The iPad run explicitly overrides the device family for this simulator build only.
- **Android import and motion.** LocalBookImport checks cancellation after decrementing active reads, including when a provider wraps cancellation in an I/O failure. The opening indicator shares its geometry between reduced motion and animated states. The empty-state kit moves entire buttons to a new line when they do not fit. ReaderDock omits the thumbnail strip in compact-height windows while retaining its scrubber. PDF and comics still show previews at normal heights. The literal-padding baseline was lowered for the two setup views.

### Apple runtime

Fresh iPhone 17e and iPad Air 11-inch M4 simulators on 27.2. The simulator-only LoopAcceptanceTests require the name prefix `Loop QA `. For a repeat run, put the linked PDF in the root of On My iPhone or On My iPad before running tests in order. The initial attempt using an app folder in Files failed at selection. Using the local Files root exercised the system document picker successfully. The fixture stays outside both apps.

| Run | iPhone | iPad |
| --- | --- | --- |
| First launch, both server forms with disabled Connect and backup URL, Not now, relaunch, cancel Files, tabs and Settings | phone1 · 1–3 passed | pad1 · 1–3 passed |
| Recheck layout, upload status, filter move and reset, Graphite, orientation, Files import, page turn, rotate and return | phone4 · 3–4 passed | pad3 · 3–4 passed |
| After the PDF and hydration fixes, reopen from Continue, verify paper, navigate both ways, rotate, return and relaunch with XXXL text | phone6 · 5–6 passed | pad4 · 5–6 passed |

These are successive targeted runs. The first import tests checked the counter and missed the blank page. The gallery preserves that failure alongside the corrected app. The final reruns used the imported book already on each simulator.

```sh
# From the iOS checkout's ios directory. Set SIM_ID to a disposable simulator.
xcodebuild -project Yabai.xcodeproj -scheme YabaiUITests -configuration Debug -destination "platform=iOS Simulator,id=$SIM_ID" -derivedDataPath "$TMPDIR/loop-qa" -disableAutomaticPackageResolution -skipPackageUpdates -jobs 2 -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO TARGETED_DEVICE_FAMILY=1,2 -only-testing:YabaiUITests/LoopAcceptanceTests test
```

**Swift package results.** 1,020 passed, 16 skipped, zero failures in the final two commands. Swift Testing includes skips in the 1,036 total. The skips cover Android mappings, window behavior, backgrounding and Metal. The combined run initially stalled in LaunchServices on a file type lookup. The local document suite then completed separately with serial execution. Early regression fixtures lacked the page count that the summary builder needs. They now supply the same session count as the imported PDF.

```text
scripts/kit-test.sh --jobs 1 --no-parallel --filter 'DataLocalTests'
✔ Test run with 54 tests in 7 suites passed after 2.661 seconds.
scripts/kit-test.sh --jobs 1 --filter 'FeatureSettingsTests|FeatureTranslationTests|FeatureReaderPDFTests|FeatureReaderEPUBTests|FeatureReaderComicsTests|FeatureReaderCoreTests|FeatureReaderPreferencesTests|ObserveAppCatalogSnapshotsUseCaseTest|RoomReaderSessionStoreTest|FeatureDownloadsTests|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest|AppFrameTests|SourceStart|LoopReadingTests|LoopColorsTest'
✔ Test run with 12 tests in 5 suites passed after 1.353 seconds.
✔ Test run with 21 tests in 4 suites passed after 2.338 seconds.
✔ Test run with 92 tests in 12 suites passed after 3.252 seconds.
✔ Test run with 117 tests in 23 suites passed after 3.579 seconds.
✔ Test run with 37 tests in 9 suites passed after 0.029 seconds.
✔ Test run with 36 tests in 6 suites passed after 8.885 seconds.
✔ Test run with 156 tests in 27 suites passed after 0.903 seconds.
✔ Test run with 114 tests in 21 suites passed after 1.373 seconds.
✔ Test run with 289 tests in 41 suites passed after 0.648 seconds.
✔ Test run with 88 tests in 13 suites passed after 0.821 seconds.
✔ Test run with 20 tests in 2 suites passed after 0.196 seconds.
```

### Android checks

**Build and host tests.** 151 passing tests across the reader core (52), PDF (3), UI components (36), theme (12), updater (29) and app startup/session tests (19), with zero skips, failures or errors in those reports. Debug app and instrumentation builds and the focused Detekt tasks passed. These checks overlap earlier reports.

```sh
./gradlew --offline --max-workers=1 :feature:reader-epub:assembleDebugAndroidTest :feature:reader-comics:assembleDebugAndroidTest :app:assembleDebug :app:assembleDebugAndroidTest :core:ui-theme:testDebugUnitTest :core:ui-components:testDebugUnitTest :app:detekt :feature:reader-core:testDebugUnitTest :feature:reader-core:detekt --continue
./gradlew --offline --max-workers=1 :app:testDebugUnitTest --tests '*ObserveAppCatalogSnapshotsUseCaseTest' --tests '*RoomReaderSessionStoreTest' :app:detekt :app:assembleDebug :app:assembleDebugAndroidTest :feature:updates:testDebugUnitTest :feature:updates:detekt --continue
./gradlew --offline --max-workers=1 :feature:reader-comics:assembleDebugAndroidTest :feature:reader-epub:assembleDebugAndroidTest :feature:reader-comics:detekt :feature:reader-epub:detekt --continue
./gradlew --offline --max-workers=1 :core:ui-components:testDebugUnitTest :core:ui-components:detekt :app:assembleDebug :app:assembleDebugAndroidTest --continue
./gradlew --offline --max-workers=1 :feature:reader-core:testDebugUnitTest :feature:reader-core:detekt :feature:reader-pdf:testDebugUnitTest :feature:reader-comics:assembleDebugAndroidTest :app:assembleDebug :app:assembleDebugAndroidTest --continue
./gradlew --offline --max-workers=1 :app:assembleDebugAndroidTest :app:detekt --continue
./gradlew --offline --max-workers=1 :core:ui-theme:testDebugUnitTest :core:ui-theme:detekt --continue
```

**Appearance.** `node docs/design/loop-system/implementation/native-palettes.cjs <iOS checkout>/ios` confirmed 11 palettes × 12 roles. The two native LoopColorsTest suites now check all 181 reference contrast pairs per platform. This covers seven foreground roles on two surfaces and both filled button pairs at 4.5 or better per fixed theme plus the five paper body pairs at 10 or better. The Swift rerun adds two distinct passes to the totals above. It repeats resolvesEveryFixedPalette. These measurements do not cover photo overlays, dynamic Android colors or physical displays.

```text
scripts/kit-test.sh --jobs 1 --filter LoopColorsTest
✔ Test run with 3 tests in 1 suite passed after 0.703 seconds.
```

**Updater.** The controller fixture checks that returning without permission reopens the explanation and that a later unrelated resume cannot send the file to the installer. Existing fixtures cover a successful permission return and a cancelled attempt. The test uses FakeInstaller only.

**Offline walkthrough.** The read-only API 33 emulator initially contained local QA data. Clearing the ephemeral app data retained Android's existing install timestamp, so onboarding correctly stayed closed for an upgrade. A fresh debug install in the same disposable emulator showed setup. With Wi-Fi and mobile data off, the password field and disabled Connect action were visible above the software keyboard. No credentials were typed or submitted. Back and Not now led to Local. Cancelling the system picker returned to an unchanged library. After correcting the wrapped second action, importing the same Field Notes PDF from Downloads opened page one. The second thumbnail opened page two. Rotating, returning and cold-launching into System dark retained 50% progress. Continue reopened page two. Double tap and drag zoomed and panned the actual document. Compact-height and tablet captures show the dock before and after the thumbnail change.

At 1280 × 800 dp with font scale 1.3, Parallel showed the reading pane and grid side by side. Hiding shelves released the pane. This choice is scoped to the screen. High Contrast persisted on cold launch with the same document, position and cover. System animations were also disabled for the phone resume and tablet checks. These are geometry and state observations, not a timing benchmark.

**Emulator suites.** The first phone run passed nine app cases, 29 of 30 comics cases and five of six Readium EPUB cases. One comics test expected a single-page label for a spread. It now checks both “2–3 / 4” and 75% before verifying that no resume anchor was written early. The compact EPUB fixture opens the Page tab and scrolls to Sepia before checking per-book and default persistence. Both targeted reruns passed. At 130% the first tablet pass was six of seven. The retry alignment test measured a merged row instead of its title. The revised test verifies both elements are displayed, compares the title's own rectangle with the button and preserves the exact action sequence. The second tablet run passed all seven tests in 15.06 seconds.

**Final phone rerun.** The updated debug builds ran on the read-only emulator at 390 × 844 dp. All 46 tests passed in the full rerun. The seven tablet cases repeat phone scenarios at a wider size and larger font. The active ambient test compares pixels before and after motion and while inactive or in High Contrast. The reader suites exercise gesture direction, zoom, panning, spread restoration, background persistence, curl cancellation, the Readium viewport, the contents sheet, the layout default and paper preference storage.

```sh
pkg=com.example.unifiedreader
runner=androidx.test.runner.AndroidJUnitRunner
adb -s emulator-5586 shell am instrument -w -e class "$pkg.LoopImportTest,$pkg.LoopSourceFlowTest,$pkg.LoopRecoveryTest,$pkg.LoopAmbientTest" "$pkg.test/$runner"
# Time: 21.365   OK (10 tests)
adb -s emulator-5586 shell am instrument -w "$pkg.feature.reader.comics.test/$runner"
# Time: 60.902   OK (30 tests)
adb -s emulator-5586 shell am instrument -w "$pkg.feature.reader.epub.test/$runner"
# Time: 31.966   OK (6 tests)
# On the 1280 × 800 dp emulator with 1.3 font scale
adb -s emulator-5586 shell am instrument -w -e capture true -e class "$pkg.LoopSourceFlowTest,$pkg.LoopRecoveryTest" "$pkg.test/$runner"
# Time: 15.06   OK (7 tests)
```

The [gallery](native/index.html) adds 40 images in ten groups. The two disposable Apple simulators were deleted and the read-only emulator was stopped. Both worktrees remain uncommitted at their original revisions.

### Review notes by file

- **Swift** · AppEmptyState, SettingsLayout+Views, ThemeMode, TranslationCopy, YabaiOrientationDelegate, Info.plist, PdfReaderScreenState and ObserveAppCatalogSnapshotsUseCase. Added the simulator-only LoopAcceptanceTests. Added package regressions in AddedPdfPhoneTest, ObserveAppCatalogSnapshotsUseCaseTest and LoopColorsTest. Updated the matching wording assertions in AddedSettingsParityTests, AddedCopyTests, TranslationRoundOneTests and TranslationScreensAddedTests.
- **Kotlin** · AppEmptyState, ReaderOpeningLayer, ReaderChrome, LocalBookImport and ObserveAppCatalogSnapshotsUseCase. Added LoopImportTest and extended LoopRecoveryTest, ObserveAppCatalogSnapshotsUseCaseTest, AppViewModelTestSupport, LoopColorsTest and AppUpdateControllerTest. Corrected the steps in ComicsReaderRestoreSmokeTest and EpubReaderEdgeTapSmokeTest. Reduced literal-paddings.txt counts.
- **Port plan note** · This was runtime verification of existing modules. No new Kotlin module or wholesale test port was attempted. The iOS suite adds six UI cases and four package checks. The matching delayed hydration case, native contrast tests and PDF regression are included above. iOS uses Files, its own measured PDF viewport and a portrait phone library. Android uses its system picker and retains fit-page behavior. The Android installer has no iOS counterpart. Record the simulator evidence and outstanding acceptance gaps in the next port review. IOS_PORT_PLAN.md stays untouched.

### Remaining acceptance and rollback

| Scope | Pending |
| --- | --- |
| iOS | Repeat the complete sequence in one fresh run. Check interactive back, backgrounding mid-turn, keyboard, VoiceOver, Reduce Motion, accessibility text sizes beyond XXXL, multiwindow resizing and the other document formats in the app. The iPad test override does not enable iPad distribution. |
| Android | Check TalkBack traversal and focus, larger accessibility sizes, multiwindow, interrupted activity and process recovery during picker reads, real grant revocation and the remaining reader layouts. The lost-grant case injects a provider failure. System permission UI and package installation remain outside the fixture checks. |
| Both | Verify controlled remote failover, invalid credentials, network transitions, slow or interrupted transfers, queue recovery, pending edits, duplicates, damaged and moved books, completion, offline translation, secure settings and sharing. No live services were used. The existing queue does not provide byte progress for a single active book. The previous section's remaining work still applies where it has not been superseded. |
| Review | Compare the other screen states, themes, papers, contrast over covers, motion and screen-reader behavior. The 192 design starts are a reference set. The gallery documents selected native runs. No launch, performance or accessibility certification is implied. |

**Rollback.** No database migration or new preference key is required. Review the UI adjustments separately from the reader geometry and catalog startup fixes. If a layout must be withdrawn, restore only the associated component changes while keeping the saved keys, session store, reader data and regression coverage. Keep the existing iPhone device-family setting. No deployment was performed.

## 13 December 2026 · Connect and sync through release review

[Connect](native/index.html#connect) · [First sync](native/index.html#syncfailed) · [Downloads](native/index.html#transfers) · [Uploads](native/index.html#uploads) · [Reader](native/index.html#reader) · [Settings](native/index.html#settings) · [Filter order](native/index.html#filter-order) · [Android updater](native/index.html#updater)

**Current position** — The implementation sequence has reached 8.1, the last of 33 groups. This is a partial acceptance pass. The 192 starting scenarios describe the design. Native coverage is more limited, particularly for document rendering, recovery, transfers and iPhone interactions. No release, live account, real device, signing change, data migration or updater installation was involved. Work remains local at Android cbc663eb and iOS 220f4a1b. Swift changes stay under the separate checkout’s ios directory.

### Native changes and limits

| Step | Android | iOS |
| --- | --- | --- |
| 5.2 · Connect and sync | SourceStartFlow and ServerConnectionForm use a full-width native form, optional backup address, explicit Cancel, provider accent and a separate first-sync result. Back from setup cancels the pending sign-in. Settings reconnect also offers Cancel. | SourceStartFlow, ServerConnectionForm and the native navigation binding handle Cancel and Back. The first-sync task checks the selected server, sign-in state and cancellation before it starts a refresh. |
| 5.3 · Local import | LocalBookImport counts outstanding picker reads. UnifiedReaderRoute shows activity and AppToasts offers Choose file on a failed read without retaining a URI for retry. | AppOwnerBooks and AppStatePublication track active reads. UnifiedReaderRoute shows the activity and reopens the existing Files picker only on request. Cancellation avoids a spurious file error. |
| 5.4 · Transfers | DownloadsSheet shows the running title, file progress and section counts. Clear history explicitly keeps downloaded files. AppBookRow now places unlabeled trailing lambdas after the cover and title. This also fixes Journal and search rows. | DownloadsSheet shows the same counts, file progress and history action using the native queue. No new queue persistence or worker semantics on either platform. |
| 5.5 · Progress and accounts | SyncStatusSettingsPage distinguishes failed uploads from waiting items and retains the original Retry now action. SourceLibraryGroup names the separate library refresh. Cover preload is independent. | Same status and action split. Both keep the existing Keep on this device action for uploads whose books have left the server library. No general account removal or storage promise was added. |
| 6.1 · Reader shell | ReaderChrome, ReaderDockProgress and ReaderOpeningLayer use Loop title and action roles. The 48 dp track exposes a set-progress accessibility action. Chapter ticks and reversed seeking remain available. A static opening line replaces movement when system animations are disabled. | ReaderChrome, ReaderDockProgress, AppReaderProgressTrack and ReaderOpeningLayer use the matching roles and a 48 pt touch area. The reader retains its independent page colours and has no library ambient light. |
| 6.2–6.3 · EPUB and translation | EpubReaderPreferencesPane highlights the active paper. EpubTableOfContentsSheet, EpubFootnoteSheet and TranslationPanelContent use book typography. | AppReaderTextControls and the matching Swift views use the same roles. The five reader papers, text engine, anchor handling, note links and translation providers are unchanged. |
| 6.4–6.6 · Fixed pages, comics and completion | PdfReaderChrome and ComicPagesPanel use Loop selection and page cues. JournalFinishedScreen uses a book title. | The corresponding Swift surfaces keep native gestures, ordering and book artwork. No changes to completion thresholds, next-book selection, recovery policy or storage. Recovery screens still need a separate comparison. |
| 7.1 · Settings | SettingsHub uses group dividers and accessible headings. FilterChipsSettingsPage adds Move up and Move down to the existing drag and visibility controls, scoped to the current source. | SettingsHub and FilterChipsSettingsPage follow the same grouping. The menu rejects stale moves after a source or order change. Existing tag review and saved filters remain in place. |
| 7.2 · Languages and notices | DeepLKeyDialog, TranslationSettingsContent and LicensesSettingsPage use Loop typography. | Corresponding Swift views use YabaiUI styles. Language downloads, secure storage, notices and key validation keep their existing platform implementations. |
| 7.3 · Updater | AppUpdateDialogs and AppUpdateCopy use received bytes and an indeterminate bar when total size is unknown. An interrupted download also omits a missing total. Package checks, permissions and installer wiring are unchanged. | Android only. |

**Sign-in lifecycle** — RemoteSourceConnectionController owns the job or task. Cancel clears transient password input during an active connection and does not cancel a library sync. Each provider checks cancellation before persisting a session. The controller checks again after the asynchronous connection and cache operations before publishing their results. Cancellation cannot reverse an already committed sign-in. The controller uses the stored session when available. Try again runs sync against the existing account. An already started sync can finish after leaving setup. No prototype credentials or server simulation enter production.

**Files and boundaries** — The connection changes also touch AppRemoteSourcesCoordinator, AppViewModel, SourceSettingsEntry, SourceSettingsPage, AppKavitaCoordinator and AppGrimmoryCoordinator on both platforms. Android wires the callbacks in SourceStartRoute and Swift in SettingsRoute. Android reader-pdf and translation now use the existing core/ui-theme module. Settings removed obsolete detekt baseline entries. No new suppressions or third-party libraries were added. Swift centralizes type variants in YabaiUI/LoopBookControls.swift, including the existing JournalItemPage title. No new iOS-only framework API was needed. System, the eleven named themes and stored theme keys remain available. Signal and Stacks remain alternatives.

### Checks for 5.2–8.1

**Android** — The focused unit test reports contain 1,038 passing cases with zero skips, errors or failures. Counts by module are app 34 selected, Repository 14 selected, Kavita 100, Grimmory 50, Library 225, Lists 65, Settings 55, Downloads 49, reader core 52, EPUB 110, comics 133, PDF 3, translation 31, Journal 89 and updates 28. Repeated runs count once. The debug app and test APKs compiled. Detekt passed on the affected modules. Debug lint for Settings, Downloads and updates reported only existing baseline hints. There are build deprecation warnings, including the test rule API.

```sh
./gradlew --offline --max-workers=1 :app:testDebugUnitTest --tests '*RemoteSourceConnection*' --tests '*AppRemoteSources*' --tests '*AppToastsTest' --tests '*AppPendingRemoteSync*' --tests '*SourceConnectivity*' :feature:settings:testDebugUnitTest :feature:downloads:testDebugUnitTest :feature:downloads:detekt :source:grimmory:testDebugUnitTest :source:kavita:testDebugUnitTest :app:detekt :feature:settings:detekt :source:kavita:detekt :source:grimmory:detekt :app:assembleDebug :feature:reader-core:testDebugUnitTest :feature:reader-core:detekt :feature:reader-epub:testDebugUnitTest :feature:reader-epub:detekt :feature:reader-comics:testDebugUnitTest :feature:reader-comics:detekt :feature:reader-pdf:testDebugUnitTest :feature:reader-pdf:detekt :feature:translation:testDebugUnitTest :feature:translation:detekt :feature:journal:testDebugUnitTest :feature:journal:detekt :feature:updates:testDebugUnitTest :feature:updates:detekt :app:assembleDebugAndroidTest :feature:settings:lintDebug --continue
# BUILD SUCCESSFUL in 2m 7s
./gradlew --offline --max-workers=1 :app:assembleDebugAndroidTest :app:detekt :feature:settings:lintDebug :feature:downloads:lintDebug :feature:updates:lintDebug --continue
# BUILD SUCCESSFUL in 2m 47s
./gradlew --offline --max-workers=1 :app:assembleDebug :app:assembleDebugAndroidTest :feature:updates:testDebugUnitTest :feature:updates:detekt :feature:updates:lintDebug --continue
# BUILD SUCCESSFUL in 1m 42s
./gradlew --offline --max-workers=1 :app:assembleDebug :app:assembleDebugAndroidTest :app:detekt :core:ui-components:detekt :feature:journal:testDebugUnitTest :feature:library:testDebugUnitTest :feature:lists:testDebugUnitTest :feature:downloads:testDebugUnitTest --continue
# BUILD SUCCESSFUL in 1m 53s
```

**Android runtime** — A disposable, read-only API 33 emulator ran the debug component tests at 390 × 844 dp. LoopSourceFlowTest exercises backup URL disclosure, Cancel, Back, one successful sign-in followed by a failed sync, retry without a new account, and the accessibility action for reading position. LoopRecoveryTest covers separate upload retry, per-source filter movement, Stop, retry and Clear history callbacks, row alignment, mirrored taps and updater dialogs. The updater used fixtures for notes, permission dismissal, unknown size, interruption, storage, package, signature, version and checksum errors. No updater download, settings launch or installation was performed. Both LoopListEditorTest cases also passed.

The first full capture run took 238.252 s and returned 20 passes and one failure. LoopCatalogTest timed out on a five-second wall-clock wait for an animated search close. The test now checks the exact outcome on Compose idle. The second run used the same build with the corrected test and omitted screenshot capture. All 21 tests passed together in 241.818 s, including the corrected search, downloads layout assertion, book details, navigation, shelves, Journal and ambient motion. The emulator was stopped after verification.

```sh
./gradlew --offline --max-workers=1 :app:assembleDebugAndroidTest :app:detekt :data:repository:testDebugUnitTest --tests '*RemoteServerAddressFailoverTest' --tests '*RemoteAccessSessionSupportTest' --tests '*RemoteSourceConnectivityPolicyTest' --tests '*EncryptedSourceSessionStoreTest' --continue
# BUILD SUCCESSFUL in 1m 37s
adb -s emulator-5586 shell am instrument -w -e class "com.example.unifiedreader.LoopCatalogTest,com.example.unifiedreader.LoopRecoveryTest,com.example.unifiedreader.LoopSourceFlowTest,com.example.unifiedreader.LoopListEditorTest,com.example.unifiedreader.LoopJournalTest,com.example.unifiedreader.LoopNavigationTest,com.example.unifiedreader.LoopBookHostTest,com.example.unifiedreader.LoopAmbientTest,com.example.unifiedreader.LoopShelvesTest" "com.example.unifiedreader.test/androidx.test.runner.AndroidJUnitRunner"
# OK (21 tests)
```

**Swift package** — 485 selected tests passed on macOS, including the UI architecture checks. The command ran in the worktree’s ios directory. The package runner reported the following final lines across its test products.

```text
scripts/kit-test.sh --jobs 1 --filter 'FeatureSettingsTests|SourceStart|RemoteSourceConnection|AppGrimmoryCoordinator|AppKavitaCoordinator|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest|FeatureDownloadsTests|AppToastsTest|AppStateOwnerAddedTest|LocalDocument|SourceConnectivity|AppFrameTests|SourceSettings|AppPendingRemoteSync|ReaderDock|ReaderChrome|ReaderOpening|ReaderOverlay|ReaderPageNumbers|EpubReaderPreferences|EpubProgress|EpubTableOfContents|EpubFootnote|TranslationPanel|TranslationSession|TranslationSettings|PdfReaderChrome|PdfReaderScreen|ComicPages|ComicReaderCompletion|JournalFinished|ReaderCompletion|SourceOrder|DeepLKey|JournalItemPage'
✔ Test run with 9 tests in 3 suites passed after 4.236 seconds.
✔ Test run with 22 tests in 5 suites passed after 3.652 seconds.
✔ Test run with 11 tests in 2 suites passed after 0.069 seconds.
✔ Test run with 117 tests in 23 suites passed after 20.465 seconds.
✔ Test run with 33 tests in 5 suites passed after 0.064 seconds.
✔ Test run with 22 tests in 5 suites passed after 0.011 seconds.
✔ Test run with 3 tests in 2 suites passed after 0.031 seconds.
✔ Test run with 3 tests in 2 suites passed after 3.394 seconds.
✔ Test run with 1 test in 1 suite passed after 0.007 seconds.
✔ Test run with 5 tests in 2 suites passed after 0.008 seconds.
✔ Test run with 88 tests in 13 suites passed after 1.291 seconds.
✔ Test run with 6 tests in 1 suite passed after 0.006 seconds.
✔ Test run with 23 tests in 3 suites passed after 0.766 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.002 seconds.
✔ Test run with 5 tests in 2 suites passed after 0.037 seconds.
✔ Test run with 16 tests in 2 suites passed after 0.021 seconds.
✔ Test run with 1 test in 1 suite passed after 0.006 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.009 seconds.
✔ Test run with 68 tests in 11 suites passed after 0.736 seconds.
scripts/kit-test.sh --jobs 1 --filter 'RemoteAccessSessionSupportTest|RemoteServerAddressFailoverTest|RemoteSourceConnectivityPolicyTest|KeychainSourceSessionStoreTests'
✔ Test run with 41 tests in 4 suites passed after 0.037 seconds.
```

Both repository test selections use fixtures for address failover, connectivity, session handling and storage. The Swift storage tests inject MemorySecureStorage. They do not exercise a live Keychain.

**Test parity** — RemoteSourceConnectionLifecycleTest and RemoteSourceConnectionControllerTest cover cancellation with both providers, surviving stored sessions and independent sync. AppToastsTest checks file retry on each platform. These are two paired additions to existing suites. Swift SettingsFlowAddedTests adds cancellation before a late first sync and stale menu checks. DownloadsSheetAddedTests adds section-count assertions. Android AppUpdateCopyTest covers unknown download lengths. The APK updater is intentionally excluded from Swift. The new Android Compose cases have no iPhone UI test equivalents in this pass. This was an extension of existing modules, with no wholesale test port or skipped module migration.

**Visual iteration** — Compared the offline references with Graphite renders of real components and synthetic test data. Removed the extra panel inset from sign-in on both platforms, corrected the dark Android Back icon, separated Settings groups with hairlines, and corrected the misplaced download actions. The gallery includes 117 valid image entries across 37 groups after adding nine groups and 26 images, including eight Android and nine macOS captures. The SwiftUI images are 390 pt NSHostingView renders on macOS. They omit the iPhone system chrome, keyboard and navigation stack. The Android images come from component tests on the temporary emulator. They do not prove a live account, document engine or installer flow.

### Remaining acceptance work

| Scope | Next verification |
| --- | --- |
| Android | Recheck connection and import with a keyboard, TalkBack, large text, activity recreation and tablet layouts. Test picker cancellation, lost document grants and offline local titles. Exercise Android-specific reader gestures and restoration. Updater fixture coverage still needs interrupted lifecycle and permission return checks without installing software. |
| iOS | The local port rules assign simulator builds to the reviewer. Run the iPhone and iPad app scheme, test interactive Back and cancellation with VoiceOver, Dynamic Type, keyboard, Files, swipe navigation, restored selection and rotation. No simulator result is claimed here. |
| Both · sources and transfers | Use controlled services to check primary/backup failover, invalid credentials, network loss and reconnection, slow sync, late persistence races, duplicates, partial uploads, per-series precedence and queue recovery after relaunch. DownloadEntry exposes completed files and no byte stream. One active file has indeterminate progress. Byte reporting needs transfer-service support. Stop-after-file and Undo remain unverified. No synthetic percentages or undo timer were added. |
| Both · readers and settings | Check EPUB reflow, continuous/spread layouts, notes and return, language download and offline translation, secure key lifecycle, OS sharing, PDF gestures, archive formats, RTL spreads, completion, damaged or moved files and timeouts with disposable content. Verify tag changes against temporary and saved filters and compare the real notices. |
| Both · release review | Finish visual comparisons at phone and tablet sizes, launch and resume, light/dark System changes, all theme and paper combinations, reduced motion and accessibility checks. Earlier outstanding checks below still apply unless superseded here. |

**Rollback** — Retain all original stores, reader engines, routes and provider contracts. Before any rollout, preserve a scoped diff of these files and the added files in each checkout. Revert presentation changes together with their callers and revert the connection actions together with their controllers if needed. Re-run the focused tests and check existing preferences and offline titles. Avoid reverting other worktree edits or clearing app storage. No schema rollback is required.

**Suggested IOS_PORT_PLAN note** — Loop now covers connection cancellation, import feedback, transfers, sync status, reader controls and Settings. Swift package checks passed. iPhone and iPad interaction and document acceptance remain open. The plan was left for the reviewer.

## 13 December 2026 · List editors and source setup

### Native changes

| Step | Android | iOS |
| --- | --- | --- |
| 4.3 · Manual lists | NewListDialog and UserListEditor use LoopNameField. Tap a title or its options button to move or remove. Drag still uses AppReorderState. Order changes stay in the draft. | NewListDialog and UserListEditor use the same type treatment. Tapping the title opens an action sheet with its position. The sheet resolves the row by identifier. Drag and the native toolbar remain available. |
| 4.4 · Smart lists | ListEditorChoice opens sort and limit sheets. The rule picker and value pages use Loop sheets. Save rule has a full row. Compact previews show two covers at once, with the original horizontal scroll and cap. | The order and limit controls open AppSideSheet. Rule editing keeps the original state owner, asynchronous counts and filter conversion. The same two-cover preview follows the order controls. |
| 4.5 · Import and failed writes | The existing Android document picker and CBL parser keep missing issues in sequence. The header counts unresolved CBL entries. ListsRouteState and the save callbacks keep the editor open for retry. | The existing iOS picker and CBL import are available. UserListPageState uses the updated summary. AppListDrafts acknowledges server completion and ListsTopBar keeps failed drafts. |
| 5.1 · Choose a source | SourceStartFlow uses the actual eligible servers plus Files on this device. DrawerOrderSettingsGroup adds Move up and Move down to the drag handles. | SourceStartChoices keeps the native navigation stack, initial-server deep link, file picker and cancellation. SourceOrderSettingsGroup adds native menu alternatives to drag. |

**Behavior** — The manual list editor preserves name, description, order and removals until Done. The delete dialog names the list and explains that books stay in the library. Existing list membership, add-books selection, store deletion and library-file operations remain separate. The smart editor retains local limits and uses the existing rule evaluator. Server shelves still have their server-specific restrictions.

A save request belongs to one open editor or Lists creation dialog. A second tap cannot submit the same pending draft. A failed manual or smart server edit leaves the same draft available for another explicit save. Dismissing or replacing a draft stops a late reply from closing a new editor. An error can still trigger a notification. A missing server can no longer silently redirect a selected destination to this device. This is in-memory recovery for the Lists routes. It cannot undo a write already accepted by a remote service. No automatic replay, extra persistence, server API or schema was added. The separate Add to list and Save filters dialogs retain their own creation callbacks.

First launch offers Not now. Adding a source uses Back. Both use the current source order and omit connected servers. The existing switcher, saved startup source and independent reader papers are unchanged.

### Checks and remaining work for 4.3–5.1

[Manual lists](native/index.html#editing) · [Smart lists](native/index.html#rules) · [Partial import](native/index.html#import) · [Choose a source](native/index.html#sources) · [Order sources](native/index.html#source-order)

**Android** — All 133 unit tests passed with no skips (65 Lists, 13 Navigation, 55 Settings). Debug app and instrumentation APKs compiled. Detekt passed for the app, UI components, Lists, Settings and Navigation. Removed two obsolete line-length entries from the Settings baseline. Debug lint reported no new warnings or errors in those three feature modules. The existing lint baselines filter two warnings in Settings and one in Navigation. The two LoopListEditorTest cases later passed in the Android run above.

```sh
./gradlew --offline --max-workers=1 :core:ui-components:detekt :feature:lists:detekt :app:detekt :feature:lists:testDebugUnitTest :app:assembleDebug :app:assembleDebugAndroidTest --continue
# BUILD SUCCESSFUL in 1m 14s
./gradlew --offline --max-workers=1 :feature:settings:detekt :feature:settings:testDebugUnitTest :feature:navigation:testDebugUnitTest :app:assembleDebug :app:assembleDebugAndroidTest --continue
# BUILD SUCCESSFUL in 1m 9s
./gradlew --offline --max-workers=1 :feature:navigation:detekt :feature:navigation:testDebugUnitTest :app:assembleDebug :app:assembleDebugAndroidTest :feature:lists:lintDebug :feature:settings:lintDebug :feature:navigation:lintDebug --continue
# BUILD SUCCESSFUL in 5m 59s
./gradlew --offline --max-workers=1 :feature:lists:testDebugUnitTest :feature:lists:detekt
# BUILD SUCCESSFUL in 19s
```

**Swift package** — All 297 selected tests passed on macOS, including 9 UI architecture checks, 24 app tests, 115 Settings tests, 23 Navigation tests, 111 Lists tests, 3 Journal source-order tests and 12 source-order and list-rule tests. This run includes the four draft acknowledgement cases, nested rule evaluation and menu moves at both ends of the source list. An earlier incremental build mixed module versions. The final package run rebuilt the affected targets. Both checkouts passed `git diff --check` at cbc663eb and 220f4a1b.

From the iOS checkout's ios directory, the command and per-run final lines were

```text
scripts/kit-test.sh --jobs 1 --filter 'FeatureListsTests|AppListsHostsTests|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest|AppListsViewModel|ListRulesTest|FeatureSettingsTests|SourceStart|SourceNavigation|SourceOrder'
✔ Test run with 9 tests in 3 suites passed after 0.905 seconds.
✔ Test run with 24 tests in 3 suites passed after 5.324 seconds.
✔ Test run with 115 tests in 23 suites passed after 2.749 seconds.
✔ Test run with 23 tests in 6 suites passed after 0.371 seconds.
✔ Test run with 111 tests in 22 suites passed after 1.407 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.015 seconds.
✔ Test run with 12 tests in 3 suites passed after 0.027 seconds.
```

**SwiftUI evidence** — Rendered seven isolated components with NSHostingView at 390 pt on macOS, using in-memory fixtures. Compared them with six offline Loop references. Changed the editable name to a large serif title with a persistent label and moved long choices below the control title to avoid clipping. The CBL preview uses the parser and preserves the missing second position between two readable entries. The source chooser shows only the unconnected server and local files after one fixture connection. These images omit the iPhone app shell, navigation, keyboard and document picker. The gallery check found 91 valid image entries across 28 groups.

**Visual follow-up** — The native smart editor uses taller grouped rows than Loop. At 390 pt the preview shows only the upper part of the jackets before scrolling. The design fits two full jackets. Recheck that density on phones with the real toolbar and at large text sizes before tightening it.

**Scope and parity** — The new shared pieces are LoopNameField in each UI kit and ListEditorChoice in each Lists feature. The editor changes cover NewListDialog, UserListEditor, SmartListEditor, its parts and rule sheets, UserListBooks, UserListPage and ListsRouteState. Android wires ListEditorSave through AppListsModule and ListsRoute. Swift wires completion through AppListDrafts, AppListsModule, AppServerLists, ListsRoute, ListsTopBar and ListsTab. SourceStartFlow and the two platform order groups retain the existing actions. Android offers row options and iOS uses native sheets and menus. No new iOS-only framework API is required.

Four ListEditorSaveTest cases and a nested-rule test were added on both platforms. Swift adds a menu test for source order and edge moves. Android's two Compose cases exercise draft moves, removal, delete confirmation and changing or clearing the smart limit. Their UI checks still need a native iPhone equivalent. This pass extends existing ported suites. The suggested IOS_PORT_PLAN entry is “Loop list editing and first source chooser implemented, device acceptance pending.”

**Runtime limits** — The host was under severe memory pressure with about 21 GB of swap in use. No new emulator, iPhone simulator or real-account runs for this group. Earlier device captures cover earlier steps only.

| Platform | Remaining checks |
| --- | --- |
| Android | Check the keyboard and drag handles, enlarged text, TalkBack, Add Books and return, cancel, list-only deletion in a disposable store, and saved source order after relaunch. |
| iOS | Build the iPhone scheme and compare compact and expanded layouts. Check the toolbar, keyboard, VoiceOver, drag and menu alternatives, Add Books and return, cancellation, list-only deletion and restored source choice. |
| Both | Exercise picker cancellation and import with a disposable CBL. Verify offline, failed and partly accepted writes with controlled providers. Check retry and dismissal through the app and repeat theme, text scale and motion checks. |

**Follow-up** — The subsequent 5.2 pass above added connection cancellation and retried the list editor tests on Android.

## 13 December 2026 · Catalog, Aurora and Lists

[Order](native/index.html#ordering) · [Pick books](native/index.html#selection) · [Filters](native/index.html#filters) · [Search](native/index.html#search) · [Journal](native/index.html#hours)

### Catalog implementation

| Step | Android | iOS |
| --- | --- | --- |
| 2.3 · Sort and display | LibraryBrowseControls opens the shared sheet. Five accessible stops change the existing grid size. AlphabetNavigationRail uses the Loop accent. | LibraryBrowseControlsState continues to own ordering and sizing. LoopCoverScale includes an adjustable action. AppLetterStrip uses the accent. |
| 2.3 · Selection | Long press, More → Select and Space on a focused cover use the existing eligibility rules. The lower bar exposes list, download and status callbacks. Ctrl+A selects all and Escape cancels during selection. | LibraryGridCoverCard handles Space and touch. LibrarySelectionTopBar has Command+A and Escape. LibrarySelectionBottomBar uses the screen’s existing selection actions. |
| 2.4 · Filters | LibraryFilterSheet and its dock use the same overview controls and state. Applied filters have separate edit and remove targets. Exact page fields precede the histogram. | LibraryFilterSheet keeps native page navigation. AppRemovableChip gets independent full-height actions. Exact fields, range drag and unknown-length handling retain their owners. |
| 2.5 · Search | LibrarySearchPanelHost now supplies the visible catalog for blank queries. The field, grid and empty search state can clear the query. | LibrarySearchPanelState derives recent rows on catalog updates and keeps the blank-query submit action inert. The grid and panel can clear a miss. |

Choosing a sort commits immediately. Cover size, fade and shape stay open until dismissal. Selecting hides the home shelf. Selection for adding books to a named list keeps its separate Done flow. The reading status bands show actual contextual counts, including zero. A missing count displays a dash. Each tap uses the existing multi-value filter toggle. The prototype’s numeric data was not used for production. The search panel shows up to six recently read titles from the visible catalog, ordered by positive last-read timestamp. With no history it retains the hint. No search terms or new preferences are persisted. Tag suggestions, opening a result, showing all and canceling use the existing host outcomes.

### Journal and Lists implementation

| Step | Android | iOS |
| --- | --- | --- |
| 3.1 · Aurora | JournalWhenYouReadPanel leads the Time group. The calendar follows and the summary retains pages, days, finishes and media split. | JournalAurora uses the same ordering. The existing derived-state cache includes the selected period’s hours and time zone. |
| 3.2 · Detail | The hour, page and monthly duration panels open a Loop sheet with every bucket, including zeros. | JournalDetailsButton uses AppSideSheet for the corresponding values. The native day and item routes remain available. |
| 3.3 · Review | JournalItemRating exposes a Clear rating button alongside the half-star control. The journal sheet uses Loop chrome. | JournalItemPage clears via the editor owner. The star accent changes only in the review layout. |
| 4.1 · Place | ListsPlaceOrderSheet exposes the current place’s actual sorts. List tiles use the Loop selection color. | The place control in ListsScreen opens a Loop sheet with the current choices. Visibility remains device-local. |
| 4.2 · Reading order | UserListHeader gives Read or Continue a full-width row below the mosaic and metadata. | UserListPage places the same full-width action outside the wrapping rule chips. |

The year uses the same local-clock splitting as a month across the full selected year. The original monthly totals are still available. Detail durations show hours, minutes and seconds without wrapping at 24 hours. Charts are static, including under Reduce Motion, and run no offscreen clock. High Contrast omits the gradient. Signal and Stacks remain design alternatives. Ratings still use the existing save path with the current note. History shows session counts and durations. Removal retains the native confirmation and data scope. List pages still use nextToRead, preserve list-local narrowing, and leave series collections without a book action. Rule chips on read-only lists are disabled.

### Checks for this pass

The gallery compares local prototype references with native components and isolated fixtures. The 390 pt SwiftUI captures used a Mac NSHostingView. The initial ImageRenderer pass could not draw the native text field and switch. Replaced it with an offscreen hosting view. Mac typography can differ from iPhone, including a Core Text fallback for New York. The host renders component content without the surrounding iPhone sheet, keyboard or tab controller.

**SwiftUI** — The first two package builds picked up mixed object versions while the library callback and hourly calculation were being edited. The next complete build passed 780 tests in six reports (9 + 19 + 370 + 70 + 138 + 174). LoopCatalogTests covers cancellation, bulk completion without opening, multiple statuses and reset, scoped recent reads, the six-title cap and empty submission. JournalStateComputerTest verifies that the hourly buckets sum to the year’s monthly buckets for a midnight crossing and a session clipped at New Year. The same test checks a duration longer than 24 hours.

After the final rating, segment and Lists edits, a new single-worker build of the YabaiApp package target completed in 376 seconds. Refreshed the Mac captures with those objects. The follow-up run used previously compiled tests for list logic and host actions (106 + 21) plus nine repeated source rules. It did not rebuild all test binaries. The commands below ran inside the iOS checkout with the same local SwiftPM cache, module, security and configuration paths as the kit script.

```sh
scripts/kit-test.sh --jobs 1 --filter 'FeatureLibraryTests|FeatureLibraryShelvesTests|RuleTest|AppFrameTests|LetterStrip|LoopCatalog|LibraryRouteTests|FeatureJournalTests|CoreModelTests'
cd YabaiKit
swift build --disable-sandbox --cache-path .build/spm-cache --config-path .build/spm-config --security-path .build/spm-security --jobs 1 --target YabaiApp
../scripts/kit-test.sh --jobs 1 --skip-build --filter 'FeatureListsTests|AppListsHostsTests|AppLayoutRuleTest|FeatureMaterialImportRuleTest|DesignSystemRuleTest'
```

**Android** — The debug app, app instrumentation, library instrumentation and journal instrumentation APKs compiled offline. XML reports total 503 unit tests with zero failures, errors or skips (93 model, 36 components, 225 library, 89 journal and 60 Lists). The range suite includes crossed typed bounds, snapping and open ends. The model tests include within-facet alternatives, cross-facet intersections and contextual counts. Lint passed for the app, shared components, library and journal in 12 min 5 s. Lists lint and tests passed in the subsequent run. Detekt flagged one extra function in ListsParts. Moved the sheet to ListsPlaceOrderSheet.kt. The two existing LibraryScreen method entries now match the added callback signature. No new suppressions were introduced. Lowered the literal-padding inventory and removed an obsolete journal line-length entry.

```sh
./gradlew --offline --max-workers=1 :app:assembleDebug :app:assembleDebugAndroidTest :feature:library:assembleDebugAndroidTest :feature:journal:assembleDebugAndroidTest
./gradlew --offline --max-workers=1 :core:model:test :core:ui-components:testDebugUnitTest :feature:library:testDebugUnitTest :feature:journal:testDebugUnitTest :feature:lists:testDebugUnitTest
./gradlew --offline --max-workers=1 :app:detekt :core:ui-components:detekt :feature:library:detekt :feature:journal:detekt :feature:lists:detekt
./gradlew --offline --max-workers=1 :app:lintDebug :core:ui-components:lintDebug :feature:library:lintDebug :feature:journal:lintDebug :feature:lists:lintDebug
```

On the read-only API 33 emulator at 390 × 844 dp, LibraryBrowseOptionsSelectorTest returned `OK (5 tests)`. The first combined instrumentation run passed resizing, filter counts and reset, clearing a miss to open a recent title, and the annual chart with hourly values. Long press and Cancel worked, then Space failed to select. A focused retry found the test node never gained keyboard focus after touch. The test now explicitly requests keyboard input mode and asserts focus before sending Space. The first journal render also showed dark text on a dark background. The card now supplies its own foreground, and the title and arrows use theme roles. The first filter fixture used title-case count keys, so genre counts appeared as zero. Fixed the fixtures to use the model’s lowercase keys.

### Final checks and remaining work for 2.3–4.2

After extracting the place sheet, `./gradlew --offline --max-workers=1 :feature:lists:detekt :feature:lists:testDebugUnitTest :app:assembleDebug` passed in 3 min 38 s. Lists lint predates that file split.

On a fresh read-only API 33 AVD, LoopCatalogTest and LoopJournalTest passed four of five cases together. Long press entered selection, Cancel left it, Space selected a focused cover and a tap added a second. Select all followed by More → Mark finished delivered the 12 expected IDs without opening a title. Resize and multi-status reset passed. The journal opened Year and its hourly detail, including 01:00–02:00. Search missed the five-second wait for its close callback during this run. The same search case passed alone in 16.504 s with no timeout or source change. All five have passed individually or in groups. A clean combined run remains outstanding. The emulator showed intermittent System UI hangs during heavy host load.

JournalRatingEditorComposeTest initially failed two assertions. Compose exposes the rating and clear hint as one description. The two assertions now check the full announcement verbatim. Rebuilt the journal instrumentation APK offline and reran the class. All five passed in 21.904 s, including the accessibility click, half-star actions, drag and tap to clear.

Reviewed [Android selection](native/android/picking.png), [Android journal](native/android/journal.png) and [SwiftUI rating](native/swiftui/rating.png) alongside the gallery references. The updated captures show readable Graphite text and genre counts of 3, 2, 1 and 1. Validated the links and image files across 23 gallery groups and 78 image entries. Both working trees passed `git diff --check`. The two temporary Android emulators are closed. No signed builds, real account writes or real-device changes were made.

| Platform | Remaining checks |
| --- | --- |
| Android | Repeat the combined instrumentation on an unloaded host. Exercise physical keyboard shortcuts and letter jumps through the app shell, check the expanded dock and larger fonts, and verify preferences after relaunch. Check list visibility, search and place restoration, queue order and read-only actions across a book round trip. |
| iOS | High host load and memory pressure prevented a fresh iPhone run this pass. Build the unsigned simulator app and compare the sheets and dock at phone and expanded widths with Dynamic Type, VoiceOver and hardware shortcuts. Verify relaunch, list search, place, visibility and queue recovery in the app host. The new SwiftUI gallery images are Mac component captures only. |
| Both | Verify sparse and empty periods, drill down to actual sessions, reopen a saved review and exercise history removal on disposable data. Verify list ownership variants without touching live servers. |

The list editor work that followed this checkpoint is recorded above under [List editors and source setup](#13-december-2026--list-editors-and-source-setup).

## 13 December 2026 · Navigation, Parallel shelves and ambient motion

[Phone navigation](native/index.html#home) · [Reading pane](native/index.html#parallel) · [Light and contrast](native/index.html#light) · [Browse only](native/index.html#browse)

| Step | Android | iOS |
| --- | --- | --- |
| 2.1 · Shell | LibraryDock, SourceNavigationDock and AppNavigationRailItem use the existing destinations. Phones keep the drawer and a compact dock with accessible labels. Medium windows can show text. Expanded windows get the rail. The dock steps aside for the keyboard, search, shelf browser, selection and editing. | AppTabBar uses the Loop action colour. The four NavigationStacks, native Search tab and search origin stay intact. Reduce Motion keeps the tab bar expanded. High Contrast or Reduce Transparency requests a visible bar background. iOS still tints its floating material with content beneath it. SourceNavigationMenu keeps the whole source name. |
| 2.2 · Parallel | ParallelLibraryBody gives landscape windows with at least 840 dp available a 350–420 dp reading pane. Portrait, narrower widths and larger type stack. LibraryShelfBrowserViewState holds the home tab separately from browser sort and list mode. | LibraryScreen retains its catalog scroll owner and uses a separate scrolling pane at 680 pt or wider in landscape. Larger Dynamic Type stacks. The iPhone target retains its native tab bar. LibraryShelvesZoneState owns the active tab and browser actions. |
| 2.2 · Motion | LoopAmbientField draws the gradient behind the card. Visibility, window focus, shell state and OS animations gate the transition. | The kit runs a SwiftUI timeline at up to 24 frames per second only for the light. Scroll visibility, active scene, library presentation and Reduce Motion gate it. |

Both apps use LoopReadingCard on the library home. Real cover palettes drive the light when available. Missing art uses the theme accent. The light moves over 11 seconds each way, with stationary cover, progress and type. Reduced motion keeps a static gradient. High Contrast removes the glow. The selected reading-order entry supplies its own time estimate. The current book appears once above the strip. A lone active title needs no redundant tab. Finished and Up next remain available when populated. No shelves means no reserved pane after loading. Hiding shelves is a view choice for this screen, with no new persistent preference. Signal and Stacks remain alternatives.

### Android evidence

The API 33 read-only emulator ran an isolated Compose host with the native top bar, LibraryScreen, real shelf slot, dock or rail and twelve test books. No server, personal files or production account were used. At 320 dpi the [390 × 844 phone](native/android/home.png) stacks the shelves, the [960 × 1280 tablet](native/android/stacked.png) adds the rail, and the [1280 × 800 tablet](native/android/parallel.png) separates the reading pane. The [smaller grid](native/android/dense.png) changes three columns to six without shrinking the shelf. [Hiding it](native/android/all.png) gives the catalog ten columns. Compared against the local Loop phone and landscape studies. The first phone render exposed a dark drawer glyph and a partly visible hide action. Retinted the glyph, tightened vertical spacing and used the icon dock. The new captures show both controls in full.

The debug application, app instrumentation APK and library-shelves instrumentation APK built offline. The group below printed `BUILD SUCCESSFUL`. Detekt passed with the existing baselines. Lint for the same five owners printed `BUILD SUCCESSFUL in 2m 45s`. XML totals were 304 Android unit tests with no errors, failures or skips. Components 36, library 225, shelves 30 and navigation 13. LibraryShelfBrowserTabsTest now checks restoration of both the old triples and the current home selection.

```sh
./gradlew --offline --max-workers=2 :app:assembleDebug :app:assembleDebugAndroidTest :feature:library-shelves:assembleDebugAndroidTest
./gradlew --offline --max-workers=2 :app:detekt :core:ui-components:detekt :feature:library:detekt :feature:library-shelves:detekt :feature:navigation:detekt
./gradlew --offline --max-workers=2 :core:ui-components:testDebugUnitTest :feature:library:testDebugUnitTest :feature:library-shelves:testDebugUnitTest :feature:navigation:testDebugUnitTest
./gradlew --offline --max-workers=2 :app:lintDebug :feature:library-shelves:lintDebug :feature:library:lintDebug :feature:navigation:lintDebug :core:ui-components:lintDebug
```

AndroidJUnitRunner with explicit class filters reported `OK (8 tests)` for LoopAmbientTest, LoopNavigationTest, LoopBookHostTest and LibraryTopBarSearchTest. The shelf slot and action classes reported `OK (10 tests)`. LoopShelvesTest passed separately for Graphite and Paper phone, single active title with High Contrast, no shelves, portrait tablet and landscape tablet. The populated cases exercised Continue, Details, tab selection, hide and restore, See all and rail selection where applicable. LoopAmbientTest advanced the Compose clock and compared actual pixels with motion active, inactive and High Contrast. A second run with the disposable emulator animator duration scale set to zero also passed. The setting was restored before shutdown.

After moving home selection to the existing shelf view state, the first full-resolution retry ran into an Android System UI freeze. Its error dialog held focus. Both capture requests timed out and the active motion assertion and some host interactions failed. Discarded that run. Rebooted a disposable read-only AVD with a smaller framebuffer, dismissed the System UI error and repeated the functional checks without optional gallery capture. At 160 dpi, the 1280 × 800 rail flow returned `OK (1 test)`, 390 × 844 phone shelf, light and navigation returned `OK (4 tests)`, book and search returned `OK (5 tests)` and the shelf action and slot suites returned `OK (10 tests)`. The gallery retains the successful 320 dpi images from before the state-only change. The temporary emulators were stopped.

### iOS evidence

The unsigned Yabai application built with the existing shared YabaiUITests scheme and opened [source setup](native/ios/start.png) on a fresh iPhone 17e simulator running iOS 27.2. The library captures use a separate simulator review host linked to those Swift modules. It supplies test books to AppTabBar, SourceNavigationMenu, LibraryPhoneTopBar, LibraryScreen and LibraryShelvesTopSlot. No fixture logic is in the app. At 390 × 844 pt [Graphite](native/ios/home.png) and [Paper](native/ios/home-paper.png) match the stacked order. At 844 × 390 pt the [regular](native/ios/side.png) and [small](native/ios/dense.png) settings leave the reading pane in place as two catalog columns become three. The native floating bar overlays the lower edge of both scroll views. The contrast theme stops card motion even though the OS bar still picks up cover colour.

Compared decoded RGBA pixels on [two Graphite frames](native/index.html#motion) five seconds apart. Between 10% and 50% of screen height, 574,580 pixels changed. Between 50% and 90% none changed. The same 10–90% region had zero differences across both the inactive and the High Contrast frame pairs. Status and bottom system areas were excluded. The inactive run supplied the kit environment flag directly. The Reduce Motion setting is covered by the 16-combination gate test. The on-device accessibility switch and offscreen energy usage still need profiling.

```sh
scripts/kit-test.sh --jobs 1 --filter 'LoopReadingTests|FeatureLibraryShelvesTests|FeatureNavigationTests|RuleTest|AppFrameTests|LibraryScreenTests|AppTabBarTintTests'
xcodebuild -project Yabai.xcodeproj -scheme YabaiUITests -configuration Debug \
  -destination 'platform=iOS Simulator,id=11BB9EA2-8B00-4F76-B34D-3551363A6760' \
  -derivedDataPath /private/tmp/loop-dd2 -disableAutomaticPackageResolution \
  -skipPackageUpdates -jobs 1 CODE_SIGNING_ALLOWED=NO build
```

The focused kit run reported 13, 19, 23, 70 and 2 tests across five passing groups. 125 ran, two Android syntax scanner cases were skipped. The narrow source button and component boundary failed initially. Restoring intrinsic label width and using the themed hairline fixed both. Re-enabled three older Swift shelf assertions with current comic metadata and headline semantics. The book details action, issue and page rendering and loading transition all passed. AppFrameTests covered tab ownership, library scene restoration and search. Shelf tests exercised See all and back, separate shelf options, empty states and reloading. The initial preview launch failed with a nonstandard linker option. Using the simulator toolchain defaults fixed it. The temporary simulator was deleted after review. The final simulator build printed `** BUILD SUCCEEDED **`. This was a build and simulator render check. No full XCUITest walkthrough ran.

### Remaining verification

Initial concurrent builds exhausted temporary disk space. Reran the builds serially, kept the source trees intact and removed temporary simulator build output. The gallery was checked in headless Chrome at desktop width and inside a 390 px frame. All 61 displayed image links resolved, including references and repeats.

- Android needs a full app walkthrough of predictive back and rotation with an open sheet, exact scroll offsets after process recreation, and TalkBack at large scale. The emulator captures used separate window configurations.
- iOS needs gesture dismissal with a sheet across rotation, real touch interaction with the hide action and scroll restoration with VoiceOver. Validate the system tab material over bright artwork. Both platforms still need real cached artwork, account-backed recovery, physical device energy and accessibility checks. No live credentials or devices were used.
- Shared code stays in ui-components and YabaiUI. Screen composition stays in library and library-shelves with existing navigation and app routing. No new module port. Suggested IOS_PORT_PLAN note for the reviewer — Loop home and navigation implemented for iPhone, with simulator layout and motion evidence. Android-only Compose clock and rail instrumentation stay on Android. Swift uses environment, state, renderer and simulator checks.

Next roadmap group is 2.3, ordering and selection. Keep the current cover gestures, startup choice, theme IDs, reader papers, progress and sync owners. No app data migrations or new dependencies. No release, signing changes, publication or commits.

## 13 December 2026 · First book flow

Android started at `cbc663eb` in the main checkout. The untracked Loop 06, full study and migrated system were already present. iOS started at `220f4a1b` in `.claude/worktrees/ios-phone-walkthrough-e77ecf`. Native changes there are confined to `ios/`. Both worktrees had clean tracked sources at handoff. No branch changes, commits, publication, release configuration or signing changes.

| Step | Android | iOS | Scope and remaining work |
| --- | --- | --- | --- |
| 0.1 · Appearance | Implemented for this flow | Implemented for this flow | Eleven fixed palettes, 12 solid roles each, derived separators and selection, Crimson Pro and existing sans. System still follows Android's resolved scheme or the iOS app theme. Preference owners, aliases, startup choice and five EPUB papers are unchanged. Test a live OS change with an open sheet, bars, upgrade and relaunch. |
| 0.2 · Shared controls | Implemented for this flow | Implemented for this flow | Opt-in sheet styling, upright book heading, pill action, circular secondary keys, progress, section titles and membership checks. The rest of the kit, including switches and fields, follows its owning flows. Check focus, screen readers and reduced motion on hardware. |
| 1.1 · Book details | Implemented, emulator tested | Implemented, simulator rendered | Bound to the existing book page, progress and reader callbacks. Start, Continue, Read again, missing art, long title and larger type captured. Recheck a real artwork load, reader locator and shelf return across relaunch. |
| 1.2 · Item actions | Implemented, host tested | Implemented, kit tested | Retained native menus, permissions, tag filters, related history and confirmation. Tested Android host callbacks for a related title, back, close, downloading and local PDF cancel/confirm. Test actual file retention, server recovery and iPhone gestures end to end. |
| 1.3 · Lists and series | Implemented, component tested | Implemented, kit tested | Check rows use the existing membership owner. Partial series retain both file actions. The issue browser counts on-device issues independently of read totals. Check persisted membership after process death, server-backed lists and real partial transfers. |

### Native comparisons

The first review included 33 native images. Checked the desktop layout and a 390 px viewport in headless Chrome. All 40 original image links resolved, including repeated captures and references.

- [Android before](native/android/before.png) and [app host after](native/android/host.png) use an isolated test book. The earlier capture uses a light test theme. [SwiftUI before](native/ios/before.png) is the existing 393 × 700 Mac render of header and footer. [iPhone after](native/ios/graphite.png) is a full simulator sheet. These baselines show hierarchy changes with different test environments.
- The [design](../checks/screenshots/book-0-0.jpg) uses an illustrated EPUB. Both native hosts use the same synthetic PDF with missing art. The title and byline sit beside a 40% jacket with a 21-unit gap. The next action stays outside the scrolling metadata, with a 52-unit minimum. At larger sizes the [Android](native/android/large.png) and [iPhone](native/ios/large.png) text stacks and the action wraps. The iPhone placeholder originally clipped a line. Matching its drawn and measured typeface fixed the [long title](native/ios/long.png).
- Android API 33, temporary read-only emulator, 320 dpi. Phone 780 × 1688, [portrait](native/android/portrait.png) 1920 × 2560 and [landscape](native/android/landscape.png) 2560 × 1600. Dialog captures exclude the underlying library and may omit system insets. The 540 dp trailing panel remains anchored at the end. Palette renders use LibraryBookPage with a test Material theme. The Graphite host and series captures use UnifiedReaderTheme and LibraryBookPageHost.
- iPhone 17e simulator, iOS 27.2, 1170 × 2532. The [first launch](native/ios/launch.png) is the unsigned Debug app on an empty simulator. Detail, membership and series screenshots use a separate temporary SwiftUI preview app linked to the Debug kit with test inputs. The kit tests also render all eleven themes on macOS. No fixture data or preview route was added to the shipping app.
- Current native cover gestures, ratings, download rules and confirmation behavior remain in their owners. No new continuous motion runs in detail. Cover-derived ambient motion belongs to Continue reading in 2.2. Stop it offscreen and provide a still reduced-motion presentation. No new account, sync, import, persistence or reader logic.

### Verification

Run the following from the main checkout with JDK 21 and the local Android SDK. The dedicated palette check verifies both generated tables against the migrated source without writing files.

```sh
IOS=.claude/worktrees/ios-phone-walkthrough-e77ecf/ios
node docs/design/loop-system/implementation/native-palettes.cjs "$IOS"
./gradlew --offline --max-workers=5 :app:assembleDebug :app:assembleDebugAndroidTest :feature:library:assembleDebugAndroidTest
./gradlew --offline --max-workers=5 :core:ui-theme:testDebugUnitTest :core:ui-components:testDebugUnitTest :feature:library:testDebugUnitTest :feature:lists:testDebugUnitTest :feature:navigation:testDebugUnitTest
./gradlew --offline --max-workers=5 :app:detekt :core:ui-theme:detekt :core:ui-components:detekt :feature:library:detekt :feature:lists:detekt :feature:navigation:detekt
./gradlew --offline --max-workers=5 :app:lintDebug :core:ui-theme:lintDebug :core:ui-components:lintDebug :feature:library:lintDebug :feature:lists:lintDebug :feature:navigation:lintDebug
```

- Palette check printed `11 palettes × 12 roles on both platforms`. Android unit XML reports 344 tests, zero failures, errors or skips. Theme 11, components 36, library 224, lists 60 and navigation 13. Debug, unit and Detekt group printed `BUILD SUCCESSFUL in 1m 58s`. Lint group printed `BUILD SUCCESSFUL in 4m 58s`. Existing lint baselines stayed intact. The literal-padding allowance for LibraryBookPage decreased from 11 to 8.
- Emulator instrumentation used AndroidJUnitRunner with explicit class filters. LibraryBookPageTest printed `OK (2 tests)` for starting, marking read, downloading and genre filtering. LoopBookRenderTest ran with the palette, reading and title arguments and checked the open callback. Each saved state printed `OK (1 test)`. Rechecked phone and landscape after the shared sheet change.
- App instrumentation exercised LoopBookHostTest, LoopNavigationTest and LibraryTopBarSearchTest. After reviewing excess blank space in a short list, the compact membership sheet now fits its contents. The tablet footer remains anchored. Rebuilt both APKs and reran Lists unit tests, Detekt and Lists/app lint with `BUILD SUCCESSFUL in 3m 50s`. The combined emulator rerun returned `OK (7 tests)`. See [related covers](native/android/related.png), [queued title](native/android/second.png), [membership](native/android/membership.png) and the [dock](native/android/dock.png). The old search fixture called removed parameters. It now mounts the current panel and tests typing, clear, close and series context. Membership reopens from supplied list state. The PDF test asserts the deletion callback and never touches a real file. The related test scrolls the vertical list to the author section before tapping the nested cover.
- The iOS kit and simulator commands were run from the separate checkout's `ios/` folder.

```sh
scripts/kit-test.sh --filter AppListsHostsTests
scripts/kit-test.sh
xcodebuild -project Yabai.xcodeproj -scheme YabaiUITests -configuration Debug \
  -destination 'platform=iOS Simulator,id=11BB9EA2-8B00-4F76-B34D-3551363A6760' \
  -derivedDataPath /private/tmp/loop-dd -disableAutomaticPackageResolution \
  -skipPackageUpdates -jobs 4 CODE_SIGNING_ALLOWED=NO build
```

- One run timed out in mountedEffectsTrackTheStoreWithoutAnotherAppStateUpdate. The isolated rerun ended with `Test run with 21 tests in 1 suite passed after 4.208 seconds.` The subsequent full run passed all 28 test groups, 3,453 tests across 568 suites. Its final group ended with `Test run with 520 tests in 82 suites passed after 2.473 seconds.` AppThemeAddedTests still reports nine declared known issues in pre-existing surface aliases and alpha comparisons. The unsigned build ended with `** BUILD SUCCEEDED **`. This was a build of the shared scheme. XCUITest was not run.
- Existing Swift checks include book actions, related stack/back/close, add/remove membership, list hosts, series rendering and drawing rules. New Swift tests cover palette resolution, font availability and rendering all fixed themes with progress. Both header suites now check partial availability and ignore unrelated IDs.

### Change inventory and handoff

| Group | Android files by owner | Swift files by owner |
| --- | --- | --- |
| Appearance | ui-theme · LoopColors, LoopPalettes, LoopType, font/loop_crimson.ttf, LoopColorsTest. App · UnifiedReaderTheme | YabaiUI · LoopColors, LoopPalettes, UnifiedReaderThemeTokens, AppTextMeasurement, Resources/CrimsonPro-Variable.ttf and license. YabaiUITests · LoopColorsTest |
| Controls | ui-components · LoopBookControls, AppPanelHeader, AppSheet, AppSideSheet, literal-paddings.txt | YabaiUI · LoopBookControls, AppSheet, AppSideSheet |
| Book and series | library · LibraryBookPage, LibraryBookPageAbout, LibraryExpandableText, LibraryHeader, LibraryHeaderTest, LoopBookRenderTest. Lists · AddToListSheet. App · LibraryRoute, LoopBookHostTest | FeatureLibrary · LibraryBookPage+Views, LibraryBookPageAbout+Views, LibraryCoverPlaceholder+Views, LibraryExpandableText, LibraryHeader, LibraryHeader+Views, LibrarySeriesPage. FeatureLists · AddToListSheet. YabaiApp · LibraryRoute. FeatureLibraryTests · LibraryHeaderTest, LibraryScreens3RenderAddedTests |
| Shell | ui-components · AppNavigationRail. Navigation · DockTab, SourceNavigationDock. App · UnifiedReaderScaffold, LibraryDock, LibraryTopBarSearchTest, LoopNavigationTest | Native iPhone navigation unchanged |

This pass restyles existing features. There was no new module port. Both original Kotlin LibraryBookPageTest cases already have Swift equivalents and remain covered. New Android-only Compose gesture, dynamic scheme and dock instrumentation stays on Android. Swift uses environment, state and render tests. No new iOS-only API, third-party library or manual edits to generated Swift tokens. Suggested IOS_PORT_PLAN entry for the reviewer — Loop first book flow implemented in YabaiUI, FeatureLibrary, FeatureLists and YabaiApp. Finish device verification and shell parity next.

No live accounts, physical devices or real libraries were used. The later shell and reading pane work is logged above. The 192 browser fixtures remain design references.
