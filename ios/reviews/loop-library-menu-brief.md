# Brief: the Library heading becomes a menu, and Finished gets its place (iPhone)

For a fresh Codex session, 26 December 2026. Slice 1 of `../docs/design/loop-system/motion/LIBRARY_BUILD.md`. Android has it.

```bash
codex exec -C ios -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o /tmp/lib-menu-code.md "$(cat ios/reviews/loop-library-menu-brief.md)" < /dev/null > /tmp/lib-menu-code.log 2>&1
```

**Rules.** This is a personal project. Load no skills from your own global instructions and use nothing outside this repository. Read `AGENTS.md`.
Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the
lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal.

**The specification** is the Kotlin. Read all of it, tests included, before you write:

```bash
git diff a1710b63..1fa7a460 -- ../app/src ../core/model/src ../core/ui-components/src ../feature
```

Then "Slice 1", "Slice 1 on Android" and "For the iPhone" in `LIBRARY_BUILD.md`, and in
`../docs/design/system/project/components/` the pages `LoopMenu`, `AppSectionHeading`, `LibraryHome` (The heading is a menu)
and `ListsScreen`. Port the words exactly. Leave out what is only Android's: the docked Filters button and detekt baselines.

## What to build

**1. One meaning of In progress.** `Optional<ItemProgressSummary>.readingStatus()` and `seriesReadingStatus` in
`FeatureLibrary/LibraryProgress.swift`, public. Replace every other version of the rule: `LibraryDerivedStateComputer`,
`libraryFilterReadingStatus` (delete it), `readingStatus(_:)` in `FeatureLists/SmartLists.swift` (delete it),
`LibraryShelvesStateComputer`, `librarySeriesSummary`, `UserListPageState`, `ListPageFilters`, `SmartListRuleSheets`,
`stalledList`. The derived state gets `readingStatusByItemId`, which reaches `LibraryScreenInput` the way the page counts
do, and `LibraryFilterFacetsState` counts with it. The book page's own `hasStarted` stays, as in the Kotlin.

**2. The view.** `CoreModel/LibraryView.swift` ports `LibraryView.kt`; ids compare as UTF-16, as everywhere.
`LibraryFilterFacetCounts` gets the last field `views` (in the Kotlin's order; not part of `isEmpty`).
Nothing new is saved: the view is read from the filters and written into them.

- `LibraryGridHeading.swift` ports the new `libraryGridHeading`, `libraryHeadingView` and the choices. `HeadingKey` in
  `LibraryScreenState` caches the heading: its key needs everything the new heading depends on (source, filters, the counts of
  the views, library titles, list mode).
- A pick calls `callbacks.onFilterStateChanged` with the choice's filters, and only if it isn't the one that shows.
- What the heading names has no chip and isn't counted on the Filter button (`appliedFilterValues`, the docked Filters'
  chips, the badge). `LibraryBrowseStateCoordinator.updateFilterPanels` keeps it when its section leaves Filters.
- The menu is there in Library only: not over search results, not while Filters choose books for a list, not for an empty
  catalogue. An empty view says so in its own words (`emptyViewCopy`), and kept filters don't explain an empty library.

**3. The menu in the kit.** `YabaiUI/LoopMenu.swift`, drawn as `LoopMenu`'s page says. The system's `Menu` was considered
and turned down: it draws Apple's font and can't put a count beside a name.

- Data in, so that only this file knows how it is drawn: a value type for a choice (title, count, selected, enabled, whether a
  line stands above it, action) and `LoopMenu(isPresented:choices:)` around the label. Build it on `.popover` with
  `presentationCompactAdaptation(.popover)`, as `AppMenu` does; share code with `AppMenu` where it is the same.
- Rows of at least 48, the count in the muted colour right after the name, a check at the end that keeps its place, 40% for a
  choice that can't be picked. Long names wrap to two lines, rows grow with the text size, a long menu scrolls. High Contrast
  and black follow the page. Sizes are tokens or `LoopLayout`/`AppLayout` values, none in a feature.
- `AppSectionHeading` gets the version that opens a menu: the muted arrow `KeyboardArrowDown` after the count, a touch target of 48 that
  doesn't move the words from the page's edge or the row's height more than it must. Lists and other pages keep the plain one.
- VoiceOver: the heading is a button and a heading with the label "In progress", the value "8" and the hint "Choose what
  shows". A row is a button with its name as label and its count as value, selected or dimmed. Identifiers: `library-view-heading` for the heading,
  `library-view-all`, `-in-progress`, `-not-started`, `-on-this-device`, `-library-<id>` for the rows.
- **Trap:** `libraryHeadingContent` puts two copies of the heading in a `ViewThatFits`. The menu and its state belong outside
  them, or the menu closes when the layout changes. Both copies are `fixedSize()`: a long Kavita library name would now push
  the commands off the screen. Let the name take two lines, then cut it, and never let it leave the page's margins. Test it
  with a render at the default and at an accessibility size, on a 375 wide page.

**4. The list Finished.** `FeatureLists/FinishedBooks.swift` ports `FinishedBooks.kt`; `UserListKind.Finished`,
`worksItselfOut`, `UserListIds.Finished`. It joins `ListCatalogBooks` (with the reuse of equal buffers that Stalled has),
`ListsCatalogData`, `orderedForScreen` and the open list in `ListsRoute`. It is the last of the reader's own lists in every
sort and is not shown while empty. **Trap:** `ListsCatalog.isFinished` must not count it, or it folds itself away; test all
three choices of "Finished lists".

- Its page: "Updates itself · every source", "14 books · 2 series", the stars first in each line, no "Hide finished", nothing
  greyed or checked, no "Finished" in the lines. Work the stars out only while it is open, and again when a rating or the
  catalogue changes, not with every update of the route.
- A tap on a series opens the series (`openBook` does that for a server with collections; test it for this list).
- Stalled and Finished are never named on a book's page, take no books by hand and have no Pin/Hide differences between them
  except where the Kotlin has one.
- Renamed: the fold "Finished" is "Read through", the setting "Finished lists" is "Lists you have read through".
- Counts use `appCount` where the Kotlin now does.

**5. Covers.** `tileLabel` returns nothing for a book that was only opened (`git show d5cfb3e7 05c2a916 -- ..`). Correct the
four checks that expect "Just started" (`LibraryTileProgressTest.swift`, `LibraryParityAddedTest.swift`).

**6. A catalogue to look at, and one app test.** You can't run these; Claude does.

- `YabaiApp/SyntheticLibrarySeeder.swift`: with the launch argument `-YabaiLoopViews` (debug builds on a simulator named "Loop QA …"
  only, next to `-YabaiSeedSyntheticLibrary 48`) Kavita gets two libraries ("Harbour Press" and "Night Comics", the second with
  comics), one comic series of four with every issue read, one book that was only opened (0.5%), and a rating on one finished
  Kavita book and one finished Grimmory book if the existing journal path allows it simply. Without the argument nothing changes.
- `YabaiUITests/LoopLibraryViewTests.swift`, one test `testLibraryViewsAndFinished`, in the manner of
  `LoopJournalListsWalkthrough` (same guard on the simulator's name, `attachScreen`, waits on state and no fixed sleeps
  beyond an animation): Library on Kavita; screenshot; open the heading; every row and its count, the selected one; screenshot;
  pick In progress: the heading, its value, the grid; no filter chip and no badge; open again and pick a Kavita library; All;
  switch to Grimmory and open the menu there; screenshot. Lists: Finished stands last among the reader's lists; screenshot;
  open it: stars, the series as one entry; screenshot; tap the series: its issues. Then Paper (through Settings, as an existing walk does it):
  the menu again; screenshot. Then relaunch with `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL`:
  the menu again; screenshot. Screenshot names: `home`, `kavita-menu`, `in-progress`, `grimmory-menu`, `lists`, `finished`,
  `paper-menu`, `large-menu`.
- Check the other UI tests for places that look for the heading as static text.

## Fixtures and tests

- `CoreModelTests/Fixtures/LibraryView.json` and `LibraryFilters.json` were just written by the Kotlin. Never edit them.
  Read the first with a new `LibraryViewFixtureTest.swift`, every function in it; the second needs `views` in
  `FixtureModelAdapters.swift`.
- `FeatureLibraryTests/Fixtures/LibraryReadingStatus.json`: the same for a book and a series. The target needs
  `resources: [.copy("Fixtures")]` in `Package.swift`.
- Port every changed or new Kotlin test: `LibraryViewTest`, `LibraryGridHeadingTest`, `LibraryProgressTest`,
  `LibraryTileProgressTest`, `LibraryBrowseStateCoordinatorTest`, `LibraryDerivedStateComputerTest`, `FinishedBooksTest`,
  `LibraryCountsAgreeTest` (the menu, Filters and a saved list agree on every count), `ListsBrowseTest`, `SmartListsTest`,
  `UserListBooksTest`, `AppListsCatalogDataTest`.
- Render tests for the closed heading and the open menu's rows in Graphite, Paper and High Contrast.
- Run the targets you changed, then the whole package once: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh`. Tests with
  waits can fail on a busy Mac: run such a group again with `--no-parallel` before you call it a fault. One preferences test
  fails inside your sandbox (`AGENTS.md`).

**Report** in `reviews/loop-library-menu-swift.md`, short: what you changed by area, the Kotlin tests ported and skipped with
the reason, every place where the iPhone differs from Android and why, questions, what only a simulator can show, the
commands and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
