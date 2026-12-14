# Slice 58 — Journal screens, fix round 2

Fixed exactly the review's two P2 findings and one P3 finding. Each regression was executed and failed before its fix. All three requested targets pass offline. No full-suite, Android, simulator or device run was performed.

## 1. Files created or changed

Changes in this round only, relative to `ios/`:

- `YabaiKit/Sources/FeatureJournal/JournalStatsContent.swift`: retained overview, reading and calendar data; internal computation hooks; expansion lifetime on scope and snapshot changes.
- `YabaiKit/Sources/FeatureJournal/JournalStatsCalendars+Views.swift`: one retained integer-keyed day lookup and period heat maximum, shared by every month and cell.
- `YabaiKit/Sources/FeatureJournal/JournalCurrentTime+Views.swift`: reconcile the local day at task entry; make the injected time zone observable and updateable so it participates in cache invalidation.
- Created `YabaiKit/Tests/FeatureJournalTests/JournalScreenRound2RegressionTest.swift`.
- Created this report, `reviews/journal-screens-round-2-swift.md`.

The slice's pre-existing uncommitted changes remain in place. No YabaiUI, FeatureLibrary, package, Android, app-host, signing or design-system source was changed in this round. No branches, commits or pushes. The two existing reports were not edited; their SHA-1 checksums before and after are identical:

```text
492e9f0de35d1bf6367aff1d2dd0c7f6da2be575  reviews/journal-screens-swift.md
108ef0c2e1e556cc0218f818b5d3371eff2466b1  reviews/journal-screens.md
```

## 2. Findings, changes and Kotlin coverage

Kotlin paths here are under `../feature/journal/src/main/java/com/example/unifiedreader/feature/journal/`.

### Finding 1 — P2: overview recomputed during calendar drawing

Covered `JournalStatsContent.kt`'s `remember(snapshot, period, selected, sourceOrder)`, `JournalWhatYouRead.kt`'s remembered reading model, and `JournalStatsCalendars.kt`'s shared `daysByKey`/`maxValue`.

`JournalScreenState` now retains one derived value containing the overview, reading model and calendar data. Its key is period, selected timestamp, source order and time zone. A changed snapshot invalidates it in `update`; snapshot equality is checked there, rather than scanning the snapshot on every drawing read. Cache hits still read the observable inputs so SwiftUI keeps its invalidation dependencies. Equal snapshots and equal keys, disclosure changes and sheet navigation preserve the cached value.

The calendar receives the same day dictionary and maximum for all twelve months. Cell lookup no longer computes an overview or linearly searches activity days. The maximum remains the whole selected period's maximum, including in Year, matching Kotlin. Integer dictionary keys are used only for lookup, not ordering.

Regression: `yearCalendarAndRepeatedReadsComputeOncePerKey`. It renders the production `JournalReadingDaysPanel` for 365 half-hour sessions across 52 books, then repeatedly reads overview, reading, shown rows and calendar data. It counts computations through internal hooks, checks all 365 day lookups and the heat maximum, checks equal inputs and unrelated presentation changes, then changes source order, snapshot, period with the same January timestamp, selected timestamp and time zone individually. Each key change adds exactly one computation of each retained model.

Before the fix, with only overview/reading hooks installed, the real render plus the first repeated-read block failed:

```text
Expectation failed: overviews == expected
  overviews → 764
  expected → 1
Expectation failed: readings == expected
  readings → 6
  expected → 1
✘ Test yearCalendarAndRepeatedReadsComputeOncePerKey() failed after 6.387 seconds with 14 issues.
```

After the fix, including the shared-calendar counter and lookup assertions:

```text
CACHE: year draw + repeated reads = 1 overview/reading/calendar; after five key changes = 6/6/6
✔ Test yearCalendarAndRepeatedReadsComputeOncePerKey() passed after 0.287 seconds.
```

The count is the performance regression criterion; elapsed times are test-run output, not performance claims.

### Finding 2 — P2: retained clock stale at re-entry

Covered `JournalCurrentTime.kt` and `JournalStatsContent.kt`'s current-period navigation. `run()` now reads the clock and compares local date keys before entering its sleep loop. It publishes only if the local day changed. The existing next-midnight delay, minimum delay, post-sleep update and cancellation propagation remain intact.

Regression: `clockReconcilesBeforeFirstSleep(reentry:)`, parameterized for first mount and re-entry. Both owners are created at 31 October 2026 23:59 in `America/New_York`; the mounted/re-entered task sees 1 November 09:00. Injected sleep records the delay and immediately throws cancellation, so no post-sleep update can satisfy the test. The regression requires November's value immediately, October still selected, Next enabled, and a 54,000,000 ms sleep to midnight. A further same-day entry at 10:00 retains the published 09:00 value, produces zero Observation writes and sleeps 50,400,000 ms.

Before the fix:

```text
Expectation failed: time.now == clock
  time.now → 1793505540000
  clock → 1793541600000
Expectation failed: state.canNext
  state.canNext → false
✘ Test clockReconcilesBeforeFirstSleep(reentry:) with 2 test cases failed after 0.021 seconds with 6 issues.
```

After the fix:

```text
CLOCK: reentry=true, November published before sleep, October selected, Next enabled; delays=[60000, 54000000, 50400000], same-day writes=0
CLOCK: reentry=false, November published before sleep, October selected, Next enabled; delays=[54000000, 50400000], same-day writes=0
✔ Test clockReconcilesBeforeFirstSleep(reentry:) with 2 test cases passed after 0.287 seconds.
```

### Finding 3 — P3: What you read expansion outlives its panel

Covered `JournalWhatYouRead.kt`'s branch-local saveable flags, `JournalLayout.kt`'s Month/Year panel selection, and `JournalStatsContent.kt`'s empty-period branch.

An actual Month/Year scope change now resets both flags even when January and Year share the same timestamp. Snapshot updates also reset them when a previously present What you read panel becomes absent. Selecting the current scope/date, equal snapshots, and changed snapshots that keep the panel present preserve the flags. Existing period-start resets and save/restore remain intact.

Regression: `januaryYearJanuaryDisposesExpansionButStayingKeepsIt`. January has nine substantial reads, one short visit and a finished book that keeps Books present in Year. The test expands both disclosures, checks persistence while staying in the panel, switches to Year, confirms Finished is present and What you read absent, then returns to January and requires six rows with short visits hidden. It also checks removal/reappearance via an empty snapshot at the same selected timestamp.

Before the fix:

```text
Expectation failed: !state.saved.showAll && !state.saved.showOpened
  !state.saved.showAll → false
Expectation failed: state.shownReading.count == 6
  state.shownReading.count → 9
  saved → JournalScreenSavedState(..., yearSelected: false, showAll: true, showOpened: true)
✘ Test januaryYearJanuaryDisposesExpansionButStayingKeepsIt() failed after 0.021 seconds with 3 issues.
```

After the fix:

```text
EXPANSION: January -> Year -> January = 6 rows, short visits hidden; staying preserves flags; empty snapshot resets flags
✔ Test januaryYearJanuaryDisposesExpansionButStayingKeepsIt() passed after 0.287 seconds.
```

Other Kotlin screen files were left unchanged: this round is restricted to the three reviewed findings. No additional screen or logic port was undertaken.

## 3. Tests

The existing reports inventory **88 Kotlin unit tests**, all with Swift counterparts, and **five Compose instrumentation cases** adapted to owner/helper tests. This round preserves all of them unchanged; it adds no new Kotlin test port, skips or disables none, and does not repeat the prior assertion-by-assertion parity review. The Compose adaptations still do not prove native event/accessibility delivery.

Added **three regression test functions**, with the clock test executing **two parameterized cases**. Journal grows from 134 to 137 test functions, in 15 suites. No new Kotlin-generated fixture was needed for these lifecycle/cache fixes; tests use deterministic journal snapshots and the existing production models/helpers. The first test compilation caught an attempt to mutate the computed `booksLoading` property; the test was corrected to change the snapshot's events before the recorded failing run.

## 4. Deviations and questions

No new intentional deviation from Kotlin behavior. The approved iPhone six-row preview remains six. No new iOS-only API or third-party dependency is used. Cache and lifecycle tests run on the Mac; the calendar regression mounts the actual production panel with ImageRenderer.

No Android/Compose execution, phone performance profiling, simulator build or native navigation/lifecycle interaction was performed. Phone acceptance, app/reader/list host integration and the outside-sandbox full suite remain with the reviewing session. No open implementation question blocks these three fixes.

## 5. Commands and final output

Every package test command used `--disable-automatic-resolution` and the existing `.build` resolution. No fetch or full-suite command was run.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter JournalScreenRound2RegressionTest
# Before fixes: /tmp/slice58-round2-red.log
✘ Test run with 3 tests in 1 suite failed after 6.387 seconds with 23 issues.
# After fixes: /tmp/slice58-round2-green.log
✔ Test run with 3 tests in 1 suite passed after 0.287 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test run with 137 tests in 15 suites passed after 0.972 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 127 tests in 21 suites passed after 0.884 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 367 tests in 68 suites passed after 2.272 seconds.

git diff --check
(no output; exit 0)
```

Final target logs: `/tmp/slice58-round2-journal.log`, `/tmp/slice58-round2-ui.log`, `/tmp/slice58-round2-library.log`. The only warning in these runs is the pre-existing ZIPFoundation watchOS `.v4` manifest deprecation. No changed-target warnings.

Inspection commands included `git status --short`, `git diff HEAD`, scoped source/report/design reads, `diff -u` against this round's three source baselines in ignored `.build`, and the report checksums above. `rg` is unavailable; scoped `grep`, `find` and Python were used instead.

## 6. Proposed IOS_PORT_PLAN update

Record slice 58's three review findings as fixed, each with a failing-then-passing regression. Record the focused offline passes: **137 Journal, 127 UI, 367 Library**. Retain the pending outside-sandbox full-suite check, phone acceptance and line-46/59 host integration. Preserve the original coder's design-system documentation follow-ups. This round does not edit `../IOS_PORT_PLAN.md`, the design system or the parity checklist.
