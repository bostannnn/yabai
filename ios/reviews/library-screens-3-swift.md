# Slice 56 — library screens, part 3

2026-12-11. Implemented the book sheet, series page and See all browser in the existing targets. The required FeatureLibrary, FeatureLibraryShelves, FeatureLibraryCovers and YabaiUI test targets pass. The default full run stalled in unchanged DataLocal and was interrupted; all 24 targets were then run individually. DataLocal passes serially. The only failing target is CoreCommon's documented `UserDefaults.synchronize()` sandbox case. No simulator or phone validation is claimed.

## 1. Files created or changed

Paths are relative to `ios/`.

New files under `YabaiKit/Sources/FeatureLibrary/` (7):

- `LibraryBookPage.swift`, `LibraryBookPage+Views.swift`.
- `LibraryBookPageAbout+Views.swift`, `LibraryBookPageLists.swift`.
- `LibraryBookDescription+Views.swift`, `LibraryExpandableText.swift`.
- `LibrarySeriesPage.swift`.

New files under `YabaiKit/Sources/FeatureLibraryShelves/` (6):

- `LibraryShelfItemsBrowserState.swift`, `LibraryShelfItemsSheet+Views.swift`.
- `LibraryShelfBrowserOptions+Views.swift`, `LibraryShelfBrowserTopBar.swift`.
- `LibraryShelfBrowserCoverPrefetcher+Views.swift`, `LibraryShelvesCards+Views.swift`.

New YabaiUI files: `AppInternalBackAction.swift`, `AppNativeMenu.swift`. Existing kit files changed: `AppSheet.swift`, `AppSideSheet.swift`.

New test files under `YabaiKit/Tests/FeatureLibraryTests/`: `LibraryBookPageTest.swift`, `LibraryScreens3AddedTests.swift`, `LibraryBookDescriptionOwnerAddedTests.swift`, `LibraryScreens3RenderAddedTests.swift`. Under `FeatureLibraryShelvesTests/`: `LibraryShelfItemsBrowserTests.swift`, `LibraryShelfBrowserRenderAddedTests.swift`.

Report: `reviews/library-screens-3-swift.md`. Ignored artifacts: `YabaiKit/.build/slice56-renders/`, `YabaiKit/.build/slice56-validation/`, and `YabaiKit/.build/slice56-*.log`.

### Every change to slices 54 and 55

| File | Change and purpose |
|---|---|
| `FeatureLibrary/LibraryHeader+Views.swift` | Added optional `onTitleHeightChanged`, defaulting to no-op. Measures the existing title's height so the series bar can show the name as soon as the title, rather than the whole header/summary, leaves the viewport. |
| `FeatureLibrary/LibraryScreen.swift` | Retains that measured title height and includes title visibility in the existing viewport report. Uses the existing row frames and scroll geometry; no second scroll reader or scroll owner. |
| `FeatureLibrary/LibraryScreenState.swift` | Added `headerTitleVisible`, initializes/restores it from the initial row, and adds a defaulted optional argument to `reportViewport`. Existing callers retain the row-index fallback. No paging, filter, selection or scrolling algorithm was replaced. |
| `FeatureLibrary/LibraryBrowseControls+Views.swift` | Added a defaulted `icon` argument to `LibraryBrowseOptionsMenu`. Default remains Tune; the shelf page supplies MoreHoriz for its bar's options sheet. |
| `YabaiUI/AppSheet.swift` | Optional `headerContent: AnyView?` through modifier, layout and convenience extension. A supplied book header uses the same fixed header position; absent content follows the previous AppPanelHeader path. Existing detents, content-height measurement and footer behavior remain. |
| `YabaiUI/AppSideSheet.swift` | Forwards the same optional header content. |

No existing test was edited. No pure logic from slices 16 or 17 was changed. No package manifest, dependency, resource, generated token/icon, Android, design-system, plan, parity-checklist, signing, app target, branch or commit change. The Android Gradle files confirm the existing dependency direction: shelves depends on library; library does not depend on shelves.

## 2. Kotlin declarations covered and destinations

`L` = `feature/library/src/main/java/com/example/unifiedreader/feature/library/`; `S` = `feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/`. Swift paths in the table are relative to the corresponding target's source directory unless qualified.

| Kotlin file / declaration and screen state | Swift destination / mapping |
|---|---|
| `L/LibraryBookPage.kt`: `LibraryBookPage`; `produceState` related computation, remembered text/progress, cover palette, confirmation, item-keyed list state | `LibraryBookPage.swift`: `LibraryBookPageState`; `LibraryBookPage+Views.swift`: presenter and `LibraryBookPageContent`. Related computation runs off the main actor and publishes only for the current revision; cancellation is checked. Existing models supply text/actions/related results. One kit `.full` sheet, item-keyed scrolling, internal book stack and confirmation state. Palette loading and all asynchronous work belong to view tasks. |
| Same: `LibraryBookPageTop` | Same-named public view in `LibraryBookPage+Views.swift`. Cover fixed at 96 with the existing 2:3 slot ratio, title/series/creators/progress alongside, cover tint, three action columns. Header is `LibraryBookPageHeader`; primary is extracted to `LibraryBookPagePrimaryAction` in the kit's pinned footer. |
| Same: `BookPageAction`, `bookPageActions`, `LibraryBookPageTonalAction` | `LibraryBookPageAction`, owner `actions`/`perform`, private tonal-action view. Existing read/file-action rules control availability and order, including disabled Downloading and optional Add to list. Partial-read Mark unread remains separate. |
| Same: `LibraryBookPageRemoveRow` | Same-named private view, owner `removals`/`remove`/`removeImported`. Removal section follows every related row. Imported-file removal uses the existing kit confirmation; downloaded removal calls back and leaves the page open. |
| Same: `LibraryBookPageRow` | Same-named private view with Small covers and the system grid gap. Taps call `showRelated`; optional series See all calls the host and closes the sheet. Titles and row-presence conditions remain Kotlin's, including the author-row condition. |
| Same: Reading choices, remembered `confirmRemove`, `listState`, `BookPageActionColumns`, secondary text / dimensions | `LibraryBookPageReading` in `LibraryBookPageLists.swift`, owner confirmation, item-keyed ScrollView, three columns. System dimensions and styles supply the phone layout; Android's scrolling primary and 118-wide cover are replaced by the agreed pinned footer and 96 cover. |
| `L/LibraryBookPageAbout.kt`: `LibraryBookPageAbout`, `sortTarget` | `LibraryBookPageAbout+Views.swift`; owner `tagSheet` and `sortTag`. Existing slice-55 `LibraryTagSortSheet` is used directly. Description/tags/facts precede Reading and lists per the phone decision. |
| Same: `LibraryBookPageTagRow`, saveable `unfolded(row, values)`, `LibraryBookPageRowLabel`, `libraryBookPageSortTarget`, `FoldedTagCount` | About view's chip rows/label and owner `shownTags`/`unfold`/`sortTag`. First six values, `+N more`, exact row+values identity, source/field selection and Genre exclusion retained. Codable `LibraryBookTagExpansion` stores unfolded rows. With no filter callback chips stay disabled, as in Kotlin. |
| Same: `libraryBookPageTagRows`, `LibraryBookPageTagRow` value | Existing `LibraryBookPageAbout.swift`, unchanged. Sorting and grouping are not duplicated. |
| `L/LibraryBookPageLists.kt`: `LibraryBookPageLists` | Same-named public view in `LibraryBookPageLists.swift`; existing membership line and order, kit rows, callback then dismiss. |
| `L/LibraryBookDescription.kt`: loader/local, `LibraryBookDescriptionState`, `rememberLibraryBookDescription`, `LoadedDescription`, `slow` / placeholder timer | Existing loader protocol/state in `LibraryBookDescription.swift`; environment `libraryBookDescriptionLoader` and observable `LibraryBookDescriptionOwner` in `+Views.swift`. Catalog text immediately, full loaded text when available, nil fallback, delayed placeholder at 150 ms, injectable sleep, cancellation and stale-result guard. Catalog updates preserve a loaded description and update the fallback without reloading. The host supplies the stable loader through the environment. |
| Same: `LibraryBookDescriptionPlaceholder`, delay | Same-named view, three lines with original length ratios and kit pulse; existing delay constant reused. |
| `L/LibraryExpandableText.kt`: `LibraryExpandableText`, saveable expanded, overflow, collapsed-line constant | `LibraryExpandableText.swift`: view, `LibraryExpandableTextState`, Codable `LibraryExpandableTextSavedState`. Kit text measurement, four collapsed lines, More/Less, reset on text change. |
| `L/LibraryBookPageModel.kt`: composable rest | None exists in the current Kotlin file. `LibraryBookPageText`, title/series/position/read-day/date/language/description helpers, read/file enums and actions, `LibraryBookPageRelated` and related selection remain in existing `LibraryBookPageModel.swift`, unchanged. The new owner calls them. |
| `S/LibraryShelfItemsSheet.kt`: `LibraryShelfBrowserKind`, its title, `LibraryShelfBrowserState`, `browserState`, `browserTabs` | Existing `LibraryShelfItemsSheet.swift`, unchanged. Empty selected shelf stays in the tabs; other empty shelves are absent. |
| Same: `LibraryShelfItemsBrowser`, remembered browser/entries/sorts/visible entries, grid/list state, selected kind, switch time, scroll-reset and scrolled effects | Public `LibraryShelfItemsBrowserState` in its own file plus `LibraryShelfItemsBrowser` in `LibraryShelfItemsSheet+Views.swift`. Cached entries recompute for coherent shelf/query/sort updates; shared retained query, per-shelf sort/list settings, scroll-reset serial, viewport reports. Native scroll work is in the view. Codable `LibraryShelfItemsSavedState` wraps the existing options saver and query. |
| Same: `ShelfBrowserHeader` | Same-named public view plus `ShelfBrowserTabs` child. Horizontal AppTabPills are row zero of the scroller. The options live in the native bar on the phone. |
| Same: `ShelfBrowserGrid`, `ShelfBrowserList`, `ShelfBrowserGridCard` | Same-named views in `LibraryShelfItemsSheet+Views.swift`; adaptive grid, existing cover card, `ShelfListRow`, current progress/read/download state, long-press context actions. Item indices add the existing `ShelfBrowserLeadingRows`. |
| Same: `ShelfBrowserEmptyState` | Same-named view using AppEmptyState, verbatim query and shelf messages, Clear search or Back to library. |
| Same: `Modifier.shelfSwitchEntrance`, switch-window/slide/fade constants, header key | `ShelfSwitchEntranceState` and modifier. Injected uptime from owner, 300-ms window, system 12-point slide and spatial animation, 90-ms opacity transition. Header is measured as row zero; native ScrollPosition resets to top. Reduced motion suppresses the slide. |
| `S/LibraryShelfBrowserOptions.kt`: `LibraryShelfBrowserViewState`, `Saver`, `rememberLibraryShelfBrowserViewState` | Existing view state/saver unchanged; browser owner retains/restores them and resets them on context change. `scrolled` is fed from native viewport reports. |
| Same: `LibraryShelfBrowserOptionsButton`, option IDs | `LibraryShelfBrowserOptions+Views.swift`; existing generic `LibraryBrowseControlsState` and `LibraryBrowseOptionsMenu`. Grid gets the half-height sheet with live size slider; list gets `YabaiUI.AppNativeMenu` with choice-only Sort/Layout sections. Existing sort availability/fallback and option IDs retained. |
| `S/LibraryShelfBrowserTopBar.kt`: `rememberLibraryShelfBrowserSearchQuery` | `LibraryShelfBrowserSearchState` and Codable saved query. Query retained across tabs, reset on closing/context/open-state change. Host can write `search.setQuery` or `setSearchQuery`; both update entries synchronously. |
| Same: `LibraryShelfBrowserTopBar` | Same-named public modifier: native page bar, Back, current shelf name and options. No embedded search field. Nonblank query consumes Back/edge swipe first; otherwise native navigation handles Back. Host explicitly calls `closed()` when the route closes. |
| `S/LibraryShelfBrowserCoverPrefetcher.kt`: `ShelfBrowserVisibleCoverPrefetcher`, remembered signaled keys, two effects and disposal | Observable `ShelfBrowserVisibleCoverPrefetcher` in `+Views.swift`, driven by browser `.task(id:)` over context, entries, viewport, layout variant and `libraryCoverGeneration`. Existing target helper used unchanged. Remembered keys reset by context/variant, not generation; provider supplies versioned keys. Delay/stagger 48/16 ms idle and 96/32 ms scrolling; cancellation, latest-pass check and scroll-stop disposal. |
| Same: request/target/direction values, `shelfBrowserCoverPrefetchTargets`, `shelfBrowserCoverImageVariant`, leading-row and timing constants | Existing `LibraryShelfBrowserCoverPrefetcher.swift`, unchanged. |
| `S/LibraryShelvesCards.kt`: `ShelfListRow` only | `LibraryShelvesCards+Views.swift`, public `ShelfListRow`. AppBookRow's 40-wide cover, system 20 side inset and 14 cover-to-text gap, existing ShelfCover/progress/visibility and context-menu helpers. Android compact/noncompact widths intentionally collapse to the phone system row. Other cards remain slice 54. |
| Series page: `LibraryScreen`, `LibraryHeaderBlock`, `LibrarySeriesReadingCard` (no separate Kotlin page) | `LibrarySeriesPageState`, `LibrarySeriesPage`, `LibrarySeriesPageTopContent` in `LibrarySeriesPage.swift`. Reuses those slice-54 components and slice-55 slots. Current visible issues determine summary/up-next, as `LibraryRoute.kt` does; complete issue pool remains available for series search. Native title appears after title scrolls away. No sort modes/A–Z rail in series. |

### Host seams left for line 46

No route, NavigationStack, tab bar, search tab, source adapter or reader was built.

- **Book presentation:** retain `LibraryBookPageState`, mount `LibraryBookPage(state:)` once, and pass `state.openingContext(baseContext)` to the existing grids, reading cards, shelves and See all. This wires `LibraryItemActionContext.onOpenItemPage` to the sheet owner. The bridge uses `CurrentValueFlow`, supports task cancellation/remount, and does not replay a handled request. Hosts can also call `open`, `requestOpen`, `showRelated`, `back`, `close`; presentation values are `item`, `isPresented`, `canGoBack`, `stack`, `primaryLabel`, `actions`. `saved`/`restore` retain IDs and saveable expansion state. The host supplies catalog updates through `update(sourceItems:items:shelfItems:actionContext:)`; a missing current book closes all.
- **Book callbacks:** `onOpen(ReadableItem)` handles Continue / Start reading / Read again / Show issues; the existing item-selection coordinator decides reader versus series. `onSeeAllInSeries(ReadableItem)` resolves the existing `libraryBookPageHostModel.seriesContainer` and `libraryBookPageSeriesAction`. `onFilterByTag(LibraryBrowseChip)` applies slice-55's existing filter callback/model. `onDeleteImported`, `onDismiss`, `coverURL`, and optional `nowMillis` remain host inputs. Read/download/removal/direction/mode callbacks come from `LibraryItemActionContext` unchanged. The book closes after primary, series, list or filter navigation; download removal stays open for the host's Undo flow.
- **Book environments:** `libraryBookDescriptionLoader`, `libraryCoverPalettes`, `libraryCoverAsPrinted`, and `libraryTagSorting` use existing loader/provider/context contracts. Tag changes call the existing `onSort` and read updated sorting from the environment.
- **Series push:** series-tile `LibraryScreenCallbacks.onItemSelected` and book primary Show issues supply the item for the host's push. Mount `LibrarySeriesPage(state:)` within the Library tab's existing stack, retain its `LibraryScreenState`, supply coherent visible items/filter panels/preferences in `LibraryScreenInput`, and pass all canonical series issues as `issues`. Call `update(series:issues:input:)` after recomputes. `navigationTitle` follows the reused viewport report. Host keeps the tab bar and native Back/pop behavior.
- **Series search:** `searchContext` supplies the existing `LibrarySearchPanelHostModel`; `makeSearchPanel(onQueryChanged:onClosed:)` builds slice-55's `LibrarySearchPanelState` with `Search <series>` and no tag pool. The host mounts the existing `LibrarySearchPanel`, retains/updates it as results change, applies query/close outcomes through the existing coordinator, and writes coherent results back to the screen. The helper does not own routes or automatically observe a second owner.
- **See all push:** `LibraryShelvesZoneState.onBrowseShelf` / `seeAll()` supplies `LibraryShelfBrowserKind`. Host constructs/retains `LibraryShelfItemsBrowserState` and mounts `LibraryShelfItemsBrowser(state:)`. Inputs: coherent `shelves`, `browseContextKey`, `gridCellSizeDp`, `actionContext`, optional saved state. Call `update` on new snapshots and `closed()` when removing the route; disappearance alone only stops viewport work, so an overlaid search does not erase the query.
- **See all actions/search:** `onBack`, `onItemSelected`, `onKindSelected`, `onGridCellSizeDpChanged`, `onSearchQueryChanged`, optional `onSelectItem`, `onDeleteImported`, `onCoverViewportScrollingChanged`, `coverURL`, `prefetchKey`, `onCoverVisible`, `sleep`, `nowMillis`, `uptimeMillis`. The host's search field writes `setSearchQuery` or `search.setQuery`, reads `search.query`/`placeholder` and `visibleItems`, and routes Back through `back()` so it clears the query first. `kind`, `tabs`, `showsList`, `options`, `usesOptionsSheet`, `saved` are exposed state. Viewport-driven prefetch remains in the view task.

### Seams left for line 59

`LibraryItemActionContext.onAddToList` controls the optional Add to list tile; `listsContaining` supplies `[LibraryItemListMembership]`; `onOpenList` navigates from `LibraryBookPageLists` through `LibraryBookPageState.openList`. These remain callbacks and values. No list picker, list persistence, memberships writer or list route was implemented. Slice-55 `LibraryScreenCallbacks.onSaveFiltersAsList` and selection/list callbacks remain unchanged.

## 3. Tests

Current Kotlin inventory: library has **227 unit tests in 40 files and 16 instrumentation tests in seven files**; shelves has **30 unit tests in six files and 10 instrumentation tests in two files**; covers has **17 unit tests in four files**, no instrumentation tests. Existing logic tests/fixtures were retained. This brief assigns exactly the following five instrumentation cases.

| Original name | Active Swift port / adaptation |
|---|---|
| `pageShowsTheBookAndRunsItsActions` | `LibraryBookPageTest`: exact title, author, plain description and English fact; download, read-status and Genre callback outcomes; no unintended primary open. Uses the owner in place of Compose hit-testing. |
| `startReadingOpensTheBook` | Same file: Start reading label, exact item delivered and dismissal. |
| `shelfItemsBrowserMoreActionsOpensTheBookPage` | `LibraryShelfItemsBrowserInstrumentationTests`: first long-press action is Book page and opens the exact book. Test comments identify the iPhone's long press replacing Android dots. |
| `seeAllOpensBrowserAndBackReturnsToShelves` | Calls the existing zone's See all, verifies selected kind/native title/search placeholder/count and Back outcome while preserving the original shelf selection. Phone has the name in the native bar and count in the tab, rather than a separate “5 items” subtitle. |
| `shelfItemsBrowserExternalSearchFiltersWithoutEmbeddedSearch` | External query keeps only the matching book and its issue label. Browser has no embedded field. |

**Five assigned cases ported, five active, zero newly disabled.** Assertions are over owners and callbacks; they are not claims of native UI automation. No assigned case required a device-only disabled stub. Earlier disabled cases remain untouched: two library device tests and three shelves tests with stale Kotlin text expectations, listed in the validation logs and slice-54 report.

**22 added tests**, all named `added_…`: nine book/series/state cases in `LibraryScreens3AddedTests`, three description/clock cases, two library renders, six shelf-owner/prefetch cases and two shelf renders. Together with the five ports, this slice adds **27 tests**.

Added coverage includes:

- Related-book push, Back, Close-all, missing-book closure; saved stack/description/tag expansion; callback bridge cancellation/remount without replay.
- Primary labels for new, chapter-progress, page-progress, finished and series states; read/unread/Download/Downloading/list availability; partial download removal; imported removal confirmation and downloaded removal callback.
- Four-line More/Less and text reset; tag filter versus sort, Genre exclusion, Location targeting, folding, source sort callback; list/series callback dismissal.
- Manual-clock 149/150/300-ms description loading, stored-text no-flicker, nil fallback and catalog refresh, cancellation and stale book results.
- Series summary, visible-issue up-next after filtering, complete search pool, no series sort modes, series search placeholder/no tags, title departure and restored scroll title visibility.
- Shelf tabs and empty selected shelf, per-shelf options, half sheet versus choice-only menu, live cover size, sort fallback, saved round trip, external query via both public entry points, Back clears before leaving, context/close reset, switch clock.
- Prefetch scrolling limit/order, exact delay/stagger calls through injected sleep, deduplication, generation/versioned-key rerun, unchanged-key generation behavior, variant reset, cancellation and viewport disposal.

Four `ImageRenderer` smoke images were generated and visually inspected at 393 points: `book-top-pinned.png`, `series-header.png`, `shelf-grid.png`, `shelf-list.png`. Inspection caught and corrected a stretched book cover and double shelf-row inset. Book render uses the actual AppSheetLayout/header/top/footer. Shelf renders use the actual tab content/grid/list because ImageRenderer does not rasterize the native horizontal ScrollView. Series uses the actual header/description/card. Repeated rasters permit a one-per-channel delta. These are smoke/repeatability checks, not Android screenshot goldens or proof of native presentation/gesture delivery.

No Android run or new Kotlin JSON export was performed; the brief supplies instrumentation ports rather than a fixture-writer execution route. No existing fixture was regenerated or weakened.

## 4. Deviations, kit additions, questions and phone checks

### Deliberate iPhone mappings

- Book sheet is large/full only, custom AppPanelHeader below the system handle, 96-wide cover, three action columns, About before Reading/lists, Small related covers, removal last, primary pinned outside the scroll view. Header and top use the cover palette. Related navigation is one internal stack; no navigation route is created inside it.
- Series and See all are page contents using the native bar. The app supplies their stack/tab context. Search is external; no search field is placed in the See all bar. Options with a slider use the existing half sheet; list-only choices use a native menu.
- Shelf list follows AppBookRow (40 cover, 20 page-edge inset); grid/related spacing uses the 16 grid-gap token. Phone layouts replace Android window-class branches.
- Back's query/stack decisions are owner methods. UIKit edge recognition supplies the missing modal/local-back mechanism in the kit. Native interactive pop/dismiss and actual gesture arbitration still require phone validation.

### Questions / source observations

- Current `app/LibraryRoute.kt:474` intentionally returns no catalog kind inside a series: “null in a series, whose header names it.” This port preserves that behavior: the series name is the content heading; the Filters/View row remains, with no additional invented “Issues” heading and no sort modes. The design wording “under their heading with Filters and sort” should distinguish the series heading and View controls from a catalog heading/sort picker.
- The current book-page Kotlin creates an author row whenever `authorName` is present; its separate more-in-series row explicitly checks nonempty books. Those conditions are retained rather than simplified.
- The description loader contract says ordinary server failure returns stored data. The view does not invent an alert or retry for a loader error; cancellation cannot publish a stale result. The host should retain its loader for the mounted page, as other injected library providers are retained.

### Every YabaiUI addition / API change

| Piece | Reason |
|---|---|
| `AppSheet` / `AppSheetLayout` / `appSheet` / `AppSideSheet.headerContent` | Lets the book sheet supply the kit AppPanelHeader with cover palette and exact Previous book / Close book page labels while preserving the common fixed header/footer and four height policies. Defaults preserve existing callers. |
| `View.appInternalBackAction(enabled:action:)` | Shared local back gesture for an internal sheet stack and query-first Back. No route or navigation-stack ownership. macOS implementation is empty. |
| `AppNativeMenuSection`, `AppNativeMenu` | Choice-only native menu with section headings, selected check icons and enabled/destructive actions; owns raw Menu/Button/Section in YabaiUI. Shelf list mode needs no slider/sheet. |

### iOS-only APIs relied on

New code uses `UIViewRepresentable`, `UIView`, `UIScreenEdgePanGestureRecognizer`, `UIRectEdge.left`, `UIGestureRecognizer.State.ended`, gesture translation/velocity, target/action selector, `didMoveToSuperview`, gesture attach/remove and representable dismantling, all inside `#if os(iOS)` in YabaiUI. `navigationBarBackButtonHidden` is inside the iOS branch of `ShelfSearchBackOverride`. Native toolbar/navigation, presentation detents/drag handle, safe areas and modal dismissal remain supplied by existing AppTopBar/AppSideSheet/AppSheet implementations. No iOS-only import entered either feature without a guard.

### What the design system should say (not edited here)

1. Explicitly document **See all on iPhone as a pushed Library-tab page**, native Back/current shelf name/•••, with the tab bar remaining. AppTabPill tabs are row zero of the scrolling content and switch the shelf in place.
2. The tab bar's search searches the open shelf; no embedded field. Query persists across shelf tabs, clears when the route/context closes, and Back clears a nonblank query before leaving.
3. See all defaults to the phone Small grid, follows the shared size preference, and offers per-shelf sort/layout. Grid options use the half sheet because they contain a live size slider; list options use a choice-only native menu. Long press starts with Book page.
4. List-row side inset is 20 from the page edge, not 20 added to the 16 grid gutter. AppBookRow's 40 cover and 14 cover gap apply; placeholder/grid spacing stays grid-gap 16.
5. Document optional sheet header content and local edge-back callback, preserving the large-only book sheet and pinned primary footer. Sheet swipe-down closes the entire internal book stack.
6. Clarify the series heading/Sort wording described above; retain no sort modes in series.

### Not checked without a phone

No simulator build was attempted. Reviewer/Claude must compile iOS and check edge-back arbitration with horizontal related rows, native page pop and sheet swipe-down; full-height sheet/handle and nested tag-sort/confirmation behavior; pinned primary above the home indicator while content scrolls; toolbar name appearance exactly at the title boundary; tab bar retention/search-role integration; Back clearing a shelf query; native menu checks; live slider changes and scrolling after options dismissal; scroll visibility/prefetch with real image providers; title/cover layout under Dynamic Type, long labels and VoiceOver; live cover-palette loading and placeholder animation. Owner/Mac render tests do not establish these native behaviors.

## 5. Commands and final output

Final individual logs and machine-readable results are in `YabaiKit/.build/slice56-validation/`. The script was invoked with `--disable-automatic-resolution` for every run. No dependency fetch was permitted or attempted. All source builds completed with **no warning in changed targets**; the only logged warning is the existing ZIPFoundation manifest's deprecated watchOS v4 deployment target.

| Required target | Registered | Executed / passed | Existing skips | Exit |
|---|---:|---:|---:|---:|
| FeatureLibraryTests | 364 | 362 | 2 | 0 |
| FeatureLibraryShelvesTests | 64 | 61 | 3 | 0 |
| YabaiUITests | 127 | 127 | 0 | 0 |
| FeatureLibraryCoversTests | 32 | 32 | 0 | 0 |

Final output lines:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 364 tests in 67 suites passed after 2.008 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test run with 64 tests in 14 suites passed after 0.508 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 127 tests in 21 suites passed after 1.333 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryCoversTests
✔ Test run with 32 tests in 6 suites passed after 0.191 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution
◇ Test "added: ComicInfo DOM preserves local names mixed text CDATA and document order" started.
◇ Test "added: different bytes with same name choose first free numbered filename and new id" started.
[output stopped in unchanged DataLocal; interrupted, exit 130]

scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests --no-parallel
✔ Test run with 54 tests in 7 suites passed after 2.078 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✘ Test "Added: startup batch applies changes in order and preserves unrelated values" recorded an issue at LibraryPreferencesAdditionsTest.swift:66:5: Expectation failed: startup.commit(StartupPreferencesEdit([
✘ Test run with 14 tests in 3 suites failed after 0.174 seconds with 1 issue.
Exit 1

git diff --check
(no output; exit 0)
```

After the default full-run stall, a sequential driver ran **every test target separately** with the same offline script, `NSUnbufferedIO=YES`, and a 120-second per-target timeout. No target timed out; only DataLocal used `--no-parallel`. Total: **2,370 registered tests / 24 existing skips / 2,345 passing / one failing** across 24 targets. The failure is exactly the AGENTS.md sandbox limitation: `UserDefaults.synchronize()` cannot commit startup preferences. No unrelated code/test was changed to suppress it. The default all-target green gate is therefore not claimed.

Other work/diagnostics: scoped source/design/plan/review reads; Kotlin/test inventories; `git status --short`, `git diff`, render generation and visual inspection. `rg` is unavailable, so scoped grep/Python were used. A process-list diagnostic was denied by the sandbox; no alternate inspection was attempted. Initial builds caught an escaping-sleep annotation, a SwiftUI expression-inference failure and test continuation/type inference; each was corrected before the final passing builds. Their intermediate logs remain ignored under `.build`.

## 6. What IOS_PORT_PLAN.md should now say

Mark line 56's **code and Mac validation** complete: book detail full-height sheet and retained internal stack; primary pinned; tags/facts/reading/lists/related/removal; pushed series page content with scrolled title and series search context; pushed See all page content with tabs, grid/list, options, external search and viewport prefetch. Add the above host seams to line 46 and lists callbacks to line 59. Record five instrumentation ports and 22 added tests, the four inspected smoke renders, and no new dependency or resource.

Do not mark phone parity checked or claim a clean full default run: native host/gesture/presentation checks remain with the reviewer, DataLocal stalls in default execution, and the known CoreCommon startup-commit sandbox failure remains. Update the old slice-17 “line 54” deferred-drawing entries to refer to this implemented line 56. Record the See all iPhone rules and series-heading clarification in the design-system follow-up; this slice did not edit the plan or design files.
