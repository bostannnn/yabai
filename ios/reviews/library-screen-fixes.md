# Slice 72 review — library and screen fixes

## Findings

### P2 — A newly opened sample can replace the book that Continue resumes

**Ran on Mac.** I compiled the shelf computer and tab function from HEAD `bdf6fd90` under temporary names alongside the working tree. Kotlin was checked by reading.

- **Input.** Eight Grimmory EPUBs with ordinary unfinished progress, most recently *Ninth House* at 37%, and a ninth EPUB at 0.5% with a later timestamp. No reading-order override. Tap Continue.
- **Kotlin and HEAD.** `LibraryShelvesStateComputer.kt:68–86` drops `isJustStarted` (`LibrarySupport.kt:49–56`). `LibraryShelvesZone.kt:52–58,114–122` uses *Ninth House* for the card and Continue.
- **Working tree.** `FeatureLibraryShelves/LibraryShelvesStateComputer.swift:57–68` now admits the sample and sorts it first. `LibraryShelvesZone.swift:45–49,64–72,154–173` still takes the first entry for the card, progress and remaining time. The selection callback received the sample. The same regression occurred with an older partially read Kavita issue and a newer issue at page 1 of 32.
- **Expected.** All nine books belong in the new shelf, in timestamp order. Keep the existing eligibility rule for the ordinary reading card independently of shelf membership. Use the same eligible entry for its progress, time estimate, Details and Continue. Preserve the explicit reading-order override. The new nine-book test at `LibraryShelfTabCountsTest.swift:32–47` puts the 0.5% book last in shelf order, so it misses this case.

### P3 — A reading-order card outside the first twelve still disappears from the strip

**Ran on Mac with the reading-order override supplied to the zone.** Thirteen unfinished books at 25%, with the oldest one next in an active reading order. The card showed book 1, the tab counted 13 and See all ended with book 1. The strip showed books 13 through 2.

`LibraryShelvesZone.kt:52–55` permits this override and `LibraryShelvesSections.kt:133–135,221` excludes the card and takes twelve. Swift removed the exclusion but still takes the first twelve at `FeatureLibraryShelves/LibraryShelvesZone.swift:45–46,98–103` and `LibraryShelvesSections.swift:23`. A reading order can choose an older unfinished book after the last book was finished (`HomeReadingOrder.kt:25–38`, `FeatureLists/HomeReadingOrder.swift:29–43`, `UserListBooks.swift:102`).

Under the brief's requirement to show a started card book, reserve the final preview slot for it when it falls below the cutoff, preserving relative order. This case is separate from an unread recommendation, which should stay out of In progress. If the first twelve must always win, document that exception to the decision.

### P3 — Two Kotlin test names were lost in the displayed test list

**Read the diff and Kotlin tests.** The Swift method identifiers survived. The Kotlin backtick names were carried by the Swift Testing display strings. `LibraryShelfBrowserTabsTest.kt:15–16` maps to `LibraryShelfBrowserTabsTest.swift:8` (`justStarted`), and `LibraryShelfTabCountsTest.kt:21–22` to `LibraryShelfTabCountsTest.swift:19` (`onlyBook`). Searching the displayed cases for “just started books stay out of In progress” or “In progress hides when the reading card holds its only book” now finds neither. Keep the original names for traceability and explain the iPhone expectations in comments. The changed assertions themselves follow the new shelf decision.

## Checks and test counts

- **8 versus 9, ran.** Moving the 0.5% sample earlier gave HEAD tab 8 with *Ninth House* already counted. Filters gave 9. Raising the sample to 22% gave 9 in both before the patch. The old count used the whole list, and only the strip removed the card (`LibraryShelvesSections.kt:57–65,133–135`). Current tab, strip, See all and the derived Filters facet gave **9 / 9 / 9 / 9** in all three arrangements. I checked the order, including a timestamp tie broken by higher fraction, and excluded zero and finished progress. The single-card tab and strip showed one. Up next and Finished matched HEAD and switched correctly.
- **Scope, ran.** The same unfiltered Kavita input with two started issues in one series now gave **2 issues on the shelf and 1 series in Filters**. The second issue was on page one. The first-page change can expose this discrepancy even when the previous counts matched. Filters groups root series by design (`LibraryDerivedStateComputer.kt:341–361`, `FeatureLibrary/LibraryDerivedStateComputer.swift:252–269`). The nine-book result applies to the same set of individual books. I did not assume permission to redefine series counts.
- **First launch, ran and read.** Immediately after selecting either server, the old owner had a page and no model until receipt of the next update. The new owner had the matching Connect model synchronously (`FeatureSettings/SourceStartFlow+Views.swift:32–39,85–103,124–128,205–228`). No timer or retry. In mounted Mac flows a single click at the Kavita title produced four form fields in **both** versions. That establishes a real change in availability of the model, but leaves the simulator cause open. Neither mounted chooser had active layer animation keys at the one-second sample. I found no repeating chooser work in the source. The form spinner switched on for a connecting `.connect` action and off after it cleared (`ServerConnectionForm+Views.swift:65,88`). The sync bar remains gated by `sync.running` at lines 312–318 of the flow.
- **Accessibility, read.** Kotlin has a single clickable row (`SourceStartFlow.kt:144–161,186–215`). Swift passes one title-plus-subtitle label and uses one Button with hidden visual children (`SourceStartFlow+Views.swift:20,272–280`, `YabaiUI/AppSettingsList.swift:97–109`). The Mac hosting view exposed no accessibility children even for a control button, so I could not count actual elements.
- **Book page, ran.** Scrolled a mounted `AppSheetLayout` with the real book header and body, first with *Dune*, then a multiline title. At offset 15 the header title was nil, at the end it matched the hero, and at zero it cleared. The scroll viewport stayed 176 points high. Back restored the previous book and Close cleared the stack. The actual threshold is the title's bottom crossing the viewport top (`LibraryBookPage+Views.swift:120–126,210–221`). Kotlin intentionally leaves the scrolling header untitled (`LibraryBookPage.kt:280–289,308–309`). The kit's one-line `AppPanelHeader.swift:20` and other sheet headers are unchanged.
- **Covers, ran.** Mounted `ShelfStripCard` with a test loader and contrasting edge bands. Both 96×171 and 180×144 sources filled x 0–95 and y 0–143 along the centre axes. The 96-point width and 2:3 slot are unchanged (`LibraryShelvesCards.swift:11,53–59`, `LibraryCoverActionCard.swift:83–86`). The shared Canvas centres the crop (`LibraryCover+Views.swift:118–143`, `LibraryShelvesCards.kt:63–82`, `LibraryCover.kt:214–218`). This drawing change also reaches grid artwork.
- **Scroll edges and boundaries, read.** The only new iOS-only API is `scrollEdgeEffectStyle(.soft, for: .top)`, guarded at all three sites. `AppTopBar.swift:15–23` reaches Settings, Lists, Library and the Finished shelf browser. Journal uses `JournalScreen.swift:21–27` directly. The completion sheet uses `JournalFinishedScreen.swift:179`. The style at `AppSheet.swift:53–64` affects **all** content-height sheets, including unrelated ones. No inset, frame or safe-area changes. The diff leaves the marquee, text measurement, grid scroll path, source index, catalog coordinator and reader targets untouched.
- **Test inventory.** Kotlin unit plus Android UI counts are 30 + 10 for shelves, 224 + 16 for library, 55 + 0 for settings, 88 + 5 for journal and 36 + 0 for UI components. No new Kotlin ports assigned. Of five edited Kotlin counterparts, one keeps the same assertion (`wholeShelf`), four adapt the explicit shelf decisions (`justStarted`, `onlyBook`, `shelfTabsSwitchTheStrip`, `readingCardDetailsOpensTheBookPage`), **0 newly weakened, 0 missing**. The last remains disabled for stale uppercase text with an active replacement. No new skips. Five other edited Swift-only tests update two shelf expectations and three selection call sites. Four new tests check real facet/browser data, rendered artwork, title state and choice labels/immediate destination. The latter two drive models directly and cannot establish scroll geometry or the native accessibility tree.

### Commands and final output

`git status --short`, `git diff HEAD`, `git show HEAD:…`, source and test inspection with `rg`, `nl` and `sed`. `git diff --check` exited 0 with no output. My only retained file is `ios/reviews/library-screen-fixes.md`. I deleted all three temporary `Slice72ReviewScratch.swift` files before the regression runs.

Scratch runs used `scripts/kit-test.sh --disable-automatic-resolution --filter` with `Slice72ReviewShelf`, `Slice72Review`, `Slice72Review(Chooser|Source)`, `Slice72Review(Chooser|Source|Extra)` and `Slice72Review(Art|Compare)`. The shelf failures below are the two card-preservation assertions. For the chooser I switched from an empty Mac accessibility tree to a window click and supplied the active Connect action in the spinner fixture.

```text
✘ Test run with 2 tests in 1 suite failed after 0.048 seconds with 2 issues.
✔ Test scroll() passed after 0.645 seconds.
✔ Test firstTap() passed after 2.179 seconds.
✔ Test longShelf() passed after 0.005 seconds.
✔ Test compare() passed after 4.697 seconds.
✔ Test mountedCard() passed after 0.817 seconds.
```

The first combined run timed out at `AppListsHostsTests.swift:632` waiting for a new list. The app target alone and the repeated combined run both passed. The nine known theme issues also appear in the slice 71 log. The eight skips comprise three stale shelf assertions, two device-only library checks and three Android settings cases. Only the cached ZIPFoundation manifest emitted a warning.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test mountedEffectsTrackTheStoreWithoutAnotherAppStateUpdate() passed after 0.593 seconds.
✔ Suite AppListsHostsTests passed after 15.847 seconds.
✔ Test run with 82 tests in 13 suites passed after 15.848 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'FeatureLibraryShelvesTests|FeatureLibraryTests|FeatureSettingsTests|FeatureJournalTests|YabaiUITests|YabaiAppTests'
✔ Suite AppLayoutRuleTest passed after 1.176 seconds.
✔ Suite FeatureMaterialImportRuleTest passed after 1.182 seconds.
✔ Suite DesignSystemRuleTest passed after 1.285 seconds.
━ Test run with 141 tests in 25 suites passed after 3.725 seconds with 9 known issues.
✔ Test run with 82 tests in 13 suites passed after 9.829 seconds.
✔ Test run with 116 tests in 23 suites passed after 3.920 seconds.
✔ Test run with 370 tests in 68 suites passed after 4.319 seconds.
✔ Test run with 70 tests in 15 suites passed after 0.992 seconds.
✔ Test run with 137 tests in 15 suites passed after 2.321 seconds.
```

## What remains unverified

- **Simulator.** Run a fresh first launch, count the accessible buttons and their labels, and tap the icon, text and blank row area on separate passes. Measure time to Connect and idle independently. `W7SimulatorTests.swift:13–24` sleeps and captures the hierarchy without asserting either deadline. Check native scroll-edge visibility under the status bar, the title fade at the exact crossing in both directions, Reduce Motion, truncation and the Back and Close hit targets.
- **Phone.** Compare actual unfiltered Grimmory progress IDs, including sub-1% progress and page one. The scratch case proves a mechanism for 8 versus 9. The original ninth record is unknown. Check status-bar contrast near the island, real artwork including As printed, and fast scrolling.
- **Scope and plan.** I did not run Android, the full Swift suite, an iOS build or a device session. I compared the affected Kotlin cases only. Keep line 72 open for the card regression and iOS verification. Record the broader shelf eligibility separately from card selection, the single-book tab, the strip cutoff decision and the pinned title handoff. No plan or design files edited.
