# Yabai design studies

Open [index.html](index.html) directly in a modern browser. The page uses local files only. At desktop width it starts with three iPhones side by side. Pick a heading to focus on one or use Compare to return. Landscape tablets stack in comparison mode. The square-corners control toggles between fit and actual size. Reset restores the sample.

| Study | Library | Book details | Journal |
|---|---|---|---|
| Independent publisher | Read the lead feature, switch shelves, browse the catalogue | Open a numbered edition, rate it or save it | Switch months and open the most-read title or a dated session |
| Japanese listening room | Swipe the front jacket, use the arrows or select a jacket in rotation | Follow the cover onto the shelf and try the reading preview | Compare time by title and open an entry |
| Living archive | Unfold a tab, then tap the jacket or open title | Inspect a book record and follow a log entry | Pick a day, then open the book or explore the monthly list |

## Scope

All three use the same Loop catalogue, covers and fonts, a 390 × 844 iPhone in portrait, and a 1280 × 800 Android tablet in landscape. The gallery shares selections and edits across designs. Each tablet library has independent reading and browsing panes. The designs explore a smaller navigation set than Loop. Search, saved books, filtering, sorting, density, ratings and session links are interactive. The two-month history and reading excerpts are illustrative. Reading preview has two alternating text samples and leaves recorded progress unchanged. Changes live only in memory. There is no backend, native build or device integration.

## Files

- [study.js](study.js) holds sample sessions, the three views, event handling and presentation controls. [study.css](study.css) has the common frame followed by each art direction.
- Run `node docs/archive/design/directions/build.cjs` from the repository root to regenerate the Loop data and write the self-contained HTML to `output/directions/Yabai.html`. The source page uses relative paths to the [Loop assets](../../../design/loop-system/screens/base/). The standalone page embeds all fonts, licences and jackets.
- Run `node docs/archive/design/directions/verify.cjs` after building, with Chrome installed and `playwright-core` on Node's module path. The checks cover both pages, all 18 combinations, transitions, shared controls and responsive comparison layouts. They use browser layout and event checks without screenshot comparison.
