# Slice 46 · iPhone frame and app hosts

The shell now starts the production graph and shows the phone frame. The Mac tests exercise the graph, owners and route decisions. The integrated app still needs a simulator build and phone acceptance. The Lists tab and its search surface are reserved for line 65.

## 1. Files created or changed

All paths are relative to `ios/`. Each name in the following table denotes a Swift file, apart from this report.

| Location | Files and purpose |
| --- | --- |
| Yabai/Sources | Replaced the placeholder in `YabaiMain.swift` with one WindowGroup, YabaiRoot and the orientation delegate adaptor. |
| YabaiKit/Sources/YabaiApp | Added `YabaiRoot`, `ScreenAppearance`, `YabaiOrientationDelegate`, `UnifiedReaderRoute`, `UnifiedReaderScaffold`, `SourceStartRoute`, `SettingsRoute`, `AppJournalWarmup`, `ReaderDestination`, `ReaderFinishedHost`, `DownloadsHost`, `LibraryRoute`, `LibraryScreenBinding`, `LibrarySceneStorage`, `LibraryTopBar`, `LibrarySearchPanelHost` and `LibraryBookPageHost`. |
| YabaiKit/Sources/FeatureSettings | Added `SyncSettingsProjection`. In `UnifiedReaderTheme` exposed `systemAppearanceIsDark` to the package so the scene probe can supply the actual screen style. |
| YabaiKit/Sources/AppCore | In `AppStateServices` exposed `direction` and `mode` to the package for synchronous Sendable series lookups on captured preferences. In `AppLibraryTags` the public context builder accepts the main-actor cover URL callback. |
| YabaiKit/Sources/FeatureLibrary | In `tags/LibraryTagSortingContext` the public property and initializer use the matching @MainActor @Sendable cover callback. In `LibraryScreen` added a defaulted Downloads view to the public LibraryPhoneTopBar initializer. In `LibrarySeriesPage` added defaulted Downloads and clear-search slots to the public initializer. In `LibraryScreenState` added package `restoreSelection` for saved IDs including those beyond the loaded window. In `LibraryBookPage` added package `canFilterByTag` so unsupported tags leave the page open. |
| YabaiKit/Sources/YabaiUI | Added the missing toast overlay to `AppSheet`. Native sheets otherwise cover the root's overlay. AppSideSheet delegates to this modifier. The existing AppToastState gives only the uppermost host the message and timer. |
| YabaiKit/Tests | Added `YabaiAppTests/AppFrameParityTest`, `YabaiAppTests/AppFrameTests` and `FeatureSettingsTests/SyncSettingsProjectionTest`. Shared the test-only Sandbox, eventually and stop helpers in `YabaiAppTests/YabaiAppTests`. |
| reviews | Added `app-frame-swift.md`. |

New app entry types exposed publicly are YabaiRoot with its initializer and body, and the iOS YabaiOrientationDelegate with its orientation callback. No existing internal member was widened to public. No package dependency, project, signing, plist, fonts, Android, design-system or port-plan edit. The existing project and app directory were untracked at entry. The existing plan changes are outside this slice.

## 2. Kotlin coverage

Kotlin names below refer to `app/src/main/java/com/example/unifiedreader/`. Swift names without a module prefix belong to YabaiApp. The functional units below include the local functions and the saver used by the launch request.

| Kotlin file | Declaration | Swift location or disposition |
| --- | --- | --- |
| MainActivity | onCreate | YabaiMain, YabaiRoot, AppBootstrap.load and UnifiedReaderRoute. System launch screen followed by the theme ground until ready. No fragment manager or EPUB navigator fragment restoration on iOS. |
| MainActivity | logLaunchSplashReleased | Android splash hold timing only. No manual hold or timeout on iOS. |
| UnifiedReaderRoute | UnifiedReaderRoute | YabaiRoot supplies the graph, description store, services and theme. UnifiedReaderRoute owns the scene frame and persistent picker. |
| UnifiedReaderRoute | UnifiedReaderAppContent, AppRootScreen.Shell and Reader | UnifiedReaderRoute.root, UnifiedReaderScaffold, ReaderDestination and ReaderPage. One pushed reader slot per tab, with a new item replacing the previous visit. |
| UnifiedReaderRoute | onConfigurationChanged, onLowMemory, onTrimMemory | SwiftUI environment and screen traits handle configuration. UIApplication memory warning forwards .memoryWarning to the owner. Activity resume and stop map to active and background. |
| UnifiedReaderRoute | ProgressSyncNoticeToast | PhoneFrame.update de-duplicates notice IDs, shows AppToasts.syncFailure with the owner's retry and dismisses that notice. |
| UnifiedReaderRoute | importDocumentIntoApp | filesImportPicker passes the selected URL to owner.onDocumentImported. DataLocal owns security-scoped access and copying. No Android URI permission. |
| UnifiedReaderRoute | LibraryAutoRefresh | AppUiState.refreshSource and the cancellable two-second task in UnifiedReaderRoute. |
| UnifiedReaderScaffold | UnifiedReaderScaffold | PhoneFrame, UnifiedReaderScaffold, AppTabBar and per-tab hosts, DownloadsHost, LibrarySceneStorage. No drawer state, sourceNavigationUsesRail, tablet side pane or APK update path. |
| UnifiedReaderScaffold | updateLibraryDownloadSelectionMode | LibraryScreenState.startSelection and closeSelection, the selection tip flag, context reset and SelectionBar. |
| UnifiedReaderScaffold | selectAllLibraryDownloadItems, downloadSelectedLibraryItems, markSelectedLibraryItemsRead | LibraryScreenState.selectAll and performSelection plus LibraryScreenBinding.makeScreen. Resolve selected IDs in the effective catalog order, including the paged remainder. AppOwnerBooks already supplies the read-status toast. |
| UnifiedReaderScaffold | doneAddingBooks and list-mode effects | Line 65. No list write or selection seeding here. |
| UnifiedReaderScaffold | SettingsRoute | SettingsHost, TagsHost and PhoneFrame.servers/actions in SettingsRoute.swift. |
| UnifiedReaderScaffold | AppPendingRemoteSyncSummary.toSyncSettingsUiState | SettingsRoute adapts AppCore types into value inputs. FeatureSettings.toSyncSettingsUiState projects them using injected time, zone and locale, keeping FeatureSettings independent of AppCore. |
| UnifiedReaderScaffold | syncStatusLabel, RemoteSyncArtifact.settingsLabel, AppPendingRemoteSyncItemState.settingsLabel, Long.toSettingsDateTimeLabel | FeatureSettings/SyncSettingsProjection.swift, respectively syncStatusLabel, SyncArtifact.label, the row's Failed/Queued choice and a short date plus short time formatter. |
| UnifiedReaderTopBars | SettingsTopBar, topBarFadeThrough | Existing FeatureSettings page bar and SettingsDestination, native pushes and notice Back. |
| UnifiedReaderTopBars | JournalTopBar, ThemedTopBarContainer | JournalHost uses JournalScreen with no top buttons or repeated name. Kit appTopBar and system navigation surfaces supply the phone bars. |
| UnifiedReaderTopBars | DrawerMenuButton, LocalDrawerButtonDot | Omitted with the drawer, rail and updater. |
| SourceStartRoute | SourceStartRequest, rememberSourceStartRequest, SourceStartRequestSaver | SourceStartRoute, SourceStartRequest.saved and source_start SceneStorage. The companion SourceStartRequestRestore.kt function is restoreSourceStartRequest. |
| SourceStartRoute | SourceStartHost, rememberSourceSettingsEntries | SourceStartHost mounts SourceStartFlow outside the tabs. PhoneFrame.servers and actions share ordered live entries with Settings. |
| SourceStartRoute | firstLaunchPending, markFirstLaunchDone, firstLaunchPreferences | SourceStartRoute.resolve, markDone and finish. UserDefaults suite `first_launch`, key `done`. |
| AppJournalWarmup | rememberWarmJournalSnapshot | AppJournalWarmup and JournalSubscription. JournalHost consumes the full snapshot with the lightweight owner snapshot as fallback. |
| LibraryRoute | LibraryRoute, LibraryRouteFrame | LibraryRoute.update and LibraryHost retain grid, series and shelf owners. LibraryScreenBinding supplies inputs, window providers and actions. LibrarySceneStorage restores matching saved forms. |
| LibraryRoute | itemActionContextFor, AppUiState.hasStoredSessionFor | LibraryRoute.itemActions and screenInput. Local always counts as connected. Series getters use the existing preference controllers. |
| LibraryRoute | LibraryScreenKey.depth, libraryScreenKey, libraryScreenTransition | Same names in LibraryRoute.swift. Literal UTF-16 series keys, peer/source replacement and native push/pop for depth. |
| LibraryRoute | AppUiState.libraryHeader, AppUiState.libraryCatalogKind | Same extensions in LibraryRoute.swift. The series header uses visible issues and disappears during search. |
| LibraryTopBar | LibraryTopBar, LibraryDownloadSelectionTopBarState, LibraryRefreshTopBarState | LibraryTopBar, LibraryPhoneTopBar, SelectionBar, LibrarySelectionTopBar and LibrarySelectionBottomBar. The screen owns selection and consumes AppCore.libraryRefreshTopBarState through refreshAction. |
| LibraryTopBar | SourceConnectivityBadge, DownloadsButton | LibraryTopBar's Offline retry and inert Checking pill, DownloadsButton with active ring or failure dot and accessible labels. |
| LibrarySearchPanelHost | LibrarySearchPanelController.open and close, rememberLibrarySearchPanelController, LibrarySearchPanelHost | PhoneFrame.openSearch, cancelSearch and updateSearch retain FeatureLibrary.LibrarySearchPanelState and its controller. The search tab mounts LibrarySearchPanel. The kit applies the close outcome once. The Android field rectangle is unused. |
| LibraryBookPageHost | LibraryBookPageHost | LibraryRoute.requestBook, updateBooks and configure, LibraryBookPageHost and FeatureLibrary.LibraryBookPageState. The main presenter lives above the stacks. A second presenter is inside Downloads. |
| ReaderFinishedHost | ReaderFinishedHost, saveReviewIfNeeded, ReadableItem.toJournalItemRef | FinishedBook and reference, ReaderFinishedHost, FinishedPresentation and FeatureJournal.JournalFinishedState.didDismiss. Rating saves immediately. Final dismissal or teardown saves a changed raw note once. ListFinishedOverFinished belongs to 64. |

### Root effects and earlier handoffs

1. The process owns the single startup task. It builds YabaiAppGraph with YabaiAppConfiguration defaults, publishes startupTheme, awaits start once and switches to the live owner theme. Construction or startup failure shows a plain error. Before the graph exists the ground follows System. No data stores or sessions are reconstructed on a scene change.
2. Lines 44 and 45 supply unifiedReaderTheme and yabaiAppServices. The latter mounts the single translation preparer plus graph cover loader and palettes. The root adds toast state and descriptions. The existing app project supplies the fonts folder and file-sharing and open-in-place keys.
3. The frame resolves first launch against session knowledge. The first server connected moves first, Not now and Files open Local, and a direct Connect request carries the selected server. Add a server restores its saved request. Credentials remain with the existing owner and Keychain.
4. Lines 28 and 38 supply source sync times, known-server recording, cover generation, lifecycle and the owner callbacks. The route subscribes to sync times and cover generation, refreshes progress on active and sends stop and memory pressure through the existing composite. Backgrounding leaves the graph alive. UI state updates reconcile the frame, search, completion and notices. Host errors can surface in an AppSnackbar.
5. The refresh delay runs on active Library with a stored session, outside a reader, completion or Downloads. A changed gate cancels it. Journal warms 1.5 seconds after any source hydrates or subscribes immediately on Journal, pausing collection in background. These tasks run independently.
6. Lines 16 and 54–56 supply the refresh, search and book rules, LibraryScreen, real paging and alphabet providers, cover prefetch, scroll reporting, Filters and tag sorting, selection, shelf cards and See all. Bounded shelf badges resolve independently. The series card receives the current issue's journal estimate on each coherent update. A restored key can show a loading grid with Back before its issues arrive. See all opens and closes its query owner on actual route changes.
7. Lines 57, 58 and 60 supply Downloads, EPUB translation, Journal, Finished, Settings and launch screens. Journal forwards save, removal and Open in Library with cover providers. Settings receives source edits and order, connectivity, last sync, cover operations, capability-gated fast sync, comic preferences, sync retry and keep-on-device, filter panels, theme, tag summary and editor, translation service and bundle version. Native bars own safe areas and scrolling. There is one Files presenter.
8. The reader uses graph.readerFactories, work coordinator, open mode, next and completion callbacks, cover accent, visible cover and download-again action. ReaderHost owns per-visit lifetime and ReaderWindowEffect hides the tab bar. Lines 37 and 59's list-specific UI handoffs move to 64 below.

## 3. Tests

The four named Kotlin unit files have 11 cases. Two SourceListOrderTest cases already live in AppCoreTests. All nine remaining cases were ported to YabaiAppTests/AppFrameParityTest.swift. None were skipped.

| Kotlin unit file | Cases here | Coverage |
| --- | ---: | --- |
| SourceStartRequestRestoreTest | 1 | Empty, unknown and every known mode/server combination |
| SourceListOrderTest | 1 | Deferred case 3 reverses the server groups without changing their contents |
| LibraryRouteHeaderTest | 2 | Catalog heading at home, no header during search |
| LibraryScreenTransitionTest | 5 | Series, shelf depth, peers, source changes and foreign keys |

The three Android instrumentation files have eight cases. Six have Mac state or callback counterparts in AppFrameTests.swift. The table distinguishes those assertions from the outstanding UI checks.

| Android case | Mac coverage | Remaining simulator or device check |
| --- | --- | --- |
| UnifiedReaderAppFlowTest.import_opens_reader_and_reopens_on_last_page | Real three-page CBZ through the import callback, session page write and flush, Back and reopen using the grid callback | Drive Files, swipe the comic and confirm the page on screen after reopening. |
| imported_item_can_be_removed_from_overflow_menu | Real import and confirmed removal through the book owner, catalog and store checked | Tap the overflow menu, confirmation and disappearing tile. |
| library_search_filters_cyrillic_catalog_items_from_toolbar | Search tab, Cyrillic query, real search function and panel rows | Keyboard input, rendered matches and hidden nonmatches. |
| library_error_messages_render | Bad file through the owner produces the current error toast and no reader | Visible copy and dismissal. |
| library_view_mode_buttons_switch_between_grid_and_detailed_cards | Omitted. Current LibraryViewMode has only Grid and the iPhone has no detailed-card switch. | Stale test. No equivalent button pair to automate. |
| LibraryTopBarSearchTest.searchModeSupportsOpenClearAndClose | Open, change, clear and cancel through frame and panel | Round button, field focus, keyboard and close gesture. |
| existingSourceSearchStartsInSearchMode | Existing query, series placeholder, clear and Cancel. Current panel restores the opening query. | Check the long title does not compete with the field. The old toolbar's clear-on-close expectation predates the current panel. |
| LaunchSplashDrawableTest.nativeSplashInflatesInEveryPaletteAndItsEyesAreOpaque | Omitted. The Android vector and drawable eyes have no iOS counterpart. | Visually check the system launch screen, theme ground and first frame in both appearances. |

Added 18 tests beyond the ports. Three cover malformed saver input, a live series header and literal key identity. Thirteen cover shared startup and theme changes, failure, two-way tab mapping, first launch, live server edits, notice identity and retry availability, refresh and warm-up gates, Downloads revision and nested details, saved selection and book restoration, a delayed series catalog, Add a server restoration, final note persistence and retained-book next labels. Two FeatureSettings tests cover labels, priority, counts, order, missing dates and explicit locale and time zone. That is 31 new YabaiApp tests and two new FeatureSettings tests in total. The CBZ uses three embedded PNG streams, separately checked by inflating each stream.

## 4. Decisions, questions and remaining work

- **System preview.** A preferred scheme can influence the enclosing window. On iOS ScreenAppearance observes interface-style changes on the connected UIWindowScene and reads its screen's trait collection. The environment override sits inside unifiedReaderTheme. Verify System shows Paper on a light phone under a fixed dark theme, Graphite in the reverse case, and updates while Settings stays open.
- **Downloads.** The Library and series bars use the graph owner's button state. The half-to-full sheet stays below its book page. An integer revision advances when the ordered item values change, including a rename with the same IDs. The resolver uses literal item IDs. Check ring, failure dot, cancellation, retry, read, removal, clear, nested dismissal and the shared toast above both sheets. Background transfers remain the earlier in-process implementation.
- **Translation.** The iOS factory in AppReaderModule already builds ReaderTranslationOverlay with the same service as Settings. The root uses the existing preparer modifier exactly once through yabaiAppServices. Language refresh stays demand-driven. Verify selection anchoring, panel, Apple prompt, cancellation, retry and Open in… on iOS.
- **Launch and navigation.** The requested session gate replaces Android's install/update timestamp test. First launch waits for known sessions if the flag is unset and opens only for an empty server set. The phone uses a native stack per tab, kit bottom search for Library and series, and native search for See all. Journal and Settings search the current library. Native gestures and system chrome replace Compose predictive Back and bar transitions. The unsupported Android long-press selection tip stays hidden per line 54.
- **iOS-only APIs.** The shell uses UIApplicationDelegateAdaptor. The package uses UIApplicationDelegate.application(_:supportedInterfaceOrientationsFor:), UIInterfaceOrientationMask, UIApplication.shared.connectedScenes, UIWindowScene.windows, rootViewController.setNeedsUpdateOfSupportedInterfaceOrientations(), requestGeometryUpdate(.iOS(...)), UIViewRepresentable, UIView.didMoveToWindow, UIWindowScene.registerForTraitChanges and unregisterForTraitChanges, UITraitUserInterfaceStyle, screen.traitCollection.userInterfaceStyle, UIApplication.didReceiveMemoryWarningNotification, tab-bar toolbar visibility and navigationBarBackButtonHidden. The existing kit supplies the edge gesture, reader chrome, system Files picker and iOS EPUB and translation integration. No build-setting change identified.
- **Line 65.** Replace ListsSlot in the lists and search builders in UnifiedReaderScaffold.swift. The graph already owns the lists model. Leave the existing nil or empty callbacks for selection and book Add to list, list membership/open, reading orders, Save filters as list, finished lists and reader list continuation until then. Include ListsRoute, AppListLibraryModes, AddToListHost, AppListFinished, AppBookPageLists, AppCblImport, AppHomeReadingOrder, AppListDownloads, AppSmartListSave, AppReaderListContextSaver and the Compose part of AppListsCatalogData. That includes refresh/cancellation, dialogs, smart filters, selection wording and seeding, CBL picker, keep-downloaded and list context restoration. The current Finished host can label a supplied context.
- **Reviewer and phone.** Build and run the actual target, check the installed fonts and Files access, launch and connection paths, navigation and sheet stacking, status bar and search keyboard, remote paging, online and offline actions, Journal and review persistence. Check portrait lock on ordinary screens, both landscape directions for all three readers, rotation on exit, edge pop versus page turns, next-book replacement, background flushing and memory pressure. Verify against real servers and on a phone. No live server, entitlement, signing or device test was performed. The earlier saved-series startup hydration question still needs Android comparison.

## 5. Commands and results

Ran the requested filters separately from `ios/`. Each exited 0. Final output lines follow.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test importOpensReaderAndReopensOnLastPage() passed after 0.661 seconds.
✔ Suite UnifiedReaderAppFlowTest passed after 0.661 seconds.
✔ Test run with 51 tests in 11 suites passed after 0.661 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Suite SettingsFixRound1Tests passed after 0.815 seconds.
✔ Suite SettingsFlowAddedTests passed after 0.815 seconds.
✔ Test run with 115 tests in 23 suites passed after 0.816 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 2.902 seconds.
✔ Suite LibraryScreenTopContentTest passed after 2.903 seconds.
✔ Test run with 366 tests in 68 suites passed after 2.904 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 1.214 seconds.
✔ Suite ListsRouteAddedTest passed after 1.217 seconds.
✔ Test run with 520 tests in 82 suites passed after 1.217 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.008 seconds.
✔ Suite ComponentRenderTest passed after 0.919 seconds.
━ Test run with 140 tests in 24 suites passed after 0.919 seconds with 9 known issues.
```

No changed Swift source emitted a warning on the final runs. The first command still reported the existing ZIPFoundation Package.swift:24:58 watchOS v4 deprecation. An earlier cold build also reported redundant try/await in the existing DataGrimmoryTests. No dependency or unrelated test edits were made. YabaiUI's nine expected issues are in AppThemeAddedTests, covering Blueprint, Detective File and surface aliases. Existing skips were three in FeatureSettings, two in FeatureLibrary and three in AppCore. There were no YabaiApp skips. The focused AppLayoutRuleTest, DesignSystemRuleTest and FeatureMaterialImportRuleTest filter also passed all nine checks.

`git diff --check` exited 0 without output. Formatted the new Swift files with `xcrun swift-format format --in-place`. From YabaiKit/Sources/YabaiApp the following SDK checks succeeded.

```sh
xcrun --sdk iphoneos swiftc -typecheck -warnings-as-errors -swift-version 6 -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios26.0 -module-cache-path ../../.build/frame-modules ScreenAppearance.swift YabaiOrientationDelegate.swift
xcrun --sdk iphoneos swiftc -frontend -parse -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios26.0 ../../../Yabai/Sources/YabaiMain.swift *.swift
```

Final check marker was `iOS helpers typechecked and app sources parsed`. Only the two UIKit helpers received iOS type checking. The parser checked syntax of the shell and YabaiApp sources. I did not try xcodebuild or run the unfiltered suite, as assigned to the reviewer.

## 6. Proposed IOS_PORT_PLAN.md update

Record line 46 implemented with focused Mac validation, pending integrated simulator build, outside-sandbox full suite and iPhone acceptance. Record the existing phone project and thin shell, process graph, live theme and screen-trait preview, first-launch gate, four-tab frame with the Lists placeholder, Library and reader destinations, Settings projection and SourceListOrderTest case 3, Journal, nested Downloads and the EPUB translation host. Keep line 65 open for the entire §31 view scope. Keep the earlier design-system follow-ups for theme previews, Downloads and translation, plus the outstanding device and background-transfer checks. The plan was left untouched.
