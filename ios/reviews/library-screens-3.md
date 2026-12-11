# Slice 56 review — library screens, part 3

Reviewed 2026-12-11 against the working-tree changes and the Kotlin in this checkout. **Changes requested: four behavior/seam findings and one typography-rule finding.** The three required existing test suites pass. No production source or existing test was edited.

Paths below are relative to the repository root unless they start with `YabaiKit/`, which is relative to `ios/`. `L` means `feature/library/src/main/java/com/example/unifiedreader/feature/library/`; `S` means `feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/`.

## Findings, most severe first

### 1. P2 — Selecting the current shelf option sends the user back to the top

- **Swift:** `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift:113–128`; `LibraryShelfItemsSheet+Views.swift:50` executes the resulting scroll command.
- **Kotlin:** `S/LibraryShelfItemsSheet.kt:174–177`, `S/LibraryShelfBrowserOptions.kt:118–125`.
- **Input:** a 60-book In progress shelf, scrolled to entries 31–33 at offset 1400; open options and tap the already-selected Last read. The same problem occurs in List when selecting List again.
- **Kotlin result:** the selected value and the `LaunchedEffect(kind, searchQuery, sortMode, showListView, sanitizedGridCellSizeDp)` keys do not change; the scroll position remains.
- **Swift result:** `selectOption` unconditionally calls `resetScroll`. The reset serial increments, visible indices become empty, `scrolled` becomes false, and the mounted view scrolls to the top. The user loses their place despite changing no option.
- **Evidence:** ran `reselectingCurrentSortMustKeepScrollPosition` and `reselectingCurrentListLayoutMustKeepScrollPosition` in a temporary shelves test file. Both failed. Sort reset changed from 0 to 1; list reset changed from 1 to 2. Kotlin result is established by source inspection, not an Android run.
- **Correction:** reset only when the effective sort/layout changes, using the same key semantics as Kotlin.

### 2. P2 — A retained See all owner does not reopen its search lifecycle

- **Swift:** `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift:84–96,112`; `LibraryShelfBrowserTopBar.swift:25–27`.
- **Kotlin:** `S/LibraryShelfBrowserTopBar.kt:20–28` (`rememberSaveable(browseContextKey, browserKind != null)`).
- **Input:** retain the browser owner as the supplied host instructions permit. Search for `alpha`, call `closed()`, push it again in the same context and call `update(...)`, search for `metro`, then call `closed()` again.
- **Kotlin result:** opening and closing change the open-state key each time; the query clears on both closes.
- **Swift result:** the first close clears the query and sets `search.isOpen = false`. Neither mounting the browser nor updating the same context sets it back to true. The second close sees no open-state change and leaves `metro` saved, with only the matching book visible. Another reuse restores that stale search.
- **Evidence:** ran `closingReopenedRetainedBrowserMustClearQueryAgain`; the first-close assertion passed, but the second query remained `metro` and the visible count was 1 instead of 2. Kotlin inspected only.
- **Correction:** provide and wire an explicit reopen transition, or make the documented lifecycle unambiguous and ensure close always clears the query. Calling the nested `search.update(context:isOpen: true)` manually can work around this, but neither the browser nor the documented `update`/`closed` host sequence does it.

### 3. P2 — The pushed series page cannot receive the reading-time estimate

- **Swift:** `YabaiKit/Sources/FeatureLibrary/LibrarySeriesPage.swift:81–85`; the default it takes is in `LibraryReadingCard.swift:117`.
- **Kotlin:** `app/src/main/java/com/example/unifiedreader/LibraryRoute.kt:230–236,310–322`; `L/LibraryReadingCard.kt:198–224`.
- **Input:** the current issue is 40% read and the journal supplies 25 minutes remaining.
- **Kotlin result:** the route passes the estimate to `LibrarySeriesReadingCard`, producing `40% · 25 min left`.
- **Swift result:** the wrapper constructs the same card without `timeLeftMillis`, so it always receives nil and displays only `40%`. Neither the series owner nor its public page initializer exposes an estimate/provider, and the page fixes its own top-content slot. Line 46 cannot supply the missing value through this wrapper.
- **Evidence:** ran `seriesCardHasNoWayToReceiveKnownReadingTime`. It inspected the actual `LibrarySeriesReadingCard` constructed by `LibrarySeriesPageTopContent.body` and compared its underlying reading-card label with the existing card given the estimate: actual `40%`, expected `40% · 25 min left`. Kotlin inspected only.
- **Correction:** expose a value or provider seam and forward the current issue's estimate; keep journal computation outside this feature.

### 4. P2 — Series search keeps the large header that Kotlin removes

- **Swift:** `YabaiKit/Sources/FeatureLibrary/LibrarySeriesPage.swift:34–40`.
- **Kotlin:** `app/src/main/java/com/example/unifiedreader/LibraryRoute.kt:223–229,458–467`.
- **Input:** a series search for `second` with one matching, partially read issue; return from the external search panel with Show all, leaving that query active.
- **Kotlin result:** `libraryHeader()` returns null for a nonblank search. The filtered grid does not display the series' large title and summary.
- **Swift result:** `configure` installs a header unconditionally, even if the host supplied nil. The content says `Neon Ronin` / `1 issue · 1 in progress` above the search results. The iPhone brief changes the search entry point and navigation title; it does not authorize removing this query condition.
- **Evidence:** ran `activeSeriesSearchMustHideLargeHeaderAsKotlinRouteDoes`; `screen.input.header` was a non-nil `LibraryHeader` with those values. Kotlin inspected only.
- **Correction:** preserve the blank-query condition when constructing the screen header, and keep the pushed page's navigation name meaningful when its content header is absent.

### 5. P3 — New book typography still contains feature-local numeric overrides

- **Swift:** `YabaiKit/Sources/FeatureLibrary/LibraryBookPage+Views.swift:109–110`, `LibraryExpandableText.swift:35`.
- **Kotlin counterparts:** `L/LibraryBookPage.kt:312–315`, `L/LibraryExpandableText.kt:37–39`.
- **Input:** any book title/description drawn by these views.
- **Results:** Swift copies Kotlin's inline 30/34/500 title override and 14/20 description override into the feature. These are not generated token values or Kotlin-owned named dimension constants. The description override currently duplicates `DesignTokens.Typography.bodyMedium`; the title overrides the generated title style. This violates the brief's token/kit ownership requirement, independently of whether the current pixels look acceptable.
- **Evidence:** ran the temporary `newBookDrawingMustUseTokenTypographyWithoutLiteralOverrides` source-rule test; it failed for both files. The required `YabaiUITests` pass because their font scan checks `.font(.system...)`/`Font.system`, not `.adjusted(...)`. This is a source-rule finding, not a claim about an iPhone render defect.
- **Correction:** use the existing description token directly and move any required book-title variant into the kit/token contract, recording the design-system follow-up as required. Do not edit the generated file by hand.

## Instrumentation-test audit

All five assigned names have active Swift tests. The requested conversion from Compose interactions to owner methods is treated as an adaptation, not automatically as a weakened test.

| Kotlin case | Swift location | Assessment |
|---|---|---|
| `LibraryBookPageTest.pageShowsTheBookAndRunsItsActions` | `Tests/FeatureLibraryTests/LibraryBookPageTest.swift:15` | Faithful at owner/model level: title, author, plain description, English fact, exact download/read/filter callbacks and no primary open survive. Display existence and taps become model/owner checks. |
| `LibraryBookPageTest.startReadingOpensTheBook` | Same file, line 41 | Faithful adaptation: exact Start reading label and exact opened book, with an additional dismissal assertion. |
| `shelfItemsBrowserMoreActionsOpensTheBookPage` | `Tests/FeatureLibraryShelvesTests/LibraryShelfItemsBrowserTests.swift:19` | Faithful adaptation: Android dots become the first long-press action, Book page; the same item reaches the callback. |
| `seeAllOpensBrowserAndBackReturnsToShelves` | Same file, line 29 | Adapted, partly weakened: See all -> browser -> Back state survives; name/placeholder/count use owner values. The negative `5 items` UI assertion is replaced by a tab-count assertion, which cannot reject an extra subtitle. Native Back and the returned See all control are not exercised. |
| `shelfItemsBrowserExternalSearchFiltersWithoutEmbeddedSearch` | Same file, line 42 | Adapted, partly weakened: exact matching item and Issue metro survive. Both negative assertions excluding the embedded `Search shelf` field are absent. Source inspection confirms there currently is no embedded search field, but the test would not catch one being added. |

**Count: 3 faithful semantic adaptations, 2 weakened adaptations, 0 missing assigned names, 0 newly disabled.** None proves native gesture delivery. The two missing negative UI checks should be kept through appropriate render/source coverage or explicitly identified as pending device assertions rather than claimed preserved.

Inventory independently counted from Kotlin `@Test` declarations: library **227 unit / 16 instrumentation**, shelves **30 unit / 10 instrumentation**, covers **17 unit / 0 instrumentation**. This slice assigns five of those instrumentation cases, not the entire module inventory. Its new files contain the five ports and **22 added tests**. Existing tests and fixtures were unchanged. The review added six temporary test methods across two files; all were removed after running.

## Coverage and boundaries checked

- Read all six listed book-page Kotlin files: `LibraryBookPage`, `LibraryBookPageAbout`, `LibraryBookPageLists`, `LibraryBookDescription`, `LibraryExpandableText`, `LibraryBookPageModel`, plus the host lookup/navigation code relevant to the stack. Compared all new book owners/views with their existing slice-16 helpers. Primary labels, action order/enabling and callbacks, partial-progress unread, tags/genre exclusion and sort targets, fact/list order, related-row conditions and Remove placement match the inspected sources apart from the reported rule issue. About before Reading/lists, 96-wide covers and the fixed primary footer are the explicit phone mapping.
- Read all listed shelf files: `LibraryShelfItemsSheet`, `LibraryShelfBrowserOptions`, `LibraryShelfBrowserTopBar`, `LibraryShelfBrowserCoverPrefetcher`, and `ShelfListRow`/`ShelfCover` in `LibraryShelvesCards`. Existing entry, search and sort helpers are reused. The selected empty tab is retained; queries survive tab switches; grid/list settings remain per shelf. Prefetch targets, deduplication, generation/versioned-key behavior, delays/staggers and cancellation are covered by the existing added tests. Findings 1–2 concern the new owner lifecycle.
- Compared the series wrapper with `LibraryScreen`, `LibraryHeader`, `LibrarySeriesReadingCard` and the relevant `LibraryRoute` composition. Summary/up-next use visible issues, search has a series context and no tag pool, sort and A–Z are suppressed, and title visibility uses the existing viewport report. No additional Issues heading is required by current Kotlin: `libraryCatalogKind()` deliberately returns nil in a series. This is the coder's documented design-wording question, not a finding.
- Reviewed every tracked diff to slices 54/55 and the sheet kit. The optional title-height report, `headerTitleVisible`, options icon argument and sheet custom-header forwarding are narrow seams with default behavior for existing callers; their prior tests remain intact and pass. No package/dependency change. Android and Swift both have **shelves -> library**, with no reverse edge.
- Lines 46/59 remain seams: book presentation/open/reader/series callbacks, search/page host values, sheet dismissal, list membership/Add to list/Open list callbacks. No route, NavigationStack, tab bar, reader or list implementation was introduced as a substitute. The missing series reading-time seam is finding 3.
- New work is structured under view tasks; no detached work was added. The description task group cancels its timer/loader children; related and prefetch publication check cancellation/revision. Catches at view task boundaries terminate rather than continuing with stale results. No new task-lifetime defect was demonstrated.
- Required source-rule tests passed. No feature-level raw `.sheet`/`.alert` or SF Symbols were found. Grid gaps, row inset and covers use the kit/declared source constants; typography exceptions are finding 5. Inspected the four generated Mac smoke images (book top/footer, series header/card, shelf grid, shelf list); they establish basic layout only.

## What was not checked

No Android execution, simulator build or phone automation. In particular, native edge-swipe arbitration, query-first pop interception, sheet swipe-down closing the whole stack, nested tag/confirmation presentation, home-indicator clearance, toolbar transitions at the actual scroll boundary, Dynamic Type and accessibility hit-testing remain unverified. The new UIKit edge recognizer and iOS navigation-back override are conditionally compiled and were read, not executed.

The current app retains its description loader. Runtime replacement of that environment object was not exercised: Swift's description task keys only the item ID, whereas Kotlin keys ID and loader. Likewise, changing prefetch callback/provider instances without changing context/entries/variant/generation was not exercised. The final host must not assume these untested replacement paths have parity. Source-neutral repository behavior and unrelated module logic were not re-audited; the full package suite and FeatureLibraryCoversTests were not requested reruns for this review.

## Commands and results

Read-only inspection used `git status --short`, `git diff HEAD`, scoped file reads/searches and a Kotlin test inventory. `rg` is unavailable; scoped grep/find/Python were used. All test invocations went through `scripts/kit-test.sh` with `--disable-automatic-resolution`; no dependency fetch was run.

Required runs, before scratch files were added:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 364 tests in 67 suites passed after 2.125 seconds.
Exit 0; 362 executed, 2 pre-existing device skips.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test run with 64 tests in 14 suites passed after 0.458 seconds.
Exit 0; 61 executed, 3 pre-existing stale-Kotlin-assertion skips.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 127 tests in 21 suites passed after 0.925 seconds.
Exit 0; all executed.
```

Only the existing ZIPFoundation manifest warning about deprecated watchOS v4 appeared; no warning in a changed target. Logs: `/tmp/slice56-review-library.log`, `/tmp/slice56-review-shelves.log`, `/tmp/slice56-review-ui.log`.

Temporary parity probes:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice56Review
✘ Test run with 2 tests in 1 suite failed after 0.007 seconds with 2 issues.
✘ Test run with 3 tests in 1 suite failed after 0.028 seconds with 7 issues.
Exit 1 (the reproduced differences in findings 1–4).
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice56ReviewLibraryScratchTests
✘ Test run with 3 tests in 1 suite failed after 0.014 seconds with 4 issues.
Exit 1 (findings 3–5; includes the added typography probe).
```

Scratch logs: `/tmp/slice56-review-scratch.log` and `/tmp/slice56-review-library-scratch-final.log`. These failing scratch probes are diagnostic evidence, not changes to the accepted suite. `git diff --check` passed.

After deleting both scratch files, reran the same three required commands. All exited 0 with the same counts/skips:

```text
FeatureLibraryTests:       ✔ Test run with 364 tests in 67 suites passed after 2.509 seconds.
FeatureLibraryShelvesTests: ✔ Test run with 64 tests in 14 suites passed after 0.369 seconds.
YabaiUITests:              ✔ Test run with 127 tests in 21 suites passed after 0.737 seconds.
```

Final logs: `/tmp/slice56-review-library-clean.log`, `/tmp/slice56-review-shelves-clean.log`, `/tmp/slice56-review-ui-clean.log`. Final scratch-file search returned no files; the tracked source diff remained the original six files, 29 insertions / 18 deletions.

## Files changed and plan handoff

Permanent review change: **`ios/reviews/library-screens-3.md` only**. Temporary scratch files in `FeatureLibraryTests` and `FeatureLibraryShelvesTests` were deleted. No source, existing test, Android, design-system, plan, signing, branch or commit change.

`IOS_PORT_PLAN.md` should record slice 56 as **implemented, review fixes pending**, with the three required Mac suites passing and the five findings above outstanding. Retain the line-46/59 integration seams and phone-validation gate; add the reading-time provider seam. Do not mark phone parity checked. The plan/design-system owner should also resolve the documented See all phone layout and series-heading wording; this review did not edit either document.
