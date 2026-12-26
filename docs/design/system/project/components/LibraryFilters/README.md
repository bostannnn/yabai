# Filters

One way to narrow a source's library: by anything its books carry, the places, times, themes and moods included. There is no Browse page; Filters holds what it showed and narrows All books itself. Loop's scenes are [Filters](../../../../loop-system/screens/Yabai.html?view=filters&mode=graphite), [a long section](../../../../loop-system/screens/Yabai.html?view=filter&mode=graphite), [Page range](../../../../loop-system/screens/Yabai.html?view=pages&mode=graphite) and [a saved list](../../../../loop-system/screens/Yabai.html?view=saved&mode=graphite).

- **Opening it.** The Filters chip in All books' row (with the number of applied values); an applied value's chip (opens Filters at its section); a tag on the book page or in the search suggestions, which applies that value to All books and shows its chip.
- **Sheet or docked.** On phones it is the shared bottom sheet, with Save as list and "Show 72 books" in the foot. On [landscape tablets](../../../../loop-system/screens/Yabai.html?view=filters&size=2&os=Android&mode=graphite) it takes the reading pane's place: at 1280 × 800 the panel is 360 wide, inset 14 from the top and bottom. Keep the catalogue aligned when the panes swap. Every tap changes the books at once, so the docked panel has no Show button. The Filters chip shows and hides it.
- **Back** goes one step at a time: from a section's page to the overview, from the overview out of Filters (docked: hides the panel), then out of the Library.
- **The books stay in view.** While the panel is docked open, the library leaves out the reading card and the shelves (as a search does): All books' row starts at content top, with the books under it. They come back when the panel closes, even with picks still applied. Every change of picks scrolls the library to All books' row, unless that combination was scrolled further down before; it opens where it was left.
- **Header:** "Filters", on a phone with three covers of the books it leaves beside the title (`LoopJackets`), and Close. Docked, Save as list stands between the title and Close and works once something is picked; at large text it moves to the foot.
- **What is picked** stands in one row under the find field: a chip per value with a × on it, and Clear all at the end. The row scrolls sideways.
- **Find:** a search field ("Find a place, tag, mood or author") at the top. While it holds text, the sections give way to the matches from every text section (a word starting with what you typed: "war" finds Cold War and Ruth Ware, not Edward), grouped under their section's label, picked ones first, each an `AppCheckRow` with the matched letters marked and the count.
- **Sections.** The ones you answer in one tap stand open; the long ones are rows that open their own page. In this order, unless Settings › Filter chips says another:
  - **Reading status** as Loop's three columns: how many books, a bar as tall as their share, the name. The whole column is the button.
  - **Genre:** the six with most books as `LoopJacketChoice`s, two to a row, each with two of its books; "All 19" at the label's end opens the page.
  - **Library, Format, Location:** `LoopFacetButton`s, up to six; a longer list becomes a row.
  - **The rest are rows** with a hairline between them: Series, Author, About, Set in, When, Mood, Language, Publisher, Length. At the end is what is picked, by name, or how many values there are.

  A section no book has stays out, and so does one with a single value to choose unless something is picked in it. **What was there when Filters opened stays there**: a pick never adds, drops or moves a section or a value. A value the other picks leave without books dims to 38% and can't be picked; a section left with none says "None with these filters".
- **A section's page:** Back, the section's name, Clear while something is picked in it, and Close; then "Find an author" when the list is long, and an `AppCheckRow` per value with three of its books, most books first or by letter, with the library's letter rail on lists over 20. Done in the foot goes back to the overview.
  - **Series** say how many you read: "12 of 41 read", "All 9 read".
  - **Set in** is ordered by size with share bars, a picked country with its cities under it, indented.
  - **When** is an `AppTimeline`: every pile in time order, named periods where their years fall.
  - **Length** holds the four plain lengths and the exact pages together: see `AppRangeSlider`.
- **Spacing:** `section-gap` 24 between open sections, `heading-gap` 8 under a label, one hairline above each row, and nothing at a section's end but that gap.
- **Counts narrow.** Each section counts the books every other section leaves. Two picks in one section mean either one (Japan or France); picks in different sections narrow (Japan and Dark).
- **A saved list** (Save as list, or a smart list's Filters) shows its name in the reading serif on a thin line, how many books it finds, what it asks for as label and value lines, Change filters, then Discard and Save changes in the foot.
- **Large text:** the Genre grid and the foot stack, names wrap to two lines, and nothing is cut.
- **On the iPhone** (decided 2026-12-07, rebuilt 2026-12-26) Filters is a full-height sheet with the same sections in the same order. A section's page, Length too, opens inside the same sheet with Back, and the sheet keeps its height, so nothing jumps when you go in and out. The foot stands above the number keyboard, so Done is the only way out of a field that the reader needs.
