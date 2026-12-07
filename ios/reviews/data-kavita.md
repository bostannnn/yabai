# DataKavita — independent review, slice 3

2026-12-08. **Two P2 findings; fix round needed.** The 80 ordinary Kotlin tests are faithfully represented, and all 372 Kotlin fixture cases are compared. The final unmodified DataKavita suite passes (96 tests). Passing tests do not cover the two transport failures below.

Reviewed against `AGENTS.md`, `../IOS_PORT_PLAN.md` (including the tolerance decision and both accepted CoreNetwork deviations), `../ARCHITECTURE_RULES.md`, and `reviews/data-kavita-swift.md`. I did not write the implementation. No exotic-input discrepancies were sought.

Paths below are relative to `ios/`. Kotlin outcomes for the new probes are derived from the cited production code; Kotlin was not executed in this review. Both Swift outcomes were executed through temporary tests in `YabaiKit/Tests/DataKavitaTests/ReviewScratchTests.swift`, using `scripts/kit-test.sh --filter DataKavitaTests`. That scratch file was deleted afterward.

## Findings, most severe first

### 1. P2 — A failed 401 download body hides the unauthorized error

**Swift:** `YabaiKit/Sources/DataKavita/KavitaApi.swift:495–500`, especially the body iteration at line 499.

**Kotlin:** `../data/kavita/src/main/kotlin/com/example/unifiedreader/data/kavita/KavitaApi.kt:690–692` and `:709–718`.

**Input:** `downloadChapter(accessToken: "expired", chapterId: "42", apiKey: nil, ...)` receives HTTP 401 headers, a partial JSON body, then a connection failure. This can occur when a server or proxy closes an error response prematurely.

- **Kotlin:** the streaming `execute` block calls `throwIfKavitaError` before reading the body. Its first branch immediately throws `KavitaUnauthorizedException("Kavita access token was rejected.")` for 401; no body is needed.
- **Swift, observed:** `URLError(.networkConnectionLost)` (`NSURLErrorDomain`, code `-1005`), with `error is KavitaUnauthorizedException == false`. The existing destination remained unchanged.

Swift receives the status through `bytes(for:)`, but reads the entire error body before classifying it. A body-read error therefore bypasses the 401 branch. The caller sees a retryable connectivity problem instead of the authorization failure needed for session renewal. A stalled body similarly delays recognition of an already-known 401.

**Verification:** ran `unauthorizedDownloadBodyFailureMasksStatus`. Its URLProtocol sent 401 and the prefix `{"message":`, then failed with `.networkConnectionLost` after 200 ms. The observed-error assertions passed in 0.237 seconds. Kotlin's immediate rejection was checked by reading the two branches cited above.

**Fix:** classify 401 as soon as the download response headers arrive. Read error bodies only for statuses whose diagnostic message needs them. Retain the current protection of the destination file.

### 2. P2 — Reader requests lose Kotlin's overall request deadlines

**Swift:** `YabaiKit/Sources/DataKavita/KavitaApi.swift:393–396`, `:466–478`, `:492–495`, and `:537–539`.

**Kotlin:** `../data/kavita/src/main/kotlin/com/example/unifiedreader/data/kavita/KavitaApi.kt:428–430`, `:604–606`, `:631–633`, and `:677–679`. The shared Kotlin client installs `HttpTimeout` in `../core/network/src/main/kotlin/com/example/unifiedreader/core/network/NetworkModule.kt:18`.

**Input:** chapter-info responds successfully but streams its JSON body over more than 30 seconds, delivering data regularly so there is no 30-second idle gap.

- **Kotlin contract:** the explicit `requestTimeoutMillis = 30_000` ends the overall call with `HttpRequestTimeoutException`; the separately configured socket timeout also limits inactivity. Images/thumbnails have corresponding 45-second limits, and chapter downloads 120-second limits.
- **Swift, observed:** returns an empty `KavitaChapterInfoDto` successfully after **34.138 seconds**. The outgoing request's interval was 30 seconds; the session's resource interval remained **604800 seconds**.

The transport assigns only `URLRequest.timeoutInterval`, which limits inactivity; it does not implement Kotlin's overall deadline. A slow response that keeps sending data can run beyond the intended reader limit and postpone failure handling. The 45/120-second paths use the same mapping; those longer elapsed-time cases were inspected, not separately timed.

**Verification:** ran `metadataRequestHasNoThirtySecondOverallDeadline`. A URLProtocol delivered HTTP 200, then `{`, whitespace chunks scheduled every five seconds, and `}` scheduled at 32 seconds. It asserted both the 30-second request setting and successful decoding after at least 32 seconds. This is a deterministic transport-stub probe, not a real TCP timing test: the sandbox rejected a loopback listener with `Operation not permitted`. The semantic distinction is independently documented by [Ktor's timeout contract](https://ktor.io/docs/client-timeout.html) and [Apple's URLRequest timeout documentation](https://developer.apple.com/documentation/foundation/urlrequest/timeoutinterval).

**Fix:** enforce a cancellable overall deadline for these operations, including body consumption, while retaining their idle timeout. Cover a continuously arriving slow response in a regression test. The accepted absence of a separate **connect** timeout does not cover this missing **request** deadline; this review does not reopen that accepted deviation.

## Kotlin test accounting

Compared the inputs, assertions, fakes, and error expectations, not only test names. A mechanical name comparison also found an exact match for every ordinary test.

| Kotlin test class | Kotlin cases | Faithful | Weakened | Missing |
|---|---:|---:|---:|---:|
| KavitaApiTest | 9 | 9 | 0 | 0 |
| KavitaCollectionsApiTest | 8 | 8 | 0 | 0 |
| KavitaDtosTest | 28 | 28 | 0 | 0 |
| KavitaJournalSyncSupportTest | 19 | 19 | 0 | 0 |
| KavitaListsApiTest | 5 | 5 | 0 | 0 |
| KavitaSeriesMetadataTest | 3 | 3 | 0 | 0 |
| KavitaSessionRenewalTest | 8 | 8 | 0 | 0 |
| **Ordinary tests** | **80** | **80** | **0** | **0** |

No ordinary Kotlin tests were skipped. The JVM connection exception is represented by the corresponding URL error while retaining the propagation and unchanged-dirty-state assertions.

The five opt-in `IosFixtureWriterTest` methods are represented by five fixture consumers, not duplicated writers. Eleven further implementation tests bring the permanent Swift total to 96. This review added nine temporary tests, then removed all nine.

### Fixture coverage

| Fixture | Function keys | Cases compared |
|---|---:|---:|
| dtos.json | 16 | 107 |
| progress.json | 3 | 85 |
| requests.json | 13 | 29 |
| session.json | 3 | 50 |
| titles.json | 5 | 101 |
| **Total** | **40** | **372** |

`KavitaFixtureTests.swift` supplies handlers for all 40 keys and never supplies an `includeCase` filter. `FixtureSupport.swift:294–328` visits every case and compares the complete actual output with the recorded output. Unknown functions, missing handlers/resources, empty case lists, decoding failures, and mismatches fail the test. Array order is significant; request outputs are compared as strings, including all 29 wire-encoding cases. The temporary inventory test independently checked the counts above. The existing negative harness test also ran. No fixture was edited or regenerated, and the fixture-proven mapping outputs were not independently re-derived.

## Scope and additional checks

All ten main Kotlin files were covered; none was omitted:

| Kotlin file → same-named Swift file | Review coverage |
|---|---|
| KavitaApi | All endpoint methods, paths, query names, authorization/API-key headers, request bodies, response types, 204 branches, status handling, timeout settings, key-state updates and download behavior |
| KavitaCollectionsApi | All five operations, no pagination for collection series, full replacement payloads, ID filtering/deduplication and empty-input short-circuit |
| KavitaListsApi | All ten list/Want-to-read operations plus collection delegation; rename fetch/update sequence; required zero/false fields; entry ordering |
| KavitaDtos | Field/schema correspondence and decoding; fixture dispatch/comparison for mapping and request encoding |
| KavitaSeriesMetadata | Response fields, endpoint and fixture-backed metadata merging |
| KavitaChapterTitleSupport | Fixture-backed title handlers; preserved archive-path quirk |
| KavitaCatalogTitleEnrichment | Traversal order, unresolved-title filtering, deduplication before the limit, missing-ID budget consumption, error propagation and API limit of 50 |
| KavitaSessionRenewal | Refresh/key fallback boundaries, preserved missing credentials, original failure on double rejection, mutex-protected JWT lifetime cache |
| KavitaJournalSyncSupport | Pull/push branches, repository flags, native-rating merge, likely-rating selection, file-private review/history/session/progress converters, partial-history preservation and failure policy |
| KavitaRemoteJournalPusher | Source filtering, empty/gated short-circuit and delegation of caller-owned work |

Additional executed checks beyond the permanent tests:

- 401 and 503 responses across **38 API operation calls per status**, including the three distinct authentication messages, shared access-token message, deduplicated problem details, collections through the lists interface, and downloads. Rename-list failure in this sweep occurred at its initial GET; its update POST was checked against Kotlin and by the existing success test.
- **40 concurrent series calls** with distinct keys: each result used its own call's key. Failed refresh preserved the remembered key; a subsequent successful login without a key cleared it. Actor isolation protects mutable API-key access; this is not a proof of every possible response ordering.
- Empty objects, unknown nested keys, and all-explicit-null objects for **28 all-optional DTO types**, including all response DTOs. Their fields match Kotlin; the response DTOs in this checkout have nullable null defaults, with no non-null default or `@SerialName` requiring a custom decoder. The accepted CoreNetwork numeric-decoding difference was not treated as a finding.
- Private history conversion: session-level date/duration/page-count fallback, event-versus-session fallback differences, reversed dates, zero duration overriding the session duration, missing dates, and deduplicated rating lookups.
- Private review conversion: CRLF text with/without markers, last-of-multiple markers, malformed metadata, quoted marker ratings, clamping, zero ratings and quarter-star rounding.

The original tests additionally exercise ordered dirty pushes, partial cache preservation, renewal fallback, cancellation/unauthorized propagation, same-origin credential rejection, supplemental-request limits and streamed destination truncation. No additional divergence was demonstrated in these areas.

`git diff HEAD -- YabaiKit/Sources` shows only twelve helper visibility changes in `CoreModel.swift` among tracked sources; their implementations are unchanged. CoreNetwork is unchanged. The new DataKavita directory was already untracked when review began, so its files were read directly as well. No production forbidden-pattern violation was found.

## What was not checked

- No live Kavita deployment, iOS device, simulator, real network redirects, or TLS/proxy behavior.
- No real TCP timeout test: loopback binding is blocked in this sandbox. The timeout finding combines the executed stub result, implementation inspection, and the documented timeout contracts.
- No new Kotlin execution or fixture generation; Kotlin results for the new probes are explicitly source-derived above.
- No exhaustive concurrency scheduling or elapsed-time runs for the 45/120-second paths.
- No new review of fixture-proven pure mappings, CoreModel internals, or the already accepted CoreNetwork connect-timeout and numeric-decoding deviations.

## Files changed

Created only `ios/reviews/data-kavita.md` as the lasting review change. The temporary Swift test file was deleted. Hash comparison of 70 pre-existing source/test/fixture/package/coder-report files found **zero changed files and zero added files** in that set after scratch cleanup. The implementation, fixtures, coder's report, Android tree and port plan were not changed.

## Commands and final output

Read-only inspection used `cat`, `sed`, `nl`, scoped Python inventories, `git status --short`, and `git diff HEAD -- YabaiKit/Sources`. `rg` was attempted but is unavailable. `git diff --check` exited 0 with no output.

`scripts/kit-test.sh --filter DataKavitaTests` with the final nine scratch tests: exit 0. Tests assert the observed mismatches for the two findings, so this pass does not mean those behaviors match Kotlin.

```text
✔ Test unauthorizedDownloadBodyFailureMasksStatus() passed after 0.237 seconds.
REVIEW deadline probe: successful empty DTO after 34.138038791 seconds; request interval 30s; resource interval 604800.0s
✔ Test metadataRequestHasNoThirtySecondOverallDeadline() passed after 34.148 seconds.
✔ Suite ReviewScratchTests passed after 34.148 seconds.
✔ Test run with 105 tests in 10 suites passed after 34.149 seconds.
```

After deleting the scratch file, `scripts/kit-test.sh --filter DataKavitaTests`: **exit 0**. Final lines:

```text
✔ Test "series detail caps supplemental chapter info requests for unresolved titles" passed after 0.020 seconds.
✔ Suite KavitaApiTest passed after 0.020 seconds.
✔ Test progress() passed after 0.039 seconds.
✔ Test dtos() passed after 0.061 seconds.
✔ Suite KavitaFixtureTests passed after 0.061 seconds.
✔ Test run with 96 tests in 9 suites passed after 0.061 seconds.
```

## Suggested IOS_PORT_PLAN.md update

Record slice 3 as independently reviewed, **awaiting a fix round for two transport findings**: immediate 401 classification in streamed chapter downloads, and preservation of reader overall request deadlines. Record 80/80 faithful ordinary tests, five consumers covering 372 fixture cases, eleven permanent additional tests, and a green 96-test DataKavita run after review cleanup. Keep the two existing CoreNetwork accepted deviations unchanged. Do not mark slice 3 accepted or phone verification complete yet. This review did not edit the plan.
