# Slice 22, lane A: shared server access

Implemented in `DataRepository`. The full package command exits 0. No warnings in the final build. No commit, branch, signing, Android, design-system, or port-plan changes.

## 1. Files created or changed

Created in `YabaiKit/Sources/DataRepository/`:

- `SourceSessionContracts.swift`
- `KeychainSourceSessionStore.swift`
- `KeychainCredentialStore.swift`
- `RemoteAccessSessionSupport.swift`
- `TokenRefresh.swift`
- `RemoteServerAddressFailover.swift`
- `ServerBaseUrlValidation.swift`
- `AppNetworkConnectivityMonitor.swift`
- `RemoteSourceConnectivityPolicy.swift`
- `RemoteCacheNameHelpers.swift`
- `AsyncMutex.swift`

Created in `YabaiKit/Tests/DataRepositoryTests/`:

- `AccessTestSupport.swift`
- `KeychainSourceSessionStoreTests.swift`
- `RemoteAccessSessionSupportTest.swift`
- `TokenRefreshTests.swift`
- `RemoteServerAddressFailoverTest.swift`
- `RemoteCacheNameHelpersTests.swift`
- `ServerBaseUrlValidationTests.swift`
- `SourceSessionContractsTests.swift`
- `RemoteSourceConnectivityPolicyTest.swift`
- `AppNetworkConnectivityMonitorTests.swift`
- `AsyncMutexTests.swift`

Changed exactly one line of `YabaiKit/Package.swift`: `DataRepository` dependencies are now `CoreModel`, `CoreNetwork`, `CoreDatabase`, `DataStump`. Created this report. Existing source and test files were not edited.

## 2. Kotlin coverage

Read `AGENTS.md`, the port plan's app split including contract owners, the architecture rules, all ten requested source portions, and all requested tests before implementation.

| Kotlin source | Swift coverage |
| --- | --- |
| `SourceSessionContracts.kt` | Stored/addressed session and store protocols; active session lookup; server identity intersection; configured/active candidates; source filtering |
| `EncryptedSourceSessionStore.kt` | Keychain-backed generic session store, synchronous initial read, current state and updates, save and clear, read-error retention, persistence errors |
| `EncryptedCredentialStore.kt` | `StoredSessionFields`, seven unchanged keys, common field mapping, server-specific construction and extra fields |
| `RemoteAccessSessionSupport.kt` | Access-token session protocol, early renewal and cooldown, unauthorized refresh, persistence, refresh deduplication |
| `TokenRefresh.kt` | Result, one-retry helper, renewal strategy, tokens carried across a request sequence |
| `RemoteServerAddressFailover.kt` | Address order and retry predicate, unreachable rethrow, stored-address persistence, asset URL rewriting and private URL/path logic |
| `ServerBaseUrlValidation.kt` | Both constants, validation result, normalization and every validation branch |
| `AppNetworkConnectivityMonitor.kt` | Network state/change predicate, monitor protocol, path-monitor implementation with injectable snapshots |
| `RemoteSourceConnectivityPolicy.kt` | Every gate, state mutation, failure/success recording, sync-failure aggregation, unavailable error text |
| `GrimmoryCacheHelpers.kt:9–65` | Safe segment, SHA-256 prefix, both cover identity overloads, alternate address names, private cache identity transformation |

Intentionally excluded as requested: `Context.credentialPreferences`, Android cipher and SharedPreferences mechanisms, Hilt wiring, Grimmory-only names at lines 66–75, per-server credential stores, and the later `SourceCoverRepository.kt` filename functions. The other test in `AppNetworkChangeCoordinatorTest.kt` belongs to the later coordinator slice.

## 3. Tests

There are **15 Kotlin tests in scope**. All 15 have corresponding Swift tests with the original display names. Twelve preserve the Kotlin cases and assertions directly; three storage tests adapt the underlying mechanism to the injected fake.

| Kotlin test file | In scope | Ported | Adaptation |
| --- | ---: | ---: | --- |
| `EncryptedSourceSessionStoreTest.kt` | 3 | 3 | Fake secure storage and JSON field map replace preferences/cipher |
| `RemoteAccessSessionSupportTest.kt` | 2 | 2 | Async gates and synchronized counters replace coroutine/atomic test helpers |
| `RemoteServerAddressFailoverTest.kt` | 7 | 7 | Retryable `URLError` replaces `IOException` |
| `RemoteSourceConnectivityPolicyTest.kt` | 2 | 2 | Same gate transitions and assertions |
| Selected `AppNetworkChangeCoordinatorTest.kt` test | 1 | 1 | Same five connection-change assertions |

No whole in-scope Kotlin test was skipped. In the first storage test, the assertions that raw preference strings start with `encrypted:` and do not contain the plaintext token are **not portable**: there is no application cipher or SharedPreferences on iOS. The replacement asserts the exact JSON map delivered to secure storage, including omitted nil fields. The decrypt-failure test injects a throwing read-session mapper, verifies the persisted item remains byte-identical, and verifies a subsequent healthy store loads it. Separate tests exercise storage-read failure and malformed JSON.

Added **46 test declarations**, including the one gated real-Keychain test. Together with the 15 ports and 62 existing repository tests, Swift Testing reports **123 tests in 22 suites**; the real-Keychain test is skipped unless `YABAI_KEYCHAIN_TESTS=1`. Parameterized tests exercise additional cases within those declarations.

Added coverage includes:

- All validation branches, exact error/warning strings, trimming, scheme and host case, default/explicit ports, IPv6, base paths and trailing slashes, external/relative/non-HTTP URLs, malformed input, user info, queries, fragments, `%20`, `%2F`, and `%26`.
- Case-insensitive `apiKey` filtering, query ordering, empty query removal, both cover identity overloads, alternate-name ordering/filtering/deduplication, safe Unicode-scalar replacement, and independent CryptoKit SHA-256 prefix expectations plus known empty/`abc` vectors.
- Session identity, candidate order/deduplication, active-session lookup, source filtering, and UTF-16 equality/hashing of the ported data values.
- Token success, 401 retry exactly once, missing/blank refresh token, non-401 errors, refresh/save errors, cancellation, sequential token carry-over, early renewal at the one-hour boundary, failed early renewal keeping the session, and concurrent unauthorized requests refreshing once.
- FIFO mutex order, removal of a cancelled waiter, cancellation before acquisition, throwing critical sections, and 100 cancellation/handoff races without losing the permit.
- Failover order, duplicate/blank candidates, last-error propagation, non-network/cancellation stop, preservation of a refreshed session while saving the working address, and avoidance of an unnecessary save.
- Every connectivity gate over all four source types and all four connectivity states, source isolation, every success/failure recording method, mixed sync failures, insertion order, distinct updates, and exact unavailable messages.
- Store round trip, optional-field removal, required fields and extras, account isolation, retained bytes on read/decode errors, failed save/clear preserving memory and disk, retry classification, state-flow updates, and storage work leaving the main actor.
- Network snapshot mapping, stable SHA-256-derived identity, interface/gateway changes, initial delivery, deduplication, lazy start, iterator teardown, cancellation, and a fresh path source per iterator.

The gated real-Keychain test checks missing reads, add/update/read, account isolation, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, idempotent deletion, and cleanup with a unique service. **It was not run here.** No real network was used.

**Fixture limitation:** no Kotlin/JVM-generated JSON fixtures were produced. The brief supplies no runnable fixture writer for this Android app slice; the available `java` launcher reports no installed Java runtime, and `kotlinc` is unavailable. No runtime, SDK, or dependency was fetched. Parity evidence here is the ported Kotlin tests, added Swift cases, and source comparison, not a claim of executed Kotlin output.

## 4. Mapping decisions, deviations, and Questions

### Mapping decisions

- `CurrentValueFlow<Value>` supplies synchronous `value` and distinct, conflated updates through the existing `ModelFlow`; it is also an `AsyncSequence`. `StoredSourceSession` requires `Equatable` and `Sendable` so concrete session values support StateFlow-style equality and Swift concurrency. Later session ports must retain Kotlin-compatible equality.
- `SessionSecureStorage` reads/writes/deletes one account. The real implementation uses generic-password SecItem operations with the injected service and account. A whole JSON object is atomically replaced; nil fields are omitted. Missing items return nil. Initial read failures log the Kotlin message and retain the item.
- `KeychainCredentialStore` is a struct conforming to `SourceSessionStore`. Server stores supply synchronous `sessionFrom(fields, decrypt)` and `extraFields(session)` closures instead of subclass overrides. The seven field keys and source-named save/clear messages are unchanged.
- Save/clear perform encoding and Keychain work on a serial utility `DispatchQueue`, then update the in-memory session only after successful completion and cancellation checking. They do not start detached tasks. Reads remain synchronous in the initializer as required. Cancellation may occur after a disk commit but before the in-memory update, as with Kotlin's return from `withContext(IO)`.
- `SessionPersistenceError` retains the requested message and exposes a POSIX `EIO` cause through `CustomNSError`. The unchanged `CoreNetwork.isRetryableNetworkFailure` follows that cause and returns true, preserving Kotlin `IOException` classification. Tested for save and clear failures.
- `AsyncMutex` holds its permit across suspension and keeps FIFO continuations under `Synchronization.Mutex`. Cancellation removes a queued waiter; cancellation racing a grant returns the permit before throwing. The runner's cooldown timestamp is separately protected by `Synchronization.Mutex`. `RefreshingTokens` serializes calls and synchronizes its synchronous result snapshot.
- The default renewal clock is wall-clock epoch milliseconds; tests inject it. Cancellation is explicitly rethrown, including before the runner's unauthorized recovery.
- `PathAppNetworkConnectivityMonitor.networkStateFlow` is a cold `ModelFlow<AppNetworkState>`. Each iterator creates a fresh path source, sends its current snapshot before registration, drops equal consecutive states, and cancels the source on termination. NWPathMonitor runs on a dispatch queue only while iterated.
- The network ID is the first eight SHA-256 bytes, big-endian and interpreted as signed `Int64`, of length-prefixed UTF-8 components: first interface type/name followed by gateway strings in their supplied order. Unavailable snapshots have nil IDs. It never uses `hashValue`.
- A small internal `RemoteURI` adapter uses Foundation parsing with strict rejection of raw spaces/illegal characters and malformed percent escapes, decoded path/query/user-info/fragment values, Java-style origin/default-port matching, and explicit reconstruction quoting. Scheme/host spelling is preserved in output. `%20` round-trips as `%20`; decoded **`%2F` becomes `/` and `%26` becomes `&`**, including query splitting before the API-key filter, as in the Kotlin sequence. Those reserved-escape cases are tested. This is the requested realistic-server-URL subset, not a complete implementation of every `java.net.URI` edge case.
- Ordered model collections and UTF-16 helpers are reused for address/name identity and policy iteration. Hashing and whole-match regex support reuse `CoreModel`. Storage schema keys are fixed ASCII strings.
- No iOS-only APIs were introduced: Security/SecItem and Network/NWPathMonitor are available on both deployment platforms. No simulator build was attempted.

### Questions — Kotlin behavior retained

1. The early-renewal cooldown is checked before taking the refresh mutex, not inside it. Concurrent failed renewals, or renewals returning the same token, can therefore both run if both passed the pre-lock check. Successful concurrent unauthorized requests with a changed token deduplicate correctly.
2. During the cooldown, early renewal returns the **passed** session before consulting the store. A caller holding an old session can therefore use its old token even when the store has a newer one. A test preserves this behavior.
3. `canFetchCover` and `canScheduleDownload` test only Online; they can return true for LOCAL if LOCAL is explicitly marked Online. Reader/progress gates still reject LOCAL. The complete truth table preserves this distinction.
4. A non-network failure, including a recorded cancellation, marks a source reachable. Sync aggregation does the same for attempted sources without a retryable failure.
5. Decoding the query before splitting means an escaped `%26` can introduce another query part, and decoding `%2F` can introduce a path separator. Kept as written, rather than preserving the original escape spelling.

### Platform limits for the reviewer

- The prescribed network fingerprint distinguishes changed interface/gateway snapshots. It cannot distinguish two Wi-Fi networks that expose exactly the same interface name/type and gateway strings; the supplied snapshot contract contains no further network identity.
- Real Keychain execution and live NWPathMonitor integration remain for the outside-sandbox checking session. Pure mapping, lifecycle, persistence behavior, and error classification were checked using fakes.
- No APK updater, UI, app wiring, or later per-server implementation was touched.

## 5. Commands and final output

Focused command, used during implementation:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test run with 122 tests in 22 suites passed after 0.008 seconds.
```

After the final UTF-16 data-value regression was added, the required all-target command was run:

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Test coverShadingIsNeutralAndThemeIndependent() passed after 0.005 seconds.
✔ Test run with 70 tests in 12 suites passed after 0.337 seconds.
✔ Test run with 33 tests in 5 suites passed after 0.325 seconds.
➜ Test realKeychainRoundTripIsolationAndAccessibility() skipped.
✔ Test run with 123 tests in 22 suites passed after 0.007 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.263 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.200 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.028 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.161 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.373 seconds.
```

Literal final lines of the all-target log:

```text
✔ Test "file opener uses WAL and migrates once across reopen" passed after 0.065 seconds.
✔ Suite MapperAndOpenTests passed after 0.065 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.373 seconds.
✔ Suite SQLiteParityTests passed after 0.373 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.373 seconds.
```

Exit status: **0**. No warnings. No failing tests. In particular, the pre-existing `FixRoundOneRenderTest.coverShadingIsNeutralAndThemeIndependent` **passed in this environment/run**; its code was not changed. The three existing CoreModel/CoreNetwork skips remain, alongside the new gated Keychain skip.

An intermediate incremental link referenced the old synthesized `TokenRefreshResult.__derived_struct_equals` after its equality implementation changed. Recompiling the affected `TokenRefreshTests.swift` file removed that stale reference; the full command above then passed. No dependency resolution or checkout deletion was needed.

Other verification:

```text
git diff --check
(no output; exit 0)

java -version
The operation couldn’t be completed. Unable to locate a Java Runtime.
```

`git status --short` shows only the one package line, the source/test files listed above, and this report. The initial working tree was clean. `stefania-memory` recall returned `status: disabled`; no historical memory was used or written.

## 6. Proposed IOS_PORT_PLAN.md update

Mark lane A slice 22 implemented and ready for independent review: shared server access now lives in `DataRepository`, whose only added dependency is `CoreNetwork`. Record 15 Kotlin test ports (three secure-storage platform adaptations), 46 additional declarations, 123 total repository tests, and the successful all-target command. Retain the explicit outside-sandbox Keychain gate and the absence of Kotlin-generated fixtures as validation limits. Record the ModelFlow/current-value adapter, closure-based credential mapping, async mutex, path-source snapshot contract, and Java-style reserved-escape behavior for later consumers.

Do not mark independent review, real Keychain validation, or simulator validation complete. No design-system change is needed. This report does not edit the plan.

## Fix round 1

All four requested fixes are applied. The required full suite exits **0**, with **no warnings**, including none in `DataRepository`. The existing cover-shading test passed in this run. No commit was made. Every test command explicitly unset `YABAI_KEYCHAIN_TESTS`; the real Keychain test was not run.

### Findings and changes

1. **P1: cancellation during early renewal and related catch paths.**
   - `Sources/DataRepository/RemoteAccessSessionSupport.swift:36,56`: check the calling task's cancellation before unauthorized recovery or returning the old session after a refresh/save failure. A cancelled URLSession request now throws `CancellationError` and never invokes the request block.
   - `Sources/DataRepository/TokenRefresh.swift:39`: check cancellation before classifying a request failure or renewing/retrying; `RefreshingTokens` therefore retains its original tokens.
   - `Sources/DataRepository/RemoteServerAddressFailover.swift:29,41`: check cancellation before retrying an address and before the push-loop helper can return to a caller that records an item's failure. Cancelled operations neither select/persist a backup nor enter the ordinary failure-recording branch.
   - `Sources/DataRepository/KeychainSourceSessionStore.swift:118–129`: catch failed I/O after the dispatch continuation resumes and check cancellation in the caller's task before propagating the persistence error. Checking inside the dispatch queue would have no caller task context. Both failed save and failed clear now propagate cancellation and retain their prior in-memory state.
   - Audited all catches in the slice's eleven new source files. `RemoteSourceConnectivityPolicy.swift` has no catches and has no production callers yet in the Swift sources. Its synchronous error-classification behavior remains unchanged; regressions exercise reader/progress failure-recording paths around the failover helpers. The synchronous, nonthrowing store initializer still retains failed reads and initializes to nil, matching Kotlin's `loadStoredSession`; it is not an asynchronous operation that can propagate task cancellation. No other fallback catch was found in the slice.

   Permanent tests in `Tests/DataRepositoryTests/AccessFixRoundOneTests.swift`:

   | Test (line) | Before-fix evidence |
   | --- | --- |
   | `cancelledURLSessionEarlyRenewalMustEscape` (31) | Failed: transport reported `URLError.cancelled` (`-999`), task returned `stale-access-token`, block ran once. Uses a holding custom `URLProtocol` and ephemeral `URLSession`; no real network. |
   | `cancelledEarlyRefreshOrSaveFailureMustEscape` (58) | Both refresh-error and save-error cases failed: ordinary errors after cancellation fell back to the old session and ran the block. |
   | `cancelledRunnerRequestSkipsUnauthorizedRecovery` (78) | Failed: raw URL error escaped and the unauthorized predicate was consulted. |
   | `cancelledTokenRequestMustNotRenewOrRetry` (93) | Failed: a cancelled unauthorized request renewed/retried and replaced the carried tokens. |
   | `cancelledFailoverDoesNotRetryPersistOrRecordFailure` (114) | Both transport cases failed: timeout tried/persisted the backup; `-999` escaped as a normal failure and changed reachability. |
   | `cancelledPushLoopRethrowsBeforeRecordingFailure` (135) | Failed: helper returned and the progress failure was recorded. |
   | `cancelledStorageFailureMustNotBecomePersistenceError` (148) | Save and clear both failed the expected-cancellation assertion: they threw `SessionPersistenceError`. Uses fake storage only. |

2. **P2: URI parse-failure fallback.** `Sources/DataRepository/ServerBaseUrlValidation.swift:62–72` rejects raw square brackets outside the bracketed IPv6 host before accepting Foundation's repaired components. Existing checks for the other requested illegal raw characters and incomplete/nonhex percent escapes remain in place. Percent-encoded path forms still parse, rewrite and produce the filtered cover identity.
   - `AccessFixRoundOneTests.swift:164`, `uriParseFailureMustPreserveOriginal`, **failed before the fix** on all four assertions: the reviewer's exact `Book[Digital].jpg?apiKey=secret` rewrite, `cover-10e25b57c4d2181b` identity, and `library[1]` normalization/validation.
   - `AccessFixRoundOneTests.swift:174`, `illegalRawPathCharactersUseFallbackButEncodedFormsWork`, **failed before the fix** for raw `[` and `]` (eight assertions). Its 15 cases also preserve rejection of `{`, `}`, `|`, backslash, `^`, backtick, quote, `<`, `>`, space, `%`, `%2`, `%xz`, and verify their encoded forms. An initial fixture accidentally put `%2` before `Digital`, forming valid `%2D`; it was corrected to use `-Digital`, and the entire corrected regression suite was rerun against the original production implementation before restoring the fixes.

3. **P2: IPv4/server-authority validation.** `Sources/DataRepository/ServerBaseUrlValidation.swift:89–96` checks all four numeric octets against `0...255`; otherwise a multi-label DNS name's final nonempty label must start with an ASCII letter. Invalid server authorities have no host, so normalization returns nil and validation returns the scheme message.
   - `AccessFixRoundOneTests.swift:194`, `serverAuthorityRejectsInvalidIPv4AndNumericLastDNSLabel`, **failed before the fix** (six assertions). Covers `http://192.168.1.256:8080`, `http://192.168.1.255:8080`, `http://1.2.3`, `http://example.123`, `http://nas.local:5000`, `https://my-server.example.com`, and an IPv6 host.

4. **macOS real Keychain assertion.** `Tests/DataRepositoryTests/KeychainSourceSessionStoreTests.swift:161–164` wraps only the `kSecAttrAccessible` assertion in `#if os(iOS)`, with a one-line explanation that unsigned macOS tests use the legacy file keychain, which does not retain the attribute. The attribute query, round trip, isolation, deletion, and production `SecItem` code/attributes remain unchanged. The existing permanent `realKeychainRoundTripIsolationAndAccessibility` test supplies this coverage. **The before-fix failure was reported by the user; I did not reproduce or rerun this opt-in test, as explicitly instructed.** The macOS test target compiled successfully with the assertion guarded.

All paths above are relative to `YabaiKit/` unless they name this report.

### Scope, Kotlin coverage, and test accounting

- Changed five source files: `RemoteAccessSessionSupport.swift`, `TokenRefresh.swift`, `RemoteServerAddressFailover.swift`, `KeychainSourceSessionStore.swift`, `ServerBaseUrlValidation.swift`.
- Added `Tests/DataRepositoryTests/AccessFixRoundOneTests.swift`; changed only the platform guard/comment in `KeychainSourceSessionStoreTests.swift`; appended this section to `reviews/data-repository-access-swift.md`.
- Compared the corresponding Kotlin `RemoteAccessSessionSupport.kt`, `TokenRefresh.kt`, `RemoteServerAddressFailover.kt`, `EncryptedSourceSessionStore.kt`, `ServerBaseUrlValidation.kt`, `RemoteSourceConnectivityPolicy.kt`, and `GrimmoryCacheHelpers.kt:9–65`. The other slice functionality was outside this narrowly scoped fix round and was left unchanged.
- The original **15 in-scope Kotlin test ports remain unchanged** (12 direct, three storage-platform adaptations; no whole in-scope Kotlin tests skipped). Added **10 permanent Swift regression declarations**, giving **133 repository tests in 23 suites**, with the opt-in real Keychain test skipped. Each of the ten new declarations failed against the original production implementation and passed after the fixes; parameterized valid/control cases also passed.
- No new deviations or questions beyond the requested cancellation/platform mapping. No JVM fixtures, real network, real Keychain run, simulator/device build, or new iOS-only production API. Existing Kotlin-execution and device-validation limits remain. No package/dependency, signing, Android, design-system, plan, or reviewer-report edits. The existing uncommitted slice files and package change were preserved. Targeted `stefania-memory` recall returned `status: disabled`.

### Commands and final output

Corrected regression suite against the original production implementation:

```text
env -u YABAI_KEYCHAIN_TESTS scripts/kit-test.sh --disable-automatic-resolution --filter AccessFixRoundOneTests
✘ Test cancelledURLSessionEarlyRenewalMustEscape() failed after 0.007 seconds with 2 issues.
✘ Suite AccessFixRoundOneTests failed after 0.008 seconds with 39 issues.
✘ Test run with 10 tests in 1 suite failed after 0.008 seconds with 39 issues.
Note: Some test targets reported failures:
  - DataRepositoryTests (Swift Testing)
```

Exit **1**, expected. Log: `/tmp/yabai-slice22-fix1-before-corrected.log`.

After the fixes:

```text
env -u YABAI_KEYCHAIN_TESTS scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test cancelledURLSessionEarlyRenewalMustEscape() passed after 0.014 seconds.
✔ Suite AccessFixRoundOneTests passed after 0.014 seconds.
✔ Test run with 133 tests in 23 suites passed after 0.015 seconds.
```

Exit **0**, no warnings. Log: `/tmp/yabai-slice22-fix1-focused.log`.

Required full run:

```text
env -u YABAI_KEYCHAIN_TESTS scripts/kit-test.sh --disable-automatic-resolution
```

Selected verification lines:

```text
✔ Test coverShadingIsNeutralAndThemeIndependent() passed after 0.006 seconds.
➜ Test realKeychainRoundTripIsolationAndAccessibility() skipped.
✔ Test run with 133 tests in 23 suites passed after 0.012 seconds.
```

Literal final lines:

```text
✔ Test "a failed derived-table write rolls back the entire source replacement" passed after 0.038 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.365 seconds.
✔ Suite SQLiteParityTests passed after 0.384 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.384 seconds.
```

Exit **0**, no warnings or failed tests. Log: `/tmp/yabai-slice22-fix1-all.log`. `git diff --check` exited **0**, no output; `git status --short` confirmed the existing slice files plus the new regression file, with no new paths outside the allowed scope.

### Proposed IOS_PORT_PLAN.md update

Slice 22: **fix round 1 implemented, ready for re-review**. Record the three review findings fixed with ten regressions demonstrated failing before the fixes and passing afterward, 133 repository tests, and the full-suite exit 0. Record the macOS-only test adjustment; do not claim a new real Keychain run or device validation. The plan and design system were not edited.
