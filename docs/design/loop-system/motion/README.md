# Depth and motion

[Open the prototype](index.html). It works from disk, without a network or a server. Step 4, "Depth and motion", of
[LOOP_NATIVE_PLAN.md](../../../plans/LOOP_NATIVE_PLAN.md) uses it to choose what gets built. Nothing here is approved, and
nothing here is in the apps.

Loop itself runs in the middle of the page. Eight ideas for how it could move sit on its real elements, so you try them by
touching the screen. Every idea can be compared with today, slowed down, paused, stepped frame by frame, and seen on the phone
and the landscape tablet, in Graphite and Paper, and with Reduce Motion. "All together" puts the best ones on one normal path.
"What I would build" is the ranked list, with sizes, risks and the decisions that are the owner's.

A view can be linked: `index.html?idea=cover&size=2&mode=paper`. `idea` is `cover`, `over`, `panels`, `ledge`, `light`,
`journal`, `fan`, `landed`, `together` or `ranking`. `size` is `0` for the phone and `2` for the tablet. Also `speed=0.25`,
`reduce=1` and `motion=off` (today).

## The ideas

| Idea | In one sentence | Recommendation | Size | Risk on the tablet |
| --- | --- | --- | --- | --- |
| 1. The cover becomes the book | The cover lifts off, opens into the page and goes back to its place | First: tablet details, then the reader | Medium, then large | High for the reader |
| 2. The Library slides over the card | The Library covers the reading card, which folds into a bar | First | Medium | Medium |
| 3. Panels come out of their button | A panel grows from its button and goes back into it; the page behind steps back | Later, tablet only | Medium | Medium |
| 4. Books stand on a shelf | A row shares one thin board; its lit part is the reading progress | First | Small | Low |
| 5. The book lights its page | A quiet, still light in the cover's colour on details and lists | First, if the colour rule may change | Small | Low |
| 6. Months are a deck of cards | Months slide off and onto each other; bars grow once per visit | First, without rolling figures | Medium | Medium |
| 7. A pile fans out; a finished book lands | A list's covers fly from its pile to their places; a finished book drops onto its shelf | Later: the landing, then the fan | Small, medium | Medium |
| 8. The card shows what you just read | After reading, progress moves from the old place to the new one (an added idea) | First | Small | Low |

The values, what each idea needs in Compose and SwiftUI, and the reasons are beside each idea on the page, from
[src/notes.js](src/notes.js).

Left out: rolling figures in the Journal (for a moment they show a wrong number; there is a switch to see them), panels from
their button on the phone (the way to the bottom of the screen is too long), the book that fades into its page (cover and text
lie over each other; there is a switch), and more drifting light (not prototyped).

Two ideas touch existing rules. Idea 5 widens "Use cover-derived ambient colour only for Continue reading" in the
[Loop README](../README.md). Idea 2 hides the source name on the phone while the card is folded.

Unchanged: the plain 22% dimming behind sheets, the glass dock and its hiding on scroll, the reading card, the page of an EPUB.

## How it is made

`node build.cjs` reads the built [Yabai.html](../screens/Yabai.html), adds the sources from `src/` and writes `index.html`. It
never writes to the original, and stops if a place it hooks into has moved. Build Loop first, then this page.

| File | Holds |
| --- | --- |
| `src/engine.js` | One clock for everything, springs that keep their speed when they turn round, geometry |
| `src/stage.js` | Which idea is on, where a touch came from, the page behind |
| `src/panels.js` | Sheets and pages: zoom, button, nested, pull down, edge Back |
| `src/covers.js` | The flying book, the shelf, the light, the reading card's progress |
| `src/library.js`, `src/lists.js`, `src/journal.js` | Ideas 2, 7 and 6 |
| `src/notes.js` | All texts, values and the ranked list |
| `src/lab.*`, `src/motion.css` | The page around the device, and the look of the ideas |

`node check.cjs` needs Playwright and a local Chrome, which are not part of this repository. It plays every idea in both sizes
and both themes, turns round in the middle, drags with a real pointer, goes through it with the keyboard and with Reduce
Motion, compares "Today" with Loop element by element, and fails on anything left behind or on any console error. Pass part of a
name to run one group, for example `node check.cjs gestures`.

From the earlier [Loop Shift](../../loop-shift/README.md) study this keeps three things: building on the finished Loop page,
comparing within one running session, and the shelf that folds away. It does not keep Shift's own colours and type, because
Loop's look is settled.

What a browser cannot show: how smooth this is on the tablet with a real library, how soon a real EPUB page is ready, how the
drags feel under a finger, and whether the light shows bands on that screen.
