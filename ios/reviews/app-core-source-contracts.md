# Slice 28 review — AppCore source contracts

## Findings

**No findings.** I found no concrete behavior mismatch outside the mapping decisions supplied in the brief, no missing scoped declaration or branch, and no weakened or missing Kotlin test. This is a review of the uncommitted implementation; no production code was changed.

The following comparisons were checked against the Kotlin source, with the agreed enum shapes, public visibility, error-message mapping, and UserDefaults/flow mapping treated as requirements rather than defects.

| Area | Kotlin source | Swift source | Review result and evidence |
|---|---|---|---|
| Connect preparation, both overloads | `app/src/main/java/com/example/unifiedreader/RemoteCoordinatorSupport.kt:75–176` | `YabaiKit/Sources/AppCore/RemoteCoordinatorSupport.swift:93–161` | URL checks precede required fields, matching, missing credentials, and custom validation. Matching still runs with a supplied password, but its result is discarded. Password whitespace is retained when nonblank. The saved active address must match a configured address. Existing tests and the scratch warning/session matrix passed. |
| Refresh preparation | `RemoteCoordinatorSupport.kt:183–219` | `RemoteCoordinatorSupport.swift:167–195` | Restore happens first; invalid primary/backup URLs and custom validation receive the restored connection. Refresh happens only after validation. The returned session remains the supplied session. Existing tests and scratch probes passed. |
| Cleartext warning selection | `RemoteCoordinatorSupport.kt:143–146,214–217` | `RemoteCoordinatorSupport.swift:145,194` | Primary warning precedes backup warning. Scratch probes exercised HTTPS/HTTP primary addresses with empty, blank, HTTPS, and HTTP backups. Both HTTP warnings have the same text in the validator, so their relative precedence is confirmed by source inspection, not distinguishable runtime output. |
| Stored-session flag refresh, both overloads | `RemoteCoordinatorSupport.kt:38–73,294–305` | `RemoteCoordinatorSupport.swift:66–91,245–253` | Invalid primary/blank username clears the flag; an invalid backup becomes nil for matching. Existing tests and the invalid-backup scratch probe passed. |
| Persistence, both overloads | `RemoteCoordinatorSupport.kt:221–292` | `RemoteCoordinatorSupport.swift:197–243` | A supplied session wins; only the fallback branch reads current storage; that current session is reused only for the fallback account. Neither session means no read/conversion/save. The short overload forwards fallback backup/active metadata as written in Kotlin. A scratch matrix of 24 combinations checked both overloads, new/fallback session presence, and nil/same-account/different-account current storage, including read and save counts. Metadata forwarding in the short overload was also inspected directly. |
| Connection hydration | `app/src/main/java/com/example/unifiedreader/AppViewModelSupport.kt:14–39` | `YabaiKit/Sources/AppCore/AppViewModelSupport.swift:6–25` | Every assigned and preserved field matches, including nil backup → empty string, nil-session preservation of form values, and unchanged message/error/connecting/cover-preload state. Both existing full-state tests passed. |
| Error and upload-warning text | `AppViewModelSupport.kt:90–91`; `app/src/main/java/com/example/unifiedreader/AppProgressSyncNoticeController.kt:75–83` | `AppViewModelSupport.swift:27–36`; `YabaiKit/Sources/AppCore/AppProgressSyncNoticeController.swift:1–6` | Implements the required LocalizedError → NSError user-info lookup, then blank/nil → type name. A scratch error implementing both protocols proved precedence and nil-description fallback; bare and blank-description NSError cases passed. Existing tests check the exact upload-warning sentence and first-error selection. |
| Sync times | `app/src/main/java/com/example/unifiedreader/SourceSyncTimes.kt:23–38`; projection reference `:57–60` | `YabaiKit/Sources/AppCore/SourceSyncTimes.swift:5–47` | Correct suite/key, Int64 values, nil suite, and rejection of values ≤ 0. Existing tests passed. The scratch async iterator observed the initialized map, a positive update, and removal after a negative write, in source order; a second store loaded the persisted result. |
| Ordered association and result contracts | `AppViewModelSupport.kt:93–100`; `app/src/main/java/com/example/unifiedreader/SourceSyncResults.kt:8–65` | `AppViewModelSupport.swift:38–49`; `YabaiKit/Sources/AppCore/SourceSyncResults.swift:6–91` | Ordered insertion/replacement, nil filtering, payloads, defaults, and conditional conformances follow the brief. Existing added tests passed. |

Unqualified Kotlin and Swift filenames in this table refer to the full directories shown in the preceding rows.

Source inspection also confirmed that AppCore contains no concrete server names/imports, no unsafe Sendable conformance, forced operations, or detached tasks. `Package.swift` adds only the product and the production/test targets. Its production dependencies are `CoreModel`, `DataRepository`, and `FeatureSettings`; the flow and clock helpers come from CoreModel, so CoreCommon is unnecessary.

## Test fidelity

All **16 Kotlin tests are faithfully ported: 16 faithful, 0 weakened, 0 missing, 0 skipped**. I compared the inputs, callbacks, expected branches, and assertions, and mechanically verified all display names in order and the **47 assertions**. Swift's failing pattern-match guards retain the failure behavior of Kotlin's result casts.

| Kotlin test group | Faithfully ported | Assertions |
|---|---:|---:|
| `refreshedRemoteConnectionState` | 4 | 4 |
| `prepareRemoteConnectInput` | 7 | 23 |
| `connectionSuccessMessage` | 1 | 1 |
| `prepareRemoteRefreshInput` | 3 | 14 |
| `persistRemoteSession` | 1 | 5 |
| Total | 16 | 47 |

The original test named “prepare remote refresh input accepts saved public http session” actually uses HTTPS and expects missing-API-key validation failure. Swift preserves that case and its five assertions; the misleading original title is not a port defect.

The coder added **28 tests**, for **44 permanent tests** in three suites. All passed. These cover the required store/message/hydration/map/default cases and additional remote-helper branches, cancellation/save failures, and string/Float compatibility.

I temporarily added five tests in `YabaiKit/Tests/AppCoreTests/ReviewerScratchTest.swift`: error fallback precedence; connect/refresh warning matrix; invalid backup/restored connection; persistence read timing and both overloads; initial sync-time snapshot and async stream updates. All five passed with the existing tests (**49 tests, four suites**). The scratch file was deleted before the final full-suite run; no permanent tests were added or modified by this review.

## Scope and limitations

- Reviewed all of `SourceSyncResults.kt` and `RemoteCoordinatorSupport.kt`; only `AppViewModelSupport.kt:14–39,90–100`, `progressPushWarningMessage`, and the `SourceSyncTimeStore` store/projection contract elsewhere, as requested.
- Did not review the deferred typealiases, server-specific conversions, progress notice/controller, Compose view/lifecycle, real server coordinators, or application wiring. They belong to later slices.
- Read the previously reviewed DataRepository URL/session helpers only to follow calls; did not re-audit their implementations. The current CoreModel flow/map/string helpers and connection-state fields were inspected to establish the behavior used here.
- Kotlin outcomes are derived from the supplied source and original assertions. I did not execute Android/JVM tests or produce Kotlin fixtures; this brief supplies no Android fixture execution route.
- Did not run a simulator/device, real Keychain, network, or UI integration test. Did not search for exotic Unicode/date inputs. The existing Unicode tests ran as part of the suite.
- The empty runtime-type-name → `"unknown error"` branch was inspected, not forced in a test. No cross-process preference delivery or cross-instance flow subscription is claimed. The given contract requires an initial snapshot and updates after this store's `markSynced`; the deferred Compose listener is not part of this slice.

No additional behavior deviations were found. Accepted adaptations include the specified enum/API visibility changes, Error mapping, and UserDefaults store/flow. `associateNotNull` inherits `Hashable & Sendable` value constraints from the mandated `ModelStringMap<R>` return type; this is already documented by the coder. No blocking questions.

## Commands and results

All package test commands disabled automatic resolution and used the existing offline package cache. No dependency fetch was requested. Source inspection used `git diff`, `git status`, `cat`, `nl`, `sed`, and scoped `grep`/`find` after `rg` proved unavailable. A read-only Python comparison checked test names and assertion counts.

Baseline:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
```

Exit 0. Final lines:

```text
✔ Suite SourceContractsAddedTest passed after 0.013 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.013 seconds.
```

Same command with the scratch tests, exit 0:

```text
✔ Test reviewerSyncTimeInitialSnapshotAndStreamUpdates() passed after 0.018 seconds.
✔ Suite ReviewerScratchTest passed after 0.018 seconds.
✔ Test run with 49 tests in 4 suites passed after 0.019 seconds.
```

After deleting the scratch file:

```sh
scripts/kit-test.sh --disable-automatic-resolution
```

Exit 0. All **15 test-run summaries passed**, totaling **1,136 reported tests**, with **nine existing skips**. No compiler warnings or errors appeared. The skips cover two tablet cases, legacy preferences migration, two Metal cases, real Keychain integration, the opt-in large-body benchmark, and two Kotlin source-scanner tests. Final lines (the AppCore executable, not the package-wide count):

```text
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.010 seconds.
✔ Suite SourceContractsAddedTest passed after 0.011 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.011 seconds.
```

`git diff --check` returned no output. SHA-256 verification returned `OK` for Package.swift, all five production files, both permanent test files, and the coder's report. Logs: `/tmp/yabai-slice28-review-baseline.log`, `/tmp/yabai-slice28-review-scratch.log`, `/tmp/yabai-slice28-review-full.log`.

## Files changed and suggested plan update

The only retained review change is **`ios/reviews/app-core-source-contracts.md`**. Production sources, permanent tests, the package manifest, the coder's report, Android sources, and the port plan remain unchanged by this review.

`../IOS_PORT_PLAN.md` can mark slice **28 reviewed with no findings**: five AppCore source files, 16/16 Kotlin tests faithfully ported plus 28 added tests, focused and full offline suites passing. Reference this report and retain the four existing contract-owner assignments. The related data-sync and settings parity entries receive only partial contract/helper coverage; concrete coordination, UI, and runtime integration remain assigned to later slices. No plan or parity file was edited.
