# Depth and motion

[Open the prototype](index.html). It works from disk, without a network or a server. Step 4, "Depth and motion", of
[LOOP_NATIVE_PLAN.md](../../../plans/LOOP_NATIVE_PLAN.md) uses it to choose what gets built. Nothing here is approved, and
nothing here is in the apps.

This is the third version. The first one (commit `036d2f48`) put eight separate ideas on Loop's real page. The second one
(commit `bd90569b`) started again from the one the owner liked, the Library that slides over the card. The third keeps that
direction and repairs it: fast scrolling no longer tears the header from the list, the last card of the Journal comes all the way
up, In progress, Finished and See all are back, and every button does something. All of it follows one idea:

**Every screen has two layers. The book's colour lies at the back, a sheet of content lies in front, and the sheet slides over
it. Opening a book is the sheet sliding away.**

Touch the screen, or press Play it. Everything can be slowed down, paused, stepped frame by frame, compared with today's Loop,
and seen on the phone and the landscape tablet, in Graphite and Paper, and with Reduce Motion.

A view can be linked: `index.html?idea=open&size=2&mode=paper`. `idea` is `all`, `over`, `reel`, `open`, `detail`, `sheets`,
`lists`, `journal` or `build`. `size` is `0` for the phone and `2` for the tablet. Also `speed=0.25` and `reduce=1`.

## The ideas, in the order to build them

| Idea | In one sentence | When | Size | Risk on the tablet |
| --- | --- | --- | --- | --- |
| The Library slides over your book | The list comes up over the book, which gets small and becomes the bar | First | Medium | Medium |
| Your books lie on each other | In progress and Finished are two piles in the same header; See all spreads one into a grid | First | with the one above | Low |
| Sheets come from their edge | Bottom on the phone, right on the tablet; the page steps back, the rows follow | First | Small | Low |
| The cover slips into a pocket | The cover you touch flies out of the grid and into its details | First | Medium | Low to medium |
| Lists are folders in a drawer | One comes out of the drawer and becomes the page | First, before Lists is built | Medium | Low to medium |
| The book opens | Cover, title page, leaves, and you are on your page; back closes the same book | After a test on the tablet | Large | Medium to high |
| The Journal is a pile of cards | Cards and months slide over each other | Later | Medium | Low |

Values, what each idea needs in Compose and SwiftUI, and the reasons are under each idea on the page, from
[src/notes.js](src/notes.js). "What I would build" lists the decisions that are the owner's.

Left out: a panel that grows out of its button (it showed the wrong direction), books on a shelf, a cover that turns into a page
in half a second, and rolling figures in the Journal.

Two things go beyond today's Loop. The [Loop README](../README.md) allows a cover's colour only on Continue reading; here it is
also behind details and lists. The Library's header is taller, because In progress, Finished and See all now stand above a pile of
covers. Loop's See all page also has "Up next", which is not here.

Unchanged: the plain 22% dimming behind sheets, the glass dock and its hiding on scroll, and the page of an EPUB, which has no
effects of its own.

## How it is made

`node build.cjs` reads Loop's covers, titles, fonts, colours and sample text, adds the sources from `src/` and writes
`index.html`. It never writes to Loop. "Today" shows [Yabai.html](../screens/Yabai.html) itself, unchanged.

| File | Holds |
| --- | --- |
| `src/engine.js` | One clock, springs that keep their speed when they turn round, a film that can be held or reversed, fingers |
| `src/roll.js` | Scrolling. The page moves its lists itself, so the header, the bar and the piles are drawn in the same frame |
| `src/parts.js` | Sizes, covers, the colour of a cover, icons, small pieces |
| `src/state.js` | What the buttons change: progress, downloads, lists, order and filters. Every restart brings the sample back |
| `src/fold.js` | The two layers: the pile of covers, the sheet that slides over it, the tablet's side-by-side version |
| `src/layers.js` | What lies on what: sheets, menus, and the pages that step back |
| `src/book.js` | The book that opens, the reader, and the way back |
| `src/library.js`, `src/detail.js`, `src/sheets.js`, `src/lists.js`, `src/journal.js` | The screens |
| `src/notes.js` | Texts, values and the ranked list |
| `src/shell.*`, `src/page.html`, `src/app.css` | The page around the device, the demos, the look |

`node check.cjs` needs Playwright and a local Chrome, which are not part of this repository. It plays every idea in both sizes
and both modes, and scrolls with real gestures while it looks at the frames the browser really painted. It drags with a real
pointer, turns movements round half way, and compares the first and last frame with the place a cover came from. It presses every
button on twenty screens and fails if nothing happens, counts what the filters promise, goes through the page with the keyboard
and with Reduce Motion, measures the contrast of text on every colour, and fails on anything left behind or on any console error.
Pass part of a name to run some groups: `node check.cjs open lists`.

What a browser cannot show: how smooth this is on the tablet with a real library, how soon a real EPUB page is ready behind the
opening book, how the drags feel under a finger, and whether the colours show bands on that screen.
