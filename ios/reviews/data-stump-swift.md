# Slice 6 — DataStump Swift port

Implemented all three `data:stump` source files. `scripts/kit-test.sh` exits 0 across all seven targets. `DataStumpTests` has 32 passing tests, including all 610 Kotlin fixture cases. No Kotlin source, generated fixture, existing test target, signing setting, or file tracked outside `ios/` was changed. No commit, branch, push, or new dependency.

## 1. Files created or changed

Created production files, matching the Kotlin filenames:

- `YabaiKit/Sources/DataStump/StumpApi.swift`: public contracts and values, immutable injected-URLSession client, REST and GraphQL requests, HTTP errors, streamed file download.
- `YabaiKit/Sources/DataStump/StumpDtos.swift`: all DTOs and mappings, UTF-16 value equality/hashing, ordered JSON tree and wire encoding. This file remains large to preserve the one-Kotlin-file/one-Swift-file correspondence; Swift equality, initializers, Codable handling and ordered serialization account for the additional lines.
- `YabaiKit/Sources/DataStump/StumpGraphQlResponseHandling.swift`: error details, authorization detection, strict/partial response handling, exceptions preserving their data.

Created tests:

- `StumpDtosTest.swift` and `StumpGraphQlResponseHandlingTest.swift`.
- `StumpFixtureTests.swift`: one test for each of the four fixture files.
- `StumpPlatformTests.swift` and `StumpTransportRegressionTests.swift`.
- `FixtureSupport.swift`, `FixtureModelAdapters.swift`, `FixtureStumpAdapters.swift`, `HTTPTestSupport.swift`: test-local adapters and URLProtocol helpers. Relevant helpers were copied from the reviewed Grimmory tests; the existing test target was not changed.

Changed `YabaiKit/Package.swift`: exactly six added lines for the library product, target depending only on `CoreModel` and `CoreNetwork`, and resource-bearing test target. No reformatting of this file.

Created this report. Existing CoreModel/CoreNetwork declarations made public: **none**. Reused their string/collection helpers, domain values, format and timestamp mapping, `LenientJson`, `resolveSameOriginUrl`, and bounded `writeBody`.

## 2. Kotlin coverage

| Kotlin source | Coverage |
|---|---|
| `StumpApi.kt` | All 14 protocol/client methods, four domain records, unauthorized exception, base normalization, GraphQL queries/variables, status handling |
| `StumpDtos.kt` | All 23 DTOs, session/library/series/media mapping, metadata facets and display strings, active/finished progress |
| `StumpGraphQlResponseHandling.kt` | All error details and classification branches, data presence, strict rejection, partial-data preservation |

No production files or functions left out. Read both test files and the entire `IosFixtureWriterTest.kt`; the writer and fixtures were already present and were not regenerated or edited.

Transport follows Kotlin: ordinary calls use buffered `session.data(for:)`; only `downloadMediaFile` uses `session.bytes(for:)` and `writeBody`. The streamed path checks 401 before iterating the body or opening/truncating the destination, cancels the underlying task on exit, and propagates caller cancellation. Buffered calls check status before decoding their buffered body. Non-401 failures read the text for unauthorized detection or the error message.

Stump has no per-request `requestTimeoutMillis` overrides. It preserves the injected socket timeout and URLSession resource policy; the Kavita-only deadline helper was not copied. The protocol's default `getSeriesDetailResult` has a real forwarding body calling the `getSeriesDetail` requirement; tests check both the default witness and concrete override through `any StumpApi`.

## 3. Tests

Kotlin has **12 ordinary tests**: 8 DTO/progress tests and 4 GraphQL tests. All 12 are ported with the original display names, inputs and assertions. No tests skipped. Kotlin's `assertSame(data, result.data)` becomes value equality because Swift JSON is a value; the data-preservation and error assertions remain.

Four additional fixture tests consume every recorded case:

| Fixture | Function keys | Cases |
|---|---:|---:|
| `dtos.json` | 7 | 138 |
| `progress.json` | 2 | 123 |
| `graphql.json` | 5 | 115 |
| `requests.json` | 14 | 234 |
| Total | 28 file/key groups (27 distinct functions) | 610 |

Every function key is dispatched explicitly; an unknown key fails. Every output is compared, including fields, list order, exception type/message, and exact request body bytes. The requests test exercises all 14 API methods through URLProtocol, including six base-URL shapes, headers, query strings, GraphQL variables, success/status failures, partial GraphQL errors, authorization errors and rejected cross-origin URLs.

The fixture diagnostic adapter translates actual Foundation `DecodingError` type/path and the input token offset into kotlinx.serialization's diagnostic vocabulary. It never uses expected output to manufacture actual results. All ten malformed-JSON fixture cases compare the complete translated diagnostic. Production still exposes native Swift decoding errors, not JVM exception objects.

Sixteen additional platform/transport tests cover:

- Missing/null DTO defaults, unknown fields, explicit JsonNull versus absent optional values, ordered JSON and number lexemes.
- The accepted quoted/decimal integer decoding difference; Kotlin Int32 page arithmetic and outgoing overflow.
- UTF-16 equality/hashing and fixed-locale facet deduplication.
- HTTP reason phrases, preserved nonblank whitespace, injected socket timeout.
- GraphQL exception payloads and `isIncomplete` default/override.
- Default protocol dispatch and concrete partial-result dispatch.
- Binary file writing/truncation, 401 before a failing streamed body with an existing destination retained, non-401 streamed error-body handling.
- Cancellation stopping buffered requests and streams.
- A catalog larger than 1 MiB decoding all 2,000 entries through the buffered path.

`DataStumpTests`: **12 ported + 4 fixture + 16 additional = 32 passing tests**.

## 4. Deviations and Questions

No intentional domain or request-wire behavior changes. The accepted CoreNetwork platform differences remain: URLSession has no separate connect timeout, retains its resource timeout, rejects quoted integer fields and accepts `7.0`. Stump adds no independent total deadline because Kotlin does not set one.

Swift errors replace JVM exception classes; application exceptions preserve messages and GraphQL detail arrays. JSON tree fields retain declaration/insertion order and numeric lexemes where Kotlin displays or transmits them. All nullable DTO defaults are nil; their synthesized Codable behavior is appropriate, with explicit object validation on JsonObject-typed fields and ordered wire encoders for requests.

Questions — Kotlin behavior deliberately retained:

- Percentage `1` means **1%** before a confirmed final page, but means finished on the final page. Active progress uses the supplied `pageCount`, not the DTO's `pages` field.
- A completed history timestamp wins over active progress with an equal, missing or invalid timestamp. Progress-less comic entries explicitly reset unread state.
- EPUB and PDF media do not map to Stump catalog entries; EPUB-shaped locator fields still produce only the existing page-progress interpretation.
- Nonblank GraphQL messages are required for an error to count: an auth extension code with no message is ignored. HTTP error text recognizes `unauthorized`; broader auth phrases apply only to GraphQL.
- Thumbnail URL mapping concatenates leading-slash and protocol-relative strings with the normalized base as Kotlin does. Credential-bearing `downloadUrl` separately enforces same-origin resolution.

These are observations, not proposals to change Android. No live server/device integration or independent review was performed in this coder session.

## 5. Commands and results

Read `AGENTS.md`, `../IOS_PORT_PLAN.md`, `../ARCHITECTURE_RULES.md`, the three Kotlin sources, both tests, fixture writer, and relevant CoreModel/CoreNetwork/Kavita/Grimmory implementation and test helpers. Used Python for mechanical declaration/adaptor scaffolding and `xcrun swift-format format -i` only on newly created Swift files.

Initial `scripts/kit-test.sh --filter DataStumpTests` could not fetch the existing GRDB dependency because the configured local proxy at port 1082 was unavailable. Reused the existing GRDB 7.12.1 checkout, repository cache and matching SwiftPM workspace state from the previous lane-A worktree in this worktree's ignored `.build/`. No download, dependency-version change or machine configuration change was required. Final tests ran with the unmodified script and no extra flags.

Focused command:

```text
scripts/kit-test.sh --filter DataStumpTests
✔ Test run with 32 tests in 5 suites passed after 0.357 seconds.
```

Full command: `scripts/kit-test.sh` — exit 0. Its per-target final result lines:

```text
✔ Test run with 5 tests in 1 suite passed after 0.008 seconds.
✔ Test run with 32 tests in 5 suites passed after 0.319 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.265 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.194 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.026 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.097 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.374 seconds.
```

Literal last lines:

```text
✔ Test "file opener uses WAL and migrates once across reopen" passed after 0.059 seconds.
✔ Suite MapperAndOpenTests passed after 0.059 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.363 seconds.
✔ Suite SQLiteParityTests passed after 0.374 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.374 seconds.
```

Logs: `YabaiKit/.build/stump-validation/target-test.log` and `full-test.log` (ignored build artifacts). `git diff --check` passes with no output. Production source scan found no `try!`, `fatalError`, precondition traps, `@unchecked Sendable` or detached tasks.

## 6. Suggested IOS_PORT_PLAN.md update

The reviewer should record slice 6 implementation complete: all three Stump files ported, 12 Kotlin tests ported, 610 fixture cases passing, 32 DataStump tests and the full kit script passing. Add this report as the coder handoff; record the independent review outcome separately before marking the reviewed slice done. Lane A's next queued module is slice 7, `DataRepository`, whose prerequisites are 4 and 6. No architecture decision, shared helper visibility change, design-system edit or new dependency was needed.

## Fix round 1 (Claude, directly; the review's one finding)

The review (`reviews/data-stump.md`) found one P3: a non-2xx response with a blank body falls back to Ktor's
`status.description`, and the Swift table lacked 300–308, so an empty 307 or 304 gave "Unknown Status Code". Claude
read the full list from Ktor 3.0.3's `HttpStatusCode` (the cached `ktor-http-jvm-3.0.3.jar`, `javap`) and added the
3xx entries and 425 "Too Early", also missing. 1xx and 2xx cannot reach the table.

- `YabaiKit/Sources/DataStump/StumpApi.swift`: `stumpStatusDescription` completed.
- `YabaiKit/Tests/DataStumpTests/StumpTransportRegressionTests.swift`: `blankErrorBodyUsesKtorStatusDescription`
  (307, 304, 425, 503).

```text
✔ Test blankErrorBodyUsesKtorStatusDescription(status:description:) with 4 test cases passed after 0.024 seconds.
✔ Test run with 33 tests in 5 suites passed after 0.329 seconds.
```

Not changed, recorded in the plan: the same table in `DataKavita` (`KavitaApi.swift`) and `DataGrimmory`
(`GrimmoryApi.swift`) has the same gap; the three copies should become one helper in `CoreNetwork`.
