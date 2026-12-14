# Slice 22 review — DataRepository shared server access

**Changes required: one P1 and two P2 findings.** Independent review of the eleven new source files, eleven new test files and the one dependency-line change visible in the initial working tree. Existing slice 7 implementation was not re-reviewed. Read `AGENTS.md` in full, the app-split plan, architecture rules, the coder's report, all ten requested Kotlin source portions and all fifteen requested Kotlin tests.

## Findings

### P1 — URLSession cancellation during early renewal is swallowed

- **Swift:** `YabaiKit/Sources/DataRepository/RemoteAccessSessionSupport.swift:54–55`, followed by the request block at lines 32–33.
- **Kotlin:** `app/src/main/java/com/example/unifiedreader/RemoteAccessSessionSupport.kt:64–72`, especially the cancellation rethrow at lines 68–69.
- **Input:** an `AccessSession` with `stale-access-token`, `wantsEarlyRenewal = true`, and a refresh closure suspended in `URLSession.data(from:)`. Cancel the calling task after the URLSession request starts. The request block records its invocation and returns its session's access token.
- **Kotlin result:** cancellation escapes `renewEarlyIfDue`; the request block is not invoked.
- **Swift result, executed:** URLSession throws `URLError.cancelled` (`-999`), which does not match `CancellationError`. The generic catch returns the old session; the request block runs once and `run` returns `"stale-access-token"` successfully from the cancelled task.

This violates cancellation propagation on an ordinary network operation, not just for an artificial error predicate. A cancelled operation can continue into the caller's request work. The early-renewal fallback needs to recognize transport cancellation/check task cancellation before treating the error as a recoverable renewal failure. The added production test only throws `CancellationError` directly, so it misses this path.

**Verification: ran** scratch test `cancelledURLSessionEarlyRenewalMustEscape`. A custom `URLProtocol` kept an ephemeral URLSession request pending; it made no external network request. After its `startLoading` was observed, the test cancelled the task. The `-999` assertion passed; both expected-error and zero-block-invocations assertions failed:

```text
Expectation failed: an error was expected but none was thrown and "stale-access-token" was returned
Expectation failed: blocks.value == 0
```

Kotlin's cancellation branch was checked by reading; Kotlin was not executed.

### P2 — Permissive path parsing defeats the required URI parse-failure fallback

- **Swift:** `YabaiKit/Sources/DataRepository/ServerBaseUrlValidation.swift:52–68` (`RemoteURI.init`), used by `RemoteServerAddressFailover.swift:63–85` and `RemoteCacheNameHelpers.swift:10–17`.
- **Kotlin:** `app/src/main/java/com/example/unifiedreader/RemoteServerAddressFailover.kt:91–92,121`; `GrimmoryCacheHelpers.kt:47–65`; `ServerBaseUrlValidation.kt:25–27`.
- **Input:** cover URL `https://primary.example.com/covers/Book[Digital].jpg?apiKey=secret`, configured base `https://primary.example.com`, active base `https://backup.example.com`.
- **Kotlin result:** raw square brackets are illegal in a URI path, so parsing throws. Rewriting returns the original URL unchanged; cover identity hashes the original string, producing `cover-10e25b57c4d2181b`.
- **Swift result, executed:** `URLComponents` accepts the input and supplies decoded components. Rewriting produces `https://backup.example.com/covers/Book%5BDigital%5D.jpg?apiKey=secret`; cache identity removes the API key and quotes the brackets, producing `cover-8e495f9c7766261f`.

A server URL entered as `https://example.com/library[1]` has the same problem: Kotlin normalization returns null and validation returns the scheme error; Swift normalization returns the input unchanged. The manual character check omits component-specific restrictions, so Foundation repairs inputs the Kotlin code must leave alone or reject. Reject illegal raw path characters before accepting Foundation's parsed components; continue accepting their properly percent-encoded equivalents.

**Verification: ran** scratch test `uriParseFailureMustPreserveOriginal`; its rewrite, identity and normalization assertions all failed with the results above. Kotlin results are derived from the exact source's catch/fallback branches and the [Java URI path contract](https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/net/URI.html#getRawPath()), not from a JVM run.

### P2 — Host validation accepts an invalid IPv4 address that Java rejects

- **Swift:** `YabaiKit/Sources/DataRepository/ServerBaseUrlValidation.swift:69–78`, consumed by validation at lines 33–39.
- **Kotlin:** `app/src/main/java/com/example/unifiedreader/ServerBaseUrlValidation.kt:25–27`.
- **Input:** `http://192.168.1.256:8080` — a plausible mistyped LAN server address.
- **Kotlin result:** `URI.host` is null, so validation returns `Invalid("Enter a server URL that starts with http:// or https://.")` and normalization returns null.
- **Swift result, executed:** `.valid(normalizedBaseUrl: "http://192.168.1.256:8080", cleartextWarningMessage: "HTTP is not encrypted. Use HTTPS when possible.")`.

The replacement host check accepts every all-numeric label without validating IPv4 octets. Java requires valid IPv4 or a valid DNS name, whose rightmost label in a multi-label name starts with a letter. Thus this address cannot pass as either form. Mirror the server-host rules instead of treating any alphanumeric labels as a valid host. See the [Java URI host contract](https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/net/URI.html#getHost()).

**Verification: ran** scratch test `invalidIPv4MustNotValidate`; the expected-invalid assertion failed. Kotlin's result was established by source/contract inspection, not execution.

## Kotlin test accounting

**15 in scope; 15 behaviorally faithful ports under the agreed platform mapping; 0 weakened portable tests; 0 missing tests.** Of those fifteen, twelve retain the cases directly and three adapt SharedPreferences/cipher access to fake secure storage.

| Kotlin test file | In scope | Faithful ports | Weakened | Missing |
| --- | ---: | ---: | ---: | ---: |
| `EncryptedSourceSessionStoreTest.kt` | 3 | 3, with platform adaptation | 0 | 0 |
| `RemoteAccessSessionSupportTest.kt` | 2 | 2 | 0 | 0 |
| `RemoteServerAddressFailoverTest.kt` | 7 | 7 | 0 | 0 |
| `RemoteSourceConnectivityPolicyTest.kt` | 2 | 2 | 0 | 0 |
| Selected connection-change test in `AppNetworkChangeCoordinatorTest.kt` | 1 | 1 | 0 | 0 |

The first storage test's two assertions about the `encrypted:` prefix and absence of plaintext in the preferences values are intentionally unported Android-cipher assertions. The brief replaces that mechanism with Keychain storage; the Swift test instead verifies the exact field map and omission of the optional key. Reload, clear, optional removal, retained bytes after a read failure, and subsequent successful reload assertions remain. The other coordinator test is outside this slice, not missing.

The submitted slice adds **46 further test declarations**, including one gated real-Keychain test. Together with the fifteen ports and 62 existing repository tests, the focused runner reports **123 tests in 22 suites**, with the real-Keychain test explicitly skipped. Added cases cover the requested mutex, refresh, storage, policy, URL, identity, hashing and monitor branches, but miss the three findings above.

Review-only scratch work added four temporary test declarations: three reproductions and one URL diagnostic probe. The final scratch run reported 127 tests and six failed assertions, all in the three reproductions. All scratch code was deleted. No permanent tests were added or changed by the reviewer.

## Scope and other checks

| Kotlin source | Swift source inspected |
| --- | --- |
| `SourceSessionContracts.kt` | `SourceSessionContracts.swift` |
| `EncryptedSourceSessionStore.kt` | `KeychainSourceSessionStore.swift` |
| `EncryptedCredentialStore.kt` | `KeychainCredentialStore.swift` |
| `RemoteAccessSessionSupport.kt` | `RemoteAccessSessionSupport.swift`, `AsyncMutex.swift` |
| `TokenRefresh.kt` | `TokenRefresh.swift` |
| `RemoteServerAddressFailover.kt` | `RemoteServerAddressFailover.swift` |
| `ServerBaseUrlValidation.kt` | `ServerBaseUrlValidation.swift` |
| `AppNetworkConnectivityMonitor.kt` | `AppNetworkConnectivityMonitor.swift` |
| `RemoteSourceConnectivityPolicy.kt` | `RemoteSourceConnectivityPolicy.swift` |
| `GrimmoryCacheHelpers.kt:9–65` | `RemoteCacheNameHelpers.swift` |

All eleven new test files, including `AccessTestSupport.swift`, were read. The package diff is exactly the allowed addition of `CoreNetwork` to `DataRepository`'s dependencies; there is no new target or dependency.

No additional finding from the following source checks and passing focused tests:

- The async mutex retains its permit across suspension, queues FIFO, removes cancelled waiters, and returns a permit after cancellation racing a grant. Concurrent unauthorized requests with a changed access token refresh once. Early renewal retains Kotlin's pre-lock cooldown check and one-hour boundary behavior.
- Failover preserves candidate order/deduplication, stops for nonretryable errors, rethrows the last attempted address's failure, and preserves a newer stored token while updating the active address.
- Storage read/decode failure keeps the item and yields nil. Failed save/clear retains memory and storage, exposes the supplied message, and is classified as retryable through its EIO cause. Successful writes precede memory publication; IO runs off the caller's actor.
- Session identity and configured/active candidate ordering match. Connectivity gates and transitions, source isolation, and mixed `markFromSyncFailures` aggregation match the Kotlin branches.
- The monitor mapping follows the brief's snapshot contract, emits the initial snapshot, deduplicates, and cancels on consumer cancellation/iterator teardown. Its fingerprint uses SHA-256 rather than `hashValue`; no detached task is introduced.
- The ordinary URL cases already covered by the tests match the inspected Kotlin: host/scheme case, implicit/default ports, base-path replacement, `%20`, decoded `%2F` and `%26`, query ordering/API-key filtering, and fragments. The findings concern additional parsing/validation cases.
- No force unwrap, `try!`, `fatalError`, precondition trap, `@unchecked Sendable`, or dependency on a higher target was found in the eleven production files. Array accesses in the percent-escape scanner are guarded.

## Not checked / limits

- **No Kotlin execution or generated fixtures.** `java -version` confirms no installed JVM, and the Android app SDK is unavailable. Kotlin expected results above come from source inspection, with the URI contract checked against official Java documentation.
- **No real Keychain tests:** `YABAI_KEYCHAIN_TESTS` was explicitly unset for every run. No assertion here establishes live Keychain behavior, entitlements or accessibility on a device.
- No live `NWPathMonitor` integration or Wi-Fi/cellular handoff; mapping/lifecycle tests use the injected source. Stable network identity was inspected and tested as a pure fingerprint, not across actual application launches. The brief's interface/gateway fingerprint still cannot distinguish networks with identical supplied snapshots.
- No simulator/device build, no full all-target rerun, and no UI/design-system review. This slice adds no UI or iOS-only API. Security and Network code compiled in the macOS test build.
- No exhaustive URI implementation or rare-Unicode parity claim. Existing slice 7 code was only exercised by the focused suite, not independently reviewed again.

## Files changed by this review

Only `ios/reviews/data-repository-access.md` remains as a reviewer-created file. The temporary `YabaiKit/Tests/DataRepositoryTests/Slice22ReviewScratchTests.swift` was created, run and deleted. Submitted source/tests, `Package.swift`, the coder's report, Android files, signing and `IOS_PORT_PLAN.md` were not changed. No commit, push or branch was made.

## Commands and final output

All test runs used the required script with automatic resolution disabled. The environment prefix prevents accidentally enabling the forbidden Keychain test:

```text
env -u YABAI_KEYCHAIN_TESTS scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
```

Baseline: exit 0, `Test run with 123 tests in 22 suites passed`.

Final scratch run: exit 1, reproducing the three findings:

```text
✘ Test cancelledURLSessionEarlyRenewalMustEscape() failed after 0.011 seconds with 2 issues.
✘ Suite Slice22ReviewScratchTests failed after 0.012 seconds with 6 issues.
✘ Test run with 127 tests in 23 suites failed after 0.012 seconds with 6 issues.
Note: Some test targets reported failures:
  - DataRepositoryTests (Swift Testing)
```

After deleting scratch code: **exit 0**, no build warnings. Final lines:

```text
✔ Suite RepositoryConcurrencyTests passed after 0.006 seconds.
✔ Test cancellationRacingHandoffDoesNotLosePermit() passed after 0.006 seconds.
✔ Suite AsyncMutexTests passed after 0.007 seconds.
✔ Test run with 123 tests in 22 suites passed after 0.007 seconds.
```

Each run also reported:

```text
➜ Test realKeychainRoundTripIsolationAndAccessibility() skipped.
```

`git diff --check`: exit 0, no output. `git status --short` was checked before and after the review. No dependency was fetched. Test logs are `/tmp/yabai-slice22-baseline.log`, `/tmp/yabai-slice22-scratch.log`, `/tmp/yabai-slice22-scratch-cancellation.log`, and `/tmp/yabai-slice22-final.log`.

## Proposed IOS_PORT_PLAN.md status

Slice 22: **independent review completed; changes required before acceptance**. Record the P1 early-renewal cancellation issue and two P2 Java-URI parsing/validation differences, with this report as evidence. Retain the fifteen Kotlin test ports, platform adaptations, passing 123-test focused baseline, and outstanding real-Keychain/device validation limits. Re-review the fixes and permanent regressions before marking parity complete. No design-system change is needed; the plan was not edited.
