# Shelf: the next look

**Superseded in December 2026 by Loop (`docs/design/loop-system/`). Kept as history; nothing here is binding.**

Chosen 2026-12-12 as the look for both apps, Android and iOS. It takes the system's first principle, "the books are
the colour", and applies it to every screen instead of the book page alone. The prototype that shows it is in
`docs/archive/design/shelf-prototype/` (build it with `python3 -I screens.py <folder>`).

**Status: direction, not yet binding.** A screen follows the rest of this system until its step in
`docs/archive/SHELF_REDESIGN_PLAN.md` lands; from then on this file wins for that screen. Where this file and the
README disagree, the list under "What this changes" says which rule is replaced.

## The idea

- **The book in front of you colours the screen.** Every screen has at most one lead book: the one you are reading
  (Library), the one you opened (Book page, Reading log, the finished screen), the one you read most (a journal
  month). The ground glows in its colour and the screen's accent is its colour. A screen with no book (Settings) has
  a quiet neutral glow and a neutral accent.
- **A book keeps its colour everywhere.** Its spine, its bar in a chart, its progress and its row all use the same
  book colour, so a reader finds a book by colour before reading its name.
- **One answer first.** A screen opens with its one main figure or action, very large; everything else is smaller and
  below. No two things share the top weight.
- **Glass for groups, ground for books.** Covers and spines sit on the ground. A glass panel holds things that belong
  together (a chart with its caption, a group of rows). Never glass on glass.
- **Nothing from a platform's kit shows in content.** No Material and no stock iOS shapes inside a screen. Navigation
  and system surfaces (the tab bar or rail, share sheets, pickers, permission dialogs) are each platform's own.

## Book colour

- **Source.** `AppCoverColors` already reads a cover. Shelf needs two values from it: the *book colour* (the accent:
  bars, progress, buttons) and the *glow* (the ground).
- **The book colour must read on the ground.** It is the cover's dominant hue, lifted until it is at least 4.5:1
  against the theme's ground. A cover that is dark all over takes the colour of its lettering instead; a cover with
  no usable hue (grey, black and white, missing art) takes the theme's neutral accent.
- **The glow never hides the cover.** Where the cover and its own glow are under 1.6:1 apart, the cover gets a 1 px
  light rim and the glow is lifted one step. This is the navy book on a navy sheet case.
- **Two books that come out the same** in one chart are told apart by order and label, never by nudging a hue: a
  chart always carries the book's name or cover beside its colour.
- **Text never sits on the book colour** except on a filled button, where it is the theme's dark ink.

## Ground and glass

- **Ground:** the theme's `background`, with up to two soft glows: the lead book's colour, large, behind the top of
  the content, and a second, fainter one from the next book. Static: it does not move or pulse.
- **Glass panel:** a translucent fill a step above the ground, a 1 px inner hairline, `radius-panel` 28, `inset` 24
  inside. No drop shadow. Where blur is unavailable it is an opaque step of the ground.
- **Themes keep their grounds.** A theme supplies the ground, the ink and the neutral accent; the books supply the
  colour. The glow's strength is a theme value: full on dark grounds, low on light ones, none in High Contrast and
  OLED Reader.

## Type

Manrope stays. The scale gets a top end, and weight joins size as a way to rank:

| Role | Size | Weight | Tracking | Use |
|---|---|---|---|---|
| `figure-hero` | 120 to 232, by window | 800 | -0.07em | The one figure a screen opens with |
| `figure` | 38 to 72 | 800 | -0.05em | A panel's main number |
| `page-title` | 32 to 44 | 800 | -0.05em | The period, a server's name, a book's title on its page |
| `section` | 24 to 30 | 800 | -0.04em | A chapter of a screen: "How you read", "Finished" |
| `panel-title` | 19 | 800 | -0.025em | The name of a panel or a row's title |
| `body` | 16 | 600 | 0 | Sentences, row lines |
| `meta` | 15 | 600 | 0 | Secondary lines, in the muted ink |
| `kicker` | 14 | 800 | 0.11em, capitals | A short label over a title: "CONTINUE READING" |

Nothing under 13. A figure's unit ("hours", "min") is the same weight at about a third of its size. Counts, times
and percentages set tabular figures, as now.

## Shape and size

- Radii: `radius-cover` as now (2 and 5, a bound book), `radius-control` 14 for fields and tiles, `radius-panel` 28
  for glass panels and sheets, `radius-pill` for anything you tap to act or pick.
- Touch targets 48 at least; a main action is 52 to 60 tall and is the only filled thing in the book colour on its
  surface.
- Spacing: `grid-gap` 20 between panels, `inset` 24 in a panel, 56 to 64 between a screen's chapters. The gutter and
  content top stay `AppLayout`'s.

## Charts

- **Colour is a book or a measure, never decoration.** Per-book charts (the shelf, day by day, time to finish) use
  book colours. A measure with no book (the hour, session lengths, pace) uses the lead book's colour for the part
  that is the answer and the muted ink at low alpha for the rest.
- **Every chart states its answer in words above it** at `figure` or `panel-title` size ("1 h 40 min with The Lantern
  Keepers"); the drawing supports the sentence.
- **Exact values are reachable without colour:** a list under the chart ("Time by book", the reading log) gives the
  numbers.
- **The shelf** is the journal's own chart: one spine per book read in the period, as wide as its share of the
  reading time, in the cover's colours with the title up the spine. Over about twelve books it becomes a
  proportional strip with a ranked list under it.
- **Thin data says so.** Under five sessions in a period, habit charts step aside for one line and a way back into
  the book; an empty period offers the library and invents nothing.

## What this changes in the README

- "Weights in use: 400, 500 and 600, never heavier" and "no negative tracking under 24, no capitals with wide
  tracking": replaced by the Type table above.
- "Panels have no border and no shadow", `radius-container` 20: replaced by the glass panel, `radius-panel` 28.
- "Chrome stays neutral… nothing else invents colour": the lead book now colours the ground and the accent of its
  screen. Colour still comes only from covers.
- "A state is a dot and a word, never a filled pill": stays.
- Character themes' coloured grounds, patterns and label accents: open (see the plan's decisions).
- Everything in Content fundamentals, Layout and spacing (the frame, alignment) and Names and titles: stays.
