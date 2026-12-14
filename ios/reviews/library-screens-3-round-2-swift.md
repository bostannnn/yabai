# Slice 56 — library screens part 3, fix round 2

2026-12-11. Fixed exactly the five findings in `library-screens-3.md`. All four behavior findings were reproduced by failing regression tests before their behavior fixes. Added a focused typography source regression as well. The three required offline Mac suites pass. No simulator, Android execution or phone parity is claimed.

## 1. Files created or changed

Paths are relative to `ios/`. These are this round's changes, on top of the existing uncommitted slice.

Changed:

- `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift`: compare effective option values before resetting scroll; reopen the search lifecycle on open-browser updates and expose `opened()`.
- `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelfItemsSheet+Views.swift`: call `opened()` on appearance.
- `YabaiKit/Sources/FeatureLibrary/LibrarySeriesPage.swift`: host-supplied reading-time value; conditional header and navigation-name fallback.
- `YabaiKit/Sources/FeatureLibrary/LibraryExpandableText.swift`: use `bodyMedium` directly.
- `YabaiKit/Sources/FeatureLibrary/LibraryBookPage+Views.swift`: name the existing book-title style in `LibraryBookPageMetrics` next to the view.

Created:

- `YabaiKit/Tests/FeatureLibraryShelvesTests/LibraryScreens3Round2Tests.swift`: four regressions.
- `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens3Round2Tests.swift`: two behavior regressions and one typography source regression.
- `reviews/library-screens-3-round-2-swift.md`: this report.

Neither existing report was edited. No existing test was edited. No changes to YabaiUI, tracked slice-54/55 source changes, the app shell, Android, dependencies, generated files, design docs, port plan, signing, branches or commits. The initial six-file tracked diff remains 29 insertions / 18 deletions; this round's source edits are in files already untracked when the session began.

## 2. Kotlin files covered

`S` = `feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/`; `L` = `feature/library/src/main/java/com/example/unifiedreader/feature/library/`.

| Finding | Kotlin behavior checked |
|---|---|
| 1 | `S/LibraryShelfItemsSheet.kt:174–177`: scroll effect keys are kind, query, effective sort, layout, sanitized cell size. `S/LibraryShelfBrowserOptions.kt:118–125`: selecting an option writes its value. |
| 2 | `S/LibraryShelfBrowserTopBar.kt:20–28`: search is keyed by browse context and browser-open state. |
| 3 | `app/src/main/java/com/example/unifiedreader/LibraryRoute.kt:230–236,310–322`: journal estimate is supplied by the route for the current issue/progress. `L/LibraryReadingCard.kt:198–224`: series card forwards the estimate. |
| 4 | `LibraryRoute.kt:223–229,458–467`: no large header for a nonblank search query. |
| 5 | `L/LibraryExpandableText.kt:37–39`: 14/20 description style. `L/LibraryBookPage.kt:312–315`: 30/34/500 book-title style. |

This is a scoped fix round, not a new module port or whole-module re-audit. Other Kotlin branches and the original slice's remaining files were left unchanged because they are outside these five findings. Kotlin results are established from the checked-in source; no Gradle run or new JSON fixture export was performed.

## 3. Tests and each finding's evidence

Independent inventory of Kotlin `@Test` declarations: library **227 unit / 16 instrumentation**, shelves **30 unit / 10 instrumentation**, covers **17 unit / 0 instrumentation**. The original slice's five assigned instrumentation ports remain unchanged: the review classified three as faithful owner-level adaptations and two as weakened adaptations. This round adds no new Kotlin test ports and does not claim to resolve those separate native-UI coverage limitations.

Added **seven tests**: six behavior regressions and one typography source regression. The initial red run had five behavior test methods covering all four behavior findings; a further test covers mount/overlay lifecycle behavior. No new skips.

### 1. P2 — Reselecting the current shelf option

`selectOption` snapshots effective `sortMode` and `showsList`, applies the selected option, recomputes entries and resets only if either value changed. Other scroll keys keep their existing paths: kind, query and sanitized grid size. Options still synchronize and dismiss through the existing controls.

`reselectingCurrentSortMustKeepScrollPosition` uses 60 books, visible indices 31–33 and offset 1400. Last read preserves the reset serial, visible indices and scrolled state; changing to Title resets them. `reselectingCurrentListLayoutMustKeepScrollPosition` checks the same for List, followed by a real change to Grid.

Observed red values: sort reset serial 0 → 1; list 1 → 2; both cleared visible indices and scrolled state. Exact test output:

```text
✘ Test reselectingCurrentSortMustKeepScrollPosition() failed after 0.022 seconds with 4 issues.
✘ Test reselectingCurrentListLayoutMustKeepScrollPosition() failed after 0.009 seconds with 4 issues.
✔ Test reselectingCurrentSortMustKeepScrollPosition() passed after 0.017 seconds.
✔ Test reselectingCurrentListLayoutMustKeepScrollPosition() passed after 0.017 seconds.
```

### 2. P2 — Retained See all search lifecycle

`opened()` sets the existing search owner to open in the current context. Both `update(...)` and the browser view's `onAppear` call it. `closed()` remains the actual close transition; disappearance still only disposes viewport work. Repeated appearance/update while already open therefore preserves an active query across an overlaid search panel.

`closingReopenedRetainedBrowserMustClearQueryAgain` runs alpha → close → update/reopen → metro → close. Red: the second close retained `metro`, showing one book instead of two. Green: both closes clear the query and restore both books. The additional `mountReopensSearchWithoutClearingAnOpenQuery` exercises `opened()`, disposal for an overlay, repeated appearance and open-browser update, then verifies the final close clears the query. It tests the owner event wired by `onAppear`, not native mount delivery.

```text
✘ Test closingReopenedRetainedBrowserMustClearQueryAgain() failed after 0.022 seconds with 3 issues.
✔ Test closingReopenedRetainedBrowserMustClearQueryAgain() passed after 0.017 seconds.
✔ Test mountReopensSearchWithoutClearingAnOpenQuery() passed after 0.396 seconds.
```

### 3. P2 — Series reading-time estimate

`LibrarySeriesPageState` exposes observable `timeLeftMillis: Int64?`, with a default-nil argument on its public initializer and coherent `update(...)`. `LibrarySeriesPageTopContent` forwards it to the existing `LibrarySeriesReadingCard`. `LibrarySeriesPage(state:)` uses that owner. Line 46 supplies the estimate for the current issue; there is no journal import or computation in the feature. Updating without an estimate clears it, preventing the previous issue's estimate from leaking into the next snapshot; hosts should pass the estimate with each coherent update or set the observable value when it arrives.

`seriesPageForwardsCurrentIssueReadingTimeEstimate` inspects the actual series card composed in the top-content view and its underlying reading-card label. The red run had the public storage/initializer seam in place but no forwarding, so it compiled and failed the displayed-label assertion, rather than failing on a missing API. At 40% with 25 minutes supplied, the assertion requires `40% · 25 min left`. Nil requires `40%`; later updates also verify `40% · 10 min left` and clearing to `40%`.

```text
✘ Test seriesPageForwardsCurrentIssueReadingTimeEstimate() recorded an issue at LibraryScreens3Round2Tests.swift:33:5: Expectation failed: try barLabel(state) == "40% · 25 min left"
✘ Test seriesPageForwardsCurrentIssueReadingTimeEstimate() failed after 0.003 seconds with 1 issue.
✔ Test seriesPageForwardsCurrentIssueReadingTimeEstimate() passed after 0.002 seconds.
```

The original red log's line numbers precede the later typography test addition.

### 4. P2 — Series header during search

`configure` creates a header only when the Kotlin-compatible trimmed query is empty. `navigationTitle` shows the series name whenever there is no content header, even if the previous viewport report still says the title was visible. Blank-query behavior remains the original content-title/scroll-to-bar behavior.

`activeSeriesSearchHidesHeaderAndKeepsNavigationName` starts with Neon Ronin's header visible, applies `second`, requires a nil header and the name in the bar, clears the query and checks the restored title and `1 issue · 1 in progress` summary. It also checks the normal scrolled bar name and a whitespace-only query.

```text
✘ Test activeSeriesSearchHidesHeaderAndKeepsNavigationName() failed after 0.002 seconds with 2 issues.
✔ Test activeSeriesSearchHidesHeaderAndKeepsNavigationName() passed after 0.001 seconds.
```

Red assertions were `screen.input.header == nil` and `state.navigationTitle == "Neon Ronin"`; actual header was non-nil and navigation title nil.

### 5. P3 — Typography ownership

The description uses `DesignTokens.Typography.bodyMedium` without adjustment. The book view uses `LibraryBookPageMetrics.titleStyle`, declared next to it, retaining exactly size 30, line height 34 and weight 500 as requested. No generated token was edited.

`bookTypographyUsesTokenOrNamedBookPageStyle` closes the review's source-scan gap: it rejects `.adjusted(...)` in the description or book-top drawing code and requires the named book-page style. This check was added after the initial behavior fixes; to verify its red phase, the two original inline declarations were temporarily restored, the test was run and failed, then the final fixes were reapplied. The named metrics declaration alone does not satisfy the test if the view still uses the inline override.

```text
✘ Test bookTypographyUsesTokenOrNamedBookPageStyle() failed after 0.001 seconds with 3 issues.
✔ Test bookTypographyUsesTokenOrNamedBookPageStyle() passed after 1.381 seconds.
```

### Existing skips retained

- Library: `grid_library_loading_state_uses_grid_skeleton_device` and `readyEmptyTopContentContractDoesNotLeaveDelayedGridShift_device` still require iPhone UI automation.
- Shelves: `readingCardDetailsOpensTheBookPage`, `loading_transition_does_not_show_stale_shelves_for_new_browse_context`, and `reading_card_shows_issue_title_and_page` retain the documented stale Kotlin text-assertion skips.

## 4. Deviations, questions and design-system handoff

No new behavior deviation from Kotlin is intended. No remaining question blocks these five fixes.

The design system should gain a **book-title** style with **30-point size, 34-point line height, weight 500**, using the existing book/comic typeface selection. Until that is added by its owner and tokens are regenerated, `LibraryBookPageMetrics.titleStyle` is the explicit scoped exception requested in this brief. Description typography already uses the correct body-medium token.

The series guidelines should state that an applied nonblank series search hides the large title/summary header and the navigation bar retains the series name; clearing the query restores the usual title/scroll behavior. See all's query lifecycle should explicitly reopen on route mount/reuse, preserve the query across overlays and shelf tabs, and clear on every actual route close. Existing plan/design questions in the earlier reports remain unchanged.

No new iOS-only APIs were introduced; `onAppear` is shared SwiftUI. The prior UIKit edge-back and native presentation code was not changed or executed here. No simulator build, Android execution, device gestures, toolbar transition automation, Dynamic Type or VoiceOver validation was performed. The required Mac suites and owner/view-composition tests do not establish phone parity.

## 5. Commands and final output

Every Swift invocation used `scripts/kit-test.sh --disable-automatic-resolution`. Dependencies resolved from the existing `.build` checkout; no fetch was run. The only build warning was the existing ZIPFoundation manifest's deprecated watchOS v4 deployment target.

Red behavior run, log `/tmp/slice56-round2-red.log`:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Screens3Round2Tests
✘ Test run with 2 tests in 1 suite failed after 0.003 seconds with 3 issues.
✘ Test run with 3 tests in 1 suite failed after 0.022 seconds with 11 issues.
Exit 1
```

Initial green regression run, log `/tmp/slice56-round2-green.log`:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Screens3Round2Tests
✔ Test run with 2 tests in 1 suite passed after 0.002 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.017 seconds.
Exit 0
```

Typography red run, log `/tmp/slice56-round2-typography-red.log`:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter bookTypographyUsesTokenOrNamedBookPageStyle
✘ Test run with 1 test in 1 suite failed after 0.001 seconds with 3 issues.
Exit 1
```

Final required results:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 367 tests in 68 suites passed after 2.119 seconds.
Exit 0; 365 executed, 2 existing skips.
Log: /tmp/slice56-round2-library.log

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test run with 68 tests in 15 suites passed after 0.404 seconds.
Exit 0; 65 executed, 3 existing skips.
Log: /tmp/slice56-round2-shelves.log

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 127 tests in 21 suites passed after 0.761 seconds.
Exit 0; all executed.
Log: /tmp/slice56-round2-ui.log
```

Library was also run before adding the typography test: 366 tests passed after 2.465 seconds. Shelves/UI final results are for the same final production sources; the later temporary typography reversion was fully restored and the library suite rerun with the additional source test.

Other commands: `git status --short`, `git diff HEAD`, `git diff --stat`, `git diff --check`, scoped reads/searches, Python Kotlin test inventory and typography source assertions. `rg` is unavailable; scoped standard tools were used. `git diff --check` exited 0 with no output. The typography assertions printed:

```text
Typography check passed: bodyMedium directly; 30/34/500 named book-page style; no inline override in book top view.
```

## 6. What IOS_PORT_PLAN.md should now say

Record slice 56 as **implemented, all five review findings fixed in round 2, required Mac suites passing; awaiting reviewer acceptance and phone validation**. Counts: FeatureLibraryTests 367, FeatureLibraryShelvesTests 68, YabaiUITests 127, with the five existing skips retained. Seven regression tests were added in this round.

For line 46, add the current-issue `LibrarySeriesPageState.timeLeftMillis` input (public initializer and coherent update), supplied by the host's journal calculation. Record `opened()` on browser mount/open update and `closed()` on actual route removal; overlays only dispose viewport work. Keep line 59 and the existing phone-validation gate unchanged. Add the book-title token and series-search header wording to the design-system follow-up. This session did not edit the plan or design system.
