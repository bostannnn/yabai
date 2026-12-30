# Reader pages

## Two-page EPUB spreads

On 30 December 2026 the owner chose uninterrupted paper between the columns in every theme. Leave the existing margins and pagination in place. Draw no centre line.

## EPUB highlights on Android

- Select text for **Highlight**, **Note**, **Translate** and **Copy**. Translate appears only when translation is available and the card does not open automatically. Highlight saves and clears the selection. If Highlight or Note cannot save it, a toast says “Couldn't highlight this selection.” The first mark is yellow. Later marks use the last colour picked in any book.
- [Page tints](../AppHighlightColors/README.md) keep the ink visible. Paper gets warm yellow, blue, green or pink at 30%. Sepia and Grey use deeper tints, Dusk softens the bright colours and Black uses the pastel dot colours at the same opacity. A note adds an underline.
- Tap a mark for **Highlight**. The sheet shows the full passage, [colour dots](../AppColorDots/README.md), a Note field, Copy and Delete. Picking a colour changes it immediately. Notes save automatically. Copy takes the passage. Delete closes the sheet. **Note** in the toolbar creates the mark and focuses the field.
- The quotation marks beside Contents open **Highlights** with the count. [Passages](../AppHighlightRow/README.md) appear in book order under chapter headings. Tap a passage to jump. If its place is missing, the list stays open and a toast says “This place isn't in the book any more.” The More menu offers Edit and Delete even then. An empty list reads “Select text to highlight it.”
- Both sheets open from the bottom on phones. On tablets the list opens at the start edge and the editor at the end. Highlights stay on this device.

## Comics and PDF

The EPUB reader's controls (Loop's reader glass) around pages that are pictures. All three readers share them: `ReaderHeader`, `ReaderLoopDock`, `ReaderControlsFrame`, `ReaderPageStrip`, `ReaderPagesPanel`, `ReaderSettingsHeader` and its choices, `ReaderZoomPill` (feature:reader-core). Sizes come from `LoopReaderDefaults` and `LoopPageDefaults`.

- **The canvas** behind a comic or a PDF page is near-black in every theme (`readerCanvas`), so a white page always has an edge. A comic's bars are dark in every theme; a PDF's bars keep the theme, like the page they lie on.
- **The bar at the top** names what you read and one thing that is not already in the name: a comic's own title, its volume or its writer, a PDF's author. Never "Star Courier · issue 2" under "Star Courier #2". The title is centred on the bar, also when there are two actions at the end. Arrows turn a PDF's page; a chevron to the left always means Back.
- **The dock** is one row (Pages, percentage, slider, "2–3 / 10") with the page strip over it. On the last page a ✓ slides in at the end of the row: it finishes the book, as turning past the end does. On every other page the count keeps clear of the round corner.
  - Slider, percentage and position count from the **last page on screen**, so the last spread reads 100% with the knob at the end.
  - **Dragging the slider** moves the numbers and the strip at once; the page turns when you let go.
- **The strip.** A tile is a picture over its number in one tap target (padding 4, corner 9, picture corner 5). The current one has a 2 ring in the accent and a wash, around picture and number together. Pictures are 97 high on tablets, 66 on phones, in the page's own shape. **Pages you see side by side are one tile** ("2–3"), a hair apart; Loop's mock shows them apart, but the strip should look like what a tap opens. The current tile glides to the middle; both ends fade out where there is more. In a window too short for it the strip is left out.
- **Pages** (the grid button) shows every page: 3 columns in a 440 panel, 4 in a 560 panel from 840 wide, a sheet on phones, at its full height from the start (73% of the screen: a half-open grid would only hide rows). It opens at the current page. The strip folds away while it is open, so the grid gets the height; the dock's row stays and says where you are. On phones, where the dock is covered, a footer says it.
- **Right to left** turns the slider, the strip and the grid around. Numbers stay as they are.
- **Reading settings** (comics): Loop's panel at the end edge, 395 wide, as tall as its content, Reading and Display, Done ✓. The bars leave and **the comic becomes a small live copy of itself beside the panel** (above the sheet on phones), so every choice is seen at once. The copy is as big as the page fits, not the screen with its black bars, and glides to its new size when a page becomes a spread. Pages, Fit and Page turn do nothing in Scroll and leave, with one line that says how to get them back; Direction stays, because it turns the strip and the grid.
- **Zoomed in** (`ReaderZoomPill`): a pill in the bars' glass at the bottom, over the dock when it is out: a small map of the page with the part you see, "3 / 10", and **Whole page**, the way back. It takes the page number's place. Double tap and pinch work as before. Loop's mock shows only the number.
- **Motion.** Bars, panels and the pill fade and spring as the EPUB reader's; a ring fades from page to page; pictures fade in once. With animations removed in Android all of it is instant.
