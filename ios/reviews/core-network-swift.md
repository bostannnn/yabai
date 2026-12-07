# CoreNetwork port report

Implemented `core:network` in Swift 6. The full `scripts/kit-test.sh` run passed: **37 CoreNetwork tests in 7 suites and 149 CoreModel tests in 48 suites**. All **384 supplied Kotlin URL fixture cases** passed. This is a macOS logic-test result, not an iPhone deployment or live-network validation.

## 1. Files created or changed

Changed `YabaiKit/Package.swift`: added the CoreNetwork library product, target, and CoreNetworkTests target with `resources: [.copy("Fixtures")]`.

Created under `YabaiKit/Sources/CoreNetwork/`:

- `SameOriginUrls.swift`
- `LenientJson.swift`
- `NetworkModule.swift`
- `NetworkFailureClassification.swift`
- `StreamingDownloadSupport.swift`

Created under `YabaiKit/Tests/CoreNetworkTests/`:

- `SameOriginUrlsTest.swift`
- `SameOriginUrlsFixtureTest.swift`
- `SameOriginUrlsCompatibilityTest.swift`
- `LenientJsonTest.swift`
- `NetworkModuleTest.swift`
- `NetworkFailureClassificationTest.swift`
- `StreamingDownloadSupportTest.swift`

Created this report, `reviews/core-network-swift.md`. CoreNetwork owns generic network behavior, with no source-specific or app-shell logic. No dependencies were added. CoreModel sources and tests were neither changed nor made public; the URI parser compares validated ASCII origins and preserves raw path spelling without needing its helpers.

The fixture file was present before this work and was not edited. SHA-256 before and after:

```text
bce3d47c9f223949ecc1b4f950adbdabf709d32d69270aa5121dcd3a3a5453ed
```

The untracked Android `IosFixtureWriterTest.kt` also predated this work and was untouched. No Android, design-system, plan, signing, branch, or commit changes were made.

## 2. Kotlin coverage

Read all five files in `core/network/src/main/kotlin/com/example/unifiedreader/core/network/` and both test files before implementation.

| Kotlin file | Swift coverage |
|---|---|
| `SameOriginUrls.kt` | Same-origin resolution, raw base `trimEnd('/')`, scheme/host case insensitivity, default ports, Java parsing/resolution and spelling behavior in the fixture and supplemental cases. |
| `LenientJson.kt` | Shared coder factories; synthesized Codable handles unknown keys, missing nullable fields, and omitted nil properties. DTO default limitations are below. |
| `NetworkModule.kt` | Shared URLSession factory, socket idle timeout, default resource timeout, JSON Accept header, disabled cookies and cache. Separate connection timeout cannot be mapped. |
| `NetworkFailureClassification.kt` | Underlying-error traversal with explicit URL/POSIX/Cocoa mappings, cancellation handling, and cycle termination. |
| `StreamingDownloadSupport.kt` | Generic async byte sequence, 8 KiB writes, create/truncate semantics, closing on all opened-file paths, propagated stream/file/cancellation errors. Accepts URLSession.AsyncBytes. |

No production file was left out. Read the requested caller spots in KavitaApi, StumpApi, GrimmoryApi, KavitaJournalSyncSupport, AppModule, AppTranslationModule, AppUpdatesModule, and the address-failover source. These establish credential-boundary, streaming, failover, and longer-timeout usage; they were not ported in this slice. No APK updater functionality was ported.

## 3. Tests

The Kotlin behavior suite has **5 tests**. All five are ported with the same names and cases: **5 faithful, 0 weakened, 0 missing, 0 skipped**. The separate opt-in `IosFixtureWriterTest.sameOriginUrls` generates oracle data; Swift consumes its existing output rather than reimplementing the generator.

Added **32 Swift test declarations**, giving **37 total**:

| Suite | Tests | Coverage |
|---|---:|---|
| SameOriginUrlsTest | 5 | Original Kotlin tests. |
| SameOriginUrlsFixtureTest | 1 | All 384 cases from Bundle.module; missing resource, missing function key, and empty function array fail; mismatch diagnostics include name, both inputs, expected and actual; exact UTF-16 output comparison. |
| SameOriginUrlsCompatibilityTest | 4 | 26 additional Java-checked cases, 4 query-bearing-base cases, parsed versus resolved port spelling, 7 invalid bases. |
| LenientJsonTest | 6 | Three requested behaviors, explicit null and value round trip, default-value limitations, independent factories. |
| NetworkModuleTest | 3 | Defaults, 3 longer/fractional socket-timeout cases, separate connect-timeout limitation; configuration only, no network requests. |
| NetworkFailureClassificationTest | 9 | 38 retryable URL codes, 11 named rejected codes plus one unknown, 57 POSIX I/O codes and 7 rejected values, 23 Cocoa file values and 6 others, cancellation/unrelated errors, nested causes, malformed underlying value, cyclic cause. |
| StreamingDownloadSupportTest | 9 | All byte values, 8192/8193/24593-byte boundaries, truncation, empty body, mid-stream failure, sequence cancellation, caller cancellation of a noncooperating sequence, file-open failure and non-file destination. Compile-time URLSession.AsyncBytes acceptance. |

The four support files have no Kotlin unit tests or supplied Kotlin fixtures. Their Swift tests validate the requested platform adaptation; they are not claimed as generated Kotlin-oracle comparisons. No live HTTP or device tests were run. A real disk-full/close failure was not injected.

## 4. Deviations and questions

### URL resolution

A small hierarchical URI parser/resolver replaces Foundation URL. It does not repair raw spaces, decode escapes, normalize absolute/root-relative dot segments, or rewrite Cyrillic paths. Opaque URIs and registry authorities without a Java-style server host cannot pass the origin check. This is scoped to this resolver, not a general replacement for java.net.URI.

No differences remain in the supplied 384-case oracle or the supplemental Java checks. The extra Java probe caught an authority-spelling detail: resolving `//books.example:/a` produces `https://books.example/a`, whereas an already absolute `https://books.example:/a` retains the empty port. Resolved leading-zero ports are likewise rebuilt from the numeric port.

Questions for future caller work: Java preserves `/../` above root and dot segments in root-relative/absolute URLs. It also appends `/` to the raw base even if the base contains a query or fragment. These behaviors were retained, including the surprising query-bearing-base results; no behavior change is proposed here.

### JSON DTO responsibilities

Synthesized Codable gives the three requested behaviors for ordinary optional stored properties. It does **not** supply all Kotlin Json/serialization behavior:

- A missing non-null field with a Kotlin constructor default must be handled in the DTO's `init(from:)`. A Swift property initializer is not a decoding fallback for a mutable property; the test verifies the missing-key failure.
- Kotlin's default `encodeDefaults = false` omits values equal to constructor defaults. Swift synthesis encodes those values; DTOs needing omission must implement `encode(to:)`.
- A missing nullable field with a non-null Kotlin default should use that default; a synthesized Swift optional decodes it as nil instead.
- Kotlin `@SerialName`, enum/sealed-class wire formats and custom serializers need matching CodingKeys/raw values/custom Codable implementations. They are not inferred by these factories.
- Omission of nil is provided by synthesized `encodeIfPresent` for properties, not global removal of JSON null. Custom DTO encoders must also use the appropriate keyed encoding methods.

### HTTP client

URLSession has no independent connect timeout. The `connectTimeoutMillis` argument is retained but intentionally unused, as documented at the API; no timer pretends to implement it. `socketTimeoutMillis / 1000` becomes `timeoutIntervalForRequest`. The resource timeout remains URLSession's default, so total duration is not unbounded as in Ktor. Cookies and URL caching are disabled, and the client sets `Accept: application/json`.

URLSession has no Ktor content-negotiation plugin: source code must use LenientJson explicitly to encode/decode bodies and set the appropriate request Content-Type. Future source slices own that wiring. No wire-level parity claim is made for invalid timeout values, redirects, or OS transport policies.

### Failure-classification decision table

The Kotlin predicate recognizes every IOException plus four JVM timeout/address exception names. Swift has different error types, so the following is an explicit platform mapping, also documented in the source. Every named code is exercised. A YES selects failover; it does not mean the error is transient.

| Error/node | Retryable | Codes / interpretation |
|---|---|---|
| URL transport | Yes | `timedOut`, `cannotFindHost`, `cannotConnectToHost`, `networkConnectionLost`, `dnsLookupFailed`, `notConnectedToInternet`, `internationalRoamingOff`, `callIsActive`, `dataNotAllowed`, `backgroundSessionWasDisconnected`. |
| URL protocol / stream I/O | Yes | `badServerResponse`, `httpTooManyRedirects`, `resourceUnavailable`, `redirectToNonExistentLocation`, `zeroByteResource`, `cannotDecodeRawData`, `cannotDecodeContentData`, `cannotParseResponse`, `requestBodyStreamExhausted`, `downloadDecodingFailedMidStream`, `downloadDecodingFailedToComplete`. |
| URL TLS | Yes | `secureConnectionFailed`, `serverCertificateHasBadDate`, `serverCertificateUntrusted`, `serverCertificateHasUnknownRoot`, `serverCertificateNotYetValid`, `clientCertificateRejected`, `clientCertificateRequired`. |
| URL file I/O | Yes | `fileDoesNotExist`, `fileIsDirectory`, `noPermissionsToReadFile`, `dataLengthExceedsMaximum`, raw `NSURLErrorFileOutsideSafeArea` (-1104), `cannotCreateFile`, `cannotOpenFile`, `cannotCloseFile`, `cannotWriteToFile`, `cannotRemoveFile`, `cannotMoveFile`. The safe-area code has no named Swift Code member in this SDK. |
| URL cancellation, arguments, auth and policy | No | `unknown`, `cancelled`, `badURL`, `unsupportedURL`, `userCancelledAuthentication`, `userAuthenticationRequired`, `appTransportSecurityRequiresSecureConnection`, `cannotLoadFromNetwork`, `backgroundSessionRequiresSharedContainer`, `backgroundSessionInUseByAnotherProcess`. |
| Unrecognized URL code | No | Conservative fallback. |
| POSIX file/resource I/O | Yes | `EPERM`, `ENOENT`, `EINTR`, `EIO`, `ENXIO`, `EBADF`, `EACCES`, `EBUSY`, `EEXIST`, `EXDEV`, `ENODEV`, `ENOTDIR`, `EISDIR`, `ENFILE`, `EMFILE`, `EFBIG`, `ENOSPC`, `ESPIPE`, `EROFS`, `EMLINK`, `EPIPE`, `EAGAIN`, `ENAMETOOLONG`, `ENOTEMPTY`, `ELOOP`, `EDQUOT`, `ESTALE`, `EOVERFLOW`, `ENOLCK`. |
| POSIX network/socket I/O | Yes | `ENOBUFS`, `ENETDOWN`, `ENETUNREACH`, `ENETRESET`, `ECONNABORTED`, `ECONNRESET`, `ENOTCONN`, `ESHUTDOWN`, `ETIMEDOUT`, `ECONNREFUSED`, `EHOSTDOWN`, `EHOSTUNREACH`, `EADDRINUSE`, `EADDRNOTAVAIL`, `ENOTSOCK`, `EMSGSIZE`, `EPROTOTYPE`, `ENOPROTOOPT`, `EPROTONOSUPPORT`, `ESOCKTNOSUPPORT`, `EOPNOTSUPP`, `EPFNOSUPPORT`, `EAFNOSUPPORT`, `EISCONN`, `EALREADY`, `EINPROGRESS`, `ETOOMANYREFS`, `EDESTADDRREQ`. |
| Other POSIX | No | Includes `EINVAL`, `ECANCELED`, `EDOM`, `ERANGE`, `ENOSYS`, zero and unknown/out-of-range values. |
| Cocoa file errors | Yes | Apple's inclusive file-error range `0...1023`, including permissions, missing files, corrupt files and full disks. |
| Other Cocoa errors | No | Includes user cancellation, validation, formatting and property-list decoding errors. |
| Swift CancellationError / other domains and types | No | Includes application/argument errors and DecodingError. |

`NSUnderlyingErrorKey` is followed through nonretryable wrappers, matching Kotlin's `any` over the cause chain. Thus a cancellation wrapper with an underlying I/O error can still classify as retryable; plain CancellationError does not. Cycles terminate instead of looping forever. Java simple-name matching has no direct Swift counterpart; native errors map through the table.

### Streaming

The caller supplies the task and async sequence. Opening uses create/truncate flags; the handle closes on success and all thrown paths. Normal close errors propagate; a close error during failure cleanup does not replace the original stream/write/cancellation error. No detached work is started. Partial files remain on failure. With a byte-at-a-time sequence, a pending partial 8 KiB buffer is not flushed after a stream error; the exact failed-download prefix can differ from Kotlin's channel read boundaries. Successful bytes and truncation match.

## 5. Commands and results

Commands ran from `ios/`:

- `scripts/kit-test.sh --filter CoreNetworkTests`: passed after fixing initial compile errors (the missing named Swift safe-area error code and explicit throwing closure annotations in async tests). The intermediate passing run had 33 tests; four supplemental URL tests were added afterward and covered by the final full run.
- `/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java YabaiKit/.build/CoreNetworkURIProbe.java`: scratch JDK 21 probe using the Kotlin resolver's URI operations; exit 0. Its final line was `query base / cover => https://books.example/cover`. No Android source or Gradle files were changed to run it.
- `scripts/kit-test.sh`: final full run, exit 0. Logs were captured in `/tmp/core-network-full-tests.log`. CoreNetwork output:

```text
CoreNetwork Kotlin URL oracle: 384 cases checked
✔ Test run with 37 tests in 7 suites passed after 0.026 seconds.
```

Last eight lines of the full run:

```text
✔ Suite DomainModelsFixtureTest passed after 0.771 seconds.
✔ Test kotlinFixtures() passed after 1.433 seconds.
✔ Suite ListRulesFixtureTest passed after 1.434 seconds.
✔ Test kotlinFixtures() passed after 2.637 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 2.638 seconds.
✔ Test kotlinFixtures() passed after 3.255 seconds.
✔ Suite JournalModelsFixtureTest passed after 3.255 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.256 seconds.
```

- `git diff --check`: exit 0, no output.
- `git status --short`: package edit and new CoreNetwork source/test paths; the preexisting Android fixture writer remained untracked. This report was then added.
- `shasum -a 256 YabaiKit/Tests/CoreNetworkTests/Fixtures/same-origin-urls.json`: matched the original hash recorded above.

## 6. Suggested IOS_PORT_PLAN.md update

Mark the CoreNetwork implementation slice complete and ready for review: all five source files ported, 5/5 original behavior tests faithful, 384/384 oracle cases passing, 37 CoreNetwork tests and 149 CoreModel regression tests passing. Record the separate-connect-timeout limitation, retained default resource timeout, explicit JSON DTO responsibilities, and native failure-classification mapping for later data-source slices. No CoreModel changes or third-party dependencies. Link this report. The plan itself was not edited.


## Fix round 1

2026-12-08. Applied the user's decisions on all four findings in `reviews/core-network.md`.
Findings 1 and 4 are fixed; findings 2 and 3 remain explicitly accepted platform deviations.
The decision table above is updated; the earlier test-run counts describe the initial implementation.
The independent review was not edited.

### Files and behavior

Changed four source files in `YabaiKit/Sources/CoreNetwork/`:

- `NetworkFailureClassification.swift`: moved `badServerResponse` into retryable protocol/stream I/O in
  the implementation and doc-comment table. Ordinary HTTP 4xx/5xx statuses are not URLErrors.
- `LenientJson.swift`: documented the accepted difference: Swift rejects quoted Ints and accepts `7.0`,
  unlike Kotlin. The user's rationale is that the three servers emit plain JSON numbers. Decoder behavior
  is unchanged.
- `NetworkModule.swift`: documented that AppCore address failover must not rely on a 2 s connect limit.
  The intentionally unused `connectTimeoutMillis` and client configuration are unchanged.
- `StreamingDownloadSupport.swift`: fills a fixed 8 KiB `[UInt8]` using the iterator, then writes the
  filled slice. No per-byte `Data.append` or explicit cancellation check remains. Checks occur before
  consumption and after each chunk, including the final partial/empty chunk. The generic signature is
  preserved. A concrete `URLSession.AsyncBytes` overload lets the optimizer inline its buffered iterator;
  the generic buffered implementation alone did not meet the throughput target. Both overloads share
  create/truncate and close handling. Stream/write/cancellation errors still propagate; cleanup close
  failures do not replace the original error. Partial buffers remain unwritten on failure.

Changed three existing test files in `YabaiKit/Tests/CoreNetworkTests/`:

- `NetworkFailureClassificationTest.swift`: moved `badServerResponse` from rejected to accepted codes,
  verifying both URLError and NSError forms (now 39 accepted and 10 named rejected URL codes, plus unknown).
- `LenientJsonTest.swift`: added `quotedIntegerIsRejected` for `{"count":"7"}` throwing DecodingError.
- `StreamingDownloadSupportTest.swift`: added real AsyncBytes tests for 0/1/8192/8193/24593 bytes with
  exact contents and truncation, and caller cancellation after obtaining the response. A local URLProtocol
  supplies the bodies; no external network requests are made.

Created `YabaiKit/Tests/CoreNetworkTests/StreamingDownloadBenchmarkTest.swift`. Its 256 MiB benchmark is
checked in with `.disabled` and an opt-in reason/command. It was run with the trait absent, then disabled
before the final full run. Appended this section to `reviews/core-network-swift.md` and corrected its
failure-classification table. No other files were changed by this round.

### Kotlin coverage and test accounting

Read all five Kotlin production files and both test files again. The fixes cover
`NetworkFailureClassification.kt` and `StreamingDownloadSupport.kt`; the accepted deviations relate to
`LenientJson.kt` and `NetworkModule.kt`. `SameOriginUrls.kt` needs no change in this round and its existing
384-case oracle still passes. No Kotlin source, test, fixture, package manifest, or plan was changed.

The Kotlin behavior suite still has **5 tests: 5 faithfully ported, 0 weakened, 0 missing, 0 skipped**.
The separate opt-in fixture generator is unchanged. This round adds four Swift declarations (quoted Int,
parameterized native streaming, native cancellation, benchmark), taking CoreNetwork from 37 to **41**:
**40 enabled, 1 intentionally disabled performance benchmark**, across 8 suites. The existing generic
streaming tests for chunk boundaries, errors, empty files, truncation and cancellation also pass.
CoreModel regression results remain **149 declarations / 48 suites**, including its 2 pre-existing disabled
Kotlin-source-scanner tests. No new behavior deviations or open questions beyond the user's decisions.

### Release benchmark

Reproduced the reviewer's workload: 256 MiB of byte 42 delivered in 64 KiB pieces by URLProtocol, consumed
as real URLSession.AsyncBytes and written to a temporary regular file. Measured only `writeBody`, including
file open/write/close, with ContinuousClock; response acquisition and post-write validation are outside the
measurement. All runs asserted file size and every byte, then removed the output. These are local Mac
measurements, not LAN or iPhone throughput.

| Implementation | Seconds | MiB/s |
|---|---:|---:|
| Before this round, unchanged production writer | 19.476270584 | 13.144 |
| Intermediate fixed-buffer generic iterator | 11.282300917 | 22.690 |
| Final concrete AsyncBytes overload | **0.892929292** | **286.697** |

The final path is about **21.8× faster** than the same-session baseline and well under 2 seconds.
The independent review's earlier 20.604 s baseline is separate evidence, not this run's baseline.

For each measurement, ran:

```bash
scripts/kit-test.sh -c release -debug-info-format none --filter StreamingDownloadBenchmarkTest
```

All three runs exited 0. Logs: `/tmp/core-network-fix1-before.log`,
`/tmp/core-network-fix1-buffered.log`, `/tmp/core-network-fix1-after.log`.
Final benchmark output:

```text
CoreNetwork benchmark: URLSession.AsyncBytes 256 MiB seconds=0.892929292 MiB/s=286.69683287755777
✔ Test urlSessionAsyncBytes256MiB() passed after 1.740 seconds.
✔ Suite StreamingDownloadBenchmarkTest passed after 1.741 seconds.
✔ Test run with 1 test in 1 suite passed after 1.741 seconds.
```

### Final checks and plan handoff

`scripts/kit-test.sh` ran everything after restoring `.disabled`; exit 0, no compiler warnings or errors.
Log: `/tmp/core-network-fix1-full.log`. CoreNetwork output:

```text
CoreNetwork Kotlin URL oracle: 384 cases checked
✔ Test run with 41 tests in 8 suites passed after 0.042 seconds.
```

Last eight lines of the full run:

```text
✔ Suite LibrarySeriesRootsFixtureTest passed after 1.377 seconds.
✔ Test kotlinFixtures() passed after 2.665 seconds.
✔ Suite ListRulesFixtureTest passed after 2.665 seconds.
✔ Test kotlinFixtures() passed after 5.040 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 5.042 seconds.
✔ Test kotlinFixtures() passed after 6.046 seconds.
✔ Suite JournalModelsFixtureTest passed after 6.047 seconds.
✔ Test run with 149 tests in 48 suites passed after 6.048 seconds.
```

`git diff --check`: exit 0, no output. The URL fixture's SHA-256 remains
`bce3d47c9f223949ecc1b4f950adbdabf709d32d69270aa5121dcd3a3a5453ed`.

`../IOS_PORT_PLAN.md` should record CoreNetwork fix round 1 complete: findings 1 and 4 fixed,
findings 2 and 3 accepted per the user's decisions, 5/5 original tests faithful, 384 oracle cases passing,
40 enabled CoreNetwork tests plus the opt-in benchmark, and the 0.893 s release result. Carry forward the
accepted numeric-decoding/connect-timeout differences and the existing explicit DTO/JSON wiring
responsibilities into dependent slices. Link this section for the reviewer to record acceptance; the plan
itself was not edited.
