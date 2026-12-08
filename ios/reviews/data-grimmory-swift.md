# DataGrimmory Swift port — slice 5

Completed 2026-12-08. The full `scripts/kit-test.sh` passed with exit status 0. `DataGrimmoryTests` has 96 tests: all 73 original Kotlin tests, five fixture consumers covering all 673 recorded cases, and 18 added platform tests. Ready for independent review.

## 1. Files created or changed

Changed `YabaiKit/Package.swift`: added the `DataGrimmory` library product, target depending only on `CoreModel` and `CoreNetwork`, and `DataGrimmoryTests` with `resources: [.copy("Fixtures")]`.

Created these files in `YabaiKit/Sources/DataGrimmory/`:

- `GrimmoryApi.swift`
- `GrimmoryCatalogMetadataEnrichment.swift`
- `GrimmoryDtos.swift`
- `GrimmoryJournalPullScope.swift`
- `GrimmoryJournalSyncSupport.swift`
- `GrimmoryMagicShelfRules.swift`
- `GrimmoryMagicShelvesApi.swift`
- `GrimmoryProgressMappers.swift`
- `GrimmoryProgressParsing.swift`
- `GrimmoryRemoteJournalPusher.swift`
- `GrimmoryShelvesApi.swift`

Created these files in `YabaiKit/Tests/DataGrimmoryTests/`:

- Six original-test counterparts: `GrimmoryDtosTest.swift`, `GrimmoryMagicShelfRulesTest.swift`, `GrimmoryJournalSyncSupportTest.swift`, `GrimmoryCatalogMetadataEnrichmentTest.swift`, `GrimmoryShelvesApiTest.swift`, `GrimmoryMagicShelvesApiTest.swift`.
- `GrimmoryFixtureTests.swift`: one test per generated JSON file.
- Added checks: `GrimmoryPlatformTests.swift`, `GrimmoryTransportRegressionTests.swift`, `GrimmoryJournalPlatformTests.swift`.
- Helpers: `FixtureSupport.swift`, `FixtureModelAdapters.swift`, `FixtureGrimmoryAdapters.swift`, `HTTPTestSupport.swift`, `TestSupport.swift`. Relevant Kavita test helper code was copied into this test target; the original target was not changed.

Created this report, `reviews/data-grimmory-swift.md`.

No existing CoreModel or CoreNetwork declarations needed to become public. Neither target nor its tests was changed. No DataKavita files, fixtures, Android files, external Markdown, signing configuration, dependencies, branches, or commits were changed. The untracked Kotlin fixture writer and fixture directory were already present at the start; the writer and JSON fixtures were only read.

## 2. Kotlin files covered

Every production `.kt` file in the specified Grimmory directory has a same-name Swift counterpart: the eleven files listed above. The brief says twelve production files; the actual supplied directory contains eleven. None of those eleven was omitted.

Coverage includes authentication and refresh, all catalog/note/rating/session endpoints, progress upload and restoration, content and cover retrieval, plain and magic shelves, both rule-conversion directions, catalog enrichment, journal pull scope, journal pull/push, and the remote pusher.

The three HTTP clients have immutable stored state and use the injected URLSession. Journal history runs in caller-owned structured tasks, with four requests in flight, ordered results, and serialized progress reporting. Stateful test clients and repositories are actors; URLProtocol test registries use Mutex. Production has no unchecked Sendable or detached tasks.

Reused CoreModel's UTF-16 keys/equality, root case mapping, trimming, integer parser, ordered collections, domain and journal types, server dates, format resolution and finished-progress event helper. Reused CoreNetwork's LenientJson coders, retryability classification and bounded streaming file writer. There is no DataKavita dependency.

## 3. Tests and fixtures

| Kotlin test file | Kotlin tests | Swift ports | Skipped |
|---|---:|---:|---:|
| GrimmoryDtosTest | 28 | 28 | 0 |
| GrimmoryMagicShelfRulesTest | 9 | 9 | 0 |
| GrimmoryJournalSyncSupportTest | 21 | 21 | 0 |
| GrimmoryCatalogMetadataEnrichmentTest | 1 | 1 | 0 |
| GrimmoryShelvesApiTest | 6 | 6 | 0 |
| GrimmoryMagicShelvesApiTest | 8 | 8 | 0 |
| **Total original tests** | **73** | **73** | **0** |

All original names are retained as Swift function names or Swift Testing display names. Kotlin MockEngine tests use a URLProtocol-backed session and retain their response cases and assertions; additional request assertions check methods, bearer headers, paths and exact request bodies.

Kotlin's coroutine test scheduler makes concurrent history calls appear in launch order. Swift tests sort the recorded request-ID list before comparing those concurrent calls; they still check every requested ID and count. Output entry/event/session ordering is not sorted. A separate added test forces out-of-order completion and proves input-order results, a maximum concurrency of four, and monotonically increasing progress reports.

The five `IosFixtureWriterTest` methods are represented by five Swift consumers, not by regenerating fixtures:

| Fixture | Function keys | Cases |
|---|---:|---:|
| dtos.json | 9 | 174 |
| progress.json | 5 | 136 |
| rules.json | 2 | 268 |
| journal.json | 3 | 57 |
| requests.json | 12 | 38 |
| **Total** | **31** | **673** |

Every case executes the Swift implementation and compares the recorded result, including expected exception categories. Unknown function keys fail; a separate test checks that rejection. String comparisons in fixture results are UTF-16 literal comparisons. Request JSON and `filterJson` strings are compared byte for byte.

Fixture writer limitation: reflection writes both Kotlin `null` and `JsonNull` as JSON null. Thus the `minimal` and `clear-finished` request cases have identical DTO input fields. The consumer uses the writer's case name `clear-finished` to restore the explicit JsonNull input. It never consults expected output to select behavior. The fixtures were not edited.

Added 18 tests:

- Ten platform tests: strict login/refresh parsing and headers; catalog query flags and paths; rating fallback and explicit finished reset; note/export/session requests; array/page pagination, repeat detection and 10/1,000-page limits; streamed content and cover-origin/token behavior; shelf fallbacks and ordered JSON numeric lexemes; UTF-16 identity and final-sigma case mapping; Kotlin floating-number presentation; unknown fixture key rejection.
- Three transport tests: 401 rejection before a failing body (five call variants); non-401 error-body message handling without touching the destination; cancellation stopping an unfinished stream.
- Five journal tests: four-way concurrency with ordered results and progress reports; cancellation/auth abort before cache replacement; enrichment preserving catalog state and propagating auth/cancellation; review deletion and session failure/retry sync states; remote pusher source filtering and flag forwarding.

Final total: **96 DataGrimmory tests, none skipped**. The full package reports 391 tests across its targets, with three existing skips elsewhere (two Kotlin source-scanner tests and one opt-in 256 MiB benchmark); 388 execute.

## 4. Behavior, deviations and questions

No deliberate product-behavior change was introduced. Errors become Swift errors, preserving the distinct `GrimmoryUnauthorizedException`. Defaulted protocol overloads forward to their requirements; required behavior is not replaced by empty implementations.

Authenticated requests inspect status before consuming body bytes. Login/refresh retain their separate behavior: a failed login, including 401, reads the server message and throws a general GrimmoryError. Their success bodies use strict JSON-tree parsing; typed responses use the LenientJson decoder. Typed String fields reject booleans, while login-tree primitive extraction accepts their textual content, as the fixtures require.

DTO wire encoding follows Kotlin declaration order, omits null/default properties, keeps magic-shelf `isPublic: false`, and preserves explicit `dateFinished: null`. Scalars use LenientJson; ordered object/array assembly supplies the ordering JSONEncoder cannot promise. Server JSON trees preserve key order and number lexemes. Float serialization keeps Kotlin's decimal-point and scientific-notation presentation. Progress percentages retain the Kotlin Float-versus-Double arithmetic distinction.

`downloadBookContent` streams to the destination with CoreNetwork's 8 KiB writer. The actual Kotlin `downloadBookCover` signature returns ByteArray, with no destination parameter; Swift returns Data, consuming response bytes after status validation. It does not invent a destination API.

Accepted plan decisions remain in effect:

- No separate URLSession connect timeout; the injected client's socket timeout is retained. A stalled connect may wait that timeout.
- Grimmory sets no Ktor per-request requestTimeoutMillis, so no artificial overall deadline was added and the Kavita-only helper was not moved.
- The documented JSONDecoder quoted/integral-number deviation remains; CoreNetwork was not changed.

### Questions — Kotlin quirks preserved

- A login JSON object with explicit null access/refresh tokens maps them to the literal string `"null"`; numeric and boolean token primitives also become strings. The typed login DTO behaves differently. Fixture cases pin this behavior.
- Enrichment recognizes `complete` but not `done`; journal finished-status detection recognizes `done` but not `complete`. These sets remain separate.
- When the rating endpoint returns an empty list, the fallback response retains the caller's original rating even though the submitted rating was clamped to 1...10.
- A published-date `in_between` rule reads only the endpoint years, even for mid-year dates; writing it back uses the complete year boundaries.
- A finished book being read again keeps its current place when available, but a retained finish date still wins when there is no place. Journal finished-event fallback also treats a non-null finish-date field as activity even if the date is invalid. No cleanup was added.

Not checked: a live Grimmory server, simulator/device behavior, or a fresh Kotlin run. Kotlin results come from the supplied generated fixtures and the supplied test cases. Independent review remains a separate step.

## 5. Commands and final output

Read `AGENTS.md`, the plan (including all Decisions), architecture rules, all eleven Kotlin production files, all six original test files and the fixture writer. Inspected shared Swift helpers and the Kavita client/test patterns. Used temporary Python scripts for mechanical declaration/test scaffolding and then implemented and checked the behavior in Swift. Temporary tools/logs are under `/tmp`; none modifies Android or fixtures.

Validation commands:

- `scripts/kit-test.sh --filter DataGrimmoryTests` during implementation. Initial compilation issues and the typed-string fixture mismatch were corrected. The last targeted run before the final two added tests passed 94 tests.
- `xcrun swift-format format --in-place YabaiKit/Sources/DataGrimmory/*.swift YabaiKit/Tests/DataGrimmoryTests/*.swift YabaiKit/Package.swift`
- `scripts/kit-test.sh > /tmp/grimmory-full.log 2>&1` — **exit 0**. Target summaries:

```text
Build complete! (4,48 secs)
✔ Test run with 5 tests in 1 suite passed after 0.008 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.292 seconds.
✔ Test run with 96 tests in 10 suites passed after 0.200 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.031 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.079 seconds.
```

The actual last lines of the full run:

```text
✔ Test kotlinFixtures() passed after 2.541 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 2.542 seconds.
✔ Test kotlinFixtures() passed after 3.078 seconds.
✔ Suite JournalModelsFixtureTest passed after 3.078 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.079 seconds.
```

- `git diff --check` — exit 0, no output.
- Original Kotlin-to-Swift test-name audit — all six test files reported `names missing: []`.
- Production scan for `try!`, `fatalError`, `precondition`, `@unchecked`, and `Task.detached` — no matches.

## 6. Proposed IOS_PORT_PLAN.md update

The reviewer should record that slice 5's coder implementation covers all eleven supplied `data:grimmory` files in `DataGrimmory`, depending only on CoreModel/CoreNetwork. All 73 Kotlin tests and 673 Kotlin fixture cases pass; the target has 96 tests including 18 additional transport/concurrency/platform checks. The full kit run passes: 5 + 100 + 96 + 41 + 149, with the three prior skips.

Record the fixture null/JsonNull ambiguity and preserved Kotlin quirks above. Mark the implementation ready for the slice's independent review; do not describe this coder report as that review. After review and any authorized fix round, lane A's next slice is 6 (`DataStump`). No new dependency or timeout decision is required. This session did not edit the plan or parity files.

## Fix round 1

Completed 2026-12-08. Fixed only the orchestrator's buffered-transport finding. The full `scripts/kit-test.sh` passed with exit status 0.

Files changed:

- `YabaiKit/Sources/DataGrimmory/GrimmoryApi.swift`: `GrimmoryTransport.send` now uses `session.data(for:)`. JSON calls, login/refresh and cover downloads buffer the response without the per-byte AsyncBytes append loop. After buffering, authenticated 401 responses still throw `GrimmoryUnauthorizedException`; other non-2xx responses retain `GrimmoryError` with the body-derived message. Login/refresh keep `authenticated: false` and their own parsing. Caller cancellation propagates, with an explicit cancellation check before status handling.
- `YabaiKit/Tests/DataGrimmoryTests/GrimmoryTransportRegressionTests.swift`: restricted the failing-body 401 test to streamed content downloads; added ordinary-body 401 coverage for libraries, cover, shelves and magic shelves; added a catalog response over 3 MB with 2,000 entries and an exact decoded-count assertion; added cancellation coverage for an unfinished buffered request. The existing streamed error-message and cancellation assertions are unchanged.
- `reviews/data-grimmory-swift.md`: appended this section.

`downloadBookContent` and the streamed transport are unchanged, including the 401 check before body consumption and the small error-body read. This supersedes the earlier report's statements that all authenticated calls inspect status before reading bytes and that cover downloads consume streamed bytes after status validation. The buffered behavior now matches ordinary Ktor requests.

Kotlin coverage for this fix: compared `GrimmoryApi.kt` login/refresh, library/catalog requests and content/cover downloads. The shared transport change also serves `GrimmoryShelvesApi.kt` and `GrimmoryMagicShelvesApi.kt`; their buffered 401 behavior is tested. No other Kotlin behavior was in scope. All **73 original Kotlin test ports remain unchanged, none skipped**; all 673 fixture cases remain unchanged. DataGrimmory now has **99 tests** (73 original ports, five fixture consumers, 21 added tests). The full package reports 394 tests with the same three pre-existing skips elsewhere. No new deviation or question was introduced. No fresh Kotlin run, live-server test or performance benchmark was performed; the removed per-byte loop and large-response regression test verify the requested implementation and completeness, without asserting a timing threshold.

Validation commands:

- `scripts/kit-test.sh > YabaiKit/.build/fix-round-1/full-test.log 2>&1` — **exit 0**. Target summaries:

```text
Build complete! (5,98 secs)
✔ Test run with 5 tests in 1 suite passed after 0.008 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.240 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.232 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.032 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.217 seconds.
```

Last lines of the full run:

```text
✔ Test kotlinFixtures() passed after 2.659 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 2.660 seconds.
✔ Test kotlinFixtures() passed after 3.216 seconds.
✔ Suite JournalModelsFixtureTest passed after 3.217 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.217 seconds.
```

- Compared both changed Swift files with their pre-fix copies: only the transport replacement and the regression-test changes above.
- `git diff --check` — exit 0, no output.

Proposed `../IOS_PORT_PLAN.md` update: record the orchestrator's slice 5 buffered-response finding as fixed, with 99 DataGrimmory tests and the full kit suite passing. The original independent review remains unchanged; no plan edit was made. Fixtures, CoreModel, CoreNetwork, other test files, Package.swift and files outside `ios/` were not changed by this fix round. No formatter was run.
