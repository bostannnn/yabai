# yabai design: start here

One page for anyone who draws a sketch or builds a screen, for Android, iPhone and iPad. Written on 29 December 2026 from both
shipped apps (Android 0.64.2, iPhone build 41), the accepted mockups and the owner's decisions of that day.

## The current look

**Loop, deep and tactile.** The owner chose Loop in December 2026 and reworked it on 26 to 29 December. The first version,
"Loop 1.0", is out of date for the frame, the Library, Lists and the Journal. Do not draw or build from it there.

- **Two layers on every screen.** At the back lies the deep colour of the book you are reading, with white text. In front lies a
  sheet with the content. The sheet slides over the colour: up on a phone, sideways on a tablet. On a tablet the colour runs
  behind the clock and the rail, and every top-level screen is a sheet on it.
- **Books lie on each other.** The books you are reading are a pile of covers on that colour, to swipe, throw or spread. There
  is no "Continue reading" card and no In progress, Up next or Finished shelf. A comic series is a stack. Lists are folders in a
  drawer. The Journal's panels pile as you scroll, in every column. On a landscape tablet each column in Lists and
  Journal Overview scrolls by itself under a fixed header ([owner’s decision, 30 December 2026](system/project/layout.md#columns-on-a-tablet)).
- **The sheet alone.** With a filter, a search, on a series' page and on a list's page on a tablet there is no pile: the sheet
  covers it. On a phone the next issue of a series is a Read pill over the dock.
- **Search has no tab.** The dock and the rail hold Library, Lists, Journal and Settings. In the Library, Search is the first of
  three joined buttons with Filter and Sort. Lists has its own field.
- **Light and depth.** Sheets that come from their edge are lit from their upper corner and cast a shadow. Covers have a rim of
  light and a cast. The dock and the buttons on a book's colour are glass.
- **Movement.** Sheets come from their own edge and the page steps back. A folder comes out of its drawer and becomes the page.
  The book opens out of its cover, the pile spreads into its grid, a cover slips into its details.
- **Unchanged from Loop 1.0:** the palettes, Manrope with Crimson Pro for a book's title, the line icons, and the screens named
  in the table below.

## Where to look

| You need | Open | Notes |
|---|---|---|
| The rules and numbers for a screen or a kit piece | `system/project/`: `layout.md`, `titles.md`, `components/<Name>/README.md`, `tokens.json` | The written half of the look, kept current with every decision. Both apps build from it |
| How the frame, Library, Kavita, Lists and Journal look and move | `loop-system/motion/index.html` (open from disk; Phone and Tablet, Graphite and Paper) | The current prototype. Its last page, "Where this stands", lists what it does not draw yet |
| A single decision in detail | `loop-system/polish/src/` (run `python3 build.py` there first) and `loop-system/search/src/search.html` | The mockups the owner chose from. They show the options side by side; the chosen one is named in `../plans/ANDROID_POLISH_PLAN.md` and in the system page |
| The readers, book details, Settings, Filters, sheets, icons, themes | `loop-system/screens/Yabai.html?view=<scene>&size=0\|1\|2` | Loop 1.0. Still the drawing for these screens only |
| Colours and styles for a sketch | `loop.css` in this folder | `<link rel="stylesheet" href="../loop.css">`, `<body class="loop" data-mode="graphite">`. It has the palettes, type, radii, the two layers, covers, the dock |
| Covers and fonts for a sketch | `loop-system/screens/base/covers/`, `loop-system/screens/base/fonts/` | Fixture books (`catalog.json`), Manrope and Crimson Pro with their licences |
| What is built on which app | `../plans/LOOP_NATIVE_PLAN.md`, `../plans/ANDROID_POLISH_PLAN.md`, `../../IOS_PORT_PLAN.md` | |

When two sources disagree: the owner's dated decision in `system/project/` first, then the shipped Android app, then the current
prototype, then Loop 1.0. Write the difference down in the plan; don't pick silently.

## Do not use

- The Library, Lists, Journal, dock and rail of `loop-system/screens/Yabai.html`: Loop 1.0. A bright reading card, shelves, a
  Search button in the dock or a rail with its own ground mean you are looking at the old look.
- Anything in `docs/archive/design/`: the studies that led to Loop and the look before it, Shelf. History only.
- The static previews of `system/project/components/LibraryHome` that are labelled "Legacy Shelf spacing study".
- Material Symbols icons, which the system's static previews still draw (`components/bundle.js`): the apps use Loop's line glyphs.

## Drawing a sketch

1. Read the system page of the screen you extend, and look at that screen in the current prototype, on a phone and on a tablet.
2. Put the sketch in its own folder here, link `../loop.css`, use the fixture covers.
3. Draw a phone and a landscape tablet, in Graphite and in Paper. Keep the two layers: say what lies on the book's colour and
   what lies on the sheet.
4. A new piece goes into the system first (`system/tools/gen_components.py`, `gen_screens.py`), then into the apps.
5. Only the owner accepts a look. A sketch is a proposal until then.

## One look for both apps

The phone is the Compact window class of the same system; the iPad is the tablet. Where the apps differed on 29 December 2026
the owner chose Android's way as the look, and the iPhone and iPad follow. Until they do, this is known debt, not a second look:

| The look | iPhone and iPad today |
|---|---|
| The pile only on the unfiltered Library; a series, a filter and a search are the sheet alone, with a Read pill on a phone | A series shows its own pile; the iPad keeps the pile beside a filter |
| On a tablet the colour runs behind the clock and the rail | On the iPad it begins below the clock |
| The tablet Library of Android 0.56.0 to 0.60.0: four widths, Sort as a menu, title bars with only the name, the slimmer row | Not on the iPad |
| Lists' folders and the Journal's panels pile in every column of a wide tablet | Only one column piles |
| The book opens, the pile spreads, the cover slips into its details | Android only; the iPhone opens details with its own zoom |

## Keeping this true

A design decision changes `system/project/` first, then the current prototype if it draws that screen, then `loop.css` if a
shared value moved, then the code. Change this page when a source moves or goes out of date. `tokens.json` is read by the
iPhone's token generator and tests: tell the iPhone's orchestrator before a value in it changes.
