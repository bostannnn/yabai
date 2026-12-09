# Slice 18: FeatureTranslation — implementation complete

## 1. Files created or changed

Created eleven files under `ios/YabaiKit/Sources/FeatureTranslation/`:

- `TranslationEngine.swift`
- `AppleTranslationEngine.swift`
- `TranslationService.swift`
- `TranslationSession.swift`
- `TranslationLanguages.swift`
- `TranslationPreferences.swift`
- `DeepLClient.swift`
- `DeepLAccount.swift`
- `DeepLKeyStore.swift`
- `TextSelectionTranslation.swift`
- `TranslationCopy.swift`

Created eleven files under `ios/YabaiKit/Tests/FeatureTranslationTests/`:

- The four ported suites: `TranslationLanguagesTest.swift`, `DeepLClientTest.swift`,
  `TranslationSessionTest.swift`, `DeepLTranslationTest.swift`.
- Added suites: `AddedLanguageAndSelectionTests.swift`, `AddedStoreTests.swift`,
  `AddedDeepLTests.swift`, `AddedLifecycleTests.swift`, `AddedCopyTests.swift`.
- Test support: `HTTPTestSupport.swift`, `TranslationTestSupport.swift`.

Changed `ios/YabaiKit/Package.swift` only by adding the `FeatureTranslation` product,
its target with `CoreModel`, `CoreCommon`, `CoreNetwork`, and `FeatureTranslationTests`.

Changed exactly one existing lower-target declaration: `CoreModel/CoreModel.swift:22`,
`rootUpper(_:)`, is now public. Its body is unchanged. No other lower-target sources changed.
Reused `textKey`, `textEquals`, `textLess`, `rootLower`, `trimmed`, `distinctText`,
`ModelCopying`, `runSuspendCatching`, `CurrentValueFlow`, `ModelFlow`, `TaskScope`,
`PreferencesDataStore` and `LenientJson`.

Overwrote `ios/reviews/feature-translation-swift.md` (this report), replacing the earlier
rootUpper blocker report. No commits, branches, signing changes, Android changes, new
third-party dependencies, or files outside `ios/` were changed. Temporary validation logs
were written under `/tmp/`.

## 2. Kotlin files covered

All ten requested logic files were ported, retaining their file names:

| Kotlin | Swift coverage |
|---|---|
| `TranslationEngine.kt` | `TranslationEngine.swift` protocol; ML Kit implementation replaced by `AppleTranslationEngine.swift` as specified |
| `TranslationService.kt` | State, startup, preference observation, downloads/removal, provider selection and translation fallback; public dependency-injected initializer |
| `TranslationSession.kt` | Open/follow/close, language picks/swap, download/retry, deduplication and the scope-owned collector |
| `TranslationLanguages.kt` | Display names, locale-aware sorting, bibliographic and ISO language normalization, source/target resolution |
| `TranslationPreferences.kt` | Values and protocol; `PreferencesTranslationPreferencesStore` over the caller's `PreferencesDataStore` |
| `DeepLClient.kt` | Usage, batched translation, language mapping, wire defaults, status and transport errors |
| `DeepLAccount.kt` | Key observation, validation/save/removal, usage refresh, hints and translation |
| `DeepLKeyStore.kt` | Protocol; Android crypto replaced by `SecureDeepLKeyStore` and `DeepLSecretStorage` |
| `TextSelectionTranslation.kt` | Selection, phases, failure and next-phase resolution; `CGRect?` bounds |
| `TranslationCopy.kt` | All constants and functions, plus `translationHubSummary`; all 56 constants mechanically compared verbatim |

Explicit exclusions remain unchanged: `DeepLKeyDialog`, `ReaderTranslationOverlay`,
`TranslationLanguageMenu`, `TranslationPanelContent`, `TranslationSettingsContent`,
`LocalTranslationService`, and `TranslationService.create(context, …)`. Their UI belongs
to line 57; dependency wiring belongs to line 45. No other Kotlin logic file was omitted.

## 3. Tests

All **31 Kotlin tests** were ported with their original display names, inputs and assertions:

| Suite | Kotlin | Ported | Skipped/weakened |
|---|---:|---:|---:|
| TranslationLanguagesTest | 8 | 8 | 0 |
| DeepLClientTest | 6 | 6 | 0 |
| TranslationSessionTest | 7 | 7 | 0 |
| DeepLTranslationTest | 10 | 10 | 0 |
| Total | 31 | 31 | 0 |

Swift tests await observable milestones in place of Kotlin's immediate test dispatcher.
HTTP fixtures use an isolated URLProtocol registration per URLSession. The Kotlin
IOException case uses `URLError(.notConnectedToInternet)` as specified.

Added **33 tests**, all named `added…`, bringing this target to **64 tests** in nine suites:

- Eight language/selection tests: all 20 bibliographic codes; all ten requested common
  three-letter codes; legacy aliases, underscores and script subtags; NBSP versus ASCII
  whitespace; sentence boundaries and exactly 400/401 UTF-16 units (also an emoji);
  language names and sorting; literal equality/hashing; pure Apple tag mappings.
- Five store tests: preferences round trip, exact key names, missing defaults, unknown
  provider, nil removal and protocol dispatch; failed/non-UTF-8 secret reads; current and
  repeated save/clear emissions; UTF-8 bytes/account name; write/delete error propagation.
- Ten DeepL tests: every requested status plus 400/404/301; status rejection before a
  failing error body; body fields/headers/URLs for both key kinds and omitted nil context;
  transport failure; real task cancellation of a pending stub request; URLError cancellation
  without a task flag; non-DeepL decoding failures; no device fallback after decoding
  failure; wire defaults/count mismatch; key hints and suffix rules.
- Nine lifecycle tests: fake model preparation and unsupported deletion; concurrent
  idempotent startup; concurrent download deduplication/retry; close during HTTP;
  removal/refresh; remembered alternate language/manual source; delayed supported and
  downloaded discovery/readiness; replacement of an in-flight collector; account usage.
- One copy test covers the dynamic text functions, their branches and the throwing path
  when LanguageMissing is supplied for two supported languages.

Parameterized tests cover 12 HTTP statuses, two key kinds, and three undecodable bodies
(78 case invocations across the 64 test functions). Both required commands pass.

No Kotlin fixtures were generated, as explicitly waived for this slice. No real DeepL,
Keychain or Translation-framework operation was performed by tests. Apple tests use only
pure Foundation language mapping and a fake preparer; neither availability queries nor
installed-session translation is invoked.

## 4. Deviations, platform mappings and questions

### Specified mappings

- `TranslationService.start()` remains synchronous and idempotent, but the supported
  languages/device language now publish from its one startup task. `loaded` only becomes
  true after the subsequent downloaded-language read, and `ready` additionally waits for
  preferences and the key. Kotlin published supported/device language synchronously before
  launching the downloaded read. `normalize` uses the cached supported set, so before it
  arrives it returns nil. The delayed-start test pins this difference.
- Main-thread-confined Kotlin bookkeeping is mutex-protected. Session replacement cancels
  the old task outside the lock and uses a generation token to prevent an obsolete collector
  from publishing. Each collector is launched through the injected `TaskScope`.
- Preferences retain the five Kotlin keys and defaults. The concrete store additionally
  takes the caller's `TaskScope` to bridge its cold mapped `ModelFlow`; construction starts
  no work. `current()` has a real protocol-extension implementation that reads the first
  preference value. The caller supplies the `translation` suite.
- Secret storage has exactly the three requested read/write/delete methods, storing trimmed
  UTF-8 under `deepl_key`. Reads that throw or contain invalid UTF-8 produce nil. Writes and
  deletes throw. Notifications are queued in storage-operation order and delivered outside
  the mutex, including repeated saves/clears. There are no SecItem calls or DataRepository imports.
- Apple supported variants collapse to language tags, English is built in, and model
  preparation is delegated to the UI-owned protocol. Non-English removal throws
  `removalUnsupported`; the service catches it and refreshes. The cached installed-session
  pair is replaced atomically by the actor.
- DeepL uses a chunk-buffering URLSession data-task delegate on the injected session. This
  satisfies the brief's header-before-body requirement without collecting AsyncBytes one
  byte at a time. An initial `data(for:delegate:)` attempt failed the 401/failing-body test;
  the final delegate implementation passes it. Decoder errors stay `DecodingError` and do
  not trigger the DeepL fallback. Cancellation is rethrown, including URLSession cancellation.
- `TranslationCopy.fellBack(.LanguageMissing, …)` is `throws`: Kotlin's `first` throws when
  both supplied languages are supported; Swift likewise throws instead of trapping.

### SDK evidence and APIs for the simulator reviewer

The installed SDKs are **iPhoneOS27.2.sdk and MacOSX27.2.sdk**, rather than SDK 26
installations. Both public interfaces declare the required initializer at lines 186–187:

```swift
@available(iOS 26.0, macOS 26.0, *)
convenience public init(installedSource source: Locale.Language, target: Locale.Language?)
```

Inspected beneath `/Applications/Xcode.app/Contents/Developer/Platforms/`:

- `iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/Translation.framework/Modules/Translation.swiftmodule/arm64e-apple-ios.swiftinterface`
- `MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Translation.framework/Modules/Translation.swiftmodule/arm64e-apple-macos.swiftinterface`

Translation-framework APIs used by production code:

- `LanguageAvailability.init()`, async `supportedLanguages`,
  `status(from:to:)`, and `LanguageAvailability.Status.installed`.
- `Translation.TranslationSession.init(installedSource:target:)`,
  `translate(_:)`, its response's `targetText`, and `cancel()`.

Foundation/CoreGraphics APIs relevant to this mapping: `Locale.Language(identifier:)`,
`languageCode`, language-code `identifier(.alpha2)`/`identifier`, localized language names,
`CGRect`, and the URLSession data-task/delegate APIs. **No iOS-only API is used.**

Availability queries are nonisolated and use fresh local availability objects. The framework's
cached session lacks Sendable annotations in the installed interface, so its import is
`@preconcurrency import Translation`; cached reference and pair replacement remain actor-owned.
The target uses Swift 6 language mode, has no `@unchecked Sendable`, and builds without warnings.
The real framework's runtime behavior was not exercised. No simulator build was attempted.

Neither `.translationTask` nor `prepareTranslation()` is called in this slice. Line 57's
SwiftUI implementation of `TranslationModelPreparer` must own that prompt.

### Questions: retained tablet wording for line 57

These strings are deliberately unchanged:

- `OnThisTablet`: “On this tablet”
- `TranslateFailed`: “Something went wrong on this tablet. Try again, or open it in another app.”
- `ThisTablet`: “This tablet”
- `DeepLDialogBody`: “DeepL words translations better than the tablet does, especially whole sentences. It needs your own key: DeepL's free API plan allows 500,000 characters a month.”
- `DeepLKeyWhere`: “deepl.com › Account › API Keys. Kept on this tablet only”
- `DeepLFailedTranslate`: “DeepL couldn't translate this, and the languages aren't on this tablet yet. Try again, or switch to This tablet below.”
- `fellBack(.Unreachable)`: “DeepL couldn't be reached, so this tablet translated.”
- `fellBack(.LimitReached)`: “DeepL's characters for this month are used up, so this tablet translated.”
- `fellBack(.KeyRefused)`: “DeepL refused the key, so this tablet translated. Check it in Settings › Translation.”
- `fellBack(.LanguageMissing)`: “DeepL doesn't translate {language}, so this tablet did.”
- `fellBack(.Other)`: “DeepL couldn't translate this, so this tablet did.”
- `downloadTitle`: “Translate {names joined with ‘ and ’} on this tablet?”
- Loaded `hubSummary`: “Into {language} · {count} language/languages on this tablet”

The existing “about 30 MB” download copy is also retained verbatim. Phone wording remains
line 57's decision. No design-system change is needed for this logic slice.

## 5. Commands and final output

Required targeted command (exit 0; zero warnings):

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Test addedCopyRetainsKotlinWordingAndBranches() passed after 0.006 seconds.
✔ Suite AddedCopyTests passed after 0.015 seconds.
✔ Test addedRememberingOtherLanguageAndManualSource() passed after 0.008 seconds.
✔ Suite AddedLifecycleTests passed after 0.016 seconds.
✔ Test run with 64 tests in 9 suites passed after 0.016 seconds.
```

Required full command (exit 0; zero warnings/errors across the log):

```text
$ scripts/kit-test.sh --disable-automatic-resolution
✔ Test "finished tasks are forgotten, including failed tasks" passed after 0.013 seconds.
✔ Suite TaskScopeTests passed after 0.013 seconds.
✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.015 seconds.
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.017 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.018 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.018 seconds.
```

The script runs separate test products. Their successful totals are
125 + 64 + 35 + 17 + 33 + 163 + 100 + 99 + 41 + 151 + 61 + 9 = **898 tests**.
The new target's full-run result was `64 tests in 9 suites passed after 0.012 seconds`.
Logs: `/tmp/translation-target.log` and `/tmp/translation-full.log`.
Every build used `--disable-automatic-resolution`; dependencies came from `.build`.
No fetching or bare `swift test` invocation was used.

Other verification:

```text
$ git diff --check
(no output; exit 0)
$ [Python comparison of Kotlin/Swift TranslationCopy constants]
TranslationCopy: all 56 Kotlin constants match Swift verbatim.
$ xcrun swift-format format --in-place [new source and test files]
(no output; exit 0)
```

Inspection used `cat`, `sed`, `grep`, `find`, `wc`, and `git status/diff`. `rg` is unavailable
(`zsh:1: command not found: rg`); searches were scoped to project and relevant SDK paths.
`java -version` reported no installed Java runtime; no Java/Android execution is claimed.
Initial diagnostic runs found the explicit CoreGraphics import requirement, the response
handling regression described above, and the SDK's missing Sendable annotation; these were
resolved before both final successful gates.

## 6. Proposed IOS_PORT_PLAN.md update

Mark slice 18's implementation ready for review: `FeatureTranslation` ports the ten logic
files, adds the Apple engine with injected model preparer and secret-storage adapters, and
exposes only the existing `CoreModel.rootUpper` helper. Record 31/31 Kotlin tests ported,
33 added, no fixtures by the brief's exception, targeted 64 tests and full 898 tests passing
with no warnings.

Record the asynchronous supported-language/readiness timing and Apple's unsupported removal.
Line 45 must provide dependencies, the `translation` preferences suite/caller scope, and the
shared Keychain adapter. Line 57 still owns the five UI files, download prompt/preparer, and
phone wording. The reviewer must run the simulator build and review the implementation;
real Translation-framework execution has not been validated on a device.

`../IOS_PORT_PLAN.md` and parity/design-system files were not edited.

## Fix round 1

All four requested fixes are implemented. The targeted and full offline gates pass.
This section supersedes the earlier report's status-before-body transport description.

### Files changed and Kotlin coverage

Only these existing slice files changed during this round:

- `YabaiKit/Sources/FeatureTranslation/TranslationSession.swift`
- `YabaiKit/Sources/FeatureTranslation/TranslationLanguages.swift`
- `YabaiKit/Sources/FeatureTranslation/DeepLClient.swift`
- `YabaiKit/Tests/FeatureTranslationTests/TranslationSessionTest.swift`
- `YabaiKit/Tests/FeatureTranslationTests/AddedLanguageAndSelectionTests.swift`
- `YabaiKit/Tests/FeatureTranslationTests/DeepLClientTest.swift`
- `YabaiKit/Tests/FeatureTranslationTests/AddedDeepLTests.swift`
- `YabaiKit/Tests/FeatureTranslationTests/HTTPTestSupport.swift`
- `reviews/feature-translation-swift.md` (this appended section)

The behavior changes cover `TranslationSession.kt`, `TranslationLanguages.kt`, and
`DeepLClient.kt`; the assertion correction covers `DeepLClientTest.kt`. Read all ten
slice Kotlin logic files and all four Kotlin test files, including the main-immediate
scope in `TranslationService.kt`. Other logic and the original UI/wiring exclusions
remain outside this fix round. Existing `CurrentValueFlow`, `TaskScope`, `textEquals`,
`rootLower`, `trimmed`, and `LenientJson` are reused; no lower-target change was needed.

No new source files, dependencies, iOS-only APIs, Android changes, commits, branches,
or signing changes. The package declaration, `CoreModel.rootUpper`, and
`reviews/feature-translation.md` are unchanged from the start of this round.

### 1. Session ordering (review P2)

Extracted the collector body into one lock-owned helper. `show` now runs that body
on the current ready service snapshot under the same mutex that changes the generation.
The selection and pair, waiting phase or `.Translating`, and `lastRequest` are published
before the action returns. The caller-owned task performs any requested translation
first, then collects later snapshots. It skips the already-consumed initial snapshot,
including after a failed translation, so merely starting collection cannot retry it.
`alreadyDone` remains intact. Generation checks still protect collection, task
registration and result publication; old-task cancellation remains outside the lock.

Added three permanent tests to `TranslationSessionTest`, each starting from a completed
English → Russian translation and calling the two actions with no intervening await:

- `addedTwoBackToBackSwapsRestoreReadyPair`: `swap(); swap()` restores English → Russian.
- `addedBackToBackPickThenSwapUsesPickedLanguage`: `pickTo("de"); swap()` uses German → English.
- `addedBackToBackFollowReturnsToOriginalSelection`: following the longer selection and
  then the original ends on the original selection.

Each checks immediate publication as well as the eventual card. **All three failed
before the production fix**: the final swapped pair was Russian → English, the German
pick was lost, and the longer selection remained current, respectively. All now pass.

### 2. Java language-tag parsing (review P2)

Normalization now parses before applying the existing prefix fallback and ISO mappings:
2–8-letter language subtags are lowercased, the first three-letter extlang following a
2–3-letter language becomes the language, and all 26 Java grandfathered tags are mapped
case-insensitively. An empty parsed language uses Kotlin's original raw-prefix fallback.
The existing bibliographic/ISO and legacy-code handling stays in place. This implements
the requested metadata parser subset, not a general BCP 47 validator.

Read the installed OpenJDK 21 `LanguageTag.java` grandfathered table from its `src.zip`.
Ran `/tmp/TranslationLocaleProbe.java` using
`/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java`.
The probe uses `Locale.forLanguageTag`, the Kotlin ISO-3 lookup and supported-set check.
These Java results are permanent rows in `addedNormalizeJavaBookLanguageTags`:

| Input | Java language | Normalized with `{en, zh, no, pt, sr, de, tlh}` |
|---|---|---|
| `zh-cmn` | `cmn` | nil |
| `zh-yue` | `yue` | nil |
| `no-bok` | `nb` | nil |
| `no-nyn` | `nn` | nil |
| `en-GB` | `en` | en |
| `pt-BR` | `pt` | pt |
| `zh-Hant` | `zh` | zh |
| `sr-Latn-RS` | `sr` | sr |
| `EN` | `en` | en |
| `de_DE` | `de` | de |
| `i-klingon` | `tlh` | tlh |

Each row also checks normalization when its Java language is supported.
`addedNormalizeJavaGrandfatheredTags` covers all 26 table entries in original and
uppercase forms. Java gives an empty language for `i-enochian`; Kotlin's fallback is
`i`, and the test checks that result. **Both new test functions failed before the fix**;
the four review rows incorrectly returned `zh`, `zh`, `no`, `no`. Both now pass.
Java probe source and log are outside the repository; no Android execution is claimed.

### 3. Pro-key request cardinality (review P3)

Restored `fixture.requests.count == 1` before reading the first request in
`aProKeyGoesToTheProHostAndEnglishIsWrittenAsAmericanEnglish`, matching Kotlin's
`requests.single()`. The strengthened test passed before the production fixes and after
them; this was weakened test coverage, not an observed duplicate-request defect.

### 4. Buffered DeepL transport

Removed the `Transfer` delegate and its mutex/continuation bookkeeping. Calls now use
the injected session's `data(for:)`, then map HTTP statuses after the full response.
Non-cancelled `URLError` still maps to `.Unreachable`; task cancellation and
`URLError(.cancelled)` surface as `CancellationError`. Decoding remains outside the
transport mapping and does not become `DeepLException`.

Replaced the added status-before-body test with
`addedFailingBufferedErrorBodyIsUnreachable`. Its 401 response sends a partial body and
then fails with `.networkConnectionLost`; the fixture now delivers those partial bytes
before the failure. **The revised test failed before the fix** (received `.KeyRefused`)
and now receives `.Unreachable`. Both cancellation tests, all HTTP-status cases,
decoding-error/no-fallback tests, and close/replacement lifecycle tests still pass.

### Test counts, commands and final output

All **31 Kotlin tests are now faithfully represented**, with none weakened, missing or
skipped. Added five permanent test functions this round (three ordering, two Java-language
suites), for **38 added tests and 69 total** in FeatureTranslation. Two existing test
functions were strengthened/changed as described above; the HTTP fixture was adjusted.
No fixtures were generated, consistent with the slice's existing exception.

Before the production fixes, the targeted command exited 1. Six test functions failed:
the three ordering tests, both language-tag tests, and the changed buffered-body test.
The strengthened pro-key test and original cancellation tests passed.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✘ Suite TranslationSessionTest failed after 5.065 seconds with 15 issues.
✘ Test run with 69 tests in 9 suites failed after 5.065 seconds with 74 issues.
Note: Some test targets reported failures:
  - FeatureTranslationTests (Swift Testing)
```

Final targeted run, exit 0:

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Test addedBackToBackFollowReturnsToOriginalSelection() passed after 0.056 seconds.
✔ Test addedTwoBackToBackSwapsRestoreReadyPair() passed after 0.056 seconds.
✔ Suite TranslationSessionTest passed after 0.064 seconds.
✔ Test run with 69 tests in 9 suites passed after 0.064 seconds.
```

Final full run, exit 0:

```text
$ scripts/kit-test.sh --disable-automatic-resolution
✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.015 seconds.
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.018 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.018 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.019 seconds.
```

Full-run products: `125 + 69 + 35 + 17 + 33 + 163 + 100 + 99 + 41 + 151 + 61 + 9`
= **903 tests**. FeatureTranslation's full-run result was
`69 tests in 9 suites passed after 0.063 seconds`. Both final logs contain no warnings,
errors or dependency fetch/update messages. Every test command disabled automatic
resolution; no bare `swift test` or network fetch was used.

Other commands: the local Java source probe (exit 0; final row
`und | language="" | normalized=null | self-supported=und`), `xcrun swift-format format
--in-place` on the changed production files and new-test-containing files (exit 0, no
output), and `git diff --check` (exit 0, no output). File hashes were compared against
the start-of-round snapshot to verify the change scope.

Logs: `/tmp/translation-fix-red.log`, `/tmp/translation-fix-java.log`,
`/tmp/translation-fix-target.log`, and `/tmp/translation-fix-full.log`.

### Deviations, questions and proposed plan update

No additional behavior changes or new questions beyond the requested parser scope and
transport correction. The approved Apple engine/startup/storage mappings and retained
copy remain as documented above. No simulator, live DeepL, real Translation-framework
or Keychain operation was exercised.

`../IOS_PORT_PLAN.md` should record slice 18's one fix round as implemented and ready for
reviewer acceptance: both P2 findings and the P3 assertion addressed, plus buffered
DeepL transport corrected; all three ordering regressions observed red then green;
31 faithful Kotlin tests, 38 added, targeted 69 and full 903 passing offline with no
warnings. Line 45/57 integration and simulator/device validation remain unchanged.
The plan, design system, parity files and review report were not edited.
