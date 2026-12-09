# DataKavita Swift port — slice 3

Implemented the complete `data:kavita` module in `DataKavita`. The full `scripts/kit-test.sh` run succeeds: DataKavita 96 tests, CoreNetwork 41 tests, CoreModel 149 tests. All 80 ordinary Kotlin tests are ported with their original case names. All 372 generated fixture cases pass, including the 29 byte-for-byte request-encoding cases.

## 1. Files created or changed

Created ten files in `YabaiKit/Sources/DataKavita/`, one per Kotlin main file, with matching basenames (table below).

Created in `YabaiKit/Tests/DataKavitaTests/`:

- `KavitaApiTest.swift`, `KavitaCollectionsApiTest.swift`, `KavitaDtosTest.swift`, `KavitaJournalSyncSupportTest.swift`, `KavitaListsApiTest.swift`, `KavitaSeriesMetadataTest.swift`, `KavitaSessionRenewalTest.swift`: the seven original test classes.
- `KavitaFixtureTests.swift`: one test for each generated JSON file.
- `KavitaPlatformTests.swift`: eleven additional tests for the Swift transport, concurrency/error propagation and fixture harness.
- `HTTPTestSupport.swift`, `TestSupport.swift`: URLProtocol transport stub and per-test API/repository fakes.
- `FixtureSupport.swift`, `FixtureModelAdapters.swift`: fixture decoding and explicit typed record adapters. The comparison preserves array order and UTF-16 string identity; unknown function keys fail. The support follows the existing CoreModel fixture convention.

Changed `YabaiKit/Package.swift`: added the DataKavita library, its target depending only on CoreModel and CoreNetwork, and DataKavitaTests with `.copy("Fixtures")`.

Changed only access levels in `YabaiKit/Sources/CoreModel/CoreModel.swift`. These twelve existing declarations are now public: `textKey`, `textEquals`, `rootLower`, `trimmed`, `nonblank`, `regexGroups`, `literalPrefix`, `distinctBy`, `distinctText`, `caseInsensitiveCompare`, `clamped`, `kotlinIntOrNull`. Their implementations are unchanged. No CoreNetwork declarations or existing tests were changed.

Created this report, `reviews/data-kavita-swift.md`.

The generated fixture directory and everything outside `ios/` were left untouched. The Kotlin `IosFixtureWriterTest.kt` and fixture directory were already untracked when work began. No commits, branches, signing changes or dependencies were added.

## 2. Kotlin coverage

The checkout contains **10 main files, 2,717 lines**, rather than the brief's 11 files / 2,734 lines. Every main file present at the specified path was read and ported. Nothing was omitted.

| Kotlin file | Lines | Swift file / coverage |
|---|---:|---|
| `KavitaApi.kt` | 751 | `KavitaApi.swift`: protocol and defaults, session/catalog/progress records, all endpoints, errors, request and response transport |
| `KavitaDtos.kt` | 685 | `KavitaDtos.swift`: all DTO fields, domain/catalog/progress/format mappings, name helpers and Kotlin-order wire encoding |
| `KavitaCollectionsApi.kt` | 180 | `KavitaCollectionsApi.swift`: collections, DTO mapping and all mutations |
| `KavitaListsApi.kt` | 306 | `KavitaListsApi.swift`: list CRUD, positions, Want to read, collection delegation |
| `KavitaSeriesMetadata.kt` | 52 | `KavitaSeriesMetadata.swift`: metadata mapping and ordered case-insensitive merging |
| `KavitaChapterTitleSupport.kt` | 99 | `KavitaChapterTitleSupport.swift`: generated-title filtering, volume and archive fallbacks |
| `KavitaCatalogTitleEnrichment.kt` | 54 | `KavitaCatalogTitleEnrichment.swift`: chapter traversal, deduplication, bounded enrichment, error propagation |
| `KavitaSessionRenewal.kt` | 100 | `KavitaSessionRenewal.swift`: refresh/key fallback and mutex-protected JWT lifetime cache |
| `KavitaJournalSyncSupport.kt` | 459 | `KavitaJournalSyncSupport.swift`: review/rating/history conversion, partial-cache preservation and ordered dirty pushes |
| `KavitaRemoteJournalPusher.kt` | 31 | `KavitaRemoteJournalPusher.swift`: caller-owned session client, source filtering and push gate |

Large DTO/API files remain paired with their Kotlin source as explicitly requested. Shared logic remains in its existing owning target; no app-shell logic or dependency-wiring side effects were introduced.

## 3. Tests

| Kotlin class | Kotlin tests | Swift tests ported | Skipped / weakened |
|---|---:|---:|---:|
| KavitaDtosTest | 28 | 28 | 0 |
| KavitaApiTest | 9 | 9 | 0 |
| KavitaCollectionsApiTest | 8 | 8 | 0 |
| KavitaListsApiTest | 5 | 5 | 0 |
| KavitaSeriesMetadataTest | 3 | 3 | 0 |
| KavitaSessionRenewalTest | 8 | 8 | 0 |
| KavitaJournalSyncSupportTest | 19 | 19 | 0 |
| **Ordinary tests** | **80** | **80** | **0** |

The five Kotlin fixture-writer tests are represented by five Swift fixture-consumer tests, rather than a second fixture writer. Every case is decoded, invokes the corresponding Swift operation and compares its result with the recorded Kotlin output. No expected output was edited.

| Fixture file | Function keys | Cases |
|---|---:|---:|
| `dtos.json` | 16 | 107 |
| `progress.json` | 3 | 85 |
| `titles.json` | 5 | 101 |
| `session.json` | 3 | 50 |
| `requests.json` | 13 | 29 |
| **Total** | **40** | **372** |

The eleven added tests cover:

1. Catalog endpoint methods/URLs/bodies, default argument forwarding and remembered API keys through login, refresh and series fetches.
2. Journal endpoint contracts, rating clamping, omitted null review bodies, 204 responses and UTC millisecond formatting (including negative epoch and integral seconds).
3. Create/add/delete reading-list requests and invalid numeric IDs throwing before a request.
4. 30/45/120-second request timeouts, escaped API-key query parameters and headers, binary responses and streamed destination truncation.
5. Same-origin credential rejection and unsuccessful downloads leaving an existing destination intact.
6. Supplemental lookup budget/deduplication behavior and propagation of cancellation/unauthorized errors.
7. Session renewal avoiding API-key fallback on network failures and cancellation.
8. Journal pull/push propagating cancellation and authorization failure without replacing cache or marking dirty entries clean/failed.
9. Remote journal pusher source filtering, push gate and returned failures.
10. Kotlin UTF-16 identity, root-locale final-sigma case mapping, deduplication and whitespace trimming.
11. Unknown fixture-function rejection and comparisons detecting reordered arrays and distinct Unicode spellings.

HTTP tests use a URLProtocol registered on an injected ephemeral URLSessionConfiguration. Each session has an isolated, mutex-protected test route and request recorder; no real server is contacted. Original assertions are retained; request method, URL, authorization and exact JSON body checks are strengthened where applicable. Test display names were mechanically compared against all seven Kotlin test classes: all match.

Full-suite pre-existing skips remain unchanged: two CoreModel Kotlin scanner tests and CoreNetwork's opt-in 256 MiB benchmark. DataKavita has no skipped tests.

## 4. Platform mappings, deviations and questions

- `KtorKavitaApi` is an actor. Its mutable API key cannot race; its immutable lists client is Sendable. The JWT cache uses `Synchronization.Mutex`. Production code contains no unchecked Sendable conformance, detached tasks, force unwraps, `try!`, fatal errors or preconditions.
- HTTP uses the injected URLSession. All JSON response decoding uses LenientJson. JSON request scalars use LenientJson with Kotlin's explicit field ordering and nil omission; floating-point wire values retain the Kotlin decimal form (`0.0`, `5.0`). Request fixtures compare the resulting strings byte-for-byte, including escaping, nested object order and required zero/false fields.
- The three Ktor per-request timeout values map to URLRequest.timeoutInterval as specified. The existing CoreNetwork decision still applies: URLSession has no separate connect timeout, and failover must not assume a two-second connect limit.
- The existing LenientJson numeric-decoding decision is retained: JSONDecoder rejects quoted DTO integer values and accepts integral decimal JSON numbers. No CoreNetwork behavior was changed. JWT claims and collection source values explicitly support primitive strings because their Kotlin code reads `JsonPrimitive` rather than an integer DTO field.
- Kotlin exceptions become Swift errors. `KavitaUnauthorizedException` remains independently distinguishable, with all original messages. Cancellation and retryable transport failures propagate at their original policy boundaries. URLSession cancellation (`URLError.cancelled`) also propagates through the fallback/preservation paths.
- Chapter downloads use CoreNetwork's bounded streaming writer. Ktor's authenticated-request exception wrapper is represented by status validation in the transport, because URLSession does not throw Ktor-style exceptions for HTTP statuses.
- A throwing protocol getter represents the Kotlin default `lists` getter that throws when unimplemented. Default arguments forward to actual protocol requirements.

**Questions — preserved Kotlin behavior:**

1. `toKavitaArchiveDisplayTitle` applies `substringAfterLast('\\', missingDelimiterValue = normalized)` after removing a forward-slash prefix. When there is no backslash, it restores the original normalized path. Thus `/comics/Saga 001.cbz` becomes `/comics/Saga 001`, not `Saga 001`. The matching fixture passes; the Swift port deliberately preserves this behavior.
2. An unresolved chapter with a missing ID consumes one slot in the supplemental-request limit before it is skipped. The added budget test preserves this ordering.

No new intentional behavioral deviations were introduced. Validation is on macOS with fixtures and stubbed transport; no live Kavita deployment or physical-device run was performed. The fixture writer intentionally does not expose private journal converters, so journal parity is covered by the original nineteen tests plus additional failure-path tests, rather than new Kotlin-generated fixture files.

## 5. Commands and results

Read `AGENTS.md`, the port plan (including both CoreNetwork decisions), architecture rules, all ten Kotlin main files, all seven Kotlin test files and the fixture writer. Inspected existing CoreModel/CoreNetwork types and helpers. `rg` is unavailable in this shell, so scoped `find`, `grep` and Python were used.

Implementation checks:

- `scripts/kit-test.sh --filter DataKavitaTests` during development: first the five fixture tests passed; after porting, all 85 original/fixture tests passed.
- `xcrun swift-format format --in-place ...`: formatted new Swift sources and tests. The package's existing indentation was retained in the final edit; its tested products, dependencies and resources are unchanged.
- Production forbidden-pattern scan: no matches for `try!`, `fatalError`, `@unchecked Sendable`, `precondition`, or `preconditionFailure` in DataKavita.
- `git diff --check`: exit 0, no output.
- **Final `scripts/kit-test.sh`: exit 0.** Per-target final lines:

```text
✔ Test run with 96 tests in 9 suites passed after 0.104 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.045 seconds.
✔ Test run with 149 tests in 48 suites passed after 6.143 seconds.
```

Literal last lines of that run:

```text
✔ Test kotlinFixtures() passed after 2.726 seconds.
✔ Suite ListRulesFixtureTest passed after 2.727 seconds.
✔ Test kotlinFixtures() passed after 4.997 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 4.997 seconds.
✔ Test kotlinFixtures() passed after 6.140 seconds.
✔ Suite JournalModelsFixtureTest passed after 6.142 seconds.
✔ Test run with 149 tests in 48 suites passed after 6.143 seconds.
```

## 6. Suggested IOS_PORT_PLAN.md handoff

The reviewer should record that slice 3's implementation is complete and ready for independent review: ten Kotlin files / 2,717 lines ported, 80/80 ordinary tests, five fixture consumers covering 372 cases, eleven added tests, full kit green. Record the twelve CoreModel visibility changes, the two preserved Kotlin quirks above, and the continued applicability of the existing CoreNetwork timeout/number decisions.

After independent review and any required fix round, mark queue line 3 done and advance lane A to slice 5, DataGrimmory. Do not mark phone verification complete. `IOS_PORT_PLAN.md` and parity documents were not edited by this coding session.


## Fix round 1

2026-12-08. Fixed exactly the two transport findings in `reviews/data-kavita.md`. Full `scripts/kit-test.sh`: **exit 0**, DataKavita **100 tests**, CoreNetwork **41 tests**, CoreModel **149 tests** (the same three pre-existing skips).

### Files changed

- `YabaiKit/Sources/DataKavita/KavitaApi.swift`: chapter downloads classify HTTP 401 immediately after receiving headers, before iterating the body or opening the destination, and throw `KavitaUnauthorizedException("Kavita access token was rejected.")`. Other error statuses still consume their bodies for diagnostic messages. An unfinished response is cancelled on exit. The four reader operations now apply the overall deadline as well as their existing idle timeout; the internal initializer supplies the test seam without changing the public initializer.
- Added `YabaiKit/Sources/DataKavita/KavitaRequestDeadline.swift`: a DataKavita-owned structured task-group race between the complete transport operation (including body consumption / streamed writing) and a cancellable `Task.sleep`. The losing child is cancelled and awaited. Production deadlines are 30 seconds for chapter info, 45 seconds for image/thumbnail, and 120 seconds for chapter downloads. A duration closure lets tests scale only the overall deadline. Requests without these explicit reader timeouts keep their existing behavior.
- Added `YabaiKit/Tests/DataKavitaTests/KavitaTransportRegressionTests.swift`: four test methods, twelve executed cases, with an isolated URLProtocol stream fixture.
- Appended this section to `reviews/data-kavita-swift.md`.

CoreModel, CoreNetwork, existing tests, all fixtures and the independent review are unchanged in this round (verified against pre-edit SHA-256 snapshots). Nothing outside `ios/` was edited. No dependencies, commits, branches or signing changes.

### Kotlin coverage and failure semantics

This fix covers `KavitaApi.kt`: chapter-info timeout at 428–430, image at 604–606, thumbnail at 631–633, download at 677–679 and its streaming status check at 690–692 / 709–718. Other Kotlin files are outside these two findings and were not changed or re-ported.

The deadline throws **`URLError(.timedOut)`**, `NSURLErrorDomain` code **-1001**. The unchanged `CoreNetwork/NetworkFailureClassification.swift` classifies it as **retryable** (`isRetryableNetworkFailure == true`), matching the Kotlin treatment of `HttpRequestTimeoutException`. Caller cancellation is checked before the race and on both success/error exits; it propagates as `CancellationError`, classified **non-retryable**. Cancelling streamed work explicitly cancels its URLSession task, including while waiting for more body bytes. The existing bounded CoreNetwork writer is reused unchanged.

The destination remains untouched on HTTP rejection, including a failed 401 body and a timed-out 503 body. A successful-status download still uses the existing truncating writer and can leave partial content on transport failure/cancellation, as before.

No new behavioral deviations or questions. This supersedes the original report's incomplete mapping of request timeout to `URLRequest.timeoutInterval` alone. The previously accepted CoreNetwork connect-timeout and numeric-decoding deviations remain unchanged.

### Tests added

1. `unauthorizedDownloadRejectsHeadersBeforeFailingBody`: HTTP 401 with a partial JSON body scheduled to fail with `.networkConnectionLost`; checks the exact unauthorized error, cancellation before body failure, and unchanged destination.
2. `tricklingBodyExceedsOverallDeadline`: five parameterized cases (chapter info, image, thumbnail, successful-status download, 503 download). The server emits bytes every 20 ms and would complete at 2.1 s. Overall deadlines scale to 0.30 / 0.45 / 1.20 s, while outgoing idle intervals remain 30 / 45 / 120 s. Checks `.timedOut`, retryable classification, multiple chunks received, cancellation before completion, correct configured duration and destination preservation on 503.
3. `otherDownloadErrorsStillReadBodyForMessage`: a split 503 problem body must produce the complete `busy` message and preserve the destination.
4. `callerCancellationStopsBodyWithoutBecomingTimeout`: five parameterized cases covering the same paths; cancels after body chunks arrive and checks `CancellationError`, non-retryable classification and transport cancellation.

The original **80/80 ordinary Kotlin tests** remain ported, with none skipped or weakened; the five fixture consumers still cover **372 cases**. The eleven existing platform tests plus four new regression methods bring DataKavita to **100 tests**. No Kotlin test or fixture generation was run in this fix round. URLProtocol tests exercise the actual URLSession buffered and streamed APIs; no live server or device was tested.

### Commands and results

- `scripts/kit-test.sh --filter KavitaTransportRegressionTests`: initial compilation found a test-fixture initialization-order error; corrected, then **exit 0**, four tests / twelve cases passed in 1.266 s.
- `scripts/kit-test.sh`: **exit 0**. Suite summaries:

```text
✔ Test run with 100 tests in 10 suites passed after 1.227 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.030 seconds.
✔ Test run with 149 tests in 48 suites passed after 5.704 seconds.
```

Last lines of the full run:

```text
✔ Suite DomainModelsFixtureTest passed after 0.960 seconds.
✔ Test kotlinFixtures() passed after 2.407 seconds.
✔ Suite ListRulesFixtureTest passed after 2.408 seconds.
✔ Test kotlinFixtures() passed after 4.759 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 4.760 seconds.
✔ Test kotlinFixtures() passed after 5.703 seconds.
✔ Suite JournalModelsFixtureTest passed after 5.704 seconds.
✔ Test run with 149 tests in 48 suites passed after 5.704 seconds.
```

- `git diff --check`: exit 0, no output. Scoped file hashes confirm the change list above; all five fixture files and the review are unchanged.

### Suggested IOS_PORT_PLAN.md update

Record slice 3 fix round 1 as complete: both transport findings fixed, four regression methods / twelve cases added, full kit green with DataKavita at 100 tests. The fixes are ready for reviewer verification before marking slice 3 accepted and advancing lane A. Keep 80/80 ordinary Kotlin tests, 372 fixture cases, existing accepted deviations and pending phone verification. The plan was not edited.
