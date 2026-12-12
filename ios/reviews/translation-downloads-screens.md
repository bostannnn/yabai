# Slice 57 review — Downloads and translation screens

**Keep line 57 open.** The most serious failure leaves a language stuck in Downloading after the prompt task ends. A separate host lifetime issue can leave a caller waiting indefinitely. All five permanent suites passed.

## Findings

Each finding was reproduced in a temporary Swift test on macOS. Kotlin results are from source inspection. The Apple prompt has no Kotlin equivalent, so its reference is the iPhone contract in brief item 8 and `../IOS_PORT_PLAN.md:1518`. Swift filenames below are in `YabaiKit/Sources/FeatureTranslation` or `FeatureDownloads` unless qualified. Kotlin filenames refer to the matching Android feature.

### 1. P1 — Cancelling just the prompt task can block all retries for that language

- **Input** — Start an English-to-French translation with only English installed. Tap Download. Cancel the task running the prompt while it awaits preparation, let its cancellation reach the preparer before host disappearance, then detach and reattach. Keep the application scope alive.
- **Kotlin and contract** — `TranslationService.kt:123–135` removes the tag after a completed or failed download. `TranslationPanelContent.kt:176–180,192–204` offers Try again on failure. Android has no separate SwiftUI task to cancel. A disappearing host should release the request and leave the live service able to retry.
- **Swift** — `TranslationPromptHost.swift:10–16`, `SwiftUITranslationModelPreparer.swift:78–87` and `AppleTranslationEngine.swift:51–54` forward the prompt's `CancellationError` to the still-live service task. `CoreModel/SuspendCatching.swift:10–17` rethrows it before `TranslationService.swift:163–167` clears the tag. Lines 147–155 then reject another download. `TextSelectionTranslation.swift:133–141` keeps returning Downloading. Detach finds no active request left to fail with `noHost`.
- **Ran** — `losingPromptTaskWithoutCancellingDownload` used the real service, session, Apple engine download method and preparer, with fake language availability and a sleeping prompt. The download task exited. After reopening, requesting French again and retrying, there was no prompt, no failed tag, a spinner in Settings and still `.Downloading(["fr"])` in the reader. This establishes the failing order, not how often iOS delivers it. Clear the in-flight tag on exceptional exit while preserving caller cancellation.

### 2. P2 — Replacing the presenter in place leaves the old presenter attached after unmount

- **Input** — Mount one `.translationModelPreparer(a)`, replace its argument with `b` at the same SwiftUI identity, then remove the host. Request French through an engine retaining `a`.
- **Contract** — There is no Kotlin host. With no visible modifier, the chosen policy is immediate `noHost`.
- **Swift** — `TranslationPromptHost.swift:7–16` ties attachment to appearance alone. The replacement gets the disappearance callback. `SwiftUITranslationModelPreparer.swift:23–34,40–49` still accepts work on the old instance. No view observes its configuration to start the task, and no timeout or later detach is scheduled.
- **Ran** — `replacedPreparerAfterUnmount` mounted the actual modifier in an `NSHostingView`. After removal the old instance accepted a request and retained it through 12 layout passes. I cancelled it to end the test. The unbounded wait follows from the remaining resume paths. This requires instance replacement. Keeping one stable presenter throughout line 45 assembly avoids this path. Key the attachment lifetime to the supplied instance.

### 3. P2 — Detachment can replace caller cancellation with a host error

- **Input** — Queue French and German, cancel both callers and synchronously detach on the same main-actor turn.
- **Contract** — No Kotlin queue. Brief item 8 and the project cancellation rule require caller cancellation to propagate. A live waiter losing its host gets `noHost`.
- **Swift** — `SwiftUITranslationModelPreparer.swift:30–37,44–53,64–68` schedules cancellation on the main actor. Detach can resume both continuations first. The throwing await skips the cancellation check on line 50.
- **Ran** — `callerCancelledBeforeDetach` received `TranslationPreparationError.noHost` from **both** already-cancelled callers. The queue emptied without a double resume. Check cancellation on the throwing return path as well.

### 4. P2 — Downloads keeps stale book data when the Library changes independently

- **Input** — Open a completed single-book row before the Library resolves its ID. Then supply a resolver returning “The Glass Hotel” for that ID with the sheet still open and the same queue snapshot.
- **Kotlin** — `DownloadsSheet.kt:103–107,159–166,205–206,313–318` remembers grouping and time, and resolves the displayed item from the current row context. `DownloadEntryDisplay.kt:15–18` prefers the catalog item. The host reads current Library items in `app/…/UnifiedReaderScaffold.kt:757–761`. The updated row can show “The Glass Hotel”.
- **Swift** — `DownloadsSheet.swift:27–33,109–121,174–189,249–257,297–305` freezes the resolved item, title and line when visibility or snapshot changes. A different resolver alone never updates those values or the item supplied to the cover.
- **Ran** — `changedCatalogForUnchangedEntry` mounted the real modifier. First resolution produced the queued fallback “book-1”. Replacing the resolver made zero calls. A fresh row model produced “The Glass Hotel”, and changing just the entry timestamp triggered the new resolver. Invalidate resolved rows when catalog data changes, keeping the clock and grouping keyed to the snapshot.

### 5. P2 — A local save failure tells the user DeepL refused a valid key

- **Input** — Check and save with a successful usage response, followed by a failing secure-storage write.
- **Kotlin** — `DeepLAccount.kt:47–58` converts only a client `DeepLException` to a failure reason. A store exception propagates outside that catch. `DeepLKeyDialog.kt:43–51,112–114` does not assign a DeepL refusal to it. Kotlin supplies no local-storage error copy.
- **Swift** — `DeepLAccount.swift:69–82` and `DeepLKeyStore.swift:47–54` distinguish validation from storage. `DeepLKeyDialog.swift:40–51` maps every other thrown error to `.Other`. `TranslationCopy.swift:93–99` then says “DeepL said no. Check the key and try again.”
- **Ran** — `successfulValidationFailedWrite` used one stub HTTP 200 response and a throwing storage adapter. The dialog stayed open, the key remained unsaved and the field showed that exact message. Keep storage failures separate from validation. A new local-error string needs a copy decision under item 9.

### 6. P2 — Settings and the menu retain a language removed through iPhone Settings

- **Input** — Start with English and German installed. Follow the removal caption, remove German outside the app and reopen Translation settings with the same service.
- **Kotlin** — `TranslationSettingsContent.kt:73–93` and `TranslationService.kt:138–143` refresh installed languages after the in-app removal. The iPhone decision replaces that action with system Settings.
- **Swift** — `TranslationSettingsContent.swift:18,38–46,56–64,140–155` observes the cached service state. The existing `TranslationService.swift:124–143,147–155,227–239` starts once and refuses a download for a cached installed tag. Returning to the page never rereads installed languages.
- **Ran** — `externalLanguageRemovalWhileAway` removed German directly from a fake engine between two settings observations. There was still only one installed-language read. German stayed in the installed group, the hub reported two languages, and Add issued no download. This crosses the slice 18 service boundary. Coordinate a refresh on return from system Settings with the service or host owner. No in-app Remove action is needed.

### 7. P3 — Replacing the service at a stable view identity leaves the original owners active

- **Input** — Replace service A and its session with B and its session while retaining the same view identity.
- **Kotlin** — `ReaderTranslationOverlay.kt:35–39,54–55` keys session creation and preference startup to the service and collects the supplied flows. `TranslationSettingsContent.kt:33–35` starts and collects B.
- **Swift** — `ReaderTranslationOverlay.swift:13–15,103–107,118–120` and `TranslationSettingsContent.swift:19–20,103–106,155` keep the initial references in `@State` and use unkeyed tasks.
- **Ran** — `changingInjectedServiceInPlace` mounted both public views. B had zero supported-language reads and unloaded preferences after replacement. Changing view identity started B and made it ready. The current reader already keys visits by item and factory in `FeatureReaderCore/ReaderHost+Views.swift:53–58`, so this is an in-place dependency change, not ordinary book navigation.

### 8. P3 — “The book's language” loses the From search

- **Input** — On the same card with an English book and German override, type “Ger” in From, choose “The book's language”, then reopen From.
- **Kotlin** — `TranslationLanguageMenu.kt:38–43,55–66,75–78` clears the remembered query on ordinary picks and outside dismissal. The extra row in `TranslationPanelContent.kt:84–91,125,140–151` only closes the pill and sends null. Reopening retains “Ger” and the German match.
- **Swift** — `TranslationLanguageMenu.swift:51–59,86–89` resets the search on every pick and each opening.
- **Ran** — `bookLanguageClosesAndClearsSourceQuery` restored English correctly, but reopening yielded an empty query and all three installed languages. Preserve the Kotlin exception unless the reset is explicitly accepted.

## Test coverage

| Scope | Kotlin cases | Faithful ports retained | Weakened in slice 57 | Missing |
|---|---:|---:|---:|---:|
| Six reviewed UI files | 0 | 0 | 0 | 0 |
| Downloads feature logic | 49 | 49 | 0 | 0 |
| Translation feature logic | 31 | 31 | 0 | 0 |

I matched all 80 Kotlin test names to Swift, checked the diff for changes to existing assertions and ran both targets. The logic counts carry forward the earlier ports. I did not repeat the earlier line-by-line assertion audits. The two app repository cases are outside these module counts. No UI case was skipped.

The slice adds four Downloads tests, eleven translation screen tests and five preparer tests. They check model values, callback IDs, owner actions, live flows, persistence, dialog validation, queue order and late results. The render assertions check dimensions and pixel variation. I inspected the five 393-point images. The Downloads capture bypasses native scrolling. The switch and editable field render as Mac placeholders. The following-card test calls `pageTapped()` directly. Actual following cards rely on the reader's selection-cleared event.

`AddedCopyTests.swift` changed only expected strings. `SourceRuleDetectionTest.swift` retained FeatureProbe and added both targets. Neither is excluded by `UISourceRules.swift`. The package adds exactly the two YabaiUI edges. I found no theme edits, new Stump logic, SF Symbols, raw sheet or alert calls, literal feature font sizes or detached tasks. The copy diff matches item 9. The provider subtitle and removal caption match items 5 and 7.

## Other checks and limits

- Reviewed all of `DownloadsSheet.kt`, `ReaderTranslationOverlay.kt`, `TranslationPanelContent.kt`, `TranslationLanguageMenu.kt`, `DeepLKeyDialog.kt` and `TranslationSettingsContent.kt`. No requested file was left out. Checked section order, day groups, action eligibility, the direct phone page callback and optional one-shot after-close action, cover IDs, card and sheet selection, phase content, provider choice, usage, dialog gating and the settings rows. Grouping, filtering and phase models are built by owners outside the view bodies.
- Traced line 45 through the EPUB overlay factory, follower and session-close handling, and line 60 through the settings content and hub summary. The phone uses the kit half-to-full sheet, anchored card, floating reader panel, menus and dialog. The translated-text share and clipboard paths, and omission of language removal buttons, follow the brief.
- Read the installed iPhoneOS SDK interfaces for `_Translation_SwiftUI.translationTask` and `TranslationSession.Configuration` / `prepareTranslation()`. The signatures match the modifier. The interfaces do not establish prompt cancellation order. No live downloads, real Keychain, DeepL network, device gestures, Readium selection geometry, keyboard, clipboard, sharing, rotation or modal stacking were exercised. No simulator, Android execution or full Swift suite. The full suite remains with the outside-sandbox reviewer.

## Verification and handoff

Only `reviews/translation-downloads-screens.md` remains from this review. Deleted `YabaiKit/Tests/FeatureTranslationTests/Slice57Review.swift` and `YabaiKit/Tests/FeatureDownloadsTests/Slice57ReviewDownloads.swift`, then reran both affected filters. Scratch tests asserted the observed failure modes, so passing them confirms reproduction. The only build warning seen was ZIPFoundation's existing watchOS v4 deprecation.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice57Review
✔ Test run with 7 tests in 1 suite passed after 0.766 seconds.
✔ Test run with 1 test in 1 suite passed after 0.764 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureDownloadsTests
✔ Suite DownloadsSheetAddedTests passed after 0.222 seconds.
✔ Test run with 87 tests in 12 suites passed after 0.223 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Suite TranslationScreensAddedTests passed after 0.478 seconds.
✔ Test run with 85 tests in 11 suites passed after 0.478 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 1.666 seconds.
✔ Test run with 129 tests in 22 suites passed after 1.666 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 7.095 seconds.
✔ Test run with 366 tests in 68 suites passed after 7.095 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.336 seconds.
✔ Test run with 156 tests in 27 suites passed after 0.336 seconds.

git diff --check
(exit 0, no output)
```

**Suggested plan entry** — Line 57 implemented and independently reviewed on macOS. Keep open for cancellation, lifetime and UI state fixes with regression coverage. Record the system-language refresh dependency and the local save-error copy question. Leave simulator, full-suite and phone checks pending. No plan or design files were edited.
