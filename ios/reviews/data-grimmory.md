# DataGrimmory — independent review, slice 5

Reviewed 2026-12-08 against the supplied Kotlin `data:grimmory` module. Reviewer did not write the implementation. Read all of `ios/AGENTS.md`, the plan's Decisions (including Tolerance and the three accepted network/JSON decisions), architecture rules, and `reviews/data-grimmory-swift.md`.

## Findings

**No reproducible findings within the agreed tolerance.** No production changes requested by this review. The final targeted run passes all 96 tests.

This conclusion combines source comparison, the supplied Kotlin oracle fixtures, the existing transport/concurrency tests, and eight temporary reviewer tests. It is not a claim of live-server or device validation.

## Kotlin test preservation

Compared the original test inputs and assertions, including helpers, rather than relying only on matching names. A mechanical name/count audit also found no missing tests.

| Kotlin / Swift test file stem | Kotlin tests | Faithful ports | Weakened | Missing/skipped |
|---|---:|---:|---:|---:|
| GrimmoryDtosTest | 28 | 28 | 0 | 0 |
| GrimmoryMagicShelfRulesTest | 9 | 9 | 0 | 0 |
| GrimmoryJournalSyncSupportTest | 21 | 21 | 0 | 0 |
| GrimmoryCatalogMetadataEnrichmentTest | 1 | 1 | 0 | 0 |
| GrimmoryShelvesApiTest | 6 | 6 | 0 | 0 |
| GrimmoryMagicShelvesApiTest | 8 | 8 | 0 | 0 |
| **Total, excluding the fixture writer** | **73** | **73** | **0** | **0** |

The journal tests sort recorded concurrent request IDs before comparison. This removes dependence on Kotlin's test scheduler launch order, while preserving membership and multiplicity. Returned journal data remains order-sensitive; the additional concurrency test independently checks ordered results, four simultaneous requests, and increasing progress reports. The connection-failure test uses `URLError.cannotConnectToHost` in place of `ConnectException` and retains the propagation/no-FAILED-write assertion.

The permanent Swift total is **73 ports + 5 fixture consumers + 18 added tests = 96**. No permanent test was added or changed by the reviewer.

## Fixture verification

| File | Function keys | Cases |
|---|---:|---:|
| dtos.json | 9 | 174 |
| progress.json | 5 | 136 |
| rules.json | 2 | 268 |
| journal.json | 3 | 57 |
| requests.json | 12 | 38 |
| **Total** | **31** | **673** |

The fixture file keys and the handlers in `GrimmoryFixtureTests.swift` match exactly: 31 keys, no missing or extra handlers. Each handler invokes the relevant Swift implementation; the output adapters preserve the compared model fields. `FixtureSupport.swift:294–337` checks missing/unknown keys, empty case lists and duplicate names, visits every case, and compares actual and expected at line 333. None of the five consumers supplies an `includeCase` filter. Arrays retain order; strings use literal UTF-16 equality; encoded request JSON is compared as a string.

**Executed:** a temporary traversal probe counted all 673 calls through the existing runner. A separate probe supplied one deliberately wrong result for each of the 31 function keys; all 31 were detected by the runner's actual comparison. These deliberate failures were wrapped in Swift Testing `withKnownIssue`, so the scratch run reports exactly 31 known issues. They are harness-validation results, not implementation findings. The normal five consumers also passed against the actual Swift implementation.

The writer's `null`/`JsonNull` ambiguity is accurately described in the coder report. The request consumer restores explicit null for the writer's named `clear-finished` input; it does not select behavior using the expected output. The original explicit-null serialization test and HTTP progress-body test also pass. Fixtures were neither edited nor regenerated.

## Scope and evidence

All eleven production Kotlin files have same-name Swift counterparts. None was omitted from review coverage. Pure mapping behavior already proved by fixtures was not independently re-derived.

| Kotlin file | Review coverage |
|---|---|
| GrimmoryApi.kt | Compared every endpoint's method, path, queries, token placement, body, status branch and decoding route; protocol defaults; session paging and fingerprint; content/cover downloads. Executed existing API/streaming tests and reviewer probes. |
| GrimmoryShelvesApi.kt | Compared every endpoint, request omission/default rules, ID filtering, create failure and rename fallback; existing tests and additional successful-create/default-path probe. |
| GrimmoryMagicShelvesApi.kt | Compared every endpoint, always-written `isPublic`, nullable IDs, missing-ID failure, and `filterJson` string/tree handling; existing tests and reviewer DTO/API probes. |
| GrimmoryDtos.kt | Compared DTO fields, defaults, requiredness, aliases and decoding implementations; checked fixture handlers/adapters and ran defaults/aliases/tree probes. Mapping results use the supplied fixtures. |
| GrimmoryJournalSyncSupport.kt | Compared pull/push branches, repository flags, error propagation, reserved-review lookup/merge, concurrency, and file-private conversions. Executed original/additional tests and reviewer conversion probes. |
| GrimmoryCatalogMetadataEnrichment.kt | Compared candidate filter, 256-candidate bound, item-only replacement and error handling. Executed limit/auth/cancellation tests and a network-failure-then-success probe. |
| GrimmoryRemoteJournalPusher.kt | Compared source filtering, no-op branches, forwarded flags/repository and returned failures; ran the existing pusher probe. |
| GrimmoryJournalPullScope.kt | Checked its integration with pull/replacement behavior and all three journal fixture handlers. |
| GrimmoryProgressMappers.kt | Checked fixture dispatch/request encoding and API integration; executed the EPUB protocol-default forwarding probe. |
| GrimmoryProgressParsing.kt | Checked fixture dispatch and output adapters; executed existing progress tests. |
| GrimmoryMagicShelfRules.kt | Checked both fixture handlers and original test preservation; executed all rule cases. |

Specific observations:

- `getAllBookEntries` is **unpaged in Kotlin** (`GrimmoryApi.kt:325`) and Swift (`GrimmoryApi.swift:433`): one GET with `withDescription=true` and `stripForListView=true`. Pagination was not dropped. Reading sessions preserve array/page responses, page-size bounds, last/total-page precedence, 10-page fallback, 1,000-page cap, and the nine-field repeating-page fingerprint. Reviewer probes verified that changing a snake-case timestamp changes the fingerprint, while changing only progress does not.
- Authenticated transport checks 401 before consuming bytes (`GrimmoryApi.swift:642–662`). The existing failing-body tests passed for content, cover, libraries, shelves and magic shelves. Login/refresh intentionally read error messages and throw the general error on 401. Message/detail/error priority, blank-body fallback and preservation of nonblank raw messages passed reviewer probes.
- Login/refresh parse an object tree with strict JSON syntax. Other typed responses go through `grimmoryDecode` and `LenientJson`; unknown keys are ignored. Reviewer probes covered missing nullable fields, required fields, omitted/default `isPublic`, explicit null rejection for non-null `isPublic`, snake-case aliases, and null/string/boolean/number/object `filterJson` values. Object order and numeric lexemes survive the API decoding route.
- Content writes through the bounded CoreNetwork streaming writer; cover retrieval returns bytes, matching Kotlin's `ByteArray` API. Existing tests verified destination replacement, unchanged destination on HTTP errors, same-origin cover selection, query token placement and stream cancellation.
- The three clients have immutable stored state. Journal history uses caller-owned structured children, bounded to four, with ordered aggregation and serialized progress reporting. No detached tasks or unchecked Sendable declarations were found in production DataGrimmory.
- Journal probes exercised reversed session times, seconds-to-milliseconds fallback, zero-duration/missing-date rejection, progress clamping, first-note selection on timestamp ties, omission of blank reviews, rating clamping, and upload timestamps with milliseconds, duration labels, page locations and progress deltas. Enrichment continues after an unreachable detail request, enriches a later item and preserves the catalog rating/date; auth and cancellation still propagate.

`git diff HEAD -- YabaiKit/Sources` returned no tracked-source changes, including CoreModel/CoreNetwork. DataGrimmory is an untracked addition in this worktree and was inspected directly. No shared helper change needed review.

## Limits, deviations and questions

- No fresh Kotlin/Gradle execution or fixture regeneration. Kotlin expected behavior comes from the current source, its tests and the supplied Kotlin-generated fixtures.
- No live Grimmory server, real network redirects/TLS/connect timing, simulator, device, memory profiling or Thread Sanitizer run. Network checks use URLProtocol stubs; concurrency checks exercise the structured-task behavior.
- No independent exhaustive re-proof of fixture-covered pure mappings or exotic Unicode/date cases. This follows the requested focus and plan tolerance.
- Accepted deviations remain accepted: no separate URLSession connect timer; no artificial Grimmory overall request deadline because Kotlin sets none; quoted/integral JSON number differences in CoreNetwork. None is a finding.
- No new behavior deviation or unresolved question was identified within this scope.

## Files and commands

Only retained review change: **`ios/reviews/data-grimmory.md`**. The temporary `YabaiKit/Tests/DataGrimmoryTests/ReviewScratchTests.swift` contained eight tests and was deleted. Production, existing tests, fixtures, package configuration, Android, signing and the plan were not changed. No branch, commit or push was made.

Commands executed:

- Source/test reads and comparison, plus Python audits of test names and fixture keys/counts. Final audit: all six Kotlin test files report `missing: []`; `Fixture keys: 31 handlers: 31 missing: [] extra: []`.
- `git diff HEAD -- YabaiKit/Sources` — no output.
- Production forbidden-construct scan (`try!`, `fatalError`, `precondition`, `@unchecked`, `Task.detached`) — no matches.
- `scripts/kit-test.sh --filter DataGrimmoryTests > /tmp/grimmory-review-scratch.log 2>&1` — exit 0. Final scratch output:

```text
━ Test fixtureTraversalAndMismatchDetection() passed after 1.022 seconds with 31 known issues.
━ Suite ReviewScratchTests passed after 1.050 seconds with 31 known issues.
━ Test run with 104 tests in 11 suites passed after 1.050 seconds with 31 known issues.
```

- After deleting the scratch file, `scripts/kit-test.sh --filter DataGrimmoryTests > /tmp/grimmory-review-final.log 2>&1` — **exit 0**. Final lines:

```text
✔ Test rules() passed after 0.090 seconds.
✔ Suite GrimmoryFixtureTests passed after 0.091 seconds.
✔ Test sessionPaginationStopsOnRepeatedPagesAndHonorsBothBounds() passed after 0.197 seconds.
✔ Suite GrimmoryPlatformTests passed after 0.206 seconds.
✔ Test run with 96 tests in 10 suites passed after 0.206 seconds.
```

- `git diff --check` — exit 0, no output. The full unfiltered kit suite was not rerun by this review; the validation above is the requested DataGrimmory target run.

## Proposed IOS_PORT_PLAN.md update

Record slice 5's independent review as complete with no findings within the agreed tolerance: all eleven Kotlin production files covered, 73 original tests faithfully retained, all 673 fixture cases/31 keys verified, and 96 permanent Swift tests passing. Eight reviewer scratch tests were run and removed; fixture mismatch detection was verified for every key. Keep the existing accepted network/JSON deviations and fixture null/JsonNull caveat. No fix round is requested by this review; lane A may proceed to slice 6 (`DataStump`). This review did not edit the plan.
