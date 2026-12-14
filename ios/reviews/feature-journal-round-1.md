# Slice 20 — FeatureJournal fix round 1

All four requested items are fixed. The focused command exits 0: **102 tests in 9 suites, all enabled** (85 Kotlin tests and 17 added Swift tests). No FeatureJournal compiler warnings. The independent review is unchanged.

## 1. Files created or changed

Paths below are relative to `ios/`; these are this round's changes, not the pre-existing uncommitted slice.

- Changed `YabaiKit/Sources/FeatureJournal/JournalStore.swift`: fail combine immediately and cancel upstream collectors.
- Changed `YabaiKit/Sources/FeatureJournal/JournalStateComputer.swift`: rebuild the hour boundary from wall-clock fields with the later repeated-time offset.
- Created `YabaiKit/Sources/FeatureJournal/JournalStatsCalendars.swift`: `journalYearMonthColumns` and `formatJournalCellMinutes`.
- Created `YabaiKit/Sources/FeatureJournal/JournalFinishedShelves.swift`: `finishedItemsNeedingRating`.
- Changed `YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift` and `JournalAddedTests.swift`: three permanent regressions, with controlled upstream failure support.
- Changed `YabaiKit/Tests/FeatureJournalTests/JournalTestSupport.swift`: throwing exact-one test helper, `jSingle`.
- Changed `YabaiKit/Tests/FeatureJournalTests/JournalFinishesTest.swift`, `JournalOverviewModelTest.swift`, and `JournalStateComputerTest.swift`: restored the eleven uniqueness sites; the latter two also regain their disabled Kotlin cases.
- Changed `YabaiKit/Tests/FeatureJournalTests/JournalReadingModelTest.swift`: restored six cell-minute assertions.
- Updated `reviews/feature-journal-swift.md` **only** in its test table and line-58 declaration list. The table includes current added/total counts; three newly ported declarations were removed from the deferred list. Its other historical prose and logs are unchanged; this report supersedes the earlier hour-boundary explanation and deferral statements.
- Created this report. A temporary `JournalCalendarProbe.swift` was removed after use.

No Android, design-system, plan, package, CoreModel, signing, branch, commit, or dependency changes in this round. `reviews/feature-journal.md` is byte-for-byte identical to the initial copy.

## 2. Kotlin coverage and fixes

### Item 1 — P1 upstream failure

Kotlin reference: `JournalStore.kt:33–69` (`combine` for catalog, snapshot, and write state). Swift change: `combineJournalFlows` in `JournalStore.swift`.

**Failed first:** `Added: combine propagates an upstream failure and cancels the open sibling`. Before the fix, two sources emitted `1` and `2`; the first failed with `JournalFlowTestError.upstream`, while the second remained open. The red run recorded:

```text
RoomJournalRepositoryAddedTests.swift:224:5: Expectation failed: completed.withLock { $0 }
RoomJournalRepositoryAddedTests.swift:225:5: Expectation failed: failure.withLock { $0 } == .upstream
RoomJournalRepositoryAddedTests.swift:226:5: Expectation failed: second.terminated.withLock { $0 }
RoomJournalRepositoryAddedTests.swift:229:5: Expectation failed: received.withLock { $0 } == [[1, 2]]
↳ received.withLock { $0 } → [[1, 2], [1, 3]]
```

The helper now consumes upstream task completions with `next()` instead of `waitForAll()`. Its error handler is **inside** the upstream task-group body: it finishes the output with the original error before group cleanup can wait for other collectors, finishes the update stream, cancels all upstream tasks, and rethrows. Output termination also cancels the parent task. Subsequent output yields are rejected by the finished stream. No continuation is yielded or finished, and no task is cancelled, under an application lock.

The first-value gate and consumer cancellation are unchanged; the existing three-input gate/latest-value/cancellation regression passes alongside the new test. The new test checks the exact error, completion, sibling iteration termination, and absence of the later `[1, 3]` output, then awaits its consumer cleanup.

**Other flow paths checked by reading:** `mapJournalFlow` catches and finishes directly, with no sibling group to await. Catalog combine, snapshot combine, and write-state combine all use the corrected helper. The outer group has one collector-management child; its normal-completion wait no longer delays delivery of an upstream error because output is already finished in the inner handler. No other combine implementation exists in the target.

### Item 2 — P2 autumn hour allocation

Kotlin reference: `JournalStateComputer.kt:676–697`. Swift change: the MONTH branch of `computeAverageReadingTimeBuckets`.

**Failed first:** `Added: autumn hour buckets use Java Calendar's later repeated wall time`, using the review's exact New York session `2026-11-01T04:30:00Z`–`2026-11-01T07:30:00Z` and November overview:

```text
JournalAddedTests.swift:48:5: Expectation failed: overview.averageReadingTimeBuckets.prefix(3).map(\.totalMillis) == [5_400_000, 3_600_000, 1_800_000]
↳ overview.averageReadingTimeBuckets.prefix(3).map(\.totalMillis) → [1800000, 7200000, 1800000]
JournalAddedTests.swift:51:5: Expectation failed: overview.averageReadingTimeBuckets.prefix(3).map(\.averageMillis) == [180_000, 120_000, 60_000]
```

After adding an elapsed calendar hour, the code extracts era/year/month/day/hour, sets minute and second to zero, and resolves those wall-clock fields with `.nextTimePreservingSmallerComponents` and `.last`. Searching from just before that day's midnight includes hour zero. Whole-second matching also clears milliseconds.

An intermediate implementation explicitly matched `nanosecond = 0`; the regression still failed. A temporary Foundation probe established that this changes the repeated-time result despite `.last`: matching through seconds gave `06:00Z`, while including nanoseconds gave `05:00Z`. The final implementation omits the nanosecond match, with a comment explaining why. The probe was deleted. The permanent test now passes for totals **5,400,000 / 3,600,000 / 1,800,000 ms**, their November averages **180,000 / 120,000 / 60,000 ms**, zero totals in other buckets, and the unchanged session total **10,800,000 ms**.

**Other calendar reconstruction checked by reading only:**

| Location | What was checked | US DST conclusion |
|---|---|---|
| `JournalStateComputer.swift`, YEAR bucket boundary and month-day counts | First of the month at midnight, followed by month addition; month-count dates start from the period boundary | No repeated/skipped hour boundary |
| `JournalStateComputer.swift`, `dayDate`, `computeActivityDays`, `activeDayKeys` | Day-key reconstruction, day starts and calendar-day addition; Kotlin accumulator/active-day field resets | Midnight only |
| `JournalCurrentTime.swift`, `millisUntilNextLocalDay` | Add one calendar day, then reset to local midnight | Midnight only |
| `JournalOverviewModel.swift`, `startEpochMillis` / `epochDay` | Construct year/month/day at local midnight; UTC for epoch-day arithmetic | Midnight or UTC |
| `JournalReadingModel.swift`, `summary` / `pagesBars` | Day starts, UTC reconstruction of today's date, and day addition from the month start | Midnight or UTC |
| `JournalFinishedLists.swift`, `datesLine` / `days` | Start-of-day comparisons, yesterday and day differences | Midnight only |
| `JournalFormatting.swift`, `localDateKey`, and date-format helpers | Read calendar fields or format an existing instant | No reconstructed hour boundary |
| Delegated `CoreModel/JournalModels.swift`, `periodBounds` | Explicitly clears to day-one midnight and adds month/year | Midnight only; read, not changed |

No second hour-boundary reconstruction requiring this fix was found in FeatureJournal. No changes were made to these other paths. Unported screen calendar/navigation code remains out of scope. The expected autumn numbers come from the Java evidence in the independent review and the brief; this round did not rerun Java or Kotlin.

### Item 3 — P3 uniqueness

Kotlin references: the eleven rows of the independent review's table. Restored `single` semantics in `JournalFinishesTest.test9/test10`, `JournalOverviewModelTest.test7`, and `JournalStateComputerTest.test1/test19/test22/test24/test25/test27/test31/test32` (fourteen individual element lookups).

**Failed first:** `Added: single rejects duplicate matches instead of accepting their first fields`. First extracted the existing first-element lookup into `jSingle` without its missing count condition. The duplicate-row, duplicate-day, and duplicate-event cases all failed because no error was thrown:

```text
JournalAddedTests.swift:109:5: Expectation failed: an error was expected but none was thrown and "JournalFacetRow(label: "Fantasy", itemIds: ["known"])" was returned
JournalAddedTests.swift:112:5: Expectation failed: an error was expected but none was thrown and "JournalActivityDay(... pagesRead: 107 ...)" was returned
JournalAddedTests.swift:113:5: Expectation failed: an error was expected but none was thrown and "JournalReadingEvent(id: "again", ... eventType: ...FINISHED ...)" was returned
```

The last two object descriptions above are abbreviated; the failure text and locations identify the red assertions. This demonstrates the assertion weakness, not duplicate output from production code.

`jSingle` now filters by the optional predicate and throws `JournalSingleError.matchCount(count)` unless exactly one match exists. An unexpected throw fails the calling Swift test. All fourteen lookups retain their original field assertions. The regression also checks empty/no-match rejection, a single element, and exactly one predicate match among several elements. It and all eleven affected Kotlin tests pass.

### Item 4 — formerly deferred helpers/tests

Ported only:

- `JournalStatsCalendars.kt:138`: `journalYearMonthColumns`, returning 3 for compact and 4 otherwise.
- `JournalStatsCalendars.kt:140–146`: `formatJournalCellMinutes`, with the same ceiling-to-minutes calculation, minimum one minute, hour threshold, zero-padded remainder, and whole hours from ten hours. Int64 wrapping addition preserves Kotlin Long addition.
- `JournalFinishedShelves.kt:34–36`: `finishedItemsNeedingRating`, filtering the overview's finished items by absent rating, in their original order.

**Failed first:** restored the original Kotlin cases before adding implementations. These red phases were compilation failures for missing declarations, not runtime assertion failures or placeholder implementations:

```text
JournalOverviewModelTest.swift:94:13: error: cannot find 'journalYearMonthColumns' in scope
JournalReadingModelTest.swift:113:13: error: cannot find 'formatJournalCellMinutes' in scope
JournalStateComputerTest.swift:384:11: error: cannot find 'finishedItemsNeedingRating' in scope
```

Added the implementations in successive steps after observing each error. Final passing tests:

- `year months go four across on a tablet and three on a phone`: both original Boolean cases.
- `times read short in a square and in the summary`: all six cell-format cases (`1m`, `22m`, `1h 27`, `1h 05`, `2h`, `10h`) plus the existing two summary assertions.
- `finished shelf helper keeps only unrated finished items`: original rated/unrated pair plus 30 extra finished items, rating 8 for the rated item, and the original set comparison.

Other declarations in those two Kotlin files remain with line 58. No Compose views were ported.

## 3. Tests

| Kotlin suite | Kotlin tests | Complete Swift ports | Disabled / deferred / weakened |
|---|---:|---:|---:|
| JournalFinishedListsTest | 2 | 2 | 0 |
| JournalFinishesTest | 13 | 13 | 0 |
| JournalLayoutTest | 4 | 4 | 0 |
| JournalOverviewModelTest | 10 | 10 | 0 |
| JournalRatingEditorTest | 10 | 10 | 0 |
| JournalReadingModelTest | 10 | 10 | 0 |
| JournalStateComputerTest | 36 | 36 | 0 |
| **Total Kotlin** | **85** | **85** | **0** |

All original display names match the Kotlin files in their original suite/order. **17 added Swift tests**: 14 from the initial slice and 3 permanent regressions in this round (combine failure, autumn buckets, exact-one checks). **102 Swift tests total; zero disabled.** The two re-enabled cases and six restored assertions are part of the 85 Kotlin tests, not new tests.

`JournalRatingEditorComposeTest` remains outside this logic slice: UI instrumentation belongs to line 58 and is not included in the 85 unit tests. No other Kotlin unit test is skipped. No fixtures were generated; the initial report's Kotlin-generated fixture gate remains unresolved.

## 4. Deviations and questions

No intentional Kotlin behavior deviations added. Java's surprising autumn allocation is preserved as requested. The three helper declarations are now in scope by the fix-round brief. No new dependencies or iOS-only APIs.

No simulator/device build, complete Android test execution, full kit suite, or new fixture corpus was run in this round. Validation is the requested FeatureJournal command. The broader fixture gate remains for the owning reviewer; there are no new product questions.

## 5. Commands and final output

Every build/test invocation used:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
```

Output was redirected to `/tmp/feature-journal-round-1-*.log`. All sessions were awaited. Phase results:

| Log suffix | Exit | Final result |
|---|---:|---|
| `red-runtime` | 1 | `Test run with 101 tests in 9 suites failed ... with 6 issues.` Both runtime regressions reproduced. |
| `green-runtime` | 1 | `Test run with 101 tests in 9 suites failed ... with 2 issues.` Combine passed; intermediate calendar implementation still failed. |
| `red-uniqueness` | 1 | `Test run with 102 tests in 9 suites failed ... with 5 issues.` Three duplicate-acceptance failures plus the two calendar assertions. |
| `calendar-probe` | 1 | `Test run with 103 tests in 9 suites failed ... with 2 issues.` Uniqueness passed; temporary Foundation probe identified the nanosecond behavior. |
| `green-findings` | 0 | `Test run with 102 tests in 9 suites passed after 0.058 seconds.` All three findings fixed; the two original disabled tests were still disabled at this stage. |
| `red-deferred`, `red-deferred-next`, `red-shelf` | 1 each | `error: Build failed` / `error: fatalError`; missing column, cell-minute, and shelf helpers respectively. |
| `final` | **0** | **102 tests passed; none disabled.** |

Final run, after formatting all changed Swift files:

```text
✔ Test "Added: saving both entry inputs preserves remote fields and source sync state" passed after 0.023 seconds.
✔ Test "Added: combine propagates an upstream failure and cancels the open sibling" passed after 0.046 seconds.
✔ Test "Added: combine waits for every input and cancels all upstreams" passed after 0.051 seconds.
✔ Suite RoomJournalRepositoryAddedTests passed after 0.052 seconds.
✔ Test run with 102 tests in 9 suites passed after 0.053 seconds.
```

The only warning in the final build log is the existing ZIPFoundation manifest's deprecated watchOS `.v4`. **No FeatureJournal warnings.** No serial fallback was needed.

Other checks:

- `xcrun swift-format format --in-place` on only the eleven changed/new Swift files: exit 0, no output.
- `git diff --check`: exit 0, no output. Untracked changed files were also checked for trailing whitespace.
- Python comparison of Kotlin/Swift test names: all seven suites match; `Kotlin total: 85`, `Swift @Test total: 102`, `Disabled: 0`.
- Initial-copy comparison: `Independent review unchanged: True`. Source/test/report diffs were checked against the initial copies because the slice is uncommitted/untracked.

## 6. Proposed IOS_PORT_PLAN.md handoff

Record slice 20 fix round 1 as implemented and ready for review: immediate combine upstream-error delivery/cancellation, Java-compatible repeated-hour bucket allocation, and all eleven uniqueness test sites fixed. Record **85 complete Kotlin tests + 17 added Swift tests = 102 passing tests, zero disabled**, with no FeatureJournal warnings.

Move `journalYearMonthColumns`, `formatJournalCellMinutes`, and `finishedItemsNeedingRating` from line 58's deferred inventory to completed FeatureJournal logic. The remaining screen declarations and instrumentation stay with line 58. Keep the existing Kotlin-generated fixture gate open; the focused Swift run does not establish a new fixture corpus or full-suite result. This session did not edit the plan.
