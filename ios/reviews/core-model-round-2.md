# CoreModel fix-round review — 2026-12-06

**Findings 1–10 are fixed for the reported inputs. No new behavioral regression was demonstrated in this change set.** Existing tests were not weakened or deleted. All ten findings have regression coverage, with the two coverage qualifications below: the calendar failure fallback is only inspected, and unordered collections can occasionally satisfy an order assertion by chance.

Scope: `git diff HEAD -- YabaiKit`, `git status --short YabaiKit`, both untracked Swift files, `reviews/core-model.md`, and `/tmp/yabai-slice-cm/coder-report.md`. This is a review of this fix round, not a new whole-module acceptance audit.

Path notation below: **K** = `../core/model/src/main/kotlin/com/example/unifiedreader/core/model/`; **J** = `../core/model/src/main/kotlin/com/example/unifiedreader/journal/`; **S** = `YabaiKit/Sources/CoreModel/`; **T** = `YabaiKit/Tests/CoreModelTests/`. Lines refer to the current working tree. All named permanent regression tests are in `T/ReviewFindingsTest.swift`.

“Ran” means Swift was executed, both in the permanent suite and in the temporary `Round2ReviewScratch.swift` tests where stated. Kotlin expectations were checked against source; Kotlin/JVM was not executed in this session.

| Finding | Fixed | Evidence: input, Kotlin expectation and observed Swift result | Permanent regression test | Ran or read |
|---|---|---|---|---|
| 1. Decomposed ё highlight offsets | Yes | Description `Е\u{308}жик в тумане`, query `тумане`: both give UTF-16 range `8..<14`. Literal replacement preserves the combining mark. K `LibrarySearchMatches.kt:108`; S `LibrarySearchMatches.swift:46`, `CoreModel.swift:55`. | `finding1DecomposedYoKeepsHighlightOffsets` (line 12) | Ran, including scratch; Kotlin read. |
| 2. Incomplete NFKC | Yes | Title `ｶﾞﾝﾀﾞﾑ`, query `ガンダム`: item is found. The permanent test also checks the tag-rule consumer. The additional canonical composition matches Kotlin's NFKC for this case. K `LibraryFilters.kt:503`, `ListRules.kt:196`; S `CoreModel.swift:55`. | `finding2HalfwidthVoicingMarksCompose` (23) | Ran, including scratch search; Kotlin read. |
| 3. Traps | Yes | Empty Kavita/Stump issue lists now throw `SeriesContainerError.emptyIssues`, corresponding to Kotlin `first()` throwing. Query `ja`, limit `-1` now throws `LibrarySearchError.negativeLimit`; query `j` still returns empty before checking the limit. The calendar `preconditionFailure` is removed; failed date construction returns `(now, now)` and integer conversion is bounded. K `DomainModels.kt:221,259`, `LibrarySearchMatches.kt:73,100`; J `JournalModels.kt:393`; S `DomainModels.swift:237–252`, `LibrarySearchMatches.swift:80–87`, `JournalModels.swift:610–637`. | `finding3EmptyKavitaContainerThrows` (33), `finding3EmptyStumpContainerThrows` (36), `finding3NegativeSuggestionLimitThrows` (39) | Ran error inputs in permanent and scratch tests; calendar failure fallback read only. |
| 4. Enum map/set order | Yes | Facets iterate `CBZ, CBR, PDF, EPUB`; readable formats iterate `EPUB, PDF, CBZ, CBR`; filter selections and all three journal maps preserve insertion order, including nested ratings. Scratch also checks duplicate insertion, replacement, deletion/reinsertion, equality/hash independence from order, and a facet value outside the initial domain. K `LibraryFilterFacetCounts.kt:85`, `ReadableFormatSupport.kt:3–13`, `LibraryFilters.kt:6–10`; J `JournalModels.kt:126–140`; S `ModelStringCollections.swift:3–72`, `LibraryFilterFacetCounts.swift:91`, `LibraryFilters.swift:17`, `JournalModels.swift:246`. | `finding4FacetMapsUseEnumOrdinal` (48), `finding4SelectionsAndReaderFormatsKeepInsertionOrder` (64), `finding4JournalMapsKeepInsertionOrder` (76) | Ran permanent tests and scratch collection checks; Kotlin read. |
| 5. Download ID order | Yes | Selecting the series container with issues `issue1, issue2, issue1` yields `[containerId, issue1, issue2]` for both servers. Selected issue remains first, followed by its container ID. K `RemoteDownloadRequestScope.kt:6–16`; S `RemoteDownloadRequestScope.swift:4–13`. | `finding5SelectedDownloadIdComesFirst` (88) | Ran, plus a scratch Kavita container case; Kotlin read. |
| 6. Whole-input regex matching | Yes | `v1\u{85}`, `2026-11-05T10:42:00Z\u{85}` and `1930s\u{85}` all return nil, matching Kotlin. The matched range must now cover the full UTF-16 input. K `ComicVolumeNames.kt:15–18`, `ServerTimestamps.kt:17–22`, `LibraryTagKinds.kt:55–60`; S `CoreModel.swift:39–48`. | `finding6RegexMustConsumeWholeInput` (111) | Ran, including scratch and ordinary valid caller inputs; Kotlin read. |
| 7. Midnight DST gap | Yes | America/Asuncion, `2017-10-15T12:00Z`, month: start `1506830400000`, end `1509508800000`, matching the original finding's Kotlin result. The normalized 01:00 start hour survives adding a month. J `JournalModels.kt:393–413`; S `JournalModels.swift:610–637`. | `finding7MonthRetainsNormalizedMidnightGapHour` (121) | Ran, including scratch; Kotlin field-setting/addition read. |
| 8. ListRules literal identity | Yes | `Source.valueLabel("\u{212A}AVITA")` returns the unchanged UTF-16 input; `rules=\u{301}2\nmatch=any` decodes to `ListRules(matchAll: false)`. Ordinary source labels and rule round trips still work. K `ListRules.kt:246–254,321–368`; S `ListRules.swift:374–377,426–463`. | `finding8ListRuleTextUsesUTF16Identity` (130) | Ran, including scratch; Kotlin read. |
| 9. Rebuilt journal index | Yes | Two retained key arrays from repeated access share backing storage. Duplicate IDs retain first-key order and last-entry value. Editing a snapshot copy invalidates its cache without changing the original; equality/hash exclude cache state. J `JournalModels.kt:257–267`; S `JournalModels.swift:424–430,589–592`, `JournalEntryIndex.swift:4–32`. | `finding9EntryIndexReusesStorage` (142) | Ran permanent test and scratch copy/mutation/32-concurrent-reader checks; Kotlin read. |
| 10. Date labels and large-number rounding | Yes | `1500-03-01` → `1 Mar 1500`; year `+10000` → `1 Jan +10000`; pace result `2^52 + 1` stays `4503599627370497`. K `ShortDayLabel.kt:15–30`; J `JournalReadingPace.kt:12–31`; S `ShortDayLabel.swift:5–38`, `JournalReadingPace.swift:21–26`. | `finding10DateLabelsUseProlepticGregorianAndExtendedYears` (162), `finding10RoundToLongKeepsLargeOddIntegers` (171) | Ran permanent tests and scratch checks; scratch reused the permanent large-number test; Kotlin read. |

## New problems

None demonstrated within the requested scope. No new `precondition`, `preconditionFailure`, force unwrap, `try!`, `fatalError`, or `@unchecked Sendable` was found in the changes. The new month-name indexing was inspected with its date arithmetic: the derived month is in `1...12`; no reachable out-of-bounds input was identified.

The changes beyond the direct fixes were checked as follows:

- **Collection implementation reuse:** `ModelStringMap` now uses `ModelOrderedMap` internally. Scratch checks preserved key/value alignment, mutation order, and copy isolation. The backing keys remain `[UInt16]`, so the refactor does not reintroduce Swift String canonical-equivalence equality. The existing parity suite also passes.
- **Throwing API propagation:** all current source callers of the two container builders and the grouping APIs were inspected. `LibrarySeriesRoots.swift` propagates errors rather than catching or discarding them. Scratch checks returned empty roots for empty input for all four sources, and the expected standalone-first/group-member order for both Kavita and Stump. No app target exists in this checkout; the package contains only CoreModel and its tests.
- **Regex callers:** every `regexGroups` use was inspected. Current patterns are anchored and their alternatives do not require a rejected shorter match to be retried as a longer whole-input match. Ordinary volume names, generated titles, era labels, and offset timestamps passed.
- **Calendar/date changes:** scratch month/year bounds for New York in March 2024 were `2024-03-01T05:00Z`–`2024-04-01T04:00Z` and `2024-01-01T05:00Z`–`2025-01-01T05:00Z`. Leap-day and ordinary same-year labels passed, alongside the existing timezone tests.
- **Cache:** concurrent first reads returned the same expected index contents; direct nested entry mutation and clearing the entries array invalidated the copied snapshot's cache. The implementation uses a mutex and introduces no detached work.

## Test changes

- Kotlin has **80 tests**. The previous review's **78 faithful portable ports** remain present; **0 were weakened or deleted in this round**, and **0 additional portable tests are missing**. The two unchanged disabled `SuspendRunCatchingRuleTest` stubs represent Kotlin source scanning and the scanner's own test. This round rechecked the changed portable test cases against Kotlin, not every unchanged assertion in all 78 tests.
- Changes to `LibrarySearchMatchesTest.swift`, `LibrarySeriesRootsTest.swift`, and `SwiftParityTests.swift` only add `try` to affected calls. Inputs, assertions, expected values, and test names are unchanged. The seven portable cases in the first two files still correspond to their three and four Kotlin cases. The pre-existing 23 Swift-specific parity tests remain.
- **15 permanent regression tests were added** in `ReviewFindingsTest.swift`; the suite now registers **118 tests**, of which **116 execute and 2 are skipped**.
- Each reported defect has a targeted assertion. Reading the HEAD implementations shows why restoring the old behavior would fail the relevant value/storage assertion or terminate the process on the exception cases. I did **not** revert production files or rerun the old implementation; the coder's claimed before-fix failures are not presented as my execution evidence.
- **Coverage qualifications:** the calendar-construction failure fallback in finding 3 has no dedicated regression test; its removal of the trap was inspected. Finding 4's order assertions are appropriate but are not guaranteed to fail on every run of the old Dictionary/Set implementation, because its iteration order can accidentally match the expected order. Neither qualification is a demonstrated remaining behavior bug.
- Added **9 temporary scratch tests**, covering all ten findings and the adjacent cases listed above, then deleted the scratch file. An initial scratch run used comic-format fixtures whose `kind` was still BOOK and incorrectly expected grouping; both implementations require COMIC. After correcting that reviewer fixture, all nine tests passed. No production or permanent test file was edited.

Commands and final output:

`scripts/kit-test.sh --filter Round2ReviewScratch` — exit 0 after correcting the scratch fixture:

```text
✔ Suite Round2ReviewScratch passed after 0.002 seconds.
✔ Test run with 9 tests in 1 suite passed after 0.002 seconds.
```

`scripts/kit-test.sh` — exit 0, run again after deleting the scratch file:

```text
✔ Test "a format the other filters rule out stays in the counts at zero" passed after 0.002 seconds.
✔ Test "a dimension is counted under the other filters but not its own" passed after 0.002 seconds.
✔ Test "the facet values are unchanged by counting" passed after 0.002 seconds.
✔ Test "unfiltered counts every value once per item" passed after 0.002 seconds.
✔ Suite LibraryFilterFacetCountsTest passed after 0.012 seconds.
✔ Test run with 118 tests in 20 suites passed after 0.013 seconds.
```

Logs: `/tmp/core-model-round2-scratch.log` and `/tmp/core-model-round2-final.log`. `git diff --check` passed with no output. SHA-256 comparison of all 18 reviewed changed/untracked Swift files confirmed that this review left their contents unchanged. Git commands were read-only.

## What was not checked

- No Kotlin/JVM execution or newly generated cross-language JSON fixtures: `kotlinc` is unavailable and `/usr/libexec/java_home -V` reports “Unable to locate a Java Runtime.” Kotlin results above come from source inspection and, for the named historical DST case, the previous review's expected value. This does not claim independent execution of Kotlin's calendar implementation.
- No device/simulator build, Android runtime check, exhaustive timezone-transition sweep, or concurrency sanitizer run. The concurrent scratch test checks returned values, not every possible schedule.
- No new exotic Unicode/date search beyond the original findings' inputs. The previous review's two “To decide” items remain open: Android supplementary-character case ordering and a Swift source-scanning cancellation rule.
- The Kotlin files covered were `DomainModels`, `LibrarySearchMatches`, `LibraryFilters`, `LibraryFilterFacetCounts`, `ReadableFormatSupport`, `RemoteDownloadRequestScope`, `LibrarySeriesRoots`, `ListRules`, `ComicVolumeNames`, `LibraryTagKinds`, `ServerTimestamps`, `ShortDayLabel`, `journal/JournalModels`, and `journal/JournalReadingPace`, focusing on changed behavior and its consumers. Other Kotlin implementation files and unchanged test assertions were not re-audited because they are outside this fix round.

Only `ios/reviews/core-model-round-2.md` is retained as a reviewer-created project file. No production fix is requested by this review. Suggested `../IOS_PORT_PLAN.md` update: “CoreModel findings 1–10 verified fixed in round 2; no new regression demonstrated. Final kit run passes with 118 registered tests (116 executed, two unchanged disabled Kotlin scanner stubs). Kotlin runtime/fixture verification and the previous ‘To decide’ items remain outstanding.” The plan and design system were not edited.
