# Slice 28 — AppCore source contracts

## 1. Files created or changed

- Changed `YabaiKit/Package.swift`: added only the `AppCore` library product, target, and `AppCoreTests` target. Production dependencies are `CoreModel`, `DataRepository`, and `FeatureSettings`. No `CoreCommon` import or dependency is needed: `CurrentValueFlow`, the ordered collections, string helpers, and `currentEpochMillis` are public in `CoreModel`.
- Created `YabaiKit/Sources/AppCore/SourceSyncResults.swift`.
- Created `YabaiKit/Sources/AppCore/RemoteCoordinatorSupport.swift`.
- Created `YabaiKit/Sources/AppCore/AppViewModelSupport.swift`.
- Created `YabaiKit/Sources/AppCore/AppProgressSyncNoticeController.swift`.
- Created `YabaiKit/Sources/AppCore/SourceSyncTimes.swift`.
- Created `YabaiKit/Tests/AppCoreTests/RemoteCoordinatorSupportTest.swift` and `SourceContractsAddedTest.swift`.
- Created this report, `reviews/app-core-source-contracts-swift.md`.

`AppCore` owns these source-neutral contracts and helpers. It contains no server names or concrete server imports. No other target's sources, Android files, signing settings, parity files, or external Markdown files were changed. No commits, branches, dependency additions, or fetches.

## 2. Kotlin coverage and exclusions

All paths below are under `app/src/main/java/com/example/unifiedreader/`.

| Kotlin file | Ported scope | Deferred scope and reason |
|---|---|---|
| `SourceSyncResults.kt` | Whole file: request protocol, progress value, preparation and both result enums, including success defaults | None |
| `RemoteCoordinatorSupport.kt` | Whole file: all three generic types, both overloads of refresh/connect/persist, refresh preparation, success message and both private URL helpers | None |
| `AppViewModelSupport.kt` | `withStoredSession`, `userFacingMessage`, `associateNotNull` | App-state typealiases: line 30; the three server conversions: lines 40–42 |
| `AppProgressSyncNoticeController.kt` | Only `progressPushWarningMessage` | Notice model: line 30; controller and other notice helpers: line 34 |
| `SourceSyncTimes.kt` | `SourceSyncTimeStore`, plus the specified `syncTimes` projection | `rememberSourceSyncTimes` Compose view/lifecycle: line 46; Android preference-opening mechanism replaced by the specified UserDefaults suite |

Public visibility is available to future server modules; the optional URL helpers remain private. All callback closures are synchronous and non-escaping. Persistence reads the current session only in the fallback branch, checks identity against the original fallback account, then saves once. A supplied password still triggers the matching-session callback before its result is discarded, as Kotlin does.

## 3. Tests

The supplied slice has **16 applicable Kotlin tests** in `RemoteCoordinatorSupportTest.kt`; all **16 are ported**, **0 weakened**, **0 missing**, **0 skipped**. Their original names are retained as Swift Testing display names, with camel-case Swift function names. A mechanical comparison confirmed all 16 names in order and all **47 original assertions** retained. The test titled “prepare remote refresh input accepts saved public http session” retains its actual HTTPS/missing-API-key validation-failure case, despite its misleading original name.

The three private test types are retained in Swift form. `TestStoredSession` implements the lower target's `StoredSourceSession` contract and retains the token fields used by the cases; `TestStoredSessionStore` exposes `CurrentValueFlow` and records saves. Broader Android app tests that construct real server coordinators remain for line 43, as specified. No Android execution or Kotlin fixtures were available or claimed (the brief supplies no SDK/fixture route).

**28 added tests**, all named `added…`:

- Seven sync-time tests: never synced; Int64 write/read and exact uppercase preference key; stored zero; nil suite; updates/removal and `SourceType` order; second instance reads the first instance's writes; default epoch milliseconds and negative-value rejection. Every non-nil test suite is unique and removed with `defer`.
- Three error-message tests: LocalizedError preserving message whitespace; blank/missing description falls back to type name; NSError localized description.
- Two progress-warning tests: no failures; exact sentence from the first failure.
- Two session-to-connection tests: nil and non-nil session with nil backup; full-state comparison checks changed and preserved fields, including message, error status, connecting status, and cover preload.
- Two ordered-map tests: nil filtering/replacement in original insertion order; UTF-16-distinct string keys.
- Success message without a warning (also an empty warning retaining the trailing separator); both execution-result success defaults; progress-value Kotlin string/Float equality (NaN and signed zero).
- Nine remote-helper tests: validation order and missing fields; password whitespace and callback order; blank user/invalid optional backup during refresh; missing/invalid saved sessions and refresh callback order; current renewed credentials for an overlapping account; different-account isolation; new-session precedence/no-session no-op; four-argument conversion; save error and cancellation propagation with exactly one attempt.

Focused suite: **44 tests, 3 suites**, all passed, no skips. Full suite reports **1,136 tests** across its separate test executables; all runs passed. Nine existing tests were skipped: two tablet layout cases, legacy preferences migration, two Metal cases unavailable in this sandbox, the real Keychain integration test, the opt-in 256 MiB benchmark, and two Kotlin source-scanner tests. No new target warnings or other compiler diagnostics in the final runs.

## 4. Deviations and questions

The following are explicit Swift/platform adaptations; no additional intentional behavioral change was introduced:

- Sealed hierarchies are labelled enums. Generic connection/request types gain `Equatable` and `Sendable` conditionally; sessions retain `StoredSourceSession`'s existing constraints. Values holding sessions are not `Hashable`. Result format counts use `ModelOrderedMap`.
- `associateNotNull` returns `ModelStringMap<R>`, which currently requires **`R: Hashable & Sendable`**. This narrows the generic API compared with Kotlin's unconstrained `R`; it is required by the specified existing return type. No lower target was edited or replacement map invented.
- `userFacingMessage` is a **public extension on `Error`**, using LocalizedError, then the NSError user-info description, then the simple Swift type name. The mandated empty-name fallback is `"unknown error"`; Kotlin uses its reflection class name fallback. Swift runtime type names need not match JVM names.
- The sync-time store uses UserDefaults suite `source_sync_times`, source raw-value keys, and Int64 milliseconds instead of Android SharedPreferences/Hilt. The initial `syncTimes` snapshot is read eagerly at initialization, rather than Kotlin's lazy preferences opening. Defaults objects are opened on access so the final class stays checked `Sendable` without unsafe conformance.
- `syncTimes` is a per-store `CurrentValueFlow`, initialized in source order and updated synchronously after each `markSynced` on that store. This replaces the specified data projection of the Compose listener. It does not subscribe to writes made through another store instance or direct UserDefaults changes; `lastSyncedAt` reads those writes and a newly initialized store loads them. UI lifecycle integration remains deferred. Nil suite keeps nothing; no legacy migration/file is created.
- Swift persistence is `async throws`; underlying save failures and cancellation escape unchanged. No JVM/Android coroutine machinery or detached work is introduced.
- Swift properties are value-type fields and the original Kotlin `internal` surface is public across modules, as requested. String decisions/equality reuse the CoreModel UTF-16 helpers; progress Float equality preserves Kotlin NaN/signed-zero behavior.

Questions: none blocking. The existing generic map constraint is recorded above for future callers. No iOS-only API was used, and no simulator/device validation was performed for this logic-only slice.

## 5. Commands and final output

Reads and searches were scoped to the supplied project files and their lower-target contracts. `rg` was unavailable, so subsequent searches used `grep`/`find`. Formatting used:

```sh
xcrun swift-format format --in-place YabaiKit/Sources/AppCore/*.swift YabaiKit/Tests/AppCoreTests/*.swift
```

The first 16-case run passed with one unused test-binding warning; that binding was removed. The final focused and full checks used the cached resolved dependency and disabled automatic resolution:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
scripts/kit-test.sh --disable-automatic-resolution
git diff --check
```

Final focused output (exit 0):

```text
✔ Test addedSyncTimeDefaultUsesEpochMillisecondsAndRejectsNegative() passed after 0.030 seconds.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.033 seconds.
✔ Suite SourceContractsAddedTest passed after 0.041 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.041 seconds.
```

Final full output (exit 0; each test executable reports separately):

```text
✔ Test addedSecondSyncTimeStoreReadsFirstWrite() passed after 0.015 seconds.
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.017 seconds.
✔ Suite SourceContractsAddedTest passed after 0.018 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.018 seconds.
```

The full log contains 15 successful test-run summaries totaling 1,136 reported tests; its last summary above is AppCoreTests, not the package-wide count.

The test-name/assertion comparison returned:

```text
Kotlin names equal Swift display names: True count: 16
Kotlin assertions: 47 Swift port assertions: 47
```

`git diff --check` produced no output. The package diff is exactly the three added declarations; the existing dependency pin is unchanged. The production-source scan found no concrete server references, unsafe Sendable conformance, forced operations, or detached tasks.

## 6. Suggested port-plan and parity updates (reviewer applies)

Mark queue line **28** complete: five source files in new `AppCore`, depending on `CoreModel`, `DataRepository`, `FeatureSettings`; all named contracts/helpers ported; UserDefaults sync-time store and ordered CurrentValueFlow projection ready for settings wiring. Record 16/16 Kotlin cases plus 28 added tests, focused 44 passing, full 1,136 reported with nine existing skips, no warnings. Leave lines 30, 34, 40–43 and 46 responsible for their deferred declarations and integration.

Add partial-coverage notes to these existing checklist entries; do not mark whole screens or sync workflows complete:

| Checklist location | Partial coverage from slice 28 | Still outstanding |
|---|---|---|
| `parity/data-sync.md:26` (“Token refresh”) and `:275–279` (“Credential storage”) | Generic session persistence preserves a current renewed session for the same account and restores metadata; request/connect/refresh preparation contracts are available | Concrete server conversions/coordinators and runtime wiring |
| `parity/data-sync.md:263–267` (“Library auto refresh”, last-sync times) and `:293` (SharedPreferences → UserDefaults) | `SourceSyncTimeStore` uses the required suite/key format and publishes positive times | Auto-refresh scheduling and success-call-site wiring |
| `parity/journal-lists-downloads-settings.md:234` (source hub status) and `:240–251` (connected source/sign-in form) | Sync progress/result contracts, session hydration/reset, normalized connect input, saved-session reuse and HTTP warning text | Form rendering/actions and real server coordination |
| `parity/journal-lists-downloads-settings.md:283–287` (first-connect page) | Connection/result contracts preserve warning versus failure information and session updates preserve existing error messages | First-sync flow and page integration |
| `parity/journal-lists-downloads-settings.md:404` (unknown sync time; upload warning after successful sync) | Missing/nonpositive sync time is nil; exact partial-upload warning text is available | Settings presentation and controller integration |

The four specified contract-owner rows under “The `app` split” can now reference this implementation. Keep the existing owners and target order unchanged.
