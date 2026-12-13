# Slice 68 review — Library speed, marquee and reselection

## Findings

### P1 — A pending book can open after the user reselects Library

**Ran twice with a gated progress sync.** In `YabaiUI/AppTabBar.swift:30–38`, the repeated Library value now returns before the selection setter. `YabaiApp/UnifiedReaderScaffold.swift:78–81` only requests a scroll. At HEAD the setter called `PhoneFrame.select` (HEAD lines 67–83, now 83–99), which calls `onTopLevelSelected` even for the same destination. That invalidates pending reader requests in `AppCore/AppReaderCoordinator.swift:36–44`. Android also advances the request ID on both paths in `app/.../AppReaderCoordinator.kt:35–62`.

Select a remote Grimmory EPUB, reselect Library while its progress pull is pending, then let the pull succeed. I used the real tab binding and reader coordinator, wiring the setter to the Library selection and the callback to the screen's animated request. Forwarding as at HEAD left `activeReader` nil. Intercepting sent the zero-position command **and then opened the EPUB**. The old request still passes the check at `AppCore/AppReaderOpening.swift:105–121`.

Preserve the existing selection call once on reselect, then issue the additional scroll command. Keep a test that releases the pull after the tap and checks both the command and the closed reader.

### P2 — Shelf presentations leave the marquee enabled

**Ran the presentation state checks. Read the view wiring.** Open **See all** in grid mode with long titles and open **Sort and view**. With 30 In progress books, `browser.options.saved.expanded` and `frame.libraryMarqueesEnabled` were both true. This is a separate half sheet (`FeatureLibraryShelves/LibraryShelfBrowserOptions+Views.swift:8–10`, `FeatureLibrary/LibraryBrowseControls+Views.swift:12–16`). Its cards at `FeatureLibraryShelves/LibraryShelfItemsSheet+Views.swift:131–140` bypass the gate at `FeatureLibrary/LibraryScreen.swift:67–69`. Their geometry still intersects the scroll view under the sheet. The active pass can run to completion there and dismissal supplies no restart signal.

`YabaiApp/UnifiedReaderScaffold.swift:71–76,166–169,183–184` also leaves the shelf search instance with the default enabled value. The shelf strip's own deletion dialog (`FeatureLibraryShelves/LibraryShelvesZone.swift:180–193`) left the home screen's deletion state nil and the gate true in the probe. The browser has its own dialog at `LibraryShelfItemsSheet+Views.swift:62–67`. Whether a native full-screen presentation independently cancels a task was not measured.

Give both browser instances the appropriate active-tab and modal state. Combine it locally with the browser's expanded options and deletion state. Include the strip's deletion state in the home gate. Check that dismissal starts a fresh delay.

### P2 — The pushed shelf has no reselect action

**Ran the binding with a real phone frame.** On **See all** with 30 entries, I reported offset 1,200 and reselected Library. The browser stayed open, its `scrollReset` did not change and home received no command. `YabaiApp/UnifiedReaderScaffold.swift:67–69,78–81` returns nil for this page, so the callback does nothing. The series page has a scroll target. The shelf has a separate scroll view listening to `scrollReset` at `FeatureLibraryShelves/LibraryShelfItemsSheet+Views.swift:44–51`.

Route the request to the visible browser using its reset mechanism (`FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift:133–136`). Keep home untouched. Verify with a native tap in case the system pops this destination on reselect. Returning from shelf search to Library correctly sent no scroll command in the binding probe.

### P3 — W9 can pass with the whole shelf still above the viewport

**Ran a mounted geometry probe. Read the XCTest assertions.** `YabaiUITests/W9SimulatorMeasureTests.swift:87–101` checks the first two grid tiles. In a 393 × 700 Library with a 400-point top slot and Small covers, scrolling to y = 490 left indices 2 through 13 visible. Both first tiles were in view while the top slot and heading were gone. Conversely, a short screen can return to the reading card with the grid below the fold.

Capture a stable top marker such as the seeded Continue button and its initial vertical position before `showGrid`. Verify it leaves, then wait for it to return to that position within a small tolerance. Keep grid visibility as a setup check.

## Tests and comparison

- **One existing test weakened.** Android `feature/library/.../LibraryCoverActionCardMarqueeTest.kt:29–58` samples the mounted card. HEAD's Swift test drove the production loop and checked that it stopped. `YabaiKit/Tests/FeatureLibraryTests/LibraryScreenInstrumentationTests.swift:63–84` now renders a separate Text with an offset calculated from supplied times. It passes even if the real task never starts or the timeline remains mounted forever at zero. Retain the arithmetic checks and exercise the mounted card with a controllable clock or a pass-lifetime probe. This assessment is from the diff. I ran the replacement and separately exercised the mounted card.
- The Android library has 224 local and 16 instrumentation tests. No new Kotlin port was assigned. Of the existing Kotlin tests touched here, one was weakened, zero dropped and zero newly ported. No other old test was weakened in the diff. The second half adds six FeatureLibrary tests and two YabaiApp tests. The first half adds five seed tests and four simulator cases. W9 now asserts the away and return checks.
- **Marquee.** `LibraryCoverActionCard.kt:161–166,190–194` and `FeatureLibrary/LibraryCoverActionCard.swift:10–24,52–78,93–126,188–199` agree on the 32 UTF-16 unit cutoff and one pass. The Swift tests cover overflow, 1.2 s, 30 points/s, a third-slot gap and last-key measurement reuse. A mounted nested card moved, stopped when disabled, delayed on return, moved again and settled. Horizontal exit by 230 points, vertical exit by 400 points and an injected background phase each gave stable pixels just after return and moving pixels after the delay. I found no unbounded loop for a fixed visible title.
- **Scroll and grid.** A scratch copy of the HEAD screen and the working screen both restored index 31 at offset 24 and accepted a move to 43 at offset 24. Mounted probes saw selection change the pixels, a cover generation change alone re-run URL resolution, and one badge resolution for the first input followed by one for the replacement. I found no missing drawn field in tile equality. Menu entries include the action, and taps resolve the current same-ID row. The prefetch keys, rail calculation, back-to-top thresholds and tab minimisation match HEAD. Input updates advance the screen revision and page changes advance the window revision. Sort availability depends on the selected mode, rendered items and page counts. Source, list and filter changes affect it through those inputs or window replacement. Heading and length keys include locale and the values actually formatted.
- **Seed.** The app sets the count from the argument at `YabaiApp/YabaiRoot.swift:21–24`. The graph only constructs and runs a seed for a supplied count (`YabaiApp/YabaiAppGraph.swift:40–42,81–87`). The writer checks persisted readable items and local imports in the insertion transaction (`CoreDatabase/RemoteCatalogTransactions.swift:68–88`). The no-count graph stayed empty. Existing tests exercised malformed arguments, either kind of existing book and relaunch. Here “empty” means no books. An empty catalog's metadata alone does not block seeding.

## Verification

I compared `git diff HEAD`, the untracked coder report, the original screen and tab wiring via `git show HEAD:<path>`, and the seed commit. `git diff --check HEAD` returned no diagnostics. Only this report remains from the review. I removed the temporary `Review68.swift` files from FeatureLibraryTests, YabaiAppTests and AppCoreTests.

I ran `scripts/kit-test.sh --disable-automatic-resolution --filter <Target>Tests` for the targets below. The scratch assertions captured observed outcomes, including the regressions above. A passing probe means the observation reproduced.

```text
FeatureLibraryTests   ✔ Test run with 372 tests in 69 suites passed after 10.537 seconds.
YabaiUITests          ━ Test run with 141 tests in 25 suites passed after 2.699 seconds with 9 known issues.
YabaiAppTests         ✔ Test run with 89 tests in 15 suites passed after 11.123 seconds.
AppCoreTests          ✔ Test run with 521 tests in 83 suites passed after 1.729 seconds.
```

The last two passes include one scratch test each. Results varied across runs. One AppCore run failed the solid archive cache comparison at `DownloadedRemoteComicPageSourceTest.swift:170`. After cleanup, one AppCore run timed out at `RemoteSourceConnectionAddedTest.swift:167`. Two app runs after cleanup hit the five-second waits, first in seed hydration and then in 17 checks including graph teardown, tab selection and hydration. I could not tie these failures to a specific change.

I reran both targets after cleanup with `scripts/kit-test.sh --disable-automatic-resolution --skip-build --no-parallel --filter <Target>Tests`. The remaining app failure was the wait for the **first** paging revision at `AppFrameRoundOneTests.swift:202–205`, before changing filters. It passed alone with `scripts/kit-test.sh --disable-automatic-resolution --skip-build --filter YabaiAppTests.AppFrameRoundOneTests/filterWindowChangeRetainsFacetAndScroll`. The whole app target did not pass consistently.

```text
AppCoreTests          ✔ Test run with 520 tests in 82 suites passed after 29.973 seconds.
YabaiAppTests         ✘ Test run with 88 tests in 14 suites failed after 70.935 seconds with 1 issue.
Isolated retry        ✔ Test run with 1 test in 1 suite passed after 1.235 seconds.
```

## What remains unverified

- I did not run the full suite, iOS simulator, W9 or Time Profiler. The filtered YabaiUITests above are the kit tests. Two pre-existing device-only library checks were skipped on macOS. No before/after speed or main-thread claim follows from these runs.
- The Mac host accepted both animated reselect commands but left the native offset at 1,800. An instant command reached row zero. An independent plain SwiftUI scroll view also stayed at 1,800 with both spring and linear animations and reached zero without animation. This control makes the Mac result inconclusive for iOS. Check the real selected and minimised tab tap, native navigation stack behaviour and final top position.
- I did not measure actual timeline callback counts behind system sheets, exercise native context-menu gestures during a reorder, test live device locale changes, or stress a 20,000-item paging window. No Android tests were run.

Keep `IOS_PORT_PLAN.md` line 68 open for the reader-selection fix, shelf visibility and reselect checks, stronger tests and same-simulator performance evidence. No plan, design-system or production files changed in this review.
