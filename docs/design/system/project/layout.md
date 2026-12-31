# Layout and spacing

Every screen is built on the same frame. The numbers are dp in the app (px in the previews) and live in code as `AppLayout` in `core:ui-components` (`appGutter()` for the current window's gutter); feature code reads them from there and never writes its own. `AppLayoutRuleTest` checks the gutter, the one sheet width, and that no screen starts its content at a top of its own; `DesignSystemRuleTest` keeps `AppScreenTitle` to content titles and lets literal dp in paddings and corner radii only go down, file by file, from a recorded baseline.

## Window classes

| Class | Width | Gutter | Navigation | Sheets |
|---|---|---|---|---|
| Compact | under 600 | `gutter-compact` 16 | the dock (`AppTabBar`) | bottom sheets |
| Medium | 600 to 839 | `gutter` 24 | the dock | side sheets, `sheet-width` 400 |
| Expanded | 840 and up | `gutter` 24 | rail (88) when the height is not Compact | side sheets; settings becomes two panes |

The emulator's 800 dp portrait is Medium; the tablet's 914 dp portrait and its landscape are Expanded.

The dock or the rail is always there, so a page has no ☰. The drawer is only for a window that fits neither: a phone on its side, too low for the rail and too short for the dock.

## The iPhone

On iPhone, follow the Compact frame with 16-point gutters and bottom sheets. The sizes in this guide are points on iPhone and dp on Android.

- **Navigation is the tab bar, not the drawer** (`AppTabBar`): Library, Lists, Journal, Settings in the system's floating bar. Search is not in it. The sources are a menu on the Library tab's top bar. No screen shows a menu button.
- **Search opens on its own page's list** ([AppSearchPanel](components/AppSearchPanel/README.md)): from the button before Filter and Sort in the Library, from the field in Lists. The top of the Library holds no search field and no single glass bar: its controls are the system's separate glass buttons, the source button at the start on Library and the screen's actions grouped at the end. Content top stays `content-top` 8 below them.
- **Covers.** All books starts at Small (three columns); the shelf strip is always Small. See Library home.
- **Bottom.** Content scrolls under the tab bar, and the last content ends `content-bottom` 24 above it. On the Library grid the dock hides on downward scroll and returns on upward scroll or at the top. Keep it visible for High Contrast, reduced motion and keyboard focus.
- **Sheets** are the system's bottom sheets with the kit's `AppPanelHeader` under the handle. The book page and Filters open at full height only. Downloads and a journal day open at half height and drag to full. Sort and view is half height. Add to list and a tag's sheet are as tall as their content. Downloads opens from the Library tab's Downloads button, with its sections and row buttons as written, and a row opens the book page over it. A sheet with a primary action pins it to the sheet's bottom edge.
- **Back** is the system's swipe from the left edge on every page you opened, beside the bar's Back button, and in the readers too. On Android, Back from Lists, Journal or Settings with nothing open on them goes to the Library, on a phone and on a tablet; only from the Library does it leave the app.
- **The readers** keep the Compact reader frame as written (the app's own glass bars 8 from the window, the dock, a quarter of the width at each side to turn the page, the middle for the bars, panels as bottom sheets up to 70% of the height), with these additions:
  - **Leaving.** A swipe that starts at the screen's left edge leaves the book, as it leaves any page; so does Back in the reader's bar. A tap in the left zone, or a swipe that starts inside the page, turns the page. The reader is a page pushed over the tab bar, which hides.
  - **Status bar and home indicator** hide while reading; the status bar returns with the bars.
  - **The Dynamic Island.** In portrait a comic or PDF page fits below it, the canvas colour filling around it; nothing is drawn under it. In landscape the bars and the page stay clear of its side.
  - **Landscape.** A panel is a 360 wide sheet on the right edge, from the top bar down, not a bottom sheet; the dock slides away while it is open, as in portrait.
  - **No swipe down to close**: it would fight the continuous modes' scrolling.
- **First launch** is a full screen without the tab bar: "Where are your books?" in `display-title`, the servers, Files on this device, Not now, in one column on the gutter. The Connect page has its form in one column and Connect at full width, then the first sync's progress and Open library. The tab bar shows once the library opens. Add a server, from the source menu, is the same flow with Back.
- **Importing a file** uses the system's Files picker and copies the book into the app, where the Files app shows it under yabai; the original can be moved or deleted.
- **The readers' bars** (decided 2026-12-25): all three readers use one material, Loop's reader glass (`loopReaderBar`). A comic's page is near-black in every theme, so its bars are dark glass with light ink in a light theme too, from the theme's own inverse surface, ink and accent. The panels that open from them keep the app's theme. The status bar's text is light while a comic is open.
- **The readers' controls** (decided 2026-12-26, Android first; the iPhone follows): comics and PDF use the EPUB reader's bars, dock, slider and panels, with the page strip, the page picker, the comic settings beside a live miniature, and a way back out of a zoom. The rules and sizes are in `components/ReaderPages`; where a line below says otherwise (the strip at 70, six rows in one settings sheet, a PDF on the theme's own ground), `ReaderPages` wins. Behind a comic or a PDF page is the near-black reader canvas in every theme; a PDF's bars keep the theme.
- **The comics reader** (decided 2026-12-07):
  - **Spreads.** Auto is one page in portrait and two in landscape, by the spread rules as written (the cover and wide pages alone); Single and Spread force either.
  - **The dock's page strip** shows in portrait at 70 and is left out in landscape, where the dock is its one row. The top bar's title is two lines in portrait (the issue over its place) and one in landscape.
  - **Reading settings** is a bottom sheet with its six rows (Layout, Direction, Pages, Page turn, Fit, Page number), the page in view above it; **Pages** is a bottom sheet with three columns of thumbnails. In landscape both are the right-edge sheet.
  - **Scroll mode** runs edge to edge: the 16 at each side that Compact leaves is dropped on the iPhone.
  - **Page turn.** Slide is the default and Curl the option. A curl starts anywhere on the page but the left-edge strip that leaves the book. Zoom is as written.
- **The EPUB reader** (decided 2026-12-07) keeps what is written for Compact (the 40 strips, "6 left", the settings sheet in tabs), and:
  - **Pages.** Auto is one page in portrait and a two-column spread in landscape.
  - **Settings (Aa)** is a bottom sheet in tabs with the page in view above it. **Contents** is a bottom sheet that drags up to full height. In landscape both are the right-edge sheet.
  - **A footnote** is a card at the bottom, closed by a tap or a swipe down.
  - **Selecting text** shows the system's selection menu with the app's actions (Copy, Translate). **Translation** of one to three words is the card at the words; anything longer, or Open full, is a bottom sheet.
- **The PDF reader** (decided 2026-12-07) has two things the Android app does not:
  - **A swipe turns the page** while it is not zoomed, as in comics; the side taps and the Previous and Next buttons stay.
  - **In landscape the page fits the width** and scrolls down; a side tap or a swipe turns to the next page's top (the previous page's top going back). Portrait fits the whole page.
  - The dock's page strip follows the comics reader: 70 in portrait, none in landscape.
- **Rotation.** Every screen is portrait only, except the three readers, which follow the phone into landscape (852 by 393 on the iPhone 16). A reader opened in landscape stays so; closing it returns to portrait. The comics reader's Auto spread and wide PDF pages are what landscape is for.

## The frame

1. **Gutter.** Content starts `gutter` from the window edge, or from the sheet's edge beside the rail, and ends `gutter` from the other edge. This holds for the library grid, settings, the journal and first launch. A centred column with a maximum width (settings 800, journal 1140, first launch 560) keeps the gutter as its minimum. Large covers, the default size, are 176 wide at least (not 180), so the library grid keeps its columns with the 24 gutter: 4 at 800 portrait, and 5 beside the rail and the strip at 1280.
2. **Top bar.** `bar-top` 12 under the status bar, `bar-height` 56, its glass edge on the gutter line, so the bar's sides line up with the panels below it. Its icons sit 8 inside the glass. Every bar icon button is the kit's default size.
3. **Content top.** The first content starts `content-top` 8 below the bar's 76 inset, on every screen: 84 below the status bar. No screen adds its own 4, 12 or 16.
4. **Sections.** `section-gap` 24 between sections. A heading or group label is `heading-gap` 8 above what it heads. Cover tiles and side-by-side panels are `grid-gap` 16 apart.
5. **Bottom.** `content-bottom` 24 after the last content, above the navigation bar inset.

## One back layer · windows with the rail

Decided 2026-12-27 for Android's tablet; windows with the dock or the drawer keep their plain ground. The values are `appFrame` in tokens.json.

- **The back layer** is the deep colour of the book in front of the Library's pile ([its three tones](components/AppCoverPile/README.md)). It fills the window from edge to edge, and it lies behind the clock and the rail on every top-level screen: Library, Lists, Journal, Settings. It stays when you leave the Library, and through a book. With nothing in progress it is the quiet slate of "Nothing in progress". An open list's page puts its own colour there while it is open.
- **The rail** lies on it with no ground of its own ([AppNavigationRail](components/AppNavigationRail/README.md)).
- **Every top-level screen is a sheet on it.** The sheet starts below the status bar and right of the rail, on `background`, with a radius of 28 at its top start corner only; the other corners are the screen's. In the Library the sheet is the list, right of the pane, and the pane has no ground of its own. Nothing of a sheet, no fade of a bar either, goes up behind the clock. In the Library's full window (decided 2026-12-27) the list covers the rail, and the status bar becomes a band in the list's own colour; the list still starts below it, see Four widths in [LibraryHome](components/LibraryHome/README.md).
- **Library handle** (31 December 2026). A covered page rests at Full or Rail. With reading cards and a narrowed catalogue, a new pull at Rail previews Pane directly. On a phone or upright tablet pull down by the top grip only. Keep the safe top fixed. At halfway show the destination inside the sheet beside the top grip or along the start gutter above the side grip. Release there to clear the view, filters and search with Undo, retaining a single named library. See [LibraryHome](components/LibraryHome/README.md) for exclusions and taps.
- **The clock and the battery** are white on all of them, and take the theme's ink in the Library's full window.
- **Changing place:** the colour stays. The sheet's edge goes to its new place (damping 1, stiffness 190), the old content fades, and the new one fades in while it slides 28 towards the start. The Library's books stand still: the sheet uncovers and covers them. Back plays it the other way round, and a swipe back moves the sheet with the finger.
- **Animations off:** the new sheet, its edge and the mark are there at once.
- **High Contrast** has no book colour: the back layer is the plain raised surface, and a line edges the sheet. The other themes keep the book's colour, and their pattern is on the sheets.

## Columns on a tablet

On 30 December 2026 the owner replaced the shared movement chosen on 28 December for Journal Overview and the rule that made short Lists columns wait. On a landscape tablet, wherever a screen shows several columns of piles, **each column is its own list under its own finger**.

- Keep one sheet and one fixed header. Clip each column below the header, clear of the clock. Give each its own `content-bottom` above the navigation inset. Show the bar’s glass whenever any column is away from the top.
- A swipe and its fling belong to the column where the swipe began, even across the gap. Each pile covers cards at its own pace, lets a tall card show its bottom and stops at its own end. No movement passes to a neighbour. A column that fits stays still.
- Keep sideways gestures for the hour chart, stars, cover rows and Back. TalkBack reads the header, then each column from top to bottom, starting with the first.
- Remember the leading item and offset in each column. If rotation, a narrower window or larger text leaves one column, open it at the card or folder that led in the last column touched.

Phones and all one-column layouts stay as they are. The Library grid, book details, an opened list and search results each keep one scroll. Journal Days keeps one scrolling list beside its fixed calendar.

## Alignment

- A heading sits on the left edge of the thing it heads: a section heading on the gutter line above a grid; a group label on the panel's edge, not indented. Text that sits outside a panel (a page's one-line intro, a footnote) sits on the same edge.
- Inside a panel, card, sheet or row the inset is `inset` 20, at every width. Dialog cards and empty states use `inset-dialog` 24. Menus use `inset-menu` 16 for every item, heading and control in them, so a segmented row or a slider in a menu lines up with the menu's labels.
- In a row with a leading icon, text starts at inset + icon + icon-gap (60); the divider between rows starts there too.
- **Two panes** (settings on Expanded): the list pane is `list-pane-width` 320 on the gutter; the page pane follows after `gutter`. Each pane starts with its name, on one line: "Settings" over the list, the open page's name over the page.

## Surfaces

| Surface | Kit | Width | Header | Body inset |
|---|---|---|---|---|
| Settings group | `AppSettingsGroup` | the column, on the ground, no box | a `group-label` above it, flush | none: a row's icon and words stand on the label's line, and its touch and selected wash reach 8 past them |
| Panel | `AppPanel`, Loop's soft fill, only for content that needs a box | the column | a heading inside or above it, flush | 20 |
| Side sheet (book page, filters, downloads, journal day) | `AppSideSheet` | `sheet-width` 400, the book page and Filters 540; `sheet-margin` 12 from the window | `AppPanelHeader` (`panel-title`, optional subtitle, Back and Close in the same places on every sheet) | 20 |
| Bottom sheet (any sheet under 600) | `AppSideSheet` opens as one on Compact; `AppSheetLayout` for a sheet that is only ever a bottom sheet | full | the same `AppPanelHeader` under the handle | 20 |
| Search | `AppSearchPanel` | the page it was opened on | the field and Cancel, nothing else | `gutter` |
| Dialog | `AppDialogCard`, `AppListDialog` | up to `dialog-width` 380 | the card's title | 24 |
| Menu | `AppMenu` | content, up to 300 | `AppMenuHeading` per group | 16 |
| Reader panel | `AppFloatingPanel` + `AppPanelHeader` | 360 to 400, between the reader's bars | `AppPanelHeader`; no subtitle that repeats the book title the bar already shows | 20 |

Reader bars and the page frame are their own system (UI plan 8.7 and 9.6): they float 8 (Compact) or 12 from the window over the page and do not take the gutter.

The EPUB page frame (UI plan 9.6) is two strips in the page colour, 56 tall on tablets and 40 on Compact, with every label in `label-medium`, the number colour and tabular figures: the chapter line centred in the top strip, the page number centred in the bottom one (one under each page of a spread), and the page turns left in the chapter at the bottom strip's outer corner, 48 in from the page edge (the end corner, the start one in a right-to-left book; on a spread, under the last page). It reads "6 left in chapter", "6 left" when the window is Compact, and "End of chapter" on the chapter's last page. It counts page turns, a spread being one, not the page number's positions: exact while the chapter is the open file, estimated at the open file's pages per position for the chapter's later files. Nothing shows there in scroll mode or in a book without contents, and it shows and hides with the page number.

## Rows

One row family, `AppSettingsRow`: leading icon (optional), title in `row-title`, a supporting line in 13/19 supporting text `on-surface-variant`, and one trailing thing (a chevron, a switch, a value, a button, a drag handle). Minimum height `row-height` 64; a value row inside a sheet (a filter facet, a font) is 52. The chevron is always `NavigateNext`. A list of books (journal, downloads, a journal day) uses `AppBookRow`: a 40 wide cover, the title in the book serif, one line under it at 13.

## What a screen may not do

- Write a padding, gap or width in dp that is not one of the tokens above.
- Draw its own header row, close button, section label, divider, status pill, progress bar or book row: each has a kit component.
- Indent a heading past the edge of what it heads.
- Start lower or higher than content top, or show the bar's glass before anything is under it. For clipped tablet columns, use the scroll state [above](#columns-on-a-tablet).

## Library controls · Loop, December 2026

Use the [Loop Library](components/LibraryHome/README.md) for the reading header and Parallel landscape layout.
Use the [phone dock](components/AppTabBar/README.md) on iPhone and Android phone windows that show bottom navigation.
Android uses the same dock on a tablet held upright, and the rail on Expanded. Content may pass behind the glass. Reserve space once
at the end of the grid so restoring the dock never moves the books.

On Android in wide landscape the books you are reading lie beside the list, which slides over them. The list's heading and
all the tools share one row over the covers: the pane's button before Search (`HidePane` for Hide reading pane, `ShowPane`
for Show reading pane), Search, Filter and Sort, Downloads, More. With less than 720 dp for that row, times the text size, Filter and Sort have
a row of their own with Search. At larger font sizes and narrower widths, use the phone's page. The pane's button is also in
the anchored More menu. Keep the queue and Sort and display in their own panels.

Filters has an outline and an applied-value count. Sort has a raised surface, key and fixed direction.
Allow 8 dp between Android catalogue actions. Wrap the heading first and stack the commands when necessary. Use the
Loop action pair for interactive accents. Keep system colors, reader paper and chart colors independent.
