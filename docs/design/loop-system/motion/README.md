# The current prototype (once "Depth and motion")

[Open the prototype](index.html). It works from disk, without a network or a server. It shows the look both apps ship: the
frame, the Library, Kavita with its series, book details, sheets, Lists and the Journal, on a phone and a landscape tablet, in
Graphite and Paper. [docs/design/README.md](../../README.md) says how it fits with the design system and with Loop 1.0.

**Status, 29 December 2026.** The owner confirmed this direction on 26 December ("Yes, that's it") and it was built on Android
(0.55.0 to 0.64.2) and on the iPhone (to build 41). On 29 December the page was corrected to the decisions taken since: Search
left the dock and is the first of three joined buttons, Lists has its own field, a filter, a search, a series and a list's page
on a tablet are the sheet alone, a series on a phone has the Read pill, and on a tablet the book's colour runs behind the clock
and the rail with every screen as a sheet on it. Its last page, "Where this stands", lists what each app has and what this page
does not draw yet. The table of ideas below is kept as the record of how the look was chosen; its "When" and "Risk" columns are
history.

`check.cjs` was written for the page before these corrections and has not been run since (it needs Playwright, which is not in
the repository): its steps for search and for the pile on a list's page no longer match the page.

The page went through four versions before that. The first one (commit `036d2f48`) put eight separate ideas on Loop's real page. The second one
(commit `bd90569b`) started again from the one the owner liked, the Library that slides over the card. The third (commit
`c724bfca`) repaired fast scrolling and made every button work. The fourth takes the switch between In progress and Finished off
the main screen, gives finished books one place, a folder in Lists that fills itself, and adds Kavita with its series, comics
and manga. All of it follows one idea:

**Every screen has two layers. The book's colour lies at the back, a sheet of content lies in front, and the sheet slides over
it. Opening a book is the sheet sliding away.**

Touch the screen, or press Play it. Everything can be slowed down, paused, stepped frame by frame, compared with Loop 1.0,
and seen on the phone and the landscape tablet, in Graphite and Paper, and with Reduce Motion.

A view can be linked: `index.html?idea=open&size=2&mode=paper`. `idea` is `all`, `over`, `reel`, `kavita`, `open`, `detail`,
`sheets`, `lists`, `journal` or `build`. `size` is `0` for the phone and `2` for the tablet. Also `speed=0.25` and `reduce=1`.

## The ideas, in the order to build them

| Idea | In one sentence | When | Size | Risk on the tablet |
| --- | --- | --- | --- | --- |
| The Library slides over your book | The list comes up over the book, which gets small and becomes the bar | First | Medium | Medium |
| Your books lie on each other | What you are reading is a pile in the header; one button spreads it into a grid | First | with the one above | Low |
| Kavita, with its series | The same page with another pile; a series is a stack of issues that opens | With the first | Medium | Low to medium |
| Sheets come from their edge | Bottom on the phone, right on the tablet; the page steps back, the rows follow | First | Small | Low |
| The cover slips into a pocket | The cover you touch flies out of the grid and into its details | First | Medium | Low to medium |
| Lists are folders in a drawer | One comes out of the drawer and becomes the page | First, before Lists is built | Medium | Low to medium |
| The book opens | Cover, title page, leaves, and you are on your page; back closes the same book | After a test on the tablet | Large | Medium to high |
| The Journal is a pile of cards | Cards and months slide over each other | Later | Medium | Low |

Values, what each idea needs in Compose and SwiftUI, and the reasons are under each idea on the page, from
[src/notes.js](src/notes.js). "What I would build" lists the decisions that are the owner's.

How the first three rows were built, on Android and iPhone in six slices, is in [LIBRARY_BUILD.md](LIBRARY_BUILD.md): all six are built.

Left out: a switch between In progress and Finished above the pile, a panel that grows out of its button (it showed the wrong
direction), books on a shelf, a cover that turns into a page in half a second, rolling figures in the Journal, and a bright
colour with dark text behind the books.

Three things go beyond today's Loop. The [Loop README](../README.md) allows a cover's colour only on Continue reading; here it
is also behind details and lists. The colour is deep with white text, in Graphite and in Paper, while Loop's reading card is
bright. The Library's header is taller, because a pile of covers lies in it. Loop's shelves above the grid, In progress, Up next
and Finished, are gone: the pile is In progress, a series lies on it with its next issue, and Finished is a folder in Lists that
fills itself.

Loop's sample has one comic series. The other seven are invented for this page, and `src/comics.js` draws their covers and pages.

Unchanged from Loop 1.0: the plain 22% dimming behind sheets, the glass dock's hiding on scroll, and the page of an EPUB, which has no
effects of its own.

## How it is made

`node build.cjs` reads Loop's covers, titles, fonts, colours and sample text, adds the sources from `src/` and writes
`index.html`. It never writes to Loop. "Today" shows [Yabai.html](../screens/Yabai.html) itself, unchanged.

| File | Holds |
| --- | --- |
| `src/engine.js` | One clock, springs that keep their speed when they turn round, a film that can be held or reversed, fingers |
| `src/roll.js` | Scrolling. The page moves its lists itself, so the header, the bar and the piles are drawn in the same frame |
| `src/parts.js` | Sizes, covers, the colour of a cover, icons, small pieces |
| `src/comics.js` | The Kavita library: invented series, their covers and pages, and which issue comes next |
| `src/state.js` | What the buttons change: progress, downloads, lists, order and filters. Every restart brings the sample back |
| `src/fold.js` | The two layers: the pile of covers, the sheet that slides over it, the tablet's side-by-side version |
| `src/layers.js` | What lies on what: sheets, menus, and the pages that step back |
| `src/book.js` | The book that opens, the reader, and the way back |
| `src/library.js`, `src/detail.js`, `src/sheets.js`, `src/lists.js`, `src/journal.js` | The screens |
| `src/notes.js` | Texts, values and the ranked list |
| `src/shell.*`, `src/page.html`, `src/app.css` | The page around the device, the demos, the look |

`node check.cjs` needs Playwright and a local Chrome, which are not part of this repository. It plays every idea in both sizes
and both modes, and scrolls with real gestures while it looks at the frames the browser really painted. It drags with a real
pointer, turns movements round half way, and compares the first and last frame with the place a cover came from. It presses
every button on 26 screens and fails if nothing happens, counts what the filters promise, goes through the page with the
keyboard and with Reduce Motion, measures the contrast of text on every colour and of the clock on every screen, and fails on
anything left behind or on any console error. Pass part of a name to run some groups: `node check.cjs open lists`.

What a browser cannot show: how smooth this is on the tablet with a real library, how soon a real EPUB page is ready behind the
opening book, how the drags feel under a finger, and whether the colours show bands on that screen.
