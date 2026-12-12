# Slice 57 — Downloads and translation, fix round 1

All eight regressions failed on the supplied working tree before any production edits. All eight now pass. The five requested offline filters exited 0 on macOS. Swift Testing counted 831 tests, including three existing skips.

## 1. Files changed this round

Paths are relative to `ios/`. The slice was already uncommitted.

| Directory | Files |
|---|---|
| `YabaiKit/Sources/FeatureDownloads/` | `DownloadsSheet.swift` |
| `YabaiKit/Sources/FeatureTranslation/` | `SwiftUITranslationModelPreparer.swift`, `TranslationPromptHost.swift`, `DeepLAccount.swift`, `DeepLKeyDialog.swift`, `TranslationCopy.swift`, `TranslationService.swift`, `TranslationSettingsContent.swift`, `ReaderTranslationOverlay.swift`, `TranslationLanguageMenu.swift` |
| `YabaiKit/Tests/FeatureDownloadsTests/` | Added `DownloadsRoundOneTests.swift` |
| `YabaiKit/Tests/FeatureTranslationTests/` | Added `TranslationRoundOneTests.swift`. Updated the existing refusal assertion in `TranslationScreensAddedTests.swift` to match `.validation(.KeyRefused)`. |
| `reviews/` | Added `translation-downloads-screens-round-1-swift.md` |

No edits to either earlier report, YabaiUI, app wiring, dependencies, Android, signing, design files or the port plan. No Stump-specific code.

## 2. Kotlin coverage

- Downloads follows `DownloadsSheet.kt` and `DownloadEntryDisplay.kt` for current row resolution, with time, labels and groups from `DownloadsSheetModel.kt`.
- Translation follows `TranslationService.kt`, `TranslationSession.kt`, `TextSelectionTranslation.kt` and `TranslationPanelContent.kt` for download failure and retry. The SwiftUI presenter and its cancellation paths are specific to Apple’s Translation framework.
- `DeepLAccount.kt`, `DeepLKeyDialog.kt` and `TranslationCopy.kt` separate validation from local storage. `TranslationSettingsContent.kt`, `ReaderTranslationOverlay.kt`, `TranslationLanguageMenu.kt` and `TranslationPanelContent.kt` define collection, session identity and menu behavior.

All six UI files from the review are covered. Other queue, persistence, provider and translation behavior was outside the eight findings. Kotlin was read from source. No Android execution or new Kotlin fixtures.

## 3. Tests and findings

The modules contain 49 Downloads and 31 Translation Kotlin tests. The earlier ports retain all 80. The six UI files have zero Kotlin UI tests. This round added eight Swift regressions, with zero new Kotlin ports, omissions or weakened assertions. The output pairs below use the original failing run and the final target runs. Once the new APIs existed, I passed the revision to the mounted sheet, checked its row model and extended the lifecycle and error assertions.

### 1. P1 — Prompt cancellation

`losingPromptTaskWithoutCancellingDownload` uses the real service, session, Apple engine download path and presenter with English installed and a sleeping prompt for French. Cancelling only that prompt originally left French downloading, with no failed tag or retry prompt. The preparer now maps prompt cancellation to `.promptEnded` for a live caller. The existing service clears the in-flight tag. The test verifies `.Failed(.Download)` before and after reopening, the failure copy and a fresh request ID on Try again. The service download path is unchanged.

```text
✘ Test losingPromptTaskWithoutCancellingDownload() failed after 5.141 seconds with 5 issues.
✔ Test losingPromptTaskWithoutCancellingDownload() passed after 0.476 seconds.
```

### 2. P2 — Presenter replacement

`replacedPreparerAfterUnmount` mounts the real modifier in an NSHostingView. A used to retain its request and B refused work. Only the prompt background now takes the preparer's object identity, so the surrounding content keeps its state. Replacing A releases its waiter with `.noHost`, A refuses new work immediately and B accepts it. Removing B releases its waiter and both instances refuse further requests. The test cancels unexpected waiters on failure to avoid a hang.

```text
✘ Test replacedPreparerAfterUnmount() failed after 0.136 seconds with 5 issues.
✔ Test replacedPreparerAfterUnmount() passed after 0.407 seconds.
```

### 3. P2 — Caller cancellation wins over detach

`callerCancelledBeforeDetach` queues French and German, cancels both callers and detaches in the same main-actor turn. Both originally threw `.noHost`. The continuation now delivers a Result. The caller checks cancellation before unwrapping either outcome. Both tasks throw CancellationError, the queue empties and late cancellation handlers cannot resume either request twice.

```text
✘ Test callerCancelledBeforeDetach() failed after 0.137 seconds with 2 issues.
✔ Test callerCancelledBeforeDetach() passed after 0.407 seconds.
```

### 4. P2 — Catalog changes under an open sheet

`changedCatalogForUnchangedEntry` mounts a completed single item whose queued title is “book-1”. The replacement resolver originally received zero calls. A revision change now rebuilds each entry model in place using the saved clock and zone. It preserves sections, day labels and motion IDs. The test checks one lookup, “The Glass Hotel”, the new cover URL and “Emily St. John Mandel · 09:15”. An unchanged revision and snapshot produce zero further lookups.

```text
✘ Test changedCatalogForUnchangedEntry() failed after 0.019 seconds with 1 issue.
✔ Test changedCatalogForUnchangedEntry() passed after 0.149 seconds.
```

### 5. P2 — Local DeepL key write failure

`successfulValidationFailedWrite` stubs HTTP 200 and a failing secure write. The dialog originally showed the generic DeepL refusal. The account now identifies an error from the write itself, preserving the underlying thrown error for public saveKey callers. The dialog stays open, shows the local message, enables retry and clears the error on edit. HTTP 403 keeps the Kotlin refusal and performs zero writes.

```text
✘ Test successfulValidationFailedWrite() failed after 0.135 seconds with 1 issue.
✔ Test successfulValidationFailedWrite() passed after 0.150 seconds.
```

### 6. P2 — Models removed in system Settings

`externalLanguageRemovalWhileAway` removes German from the fake engine between settings observations. German previously stayed installed and blocked Add. The settings observation now refreshes on appearance, and the mounted settings view refreshes on return to the active scene phase. The reader overlay refreshes on appearance. The test checks the English-only group, one-language hub count, German in the available menu and a new download from Add. It also exercises the scene transition and reader appearance in NSHostingView.

```text
✘ Test externalLanguageRemovalWhileAway() failed after 2.255 seconds with 4 issues.
✔ Test externalLanguageRemovalWhileAway() passed after 0.490 seconds.
```

### 7. P3 — Service and session replacement

`changingInjectedServiceInPlace` mounts both public views and replaces A with B at the same identity. B previously had zero supported-language reads and never became ready. The child views that store the owners and run their tasks now use service identity in settings and both service and session identity in the overlay. B starts once and becomes ready. A's session is released while its service scope stays live. Saving a key on each service triggers a usage request only from B's settings collector. Releasing A's own scope then releases A.

```text
✘ Test changingInjectedServiceInPlace() failed after 1.191 seconds with 4 issues.
✔ Test changingInjectedServiceInPlace() passed after 0.307 seconds.
```

### 8. P3 — From search after choosing the book language

`bookLanguageKeepsFromSearch` uses an English book, German override and the first three letters of German’s localized name (“Ger” in English). Reopening previously cleared the query and listed all three installed languages. The extra row now closes From and sends nil while preserving the search. Reopening restores the German match. To has its own empty search. An ordinary From pick or outside dismissal clears the From query.

```text
✘ Test bookLanguageKeepsFromSearch() failed after 0.128 seconds with 2 issues.
✔ Test bookLanguageKeepsFromSearch() passed after 0.150 seconds.
```

## 4. Public API, host seams and platform differences

- The Library host must pass `itemsRevision: Int` to `DownloadsSheet` after `snapshot:`. Advance it whenever the catalog items returned by `itemResolver` change, including metadata or cover changes. Keep it stable for unrelated redraws. A new presentation or snapshot still refreshes grouping and time. The cover visibility task remains keyed by item ID as in Kotlin.
- `TranslationPreparationError.promptEnded` indicates that the SwiftUI prompt ended while its caller remained live. A detached host still fails live waiters with `.noHost`. A cancelled caller receives CancellationError.
- `TranslationService.refreshInstalledLanguages()` uses the service scope and the existing private refresh. On cold start it uses the startup refresh so supported-language discovery precedes readiness. The app can observe changes made in iPhone Settings without an in-app removal action.
- New iOS copy in `TranslationCopy.DeepLKeySaveFailed` reads “Couldn't keep the key on this iPhone. Try again.” Add this field error to the design system’s ReaderTranslation guidance. Kotlin provides no local-write message.
- No new iOS-only framework API. The existing iOS guarded clipboard and input APIs remain `UIPasteboard.general.string`, `textInputAutocapitalization(.never)` and `keyboardType(.asciiCapable)`. Scene phase and the Translation framework APIs are shared. No new Kotlin parity questions.

## 5. Commands and final output

Inspected with `git status --short`, `git diff HEAD`, `rg`, `cat` and `sed`. Formatted the touched Swift files with `xcrun swift-format format --in-place`. Test logs were captured under `YabaiKit/.build/57-*.log`. The initial name filter also matched ten existing AccessFixRoundOneTests, which passed. The narrower reruns selected only the two new suites. No dependency fetch. The final runs reported only ZIPFoundation’s existing watchOS v4 manifest deprecation.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter RoundOneTests
✘ Test run with 7 tests in 1 suite failed after 5.142 seconds with 23 issues.
✘ Test run with 1 test in 1 suite failed after 0.019 seconds with 1 issue.
Note: Some test targets reported failures:
  - FeatureTranslationTests (Swift Testing)
  - FeatureDownloadsTests (Swift Testing)

scripts/kit-test.sh --disable-automatic-resolution --filter '(Translation|Downloads)RoundOneTests'
✔ Test run with 7 tests in 1 suite passed after 0.158 seconds.
✔ Test run with 1 test in 1 suite passed after 0.020 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureDownloadsTests
✔ Suite DownloadsSheetAddedTests passed after 0.220 seconds.
✔ Test run with 88 tests in 13 suites passed after 0.220 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Suite TranslationRoundOneTests passed after 0.490 seconds.
✔ Test run with 92 tests in 12 suites passed after 0.491 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 0.776 seconds.
✔ Test run with 129 tests in 22 suites passed after 0.776 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 2.348 seconds.
✔ Test run with 366 tests in 68 suites passed after 2.348 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.189 seconds.
✔ Test run with 156 tests in 27 suites passed after 0.190 seconds.

git diff --check
(exit 0, no output)
```

The existing skips are two Library tests requiring iPhone UI automation and one EPUB test for Android FragmentActivity restoration. No skips in Downloads, Translation or YabaiUI. No full-suite or simulator run. Live Apple prompt ordering, real model removal, Keychain writes and DeepL were not exercised on a phone.

## 6. Proposed IOS_PORT_PLAN.md update

Record line 57 as fixed through review round 1 with eight regressions and five passing macOS filters. Document the required Library revision, the prompt and caller cancellation distinction, installed-language refresh on return, and the local key-write copy. Leave the outside-sandbox full suite, simulator build, phone verification and host wiring to the reviewing and integration sessions.
