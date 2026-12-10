# Slice 20 review — FeatureJournal

Changes required. Two runtime parity defects and one test-porting defect are demonstrated below. Reviewed the uncommitted implementation independently, using the supplied mapping decisions as requirements. No production code or existing tests were changed.

## Findings

### P1 — An upstream failure leaves combine running indefinitely with stale data

- **Swift:** `YabaiKit/Sources/FeatureJournal/JournalStore.swift:310–324`, specifically `upstream.waitForAll()` at line 319.
- **Kotlin:** `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalStore.kt:33–37`, `44–58`, `60–69`: coroutine `combine` propagates a collector failure and cancels its sibling collectors.
- **Input:** two observation streams emit `1` and `2`; the first finishes with an error; the second remains open and emits `3`. This represents a failed database/catalog observation while the other observations remain live.
- **Kotlin result:** the combined collection fails, cancelling the other observation. No post-failure combined value is produced.
- **Swift result:** outputs are `[[1, 2], [1, 3]]`; the consumer has neither completed nor received the error, and the second upstream remains subscribed. The stored first value is still used after its source failed.

`ThrowingTaskGroup.waitForAll()` waits for all children before throwing the first error. Database observations normally do not finish, so the catch that finishes `updates` is never reached. This affects both snapshot and write-state observation, including the nested catalog combine. Observe failures as children complete and cancel remaining collectors on the first failure, rather than waiting for every observation to end.

**Evidence: ran.** Scratch test `Review: combine propagates an upstream failure and cancels other streams`, both parallel and serial. After initial delivery, error injection, and a subsequent update, it printed:

```text
REVIEW error: done=false, failure=false, sibling terminated=false, outputs=[[1, 2], [1, 3]]
```

All three Kotlin-expectation assertions failed. Explicit consumer cancellation cleaned up the test. Kotlin's combine behavior was established from the invoked coroutine operation; no Kotlin coroutine harness was run.

### P2 — The autumn DST hour walk changes Java Calendar's bucket allocation

- **Swift:** `YabaiKit/Sources/FeatureJournal/JournalStateComputer.swift:298–303`.
- **Kotlin:** `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalStateComputer.kt:676–697`.
- **Input:** `America/New_York`, one session from `2026-11-01T04:30:00Z` to `2026-11-01T07:30:00Z` (local 00:30 EDT to 02:30 EST), active duration 10,800,000 ms; November month overview.
- **Kotlin result:** hour buckets 00, 01, 02 contain `[5_400_000, 3_600_000, 1_800_000]` ms.
- **Swift result:** those buckets contain `[1_800_000, 7_200_000, 1_800_000]` ms.

Java's `add(HOUR_OF_DAY, 1)` followed by `set(MINUTE, 0)`, `set(SECOND, 0)`, and `set(MILLISECOND, 0)` resolves the ambiguous 01:00 to standard time. From 00:30 EDT its boundary is 06:00Z. Swift subtracts elapsed minutes/seconds from the hour-added instant and retains the daylight occurrence, producing 05:00Z. Consequently the hourly totals and averages differ, although the total session time agrees. Mapping 2 requires preserving the actual Java field operations, including this surprising allocation; changing it needs a separate Android/product decision.

**Evidence: ran both sides of the calendar calculation.** A temporary Java program executed the exact Calendar operations and bucket loop with OpenJDK 21 from `/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home/bin/java`. Output:

```text
2026-11-01T04:30:00Z -> 2026-11-01T06:00:00Z
2026-11-01T05:30:00Z -> 2026-11-01T06:00:00Z
2026-11-01T06:30:00Z -> 2026-11-01T07:00:00Z
Buckets 0,1,2: 5400000, 3600000, 1800000
```

Scratch Swift test `Review: autumn hour buckets retain Java Calendar set semantics` called `snapshot` and `computePeriodOverview`, printed the Swift array above, and failed against the Java result in both runs. The Java probe reproduced the relevant Kotlin algorithm; it did not compile the Android module.

### P3 — Eleven test ports discard Kotlin's uniqueness assertions

Replacing `single()` / `single { predicate }` with `first`, optional `first`, or `[0]` loses the assertion that exactly one matching result exists. No replacement count check is present at these sites:

| Test suite / Swift test | Kotlin line(s) | Swift line(s) |
|---|---:|---:|
| `JournalFinishesTest`, `test9` | 141 | 83 |
| `JournalFinishesTest`, `test10` | 156–157 | 95–96 |
| `JournalOverviewModelTest`, `test7` | 108 | 87 |
| `JournalStateComputerTest`, `test1` | 61 | 24 |
| `JournalStateComputerTest`, `test19` | 523 | 238–242 |
| `JournalStateComputerTest`, `test22` | 614 | 280 |
| `JournalStateComputerTest`, `test24` | 675 | 303 |
| `JournalStateComputerTest`, `test25` | 736–737 | 334–335 |
| `JournalStateComputerTest`, `test27` | 805, 807 | 368, 370 |
| `JournalStateComputerTest`, `test31` | 914 | 405 |
| `JournalStateComputerTest`, `test32` | 942 | 419 |

Kotlin files in the table are `feature/journal/src/test/java/com/example/unifiedreader/feature/journal/<suite>.kt`; Swift files are `YabaiKit/Tests/FeatureJournalTests/<suite>.swift`.

- **Input to the assertion:** two identical `Fantasy` rows containing `["known"]`, two activity days each with 107 pages, or two `again` events marked FINISHED.
- **Kotlin result:** `single` rejects the duplicate result.
- **Swift result:** the corresponding first-element field assertions pass. A duplicate-producing regression would therefore escape these ports.

**Evidence: ran representative assertion probes; inspected all listed sites.** Scratch test `Review: first-element assertions accept duplicated days and rows` passed the ported predicates with duplicated rows/days/events and separately verified the matching count was two. This demonstrates weaker tests, not a claim that the current implementation produces duplicates. Restore explicit count checks or an equivalent throwing single-element helper. The layout test and state-computer tests 21, 29, and 30 retain equivalent count checks and are not included.

## Kotlin test accounting

All 85 original display names appear in their matching Swift suites, in the same order. Counts below distinguish preserved assertions from the runner's registration count. Routine fixture naming and explicit New York calendar-date adaptations are treated as equivalent where they preserve the case being tested.

| Suite | Kotlin tests | Faithful complete | Weakened | Partially deferred | Entirely deferred |
|---|---:|---:|---:|---:|---:|
| JournalFinishedListsTest | 2 | 2 | 0 | 0 | 0 |
| JournalFinishesTest | 13 | 11 | 2 | 0 | 0 |
| JournalLayoutTest | 4 | 4 | 0 | 0 | 0 |
| JournalOverviewModelTest | 10 | 8 | 1 | 0 | 1 |
| JournalRatingEditorTest | 10 | 10 | 0 | 0 | 0 |
| JournalReadingModelTest | 10 | 9 | 0 | 1 | 0 |
| JournalStateComputerTest | 36 | 27 | 8 | 0 | 1 |
| **Total** | **85** | **71** | **11** | **1** | **2** |

The two entirely deferred tests are present as disabled empty tests, with their original names:

- `year months go four across on a tablet and three on a phone`: `journalYearMonthColumns`, reserved for line 58.
- `finished shelf helper keeps only unrated finished items`: `finishedItemsNeedingRating`, reserved for line 58.

`times read short in a square and in the summary` retains the two summary assertions and omits the six `formatJournalCellMinutes` assertions, also reserved for line 58. These three deferrals follow the explicit source boundary; they are not additional findings. The instrumentation `JournalRatingEditorComposeTest` is out of scope as instructed. No other original test is missing by name.

There are **14 added permanent tests**: seven calendar/format/cover tests and seven repository/combine tests. Thus the runner reports **99 tests**, including the two disabled tests; **97 are enabled**. The seven source suites construct calendar-dependent inputs in `America/New_York` and pass that zone to time-sensitive helpers. This is not a UTC-only suite. The added autumn test exercises midnight length, not ambiguous hourly bucket assignment, so it does not catch finding 2.

Six temporary review tests were added and removed: the two runtime reproductions, the weakened-assertion probe, consumer-break cancellation, off-main snapshot execution, and ordinary formatting/period-boundary checks. No review tests remain in the target.

## Scope and checks without additional findings

Read and compared all nine requested whole Kotlin files with the fourteen Swift files: `JournalFinishes`, `JournalFormatting`, `JournalLayout`, `JournalModels`, `JournalOverviewModel`, `JournalPageCounting`, `JournalReadingModel`, `JournalStateComputer`, and `JournalStore`; plus the specified non-view declarations in `JournalFinishedLists`, `JournalRatingEditor`, `JournalReviewState`, `JournalCurrentTime`, and `JournalCoverArt`. Read all seven Kotlin test files and their Swift ports, the added tests, coder's report, local review rules, architecture rules, and the relevant plan decisions.

- The package adds only the requested product and source/test targets, with the specified dependencies. Existing `CoreModel/JournalModels.swift` changes are visibility-only; the other CoreModel addition is the allowed Java fixed-decimal formatter.
- Compared catalog ID/title fallback order, root trimming/casing, lazy catalog indexing, cover precedence, ordered grouping, stable sort ties, first-maximum selection, finish deduplication, page deltas/caps, and reading-time proportions. No further realistic-input mismatch established.
- Compared each repository method and DAO argument sequence, the progress lock and take-back branch, saved remote fields, source-specific sync states, clean-cache forwarding, deletion order, and all three write-state sorts. Existing real-DAO tests passed.
- The combine first-value gate and cancellation when the consumer is cancelled passed existing tests. The scratch consumer-break test also passed. Production helpers yield/finish outside application Mutex locks. The upstream-error case is finding 1.
- A scratch test subscribed on `@MainActor` and sampled `Thread.isMainThread` from the state computer's injected clock: both snapshot samples were `false`. The mapping closure runs inside the explicitly concurrent task.
- Ordinary date/AM-PM formatting, grouping and the K boundary (`9,999`, `10K`, `10.1K`), half-up decimals, zero-padded reading minutes, month/year ends, and 23/25-hour midnight delays passed scratch checks. The permanent spring day-walk and year-end month-bucket tests passed. No WEEK_OF_YEAR/DAY_OF_WEEK walk exists in the supplied logic `JournalStateComputer.kt`; screen calendar layout/walks remain line 58's.

## What was not checked

- No simulator/device build, Compose instrumentation, screens, visual design verification, or exhaustive time-zone/history matrix. The runtime parity probe uses modern New York dates; exotic Unicode, ancient dates, and unrealistic numeric overflows were not pursued.
- Previously reviewed CoreModel/domain/DAO/mutex/flow implementations were followed only where needed to understand calls. This review does not reopen those targets.
- No complete Android/Kotlin test execution or Kotlin-generated JSON fixture corpus. The coder explicitly left the fixture gate unfulfilled. A usable local OpenJDK was found and used for the Calendar probe, but that is not a full Kotlin fixture runner.
- The rest of the Compose declarations and the coder's full future-screen inventory were not exhaustively audited; only the selected pure declarations and the deferred-test boundaries were checked.

## Commands and results

All SwiftPM test commands used `scripts/kit-test.sh` and `--disable-automatic-resolution`; no dependency fetch was requested. The observed warning was ZIPFoundation's deprecated watchOS `.v4` manifest declaration. No FeatureJournal compiler warnings were observed.

1. Baseline `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests`: exit 0.

```text
✔ Suite RoomJournalRepositoryAddedTests passed after 0.046 seconds.
✔ Test run with 99 tests in 9 suites passed after 0.047 seconds.
```

2. With the initial four scratch tests, same command: exit 1, two failing tests/four issues. With all six scratch tests, `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests --no-parallel`: exit 1, the same two failing tests/four issues. This was an intentional parity check; no production fixes were applied.

```text
✔ Suite RoomJournalRepositoryAddedTests passed after 0.063 seconds.
✘ Test run with 105 tests in 10 suites failed after 0.332 seconds with 4 issues.
Note: Some test targets reported failures:
  - FeatureJournalTests (Swift Testing)
```

3. Deleted the scratch Swift file and temporary Java source. Re-ran `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests`: exit 0.

```text
✔ Test "Added: combine waits for every input and cancels all upstreams" passed after 0.050 seconds.
✔ Suite RoomJournalRepositoryAddedTests passed after 0.050 seconds.
✔ Test run with 99 tests in 9 suites passed after 0.050 seconds.
```

4. Full `scripts/kit-test.sh --disable-automatic-resolution --no-parallel`: exit 1. FeatureJournal passed. The only recorded issue was the documented sandbox-only `CoreCommonTests/LibraryPreferencesAdditionsTest.swift:66` startup preference commit assertion; it is not a FeatureJournal blocker. Final lines:

```text
✔ Suite SourceContractsAddedTest passed after 0.009 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.015 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

5. `git diff --check`: exit 0, no output. `git status --short` retains the initial uncommitted implementation and coder report, with only `reviews/feature-journal.md` added by this review. A process-list diagnostic was denied by the sandbox; it was not needed, and all test sessions were subsequently awaited by their session IDs.

## Files changed and plan handoff

The sole retained review change is **`ios/reviews/feature-journal.md`**. The temporary test file was deleted; existing source files, tests, package configuration, and coder report remain unchanged. No commits, branches, signing changes, Android changes, or plan edits were made.

`../IOS_PORT_PLAN.md` should say: slice 20 implementation reviewed, **changes required** for combine upstream-failure propagation, autumn Calendar hour-bucket parity, and eleven weakened uniqueness assertions. Record the test counts above, retain the two disabled tests and six deferred cell-format assertions for line 58, and keep the Kotlin-generated fixture gate open. Focused tests pass after scratch removal; the full serial run has only the documented CoreCommon sandbox failure. Do not mark slice 20 parity accepted until the findings are fixed and verified.

Question for the owning reviewer: Java's autumn bucket allocation is surprising but is the current Android behavior. This review requests parity; a deliberate change to that behavior would need an explicit decision outside this review's scope.
