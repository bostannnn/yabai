# Slice 18 review: FeatureTranslation

Changes requested: **two P2 behavioral findings and one P3 test-parity finding**. The existing tests pass; the temporary regression tests below expose behavior they do not cover. The specified Apple engine, asynchronous supported-language discovery, TaskScope, preferences and secret-storage mappings were treated as requirements, not defects.

## Findings

### P2 — Publish the new session state before another action can read the previous selection/pair

- Swift: `YabaiKit/Sources/FeatureTranslation/TranslationSession.swift:108–145`, with the stale reads at `:44–50` (`follow`) and `:86–89` (`swap`).
- Kotlin: `../feature/translation/src/main/java/com/example/unifiedreader/feature/translation/TranslationSession.kt:41–47`, `:71–76`, `:93–126`; the production scope uses `Dispatchers.Main.immediate` in `TranslationService.kt:201`.

`show` changes the generation and launches a task, but leaves `current` unchanged until that task consumes service state. A subsequent action is serialized by the mutex yet still reads the previous selection/pair. The generation check protects against obsolete results; it does not make these actions operate on the latest requested state. Kotlin's ready-state collector publishes the new selection/pair before the main-thread action returns, including before translation suspends.

**Inputs and observed results:** start with a fully ready service, languages downloaded, and a completed English → Russian translation of `reluctant` (context `He was ` / ` to leave.`). Make each pair of calls without awaiting between them:

| Calls | Kotlin result from the source | Swift scratch-test result |
|---|---|---|
| `swap(); swap()` | English → Russian | Russian → English; only one effective swap |
| `pickTo("de"); swap()` (German also downloaded) | German → English | Russian → English; the German pick is lost |
| Following card: `follow("reluctant to leave"); follow("reluctant")` | Final selection `reluctant` | Final selection `reluctant to leave` |

In the last case, the second `follow` sees the original selection still in `current`, treats the requested return to that selection as a no-op, and leaves the pending longer selection active. This can leave the card translating text that is no longer selected. These are ready-state failures, independent of the approved asynchronous engine startup.

**Verification:** ran `reviewTwoSwapsOnReadySession`, `reviewPickThenSwapOnReadySession`, and `reviewFollowReturnsToOriginalSelection` in a temporary test file. They first awaited the initial `.Done`, performed the two calls synchronously, then allowed 50 ms for pending work. All three failed the Kotlin-result assertions; the first two reproduced in three runs. Kotlin session execution itself was not run; its result follows from the main-immediate scope and state publication before the first translation suspension. Fix the synchronous selection/pair bookkeeping, or serialize complete action processing so subsequent actions use the latest requested state.

### P2 — Preserve Java language-tag parsing before the ISO-code fallback

- Swift: `YabaiKit/Sources/FeatureTranslation/TranslationLanguages.swift:39–47`, specifically the unconditional split at `:40`.
- Kotlin: `../feature/translation/src/main/java/com/example/unifiedreader/feature/translation/TranslationLanguages.kt:30–46` and `:74–76`.

Kotlin first calls `Locale.forLanguageTag`; taking the prefix before `-` is only its fallback for an empty parsed language. Swift always takes that prefix. Valid Chinese extended tags and legacy Norwegian tags therefore normalize differently. These are ordinary ASCII language metadata, not Unicode edge cases.

With `supported = {"en", "zh", "no"}`:

| Book language | Java parsed language | Kotlin normalization | Swift normalization |
|---|---|---|---|
| `zh-cmn` | `cmn` | `null` | `zh` |
| `zh-yue` | `yue` | `null` | `zh` |
| `no-bok` | `nb` | `null` | `no` |
| `no-nyn` | `nn` | `null` | `no` |

None of the parsed languages is in that supported set; the ISO-3 fallback does not convert `cmn` or `yue` to `zh`. Swift instead accepts the prefix as a supported source language, changing the session's source-language choice. Preserve the parser behavior before applying the existing bibliographic/ISO mappings.

**Verification:** ran `reviewBCP47LanguageParsing`; all four Kotlin-result assertions failed. Also ran temporary Java source probes using the locally installed OpenJDK 21 at `/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java`. The probes exercised `Locale.forLanguageTag`, the same `getISOLanguages`/`getISO3Language` search and supported-set checks; they produced the table above. This is Java-reference execution plus Swift tests, not an Android-module test run. Probe files were deleted.

### P3 — Restore the pro-key test's exact-one-request assertion

- Swift: `YabaiKit/Tests/FeatureTranslationTests/DeepLClientTest.swift:27–34`, specifically `.first` at `:31`.
- Kotlin: `../feature/translation/src/test/java/com/example/unifiedreader/feature/translation/DeepLClientTest.kt:55–63`, specifically `requests.single()` at `:60`.

For key `abc`, text `неохотный`, Russian → English, Kotlin checks that exactly one HTTP request exists. Swift only requires a first request. The free-key and usage tests explicitly restore the cardinality check; this test does not. A duplicate request with the same body passes all its current assertions.

**Verification:** a scratch test restored `requests.count == 1` for the original single-call input and passed. A second scratch test deliberately made two identical calls, then ran the ported URL/body/context assertions: all passed, while the restored Kotlin cardinality assertion failed (`2 != 1`). This demonstrates weakened test coverage, not an observed duplicate-request bug in the current client. Both scratch tests were deleted.

## Kotlin test parity

| Kotlin suite | Kotlin tests | Faithful | Weakened | Missing |
|---|---:|---:|---:|---:|
| TranslationLanguagesTest | 8 | 8 | 0 | 0 |
| DeepLClientTest | 6 | 5 | 1 | 0 |
| TranslationSessionTest | 7 | 7 | 0 | 0 |
| DeepLTranslationTest | 10 | 10 | 0 | 0 |
| **Total** | **31** | **30** | **1** | **0** |

All original test names and behavioral cases are represented. Observable-state waits accommodate Swift task scheduling and the specified asynchronous startup; they do not cover the back-to-back ready-state actions in the first finding. The DeepL suite reuses the shared `en-US` selection rather than its Kotlin-local `en` selection; both normalize to `en` in this setup. No test was skipped for an Android/JVM mechanism.

The implementation adds 33 tests, for 64 permanent tests. This review temporarily added eight Swift scratch tests in total, then removed them all. Four reproduced behavioral failures, one demonstrated the weakened cardinality assertion, and three passed: the original request-count assertion, English display names against Java, and state-change deduplication followed by explicit retry. The seven-test behavioral/comparison run had 71 tests and eight failed expectations across four scratch tests; the separate cardinality run had 65 tests and one intentional failure.

## Coverage and limits

Read and compared all ten requested Kotlin logic files and the eleven Swift source files, all four Kotlin test files, the four ported Swift suites and added test/support files. Also checked the coder's report, port-plan decisions, architecture rules, package diff and `rootUpper` visibility diff.

- Service fallback still catches only `DeepLException` and requires both languages downloaded. The permanent decoding-error test verifies no device fallback; status, transport and cancellation tests pass.
- Account save/remove retain the DeepL/Device provider callbacks. Key/state writes are protected by the same account mutex. Existing save/remove, usage and secret-store tests pass; arbitrary concurrent save/remove schedules were not exhaustively tested.
- Session `lastRequest`/`alreadyDone`, retry, waiting phases and collector replacement were compared. The additional scratch test confirmed that an unrelated `openOnSelect` change does not translate again, while explicit retry does. The permanent close/replacement tests pass. No additional finding is claimed for these branches.
- Selection words/sentence use the ASCII whitespace set and UTF-16 lengths; the supplied NBSP and 400/401 tests pass. Bibliographic codes, common three-letter codes and legacy aliases pass their existing tests. The normalization finding is outside those cases.
- All 62 English language-name inputs in the Java comparison matched Swift. Locale-aware lowercasing followed by UTF-16 sorting matches the Kotlin algorithm; existing ordering tests pass. This was not an exhaustive cross-platform locale-data comparison.
- Preferences keys/defaults and the secret-storage boundary follow the brief. The package adds only the prescribed product/targets; `CoreModel.rootUpper` changes visibility only.
- Compared `TranslationCopy`, including the retained tablet wording. No wording change is requested in this slice.
- Verified `Translation.TranslationSession(installedSource:target:)` in both installed iOS and macOS SDK interfaces at line 187, annotated available from 26.0. No simulator build, live Translation-framework call, system download prompt, real Keychain access or live DeepL request was performed. Framework APIs remain `LanguageAvailability.supportedLanguages`, `status(from:to:)`, installed-session initialization, `translate`/`targetText`, and `cancel`; no iOS-only API was introduced here.

Excluded as instructed: the five Compose screen files, `LocalTranslationService`, and `TranslationService.create` dependency wiring. The latter was read to establish the main-immediate execution context. No Android tests/fixtures were generated or Android code executed; the Java locale probes are the limited reference execution described above. No exhaustive concurrency proof or UI review is claimed.

## Files and validation

Only `ios/reviews/feature-translation.md` remains newly created by this review. All scratch Swift/Java files were deleted; implementation files, permanent tests, the coder's report and files outside `ios/` were not edited. Test caches and diagnostic logs are the only other generated artifacts.

Every package run used `--disable-automatic-resolution`; no dependency fetch was requested. Baseline: 64/64 tests passed. Scratch failures are documented above. After deleting the behavioral scratch tests, the full suite passed: **898 tests**, with no warnings. After deleting the final assertion scratch test, the targeted suite was rerun and passed again.

Commands:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
scripts/kit-test.sh --disable-automatic-resolution
/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java <temporary locale probe>.java
git diff --check
```

Final targeted-suite lines (exit 0):

```text
✔ Test addedRememberingOtherLanguageAndManualSource() passed after 0.006 seconds.
✔ Suite AddedLifecycleTests passed after 0.014 seconds.
✔ Test run with 64 tests in 9 suites passed after 0.014 seconds.
```

Full-suite final lines (exit 0):

```text
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.017 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.017 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.017 seconds.
```

The script reports separate products: `125 + 64 + 35 + 17 + 33 + 163 + 100 + 99 + 41 + 151 + 61 + 9 = 898`.

`git diff --check` produced no output and exited 0; the final scratch-file search returned no files.

Logs: `/tmp/feature-translation-review-baseline.log`, `/tmp/feature-translation-review-scratch3.log`, `/tmp/feature-translation-review-assertions.log`, `/tmp/feature-translation-java-locale.log`, `/tmp/feature-translation-java-normalize.log`, `/tmp/feature-translation-review-final-target.log`, and `/tmp/feature-translation-review-final-full.log`.

## Proposed IOS_PORT_PLAN.md update

Keep slice 18 open for fixes: two behavioral findings (session action ordering; language-tag parsing), plus one weakened request-count test. Record 31 Kotlin tests represented, 30 faithful and one weakened, 33 implementation-added tests, targeted 64 and full 898 passing. Do not mark parity complete until the regressions are fixed and covered. The approved Apple-framework/startup/storage mappings and line 45/57 integration work remain unchanged. No design-system change is needed. The plan was not edited.
