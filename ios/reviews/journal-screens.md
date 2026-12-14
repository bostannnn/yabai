# Slice 58 review — Journal screens

Three findings: two P2 and one P3. The three requested test targets pass. No production source or existing test was changed. The temporary review tests were run and deleted.

Paths beginning `J/` below mean `../feature/journal/src/main/java/com/example/unifiedreader/feature/journal/`, relative to `ios/`. Swift paths are relative to `ios/`. Kotlin results below are established from the source; Android/Compose was not run.

## Findings

### 1. P2 — Retain the overview computation instead of rebuilding it for every calendar cell

- **Swift:** `YabaiKit/Sources/FeatureJournal/JournalStatsContent.swift:52`, `:57`; `YabaiKit/Sources/FeatureJournal/JournalStatsCalendars+Views.swift:41`, `:52`.
- **Kotlin:** `J/JournalStatsContent.kt:106–112`; `J/JournalStatsCalendars.kt:98–99`, `:113–116`.
- **Input:** select Year for 2026 with 365 ordinary half-hour sessions across 52 books, one session per day.
- **Kotlin result:** `remember(snapshot, period, selected, sourceOrder)` computes the overview once for these inputs. The calendar remembers its day lookup from that overview and shares it between the twelve months.
- **Swift result:** `overview` is an uncached computed property. Every nonblank calendar cell calls `computePeriodOverview` again, rebuilding statistics, activity days, time buckets and facets for the entire year. There are 365 such calls, plus the month maximum calculations and the other panels' reads, all on the main actor. `reading` likewise recomputes its overview and reading model on each access.
- **Verification: ran** `yearCalendarOverviewRecomputationCost` in the temporary `Slice58ReviewScratchTest`. The exact production day-lookup expression over all 365 cells took **3.152072375 s**; computing one overview and performing the same lookups took **0.014146042 s**, with identical results. This measures the cell lookup workload in the Mac debug test build, not a phone render or Kotlin runtime timing. The repeated work itself is visible directly in the production call sites.
- **Required correction:** retain the derived overview for the Kotlin input keys and reuse its day lookup/maximum and reading model. A calendar cell or disclosure redraw must not rebuild the period. This also follows the brief's requirement that views bind to the ported models and the architecture rule against heavy presentation recomputation during drawing.

### 2. P2 — Refresh a retained clock owner when its view task restarts

- **Swift:** `YabaiKit/Sources/FeatureJournal/JournalCurrentTime+Views.swift:11–17`; `YabaiKit/Sources/FeatureJournal/JournalScreen.swift:25–26`; `YabaiKit/Sources/FeatureJournal/JournalStatsContent.swift:56`.
- **Kotlin:** `J/JournalCurrentTime.kt:14–21`; `J/JournalStatsContent.kt:87–91` and `:224–227` (current-period navigation).
- **Input:** retain the Journal owner as the documented host seam requests. Leave its view at **31 October 2026, 23:59**, cancelling the view task, then re-enter with the same owner at **1 November, 09:00**, in `America/New_York`. The saved selected month is October.
- **Kotlin result:** re-entering the composition initializes the non-saveable `now` from the current clock; the saved selected month remains October, and Next can navigate to November. While continuously composed, the existing effect updates at midnight.
- **Swift result:** only the owner's initializer initializes `now`. Restarting `run()` calculates the next delay from the actual clock but does not publish that clock value before sleeping. `now` remains 31 October, Next stays disabled, and the next attempted refresh is **15 hours later**. The today ring and time-relative summary also use the old value. The same issue occurs if an owner is created before midnight and first mounted after midnight.
- **Verification: ran** `retainedClockReentryAcrossMonthBoundary` with an injected clock and cancelling sleep. It observed both requested delays (`60,000` and `54,000,000` ms), the stale `now`, and `canNext == false`. A fresh clock owner with the same saved period had `canNext == true`. This exercises the owner lifecycle directly; native tab switching was not run.
- **Required correction:** reconcile the current local day before scheduling the next sleep on entry/re-entry, preserving Kotlin's avoidance of an unnecessary first-frame update when the initial day is already current. Alternatively, the view must own a fresh clock per composition lifetime; the current retained-owner contract does not do that.

### 3. P3 — Reset What you read's expansion when the panel leaves the composition

- **Swift:** `YabaiKit/Sources/FeatureJournal/JournalStatsContent.swift:86–90`, `:104–106`.
- **Kotlin:** `J/JournalWhatYouRead.kt:67–71`; `J/JournalLayout.kt:42–56`; `J/JournalStatsContent.kt:241–254`, `:279–280` (group/row item keys).
- **Input:** January 2026 has nine substantial reads, one of them finished, plus one short visit. Open Show all and the short-visits disclosure; switch Month → Year → Month. The selected year is also 2026, so both period starts are 1 January. The finished book keeps the `Books-0` lazy item present in Year, where it draws Finished instead of What you read.
- **Kotlin result:** the What you read branch, including its two `rememberSaveable` calls, leaves that item when Year draws Finished. Returning to Month initializes both flags to false. The reading preview is collapsed (eight rows on Android; six is the explicitly approved iPhone adaptation), and short visits are hidden.
- **Swift result:** the flags live permanently in `JournalScreenSavedState`; `selectYear` resets them only if the selected timestamp changes. January and its year share a timestamp, so both remain true: all nine reads and the short visit stay expanded. Other months reset on the same round trip, making this inconsistent by month.
- **Verification: ran** `januaryExpansionSurvivesYearRoundTrip` with those sessions and the finish event. It verified the nine reads, one short visit, one finished item in Year, absence of the What you read slot in Year, and both flags still true on return. Kotlin disposal behavior was checked by source inspection, not by running Compose.
- **Required correction:** give the expansion state the panel's lifetime as well as its period-start key, including resets when that panel ceases to be present.

## Tests and assertion fidelity

The current Kotlin module has **88 unit tests**: OverviewModel 10, StateComputer 36, FinishedLists 2, Layout 4, SourceOrder 3, Finishes 13, RatingEditor 10, ReadingModel 10. All 88 display names have Swift counterparts. Those pre-existing tests are unchanged in this slice. I verified their inventory and ran them with the target; I did not repeat slice 20/62's assertion-by-assertion review of all 88.

The **five instrumentation tests** are all present under their original names in `JournalRatingEditorComposeTest.swift`. All five are **adapted behavioral ports**, none missing or disabled. Rating/value/history assertions survive; native event delivery, rendered-text presence and attachment to accessibility nodes are replaced by direct owner/helper assertions. They must not be described as five native SwiftUI interaction tests.

| Kotlin test | Swift adaptation and assertions |
|---|---|
| `selectingFourAndHalfStarsCommitsReliably` | Original 0.86-relative tap, expressed in the 254-point row, drives preview/release. Retains rating 9, history `[9]`, `Rated 4.5` and its description. Visible text existence becomes a feedback-string assertion. |
| `draggingAcrossStarGuttersPreviewsAndCommitsFinalRating` | Original down/move/gutter coordinates drive preview; retains `Selecting 4.5`, nil committed rating and empty history before release, then 9, `[9]` and `Rated 4.5`. Actual gesture routing is not exercised. |
| `tappingSelectedRatingAgainClearsRatingWithoutSeparateButton` | Preview plus no-slop release retains nil, `[nil]` and `No rating`. |
| `accessibilityActionsExposeHalfStarChoicesAndClear` | Reads the action values used by the view, selects 4.5, then clears. Retains all ten labels, conditional Clear and state results. Android's Boolean `action() == true` assertion has no counterpart because the Swift action is Void; its resulting state is still asserted. Does not inspect the SwiftUI accessibility tree. |
| `accessibilityClickClearsSelectedRatingWhenHintIsExposed` | Calls the owner method wired to the default action; retains the clear hint, nil rating and `[nil]`. Does not deliver a VoiceOver action. |

Thus, for newly required cases: **5 adapted, 0 missing, 0 disabled, 0 dropped behavioral outcomes**; all 5 have reduced native-UI coverage inherent in the documented Mac adaptation. The existing added tests also cover owner state, save/clear, close outcomes, cancellation, entrance timings and renders: **17 owner tests and 5 render test functions** (one parameterized).

Three temporary review tests were added and removed. They assert the observed mismatches/workload, so their passing result confirms reproduction rather than a fix. The expansion test was additionally rerun with a finished book to keep `Books-0` present across the scope switch.

## Scope checked

Read all 15 requested Kotlin screen/state files and their Swift counterparts: `JournalScreen`, `JournalStatsContent`, `JournalStatsDashboard`, `JournalStatsSections`, `JournalStatsCalendars`, `JournalWhatYouRead`, `JournalSheet`, `JournalGridLayouts`, `JournalFinishedShelves`, `JournalFinishedLists`, `JournalRatingEditor`, `JournalReviewState`, `JournalCoverArt`, `JournalCurrentTime`, `JournalFinishedScreen`. Also read `JournalRatingEditorComposeTest`, the new Swift tests, the changed/new kit components, the coder's two-session report, the relevant port decisions and design/parity documents. Read `ReaderFinishedHost.kt` to check the Finished save predicate, raw-note policy and callback ordering.

- Checked period selection/clamping/saving, midnight tick, page stack and missing-item handling, review input-key resets, immediate rating saves and item-note focus/disposal saves. Findings above identify the state/effect differences demonstrated in this review.
- Checked the summary figures and order, chart labels/highlights, calendar cells/heat, read/time/page labels, shelf ordering and limits, rating aggregation, Most read and finished-list content against the Kotlin and existing models. No additional numeric mismatch was established.
- Finished owner tests cover rating save/clear, untouched/cleared notes, save-before-outcome ordering and one final callback. The convenience sheet connects native `onDismiss` to `didDismiss`; a custom host still must call `didDismiss` on final removal, as the coder's seam explicitly documents. No note-loss finding was established in the exercised owner paths.
- Phone mapping uses no top buttons or Journal title; half-to-full day sheets through the kit; centred Finished content with the 96-point cover, conditional Up next and the appropriate buttons. Inspected all ten generated smoke PNGs. They are content renders, not proof of native modal behavior.
- Tablet drawing exclusions match the brief: wider headers/summary/grid/Most read, minute text in calendar cells, four-month rows, and Finished Beside/Card forms. Pure grid, calendar-column and card-threshold functions remain. No requested phone branch was intentionally omitted.
- `Package.swift` adds exactly `FeatureJournal → FeatureLibrary` and `FeatureJournal → YabaiUI`. No new package, target or dependency edge beyond those two.
- Line 46 has `JournalScreenState`, `JournalScreen`, saved values, cover environments, save/delete/open callbacks, `JournalFinishedState`, `JournalFinishedScreen`, `journalFinishedSheet` and close outcomes. Line 59 has finished-list values/views, cover callback, Delete and Done callbacks; presentation/outside-dismiss routing remains the host's responsibility. Actual hosts/routes remain out of scope.
- Rule tests pass. No new feature literal font sizes, SF Symbols, direct `.sheet`/`.alert`, force traps, `@unchecked Sendable` or detached tasks were found. New asynchronous work is awaited from view tasks; owner methods propagate sleep errors/cancellation and do not continue their loops after cancellation. Empty catches occur at the terminal view-task boundary.
- New iOS-only usage is `AppSheetNavigation`'s `.toolbarVisibility(.hidden, for: .navigationBar)`, guarded by `#if os(iOS)`. Existing kit sheet, focus/keyboard, image-loading and native modal APIs remain their owners' responsibility.

## Commands and final output

All package test commands used the existing offline `.build` resolution. No full-suite or simulator command was run.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test run with 134 tests in 14 suites passed after 1.074 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 127 tests in 21 suites passed after 0.838 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 367 tests in 68 suites passed after 2.126 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter Slice58ReviewScratchTest
OVERVIEW: 365 sessions, 52 books; production year cell lookups=3.152072375 seconds; one overview plus same lookups=0.014146042 seconds
✔ Test run with 3 tests in 1 suite passed after 3.185 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter Slice58ReviewScratchTest.januaryExpansionSurvivesYearRoundTrip
EXPANSION: January -> Year -> January preserves showAll=true, showOpened=true after panel was removed
✔ Test run with 1 test in 1 suite passed after 0.005 seconds.

git diff --check
(no output; exit 0)
```

Logs: `/tmp/slice58-journal.log`, `/tmp/slice58-ui.log`, `/tmp/slice58-library.log`, `/tmp/slice58-scratch-final.log`, `/tmp/slice58-expansion.log`. Requested-target runs emitted only the existing ZIPFoundation watchOS `.v4` manifest deprecation, with no changed-target warnings. The first scratch version had a mutable-capture warning; the final scratch version used a main-actor clock box and did not have that warning.

Other commands were read-only `git status --short`, `git diff HEAD`, scoped file reads/searches and test-name inventory. `rg` is unavailable, so searches used `grep`/scoped Python. Images were inspected with `view_image`.

## Not checked

No Android execution, simulator build or physical-phone test. In particular, native sheet detents/dismissal, hidden-bar interactive Back, removal-confirmation presentation timing, VoiceOver attachment/order, gesture cancellation/hit testing, haptics, keyboard focus, large Dynamic Type, safe-area/tab-bar placement, and remote cover loading remain unverified. No new parity fixture generation or release-build/phone performance profiling was done. Existing unit-test parity was not re-audited in full. `Cover/README.md` named in the brief does not exist in this checkout; its directory contains `preview.html`.

The user's reported successful full suite outside the sandbox was not rerun or independently verified here. Nothing in this review establishes delivery through the app/reader/list hosts.

## Files and plan handoff

- **Created:** `ios/reviews/journal-screens.md` only. Scratch tests were deleted. Sources, existing tests and the coder's report were left unchanged; tests regenerated ignored `.build` artifacts.
- **Kotlin omissions:** none of the 15 requested files were omitted from the screen review. Tablet drawing remains deliberately unported; existing logic and Android-only mechanisms were not changed.
- **Behavioral deviations/questions:** fix findings 1–3. The six-row phone preview is explicitly authorized and is not a finding. No decision or permission is needed to address the reproduced issues.
- **`../IOS_PORT_PLAN.md` should say:** slice 58 reviewed, **fix round required (2 P2, 1 P3)**; 134 Journal, 127 UI and 367 Library tests pass offline. Record the separately reported outside-sandbox full-suite pass as such. Keep phone acceptance and line-46/59 host integration open. Preserve the coder's kit/design-system documentation follow-ups; this review did not edit the plan or design system.
