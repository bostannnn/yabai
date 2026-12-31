# Reading status · Round two

**My pick is B.** The same control can answer “Where did I leave this?” and “How do I change it?” On a series it also says which issues will change. Finishing a book costs one more tap. In return, the book keeps its progress row, the series keeps its grid height and multi-select can go straight to the choices.

Open [Library](library.html), [Series](series.html) or [Family](family.html) from disk. Compare shows A and B together. Choose a single drawing to see a tablet at full size. The phone is 412 × 892 and the landscape tablet is 1280 × 800. Both have Graphite and Paper. On the phone, Small shows all five examples at once. Large shows the bylines and percentages.

- **Library** starts with the pile folded on the phone and open on the tablet. Try Book actions, Multi-select, Rows, Book and Lists. In this sketch a click on ⋯ opens the actions directly. In the app, hold ⋯. The Rows example uses search results, which already show progress. Lists shows a collection with its phone header folded.
- **Series** opens More. Choose Drop, read issue 2, then open More again. Issue 3 is still dropped. Mixed gives a second starting point with one active issue and one on hold.
- **Family** puts B's reference sheet beside the changed Book. Try the status beside 42%, the reference control and the count bars. The two controls change the same book. The reference rows and counts are fixed examples.
- Choose **Kavita** or **Local** to see two manual choices. Local has no issue browser. Changing the source starts a fresh example. Reset example restores the page. Changes stay on this page and update both drawings. Reading is simulated. Other tools such as downloading and sorting are context only.

## What Android draws today

Checked the Kotlin sources on 31 December 2026. File names below are in `feature/library` unless another module is named.

| Where | Source and behavior |
| --- | --- |
| Book and issue details | `LibraryBookPage.kt` builds `bookPageActions`. The first round `LoopActionKey` says Mark finished with Finish, or Mark unread with Redo after completion. Download or On device and Add to list follow when available. `LibraryBookPageModel.kt` also permits Mark unread at the end of the percentage row for positive unfinished progress. It supplies the date or Finished and Start reading, Continue, Read again or Show issues. The details bar uses the saved fraction. `LibraryReadAgain.kt` distinguishes the primary reread action from opening details. |
| Grid ⋯ | `LibraryScreen.kt`, `menu/LibraryItemMenuButton.kt`, `LibraryItemPageButton.kt`. Tap for details, hold for Book actions. The sheet has a 64-wide cover and a byline with Unread, a percentage or Finished. It offers Book details, Read or Show issues, the shared book actions as settings rows, then Select where offered. Only the applicable mark key is inherited here. The extra progress-row reset belongs to details. A long press on the jacket starts selection. |
| Series and More | `LibrarySeriesHeading.kt`, `LibrarySeriesRead.kt`, `LibrarySeriesNext.kt`, `LibrarySeriesGrid.kt`, `LibraryHeader.kt`, `LibraryReadPill.kt`, `LibraryTopBarControls.kt`. The heading and phone Read button follow the next issue. It gets Up next or Reading · 40% in place of its ordinary caption. A completed series says All 3 read and Read issue 1 again. Unread first is an order. Download sits in the phone heading and tablet More. More offers sort, Select books, import and refresh where available. **There is no direct series mark action.** The source gate in `core/model/DomainModels.kt` excludes series containers. Individual issues and selected books have actions. |
| Selection | `LibraryTopBarControls.kt` places Close, the count and Select all above the grid. Add to list, Download and More sit below. More opens Selected titles, up to four jackets and two divided `AppMenuItem` rows, Mark finished with Check and Mark unread with History. `LibraryGridCoverCard.kt` moves picked art to 94% inside a 3-unit ring. A 30-unit check at top right **selects** the book. |
| Grid art | `LibraryCoverActionCard.kt`, `LibraryGridCoverCard.kt`, `LibraryWindowBadges.kt`, `LibraryDerivedStateComputer.kt` and `feature/library-covers/{BookCover,LibraryCover,LibraryReadStatusBadge}.kt`. One mark sits 6 in from the printed bottom start. The renderer prints issue count first, then download. It speaks Read and rating. **An ordinary finished Library book has no painted tick or full strip.** The optional Fade read books setting reduces its image to 42% opacity. It defaults off in `LibraryBrowsePreferencesStore.kt`. A series receives a finished summary when every issue is complete. |
| Grid text and bars | `LibrarySupport.kt`, `LibraryCatalogCaption.kt`, `LibraryGridConfiguration.kt`, `LibraryGridCoverCard.kt`. A partial book gets a 3-unit strip and percentage, or a page where length is unknown. Tiny and Small omit a redundant printed percent and keep the spoken value. Never started, just opened and completed books have no progress strip or percentage here. A completed rating can appear in the caption. Pages sorting replaces progress with length. The written [LibraryHome](../../system/project/components/LibraryHome/README.md) also reserves the cover foot for a finished score. The current Android badge code paints only count or download. |
| Rows | `LibrarySearchResults.kt` uses `AppBookRow` with a 42-wide jacket, author and Finished or “19% read”, silent before starting. The trailing arrow becomes a selection check when picking. `RecentSearchCovers.kt` prints a percentage for progress. `tags/LibraryTagSortSheet.kt` uses a 40-wide jacket with a tag byline and no read badge. The status has no separate trailing row there. |
| Opened lists | In `feature/lists`, `UserListBookTile.kt` and `UserListPage.kt` put a **24-unit finished check at top right**, 8 in, and fade the tile to 70%. Selection replaces it. The supporting line includes Finished, a page or a percentage. A series keeps its issue count. The dedicated Finished list omits the redundant check, fade and state. `UserListEditor.kt` and `ListsParts.kt` use book rows for editing and search, with order or list details. `ListBooksHeading.kt`, `ListNarrowing.kt`, `FinishedBooks.kt` and `SmartListRuleSheets.kt` cover Hide finished, filters, Finished and status rules. |
| Reading state, pile and Filters | `LibraryProgress.kt` and `LibrarySupport.kt` classify Not started, In progress and Finished. The first page or less than 1% normally counts as unopened. An explicit finish or an allowed inference at 99.9% counts as complete. `LibraryPileModel.kt` uses a full fraction and Read for completion, saved position while reading and next-book wording for successors. `LibraryFoldBar.kt` opens In progress. `LibraryGridHeading.kt`, `LibraryFilterSheetModel.kt`, `LibraryFilterOverviewSections.kt` and `LibraryAppliedFilters.kt` supply the heading, count bars and chips. |
| Shared kit | `core/ui-components` supplies `LoopBookControls.kt` (47-unit keys and progress), `AppProgress.kt` (reading strip), `LoopCoverMark.kt` and `LoopCoverLabel.kt` (dark 6-radius ground with white ink), `AppBookRow.kt`, `AppSettingsList.kt`, `AppMenu.kt`, `LoopOptionRow.kt`, `LoopCatalogControls.kt` (count bars and filters), `LoopMenu.kt` and `LoopIcons.kt`. These hosts draw the family's actions and values. The feature chooses the words and eligibility. |

## A · Keep the actions

Reuse the host's own key or row. Put on hold uses Pause, Drop uses StopY and Resume uses Play. Show the applicable actions together with Mark finished and Mark unread. On details the reset link still sits beside progress. The extra keys force Download and Add to list onto another line on a started book. More and Selected titles grow taller too.

Use the existing Library cover slot for a check, pause or stop. **Printing a completion check here is the small change**, borrowing the Lists convention. The issue count and download keep priority, followed by any reserved score. When occupied, use the caption and spoken state. Preserve the partial strip and saved percentage. Use the same plain text position as Finished in a row. Lists keeps its existing top corner. Only finished art follows the fade setting. No status pill.

## B · One status control

**ReadingStatusGlyph** maps Not started to an empty ring, In progress to Book, On hold to Pause, Dropped to StopY and Finished to Finish. Only the empty ring needs a new path. A check at the opposite edge of a menu or count band indicates selection. Mixed describes different values in a group and has no sixth glyph.

**ReadingStatusPicker** puts that glyph, the current word and Down in a single target. Its anchored LoopMenu lists five choices, checks the current one and applies a tap immediately. The same control replaces the mark key and reset link on Book, both mark rows in Book actions and the status actions in series More. In selection it replaces the bottom More button, saving the intermediate Selected titles sheet. The lower cover mark, byline and Filters use the same paths. Counts and checks stay visible. A list's status moves to the same lower corner, leaving selection at the top.

**Cost.** Mark finished and Mark unread take two taps instead of one on a started book. The changed Book keeps the picker beside the percentage, opens at the chosen value and has no Save step. Continue is still one tap. The five marks add visual noise to unread-heavy grids, especially at Small. Keep one white glyph in the existing dark slot, preserve badge priority and announce the state with progress. B also needs a shared source-aware picker, mixed-selection counts, keyboard and screen-reader behavior, and changes to both apps' existing hosts.

### Scope in both drawings

- **Star Courier · 2 started, unfinished issues.** Count the whole series, including issues hidden by filters. Issue 1 is finished and stays untouched. Exclude unopened issues too. This proposed shortcut applies every choice to that same group. To reset a completed issue, use its own menu or select it explicitly. Hide the shortcut when the group is empty. Where a choice would affect fewer books, show its count. The B menu counts changes beside each option.
- **BookOrbit** illustrates five states. A offers hold and drop for started, unfinished books and Resume for books set aside. B lets an explicit single-book or selection choice set any of the five values. A status never invents a page. On hold and Dropped keep the place, file, lists and history. Resume returns to In progress. Not started resets the place. A completed book shows 100% in the example.
- **Kavita and Local** offer only Finished and Unread as manual changes, with no collection workaround. A percentage can still show measured reading progress between them. The book remains readable. Local has no server download key. These are design examples, not claims about server write behavior.

### Still open

How should a collapsed series count when its only started issues are a mix of On hold and Dropped? I would count it once under On hold and keep the exact values inside. The sketch shows Mixed in the group control. I would keep Grimmory’s “Won’t read” separate until its meaning is confirmed. A late position update should preserve a manual choice. These behaviors need a server check.

## First-round references

### [Book](index.html)

**A · Put the menu beside 42%.** The current progress row says when the book was last read. Use that space for “In progress” with a down arrow. The menu offers **Put on hold** and **Drop**. After either choice, put the neutral ring and state there, with the same arrow. Offer **Resume** and the other state. Keep Mark unread at the end, the progress line, and the three keys below it. B exposes both actions as settings rows. It takes two extra rows on every started book.

Resume changes the status without opening the reader. **Continue · page 116** opens the saved place. Reading on resumes the book too. The sketch skips the reader and shows the return to details. Looking at details, opening and closing without reading, or receiving an old position should leave the choice alone. Drop is reversible and keeps the file, lists, page and reading history. No warning colour.

### [Filters](filters.html)

**A · Keep the count bars.** Keep Not started, In progress and Finished in their current order. Add On hold and Dropped on a second line on the phone. All five fit across the tablet sheet. Use the same denominator on both lines. Keep counts and checks visible and let the whole band toggle. At large text use the kit's stacked layout. B uses the wrapping facet buttons. A check replaces the selected number there.

The example has 47 not started, 31 in progress, 36 finished, 4 on hold and 2 dropped. The last two together show 6 of 120. Within status, either pick matches. Other sections narrow the results. Keep zero counts in place and dim unavailable choices. Keep Clear all and the pinned foot. Save as list should preserve both values.

**Use the existing chips.** A lone In progress or Not started still names the view. Finished, On hold, Dropped and multiple picks show removable chips under the joined commands, with the applied count on Filter. Tap the word to edit, × to remove one. The row scrolls sideways. Picking a filter covers the pile. Clearing the last one brings it back. The folded bar itself keeps only its existing pile count.

### [Pile](pile.html)

**A · Keep one way into In progress.** Before shows 33 active titles. Hold one and drop a different one and the chip reads **31 in progress**. The phone shows the pile glyph and **31** even when folded. The position is **1 of 31** here. Two titles already set aside on a server would also leave the count on sync. Adding the feature alone changes no count.

Compare **Heading menu**. B puts two more shortcuts there. I prefer Filter as the way back to those books. The pile needs no extra link or shelf. Keep the chosen library, the one-card rule for a series and the existing one-book and empty cases. The example has no extra reading-order card. In All titles an unopened successor can still add one to the position alone. Inside a chosen library the chip still counts every eligible card.

### [Offline](offline.html)

**A · Keep a Waiting line until the server accepts the change.** Apply the choice to the book, filters and pile immediately. Keep its saved page. The example is downloaded, so Continue still works. The neutral row says “Saved here. Will sync when online.” Change the status again while waiting and send the latest choice. Switch to Synced to remove the row without moving the book back. B shows a short toast. It disappears even if the change is still waiting.

Use the same waiting treatment for a series, counting only outstanding books. On a permanent rejection, use the existing failed-change path and retry control. Waiting is a sync condition, never a sixth reading state. The sketch simulates both outcomes of the Waiting / Synced switch, with no storage or real sync.

## System pages affected by a decision

[System reference](../../system/project/components/) only. No system files, generators, prototype or app code changed.

| Page | Proposed change |
| --- | --- |
| LibraryHome, AppMenu, AppSettingsGroup | Document Book, Book actions, issue and series scope, option rows, selected books, cover priority, fade and progress. A adds direct actions. B replaces the mark controls and the selection's More path. Keep file and list actions. |
| ListsScreen, AppBookRow, AppSearchPanel | Show the byline variants, list corner rules, conflicts with selection and the Finished-list exception. Keep search arrows and the two-line title allowance. Tagged books needs no new trailing pill. |
| LibraryFilters, LoopCountBands | Keep the accepted bars and shared total. Document the existing bands as a kit page and their five-value wrap. B adds a glyph beside the label. Keep filter chips and the pile's 31 in progress. |
| LoopMenu, new ReadingStatusPicker and ReadingStatusGlyph pages for B | Specify 48-unit choices, one current check, counts, mixed values, two-choice sources, focus and dismissal. Extend LoopCoverMark content and the glyph slot on LoopMenuChoice. Reuse existing colors, shadows and radii. |

## Checks and boundaries

I read the Android sources and system pages and compared the current local motion Library at both sizes. I rendered the seven sketch pages from disk in offline headless Chrome. I checked both palettes and frame sizes, control and sheet bounds, picker choices, local images, changes across drawings, multi-select, mixed series and saved progress. I also tried pointer selection, arrow navigation and Escape focus return. The status bar reserves 48 units on the phone and 28 on the tablet. Only the back color goes behind them.

I did not run the native apps, verify touch or assistive technology on hardware, or test real persistence, sync or server support. The sketches use invented fixtures and local assets. The original Book, Filters, Pile and Offline pages remain first-round comparisons. Their background grids still illustrate that round.
