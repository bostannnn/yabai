# Slice 65 review — Lists hosts on iPhone

**Request changes.** One list-menu action deletes an imported book without confirmation. Two search transitions and two Library filter transitions also need fixes.

Swift paths start at `YabaiKit/Sources/` and default to `YabaiApp/`. Kotlin paths start at `../app/src/main/java/com/example/unifiedreader/`. The prefixes `lists/` and `library/` refer to the corresponding Android feature's package under `../feature/<module>/src/main/java/com/example/unifiedreader/feature/`. I ran the Swift reproductions against isolated graphs on macOS and read the Kotlin and view wiring. The scratch assertions describe the observed results, including the failures of parity.

## Findings

### 1. P1 — Remove from library deletes the imported copy immediately

**Ran `destructiveMenu`.** Import a three-page CBZ, put it in a device list, then choose **Remove from library** from its cover menu. I invoked the menu action with the same arguments as the page. The book disappeared from the catalog, the document store returned zero pages, and the toast read “Removed Imported Akira from your library”. Neither confirmation state was set. The Library control case staged the same item for confirmation.

- **Swift** — `ListsTab.swift:98–108` hands the owner’s deletion method directly to the page. `FeatureLists/UserListPage+Views.swift:209–221`, `FeatureLists/UserListPageState.swift:147–171` and `FeatureLibrary/LibraryItemContextMenu.swift:94–96` dispatch it on the first tap. `AppCore/AppOwnerBooks.swift:45–51` runs the deletion. Library instead stages the item at `FeatureLibrary/LibraryItemContextMenu.swift:67–71` and calls the owner only after confirmation at `FeatureLibrary/LibraryScreen.swift:85–96`.
- **Kotlin** — `lists/UserListPage.kt:316–323` selects on long press. Remove in `ListsRoute.kt:679–695` changes membership with Undo. Removing the imported copy through `library/LibraryBookPage.kt:227–255` requires confirmation. The phone design explicitly calls for the Library book menu in `../docs/design/system/project/components/ListsScreen/README.md:33`.

Keep the phone menu and present `LibraryDeleteImportedItemDialog` over the pushed page. Only its confirmation should call the owner. Cover cancellation and ensure the document still has its pages.

### 2. P2 — Opening the same list from Search silently discards its draft

**Ran `searchInStack`.** Edit First, rename it to Draft without pressing Done, switch to Search, enter First and tap First. Swift returned to First’s page, cleared both the manual editor and its draft and left the stored name First. The user never chose Cancel, Back or Done.

- **Swift** — `UnifiedReaderScaffold.swift:67–75,162–163` enters Lists search even during editing. `ListsTab.swift:133–164,179–182` pushes the editor and hides the tab bar for selection only. `ListsRoute.swift:84–87` forwards the tap to `AppCore/ListsRoute.swift:146`. `FeatureLists/ListsRouteState.swift:38–45` clears the drafts even for the current ID.
- **Kotlin** — `ListsRoute.kt:211–260,295–326,418–499` shows editor controls while editing. Only the overview exposes list search and its row actions. No search-result tap can reset the active draft there.

Protect an active editor from search-result navigation. Returning to the same list should preserve the in-progress draft.

### 3. P2 — Select several from Search leaves selection behind another list’s page

**Ran `searchInStack`.** Open First, search for Second and choose **Select several** on Second. Swift left Search with First still pushed, Second selected, and the bar in `.page` mode. Pin and Hide for the selection belong to the covered overview. The first call to the route's Back handler cleared selection and left First pushed. I tested the binding's state transition, without simulating an edge swipe.

- **Swift** — `UnifiedReaderScaffold.swift:67–75,162–163` and `FeatureLists/ListsScreen+Views.swift:141–148,312–325` expose the menu. `FeatureLists/ListsScreenState.swift:217–223` starts selection. `ListsRoute.swift:100–103` leaves Search and retains the open page. See `ListsTab.swift:17–27,48–55,95–128`, `AppCore/ListsTopBar.swift:20–35` and `FeatureLists/ListsRouteState.swift:49–60` for the action placement and Back priority.
- **Kotlin** — `ListsRoute.kt:295–326,418–422,474–499` only exposes those search results on the overview, where the selection bar is visible. `lists/ListsRouteState.kt:91–114` also clears selection before popping a page.

Enter overview selection only when the overview is visible. Exercise Search from a pushed page as well as from the root.

### 4. P2 — Clear filters in Add books leaves the old filters saved

**Ran `clearDuringAdd`.** With a local CBZ and a persisted PDF-only filter, open Add books for a device list. The filtered input was empty. Invoke **Clear filters** and cancel adding. Swift showed empty filters in memory, but the browse preference for LOCAL still contained PDF. The ordinary Library clear callback cleared the persisted preference in the control run. Reloading those preferences can bring the old filter back.

- **Swift** — `FeatureLibrary/LibraryEmptyState+Views.swift:49` invokes the clear callback. `LibraryScreenBinding.swift:131–135` routes it through `AppListLibraryModes.swift:84–86` with persistence disabled for every list mode. `AppCore/AppListLibraryModes.swift:38–49` makes no later filter write for Add books.
- **Kotlin** — `UnifiedReaderScaffold.kt:476–477` applies the persistence condition to ordinary filter changes only. Clear always goes to `AppLibraryBrowseController.kt:69–88`, which persists empty filters. `AppListLibraryModes.kt:70–80` restores previous filters only for the two smart modes.

Use the owner's clear operation for the clear callback. Keep the existing persistence condition for incremental picks.

### 5. P3 — New smart list opens the last Library filter subpage

**Ran `panelDuringSmart`.** Apply a 1–10 page range in the local library, tap its applied chip, dismiss the sheet, switch to Lists and start New smart list for the same source. The graph requested an empty filter set and the correct list mode. Constructing the sheet state with the host's panel and mode yielded the title **Pages** with a facet page instead of the **New smart list** overview. Back is needed to see the other filters.

- **Swift** — `FeatureLibrary/LibraryFilterRow.swift:20–23` records the chip target. `FeatureLibrary/LibraryScreenState.swift:314–318,221–223` retains it across dismissal and the next request. `LibraryRoute.swift:147–151` reuses the same screen. `AppListLibraryModes.swift:60–63` sets the request, and `FeatureLibrary/LibraryFilterSheetHost.swift:16–20` passes the old panel through. `FeatureLibrary/LibraryFilterSheet.swift:112–117,147–154` gives the panel precedence over the list title.
- **Kotlin** — `UnifiedReaderScaffold.kt:279–285,418–424,519` switches from Library to Lists and back. The previous Library composition leaves after the transition. A fresh `library/LibraryScreen.kt:213–221,941–952` starts with a null panel. `library/LibraryFilterSheet.kt:205–214,246–247` then shows the overview titled by `AppListLibraryModes.kt:100–105`.

Reset the chip target on a new list-mode request. Preserve explicit chip navigation within ordinary Library.

## Tests and scope

| Android suite | Faithful | Weakened | Missing |
|---|---:|---:|---:|
| AppListLibraryModesTest | 4 | 0 | 0 |
| AppListsCatalogDataTest | 2 | 0 | 0 |
| Total already ported by line 37 | 6 | 0 | 0 |

No Android instrumentation cases or unported tests for these files. The catalog tests compare the Swift book value and separately check cache identity. The modes suite has one extra Swift case. Slice 65 adds 15 graph tests in `YabaiKit/Tests/YabaiAppTests/AppListsHostsTests.swift`. They use a temporary store, isolated defaults and an in-memory Keychain. They check actual writes, toast actions, queue entries and CBL output. Search starts at the root (78–94), scene restoration is driven explicitly (164–192), and the home-card test calls its callback directly (396–424). The mounted test hosts the effects (427–452). These tests leave the above menu and navigation sequences uncovered.

**Ran `serverRoutes`** with a Kavita reading list and Grimmory shelf sharing remote ID 1 in an injected catalog. The graph resolved distinct stores. The Add to list host offered only the matching server for each book. Mixed-source choices had no server. Only Kavita had the Want to read note, numbered order and reordering. Both Add books actions targeted the right source. This checks routing locally, without server writes.

Reviewed all eleven requested files — `ListsRoute.kt`, `AppListLibraryModes.kt`, `AddToListHost.kt`, `AppListFinished.kt`, `AppSmartListSave.kt`, `AppCblImport.kt`, `AppHomeReadingOrder.kt`, `AppReaderListContextSaver.kt`, `AppListDownloads.kt`, `AppBookPageLists.kt` and the composable in `AppListsCatalogData.kt`. No requested Kotlin files omitted. The host reuses the line 37 owners and line 59 screens. I checked the feature diffs and phone layout in source. Add to list requests content height, What Lists shows half-to-full, and Filters full height. The list and editor use pushed destinations. I found no additional regression in existing in-repository callers of the feature slots.

## Commands and final output

Inspected tracked and untracked work with `git status --short`, `git diff HEAD` and direct file reads. `git diff --check HEAD` exited 0 without diagnostics. All runs used the offline package cache. The only warning observed was the existing ZIPFoundation manifest's deprecated watchOS `.v4` at `.build/checkouts/ZIPFoundation/Package.swift:24`.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Suite AppListsHostsTests passed after 11.313 seconds.
✔ Test run with 75 tests in 13 suites passed after 11.314 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryCoverActionCardMarqueeTest passed after 2.766 seconds.
✔ Test run with 366 tests in 68 suites passed after 2.766 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Suite FeatureListsAddedTests passed after 0.980 seconds.
✔ Test run with 106 tests in 21 suites passed after 0.980 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Suite JournalScreenRendersAddedTest passed after 1.457 seconds.
✔ Test run with 137 tests in 15 suites passed after 1.457 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
✔ Suite DesignSystemRuleTest passed after 0.448 seconds.
✔ Test run with 9 tests in 3 suites passed after 0.448 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter Slice65ReviewScratch
✔ Suite Slice65ReviewScratch passed after 0.925 seconds.
✔ Test run with 5 tests in 1 suite passed after 0.925 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppListLibraryModesTest|AppListsCatalogDataTest'
✔ Test run with 5 tests in 1 suite passed after 0.008 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.010 seconds.
```

## Remaining verification and plan

The two device-only FeatureLibrary tests for grid loading and delayed grid shift were skipped on macOS. I did not run the full suite, Android tests, Xcode build, simulator, live servers or real transfers. Native sheet sizing, gesture dismissal, search-tab transitions, Files provider access and scene restoration across process death still need device or simulator verification.

Only `reviews/app-lists-hosts.md` remains from this review. I removed `YabaiKit/Tests/YabaiAppTests/Slice65ReviewScratch.swift`. Leave line 65 in `../IOS_PORT_PLAN.md` pending fixes and regression tests for these five cases, followed by the outside-sandbox suite and iOS verification.
