# Slice 6 review — DataStump

Reviewed 2026-12-08 against the three `data:stump` Kotlin sources, both ordinary test files, the fixture writer and the supplied 610 cases. Applied the plan's realistic-data tolerance and accepted connect-timeout, request-deadline and JSON-number decisions. One low-priority finding; no other demonstrated parity defects in the reviewed scope. No implementation changes made.

## Findings

### P3 — Blank 3xx responses lose the HTTP status description

- **Swift:** `YabaiKit/Sources/DataStump/StumpApi.swift:305`, `:307–322`. The fallback table contains only 4xx/5xx codes, although the caller rejects every non-2xx response.
- **Kotlin:** `data/stump/src/main/kotlin/com/example/unifiedreader/data/stump/StumpApi.kt:489–498` (repository-root path). For a blank body it throws with `status.description`.
- **Input:** `downloadThumbnail(accessToken: "t", mediaId: "m")`, receiving HTTP `307 Temporary Redirect`, no `Location` header, and an empty body. Also reproduced with an empty HTTP 304 response. An unfollowable redirect from a server/proxy reaches this branch.
- **Kotlin result:** `IllegalStateException("Temporary Redirect")`; for 304, `IllegalStateException("Not Modified")`. These are the standard Ktor status descriptions; see its [status definitions](https://github.com/ktorio/ktor/blob/main/ktor-http/common/src/io/ktor/http/HttpStatusCode.kt).
- **Swift result:** `StumpError("Unknown Status Code")` for both. The operation still fails, but the useful server-status diagnostic is lost.
- **Verification:** ran scratch test `ReviewScratchTransport.non2xxBlankReasonPhrases` through `scripts/kit-test.sh --filter DataStumpTests`; it observed both Swift messages and checked 403/429/503 controls. Kotlin result is established by source inspection, not a new JVM execution. Scratch test deleted.
- **Suggested fix:** complete the status-description fallback for ordinary non-2xx statuses that can reach it, and add a regression case for a blank redirect response.

## Kotlin test accounting

| Kotlin test file | Faithfully ported | Weakened | Missing |
|---|---:|---:|---:|
| `StumpDtosTest.kt` | 8 | 0 | 0 |
| `StumpGraphQlResponseHandlingTest.kt` | 4 | 0 | 0 |
| Total, excluding fixture writer | 12 | 0 | 0 |

Compared the inputs and assertions, including helper-expanded progress inputs, percentage tolerances, timestamps, exception types/messages, facets and the single-entry assertions. Kotlin's `assertSame(data, result.data)` appropriately becomes value equality for Swift's JSON value type; the preserved-data/error checks remain. No ordinary Kotlin tests were skipped.

The existing Swift suite has 12 ports, four fixture consumers and 16 additional tests: **32 tests**. This review temporarily added 15 tests, then deleted all three scratch files. The temporary run passed 47 tests, including 28 deliberately captured failing expectations used to verify mutation detection.

## Fixture audit

| File | Function groups | Cases |
|---|---:|---:|
| `dtos.json` | 7 | 138 |
| `progress.json` | 2 | 123 |
| `graphql.json` | 5 | 115 |
| `requests.json` | 14 | 234 |
| Total | 28 (27 distinct functions) | 610 |

- `FixtureSupport.swift:343–356` visits every function and every case and compares the complete actual output. The scratch audit checked equality between the non-request handler keys and fixture keys. All 14 request dispatch branches ran. Unknown keys throw rather than being skipped.
- `StumpFixtureTests.swift:73–106` also compares the entire captured request list: method, URL, body and all three headers recorded by the writer (`Authorization`, `Content-Type`, `Accept`), including null/missing values. Bodies are compared as literal strings, not parsed JSON; for these valid UTF-8 JSON requests that preserves byte-for-byte distinctions, including whitespace, escaping and key order. The capture helper reads `httpBodyStream` when needed.
- Audited the record adapters against the writer's reflected fields. Full object field counts and values are compared; list order is significant. The numeric comparator normalizes numeric representation; it does not normalize strings containing request bodies or serialized metadata.
- Temporary consumers reused the existing dispatch and adapters and ran all 610 inputs. For every output and captured request, they recursively changed scalar values (numbers by +1), removed/added object fields and appended array elements, verifying each mutation was unequal to the actual result. They also executed one deliberately wrong equality assertion per file/function group under `withKnownIssue`: **all 28 produced the required failure**. These known issues are intentional audit probes, not production findings.
- The ten malformed-JSON fixture cases pass through actual decoding errors. `FixtureSupport.swift:298–340` receives only the thrown error and input; it derives the target type and coding path from `DecodingError`, then finds the token/offset in the input body. It cannot read the case's expected output. A scratch test confirmed that injecting fake `output` and `message` fields into the input does not affect the result, while changing the actual error's type or coding path changes the diagnostic. Cancellation propagates through this adapter. This is diagnostic translation for the tested cases, not a claim that Foundation reproduces every kotlinx.serialization error message.

## Transport, decoding and concurrency checks

**401 ordering needs a distinction.** On `downloadMediaFile`, Swift checks headers before iterating the body or opening the destination (`StumpApi.swift:243–263`), matching Kotlin's `prepareGet { … }.execute { … }` (`StumpApi.kt:449–460`). A scratch response sent 401 headers and then a delayed body failure: Swift threw `StumpUnauthorizedException`, stopped the transport before the failure and retained the existing destination.

Buffered calls do **not** reject 401 before transport reads the body. `send` awaits `data(for:)` before inspecting the status (`StumpApi.swift:293–296`). The scratch 401-with-broken-body response therefore threw `URLError.networkConnectionLost`; a complete 401 response containing invalid JSON correctly threw `StumpUnauthorizedException` before decoding. This is not a demonstrated Kotlin parity defect: Ktor 3.0.3's ordinary request builder calls `HttpStatement.execute()`, which saves the body before returning the response to `throwIfStumpError`. See the pinned [request builder](https://raw.githubusercontent.com/ktorio/ktor/3.0.3/ktor-client/ktor-client-core/common/src/io/ktor/client/request/builders.kt) and [HttpStatement implementation](https://raw.githubusercontent.com/ktorio/ktor/3.0.3/ktor-client/ktor-client-core/common/src/io/ktor/client/statement/HttpStatement.kt). Requiring header-first rejection for buffered calls too would change the Kotlin behavior; it should be a separate decision.

Other checks:

- Only `downloadMediaFile` calls `bytes(for:)`; ordinary calls use `data(for:)`. Confirmed by source inspection, delayed-body tests and the existing large-catalog test. No JSON body is collected through an AsyncBytes byte loop.
- A scratch streamed download wrote 200,000 arbitrary binary bytes exactly and truncated a longer existing destination. A streamed 503 whose body failed propagated the transport error and retained the existing destination. Existing tests also verify complete non-401 error text and successful small binary downloads.
- Existing cancellation tests passed for both buffered calls and active downloads, including transport cancellation and non-retryable classification. No swallowed cancellation or detached production task was found.
- All **21 response DTOs** decoded both `{}` and explicit-null fields plus nested unknown fields to their Kotlin defaults in a scratch test. These Kotlin response DTOs have only nullable defaults; there are no response non-null defaults or `@SerialName` annotations to reproduce. Request DTO required fields were inspected separately.
- A new nested series response exercised two media entries, the `extension` wire field, decimal and string metadata, object/array `JsonElement` values, numeric progress, unknown fields and a partial GraphQL error path. Checked preserved numeric lexemes, object order, mapped values and error details. The object constraints on `data`/`extensions` are explicitly enforced; malformed cases are covered by fixtures.
- Production client state is immutable; request variables, parsers and coders are per-call. Fifty simultaneous requests through one client retained distinct bearer tokens and matching response identities. No new mutable shared state or unchecked Sendable conformance was found in DataStump production code.
- The accepted timeout and integer-JSON deviations were not reported as defects. Stump sets no Kotlin per-request deadline requiring an additional Swift deadline helper.

## Scope and limitations

Covered all three production Kotlin files: `StumpApi.kt`, `StumpDtos.kt`, `StumpGraphQlResponseHandling.kt`; both ordinary test files and all of `IosFixtureWriterTest.kt`; all corresponding DataStump production/test Swift files. No module file was intentionally omitted. Relied on the supplied Kotlin-generated fixture outputs for their established mapping and wire cases instead of re-deriving them.

Did not regenerate fixtures or rerun Gradle/JVM tests, contact a live Stump server, run on an iPhone/simulator, run Thread Sanitizer, measure production memory/performance, or test real socket/TLS/redirect/cache behavior. Transport probes use URLProtocol. The pinned Ktor buffering behavior was inspected in source rather than rerun with a failing Kotlin engine. Accepted exotic-input differences were not hunted. No additional behavior changes are proposed beyond the finding; the buffered-401 distinction above is the only clarification for the brief.

## Files and commands

Only lasting review change: **`ios/reviews/data-stump.md`**. Removed `ReviewScratchFixtures.swift`, `ReviewScratchTransport.swift` and `ReviewScratchDecoding.swift` after running them. Existing coder changes, source files, fixtures and tests were left intact. No Android, plan, design-system, dependency or signing changes; no commit/branch/push.

Ran file inventory and source reads, a fixture count audit, `git diff --check`, and `scripts/kit-test.sh --filter DataStumpTests` before, during and after scratch tests. Logs are `/tmp/stump-review-baseline.log`, `/tmp/stump-review-scratch.log` and `/tmp/stump-review-final.log`.

Final scratch-run line (exit 0):

```text
━ Test run with 47 tests in 8 suites passed after 0.387 seconds with 28 known issues.
```

Final unmodified-suite lines after scratch removal (exit 0):

```text
✔ Test progress() passed after 0.083 seconds.
✔ Test requests() passed after 0.146 seconds.
✔ Suite StumpFixtureTests passed after 0.146 seconds.
✔ Test largeCatalogBodyDecodesEveryEntry() passed after 0.350 seconds.
✔ Suite StumpTransportRegressionTests passed after 0.351 seconds.
✔ Test run with 32 tests in 5 suites passed after 0.351 seconds.
```

`git diff --check`: exit 0, no output.

## Suggested IOS_PORT_PLAN.md update

Record slice 6 independently reviewed: 12/12 Kotlin tests faithfully ported, 610 fixture cases verified with mutation probes, original 32-test suite passing, one P3 status-description finding pending correction or explicit acceptance. Link this report alongside `data-stump-swift.md`. Preserve the existing timeout/JSON decisions. Clarify that header-first 401 rejection applies to the streamed download; buffered Kotlin calls already consume their transport body before the module's status check. Do not mark the finding resolved until the fix or acceptance is recorded. The plan was not edited.
