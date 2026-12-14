# Slice 57 — Downloads and translation on iPhone

## 1. Files created or changed

All paths are relative to `ios/`. The two feature modules own their respective UI and screen state. App assembly stays with the hosts.

| Change | Files |
|---|---|
| New in `YabaiKit/Sources/FeatureDownloads/` | `DownloadsSheet.swift` |
| New in `YabaiKit/Sources/FeatureTranslation/` | `ReaderTranslationOverlay.swift`, `TranslationPanelContent.swift`, `TranslationLanguageMenu.swift`, `DeepLKeyDialog.swift`, `TranslationSettingsContent.swift`, `SwiftUITranslationModelPreparer.swift`, `TranslationPromptHost.swift` |
| Updated | `YabaiKit/Sources/FeatureTranslation/TranslationCopy.swift`, `YabaiKit/Package.swift` (only the two direct edges to `YabaiUI`) |
| New in `YabaiKit/Tests/` | `FeatureDownloadsTests/DownloadsSheetAddedTests.swift`, `FeatureTranslationTests/TranslationScreensAddedTests.swift`, `FeatureTranslationTests/TranslationPreparerAddedTests.swift` |
| Updated in `YabaiKit/Tests/` | `FeatureTranslationTests/AddedCopyTests.swift`, `YabaiUITests/SourceRuleDetectionTest.swift` |
| New report | `reviews/translation-downloads-screens-swift.md` |

No existing member was made public. No YabaiUI production addition or theme change. `UISourceRules` walks all targets except its explicit exclusions. Both features were already included. The planted-file test now runs each rule against the two named targets as well as FeatureProbe. No Android, signing, app, generated source, lockfile, design document or plan edits.

## 2. Kotlin coverage

The Downloads rows below refer to `feature/downloads/…/DownloadsSheet.kt`. The remaining Kotlin files are in `feature/translation/…/`. Matching Swift filenames own the implementations unless indicated.

| Kotlin declarations and remembered state | Swift location and behavior |
|---|---|
| DownloadsSheet, snapshot clock, bySection, finishedDays | `DownloadsSheet` ViewModifier, `DownloadsSheetState.update`, `DownloadsList`. AppSideSheet at halfToFull supplies AppPanelHeader, the close action and scrolling. A fresh clock on presentation and each new snapshot feeds the existing summary, group and row functions. AppEmptyState handles zero entries. |
| afterClose, closeSheet, openBookPage | `DownloadsSheetState.open` opens directly on the phone. Its optional closeFirst path queues one callback. `dismissed` drains it once in place of onDismiss. |
| downloadRowMotion, sectionHeading | Flat elements with stable UTF-16 entry IDs, AppMotion.spatial for movement and effects for opacity, respecting Reduce Motion. AppGroupLabel over AppSheetLabel, Clear list only on Finished. |
| DownloadRowContext, displayItem, RunningPanelMargin | `DownloadRowContext`, `DownloadRowModel` using displayItemForDownloads, `DownloadRow.margin`. The host supplies in-memory item resolution. Models refresh on presentation and snapshot changes. Covers load only when drawn. |
| DownloadRunningBlock, DownloadRow | `DownloadRow.runningBlock` in AppPanel with activity, Stop and AppProgressBar. Other rows use AppBookRow and AppBookRowLine. Canceling keeps the bar without Stop. |
| DownloadCover, LaunchedEffect(item.id) | `DownloadRow.cover`, ResolvedLibraryCover with ShelfRow and no read badge, view task keyed by literal item ID. Missing-item icons follow Kotlin. |
| RetryAndRemove, DownloadRowButton | `DownloadRowModel.buttons`, `DownloadRow.buttons`, `DownloadActions.perform`. Tonal pills, cancel and delete icon buttons, chevron for a completed batch. |
| ReaderTranslationOverlay.kt — rememberTranslationSession, scope, startPreferences, disposal | The existing EpubReaderScreenState constructs one session per book with the injected scope. Its dispose closes the session. `ReaderTranslationOverlayState.observeSelection` starts preferences idempotently. No second session. |
| ReaderTranslationOverlay, current, state, expanded, addingDeepL, selection effect, actions, asCard, origin | `ReaderTranslationOverlay`, `ReaderTranslationOverlayState`, `TranslationSurface` and `TranslationPanelModel`. Two view tasks collect current and service state. Expansion survives view updates and resets on selection change. Dialog state is optional. Global bounds are offset into the safe slot. |
| TranslationCard, CardBodyMaxHeight, scroll states | `TranslationSurface`, AppAnchoredCard and `TranslationBodyLayout` wrap short content and scroll past 320 points or the available height. AppFloatingPanel supplies its own header, handle, scrim, bottom or physical right placement. The sheet body scrolls above a pinned footer. |
| TranslationPanelContent.kt — TranslationPanelActions, withoutOpenFull | Overlay state forwards picks and copy, closes or expands, updates provider preferences and presents the dialog. Swap, download and retry use the session directly. Only the card has Open full. |
| TranslationLanguageRow, LanguagePill, open | `TranslationLanguageRow.pill` binds to `TranslationLanguageMenuState.open`. The extra source choice sends nil. Swap disables without a target. |
| TranslationPhaseBody, Title, BodyText, Caption, SelectedText, CardSourceLines, ButtonRow, SkeletonLine | `TranslationPanelModel.Phase` and `TranslationPhaseBody` helpers. All phases and three failure reasons. Two source lines on a card, pulsing skeleton and indeterminate progress in the same surface. |
| DoneBody, FellBack | Panel model and phase body. Short translations use 24 semibold, passages use bodyLarge. Full short entries include both sentences when present. Full passages use Selected, divider and target name. Fallback uses TranslationCopy. |
| TranslationCardFooter, TranslationSheetFooter, Context.openInAnotherApp, ProviderChip, open | Same-named footers, `copyTranslation`, ShareLink, `ProviderChip` and owner.providerOpen. Card hides the footer until done or failed, failure leaves the provider. The chip shows who translated, the menu checks the saved preference. |
| TranslationLanguageMenu.kt — TranslationLanguageMenu, query, extraFirst, languages, onTablet, toDownload, TranslationMenuWidth | `TranslationLanguageMenu` and its owner. AppMenu, AppSearchField, sorted names, Kotlin trim and simple case-insensitive region matching, installed and downloadable groups, downloading text. Pick and dismissal reset search. The kit caps width at 300 per layout.md. |
| DeepLKeyDialog.kt — DeepLKeyDialog, key, checking, problem, scope, save, DeepLKeyField | `DeepLKeyDialogState`, `DeepLKeyDialog`, `deepLKeyDialog` presentation helper. AppDialog hosts AppDialogCard with focused AppTextField. View tasks collect account state and run the check. Checking blocks dismissal, editing and removal. Errors replace supporting text. |
| TranslationSettingsContent.kt — TranslationSettingsContent, service start, state, pickingTarget, adding, openOnSelect, languages | `TranslationSettingsContent`, `TranslationSettingsState`, shared menu owner. The view task starts and collects the service. Target updates preferences and downloads. Add only downloads. Installed rows have no trailing action. Downloading rows show a spinner. |
| TranslateWithGroups, editingKey, LaunchedEffect(hasKey), TranslationService.pick | `providerGroups`, `TranslationSettingsState.dialog`, `observe`, `pick`. Refresh usage when a saved key first appears. Provider rows need an account. Plan and hint require a key, usage requires a positive limit. |

No composable in the six files was skipped. The kit keeps pure width-class placement rules. Android's wide side sheet, tablet reader panel and two-pane settings layout are not drawn. The iPhone uses one column and the reader's existing orientation resolver. Apple language management replaces the Android Remove language button.

## 3. Tests

Current Kotlin sources have 49 Downloads tests (46 plus three unknown-source tests) and 31 Translation tests. These are already ported. The two app repository tests from slice 24 are separate. There are zero Android instrumentation cases for the six UI files, zero newly ported Kotlin tests and zero skipped or weakened cases here.

- Four new Downloads tests cover section and day order, summary, actions and line limits, empty and stopping states, callbacks with distinct entry/item IDs, deferred dismissal, identity across moves, resolution and rendering.
- Eleven new translation screen tests cover live selection changes, expansion, dismissal, clipboard injection, providers, search and picks, phases, retry, key validation and removal, settings usage, built-in and downloading rows with no removal control, phone copy, landscape sizing and renders. The overlay consumes the reader's followsSelection flag, which records the open-on-select path.
- Five new preparer tests cover absent and disappearing hosts, same-pair FIFO success and error, queued and active cancellation and a delayed stale framework completion. Fakes use no system language or live HTTP calls.
- Updated `AddedCopyTests.addedCopyRetainsKotlinWordingAndBranches` for the title, both bodies, all five fallbacks and singular/plural loaded summaries. Extended `SourceRuleDetectionTest.plantedFilesAreDetectedAndRemoved` with two target arguments.

## 4. Platform decisions, integration and questions

### Host contracts

- **Library app line** — Connect `onDownloads` to an `isPresented` binding and apply `DownloadsSheet` as a modifier. Supply `snapshot: DownloadEntriesSnapshot`, `itemResolver`, `coverImageUrlProvider: LibraryCoverURLProvider`, `onCoverVisible: LibraryCoverVisibleAction` and `onDismiss`. Install `libraryCoverImageLoader` and the existing cover environment. The button uses `snapshot.buttonState` (activeCount, progress, hasFailed). Drawing the ring and dot remains with the host.
- **Downloads controller and navigation** — `onCancel`, `onRemove`, `onRetry` and `onReadEntry` take entry ID. `onClearCompleted()` clears history and keeps files. `onOpenBookPage(selectedItemId, sourceType)` is immediate over Downloads. Attach the book presenter inside the optional `bookPagePresentation` slot. Controller actions, auto-clear, delete and Undo remain in AppCore.
- **Line 45** — Construct one `SwiftUITranslationModelPreparer()`, inject it into `AppleTranslationEngine(preparer:)` and attach `.translationModelPreparer(preparer)` once high in the visible view tree. Build `TranslationService` with the shared scope, preferences, client and SecureDeepLKeyStore using the Keychain adapter. Pass `translation: service` and `translationOverlay: { AnyView(ReaderTranslationOverlay(session: $0, service: service)) }` to `epubReaderFactory`. The existing reader hides chrome and clears Readium selection on session close. A following card lets page gestures through. Readium's selection-cleared event closes that session. Manual cards and panels dismiss on outside taps.
- **Line 60** — Push `TranslationSettingsContent(service:)` in the host's scrolling column with gutter, content insets and navigation bar. Use `translationHubSummary(state:)` on the hub. No repeated title. The reusable card is `DeepLKeyDialog(account:hasKey:onDismissRequest:)`. Both new callers use the kit's modal host.

### Framework and behavior

`SwiftUITranslationModelPreparer.prepare(source:target:)` queues one configuration at a time. Request UUIDs distinguish repeated pairs. The SwiftUI task calls `prepareTranslation()` via `TranslationPreparationSession` and returns success or the thrown error. Caller cancellation drops that request and resumes it with CancellationError. No attached host or host disappearance fails waiters with `TranslationPreparationError.noHost`. Late results cannot finish a successor. The presenter stays separate from the framework type declaration to avoid AppKit's ApplicationServices.Translation name collision.

Direct iOS-only uses are UIKit's `UIPasteboard.general.string`, `.textInputAutocapitalization(.never)` and `.keyboardType(.asciiCapable)` behind the iOS guard. The injected clipboard closure defaults to NSPasteboard on macOS. ShareLink, TranslationSession.Configuration, translationTask and prepareTranslation are shared APIs. As requested, Open in… shares the **translation** and is disabled until available. Android shares the selection even before completion. The provider menu adds “Private, offline”. The usage count is a supporting line above the bar to keep long numbers readable at phone width.

**Questions and retained behavior** — Canceled entries remain under Finished and tapping the row still opens the selected page, as Kotlin does. Only a completed single item has Read. Malformed stored formats fall back to the entry title and icon if conversion throws. An inconsistent LanguageMissing fallback with two supported tags has no caption if the existing throwing copy helper fails. The unchanged tablet_android drawable represents This iPhone. The design system has no phone icon yet.

### Changed copy and proposed design-system text

| TranslationCopy member | Phone text |
|---|---|
| OnThisTablet, ThisTablet | On this iPhone · This iPhone |
| TranslateFailed | Something went wrong on this iPhone. Try again, or open it in another app. |
| DeepLDialogBody | DeepL words translations better than the iPhone does, especially whole sentences. It needs your own key: DeepL's free API plan allows 500,000 characters a month. |
| DeepLKeyWhere | deepl.com › Account › API Keys. Kept on this iPhone only |
| DeepLFailedTranslate | DeepL couldn't translate this, and the languages aren't on this iPhone yet. Try again, or switch to This iPhone below. |
| fellBack Unreachable | DeepL couldn't be reached, so this iPhone translated. |
| fellBack LimitReached | DeepL's characters for this month are used up, so this iPhone translated. |
| fellBack KeyRefused | DeepL refused the key, so this iPhone translated. Check it in Settings › Translation. |
| fellBack LanguageMissing | DeepL doesn't translate {language}, so this iPhone did. |
| fellBack Other | DeepL couldn't translate this, so this iPhone did. |
| downloadTitle | Translate {names joined with “ and ”} on this iPhone? |
| hubSummary, loaded | Into {language} · {count} language/languages on this iPhone |
| DownloadHeading | Download |
| downloadBody, both counts | A one-time download. After that it works with no internet. |

Keep “Translated on this device” and the Kotlin constant names. ReaderTranslation should document Apple-managed downloads with Apple's size prompt, the phone wording above, no language removal action, English built in, and one caption under the group, “To remove a language, open the Settings app › Apps › Translate.” Document translated-text sharing, the provider menu subtitle, following cards at any length, portrait bottom and landscape 360-point right panels and the temporary tablet icon. Downloads follows the existing phone layout. No new kit token is needed. The named AppFloatingPanel, AppTextField and AppSettingsRow standalone READMEs were absent. Layout, ReaderTranslation, AppDialog, AppSettingsGroup and the kit implementations supplied their guidance.

## 5. Verification

The five requested filters passed on macOS, with no warning in a changed target. Final output from the local logs follows.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureDownloadsTests
✔ Suite DownloadsSheetAddedTests passed after 0.206 seconds.
✔ Test run with 87 tests in 12 suites passed after 0.206 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Suite TranslationScreensAddedTests passed after 0.433 seconds.
✔ Test run with 85 tests in 11 suites passed after 0.434 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 0.771 seconds.
✔ Test run with 129 tests in 22 suites passed after 0.772 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 1.727 seconds.
✔ Test run with 366 tests in 68 suites passed after 1.728 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.250 seconds.
✔ Test run with 156 tests in 27 suites passed after 0.250 seconds.

git diff --check
(exit 0, no output)
```

Source checks used rg, sed and git diff. The new Swift files were formatted with xcrun swift-format. The supplied cache lacked workspace-state.json. I checked all 11 cached checkout HEADs against Package.resolved with git rev-parse. My first cache registration lacked SwiftPM's basedOn field. SwiftPM rebuilt local working copies and attempted an optional GRDB SQLiteLib submodule clone, which failed. I registered the existing verified GRDB checkout in SwiftPM's regenerated local metadata. No successful network fetch was needed. ZIPFoundation's manifest warns about watchOS v4. The cold build also reported existing unnecessary try/await warnings in Grimmory tests. No full-suite or simulator build was run.

I inspected all five ImageRenderer PNGs under `YabaiKit/.build/slice57-renders/` in Graphite at 393 points. Downloads uses AppSheetLayout with its native scrolling wrapper disabled for capture, showing all four sections, the three days and the last batch. The real card and sheet show the language controls and translation, with Copy and Open full or the pinned Copy translation and Open in… actions. The initial short card left unused space and the Mac renderer skipped the native scroll area in the sheet. I changed the content to fit first and scroll only on overflow, then inspected the new images. The settings and dialog captures show the groups, hint, plan, usage, caption and dialog actions. Mac ImageRenderer draws placeholders for the native switch and editable field. Those controls still need device inspection.

**Unverified on a phone** — Simulator compilation, gestures and animated transitions, actual cover loading, modal stacking, keyboard focus and ASCII input, popovers during rotation, selection handles, Readium coordinates and safe areas, long-text scrolling, clipboard and system share presentation, Apple's download prompt and installed models, real Keychain and DeepL. The kit field sets its own default keyboard internally, so confirm the outer ASCII request on iOS. The full suite remains with the outside-sandbox reviewer.

## 6. Proposed IOS_PORT_PLAN.md update

Record line 57 as implemented in FeatureDownloads and FeatureTranslation with Mac owner, queue, source-rule and render coverage. Downloads opens half-to-full and keeps the sheet below the book page. The shared translation overlay uses selection bounds, pass-through following cards, rotating reader panels, translated-text sharing, settings and the DeepL dialog. SwiftUITranslationModelPreparer owns the Apple prompt queue and reports noHost without a visible presenter. Retain the app button and controller work, line 45 assembly, line 60 host, independent review, simulator build, full suite and device parity checks as open.
