# Parity checklist: library, shelves, covers and navigation

First pass from a read-only survey of the Android code on 2026-12-06. It may be wrong or incomplete in places:
the slice that ports an area re-reads the owning Kotlin module and corrects this file. Tick a line only when it
is verified on the phone. `(inferred)` marks what the survey did not read directly.

**Stump is removed (2026-12-11, line 63).** The servers are Kavita and Grimmory. Lines below that name Stump are kept as written: read "Kavita/Stump" as Kavita, and a Stump-only line is void. A stored Stump row (catalog, download, shelf, journal, preference) is hidden and kept on disk by the unknown-source guard, with no crash.

I read the four modules, the library classes in `app/`, the core model they rely on (`core/model/.../LibraryFilters.kt`, `LibraryFilterPanels.kt`, `LibrarySeriesRoots.kt`, `LibrarySearchMatches.kt`, `DomainModels.kt`), the plan docs, the design READMEs and the test names. Nothing was run or changed. Paths are relative to the repo root. Abbreviations: `FL` = `feature/library/src/main/java/com/example/unifiedreader/feature/library/`, `FS` = `feature/library-shelves/src/main/.../feature/library/shelves/`, `FC` = `feature/library-covers/src/main/.../feature/library/covers/`, `FN` = `feature/navigation/src/main/.../feature/navigation/`, `APP` = `app/src/main/java/com/example/unifiedreader/`, `CM` = `core/model/src/main/kotlin/com/example/unifiedreader/core/model/`.

**HOME_SHELVES_PLAN.md is out of date.** The app does not call Kavita On Deck or Stump keepReading/onDeck. Its shelves are worked out on the device from local progress. Grimmory shelves and magic shelves are used only by the Lists feature (`APP/GrimmoryShelfClientAdapter.kt`, `APP/GrimmoryMagicShelfClientAdapter.kt`).

## Library structure per source
- [ ] **Kavita and Stump top level:** the grid shows standalone items plus one series tile per series, built from the issues by series key. Grimmory and Local show their books flat. — `CM/LibrarySeriesRoots.kt`, `FL/LibrarySourceIndex.kt`
- [ ] **Tapping a tile:** a Kavita/Stump series tile opens the series screen (it sets the selected series key). Any other item opens the reader: a local file directly, a downloaded server file after a progress sync when online, otherwise streamed. — `APP/AppReaderCoordinator.kt` (`onItemSelected`)
- [ ] **Switching source** clears the open series, the selected item and the reader. — `APP/AppReaderCoordinator.kt` (`onLibrarySourceSelected`)
- [ ] **Back order:** close the reader first, then leave the series (Kavita, then Stump), then clear the selected item. — `APP/AppReaderCoordinator.kt` (`onBackPressed`)

## Home: reading card and shelves
- [ ] **Three shelves**, computed from the selected source's items and their progress:
  - In progress (`continueReading`): unfinished items that are not "just started", newest last-read first, ties by higher progress.
  - Up next (`nextInSeries`): comics only. The first issue with no progress record after an issue you have touched, one entry per series, newest activity first.
  - Finished (`recentlyFinished`): complete items with a last-read time above 0, newest first.
  - No caps on the shelf lists themselves (tests check this). — `FS/LibraryShelvesStateComputer.kt`
- [ ] **"Complete"** means finished, or progress ≥ 0.999. **"Just started"** means not finished and under 1%, or on page 1 of more than one page. **"Activity"** means a last-read time above 0, any progress, or finished. — `FL/LibrarySupport.kt` (`ItemProgressSummary`), `FL/LibraryProgress.kt`
  - 2026-12-26: **one reading status** (`readingStatus()`, `seriesReadingStatus`). Never opened or just started is Not started, complete is Finished, the rest is In progress. The shelf, the heading's menu, Filters, smart lists, a list's own filters and Stalled all ask it. Checked against the Kotlin by `LibraryReadingStatus.json`.
- [ ] **Series keys for Up next:** Kavita and Stump use their own series group key. Grimmory and Local use `libraryId::lowercased comic series`. — `FS/LibraryShelvesStateComputer.kt`, `FL/LibrarySeriesContinuationResolver.kt`
- [ ] **Reading card** for the most recent In-progress item: overline "Continue reading · yesterday", title, then "author · Chapter 4 of 6" (or "Page 5 of 8"), a bar split at chapter starts or short-comic pages (drawn whole past 30 pieces), and "47% · 25 min left". The time left comes from journal reading pace. Tapping the card continues; its ••• opens the book page. — `FL/LibraryReadingCard.kt`, `FL/LibraryReadingCardModel.kt`, `FL/LibraryReadingCardText.kt`, `APP/LibraryRoute.kt`
- [ ] **Reading-order card:** when a reading order is under way, the card shows its next book instead, e.g. "Next in X · 7 of 14", "Then …", with a Read/Continue label. — `FL/LibraryItemActionContext.kt` (`LibraryReadingOrderCard`), `FS/LibraryShelvesZone.kt`
- [ ] **Tabs:** pill tabs In progress / Up next / Finished with whole-shelf counts.
  - A tab with 0 items is hidden.
  - In progress is hidden when the reading card holds its only book; its strip leaves out the card's book.
  - 2026-12-13 (slice 72): on the iPhone the strip keeps the card's book (a reading-order card beyond twelve takes the last slot) and the tab shows with only the card's book, by the user's choice (Decisions). Eligibility unchanged. Not ticked: phone.
  - The selected tab is remembered per browse context.
  - "See all" sits at the end of the tab row.
  - — `FS/LibraryShelvesSections.kt`
- [ ] **Strip:** up to 12 cards, scrolling sideways. Covers for the first 4 of each shelf are prefetched. Every strip has the same height, so switching tabs never moves the grid. Each card: cover with a progress bar, title, a second line, and a meta line ("47%", "After <current issue>", or "3 days ago" within a week, then "17 Oct", with the year if it isn't this year). — `FS/LibraryShelvesSections.kt`, `FS/LibraryShelvesText.kt`, `FS/LibraryShelvesCards.kt`
- [ ] **Layout:** at 6+ grid columns the card sits beside the tabs (2 of 6 columns, bottoms aligned) and the strip's covers are always Small (96). Below that, the card spans the full width above the tabs, 24 apart. — `FS/LibraryShelvesZone.kt`, `FL/LibraryReadingCard.kt` (`readingCardBesideWidth`)
- [ ] **When the shelves show:** only on a source's home, with no search and not inside a series, and only if there is content or a load in progress. While loading, a placeholder of the same size keeps the space. The shelves also hide while Filters is docked open. — `APP/AppUiState.kt` (`shouldShowLibraryShelves`, `shouldReserveLibraryShelvesSlot`), `FS/LibraryShelvesTopSlot.kt`, `FS/LibraryShelvesPlaceholders.kt`, `FL/LibraryScreen.kt`
- [ ] **Stale shelves:** each server's last root shelves are kept and shown as "loading" while recomputing, but only if all their books are still in the catalog. — `APP/AppLibraryRetainedPresentations.kt`
- [ ] **Kavita cold start:** shelves can be computed from the database (progressed items plus their series siblings) before the full catalog loads. — `APP/AppLibraryShelvesInputResolver.kt`
- 2026-12-09 (slice 16): the reading card's model (overline, chapter or page line, the bar's segments, the generic-chapter rule), the reading-order card value and the series continuation resolver are ported into `FeatureLibrary`. Not ticked: the shelves are `feature:library-shelves`, the card is line 54.
- 2026-12-10 (slice 17): the shelves logic is ported into `FeatureLibraryShelves`: the three shelves and their series keys (with the computer's 12-entry cache), the tab counts, the tile texts (the relative "finished" label follows `DateUtils`' short style in the device locale, the date after a week) and the preview prefetch targets. Not ticked: the band, the strip and the layout are line 54.
- 2026-12-11 (slice 54): the reading card (title sized 26 to 20 before it is cut), the top slot and the shelves zone (tabs band, the strip of Small covers up to 12, placeholders spaced by the system: inset 20, 14 cover to text, grid-gap 16) are ported into `FeatureLibrary` and `FeatureLibraryShelves`. See all is a callback (line 56). Not ticked.

## "See all" shelf browser
- [ ] One screen for all shelves; tabs switch shelves in place. The tabs are the shelves with books, plus the open one even when it has emptied. The back arrow and Back work as usual. — `FS/LibraryShelfItemsSheet.kt`
- [ ] **Sort, per shelf:**
  - ShelfOrder, labelled "Last read" / "Shelf order" / "Recently finished" depending on the shelf.
  - Recent activity.
  - Progress (In progress only).
  - Title.
  - Series, Author (author falls back to writer) and Date added, each offered only if some book has that data.
  - Ties go to the original order. — `FS/LibraryShelfBrowserEntries.kt`
- [ ] **Layout, per shelf:** grid or list, plus the shared cover-size slider. Each shelf's sort and layout survive configuration changes. On a phone the options sit in the top bar; on wider windows, at the end of the tab row. — `FS/LibraryShelfBrowserOptions.kt`
- [ ] **Search** ("Search shelves") uses the library search ranking. The query stays while tabs switch and clears when See all closes; Back clears a query before leaving. — `FS/LibraryShelfBrowserTopBar.kt`, `FS/LibraryShelfBrowserEntries.kt` (`searchedBy`)
- [ ] **Empty states:**
  - Search: "Nothing matches "q"" with Clear search.
  - Per shelf: "Nothing in progress" / "Up next is empty" / "Nothing finished yet", with "Back to library". — `FS/LibraryShelfItemsSheet.kt`
- [ ] **Scrolling:** changing tab, query, sort, layout or size scrolls to the top. The bar shows its glass only once the content scrolls under it. Tiles slide in after a tab switch. — `FS/LibraryShelfItemsSheet.kt`
- 2026-12-10 (slice 17): See all's logic is ported into `FeatureLibraryShelves`: the shelf kinds and states, the tabs, the entries with search and every sort, the per-shelf view state with its saved form (the Kotlin's flat list of strings), and the browser prefetch targets. Not ticked: the screen, the bar and the scrolling are lines 54 to 56.
- 2026-12-11 (slice 56): See all is drawn as a page pushed in the Library tab on the iPhone (system bar with Back, the shelf's name and •••; the tabs; grid or `ShelfListRow` list after the system's row spacing). Correction for the iPhone: no embedded search field, the tab bar's search searches the open shelf, and Back still clears a query first. Not ticked: phone.

## Library grid
- [ ] **Order from the top:** optional large header (series name plus "3 issues · 1 read · 1 in progress"), then the shelves slot, then the filter row, then the grid. The summary line keeps its space while unknown. — `FL/LibraryHeader.kt`, `FL/LibraryScreen.kt`, `APP/LibraryRoute.kt` (`libraryHeader`)
- [ ] **Heading by the filter chips:**
  - "All books 1,474" / "All comics" / "All titles", by what the catalog holds.
  - It names the view: also "In progress 8", "Not started", "On this device" or a Kavita library. With other filters: "All books 304 of 1,474", "In progress 2 of 8".
  - With a search: "Results 2".
  - A tap opens the menu of views (2026-12-26). It is a filter, not a second state: no chip and no number on the Filter button. No menu in a search, in an empty library or while Filters choose books for a list. An empty view is grey. Kavita's libraries come after a line, by name, when there are two or more. — `CM/LibraryView.kt`, `FL/LibraryViewMenu.kt`
  - An empty view has its own words ("Nothing in progress"). — `FL/LibraryEmptyState.kt`
  - No count until the catalog has loaded.
  - No heading inside a series. — `FL/LibraryGridHeading.kt`
- [ ] **Cover sizes:** Tiny 70 / Small 96 / Medium 140 / Large 176 (default) / Huge 240 dp minimum width, adaptive columns. Old saved values 160 and 200 read as Large. Tiny hides titles. The size is one global setting (also used by See all). — `FL/LibraryGridConfiguration.kt`
  - 2026-12-13 (slice 71): on the iPhone the default is Small (96, three columns; `layout.md`); Large stays 176 and the image-variant threshold. No migration of the old default (it was never stored). Not ticked: phone.
- [ ] **Docked filters:** columns drop to keep cover width close to the undocked width, instead of stretching. — `FL/LibraryGridConfiguration.kt` (`libraryGridPresentation`)
- [ ] **Grid card:**
  - Cover with a progress bar (4 dp pill, 7 dp inset).
  - Read check badge; downloaded state.
  - Rating badge: "4.5" on finished items; on Kavita/Stump series tiles, "Avg 4.2" from rated issues (scale 1–10, halved).
  - Series tile: the issue count drives a stack — a pile for comics, two raised edges for books — and the line "22 issues".
  - "Fade read items" option (alpha 0.42).
  - Long titles marquee once.
  - ••• opens the book page. — `FL/LibraryGridCoverCard.kt`, `FL/LibraryCoverActionCard.kt`, `FL/LibraryRatingBadgeState.kt`, `FL/LibrarySeriesStack.kt`, `FL/LibraryReadStatusBadge.kt`
- [ ] **Series progress on root tiles:** a series tile shows Finished only when every issue is complete; otherwise no combined progress. Its reading status (for filters): Finished if all issues complete, In progress if any started, else Not started. — `FL/LibraryDerivedStateComputer.kt`
- [ ] **Tile titles inside a series:** "Issue 3 - Title", with a Kavita volume as "Volume 1"; mixed views include the series name; repeated series/number prefixes are dropped. — `FL/LibrarySupport.kt`
- [ ] **Placeholder cover** when there is no art: EPUB/PDF get a title cover (colour from the title, title plus author); CBZ/CBR with series and number get a series cover (one colour per series, large "#52" or "Vol. 4"); otherwise the title cover. Underscores become spaces. — `FL/LibraryCoverPlaceholder.kt`
- [ ] **Comics vs books:** comics have square corners, no spine and the app font; books have a bound look and a serif title. — `FL/LibraryCover.kt`
- [ ] **Cover shape setting:** "All the same" (crop to 2:3) or "As printed" (own aspect, clamped 0.5–1.0, bottom of the 2:3 slot). Global, used everywhere covers are drawn. — `FL/LibraryCover.kt`, `FL/LibraryBrowsePreferencesStore.kt`
- [ ] **Back to top button:** appears after 2 rows, or more than 240 px of offset. It animates up when within 80 items, otherwise jumps. — `FL/LibraryNavigationControls.kt`
- [ ] **Animations:** sort and filter changes animate covers to their new places, as long as the grid's identity (source/series) stays the same. The empty state fades in where the covers were. — `FL/LibraryScreen.kt` (`gridIdentityKey`)
- [ ] **Date added:** when the newest item changes, the grid scrolls to the top. — `FL/LibraryScreen.kt`
- 2026-12-09 (slice 15): the grid's logic is ported into `FeatureLibrary`: the catalog heading and its counts, the cover-size presets, the grid presentation and the adaptive columns (Compose's `GridCells.Adaptive` reproduced in pixels at the display scale), the back-to-top rule and the issue title helpers. Not ticked: the grid itself and its paging window are line 54, and nothing ran on the phone.
- 2026-12-09 (slice 16): the derived library state (source index with the Kavita and Stump series containers, display progress and ratings, page counts, facets, download availability, the visible-items sort and last-read rollups, the paged-grid branch, its two caches), the series header summary, the tile progress labels, the rating badges and the item cards' actions are ported into `FeatureLibrary`. Not ticked: the grid is line 54.
- 2026-12-11 (slice 54): the grid screen is ported (`LibraryScreen` with its owner `LibraryScreenState`: three Small columns at 393 points, tiles without ••• on the iPhone, the long-press context menu in the iPhone's order, the A–Z rail for Title, Author and Series and not while searching, back to top, the window badges, the header block); Filters, Sort and view and search are slots that line 55 fills. Not ticked: nothing ran on the phone.

## Sort
- [ ] **Modes:** Date added, Last read (default, not stored when default), Author, Title, Series, Number of issues, Pages. Stored per source. — `CM/LibraryFilters.kt`, `FL/LibrarySupport.kt`, `FL/LibraryBrowsePreferencesStore.kt`
- [ ] **What the menu offers:** every mode, except Number of issues only if some item has an issue count and Pages only if some item has a length — unless that mode is already selected. In practice this means Issues shows for Kavita/Stump and Pages where lengths are known (inferred from the data). — `FL/LibraryScreen.kt` (`librarySortModesAvailableFor`)
- [ ] **Comparators:**
  - Date added: newest first, unknown dates last.
  - Last read: newest first, then title. A series tile uses its newest issue's read time.
  - Issues: most first, then title.
  - Pages: shortest first, unknown last, then title.
  - Author: by surname, keeping particles van/von/de/da/del/der/di/du/la/le.
  - Title, Series: case-insensitive.
  - Stable on input order. — `CM/LibraryFilters.kt`, `FL/LibraryDerivedStateComputer.kt`
- [ ] **Pages sort caption:** the line under each cover becomes "212 pages", or "212 pages · 8 issues" for a series. A series' length is the sum of its issues' lengths (also used by the filter). An EPUB's length is never taken from its reader, which counts screens, not printed pages. — `FL/LibraryPageSort.kt`, `FL/LibraryPageCounts.kt`
- [ ] **Inside a series:** no sort control. Issues are always in natural volume+issue-number order (numbers compare as numbers), falling back to title. In a search there, relevance comes first with issue order as the tie-break. — `FL/LibraryBrowseItems.kt`, `APP/UnifiedReaderScaffold.kt` (`showSortControl`)
- [ ] **A–Z jump rail** for Title, Author and Series only, hidden while searching. Only letters present show; "#" (non-letters) comes first. Tap or drag; the current letter is highlighted. — `FL/LibraryNavigationControls.kt`, `FL/LibraryScreen.kt`
- [ ] **Options menu sections:** "Sort by", then View: cover-size slider (the grid follows live and the menu stays open), Fade read items, Cover shape. — `FL/LibrarySortControls.kt`, `FL/LibraryBrowseControls.kt`
- 2026-12-09 (slice 15): sort labels, the per-source sort with its default left unstored, the page-count captions, the canonical issue order and the A–Z section model are ported into `FeatureLibrary`. Not ticked: the menus and the rail are lines 54 and 55.
- 2026-12-11 (slice 55): Sort and view is drawn as the iPhone's half-height sheet (Sort by, Cover size with five stops, Fade read books, Cover shape); a sort pick closes it, the view controls keep it open. The rail and menus are now all ported. Not ticked: phone.

## Filters
- [ ] **Panels per source (default order):**
  - Kavita/Stump: Library, Reading status, Language, Format, Location, Genre, About(Tag), Series, Set in, When, Publisher, Pages.
  - Grimmory: the same plus Mood and Author.
  - Local: Library, Reading status, Format, Location, Author, Series, Pages.
  - Users can reorder or hide panels per source (Settings › Filter chips). Hiding a panel clears its picks. Newly added panels get merged into a saved order. — `CM/LibraryFilterPanels.kt`, `FL/LibraryBrowsePreferencesCodec.kt` (`libraryFilterPanelsWithNew`), `FL/LibraryBrowseStateCoordinator.kt`
- [ ] **Matching logic:** within a section, OR; across sections, AND. Set in: a country matches its cities. When: a pile ("1800s") matches its era tags. Location is Local if the item was imported or downloaded, else Server. — `CM/LibraryFilters.kt` (`applyLibraryFilters`)
- [ ] **Counts:** each section's values and counts come from the items every other section's picks leave. A picked value the data no longer has still shows, at 0. — `CM/LibraryFilters.kt` (`buildContextualLibraryFilterFacets`), `FL/LibraryFilterSheetModel.kt`
- [ ] **Filter row:** a Filters chip with a badge of how many values are applied, one chip per value (its × removes only that value), then the sort chip. Tapping a value chip opens Filters at that section. — `FL/LibraryFilterRow.kt`, `FL/LibraryAppliedFilters.kt`
- [ ] **Sheet vs dock:**
  - Below Expanded width: side sheet, or bottom sheet on phones, with "Show N books", Save as list and Clear all.
  - Expanded: a 400 dp docked panel, with no Show button. The Filters chip toggles it, and docked-open is remembered across launches. — `FL/LibraryFilterSheet.kt`, `FL/LibraryFilterDock.kt`
- [ ] **Header:** "Filters", "Showing 72 of 1,474". **Find** field ("Find a place, tag, mood or author") matches word starts across sections, picked first. — `FL/LibraryFilterSheet.kt`, `FL/LibraryFilterSectionsModel.kt`
- [ ] **Section forms:**
  - Library / Reading status / Mood: tiles. Past 6 libraries: the top 5 plus "N more".
  - Language / Format / Location: check rows.
  - Genre (10) / About (8): top chips plus "All N".
  - Author / Publisher: letter grid (Cyrillic first) opening a full page at that letter.
  - Series: cover stacks, top 8, "41 · 12 read".
  - Set in: top 6 places with share bars; a picked country lists its cities.
  - When: a timeline of piles plus named periods placed by year.
  - Pages: Short <150, Medium 150–299, Long 300–499, Very long 500+. Tapping builds a span with no holes. "Exact pages" opens a range slider on uneven stops 0/100/300/1,000+ with a histogram, From/To digits (max 5) and "Include unknown length".
  - — `FL/LibraryFilterSheetModel.kt`, `FL/LibraryFilterOverviewModel.kt`, `FL/LibraryFilterOverviewSections.kt`, `FL/LibraryFilterFacetPage.kt`, `FL/LibraryPageRangeModel.kt`, `FL/LibraryPagesFilterSection.kt`
- [ ] **Which sections appear:** a section with no values is hidden. Library, Format, Location and Language are hidden with only one value unless something is picked. Library is hidden when no library titles are known. Group headings ("Which books", "What kind", "Who, where, when", "Length") show only where a group has 2+ sections, and disappear entirely if a custom order splits a group. — `FL/LibraryFilterDefinitions.kt`, `FL/LibraryFilterSheetModel.kt`
- [ ] **Tags settings (Settings › Tags):** per source, each tag can be routed to Set in (place, with a region) or When (era), otherwise About.
  - The app guesses and never applies a guess itself; there is "Accept all".
  - Server "Locations" are always places.
  - The Tags row says "N tags to check" / "N new tags". — `FL/tags/*`, `APP/AppLibraryTags.kt`
- [ ] **Save as list** turns the picks into a smart list.
  - List modes give Filters a custom title and buttons ("New smart list", "Save changes" / "Discard"), plus "12 match now · 8 before".
  - The library's own filters are restored after a list mode ends.
  - — `FL/LibraryFilterSheet.kt`, `APP/AppListLibraryModes.kt`, `APP/AppLibraryBrowseController.kt`
- 2026-12-09 (slice 15): the filter logic is ported into `FeatureLibrary`: per-source panels with a new panel put back at its default place, the sheet, overview and section models (chips, facet pages, Find, timeline, length buckets, places), the page-range slider and its parsing, the applied-filter chips and counts, the tag settings model and the tag-choice store over the database. All Kotlin tests of these files run in Swift. Not ticked: every sheet and page is line 55.
- 2026-12-11 (slice 55): Filters is drawn as the iPhone's full-height sheet (Show N books pinned, Save as list beside it, facet pages and Exact pages inside the sheet with Back); the applied chips row, the Filters chip's count, the Settings tags page and the tag sort sheet are drawn. Correction: on the iPhone Filters' Set in, When and Find values take a tag-sort long press (the `LibraryTags` guideline; the Kotlin has none), and a grouped value offers it only when it stands for exactly one real tag. The docked panel is not drawn on the iPhone. Not ticked: phone.

## Search
- [ ] **The bar's field:** "Search <source>" or "Search <series>", centred. A tap opens a search panel growing out of the field. — `APP/LibraryTopBar.kt`, `APP/LibrarySearchPanelHost.kt`, `FL/LibrarySearchPanel.kt`
- [ ] **Panel contents:** a hint, tag suggestions, up to 50 "Books" rows (cover, author, the description/tag snippet with matches marked, read state "Finished"/"12%"), "Show all N in All books", and "No books match "q"". — `FL/LibrarySearchPanel.kt`, `FL/LibrarySearchResults.kt`
- [ ] **How the panel is left:** Cancel/outside/Back restores the query from when it opened. Picking a book opens it and restores the query. Show all keeps the query on the grid ("Results N"). Picking a tag applies that filter and clears the query. — `FL/LibrarySearchPanel.kt`, `APP/LibrarySearchPanelHost.kt`
- [ ] **Ranking:**
  - Text is NFKC-normalised, lowercased, and ё is treated as е.
  - Tiers: 0 = exact phrase in title/series; 1 = word-prefix sequence; 2 = all tokens in primary fields; 3 = in author/secondary; 4 = in description, format, volume/issue, publishers/genres/tags/languages.
  - Ties by label, then input order.
  - Search results ignore the sort. — `CM/LibraryFilters.kt` (`applyLibrarySearch`), `FL/LibraryBrowseItems.kt`
- [ ] **Tag suggestions** ("Filter by" strip, e.g. "Set in Japan 96"):
  - Only from 2 characters on.
  - Rows: Set in / When / About / Genre / Mood / Your shelves.
  - Exact match first, then prefix, then most books; at most 6.
  - Computed off the main thread.
  - Not offered inside a series. — `CM/LibrarySearchMatches.kt`, `FL/LibraryScreen.kt`, `APP/LibraryRoute.kt`
- [ ] **Search state:** the query is kept per source in memory and not persisted (inferred: only filters and sort reach the store). Back clears a query before leaving the screen. — `FL/LibraryBrowseStateCoordinator.kt`, `APP/LibraryTopBar.kt`
- 2026-12-09 (slice 15): the result read-state label and the per-source query in the browse state are ported into `FeatureLibrary`; the search screen is line 55.
- 2026-12-09 (slice 16): the search panel host's rules (tag pool, placeholder, results for a blank query, what each way of leaving does to the query and filters) and `LibrarySearchPanelOutcome` are ported into `FeatureLibrary`. Not ticked: the panel and its controller are line 54.
- 2026-12-11 (slice 54): `LibrarySearchPanelController` was not taken by line 54 after all; it goes with the search panel to line 55.
- 2026-12-11 (slice 55): the search content is ported for the iPhone's full-screen search (field at the bottom, opened by the tab bar's search role; the host is line 46), with the panel's order and the four ways of leaving. Correction: the query has no debounce in the Kotlin; each edit goes through. There is no search field in the library's top bar on the iPhone. Not ticked: phone.

## Book page (detail sheet)
- [ ] **Container:** a side sheet, or bottom sheet on phones. It has a back stack: tapping a related cover pushes that book, Back steps back, × closes all. It closes if the item disappears. The top takes colours from the cover. — `FL/LibraryBookPage.kt`, `APP/LibraryBookPageHost.kt`, `APP/LibraryRoute.kt`
- [ ] **Text:**
  - Title: an issue's own title, else "Series #2"; a Kavita volume reads as its series.
  - Series line: "Neon Ronin · 2 of 3", or "N issues" for a series.
  - Creators.
  - Primary action: Show issues / Read again / "Continue · chapter 4 of 6" / "Start reading".
  - Progress line: "38% · read yesterday".
  - Description with HTML/Markdown stripped.
  - Genres and tags (tapping one filters the library).
  - Facts: Format, Pages, Chapters (EPUB), Language (as a name), Publisher, Published, Added.
  - — `FL/LibraryBookPageModel.kt`, `FL/LibraryBookPageAbout.kt`, `FL/LibraryBookDescription.kt`
- [ ] **Action tiles:**
  - Mark finished / Mark unread, plus a separate "Mark unread" under the bar when the book is started but not finished.
  - Download / Downloading.
  - Add to list.
  - At the bottom: "Remove from library" (imported files, with a confirm dialog) or "Remove download" (toast with Undo).
  - A partly downloaded series offers both Download and Remove download.
  - — `FL/LibraryBookPage.kt`, `FL/LibraryDeleteImportedItemDialog.kt`
- [ ] **Series reading settings:** Direction and "Open as" (reader mode), plus "In your lists". — `FL/LibraryBookPage.kt`, `FL/LibraryBookPageLists.kt`
- [ ] **Related rows:**
  - More in series: issue order, up to 12, with See all.
  - More by author (first author or writer): one per other series, by name, up to 12.
  - Similar: shares at least 2 genres/tags, most shared first, one per series, up to 8.
  - A book appears in only one row. Series tiles are compared only with series tiles.
  - — `FL/LibraryBookPageModel.kt` (`libraryBookPageRelated`)
- 2026-12-09 (slice 16): the book page's model (text, facts, dates and day counts, language names, plain-text descriptions, tag rows, read and file actions, related books, See all in series), the host's lookup and tag/series rules, and the description repository over `item_details` (30-day refresh, source-neutral; the Kavita and Grimmory sources come with their app targets) are ported into `FeatureLibrary`. Not ticked: the sheet is line 54.
- 2026-12-11 (slice 56): the book page is drawn as the iPhone's full-height sheet with its own stack of related books and the primary button pinned to its bottom; the series page wraps the library grid with the header hidden while a search is applied, as the Kotlin route. Not ticked: phone.

## Reading status actions
- [ ] **Where manual mark read/unread is allowed:** Kavita (not series tiles), Grimmory, Local (device only). **Not Stump** (deliberately disabled). — `CM/DomainModels.kt` (`supportsManualReadStatusAction`), `FL/LibraryBookPageModel.kt`
- [ ] Bulk "Mark finished" / "Mark unread" from the selection bar's •••, with one toast (e.g. "5 books marked as unread"). — `FL/LibraryTopBarControls.kt`, `APP/AppLibraryReadStatusController.kt`

## Multi-select and bulk actions
- [ ] **Entering and using selection:** long-press a cover to select. Only downloadable, not-currently-downloading items can be picked (in list mode, any item). The bar becomes: Close, "N selected", Select all, Add to list, "Download N", ••• (Mark finished/unread). Each action ends selection. — `FL/LibraryTopBarControls.kt` (`LibrarySelectionTopBar`), `FL/LibraryScreen.kt`
- [ ] **List-adding mode:** "Adding to "X"", "N picked", Done. A picked series goes in as its issues, in issue order. Done adds new picks and removes shown-but-unpicked list books. — `APP/AppListLibraryModes.kt`
- [ ] **Picks in the paged grid** survive their page being unloaded, and Select all covers the whole view. In the in-memory grid, picks no longer shown are dropped. — `FL/LibraryDownloadSelection.kt`
- [ ] **One-time tip** in the top bar's •••: "Long-press a cover to select books for download", shown until the first selection. — `FL/LibraryTopBarControls.kt` (`LibrarySelectionTip`)
- 2026-12-09 (slice 16): the download selection's reconciliation is ported into `FeatureLibrary`. Not ticked: the selection mode is line 54.
- 2026-12-11 (slice 54): selection is ported on the iPhone's terms: Select in a cover's long-press menu (book ticked) or in the top ••• (nothing ticked), the selection top bar, the actions in a bottom bar where the tab bar is (`hideTabBar`), each action ending it; leaving at once when nothing is selectable (non-paged path). Not ticked.

## Top bar, refresh, connection
- [ ] **Bar:** menu button (or back inside a series), the centred field, Downloads (with downloading/failed states), and •••: "Import a file" plus, on a connected server, "Refresh library". ••• shows a progress ring during any sync. The bar's glass appears only when scrolled. — `APP/LibraryTopBar.kt`, `FL/LibraryTopBarControls.kt`, `APP/AppLibraryRefreshState.kt`
- [ ] **Connection badge** in the field: "Offline" (neutral; a tap retries) or "Checking". Nothing when online or on Local. — `APP/LibraryTopBar.kt`
- [ ] **Auto refresh:** each time the library shows, Kavita and Grimmory refresh if their last sync was ≥ 15 minutes ago (also after a failed try). Stump and Local don't auto-refresh. Offline, unconnected or busy servers are skipped. Each server keeps its own timer. — `APP/AppLibraryAutoRefreshCoordinator.kt`
- 2026-12-09 (slice 16): `LibraryRefreshAction` and `LibraryRefreshTopBarState` are ported (values only); the state's rule over `AppUiState` waits for `AppCore`.
- 2026-12-11 (slice 54): the phone top bar's pieces (a leading slot for the source button, the Offline/Checking pill, Downloads and ••• with Import a file, Refresh library and Select, the ring while refreshing) and pull to refresh on a server's library are ported. Not ticked: the bar is assembled by the host (line 46).

## Empty, loading and error states
- [ ] **Priority:**
  - Search: "No books match this search".
  - Filters: "No books match these filters" + Clear filters.
  - Not connected: "<Source> isn't connected" + Connect.
  - Unreachable: "Can't reach <Source>" + Try again.
  - Empty: "Nothing here yet". On Local this offers Import a file and Connect a server; on a server, "Books added to X show up here after the next sync".
  - — `FL/LibraryEmptyState.kt`
- [ ] **Loading:** a pulsing 2-row skeleton while the source isn't loaded or local availability is pending. Unloaded paged rows get stand-in cells of the right size. — `FL/LibraryLoadingPlaceholders.kt`, `FL/LibraryGridPlaceholderCard.kt`
- 2026-12-09 (slice 15): the empty-state reason and its precedence are ported into `FeatureLibrary`; the drawn states are line 54.
- 2026-12-11 (slice 54): the drawn empty and loading states (grid skeleton, `AppEmptyState` with the reasons and actions) are ported. Not ticked.

## State retention and navigation back
- [ ] **Browse context key:** source + series/scope + query + sort + filters. Each key has its own saved scroll position, in memory, last 64 kept (LRU). — `FL/LibraryDerivedStateComputer.kt` (`buildLibraryBrowseContextKey`), `APP/AppReaderCoordinator.kt`
- [ ] **Restoring scroll:** wait while loading, load more pages until the saved index exists, give up if the view shrank. After a change of filter picks, a saved position above the "All books" row opens at that row instead. A drag cancels a pending restore. — `FL/LibraryScrollRestore.kt`, `FL/LibraryScreen.kt`
- [ ] **Instant re-show:** the last finished presentation of each view is shown at once when you return to it (another server, back from a series or the reader, back from Journal) while the recompute runs. It is not used if its shelves reference books no longer in the catalog. — `APP/AppLibraryRetainedPresentations.kt`
- [ ] **Cold start:** the last landing grid order is saved per source (up to 240 ids, debounced 750 ms) and imposed until the catalog loads, so nothing reshuffles. — `APP/ColdStartLibraryOrderStore.kt`, `APP/AppColdStartLibraryViewCoordinator.kt`
- [ ] **Screen transitions:** opening a series or See all slides forward, going back slides back, changing source fades through. — `APP/LibraryRoute.kt` (`libraryScreenTransition`)
- 2026-12-09 (slice 16): the browse context key and the scroll-restore decision are ported into `FeatureLibrary`. Not ticked: the screen hooks and the saved-position store are line 54.
- 2026-12-11 (slice 54): the screen's scroll reports, restore and `scrollToTopRequest` are ported into the screen owner, with the saved state as a `Codable` value. Not ticked: the per-context store the host keeps is line 46.

## Paging behaviour
- [ ] **Only the Kavita root view pages from SQL**, with no search, and either:
  - Last read / Date added sort, with content filters only (no reading status, location, pages, places, times or moods); or
  - Title / Author / Series sort with no filters at all, using an SQL-computed A–Z rail.
  - Everything else is sorted and filtered in memory.
  - — `APP/LibraryPagingFeature.kt`, `APP/LibraryGridPagingCache.kt`, `APP/RemoteCatalogRepositories.kt`, `LIBRARY_DB_PAGING_PLAN.md`
  - iOS (slice 23): the data side is ported (`DataRepository`, `LibraryGridRootsPaging`: the Paging 3 config made explicit, a single-use source per invalidation). The window driver (placeholders, `maxSize` 360, jumps over 180, prefetch) is the library screens' job (line 54). Kotlin's `orderedGridRootIds` uses title order for Author and Series, and filtered queries order Author and Series by title; both kept as they are.
- [ ] **Early badges:** visible cards' read, rating and download badges are worked out from a bounded early lookup and layered under the full recompute (the recompute wins). — `FL/LibraryWindowBadges.kt`
- 2026-12-09 (slice 16): the window badges (the prefix of 30, then the whole window, and the overlay of the recompute) are ported as a pure function. Not ticked: the window driver is line 54.
- 2026-12-11 (slice 54): the window driver is ported into `FeatureLibrary` as `LibraryGridPagingWindow` over a source protocol of its own (Room's offset keys, placeholders, prefetch, `maxSize` dropping, the jump, the refresh key `max(0, anchor - initialLoadSize / 2)` after an invalidation, one load task per window, the latest demand kept while a load runs). Not ticked: the adapter to `DataRepository`'s paging is line 45.
- 2026-12-12 (slice 33): the app side is ported into `AppCore`: the paging cache and eligibility, the library state
  assembler and recompute (grid, shelves and badges committed together, stale results dropped, the last presentation
  per view retained), the paged-window badges, progress summaries, cold-start order and the browse, read-status and
  refresh controllers. Not ticked: not wired until lines 38 and 46.

## Covers
- [ ] **Disk cache for server covers**, per source (`kavita-covers`, `stump-covers`, `grimmory-covers`):
  - The original is downloaded once.
  - A thumbnail is made per size: Grid 480×720, GridLarge 720×1080, GridExtraLarge 960×1440, Shelf 432×648, Detail 960×1440.
  - Thumbnails are scaled to fit, never cropped or enlarged, JPEG quality 95.
  - Thumbnail folders from an old version key ("-v3") are deleted on warm-up; legacy files are migrated.
  - — `FC/*`
- [ ] **Grid size → thumbnail:** larger grid cells use larger thumbnails. — `FL/LibraryGridConfiguration.kt` (`libraryGridCoverImageVariant`), `FL/LibraryCoverImageRequests.kt`
- [ ] **No pop-in while scrolling:** a resolved high-quality cover replaces the fallback only once scrolling stops (the latest one wins), unless promoted immediately. — `FC/VisibleLibraryCoverRegistry.kt`
- [ ] **Prefetch:** visible covers are prefetched, trailing items only when scrolling forward, 2 or 4 targets while scrolling, with 48/16 ms delays (96/32 ms while scrolling). A "cover generation" number restarts prefetch after a sync or a cache clear. — `FL/LibraryVisibleCoverPrefetcher.kt`, `FS/LibraryShelvesPreviewCoverPrefetcher.kt`, `FS/LibraryShelfBrowserCoverPrefetcher.kt`
- [ ] **Cover colours** for the reading card, book page and reader: decoded at 60×90, cached in memory (256 entries) and on disk (`cover_palettes`). The accent is the most saturated cluster with lightness between 0.22 and 0.78; a grey cover has no accent. — `FL/LibraryCoverPalette.kt`
- 2026-12-09 (slice 15): only the cover-image variant for a grid size is ported (`FeatureLibrary`); the image requests and everything else here are line 16 and later.
- 2026-12-09 (slice 16): cover request sizes and decode policy, preload and visible-prefetch targets with their delays, the placeholder's spec (palette by Java `String.hashCode`, word splitting, labels) and the cover palette (`coverSwatches` and the memory and file cache, same file format) are ported into `FeatureLibrary`. The image loader that feeds the palette, the drawing and the colour animation are line 54. Not ticked.
- 2026-12-10 (slice 17): all of `feature:library-covers` is ported into `FeatureLibraryCovers`: the variants and folder names, the per-source disk store (index, warm-up, legacy migration, prefix deletion, per-folder lock) with injected files and cache folders, the thumbnail over ImageIO and CoreGraphics (raw bounds, power-of-two sampling, fit without enlarging, JPEG 95), the resolver and the visible-cover registry as an `@Observable` class. Not ticked: the per-server cover code that uses it is lines 31 and 39 to 42, and the screens line 54.
- 2026-12-11 (slice 54): the cover view (`LibraryCover` through a cover image loader declared in `FeatureLibrary` and reached through the environment, retained image while a new one loads, As printed on the slot's bottom edge, read fade, badges, progress strip), the placeholder drawing and the visible-cover prefetch passes (rerun when the cover generation changes) are ported. Not ticked: the real loader is the app target's (lines 31, 45), and nothing ran on the phone.
- 2026-12-12 (slice 31): the cover coordination is ported into `AppCore`: the cover contracts (`RemoteCoverDataSource`,
  `SourceCoverAccess`), the shared server-cover repository over a driver, the cover controller (local, cached, fallback,
  de-duplicated fetches of four at a time, reset and refresh with the cover generation) and the bulk preload with its
  failure texts. Nothing drawn or wired yet (lines 33, 38, 46); the per-server drivers are lines 40 and 41. Not ticked.

## Navigation frame
- [ ] **Rail vs drawer:** the rail is used when the window is Expanded and not short in height; otherwise a floating drawer. Content keeps its state across the switch, and an open drawer closes when the rail appears. — `FN/SourceNavigationFrame.kt`, `FN/SourceNavigationRail.kt`, `FN/SourceNavigationDrawer.kt`
- [ ] **Destinations:** "Sources" lists the connected servers plus Local, in the user's order. "Add a server" shows while any server is unconnected. Then Lists, Journal, Settings (with an update badge). — `FN/SourceNavigationDrawer.kt`, `FN/SourceNavigationSources.kt`
- [ ] **Source order:** drag to reorder in Settings, persisted; missing sources are normalised back in. — `FN/DrawerOrderSettingsGroup.kt`, `FN/SourceNavigationPreferencesStore.kt`, `FN/SourceNavigationStateCoordinator.kt`
- [ ] **Connected servers at launch:** the last known set is recorded. Before sessions load, unknown servers count as connected if nothing was recorded. The startup source is the first in order that was connected last time, else Local. — `FN/SourceNavigationSources.kt`, `FN/SourceNavigationStateCoordinator.kt`, `APP/AppNavigationStateBridge.kt`
  - 2026-12-08 (slice 12): the source order store, the coordinator, the sources helpers and the destinations are ported into `FeatureNavigation` (logic only; the Settings page and the tab bar's source menu are lines 49 and 60). The phone has no rail or drawer (Decisions, 2026-12-07).
  - 2026-12-12 (slice 32): the app-side navigation and settings controllers and bridges (`serverSessions`,
    `navigationConnectedServers`, the active route restore with the keyed series selections) and the tags owner are
    ported into `AppCore`. Not ticked: not wired until lines 38 and 46.

## Settings that affect the library (persisted)
- [ ] Per source: filters, sort and filter panel order. Global: grid cell size, fade read items, cover shape. Defaults are not written. All stored in DataStore with a SharedPreferences snapshot for instant startup. — `FL/LibraryBrowsePreferencesStore.kt`, `FL/LibraryBrowsePreferencesCodec.kt`
- [ ] Docked-filters open state (`library_filters/docked_open`); selection tip (`library_tips/has_selected_books`); tag routing per source (database). — `FL/LibraryFilterDock.kt`, `FL/LibraryTopBarControls.kt`, `FL/tags/LibraryTagChoiceStore.kt`

---
- 2026-12-09 (slice 15): the browse preferences store and its startup snapshot are ported into `FeatureLibrary` over UserDefaults (`CoreCommon`), with the same suite and key names and the same base64url value encoding; the tag choices are in the database through `CoreDatabase`. Not ticked: nothing ran on the phone.

## (a) Android-specific pieces that need a different mechanism on iOS
- Room + Paging 3 for the Kavita root grid, including the SQL alphabet-rail offsets and the placeholder slots. Needs a Core Data/GRDB fetch-in-batches equivalent.
- DataStore plus a SharedPreferences startup snapshot (synchronous first read) → UserDefaults or a file.
- Coil image loading; Bitmap scaling and JPEG thumbnail writing; the app's cache directory.
- `rememberSaveable` / `listSaver` state (shelf tab, See all sort and layout, filter panel) → `@SceneStorage` or a view model.
- `BackHandler` and predictive back (clear query, then leave; See all; book page stack) → swipe-back and NavigationStack.
- Window size classes (Compact/Expanded, short height) for rail vs drawer, docked vs sheet filters, and phone vs tablet options placement → horizontal/vertical size classes.
- LazyVerticalGrid `animateItem` cover moves, a custom prefetch strategy (disabled), `snapshotFlow` scroll tracking → LazyVGrid / ScrollViewReader / onScrollGeometryChange.
- `DateUtils.getRelativeTimeSpanString` → RelativeDateTimeFormatter. `NumberFormat`, `Locale.forLanguageTag` language names → Locale APIs.
- Long-press to select; the vertical-drag A–Z rail gesture.
- Hilt DI; the cache-key identity boxes; Base64 context keys (an implementation detail).

## (b) Non-obvious rules found only in tests or comments
- In progress leaves out "just started" books (under 1%, or a comic on page 1).
- Up next counts an issue as "unstarted" only if it has no progress record at all (`isContinuationCandidate`).
- Finished items with no last-read time are left out of the Finished shelf.
- The tab counts are the whole shelf, even though the In-progress strip drops the reading card's book.
- A root series tile shows Finished progress only when every issue is complete. A partially read series counts as In progress for the reading-status filter. A series average rating appears only from rated issues.
- Recompute caches are keyed so that a progress-only change reuses the filter facets (performance; the port should keep facets cheap).
- Kavita EPUB length: chapters only. Grimmory EPUB: printed pages.
- Old grid sizes 160/200 map to Large.
- A picked series added to a list expands into its issues.
- A cover "palette" is never applied to the reading card box (it could match the background).
- Stump manual read status is deliberately disabled.
- Auto refresh is skipped for Stump because its sync reloads every series.

## (c) Could not determine
- Exact window-size breakpoints in dp (they live in `core/ui-components`, which I didn't read).
- Exact Downloads screen behaviour (out of scope).
- How Kavita reading lists and collections (`orderedItemScope`, "Kavita list" header) are opened. The Lists feature wasn't surveyed; within the library, an ordered scope keeps its own order and hides the sort.
- Whether the search query survives process death (inferred: it doesn't).
- Shelf ordering when last-read times are equal on the Up next and Finished shelves. Ties fall back to the catalog's input order (inferred from stable sorting).
- What drives "Number of issues" availability for Grimmory/Local (likely never offered there, inferred).
