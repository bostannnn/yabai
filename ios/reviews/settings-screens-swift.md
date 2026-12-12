# Slice 60 — Settings screens and first launch on iPhone

## 1. Files created or changed

All changes are inside `ios/`. The feature owns the screens, their presentation state and the Files picker. The app supplies current data and handles the actions.

- Changed `YabaiKit/Package.swift` only at the `FeatureSettings` target. Added `FeatureNavigation`, `FeatureTranslation` and the copied `THIRD_PARTY_NOTICES.md` resource. Both dependencies match Android's module graph. Their dependencies are CoreModel, CoreCommon, YabaiUI and, for Translation, CoreNetwork. None lead back to Settings.
- Added the Swift files in the coverage table under `YabaiKit/Sources/FeatureSettings/`, plus `FilesImportPicker.swift` and `THIRD_PARTY_NOTICES.md`. This checkout has no separate SettingsScreen logic file. Changed existing `SourceStartFlow.swift` only to house the content heading beside the mode and choice copy. This is the first-launch title owner allowed by `UISourceRules`. The screens and owner live in `SourceStartFlow+Views.swift`.
- Changed `YabaiKit/Sources/YabaiUI/AppTextField.swift`. The defaulted parameter `contentType: AppTextContentType? = nil` leaves existing fields alone. The three roles are `.username`, `.password` and `.URL`. Only fields with a role get the input modifiers. No existing slice 19 member was made public. No source rule was changed. All three rule suites already scan FeatureSettings.
- Added `SettingsScreensAddedTests.swift`, `SettingsFlowAddedTests.swift` and `SettingsRendersAddedTests.swift` under `YabaiKit/Tests/FeatureSettingsTests/`, plus this report, `reviews/settings-screens-swift.md`.
- Left Android, Gradle, shared Markdown, the app shell, dependency pins, signing, theme implementation and generated files alone.

## 2. Kotlin coverage

The left column names all 13 files under `feature/settings/src/main/java/com/example/unifiedreader/feature/settings/`. Logic referenced below stays in its existing Swift files.

| Kotlin file and declaration | Swift owner and mapping |
|---|---|
| SettingsScreen.kt — SettingsScreen, orderedSources, hub, pageContent | `SettingsScreen.swift` orders entries through `orderedSourceSettingsEntries`, binds the hub and dispatches every page. Source order uses `SourceOrderSettingsGroup`, Translation uses `TranslationSettingsContent(service:)`, Tags invokes host content. No update state or actions. |
| SettingsScreen.kt — usesSidePane, hubScrolled, pageScrolled, hubScroll, pageScroll, scrolled, latestOnScrolledChanged, LaunchedEffect | `SettingsLayout+Views.swift` holds `SettingsScreenState` and per-route scroll flags. The screen reports the visible value initially and on change with the current callback. No side pane, default right-hand Theme, side padding or simultaneous two-pane scroll flags. |
| SettingsScreen.kt — AppScreenBack, transitionFor | `SettingsPage+Views.swift` holds `SettingsRoute`, `SettingsTransition.between`, `SettingsDestinationOwner` and `SettingsDestination`. Native push/pop handle forward/backward. At the same depth, content fades through with the kit's motion and reduced-motion handling. A notice has a second destination above the list. |
| SettingsPage.kt — SettingsPage, parent, fromKey, SettingsPageSaver, SettingsTagsPage | Reused `SettingsPage.swift` for every value, title, parent and key. Host saves `page?.key ?? ""` and restores with `SettingsPage.fromKey`. `SettingsPage+Views.swift` adds `SettingsTagsPage(summary:content:)`. |
| SettingsLayout.kt — SettingsScrollReporter, LocalSettingsScrollReporter, SettingsPageContainer, scrollState, report, snapshotFlow and disposal | `SettingsLayout+Views.swift` uses `AppScreenHost`, `appTopBar`, scroll geometry and explicit owner injection. Retains the hub's scroll flag beneath pushed pages and drops popped page flags. No 800-wide cap, width classes, side-pane resolver or wide rendering. The existing 560/640 layout helpers are unchanged. |
| SettingsHub.kt — SettingsHub, translation start and collection, ThemeCoverPreview | `SettingsHub+Views.swift` holds `SettingsHubState`, groups, rows and preview. It uses the slice 19 summaries, `translationHubSummary(state:)` and a service-keyed view task. Version is a plain row. No auto-check or update control. |
| ThemeSettingsPage.kt — ThemeSettingsPage, options, themeTileGroups, ThemeTileGroup | `ThemeSettingsPage+Views.swift` uses the existing grouping, appends a restored hidden legacy selection, shows the chosen description and uses two columns on Compact. No three/four-column branch. |
| ThemeSettingsPage.kt — ThemeTile, ThemePreview, ThemeCovers | `ThemeTile` with `AppPanel` and shared `ThemeCovers` artwork. The 96-point thumbnail uses each mode's generated palette. The hub and launch covers use the live theme. The count-based filter `AppTileGrid` has no cover slot. |
| SourceSettingsPage.kt — SourceSettingsPage, formState, form, readingRows, editing, ServerGroup | `SourceSettingsPage+Views.swift` holds `ServerPresentation`, `ServerPageOwner` and `SourceSettingsPage`. Stored session gates Server, Library and reading defaults. The inline form closes on Done. The error appears above Server. Signed out shows the form and the two Kotlin help lines. |
| SourceSettingsPage.kt — ServerStatus, SettingsPageLine | `ServerStatus` in the same file uses the existing connection helpers. `SettingsPageLine` lives with the other shared layout in `SettingsLayout+Views.swift`. No wide trailing status branch. |
| SourceLibraryGroup.kt — SourceLibraryGroup, actionState, syncRunning, coverProblem, FailedCoversRow, expanded | `SourceLibraryGroup+Views.swift` holds `SourceLibraryPresentation`, the sync, cover and failure rows, and `LibraryGroupOwner`. Includes the error-only fallback, retry gates and per-cover reasons on expansion. |
| SourceLibraryGroup.kt — RowMoreMenu, open, RowProgressBar | Separate menu bindings drive `RowMoreMenu` with `AppMenu` and `AppMenuItem`. `SyncBarOwner` and `SyncBar` apply `syncProgressFillAfter` during one sync. Cover progress uses its own reported fraction. Both use `AppProgressBar`. |
| ReadingDefaultsGroup.kt — ReadingDefaultsGroup, ReadingDefaultsLibraryRow, controls | `ReadingDefaultsGroup+Views.swift` renders the joined rows and note, omitting absent controls. Word labels and layout segments stack below the library name. No inline wide variant. |
| ServerConnectionForm.kt — ServerConnectionForm, fieldsEnabled, actionState, ServerFormFields | `ServerConnectionForm+Views.swift` holds `ServerFormOwner.Presentation` and `Field`. Bindings read the host's connection and call the matching action. Reuses `toFormState`, `canSubmit` and `buildServerConnectionActionState`. No two-column branch. First launch omits Name and fills the column with Connect. |
| ServerConnectionForm.kt — ServerPasswordField, isPasswordVisible, ServerConnectionStatus, ServerConnectButtonLabel, SettingsButtonProgressIndicator | `ServerFormOwner` controls Show/Hide. Field placeholder supplies Saved, presentation supplies the status, Connect/Reconnect and spinner state. Uses `AppButtonSpinner` and the kit's normal button height. |
| SyncStatusSettingsPage.kt — SyncStatusSettingsPage, SyncQueueHeader, SyncSourceGroup, SyncQueueRowItem, SyncGoneGroup | `SyncStatusSettingsPage+Views.swift` holds `SyncPagePresentation`, grouped rows and actions. Reuses the existing values, queue and gone grouping, pill, last attempt and six-row queue limit. Gone rows are uncapped. No confirmation for Keep on this device. |
| FilterChipsSettingsPage.kt — FilterChipsSettingsPage, selectedSource, visiblePanels, defaultPanels, hiddenPanels, order, reorderState, FilterPanelRow | `FilterChipsSettingsPage.swift` holds `FilterChipsOwner` and the page. Tab order uses `inRailOrder`, selection initially follows declaration order. A new kit reorder state per source handles consecutive moves, switches hide/show, the last visible panel cannot be switched off, and Reset emits defaults. |
| LicensesSettingsPage.kt — LicensesSettingsPage, LicenseNoticePage, rememberThirdPartyNotices, notices, component and blocks | `LicensesSettingsPage+Views.swift` holds the pages and `NoticesOwner`. A view task reads and parses `Bundle.module` at `ThirdPartyNoticesAssetName` off the main actor. It checks cancellation before publishing. Missing or unreadable yields empty lists, an unknown component shows the Kotlin fallback. |
| SourceStartFlow.kt — SourceStartMode, SourceStartFlow, page, pageBack, back handler, shown, entry | `SourceStartFlow+Views.swift` holds `SourceStartOwner`, standalone navigation and the initial-server variant. Native Back returns to choices. The direct entry and Add a server root use the kit's Back control and internal edge action to close. Existing mode and `startChoiceLine` are reused. |
| SourceStartFlow.kt — SourceStartChoices, SourceStartChoice, SourceStartPage, SourceStartLead | `SourceStartChoices`, `SourceStartOwner.Choice`, `AppScreenHost` and `SourceStartHeading` show the unconnected servers, Files and the first-launch-only Not now. Compact gutter only. No wide margins, width cap or extra tablet top inset. |
| SourceStartFlow.kt — SourceConnectPage, signingIn, LaunchedEffect, canConnectAnother, sync | `SourceConnectPage`, `ConnectPresentation`, `SourceStartOwner.signIn/startSync` and a keyed view task. Only a completed local sign-in triggers `onServerConnected` then `onSync`. Existing `firstSyncState` drives running, failed, idle, warning and saved states. Open library is available as soon as the session exists. |

### Line 46 integration

- Put `SettingsScreen` in the existing Settings tab stack. Supply `page`, `onPageChanged`, `themeMode`, `onThemeModeSelected`, `sources`, `sourceOrder`, `onSourceOrderChanged`, `libraryFilterPanelsBySource`, `onLibraryFilterPanelsChanged`, `syncSettings`, `onRetrySync`, `onKeepUploadsOnDevice`, `onLibraryDirectionSelected`, `onLibraryReaderModeSelected`, `versionName`, `contentTopInset` (defaults to zero) and `onScrolledChanged`. Optional `state` is a `SettingsScreenState`. Pass `tagsPage: SettingsTagsPage(summary:content:)` from Library and `translationService: TranslationService` when available. Nil omits each respective row. The app builds the service and attaches its translation preparer. It also owns theme persistence, startup and the root theme modifier.
- Supply each `SourceSettingsEntry` with `sourceType`, `connection`, `connectivity`, `readingDirectionLibraries`, `readerModeLibraries`, `lastSyncedAtEpochMillis` and `actions`. Wire `RemoteSourceSettingsActions.onDisplayNameChanged`, `onBaseUrlChanged`, `onBackupBaseUrlChanged`, `onUsernameChanged`, `onPasswordChanged`, `onConnect`, `onSync`, optional Kavita `onFastSync`, `onPreloadCovers`, `onRetryFailedCovers`, `onCancelCoverPreload` and `onClearCoverCache`. Feed updated values back, including every field edit. Credentials stay with the existing session store. The sync projection from the Android scaffold is still line 46.
- Present `SourceStartFlow` outside the tab bar. The host checks `firstLaunchPending`, marks completion and handles launch-source selection. Supply `mode` (.firstLaunch or .addSource), ordered `servers`, `onImportFile`, `onServerConnected`, `onOpenLibrary`, `onClose` and optional `initialServer`. If retaining `owner` across reconstruction, create `SourceStartOwner(initialServer:)` with that server. A supplied owner carries its own page. App wiring for `SourceStartRoute.kt` is excluded.
- Files calls `onImportFile()` at the tap. For Kotlin's close-and-open-Local route, present a picker on the persistent host from that callback. The Library import button can call the same `FilesImportState.present()`. Attach `.filesImportPicker(isPresented:onPick:)` to that host with the binding to `isPresented`. If the start flow stays mounted, pass its optional `onPick` to use the modifier built into the flow instead. Use one presenter per tap. Single selection uses `UTType.item`. Failure and cancellation dismiss quietly. Pass the original URL to DataLocal, which owns security-scoped access and copying to Documents.

### Bundled notices

`YabaiKit/Sources/FeatureSettings/THIRD_PARTY_NOTICES.md` lists 11 components above the first rule. Every entry contains the parser's “full text follows” marker. As in Kotlin, each notice appends the entire shared section. The resource preserves the original texts byte for byte, including original whitespace. Rendering follows the existing parser's heading, reflow, backtick and separator rules. Paths below are relative to `YabaiKit/.build/checkouts/` unless stated otherwise.

| Component | Linked path and text source |
|---|---|
| Manrope | `YabaiUI/Resources/Manrope.ttf`. SIL OFL from `../docs/design/system/project/fonts/OFL.txt` relative to ios. |
| Material Symbols Rounded | The drawable wording from `../THIRD_PARTY_NOTICES.md` is retained. The iOS paths are in `YabaiUI/Generated/AppIconPaths.swift`. The Apache 2.0 text is shared with `DifferenceKit/LICENSE`. |
| GRDB.swift 7.12.1 | GRDB through CoreDatabase, DataRepository and FeatureLibrary. `GRDB.swift/LICENSE`. |
| Readium Swift Toolkit 3.11.1 | FeatureReaderEPUB links ReadiumShared, ReadiumStreamer and ReadiumNavigator under the iOS condition, with ReadiumInternal. `swift-toolkit/LICENSE` plus `LICENSE-AccessibleDfa` and `LICENSE-IaWriterDuospace.md` from `swift-toolkit/Sources/Navigator/EPUB/Assets/Static/readium-css/fonts/` in the copied Navigator assets. |
| ZIPFoundation 3.0.2 | ReadiumZIPFoundation directly in FeatureReaderComics and via ReadiumShared. `ZIPFoundation/LICENSE`. |
| Unrar.swift 0.5.4 | Unrar and Cunrar in FeatureReaderComics. `Unrar.swift/LICENSE.txt` and `Unrar.swift/Sources/Cunrar/license.txt`. |
| CryptoSwift 1.10.0 | ReadiumStreamer. `CryptoSwift/LICENSE`, including its acknowledgement. |
| DifferenceKit 1.3.0 | ReadiumNavigator. `DifferenceKit/LICENSE`. |
| Fuzi 4.0.1 | ReadiumFuzi in ReadiumShared and ReadiumStreamer. `Fuzi/LICENSE`. |
| SwiftSoup 2.14.8 | ReadiumShared and ReadiumNavigator. `SwiftSoup/LICENSE`. |
| Zip 2.1.2 | ReadiumShared. `Zip/LICENSE`. Zip also links its Minizip target. Its notice from `Zip/Zip/minizip/unzip.c` refers to zlib terms. The checkout has no separate MiniZip LICENSE. Included the terms from the installed SDK's `usr/include/zlib.h` header, identified by `xcrun --show-sdk-path`. |

Checked all 11 pins against the package manifests. Excluded GCDWebServer 4.0.1 and SQLite.swift 0.17.0 because only ReadiumAdapterGCDWebServer and ReadiumAdapterLCPSQLite use them. Neither adapter is linked. No resolved entry is exclusively a test dependency. The test-only targets and documentation plug-in are outside the linked products. The iOS graph is manifest evidence, pending a simulator build.

## 3. Tests

Android has 52 module tests, zero for these composables. The existing 49 executable ports and three named skips are unchanged. The skips cover legacy SharedPreferences migration and two Expanded side-pane cases. There are no new skips. Slice 60 adds 15 Swift Testing cases to the prior 88 registered tests.

- Eight in `SettingsScreensAddedTests` cover ordered hub groups, values and optional services, server status precedence, navigation and notices, scroll reports, generated theme selection, server actions and editing, progress and failures, and the controlled form with AutoFill roles.
- Six in `SettingsFlowAddedTests` cover waiting, failed and gone uploads with Keep on this device, drag sequences and switches, bundled notices and missing files, picking and cancelling, launch choices and Back, sign-in and first sync through Open library.
- One in `SettingsRendersAddedTests` renders the production content at 393 points in Paper outside native navigation and scrolling. Images are under `YabaiKit/.build/slice60-renders/`. I inspected the hub, connected server, sign-in, first launch, Connect, first sync, theme and upload queue. The hub starts with Appearance, Version has no chevron, the server's Edit and overflow actions fit, reading controls stack, launch has a single column and the selected theme has a check and outline. Mac ImageRenderer substitutes yellow placeholders for editable fields. I also inspected native AppKit captures of both forms, which show the labels, addresses, username, empty secure field and full-width launch action. These are smoke renders, with no raster equality claim. No Android fixture generation or simulator build.

## 4. Platform decisions and questions

- Settings uses the iPhone's existing tab stack with no hub title or buttons. Native gestures handle pushed pages. The compact Server row puts the requested status pill under the account, leaving room for Edit. Android's narrow variant joins the label and account after a dot. Fast sync requires both Kavita and the callback. Reading defaults and choices use the kit's row metrics. Filter chips use tab pills in place of Android's segments. Themes use generated palettes, including System and all eleven fixed choices.
- Copy changes are confined to the agreed mappings. Version uses “Version” and the host value. The update-check text and “Check for updates daily” are absent. Slice 19 already maps “System Dynamic” to “System” and its description to “Follow the phone's appearance: Paper in light, Graphite in dark.” Source order reuses “The source menu lists your sources in this order.” The new notices describe the iOS resources and packages. There were **zero** occurrences of “tablet” in the module's production copy to replace. The test name about tablet orientation stays unchanged.
- iOS-only usage in the changed code is UIKit's `UITextContentType.username`, `.password`, `.URL`, SwiftUI `.textContentType`, `.keyboardType(.URL)`, `.textInputAutocapitalization(.never)`, `.autocorrectionDisabled()` and `.toolbar(.hidden, for: .tabBar)`. The kit supplies iPhone toolbar placements, automatic navigation-bar background, compact menu popovers and the root edge gesture. `NavigationStack`, `.navigationDestination`, `.fileImporter` and `UTType.item` also compile on macOS. No system alerts or new sheets.
- Device checks remain for the system Back gesture, restored nested navigation, tab and toolbar glass, keyboard and saved-password suggestions, drag versus scrolling, the Files provider and security-scoped import, live server actions, Translation prompts and the first-install gate. The host must persist the page key, construct stores and services and retain the flow when appropriate. No password is persisted by these views.
- Questions for review. The Kotlin notice page appends every full text to each marked component. That makes notices long with the iOS inventory. This behavior is preserved. The first-sync message says that the server opens first on launch. The host decides launch routing. No change was made to either rule.

## 5. Commands and final output

The five filters passed with 658 registered tests and three pre-existing skips, using the local resolution. No full-suite invocation, package fetch, simulator or signing operation. The only build warning was the external `ZIPFoundation/Package.swift:24` declaration of watchOS v4. No compiler warnings from changed targets. The nine known issues in `YabaiUITests` are the existing `AppThemeAddedTests` expectations for surfaceCard (six), Blueprint (two) and Detective File (one). AppLayoutRuleTest, DesignSystemRuleTest and FeatureMaterialImportRuleTest passed.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Suite SettingsScreensAddedTests passed after 1.872 seconds.
✔ Suite SettingsRendersAddedTests passed after 1.872 seconds.
✔ Test run with 103 tests in 21 suites passed after 1.873 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureNavigationTests
✔ Test "io fallback retries and resumes preferences observation" passed after 0.022 seconds.
✔ Suite SourceNavigationPreferencesStoreTest passed after 0.022 seconds.
✔ Test run with 21 tests in 5 suites passed after 0.022 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Test externalLanguageRemovalWhileAway() passed after 1.402 seconds.
✔ Suite TranslationRoundOneTests passed after 1.403 seconds.
✔ Test run with 92 tests in 12 suites passed after 1.403 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.025 seconds.
✔ Suite ComponentRenderTest passed after 3.373 seconds.
━ Test run with 140 tests in 24 suites passed after 3.374 seconds with 9 known issues.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.358 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.428 seconds.
✔ Test run with 302 tests in 48 suites passed after 0.430 seconds.
```


Also ran focused source reads, `xcrun swift-format format --in-place` on new Swift sources and tests, and `git diff --check` (silent). A local Python check against the pins and original licence bytes printed `13 verbatim texts verified; 11 pins checked`. Raw filtered logs are under `YabaiKit/.build/s60-<target>.log`.

## 6. Port plan and design-system handoff

For `../IOS_PORT_PLAN.md` line 60, record the Settings and first-launch screen implementation, the two feature dependencies, AutoFill parameter, Files picker, 11-component notices and passing targeted Mac checks. Keep simulator and device validation pending. Line 46 still owns the stores, controllers, sync projection, launch gate, tab integration and Library import presentation. The Settings and First launch parity sections can distinguish these implemented screens from pending app integration.

The design system should name Reading › Translation when available, optional Tags, the compact Server pill position, the generated theme thumbnails and the Filter chips tab pills. Document URL, username and password AutoFill roles on AppTextField, and that the iPhone notices inventory follows the linked products. Keep the existing iPhone About and first-launch decisions. No shared documents were edited.
