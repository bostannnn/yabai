# Slice 13 review — FeatureReaderCore logic

One P2 finding. No P1 findings. The implementation needs the chapter-formatting correction below before slice 13 is accepted. Production sources and existing tests were not changed.

## Findings

### P2 — Format the Float value as Java Formatter does, rather than rounding its shortest Float string

- Kotlin: `../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderSessionStore.kt:49–52`, specifically `"%.4f".format(Locale.US, start)`.
- Swift: `YabaiKit/Sources/FeatureReaderCore/ReaderSessionStore.swift:81–93`, specifically the conversion through `String(abs(value))` at line 85.
- Related added test: `YabaiKit/Tests/FeatureReaderCoreTests/ReaderChapterPositionTest.swift:43–50` (`halfUpShortestFloatFormatting`).
- **Verification: run.** Executed the Java formatting expression with boxed Float inputs on the installed OpenJDK 21, then tested the Kotlin expectations through Swift's public chapter-preferences function in a scratch test.

| Float input | Kotlin/Java `%.4f` | Swift |
|---|---|---|
| `0.99995f` | `0.9999` | `1.0000` |
| `-0.99995f` | `-0.9999` | `-1.0000` |
| `0.00005f` | `0.0000` | `0.0001` |

The Float represented by `0.99995f` is approximately `0.9999499917030334`, below the rounding boundary. Java Formatter formats the promoted value. Swift first turns it into the shortest Float string, `"0.99995"`, creating a decimal tie that it then rounds up. Choosing half-up rounding is correct; rounding this different input is not.

For `ReaderChapterPosition(index: 1, count: 3, starts: [0.00005, 0.12345, 0.99995])`, Kotlin saves `reader.chapterStarts = "0.0000,0.1235,0.9999"`; Swift saves `"0.0001,0.1235,1.0000"`. This changes persisted chapter boundaries, including moving a start just before the end of the book to exactly 100%. The existing added test actively locks in the wrong results for all three divergent values above.

The scratch test asserted the Kotlin preference string and the negative result; both assertions failed. Preserve Java's numeric input to half-up formatting, and replace the incorrect expectations with outputs obtained from the Kotlin/Java expression. Keep signed-zero coverage.

## Kotlin test audit

Compared the input cases, assertions and numeric tolerances in each in-scope Kotlin test with its Swift counterpart. **45 faithful, 0 weakened, 0 missing** among the 45 executable tests in scope. The additional shader-gate test is present by name and explicitly disabled for the agreed surface deferral.

| Kotlin test file | Faithful | Weakened | Missing | Explicitly deferred |
|---|---:|---:|---:|---:|
| ReaderChapterPositionTest | 4 | 0 | 0 | 0 |
| ReaderDockProgressTest | 3 | 0 | 0 | 0 |
| ReaderOpeningTest | 5 | 0 | 0 | 0 |
| ReaderPageNumbersTest | 3 | 0 | 0 | 0 |
| ReaderTapSideTest | 3 | 0 | 0 | 0 |
| ReaderWorkCoordinatorTest | 7 | 0 | 0 | 0 |
| ReaderZoomViewportStateTest | 4 | 0 | 0 | 0 |
| curl/PageCurlMathTest | 9 | 0 | 0 | 1 shader gate |
| curl/PageCurlTurnTest | 7 | 0 | 0 | 0 |
| **In-scope total** | **45** | **0** | **0** | **1** |

The module contains 52 Kotlin tests altogether. The other six are the one `ReaderChromeDefaultsTest` and five `PageCurlDragSessionTest` cases, expressly deferred and not counted as missing.

There are **35 added Swift tests**: chapter 2, opening/document 4, page numbers 1, tap side 1, coordinator 5, zoom 8, curl math 1, curl turn 1, codec 6, store 2, tracker 2, overlay/navigation 2. They contain substantive assertions. The rounding test has an incorrect oracle, as reported above. The fling tests include independent duration/distance constants as well as consistency checks; the animation test checks an explicit Bezier midpoint and endpoint. The coordinator additions check waiter/sleeper cleanup, broadcast, cancellation and lease idempotence. The tracker cancelled-scope test uses a fixed number of yields, so that particular negative assertion is not a deterministic completion barrier.

## Scope and checks

Read all 17 Swift source files and all 14 permanent Swift test files. Compared the following 16 Kotlin files with their counterparts, retaining the mixed-file exclusions in the coder's report:

- `ReaderSessionStore.kt`, `ReaderSessionCodec.kt`: snapshot fields/defaults, protocol methods/default forwarding, chapter validation/filtering/title handling, formatting, ordered JSON conversion and enum conversion.
- `ReaderTapSide.kt`, `ReaderDockProgress.kt`, `ReaderPageNumbers.kt`: boundary comparisons, cap, direction, clamping, fill ranges and integer rounding.
- `ReaderOpening.kt`, `ReaderDocument.kt`: all failure/status cases, words/titles/reasons, action precedence, cache keys, opening steps, provider/direct/missing paths, the declared Cocoa/POSIX/URL error-family mapping and cancellation checks.
- `curl/PageCurlMath.kt`, `curl/PageCurlTurn.kt`, `curl/PageTurnStyle.kt`: both turn directions and follow modes, disk projections, flat/rolled axis branches, roll solver, finger catch-up, automatic edges, progress/velocity/settle decisions, builder and constants. Compared Float calculations and the original tests' tolerances.
- `ReaderZoomViewportState.kt`: layout readiness/bounds, initial/pending normalized offsets, ready-to-empty-to-ready transitions, focal transform, pan eligibility/consumption, scale limits, reset/cancellation, zoom endpoints and the supplied animation/decay mappings.
- `ReaderWorkCoordinator.kt`: counts and idempotent leases, visits, last-ended visit/resume boundary, opening deadline and extension, both wait APIs, change signals, cancellation and publication ordering.
- `ReaderActiveSessionTracker.kt`: idempotent start, no-start/nonpositive-duration flushes, timestamp reset, page-count fallback, mutable from-position reads and caller-owned scope. Under the agreed queued scope semantics, Swift preserves Kotlin's read of the mutable from-position inside the launched body; the resulting from/to equality is not a port finding. An immediate Kotlin dispatcher is not the selected mapping.
- `ReaderOpenMode.kt`, `ReaderHost.kt`, `ImmersiveReaderOverlay.kt`: in-scope enums/navigation callbacks and overlay state/save/restore/tick behavior.

No additional concrete behavioral difference was established in those checks. This is a source comparison plus the executable coverage described here, not a claim that every possible numeric input or thread interleaving was exercised.

### Additional scratch checks

`ReviewScratchTest.swift` contained six tests. Besides the failing formatting test, all five passed:

- 300 races between background-wait registration and closing the last lease, including repeated close; checked completion, empty active items, cleared visit and zero waiters.
- 300 cancellation/registration races on a fresh incomplete signal; each returned cancellation and left zero waiters, followed by repeated completion.
- 100 close/cancel races with coordinator reentry from the cancellation handler and from resumed work; checked completion and cleanup.
- Exact 10,000 ms visit-resume boundary, a new visit after 10,001 ms, and an opening-grace extension with no early release and no residual waiter/sleeper.
- Rectangular focal zoom with pan consumption, normalized restore through an empty layout into a resized viewport, and minimum-scale reset.

Lock audit: `ReaderWorkSignal.Waiter.install`/`finish` return the continuation/result from their mutex before resuming; `complete` removes waiters before finishing them. Coordinator mutations capture the old signal under its lock and complete it afterwards. Registration and completion serialize on the same signal state, so a close preceding registration is observed as completed. Lease release and active-item publication also occur outside the coordinator/lease locks. No continuation-resumption-under-lock defect was found in the target. Stress results support this audit but do not prove all interleavings.

Checked the target for force unwraps, `try!`, `fatalError`, precondition traps, `@unchecked Sendable`, detached tasks, unsafe subscripts on the reviewed paths, and swallowed asynchronous cancellation. No additional finding. Ordered user string keys use `ModelStringMap`/`ModelStringSet`; the UUID waiter dictionary has no Kotlin user-data order contract. Dependencies are the specified `CoreModel`, `CoreCommon` and `FeatureReaderPreferences`.

## Not checked / agreed exclusions

- Every composable and the deferred chrome, gestures, shader, surface, drag gesture and drag session remain outside this review. Their absence is not a finding. `ReaderOpeningState.colors` and Android context/lifecycle wrappers remain deferred as specified.
- No Android SDK/Compose test run, Android-device JSONTokener run, simulator build or physical-device interaction. The rounding oracle was executed directly on the installed JVM; other Kotlin behavior was checked from source and the original tests. No Kotlin fixtures were generated.
- No exhaustive extreme-number, malformed-Unicode, deep-JSON, or scheduler-interleaving search. No byte-for-byte JSON comparison; key order and decoded values are the contract.
- Accepted the supplied TaskScope/CurrentValueFlow, points, density-one spline, frame-clock tween, injectable sleep and error-family decisions. The default frame clock's device feel and immediate-dispatcher behavior were not evaluated.
- Did not rerun unrelated targets or review dependency implementations as independent slices. No UI was added; no iOS-only API was exercised.

## Commands and results

Read/search/audit commands used `cat`, `sed`, `nl`, `find`, `grep` and Python within the project. `rg` was attempted but is unavailable. `git diff --check` passed with no output.

The temporary Java probe invoked the exact formatter expression via:

```text
/opt/homebrew/opt/openjdk@21/bin/java YabaiKit/Tests/FeatureReaderCoreTests/ReviewFormattingProbe.java
0.99995 -> 0.9999
-0.99995 -> -0.9999
5.0E-5 -> 0.0000
0.12345 -> 0.1235
0.6125 -> 0.6125
```

Scratch command: `scripts/kit-test.sh --filter FeatureReaderCoreTests`, exit **1**, with the two intended formatting assertion failures and no other failures. Last lines:

```text
✔ Test completionCancellationAndReentry() passed after 0.007 seconds.
✔ Test cancellationAndRegistrationRace() passed after 0.008 seconds.
✔ Test closeAndRegistrationRace() passed after 0.010 seconds.
✘ Suite ReviewScratchTest failed after 0.011 seconds with 2 issues.
✘ Test run with 87 tests in 14 suites failed after 0.011 seconds with 2 issues.
Note: Some test targets reported failures:
  - FeatureReaderCoreTests (Swift Testing)
```

Both scratch source files were deleted. Final command: `scripts/kit-test.sh --filter FeatureReaderCoreTests`, exit **0**, no compiler warnings/errors, **81 registered / 80 passed / 1 disabled**. Last lines:

```text
✔ Suite ReaderZoomViewportStateTest passed after 0.004 seconds.
✔ Test nonpositiveDurationDoesNotRecordAndCancelledScopeDoesNotRecord() passed after 0.002 seconds.
✔ Suite ReaderActiveSessionTrackerTest passed after 0.003 seconds.
✔ Test run with 81 tests in 13 suites passed after 0.004 seconds.
```

The permanent suite passes because its added rounding expectations encode the discrepancy; it does not negate the failing parity probe.

## Handoff

- Only persistent file created by this review: `ios/reviews/reader-core-logic.md`. Existing implementation, tests, coder report and package changes were preserved.
- Kotlin coverage and exclusions are listed above. No production changes, commits, branches, signing changes or dependencies.
- Deviation requiring correction: Java Float formatting parity and its added test oracle. No further questions requiring a change to the agreed mappings.
- `../IOS_PORT_PLAN.md` should say: **slice 13 implemented and reviewed; one P2 chapter-start formatting correction pending; 45 in-scope Kotlin tests faithfully ported, shader gate deferred; final focused suite passes, independent rounding probe fails.** Keep line 49's UI/curl-surface deferrals. Do not mark slice 13 accepted until the correction and regression check pass. The plan was not edited.
