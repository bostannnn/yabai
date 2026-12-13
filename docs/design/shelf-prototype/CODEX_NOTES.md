# yabai · second design pass

**I’d ship A · Shelf.** You can recognize a month by its books and find the same book again by its jacket, spine and bar colour. That connection makes the journal useful when you remember a cover better than a title. C wins at answering “How much did I read?” quickly. Its strongest idea is a stable visual vocabulary for numbers, but I would give the books priority in an app people open to read.

Start with [the two phone layouts](out/preview.html) or open [Shelf](out/a2.html) and [Blocks](out/c2.html) at tablet width. In each, try September, October, November and Year. Open Glass Meridian from the library, continue reading, change the type size and step forward a page. The A/C switch preserves shared screen locations. The grid button opens the full prototype map.

## A · Shelf

### What felt unfinished

- The cover fan was the signature image, yet each jacket was a mostly blank rectangle. A near-black book could disappear against the gradient or another book. Increasing the shadow alone would deepen that problem. The phone dropped the fan entirely.
- The hero asked the reader to parse a number, a sentence, four small badges and a fan of books at once. The useful daily peak was squeezed into a chart caption. Farther down, a dial, dot plot and line chart all needed different decoding.
- The width promise was unreliable. A fixed minimum plus a floor on flex weights exaggerated short reads, especially with seven spines on a phone. Narrow labels mixed durations like “4 h 50” with bare numbers. Small vertical type and hue alone are poor ways to look up an exact time.
- The large glass cards and frequent 64 px section gaps made the journal feel much longer than the story it told. The floating phone bar hid titles and left three destinations as unexplained icons.

### What changed

I drew fourteen local SVG jackets, with a binding edge, visible rim and distinct silhouettes. A lighthouse, a moth and an orchard remain recognizable at thumbnail size. The lead cover sets the glow, and the same book ink travels through the shelf, daily bars, genre segments and progress. Glass is reserved for groups that benefit from an edge.

Reading time leads, followed by three counts and the finished jackets. The shelf and daily peak sit together on wide screens. The seven spines divide the available width by actual minutes after gutters. On phones they keep their numbers and titles, with exact durations and links in **Time by book**. The expandable reading log works without hovering or matching colours. The year chart identifies the leading book for each active month in its key.

### Before release

Try a black jacket against another black jacket, an all-white manga shelf, missing art, repeated hues and a month with 40 books and one two-minute read. The seven-title prototype uses curated colours. Production needs a luminance check, fallback artwork and a dense-month alternative such as a ranked list beneath a proportional strip. Test whether readers understand spine width without the hint.

## C · Blocks

### What felt unfinished

- The palette kept changing jobs. Violet meant pace in the journal and the current book in Library. Blue could be a server, progress or a whole book page. Finished cards borrowed individual cover colours, which broke the code and made some jackets fight their backgrounds.
- Four tabs appeared as four stacked tablet boards. The phone only showed Overview. Fixed rows could clip a rating tile whose heading, 84 px figure, label and padding already exceeded its 150 px height.
- The time chart ran behind the numeral. The calendar said darker meant longer while the fill grew brighter. A tiny comparison without a baseline and a dial squeezed beside a caption made important findings hard to scan.
- Settings gave a routine preference and a server needing attention nearly the same visual weight. Bright colour everywhere made it difficult to tell what was actionable.

### What changed

Amber carries time and session length, mint carries reading days, violet carries pace, coral marks completions and blue indicates progress. Jacket art sits on neutral surfaces. The main figure and chart have separate space. The calendar uses brighter teal for longer active days, with exact times in the log under Habits. All four October tabs are real destinations. The grid can grow with its text and collapses to a full-width primary measure and paired smaller blocks on phones.

### Before release

Test whether people can still find Books and Taste after a week, and whether switching tabs costs more time than scrolling Shelf. Try the board with long translated labels, four-digit totals and large text. Keep checking that the numbers and names carry the meaning in grayscale. I would keep the large colour fields out of long-form reading.

## Shared product fixes

- **One history.** The original book times added to 14 h 30 min against a 15 h headline. The 126-minute maximum was labelled 2 h 10 min. The Lantern Keepers appeared finished and then offered Continue at 33%. The revised October log totals 900 minutes on 22 days. The busiest day is 20 October at 100 minutes. Lifetime reading time is labelled separately. Glass Meridian resumes at page 228 of 684.
- **Navigation and rhythm.** The fixed 1,192 px board plus a 393 px phone needed a much wider canvas than a tablet. The new pages reflow and scroll at actual size. Four named destinations move to the bottom on phones, with space for the bar and safe area. The prototype switcher is separate from those destinations. Most controls have 48 px targets, with compact controls at 44 px. Main labels use 16–19 px, section headings 24–30 px and page titles up to 44 px. Large figures have their own scale.
- **Thin and empty states.** September has one 24-minute session and a route back into the book. Five sessions is a proposed threshold for showing habits. November offers the library without inventing a streak or a peak. Year covers January through November. Only the three sample months have drill-down screens.
- **A reading path.** [Shelf Library](out/a3.html) and [Blocks Library](out/c3.html) have status and download filters, a title index, fourteen book pages, three expandable lists and server details. [Shelf Reader](out/a4.html) and [Blocks Reader](out/c4.html) share a three-page EPUB excerpt, paper and night themes, larger text, a chapter bookmark and an exit to the book.

## Scope and verification

Run `python3 -I screens.py out`, then `python3 -I check.py out`. The build inlines CSS and SVG and uses the supplied local Manrope font. The checks cover HTML nesting, duplicate IDs, links and fragments, header coverage, selected reading totals and contrast for sampled solid colour pairs. They do not measure text on composited glass, glyph fit or touch behaviour. Browser rendering was unavailable during this pass.

The pages are static design prototypes. Only Glass Meridian has a reader sample. Filters operate on the recent selection. Settings, bookmarks and server data do not persist or contact a service. A full catalogue search, list editing, offline errors, PDF zoom and comic spreads still need designs. Test those paths on Android and iOS, including a 320 px viewport, split-screen tablet, increased text size, keyboard focus and screen readers. My deciding test would be whether a reader can resume the right book and identify their longest reading day unaided in both designs.
