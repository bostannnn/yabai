# Slice 55 — fix round 2

Fixed the four findings in `library-screens-2.md`. Each finding was reproduced by a failing regression before its production fix. All three requested suites pass offline. This round changes only the files listed below; the two existing reports, Android, design-system files, package dependencies, signing and Git history are unchanged.

## 1. Files created or changed

Paths below are relative to `ios/`. These are this round's edits, not the entire pre-existing uncommitted slice.

| File | Change |
|---|---|
| `YabaiKit/Sources/FeatureLibrary/LibraryFilterSheet.swift` | Read current filters in the pages callback; resolve sort targets to real source tag/location identities; publish the tag inventory for action eligibility updates. |
| `YabaiKit/Sources/FeatureLibrary/tags/LibraryTagsSettingsContent.swift` | Make the task revision observable. |
| `YabaiKit/Sources/FeatureLibrary/LibraryFilterOverviewSections+Views.swift` | Gate each timeline entry's long press by its resolved target. |
| `YabaiKit/Sources/YabaiUI/AppTimeline.swift` | Defaulted per-entry `isLongClickEnabled` predicate; ineligible entries pass nil to `AppValueAction`. |
| `YabaiKit/Sources/YabaiUI/AppSheet.swift` | Content-height sheets measure their full content, constrain their scroll viewport to the parent proposal, and keep header/footer outside it. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens2SearchTagsAddedTests.swift` | Correct one existing test fixture to actually contain Drama, Japan and 1990s, the three values whose actions it asserts. All assertions retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens2Round2Tests.swift` — new | Five regression tests, including the three-case pages test and a mounted Settings page. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryTagSheetOverflowRound2Tests.swift` — new | Mount the actual Japan tag content in the kit sheet at 375 × 667; scroll its native body to the end. |
| `YabaiKit/Tests/YabaiUITests/AppContentSheetRound2Tests.swift` — new | Verify a short content-height sheet retains its intrinsic height. |
| `reviews/library-screens-2-round-2-swift.md` — new | This report. |

Ownership stays in FeatureLibrary for filter/tag semantics and YabaiUI for shared presentation. Reused `libraryTagEntries`, `libraryTagKey`, `textEquals`, `libraryPlaceCountry`, `libraryEraSlot`, the existing filter-facet builders, and `AppValueAction`. The source tag inventory is built once per host context update, rather than rescanning the books for every rendered value's eligibility check.

## 2. Findings, changes and failing-then-passing regressions

### P1 — Exact pages discards later picks

`LibraryFilterSheetState.init` now calls `self.apply(self.filters.copy { $0.pages = range })`. It reads the owner's current state instead of the initializer argument.

Audited the rest of that initializer: this is its only internally constructed, state-changing escaping callback. The other callbacks are supplied by the caller and assigned directly. The nested copy closure now only changes `pages`. The later tag-sheet callbacks read owner properties and do not capture this initializer's filters argument.

`exactPagesPreservesLaterPicks(edit:)` opens with an initial genre, removes it, picks Fantasy, and then changes pages through each of commit, slider release, and Include unknown length. It checks both the owner's filters and the emitted filters, plus the resulting range. This covers losing the later pick and resurrecting a removed opening pick.

```text
Before — library-red.log:
✘ Test exactPagesPreservesLaterPicks(edit:) with 3 test cases failed after 0.125 seconds with 6 issues.
Expectation failed: state.filters.genres == ["Fantasy"]
Expectation failed: emitted.genres == ["Fantasy"]
Observed genres: ["Opening pick"] in all three cases.

After — library-full.log:
✔ Test exactPagesPreservesLaterPicks(edit:) with 3 test cases passed after 1.072 seconds.
```

### P2 — Settings tags misses host updates

Removed `@ObservationIgnored` from `LibraryTagsSettingsState.revision`. The existing view's `.task(id: state.taskRevision)` now observes the key and restarts when items, source or host sortings change. The existing cancellation and stale-computation checks remain.

`mountedSettingsRecomputesHostInputs` keeps the same `NSHostingView` and SwiftUI graph alive, with no store and initially nil sorting. It supplies empty sortings, waits for Japan under New, then supplies a saved Japan → Set in / Asia choice and waits for Japan under sorted Set in. It also supplies new items and switches sources. The test never calls `recompute()`.

```text
Before — library-red.log:
Expectation failed: condition() [four mounted-state waits]
✘ Test mountedSettingsRecomputesHostInputs() failed after 9.640 seconds with 4 issues.

After — library-full.log:
✔ Test mountedSettingsRecomputesHostInputs() passed after 1.122 seconds.
```

### P2 — Grouped Filters values sort nonexistent tags

A single target resolver serves both eligibility and opening. It uses only the selected source's books and their actual `.TAG` / `.LOCATION` entries. An exact real name keeps its action. Otherwise, a country or era pile must resolve to exactly one classified underlying identity; zero or multiple identities produce no action and no sheet. Repeated books carrying the same identity count as one identity. Actual locations retain `.LOCATION`. Where an exact name exists in both fields, the previous exact-location precedence is preserved.

The overview check rows, Find values and facet-page values already pass the optional `tagSortAction` to the kit. The timeline now also gates individual entries, rather than installing one unconditional long press for the whole timeline. An ineligible row passes nil to `AppValueAction`, whose existing plain-button branch installs neither a long-press gesture nor a named Sort tag accessibility action. Action eligibility observes the updated source inventory.

Regressions:

- `groupedValuesSortTheirSingleRealTag`: derive facets from a book tagged 19th century and Tokyo; verify 1800s and Japan; obtain their Find matches; open the sort sheets; verify the real target and one matching book; select About, apply captured writes, and verify those real tags move into About and out of the grouped facets.
- `groupedValuesWithSeveralTagsHaveNoActionButRealValuesKeepIt`: 19th century + 1850s have no 1800s action, Tokyo + Kyoto have no Japan action, and nonexistent values have no action. Direct real values retain actions, including Japan itself when added to a source that also has city tags.
- `groupedLocationPreservesFieldAndIgnoresOtherSources`: Japan resolves to Kavita's Tokyo location across two books, ignores another source's Kyoto tag, loads the two correct books and persists the region under `.LOCATION("Tokyo")`.

```text
Before — library-red.log:
Expectation failed: sheet.target == .init(source: .GRIMMORY, field: .TAG, name: real)
Expectation failed: sheet.books.count == 1 [observed 0]
Expectation failed: updated.kindOf(real) == .THEME
✘ Test groupedValuesSortTheirSingleRealTag() failed after 0.125 seconds with 8 issues.
✘ Test groupedValuesWithSeveralTagsHaveNoActionButRealValuesKeepIt() failed after 0.125 seconds with 6 issues.
✘ Test groupedLocationPreservesFieldAndIgnoresOtherSources() failed after 0.125 seconds with 3 issues.

After — library-full.log:
✔ Test groupedLocationPreservesFieldAndIgnoresOtherSources() passed after 1.012 seconds.
✔ Test groupedValuesSortTheirSingleRealTag() passed after 1.072 seconds.
✔ Test groupedValuesWithSeveralTagsHaveNoActionButRealValuesKeepIt() passed after 1.072 seconds.
```

The first multi-tag test draft used `1800`, which is not an era-pile alias in the existing model; it was corrected to `1850s`. The original red run also reproduced the two-city ambiguity. The final regression additionally checks the derived facets and Find route rather than only supplying display labels.

### P2 — Content-height tag sheet does not scroll

The `.content` branch now owns a `ScrollView`. It measures the body's full intrinsic height independently of its viewport, uses that height as the ideal/maximum body height, and lets the available parent height constrain the viewport. The header and any primary action retain their natural height outside the scroller. The requested detent uses header + full body + footer, so an initially small presentation can grow without a measurement feedback loop. Other sheet policies retain their existing scrolling choices.

`japanSheetFitsCompactContainerAndScrollsToLastAction` mounts the actual `LibraryTagSortContent` for Japan / Asia, with five books and Filter by it, inside `AppSheetLayout(height: .content)` at 375 × 667. It checks the sheet fits, finds the actual `NSScrollView`, verifies its document exceeds the viewport, scrolls that document to the end containing the final action, and verifies the header's allocated height is retained.

`shortSheetKeepsIntrinsicHeight` compares the mounted sheet with the intrinsic header + short content layout. It remains 104 points tall inside a 667-point container.

```text
Before — sheet-red.log:
Expectation failed: geometry.size.height <= 667
  geometry.size.height → 925.0
Expectation failed: tagSheetScrolls(mount.host).first
  tagSheetScrolls(mount.host) → []
✘ Test japanSheetFitsCompactContainerAndScrollsToLastAction() failed after 0.120 seconds with 2 issues.
Short sheet: height=104.0, intrinsic=104.0
✔ Test shortSheetKeepsIntrinsicHeight() passed after 0.102 seconds.

After — library-full.log / ui-full.log:
Japan sheet: height=667.0, document=857.0, visible=599.0, reachedBottom=true
✔ Test japanSheetFitsCompactContainerAndScrollsToLastAction() passed after 1.010 seconds.
Short sheet: height=104.0, intrinsic=104.0
```

## 3. Kotlin coverage and test accounting

Relevant counterparts inspected:

- `feature/library/.../LibraryFilterSheet.kt` and `LibraryPagesFilterSection.kt`: current-state copy and range callback paths.
- `feature/library/.../tags/LibraryTagsSettingsContent.kt`: `produceState` keyed by items, source and sorting.
- `feature/library/.../LibraryFilterOverviewSections.kt`: country/city and era-pile presentation.
- `feature/library/.../tags/LibraryTagSortSheet.kt`: real tag/location lookup, write identity and constrained scrolling body.

This is a fix round, not another module port. No new Kotlin file or test was ported. The review's inventory remains **227 Kotlin unit tests in 40 files and 16 instrumentation tests in seven files**; slice 55 owns five adapted `LibraryBrowseOptionsSelectorTest` cases, all retained. The other module files/tests remain with their existing slices and were not re-audited wholesale in this four-finding fix round.

Added **seven Swift test functions**, with **nine cases** when the three page-edit arguments are counted separately. No regression is skipped. Existing assertions were not removed or weakened; the one older long-press fixture was corrected to contain its asserted tags.

| Required suite | Registered | Executed / passed | Existing skips |
|---|---:|---:|---:|
| FeatureLibraryTests | 344 | 342 | 2 |
| YabaiUITests | 127 | 127 | 0 |
| FeatureLibraryShelvesTests | 53 | 50 | 3 |

The two library skips require device-only lazy-grid UI checks. The three shelves skips are the previously documented Kotlin text mismatches. None was added or changed here.

## 4. Deviations, questions and design-system handoff

The grouped-value policy is the explicit decision in this brief. Kotlin currently has no Filters long press for grouped values; this extends the existing design-system requirement, not a claim of Kotlin gesture parity. No other intentional behavior deviation was introduced. No unresolved product question remains for these four findings.

The reviewer should update `docs/design/system/project/components/LibraryTags/README.md` and the relevant Filters guidance to say:

> A long press or Sort tag accessibility action on a real tag opens that tag's sheet. A grouped country or time pile exposes that action only when it represents exactly one underlying tag or location among the current source's books. Resolve to that original name and field; never save the display label as a new tag. If several identities contribute, expose neither action. A value that is itself a real tag retains its action. Repeated books with the same tag do not make it ambiguous.

The iPhone sheets section of `project/layout.md` and the Tags sheet guidance should also say:

> A content-height sheet keeps its intrinsic height while it fits. When taller than the available container, its body scrolls within that height; the header and any primary footer action stay outside the scroller. This policy belongs to the kit and applies to all content-height sheets.

No design token or generated file needs changing. No design-system file was edited.

No new iOS-only API was introduced. The new implementation uses shared SwiftUI geometry observation and ScrollView. Native iPhone detent limits, safe areas/keyboard interaction, touch long press and VoiceOver execution were not run. The Mac regression proves the finite-container layout and native scroll-to-end path, not an iPhone screenshot or a tap on the final action. An exploratory Mac accessibility-tree probe exposed no SwiftUI children; it was removed rather than retained as a vacuous assertion. Absence of the named accessibility action is established by the nil-action owner tests plus the kit's existing branch wiring, not by native VoiceOver automation.

## 5. Commands and final output

All package test commands used `scripts/kit-test.sh --disable-automatic-resolution` and the existing `.build` resolution/checkouts. No package fetch, bare `swift test`, simulator build, Android execution, commit or branch operation was performed.

Logs are under `YabaiKit/.build/slice55-round2/`. Red runs intentionally exited with test failure:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests.LibraryScreens2Round2Tests
✘ Suite LibraryScreens2Round2Tests failed after 9.641 seconds with 27 issues.
✘ Test run with 5 tests in 1 suite failed after 9.641 seconds with 27 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter 'LibraryTagSheetOverflowRound2Tests|AppContentSheetRound2Tests'
✔ Test run with 1 test in 1 suite passed after 0.102 seconds.
✘ Test run with 1 test in 1 suite failed after 0.120 seconds with 2 issues.
```

Final required runs:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 2.227 seconds.
✔ Suite LibraryScreenTopContentTest passed after 2.230 seconds.
✔ Test run with 344 tests in 62 suites passed after 2.231 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.007 seconds.
✔ Suite ComponentRenderTest passed after 0.753 seconds.
✔ Test run with 127 tests in 21 suites passed after 0.753 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Suite LibraryShelvesZoneActionsTest passed after 0.037 seconds.
✔ Suite LibraryShelvesScreensAddedTests passed after 0.109 seconds.
✔ Test run with 53 tests in 11 suites passed after 0.110 seconds.
Exit 0

git diff --check
(no output; exit 0)
```

Intermediate runs used the same offline flags: focused first-green/library-green checks, the removed accessibility diagnostic, and target runs before the final tag-inventory reuse and preservation of short-content horizontal alignment. The initial regression draft also had a Swift initializer-argument-order compile error, corrected before the recorded red run. The intermediate group test failure was the `1800` fixture issue noted above. Final logs show only the existing ZIPFoundation watchOS-version manifest deprecation, with no warnings in the changed targets.

## 6. What `../IOS_PORT_PLAN.md` should now say

Record slice 55's four review findings as fixed, with seven new regression functions / nine cases, the red-then-green evidence, and passing targeted counts **344 / 127 / 53** (existing skips **2 / 0 / 3**). Record the single-identity grouped-value rule and shared content-sheet overflow policy for the design-system update.

Keep the original slice's remaining integration and phone-validation work unchanged. These runs do not establish native iPhone parity or replace the existing full-package validation gate in the reviewing environment. Do not mark those gates complete from this fix round. The plan was not edited.
