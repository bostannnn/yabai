# CoreNetwork review

2026-12-08. Independent review against the Android implementation. **Changes requested: four findings below.** The five original Kotlin tests are faithfully ported and the existing 384 URL cases pass; those cases were not regenerated or re-derived.

Paths below are relative to `ios/`. Only this report remains from the review. Temporary tests and JVM probes were deleted; production code, existing tests, fixtures, the coder's report, Android and the port plan were not edited.

## Findings

### 1. P2 — Transport `badServerResponse` is incorrectly treated as an application failure

- **Swift:** `YabaiKit/Sources/CoreNetwork/NetworkFailureClassification.swift:23–25,73–77`; the rejected-code test at `YabaiKit/Tests/CoreNetworkTests/NetworkFailureClassificationTest.swift:29–35` locks in this classification.
- **Kotlin:** `../core/network/src/main/kotlin/com/example/unifiedreader/core/network/NetworkFailureClassification.kt:5–14` accepts every `IOException`, including `ProtocolException`.
- **Input and results:** `URLError(.badServerResponse)` without an underlying error returns **false** in Swift. A protocol I/O failure returns **true** through the compiled Kotlin predicate. In the JVM probe, the project's OkHttp 4.12.0 `StatusLine.Companion.parse("HTTP/1.1 xyz Bad Gateway")` actually threw `java.net.ProtocolException`, which the production predicate classified as true.
- **Why this is a mismatch:** Apple's [`badServerResponse` definition](https://developer.apple.com/documentation/foundation/urlerror/badserverresponse) describes bad data received by the URL loading system. It is not the representation of an ordinary HTTP 4xx/5xx response. The comment conflates transport/protocol failures with application status handling.
- **Cost at callers:** `../app/src/main/java/com/example/unifiedreader/RemoteServerAddressFailover.kt:31–38` stops without trying the backup on false. `../data/kavita/src/main/kotlin/com/example/unifiedreader/data/kavita/KavitaJournalSyncSupport.kt:224–232` then records an item failure instead of throwing to the enclosing address failover. Application HTTP errors should remain distinct from this transport error.
- **Verification:** **Ran** the Swift error-input scratch test and the JVM/OkHttp probe. This verifies classification and an actual OkHttp protocol exception. It does **not** establish that the exact malformed status line above produces `-1011` on this macOS version: live loopback binding was denied. The native error's meaning comes from Apple's documentation. Do not describe this as an end-to-end same-wire test.

### 2. P2 — The shared JSON decoder differs on ordinary numeric wire values

- **Swift:** `YabaiKit/Sources/CoreNetwork/LenientJson.swift:8`; `YabaiKit/Tests/CoreNetworkTests/LenientJsonTest.swift:7–42` covers optional fields/defaults but not numeric representation.
- **Kotlin:** `../core/network/src/main/kotlin/com/example/unifiedreader/core/network/LenientJson.kt:9–12` uses kotlinx.serialization JSON 1.7.3 with its default numeric decoding behavior.
- **Input:** decode an object with an integer value (`Map<String, Int>` / `[String: Int]`).

| JSON input | Actual Kotlin result | Actual Swift result |
|---|---|---|
| `{"count":"7"}` | `count = 7` | `DecodingError.typeMismatch` at `count` |
| `{"count":7.0}` | `JsonDecodingException` | `count = 7` |
| `{"count":7e0}` | `count = 7` | `count = 7` |
| `{"count":7}` | `count = 7` | `count = 7` |

- **Cost:** a server field represented as a quoted number can stop an otherwise valid DTO response from decoding. Conversely, Swift accepts a representation Android rejects. These are plain JSON values, not Unicode/pathological inputs. No claim is made that a particular currently deployed server emits them.
- **Required follow-up:** cover numeric token compatibility in the shared decoding contract or an explicitly required DTO adapter. The coder's list of synthesized-Codable limitations is incomplete: constructor defaults, `CodingKeys`, and enum serializers alone do not account for this difference.
- **Verification:** **Ran** Swift scratch decoding and the compiled Kotlin `LenientJsonKt.getLenientJson()` with the real 1.7.3 map/int serializers. Both integer values fit in 32 bits, so this is not an integer-width difference.

### 3. P2 — The caller's connect-timeout contract is discarded

- **Swift:** `YabaiKit/Sources/CoreNetwork/NetworkModule.swift:6–14`; `YabaiKit/Tests/CoreNetworkTests/NetworkModuleTest.swift:27–31` asserts the omission rather than parity.
- **Kotlin:** `../core/network/src/main/kotlin/com/example/unifiedreader/core/network/NetworkModule.kt:13–20,27–28` sets independent connect and socket timeouts. The pinned [Ktor 3.0.3 OkHttp engine](https://github.com/ktorio/ktor/blob/3.0.3/ktor-client/ktor-client-okhttp/jvm/src/io/ktor/client/engine/okhttp/OkHttpEngine.kt#L210-L226) applies them to OkHttp's connect and read/write limits.
- **Inputs and results:**

| Factory arguments, milliseconds | Kotlin configuration | Observed Swift configuration |
|---|---|---|
| defaults: `2000, 5000` | connect 2 s; read/write 5 s | idle request timeout 5 s; no independent connect budget |
| `8000, 15000` | connect 8 s; read/write 15 s | idle 15 s; connect argument unused |
| `15000, 30000` | connect 15 s; read/write 30 s | idle 30 s; connect argument unused |
| `1, 5000` | connect 1 ms; read/write 5 s | identical to Swift defaults |

- **Cost:** a stalled connection no longer has the LAN client's requested 2-second connect limit before address failover. The longer-timeout callers also lose half of their configuration: `../app/src/main/java/com/example/unifiedreader/AppTranslationModule.kt:31–38` and `AppUpdatesModule.kt:32–39`. The updater was inspected only as a caller; it must not be ported to iOS.
- **Required follow-up:** resolve this as an implementation requirement or an explicit accepted platform deviation before declaring full parity. The source documents the omission honestly, but documentation does not preserve the behavior. No particular elapsed connection-failure time is claimed for URLSession.
- **Verification:** **Ran** configuration scratch tests for all four pairs; **read** Kotlin configuration and the version-pinned engine. No blackhole connection timing experiment was possible in the sandbox. Apple's [request timeout](https://developer.apple.com/documentation/foundation/urlsessionconfiguration/timeoutintervalforrequest) is an idle-data interval, not a second independently configurable connect timer.

### 4. P2 — Per-byte streaming substantially limits large-download throughput

- **Swift:** `YabaiKit/Sources/CoreNetwork/StreamingDownloadSupport.swift:20–28`, particularly the async iterator, cancellation check and `Data.append` for **each byte**.
- **Kotlin:** `../core/network/src/main/kotlin/com/example/unifiedreader/core/network/StreamingDownloadSupport.kt:11–19,24` reads available blocks up to 8 KiB and writes those blocks.
- **Input:** a 256 MiB body of byte `42`, delivered in 64 KiB pieces through a test `URLProtocol` and consumed as real `URLSession.AsyncBytes`; a temporary regular output file. Release build, optimization enabled, debug information disabled. File size was asserted after writing.
- **Observed results on this Mac:**

| Swift path | Wall time | Throughput |
|---|---:|---:|
| Production `writeBody`, synthetic constant-byte async sequence | 17.420 s | 14.7 MiB/s |
| Production `writeBody`, `URLSession.AsyncBytes` | 20.604 s | 12.4 MiB/s |
| Control: same `FileHandle` API, 8 KiB `Data` block writes | 0.267 s | 958.5 MiB/s |

- **Kotlin result/contrast:** successful bytes match, but the Kotlin loop performs work per returned block, not 268 million async iterator steps/cancellation checks/appends. Kotlin's full download time was **not** measured; the block control is Swift and is not presented as a Kotlin benchmark. The control isolates the local file-write cost; it does not include URLSession delivery.
- **Cost:** even with an in-memory response, one 256 MiB comic spends about 20.6 seconds in this path. This can cap a fast LAN transfer and adds sustained processing work. The original maximum 24,593-byte test cannot expose it. Provide a chunk-oriented streaming path (or a suitable native download path at the owning boundary) and retain bounded buffering/cancellation, then repeat a large-body benchmark.
- **Verification:** **Ran** both 16 MiB and 256 MiB release benchmarks. The 16 MiB AsyncBytes run took 1.159 seconds, consistent with the larger result. These are Mac measurements, not iPhone throughput or measured CPU/energy figures.

## Kotlin test accounting

**5 faithful, 0 weakened, 0 missing, 0 skipped.** All names, inputs and ten original assertions in `../core/network/src/test/kotlin/com/example/unifiedreader/core/network/SameOriginUrlsTest.kt:10–37` are present in `YabaiKit/Tests/CoreNetworkTests/SameOriginUrlsTest.swift:7–29`.

`IosFixtureWriterTest.sameOriginUrls` is a separate opt-in generator, not a sixth behavior test to translate. Its existing 384 outputs were consumed by the existing Swift test; neither writer nor JSON was changed. Fixture SHA-256 remains:

```text
bce3d47c9f223949ecc1b4f950adbdabf709d32d69270aa5121dcd3a3a5453ed
```

The target retains **37 Swift test declarations**: the five originals plus 32 additions. The non-URL additions mostly test the chosen native adaptation, not a Kotlin oracle. In particular, the retry table and ignored-connect-timeout assertions do not prove equivalence. Six temporary review test declarations were exercised (five together, the additional close-path test separately); all were deleted, so no permanent tests were added in this review.

## What was not checked

- No live server, physical iPhone, simulator, actual DeepL/GitHub request, or packet-level cross-client comparison. A loopback socket bind failed with `PermissionError: [Errno 1] Operation not permitted`; no permission workaround was attempted.
- No measured blackhole connect timeout, upload write timeout, redirect/authentication policy comparison, ATS/local-network permission test, or seven-day transfer. The observed URLSession resource timeout is 604800 seconds, whereas this Kotlin factory installs no total request timeout. That acknowledged difference is not a realistic large-comic timeout finding by itself.
- No injected disk-full or close-system-call failure. Close-error propagation was inspected; actual file descriptors were checked after success, stream failure and cancellation.
- No exhaustive proof that every native URL/POSIX/Cocoa error maps to the exception a JVM client would produce. Ordinary DNS, timeout, TLS, nested I/O and file-open categories were checked; the existing exhaustive native-code table tests are not cross-platform error fixtures.
- No complete source DTO serialization review, full Android/Gradle rerun, CoreModel regression-suite execution, or Kotlin large-transfer benchmark. The JVM probes used existing compiled CoreNetwork classes and cached library jars; they did not rebuild Android.
- No search for exotic Unicode, ancient-date or artificial URI differences. No new resolver mismatch was found in the realistic cases checked.

## Other checked behavior and scope

**URL resolution:** read `KavitaApi.kt:649–665`, `KavitaDtos.kt:603–630`, `StumpApi.kt:440–468` and `StumpDtos.kt:342–350`. Nine extra cases were run through Swift and the actual compiled Kotlin resolver, with identical strings. These cover absolute and relative Kavita series/chapter covers, raw `+`, `/`, `=` API-key characters, percent escapes, Stump thumbnail/file paths, proxy prefixes, query filenames, timestamp query values, scoped IPv6, a trailing-dot NAS hostname and a zero-padded LAN address. No newly found divergent input needs adding to the writer. Useful coverage-only additions to `IosFixtureWriterTest.kt` would be:

```text
baseUrl = https://books.example/kavita
url     = https://books.example/kavita/api/Image/series-cover?seriesId=42&apiKey=abc+def/ghi==

baseUrl = https://books.example/stump
url     = api/v1/media/01J3XYZ/file?download=true&filename=Book%20One.cbz

baseUrl = http://[fe80::1%25en0]:10801
url     = /api/v1/media/01J3XYZ/file
```

These are suggestions, not edits or bug reproducers. The current 384-case fixture matrix has none of these exact inputs.

**Failure handling:** nested `NSUnderlyingErrorKey` traversal matches Kotlin's “any cause” approach, including a nonretryable wrapper around an I/O cause. A real missing-parent file-open attempt produced Swift POSIX `ENOENT` and Kotlin `FileNotFoundException`; both predicates returned true. Broadly retrying file I/O and TLS errors is intentional parity even when changing the server cannot fix a full disk or certificate. Plain cancellation and unrelated argument errors remain false. The caller's explicit cancellation handling in journal sync must be preserved when ported.

**Client/JSON integration:** disabled cookie persistence and URL caching are consistent with this Kotlin factory's lack of cookie/cache plugins. The JSON Accept header is present. Ktor's [content-negotiation plugin](https://github.com/ktorio/ktor/blob/3.0.3/ktor-client/ktor-client-plugins/ktor-client-content-negotiation/common/src/io/ktor/client/plugins/contentnegotiation/ContentNegotiation.kt) additionally performs body conversion and response media-type matching; returning URLSession alone does not. Future source callers must explicitly encode/decode and set Content-Type. This responsibility is correctly disclosed in the coder's report; it has not yet been validated through a ported source client.

The reported Codable limitations concerning missing constructor defaults, omission of default-valued fields, optional properties with non-null defaults, serial names/enum/sealed wire formats and custom nil encoding are valid responsibilities to track. Scratch tests confirmed that a missing mutable nonoptional default throws, a missing optional non-null default becomes nil, and synthesized encoding includes non-nil defaults. They do not address finding 2. The name `LenientJson` does not mean that Kotlin enables `isLenient`: it only explicitly enables `ignoreUnknownKeys` and disables `explicitNulls`.

**File lifecycle:** create/truncate and zero-byte output match. Stream errors and cancellation propagate, and no open descriptor for the destination remained after success, stream failure or cancellation in the scratch checks. The already-cancelled call creates/truncates the file before checking cancellation, as the existing test documents. Failure after 9,000 supplied bytes left 8,192 bytes: Swift drops its pending partial buffer. Kotlin writes each returned channel block, so a failed-download prefix can differ with channel scheduling; the coder disclosed this. No successful-byte mismatch was found. The generic writer does not own the network task; eventual callers must close/cancel the response task when consumption fails, analogous to the Kotlin callers' `prepareGet(...).execute` scope.

**Rules:** all five Kotlin production files were reviewed in full; none was omitted. The target builds in Swift 6 mode. Inspection found no production `try!`, force unwrap, `fatalError`, precondition trap, `@unchecked Sendable`, detached task, unsafe unguarded array indexing, duplicate Kotlin string helper, or source-specific logic in CoreNetwork. The unchecked Sendable declaration in the existing cyclic-NSError test is allowed in tests. No separate rule violation beyond the behavior/performance findings above is claimed. UI rules have no application to this target.

## Commands and evidence

All Swift tests used `scripts/kit-test.sh` from `ios/`.

- `scripts/kit-test.sh --filter CoreNetworkTests` with the first five scratch tests: **42 tests / 8 suites passed** in 2.864 s.
- JVM probe: `/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java --class-path <existing module classes and cached jars> YabaiKit/Tests/CoreNetworkTests/ReviewProbe.java`; exit 0. It called the production Kotlin resolver, JSON object and predicate plus the pinned OkHttp parser. Final line: `REVIEW JAVA ERROR java.lang.RuntimeException: java.io.IOException: reset => true`.
- `scripts/kit-test.sh -c release --filter CoreNetworkTests.ReviewScratchTests`: optional benchmark build failed during `GenerateDSYMFile` with `Operation not permitted`. Retried with debug information disabled, without changing source/manifest settings or permissions.
- `scripts/kit-test.sh -c release -debug-info-format none --filter CoreNetworkTests.ReviewScratchTests`: passed for both body sizes. The 256 MiB run ended:

```text
REVIEW SPEED synthetic 256MiB seconds=17.4196720123291
REVIEW SPEED AsyncBytes 256MiB seconds=20.603625059127808
REVIEW SPEED chunked 256MiB seconds=0.2670940160751343
✔ Test throughput() passed after 38.305 seconds.
✔ Suite ReviewScratchTests passed after 38.314 seconds.
✔ Test run with 5 tests in 1 suite passed after 38.314 seconds.
```

- `scripts/kit-test.sh --filter CoreNetworkTests.ReviewScratchTests.closesFilesOnFailureAndCancellation`: `✔ Test run with 1 test in 1 suite passed after 0.011 seconds.`
- Deleted `ReviewScratchTests.swift`, `ReviewProbe.java` and `review-classpath.tmp`. Scratch-only unhandled-file/deprecation warnings therefore do not remain in the target.
- Final unchanged-target run: `scripts/kit-test.sh --filter CoreNetworkTests`; exit 0. Last lines:

```text
✔ Suite StreamingDownloadSupportTest passed after 0.036 seconds.
CoreNetwork Kotlin URL oracle: 384 cases checked
✔ Test kotlinOracle() passed after 0.061 seconds.
✔ Suite SameOriginUrlsFixtureTest passed after 0.062 seconds.
✔ Test run with 37 tests in 7 suites passed after 0.063 seconds.
```

- `git diff --check`: exit 0. `git status --short` retains the pre-existing package change/untracked CoreNetwork files and Kotlin writer; the only additional review artifact is this report.

## Port-plan handoff

`../IOS_PORT_PLAN.md` should say that slice 2 is **implemented and reviewed, awaiting a fix/decision round**, not accepted as complete. Record 5/5 original tests faithful, 384 existing fixture cases passing, the extra URL checks finding no mismatch, and the four findings above. Track native timeout policy and explicit source-level JSON wiring/default handling before dependent source slices claim parity. Link this report. The plan was not edited.
