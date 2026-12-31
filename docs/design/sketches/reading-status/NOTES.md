# On hold and Dropped

Open [index.html](index.html) directly. Choose Phone (412 × 892) or Tablet (1280 × 800), then Graphite or Paper. Compare shows the two drawings side by side. A or B gives one drawing more room. The switches above the drawings change the example. Taps inside either drawing update both for comparison.

These are proposed changes to Loop. The book, progress and count examples are fictional. Each page starts from its own example. The drawings show the first few books in a longer result, use local covers and fonts, and make no requests. The status controls work in the sketch. Other tools, such as Sort, and the reader itself are shown only for context.

## Choices

### [Book](index.html)

**A · Put the menu beside 42%.** The current progress row says when the book was last read. Use that space for “In progress” with a down arrow. The menu offers **Put on hold** and **Drop**. After either choice, put the neutral ring and state there, with the same arrow. Offer **Resume** and the other state. Keep Mark unread at the end, the progress line, and the three keys below it. B exposes both actions as settings rows. It takes two extra rows on every started book.

Resume changes the status without opening the reader. **Continue · page 116** opens the saved place. Reading on resumes the book too. The sketch skips the reader and shows the return to details. Looking at details, opening and closing without reading, or receiving an old position should leave the choice alone. Drop is reversible and keeps the file, lists, page and reading history. No warning colour.

### [Series](series.html)

**A · Add the same actions to More.** Open Library options and read the scope above the actions. Star Courier has three issues. Issue 1 is finished, so only 2 and 3 change. Unopened issues also stay as they are. Count across the whole series, even with a filter on its page. Hide the group if there is nothing to change. Keep Download in the phone heading and in More on tablet. B adds a permanent Reading status row. It is easier to spot but pushes the covers down.

The series stays on the sheet alone. Keep the saved percentage under each affected cover. Continue issue 2 on the phone or its cover on the tablet resumes just that issue on a per-book server. Try it after Drop. Issue 3 still says Dropped. Resume from More restores all set-aside issues. A series with an active issue keeps one pile card. With all started, unfinished issues set aside, suppress the card, including a proposed unopened successor.

### [Filters](filters.html)

**A · Keep the count bars.** Keep Not started, In progress and Finished in their current order. Add On hold and Dropped on a second line on the phone. All five fit across the tablet sheet. Use the same denominator on both lines. Keep counts and checks visible and let the whole band toggle. At large text use the kit's stacked layout. B uses the wrapping facet buttons. A check replaces the selected number there.

The example has 47 not started, 31 in progress, 36 finished, 4 on hold and 2 dropped. The last two together show 6 of 120. Within status, either pick matches. Other sections narrow the results. Keep zero counts in place and dim unavailable choices. Keep Clear all and the pinned foot. Save as list should preserve both values.

**Use the existing chips.** A lone In progress or Not started still names the view. Finished, On hold, Dropped and multiple picks show removable chips under the joined commands, with the applied count on Filter. Tap the word to edit, × to remove one. The row scrolls sideways. Picking a filter covers the pile. Clearing the last one brings it back. The folded bar itself keeps only its existing pile count.

### [Library](library.html)

**A · Show the words and keep the jackets bright.** Use the neutral AppStatusPill in the existing metadata line with the percentage. Keep the progress strip and the existing marks on the cover. Rows shows the same books in Tagged books, where AppBookRow already has a trailing slot. The opened Lists page still uses its grid. B leaves both captions and rows unchanged. Two partly read books then look active even when the reader put them aside.

Fading already means finished or unavailable. Neither state needs a new colour. When the caption is narrow, keep the strip and drop the printed percentage first. If even the word cannot fit, use the kit's ring alone and speak the full state with the title and percentage. Keep the full label in details.

### [Pile](pile.html)

**A · Keep one way into In progress.** Before shows 33 active titles. Hold one and drop a different one and the chip reads **31 in progress**. The phone shows the pile glyph and **31** even when folded. The position is **1 of 31** here. Two titles already set aside on a server would also leave the count on sync. Adding the feature alone changes no count.

Compare **Heading menu**. B puts two more shortcuts there. I prefer Filter as the way back to those books. The pile needs no extra link or shelf. Keep the chosen library, the one-card rule for a series and the existing one-book and empty cases. The example has no extra reading-order card. In All titles an unopened successor can still add one to the position alone. Inside a chosen library the chip still counts every eligible card.

### [Offline](offline.html)

**A · Keep a Waiting line until the server accepts the change.** Apply the choice to the book, filters and pile immediately. Keep its saved page. The example is downloaded, so Continue still works. The neutral row says “Saved here. Will sync when online.” Change the status again while waiting and send the latest choice. Switch to Synced to remove the row without moving the book back. B shows a short toast. It disappears even if the change is still waiting.

Use the same waiting treatment for a series, counting only outstanding books. On a permanent rejection, use the existing failed-change path and retry control. Waiting is a sync condition, never a sixth reading state. The sketch simulates both outcomes of the Waiting / Synced switch, with no storage or real sync.

## Server scope and owner questions

The owner's two states map to BookOrbit `on_hold` / `abandoned`, Grimmory `PAUSED` / `ABANDONED`, and the On hold / Dropped collections on Kavita. No age-based hint. The server supplies the state on another device. Local files have no server, so I would leave their actions alone.

- **Kavita.** Collections hold series. May an issue offer “Put series on hold” and “Drop series” with the scope shown, and should reading one issue remove the series from the collection? I would make that scope explicit. Independent issue status cannot be promised through these collections.
- **Mixed series.** When no issue is active and some are held and others dropped, should the collapsed title count under On hold? I would use On hold if any can come back, otherwise Dropped. Count the title once. Keep each issue's exact state inside.
- **Grimmory.** Should “Won't read” count as Dropped? I would leave it separate until chosen. Verify separately whether a late position clears PAUSED and whether new reading needs an explicit status write.
- **Eligibility.** I would offer the two actions on started, unfinished books only. Should an untouched book also allow Drop? A server-supplied state should still be visible with no saved page.
- **Book wording.** Is the last-read date worth keeping in the progress row? B preserves it while active. A gives that spot to the menu.

## System work after a choice

The references below are under [the system](../../system/). Both generators write `project/components/<Name>/README.md` and `preview.html`. No generator was run.

| Generator | Pages and changes |
| --- | --- |
| [tools/gen_components.py](../../system/tools/gen_components.py) | Document the existing **LoopCountBands** in its own new page and add the five-value wrap rule. Use one total. Add neutral reading examples to **AppStatusPill**, a trailing example to **AppBookRow**, and the book's anchored action example to **AppMenu**. Only B for the pile needs new **LoopMenu** choices. |
| [tools/gen_screens.py](../../system/tools/gen_screens.py) | **LibraryHome** covers book details, series, grid, pile, heading, chips and offline behavior. **LibraryFilters** covers the five choices, counts and selected chips. **LibraryTags** shows the trailing state on Tagged books. **SettingsScreen** would need a waiting status example if the queue names the change. |

No new icon, tone, sheet, pill or token. The proposed status trigger pairs a label or AppStatusPill with the existing Down icon and AppMenu. The series options use the current sheet rows. B on the book and series, and A while waiting, use AppSettingsRow. The shared pile drawing needs no kit change. Adjust the current motion scenes and the detail and filter scenes only after approval.

## What I checked

I compared the local prototype sources with the system pages and the Android files below.

- `feature/library` — `LibraryBookPage.kt`, `LibraryBookPageSections.kt`, `LibraryBookPageModel.kt`, `LibrarySeriesHeading.kt`, `LibraryTopBarControls.kt`, `LibraryProgress.kt`, `LibraryFilterOverviewSections.kt`, `LibraryFilterRow.kt`, `LibraryAppliedFilters.kt`, `LibraryGridHeading.kt`, `LibraryGridCoverCard.kt`, `LibraryTagSortSheet.kt`, `LibraryFoldBar.kt`, `LibraryPileModel.kt`.
- `core/ui-components` — `AppStatusPill.kt`, `LoopCatalogControls.kt`, `LoopBookControls.kt`, `LoopIcons.kt`. The neutral mark is an 8-unit ring with a 1.5-unit stroke and an 8-unit gap. The short filled-dot helper in loop.css does not draw that variant.

The fixed frames sit below 48 and 28 units of status area respectively. The 540-wide book and filter panels clear it by another 12 on tablet. Phone book and filter sheets start 4 below it. Bodies scroll between the header and foot. The series reading pill sits 12 above the dock. I checked paths, markup, state changes and layout arithmetic offline. I could not open a browser, so actual wrapping, scrolling, focus and visual fit still need a rendered check.
