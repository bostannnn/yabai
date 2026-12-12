# Slice 46 review · iPhone app frame

**Keep line 46 open.** Search from two tabs can offer the wrong book. A late reader completion can leave Library with auto-refresh blocked and no way to dismiss the completion.

## Findings

Swift paths below start in `YabaiKit/Sources/YabaiApp/` unless prefixed with a different target under `YabaiKit/Sources/`. Kotlin basenames refer to `../app/src/main/java/com/example/unifiedreader/`. The feature files are in the corresponding Android modules. Component references are under `../docs/design/system/project/components/`. I ran Swift probes for each finding and read the Kotlin paths. I did not run Android or drive iPhone gestures.

### 1. High · Search from Journal and Settings shows the previous Library results

**Ran `crossTabSearch`** with the real graph, catalog, owner and frame. I loaded Grimmory with “Remote Book” and “Некрополи Петербурга”, opened Search from each tab and typed `петербурга`, then `xyz987`.

- **Expected** — One matching book, then none. `AppTabBar/README.md:6` requires both tabs to search the current source. Kotlin mounts the panel on Library at `UnifiedReaderScaffold.kt:713–721` and consumes filtered visible items for nonblank input at `LibrarySearchPanelHost.kt:57–63,69–83`. The library projection requires an active Library in `AppLibraryRetainedPresentations.kt:118–119` and `AppLibraryStateRecomputeCoordinator.kt:123–141`.
- **Observed** — Both tabs still showed both books for both queries, with “Remote Book” first. The owner accepted the query. The same probe on Library returned one and zero. Submit can open the unrelated first result.
- **Cause** — `UnifiedReaderScaffold.swift:60–78` and `LibrarySearchPanelHost.swift:6–30,41–54` keep the original destination until an outcome and feed the panel `ui.visibleItems`. `AppCore/AppLibraryRetainedPresentations.swift:47` and `AppCore/AppLibraryStateRecomputeCoordinator.swift:71–81` suspend recomputation there. See `FeatureLibrary/LibrarySearchPanelState.swift:90` for submit. Keep a live current-source search projection while the panel is open and preserve the originating tab for Cancel.

### 2. High · Back during completion lookup leaves an invisible completion blocking refresh

**Ran `lateCompletion`** with the graph's reader coordinator and controlled UI state. I requested completion of a Kavita CBZ still in the catalog, called Back before lookup returned, awaited the job and updated the frame. The source had a stored session, Library was active and Downloads was closed.

- **Kotlin** — Lookup can publish after Back at `AppReaderCoordinator.kt:361–389`. `UnifiedReaderRoute.kt:263–278` mounts Finished above both destinations. `ReaderFinishedHost.kt:30–36,102–105` resolves the book from the catalog even after the reader closes and provides dismissal, which clears the refresh gate.
- **Swift** — The refresh source changed from Kavita after Back to nil after lookup. `isReading` was false, `FinishedBook` resolved the item, and no presentation remained. `AppCore/AppReaderCoordinator.swift:94–109,133–148` allows the late write. `ReaderDestination.swift:13–21,63–67` hosts Finished only inside the reader and `UnifiedReaderScaffold.swift:98–101` clears the presenter outside it. `UnifiedReaderRoute.swift:14–20` still vetoes refresh. The next completion request also sees an existing completion.
- Restore a root-level dismissal path or reconcile late results on exit. The probe forced this ordering at the coordinator boundary. Its frequency through interactive Back is unmeasured.

### 3. Medium · Finished keeps “Read next” after the next book disappears

**Ran `staleNext` and `readNextRemoved`.** Present Finished for A with B next, then remove B from the catalog while A stays open.

- **Kotlin** — `ReaderFinishedHost.kt:30–42,106–125` looks up B again and drops the action when B disappears. The review stays keyed to A.
- **Swift** — A fresh `FinishedBook.next` was nil, yet the retained state still offered “Back to library” and “Read next”. With B missing from state and storage, the real coordinator's next job returned with completion still set. `ReaderFinishedHost.swift:25–36,59–64,90–126` refreshes the entry but initializes next only once per current book. See `FeatureJournal/JournalFinishedScreen.swift:24–28,46–70`, `AppCore/AppReaderCompletion.swift:41–50` and `AppCore/AppReaderCoordinator.swift:159–168`. By inspection, dismissal precedes the failed lookup, so the sheet can close without opening a book or clearing completion. Refresh next separately from the review draft.

### 4. Medium · A paged filter change resets the facet and loses the results scroll target

**Ran `filterReplacement`** on a Kavita date-added grid with a reading card and no saved deep offset. Open Filters, choose Genre, search for “Fan” and tick Fantasy. I applied the resulting filters and changed browse key to the route, then inspected the actual filter host's initialized state and the screen's scroll request.

- **Kotlin** — Paging changes at `UnifiedReaderScaffold.kt:423–440`, while `LibraryRoute.kt:162,255–262,417–426` keeps the same screen key. `feature:library/LibraryFilterSheet.kt:204–215` remembers the page and query. `feature:library/LibraryScreen.kt:368–389` uses the previous picks to start at results, index 1 here.
- **Swift** — The replacement sheet was marked open but started on “Filters” with an empty query. The replacement screen had index 0 and no pending restore or command. Updating a retained screen with the same input requested index 1. `LibraryRoute.swift:138–149,254–257` replaces and re-identifies the screen when the paging object changes. See `AppCore/LibraryGridPagingCache.swift:26–45`, `FeatureLibrary/LibraryScreenState.swift:49–55,125–140,183–208` and `FeatureLibrary/LibraryFilterSheetHost.swift:8–19`. Preserve the facet owner and previous picks across paging changes. The native dismissal or reopening animation was not tested.

### 5. Medium · An enabled shelf Select action silently ignores books outside the loaded page

**Ran `pagedShelf`** with 220 Kavita EPUBs in the real catalog. I put a downloadable book outside the initial 180 loaded items on Recently Finished, then invoked its enabled Select menu action.

- **Expected** — Selection starts with that book ticked per `LibraryHome/README.md:26–27`. Kotlin's paged selection combines the window and downloadable view IDs at `UnifiedReaderScaffold.kt:206–234,315–324`. The long-press menu itself is iPhone-specific.
- **Swift** — 220 eligible items, 180 rendered, zero selected, selection mode false. `FeatureLibraryShelves/LibraryShelvesZone.swift:73–90` offers Select and `LibraryRoute.swift:72–77` forwards it to home. `FeatureLibrary/LibraryScreenState.swift:141–162,245–257` checks the rendered subset on entry even though restoration uses the combined set. Use the same effective eligibility for the menu and the action.

### 6. Medium · Journal can start collecting a full snapshot inside a reader

**Ran `journalDuringRealReader` and `warmDuringReading`.** I imported a three-page CBZ through the graph and mounted the foreground `JournalSubscription` in a macOS hosting view during reading.

- **Kotlin** — Only the shell branch at `UnifiedReaderRoute.kt:185–218` mounts `UnifiedReaderScaffold.kt:369`. `AppJournalWarmup.kt:25–40` warms after hydration plus 1.5 seconds or collects immediately on Journal. Opening a reader removes that subscriber. Previously shared work can still run through the two-minute grace period in `AppViewModel.kt:982–990,1038`.
- **Swift** — While the reader remained open, warm became true and a full snapshot arrived. `UnifiedReaderRoute.swift:132` attaches the modifier across destinations. `AppJournalWarmup.swift:11–12,20–41` keys delay on hydration and collection on foreground and warm or Journal, with no reader gate. See `AppCore/AppJournalSnapshots.swift:5–6,53–75`. Scope the warm-up and subscriber to the shell. I did not measure CPU or memory impact.

### 7. Medium · The series bar drops connection status and Retry

**Ran `offlineSeries` and read the action wiring.** I opened Kavita series Salt with one cached issue, Offline, empty query and no selection.

- **Kotlin** — `UnifiedReaderScaffold.kt:636–650` and `LibraryTopBar.kt:147–159,188–215` show Offline with Retry for a remote source, including series. Checking shows a passive pill. See also `LibraryHome/README.md:24,34`.
- **Swift** — The real series page's top-bar action structure contained the Downloads slot and More menu. Inspection confirmed neither supplies the connection action. `LibraryRoute.swift:254–277` installs `LibraryTopBar.swift:49–63` only on home. `FeatureLibrary/LibrarySeriesPage.swift:74–86` has no status or retry slot. Share the connectivity control with the series bar. I did not tap a native toolbar or contact a server.

### 8. Low · The home shelf tab is omitted from scene restoration and coupled to See all

**Ran `homeShelfSelection`** with both shelves populated. Select Finished and round-trip `LibraryScene` through JSON into a fresh frame with the same context. Separately, open See all from Finished, change its tab to In Progress and close it.

- **Kotlin** — `feature:library-shelves/LibraryShelvesZone.kt:61–62,132–136` saves the home selection by browse key. `LibraryRoute.kt:199–205` and `UnifiedReaderScaffold.kt:139–141,490–494` change a separate browser kind.
- **Swift** — Restoring turned Finished into In Progress. The browser change also directly changed the home selection. `LibrarySceneStorage.swift:8–40` stores the browser but omits the zone's saved state. `LibraryRoute.swift:72–77,186–218` forwards browser selection into the home zone. See `FeatureLibraryShelves/LibraryShelvesZone.swift:7–13,41–61`. Save the home tab independently. Android process recreation was assessed from the saver and callback keys.

## Test parity

Of the **17 Kotlin cases assigned to this slice, 9 are faithful, 6 are weakened and 2 are missing**. The four unit files contain 11 cases in total. The first two SourceListOrder cases belong to an earlier slice. The remaining nine match the Kotlin inputs and expectations in `YabaiAppTests/AppFrameParityTest.swift` and `FeatureSettingsTests/SyncSettingsProjectionTest.swift`.

| Kotlin file | Faithful | Weakened | Missing |
| --- | ---: | ---: | ---: |
| SourceStartRequestRestoreTest | 1 | 0 | 0 |
| SourceListOrderTest, deferred case 3 | 1 | 0 | 0 |
| LibraryRouteHeaderTest | 2 | 0 | 0 |
| LibraryScreenTransitionTest | 5 | 0 | 0 |
| UnifiedReaderAppFlowTest | 0 | 4 | 1 |
| LibraryTopBarSearchTest | 0 | 2 | 0 |
| LaunchSplashDrawableTest | 0 | 0 | 1 |

**Instrumentation gaps** in `YabaiKit/Tests/YabaiAppTests/AppFrameTests.swift:310–403` follow.

| Android case | Mac evidence and remaining gap |
| --- | --- |
| import_opens_reader_and_reopens_on_last_page | Real CBZ import and reopen. Explicit page save and flush bypass the swipe and exit-driven persistence. |
| imported_item_can_be_removed_from_overflow_menu | Real catalog removal via direct confirmation. Menu reachability, prompt and tile disappearance remain untested. |
| library_search_filters_cyrillic_catalog_items_from_toolbar | Lines 342–354 supply source items and compute visible items in the test. This bypasses the owner recomputation that fails in finding 1. |
| library_error_messages_render | Checks the owner's current toast and absence of a reader. Rendering, copy on screen and dismissal remain untested. |
| searchModeSupportsOpenClearAndClose | Drives frame and panel state. Focus, keyboard, actual controls and owner results remain untested. |
| existingSourceSearchStartsInSearchMode | Manually constructed panel. Cancel restores “volume” under current panel semantics. The old toolbar test expected an empty query. |
| library_view_mode_buttons_switch_between_grid_and_detailed_cards | Omitted. Grid is the only current view mode. |
| nativeSplashInflatesInEveryPaletteAndItsEyesAreOpaque | Omitted. Android drawable inflation and eye opacity have no iOS counterpart. |

There are also 16 new YabaiApp cases and two new FeatureSettings cases. The bootstrap, theme, two-way tab mapping and first-launch persistence tests exercise production types (`AppFrameTests.swift:26–119`). Lines 153–198 check visibility predicates and revision changes, with a manually staged pending book. They do not prove elapsed refresh timing, exact subscription lifetime or native sheet updates. The scratch control `journalToBook` did resolve a real Kavita book from Journal after starting on Local.

## Scope, handoffs and remaining checks

I compared `MainActivity.kt`, `UnifiedReaderRoute.kt`, `UnifiedReaderScaffold.kt`, `UnifiedReaderTopBars.kt`, `SourceStartRoute.kt`, `AppJournalWarmup.kt`, `LibraryRoute.kt`, `LibraryTopBar.kt`, `LibrarySearchPanelHost.kt`, `LibraryBookPageHost.kt` and `ReaderFinishedHost.kt`, plus the launch request restore helper. I reviewed the thin shell under `Yabai/Sources/`, package hosts, changed target files, tests and the coder's handoff against the plan and phone guidelines.

- **Bootstrap and phone frame** — The single window delegates to the shared bootstrap. Graph construction and start share a task. The root shows a ground or error state and follows startup then live theme. Session gating uses `first_launch` / `done`. First launch replaces the tabs. The frame uses the kit tab order, Library source menu, bottom search and pushed readers. The shell has no drawer, rail, menu button or APK update UI. I found no additional layout rule violation. Android splash hold and fragment restoration are platform-specific.
- **Earlier owner and feature handoffs** — I traced source order, launch and connection actions, Settings sync projection and labels, tags, Files import, notices, covers, paging, scroll, shelf badges, book pages, Journal actions, reader factories, open mode and progress handling. `UnifiedReaderRoute.swift:86–132` binds the picker, active refresh, background stop, memory warning, rotation change, delayed library refresh and streams. Findings above qualify the Library, Journal and Finished handoffs. Actual notification counts and cancellation timing remain unverified.
- **System tile** — `YabaiRoot.swift:56–65` and `ScreenAppearance.swift:23–37` use the scene's screen traits and inject the setting inside the theme. Verify both opposite fixed/system schemes and live changes with Settings open on iPhone.
- **Downloads** — `LibraryRoute.swift:81–82` compares the ordered item values and increments the revision on change. `DownloadsHost.swift:12–33` passes that revision and matching resolver, owner actions and nested book presenter to the sheet. See `FeatureDownloads/DownloadsSheet.swift:194–218`. Verify updates while the sheet is already visible and dismissal of the nested page.
- **Translation** — One root services modifier mounts the preparer at `AppHostBindings.swift:8–12`. The EPUB factory injects the translation overlay with the same service at `AppReaderModule.swift:36–44`. Settings uses the graph service. Model preparation and actual card interaction need iOS.
- **Other targets** — AppCore exposes the two preference controllers to the package and aligns the cover callback's main-actor isolation with FeatureLibrary. The new bar slots have defaults, tag filtering defaults to enabled and selection restoration is package-scoped. FeatureSettings exposes the environment key and owns the projection. No existing caller failure surfaced. `YabaiUI/AppSheet.swift:22` changes all sheet callers by adding a toast host. The top host owns the toast. Check stacked sheets for duplicate presentation or timer resets on device.
- **Line 64** — `UnifiedReaderScaffold.swift:145,159,184–187` leaves Lists and its search as slots. The §31 list hosts, list modes, membership and Add to list, reading orders, list downloads, smart lists, CBL import, list context restoration and list-specific Finished UI remain deferred as requested.

I did not review the Xcode project, run the full suite, build the simulator target, use live servers or test a phone. Remaining acceptance includes launch, saved series after cold hydration, Files access, installed fonts, gesture Back versus page turns, last-page persistence without an explicit flush, tab visibility, margins, keyboard, portrait lock, landscape and return in all three readers, native sheet stacking, background transfers and memory pressure.

## Commands and changes

I used `git status --short`, scoped `git diff HEAD -- YabaiKit`, direct reads for untracked files and `git diff --check HEAD -- YabaiKit` (clean). I ran the following filters individually with `scripts/kit-test.sh --disable-automatic-resolution --filter <name>`. No package fetch occurred. The scratch assertions captured the observed outcomes, including the defects. I deleted `YabaiKit/Tests/YabaiAppTests/Slice46Review.swift` and repeated the app filter.

```text
YabaiAppTests
✔ Test run with 51 tests in 11 suites passed after 1.606 seconds.
FeatureSettingsTests
✔ Test run with 115 tests in 23 suites passed after 0.787 seconds.
FeatureLibraryTests
✔ Test run with 366 tests in 68 suites passed after 7.503 seconds.
AppCoreTests
✔ Test run with 520 tests in 82 suites passed after 2.059 seconds.
YabaiUITests
━ Test run with 140 tests in 24 suites passed after 3.475 seconds with 9 known issues.
Slice46Review
✔ Test run with 11 tests in 1 suite passed after 1.924 seconds.
YabaiAppTests after cleanup
✔ Test run with 51 tests in 11 suites passed after 0.651 seconds.
```

The runs reported three existing skips in FeatureSettings, two in FeatureLibrary and three in AppCore. YabaiUI's nine known issues concern theme aliases in AppThemeAddedTests. ZIPFoundation's manifest emitted a watchOS v4 deprecation warning.

**Only retained review change** — `ios/reviews/app-frame.md`. No source, existing test, project or plan edits.

**Suggested plan entry** — Line 46 reviewed, fixes and regression coverage pending for cross-tab search, completion lifetime and next-book updates, paged filters and shelf selection, Journal subscription lifetime, series connectivity and shelf restoration. Recheck focused filters after fixes, then the outside-sandbox suite, simulator build and phone acceptance. Keep §31 on line 64.
