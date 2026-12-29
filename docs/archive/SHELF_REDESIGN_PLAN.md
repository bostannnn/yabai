# Shelf redesign plan

**Superseded in December 2026 by Loop; nothing here was built. The live plan is `docs/plans/LOOP_NATIVE_PLAN.md`.**

The app's next look, for Android and iOS: the book in front of you colours the screen. The rules are in
`docs/archive/design/shelf.md`; the prototype it was chosen from is in `docs/archive/design/shelf-prototype/`.

## Status

**2026-12-12: direction chosen, nothing built.** Done: the prototype, `shelf.md`. Next: the decisions below, then
step 1.

How it got here: the journal was to get four new panels (Session lengths, Pace, Time to finish, Time by genre) and a
per-book Reading log. Their mocks in the current look made the journal worse, three directions were drawn, two were
built out across the Library, Book page and Settings, a second design pass (`CODEX_NOTES.md` in the prototype
folder) finished them, and Shelf was picked over Blocks.

## Decisions to make before step 1

Each has a recommended answer; none is settled.

1. **Themes.** Twelve today. Recommended: a theme keeps its ground, ink and neutral accent, and the books supply the
   colour. The quiet themes carry over as they are. The character themes (Terminal 95, Crimson Court, VHS Night,
   Blueprint, Detective File) have coloured grounds and patterns that will fight a cover glow: keep them with the
   glow off, or retire them.
2. **Book titles.** Today a book's title is set in the serif book face. The prototype sets titles in Manrope 800.
   Recommended: Manrope for titles in the chrome, the serif only on drawn covers and in the reader.
3. **Navigation.** Recommended: each platform's own (Android: the rail and drawer, restyled; iOS: the system tab bar
   and sidebar). The prototype's top bar is only how the prototype moves between pages.
4. **iOS.** Where the shared rules live for the iOS app: this repo's `docs/design/system/` as the one source, or a
   copy in the iOS repo.
5. **The first screen.** Recommended: the journal, since it started this and has no Shelf-specific risk the others
   lack.

## Steps

Every step is: the system first (a mock from `tools/gen_screens.py` in the Shelf look, the guideline), then the code,
then the rule tests. A screen is on Shelf only when its step is done; until then it keeps the current look.

1. **Foundation in the kit.** Tokens for the Type table, `radius-panel`, glass panel and glow in `tokens.json` and
   `AppLayout`/the theme. In `core:ui-components`: the book colour and glow from `AppCoverColors` with the contrast
   rules (unit-tested on dark, light, grey and missing covers), the glowing ground, the glass panel, the hero figure
   and figure text styles, the kicker. `bundle.css` gets the same so mocks can be drawn. The glow and blur need a
   measured frame-time check on the tablet (`ARCHITECTURE_RULES.md`: performance changes need proof).
2. **Journal.** Month, year, a thin month, an empty month. The shelf, day by day in book colours, the hour, session
   lengths, pace, finished with time to finish, still reading, time by genre, authors, ratings. What each panel
   counts is already written in `components/JournalScreen/README.md` (added 2026-12-12 for the grey-panel mocks; the
   counting rules stand, the drawing is replaced).
3. **Reading log.** `components/ReadingLog/` stands as written; redraw it in Shelf and build it. Entry from the
   book page.
4. **Book page** and the finished screen.
5. **Library:** the reading card as the lead, the grid, filters.
6. **Settings and Lists.**
7. **Reader chrome:** bars, panels, the contents sheet.
8. **Clean-up:** fold `shelf.md` into the README, drop the replaced rules and tokens, lower the design baselines.

## Risks

- **Covers that give no colour:** dark all over, grey, missing. The rules are in `shelf.md`; step 1 proves them on
  real covers from both servers before any screen depends on them.
- **Many books:** a month with 40 books. The shelf has a dense form (a strip and a ranked list); it needs a mock.
- **Light themes:** the prototype is dark only. Step 1 draws the journal's top on Paper and Sepia before step 2.
- **Performance:** large blurs and gradients on the OnePlus tablet.
- **Two apps:** a rule that is easy in Compose and hard in SwiftUI, or the reverse, is changed in `shelf.md`, not
  worked around on one side.

## Not in this plan

The four panels and the Reading log are features and ship with steps 2 and 3. Session editing, export and "where you
read it" are not planned (the servers don't give the device).
