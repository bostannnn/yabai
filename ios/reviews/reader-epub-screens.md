# Slice 53 review — EPUB screens

Reviewed 2026-12-10. **Six findings: one P1, four P2, one P3.** Five are Kotlin behavior/effect differences; the hydration-retry finding is an unmet brief requirement whose premise conflicts with the existing Kotlin error policy. The final offline EPUB suite passes (147 tests reported, one Android-only case disabled); the six failing review probes are not covered by that green suite.

This reviewer changed only this report. Temporary tests in `YabaiKit/Tests/FeatureReaderEPUBTests/ReviewScratchTests.swift` were run and deleted. Sources, existing tests, package configuration, signing, Android and the plan were not edited by this reviewer. Build logs are ignored artifacts under `YabaiKit/.build/`.

Path abbreviations below:

- **K**: `../feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/`
- **KC**: `../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/`
- **S**: `YabaiKit/Sources/FeatureReaderEPUB/`
- **R**: `YabaiKit/.build/checkouts/swift-toolkit/Sources/Navigator/`

## Findings

### P1 — Preserve the content of a note Readium has already recognized

- Kotlin: **K**`ReadiumEpubNavigatorHost.kt:245–265`, especially the `FootnoteContext` branch at 255–262.
- Swift: **S**`EpubNavigatorSurface+Readium.swift:129–130`; **S**`EpubReaderScreenEffects.swift:114–122`.
- Input: an ordinary cross-file noteref, `<a epub:type="noteref" href="notes.xhtml#reference-a">a</a>`, targeting `<p id="reference-a">Additional context about the quotation.</p>`. The target itself has no note type/class or numeric marker. Readium's note callback supplies its content.
- Kotlin result: convert the supplied note HTML to text and show a footnote card, with Go to note for the other file. The current page and progress remain unchanged.
- Swift result: the native callback discards `content`, sends the link through the heuristic extractor again, receives nil, and calls `navigate`. The scratch run showed **no card, a move to the note, and a progress write**. The note-return state is not established by this path. A recognized note can therefore replace the reader's saved place simply by being tapped.
- Verification: **ran** `recognizedNoterefUsesSuppliedContent` through the same `openLink` call the delegate makes, with a publication using the production `extractEpubNoteText`. All three expectations failed. The native callback and Readium's recognition were **read, not run**: **R**`EPUBNavigatorViewController.swift:1121–1137` supplies `content`; `getNoteData` at 1159–1187 recognizes the source's `epub:type=noteref` and extracts the target by ID without the app's target-marker restriction. Kotlin was read, not executed.

Pass recognized note content across the boundary and use the heuristic extractor only for ordinary anchor links. Preserve Kotlin's same-file/cross-file Go to note decision.

### P2 — Cancel screen navigation effects when the screen is disposed

- Kotlin: **K**`ReadiumEpubNavigatorHost.kt:437–466` — navigation runs in a `LaunchedEffect` belonging to the host, cancelled when it leaves composition or its keys change.
- Swift: **S**`EpubReaderScreenEffects.swift:93–101`, `164–171`; `ReaderTaskScope` is the caller-owned application scope, not the view lifetime.
- Input: release the slider at 50%; suspend `loadProgression`; leave the reader and dispose its owner; then let the lookup finish.
- Kotlin result: the navigation effect is cancelled and does not issue the pending `go` after disposal.
- Swift result: `perform` discards its task handle; `dispose` neither cancels that task nor invalidates `navigationID`. The suspended `seek` retains its local publication/navigator references and calls the old navigator after `publication.close()`. In the scratch run the publication was confirmed closed, then a move to position 5 was recorded.
- Verification: **ran** `disposeCancelsScreenLaunchedSeek` using `screen.perform`, the production dispose path and a gated service. The no-navigation expectation failed. Native rendering after that late call was not executed, and no crash is claimed.

Track and cancel screen-owned operations without cancelling the shared application scope. Retain the identity guard for superseded requests as well as lifetime cancellation.

### P2 — Include the final frame wait in the two-second curl deadline

- Kotlin: **K**`EpubPageCurlLayer.kt:131–147` — the page notification, visual-state wait and `withFrameNanos` are all inside `withTimeoutOrNull(2_000)`.
- Swift: **S**`EpubPageCurlHost.swift:65–81` — the timeout covers only the location stream; `clock.nextFrameNanos()` is outside it. If a location was already delivered, no timeout task is created at all.
- Input: Readium accepts the move and reports its location; the next display frame is withheld for more than two seconds, as can happen when the app stops producing frames in the background.
- Kotlin result: readiness times out as false, so the turn is cancelled/restored rather than committed.
- Swift result: preparation is still pending after 2,001 ms. Supplying the frame later makes `awaitReady()` return true and allows the obsolete turn to continue.
- Verification: **ran** `curlDeadlineIncludesFinalFrame` with separate manual time and frame sources. The completion-by-deadline and false-readiness assertions both failed; the withheld frame was then released to clean up. This is a deadline/control-flow check, not a judgment of animation feel.

Apply the timeout to the whole readiness operation, including its frame wait and cleanup path.

### P2 — Resolve tap direction from the navigator's effective direction

- Kotlin: **K**`ReadiumEpubNavigatorHost.kt:368–376` reads `fragment.settings.value.readingProgression`.
- Swift: **S**`EpubReaderScreenEffects.swift:82–90` reads raw publication metadata instead; **S**`EpubNavigatorDriving.swift:10–24` exposes no effective direction.
- Input: an Arabic book with metadata progression `AUTO`, on position 5; tap the physical left zone.
- Kotlin result with an RTL navigator: Next, to position 6. The tap decision uses the resolved navigator setting.
- Swift result: `AUTO` reaches the non-RTL branch and calls Backward, to position 4, although Readium Swift resolves this metadata/language to RTL.
- Verification: **ran** `autoDirectionUsesEffectiveNavigatorRTL`; actual position was 4, expected 6. The language resolution was **read**, not run on iOS, in **R**`EPUB/Preferences/EPUBSettings.swift:136–150`: metadata AUTO falls through to the metadata language's direction. The Kotlin caller's use of the resolved setting is explicit; the Kotlin toolkit itself was not executed.

Pass the effective navigator direction into the shared tap decision, including strip taps. Do not silently change the metadata-based frame/curl logic where Kotlin itself uses metadata.

### P2 — The required hydration-failure Try again action is absent

- Swift: **S**`EpubReaderScreenState.swift:151–152`; `YabaiKit/Sources/FeatureReaderCore/ReaderOpening.swift:68–80` and `ReaderOpeningLayer.swift:53–63`.
- Kotlin comparison: **K**`EpubReaderEntry.kt:370–375` supplies a retry callback, but **KC**`ReaderOpening.kt:137–155` filters the actions by failure type.
- Input: a local EPUB whose opener throws while hydrating positions/services; no Download again action is available.
- Brief's required result: the mapped open failure offers Try again, and cancellation remains cancellation.
- Actual Swift result: `.Failed(.NotReadable)` with **zero retry actions**, even with `canRetry: true`. `addedHydrationFailure` only invokes `screen.retry()` directly and checks the attempt counter; it would pass while the button is unreachable.
- Kotlin result: ordinary `NotReadable` also has no Try again; only ServerUnreachable, ServerNotConnected and Unknown permit it (broken downloads may offer Download again). Thus “the same Kotlin NotReadable failure, with Try again” is not an existing Kotlin behavior. This is a **brief/error-policy conflict**, not evidence that the shared frame was ported incorrectly.
- Verification: **ran** `hydrationFailureOffersRetry` with the throwing opener and the actual shared action resolver; the Try again expectation failed, with `[]` returned. Cancellation is separately covered by the retained permanent test.

Settle the hydration-specific retry policy explicitly and test the rendered action's underlying resolver. Do not label the current `NotReadable` state retryable or change all shared error behavior implicitly.

### P3 — Show the fetching step while a remote document is being obtained

- Kotlin: **K**`EpubReaderEntry.kt:364–367` uses `documentState.openingStep(item)`.
- Swift: **S**`EpubReaderScreenState.swift:126–127`; the equivalent helper already exists in `YabaiKit/Sources/FeatureReaderCore/ReaderDocument.swift:15–16`.
- Input: a Kavita item without a supplied document URL, with its provider still fetching the file.
- Kotlin result: `.Fetching`, “Getting it from Kavita…”.
- Swift result: `.Opening`, “Opening…”, for the entire fetch; it never publishes the fetching step.
- Verification: **ran** `remoteDocumentReportsFetching` with a gated provider. Document state was Loading, but the opening-step equality failed. The provider was released and the task awaited afterward.

## Test coverage

There are **110 Kotlin unit tests in 21 files, plus six instrumentation tests** in `EpubReaderEdgeTapSmokeTest.kt` and its support file. This slice adds six named instrumentation adaptations and fifteen additional test declarations to slice 52's 126 Mac registrations. The final EPUB command's count is recorded below. Android tests were not run.

### Six instrumentation cases

**Faithful live-platform ports: 0. Adapted: 6. Disabled: 0. Missing names: 0.** Three adaptations retain the relevant owner assertions; three weaken the original surface/UI assertions. No case actually mounts Readium on the Mac.

| Original name | Assessment |
|---|---|
| `heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation` | Adapted to fake navigator, real owner/drag machine and manual clock. Retains the held turn, restored href/progression, then committed next swipe; adds unanimated-move checks. `session.frames`/session disappearance substitute for the visible curl node. Native paint and recognizer assertions remain unproven. |
| `topCenterTapOnLiveEpubSurfaceShowsOverlay` | **Weakened adaptation.** Calls `tap(x:width:)`; no top-edge Y coordinate or strip hit-testing is exercised. Only `overlay.isVisible` survives the original rendered-overlay assertion. |
| `bottomCenterTapOnLiveEpubSurfaceShowsOverlay` | **Weakened adaptation.** Identical horizontal-only call to the top case; cannot catch a broken bottom-strip input connection. |
| `pickingAPageColourKeepsItForTheBookAndForBooksNotSet` | Adapted; all three persistence assertions survive (book override, book colour, global last-picked colour), with an additional second-book inheritance assertion. Button/swatches are not clicked. |
| `autoLayoutClearsPersistedLayoutOverride` | Adapted; retains cleared override and orientation-default stored mode. Sets Spread through the owner instead of starting from a persisted Spread session; separate added layout test covers rotation. |
| `tableOfContentsButtonShowsBottomSheet` | **Weakened adaptation.** Tests panel state and a constant tag string. It does not assert that a sheet exists or that the “Contents” heading renders, as the Kotlin test does. |

These are not six equivalent UI smoke tests. The three weakened cases need a live surface check or an explicitly retained platform-specific test; a state Boolean or tag constant cannot prove the input/view connection.

### Four tests previously disabled for line 53

- External links: enabled over the injected opener; checks allowed schemes/handoff without launching another app. Appropriate mechanism adaptation.
- Root font-size configuration: enabled, but checks a plain false flag, script substrings and (conditionally) Original preferences with nil `fontSize`. It does **not** prove that Readium's effective CSS root-size rule was removed.
- Spread gutter: enabled over nil/explicit plain values, plus a conditional native CSS property assertion. Appropriate configuration adaptation; native branch not run here.
- Fragment restoration: still disabled by name with the sound reason that Android fragment restoration has no iOS counterpart. No other line-53 deferral remains among these four.

### Three slice-52 duties

1. **Hydration failure:** `addedHydrationFailure` fails without the error mapping and cancellation behavior. Its retry assertion is insufficient, as finding 5 demonstrates.
2. **Progression loading:** `addedPercentageSeekAwaitsAnswer` genuinely gates the answer, verifies no early move, then verifies use of the returned snapshot and nil-result behavior. `addedRestoreAwaitsProgression` checks that restore asks the service; it is not itself a suspended-wait test. Both call sites currently await the service in source.
3. **Missing file on the screen:** `addedMissingFileOnScreen` constructs the real owner, uses the real opener/import copy-failure path and invokes lifecycle background/close. It checks LocalFileGone, no progress writes and unchanged stored progress. This is owner integration, not a SwiftUI or live-Readium mount. The old lifecycle-only test remains unchanged.

Additional permanent coverage includes rotation/insets, panels/font Back, card dismissal thresholds, note highlight delays/toast/origin flush, timeout without a location event, cancellation during a tap animation, Copy/Translate gates and follower/session integration, font declarations and nonempty ImageRenderer outputs. The render assertions do not establish label placement or hit testing.

Review scratch tests: **nine completed; three passed and six failed with nine assertion issues**. Passing checks covered both stores before opening/first-location readiness, zero progress writes for untouched settling locations followed by DIRTY writes after interaction, and PAGE reading-order restore before percentage fallback. The six failing cases are the findings above. An initial PAGE probe used an out-of-range index and an unhydrated fake link cache; it was corrected to Kotlin's zero-based index and the adapter's cached-link contract before the final run and is not a finding.

## Other checks and limits

### State/effects and presentation

- Read `EpubReaderEntry` and `ReadiumEpubNavigatorHost` against the owner, effects and view tasks. Session/colour hydration gates opening; FindingPage lasts until the first accepted event; publication cancellation closes the opened object; ordinary server/file failures use the shared mapping. Valid saved locators precede PAGE-start and percentage fallback. Retry increments the task ID and tears down the old navigator/publication, subject to the cancellation gap above.
- Save guards mirror `initialRestoreLocked`, `readerTouched`, `positionMovedSinceOpen`, DIRTY, completion-once and pending-navigation fallback. The session store owns write buffering; no second screen debounce was introduced. Note visits suppress normal progress/completion and flush the origin on leave. The explicit end-tap note guard is a documented brief-authorized difference from Kotlin's unguarded end callback.
- Auto recomputes from container orientation; forced modes persist. Panels are exclusive; hiding chrome closes them; font Back precedes panel close. The slider reuses the shared release-seek control. Selection follows after 300 ms without a finger down; disappearance waits 250 ms; text/context/language/bounds/followsSelection are passed to the translation session. No translation UI was added beyond the optional overlay hook.
- Curl guards match the requested Curl/paginated/nonfixed conditions without Android's API gate. Snapshot precedes an unanimated move; the second capture follows location plus frame; the shared spread-half geometry and page/raised back colour are reused. Existing held/cancel and ordinary timeout tests cover origin restoration. Finding 3 identifies the uncovered deadline branch.
- Read the chrome, frame, preferences, Contents and footnote views against their Kotlin counterparts and the phone mapping. The 40-point strips, “6 left”, 48-point label inset, explicit RTL frame ordering, chapter/author subtitle, capped dock percentage, tab/font-page structure, Contents indent/check/page column/footer and scroll-to-two-rows-before-current are wired to the existing helpers. Insets include safe-area values in the plain model and subtract the SwiftUI-consumed safe area in the native delegate; their actual Island behavior needs the phone. Side strips retain the 1088 threshold and remain absent for the supplied iPhone dimensions.
- Footnote dimensions/constants, page-raised/text-scrim palette, source text and font fallback, 96/1200 strict dismissal thresholds, 300/1600 ms marking and six-second action-toast configuration match the inspected Kotlin. The new bottom card and choice/swatch controls live in YabaiUI. Contents opts into panel expansion, leaving other panels' default resolver unchanged. Neither card scrolling nor panel expansion was judged by eye.

### Readium binding — source inspection only

Protocol operations correspond to real checked-out 3.11.1 APIs: `EPUBNavigatorViewController` initializer/currentLocation; `go(to:options:)`, `goForward`, `goBackward` (controller lines 728–780); selection/clear (783–789); decorations (813 onward); preferences (905); JavaScript (931); location, link, note, input, inset, menu and user-script delegates. No missing API spelling was established by this read. This is **not** an iOS type-check or execution result.

Font configuration uses actual `CSSFontFamilyDeclaration`, `CSSFontFace`, standard/variable weights and family erasure. The table matches six variable roman/italic pairs plus Atkinson's four files, with no supplied-directory declarations when nil. The toolkit's own built-in fonts are not removed. Selection CSS, custom editing actions and the plain gutter values match their stated configuration. Native capture is whole-view `UIGraphicsImageRenderer`/`drawHierarchy`, not WKWebView.takeSnapshot.

Important unverified seams:

- Root-font-size emulation edits `CSSStyleSheet.cssRules`, while Readium serves CSS under its assets origin and injects stylesheet links separately from publication HTML. The permanent string/flag assertions do not validate CSSOM access or publisher-font preservation. A separate local WebKit scratch fixture was attempted without executing the Readium binding, but its page did not load within five seconds in this environment; **no typography bug is claimed from that failed probe**. Validate the effective rule and text size on iOS, including Original and Custom, not just `preferences.fontSize`.
- Actual pagination JSON, odd-spread blank-column and scroll-end values, dynamic inset relayout, native selection frame coordinates/menu responder routing, copy rights, live note decoration and rendered snapshot freshness were read but not executed. The toolkit does contain the `readium-virtual-page` marker queried by the reused script.
- Readium's WebView paging recognizers may compete with the shared curl recognizer. The shared input source explicitly yields the physical 20-point left edge to the system. Neither that arbitration nor its feel is established by Mac fake-pointer tests.

### Rules and scope

`git diff HEAD` shows no behavioral edits to slice-49 reader-core types. Slice-52 production change is the appended native text-scale helper; existing logic helpers and the missing-file lifecycle test are retained. The package change adds only YabaiUI to the EPUB test target; no new dependency, font resource or signing change was introduced in the inspected diff. UIKit/Readium code is guarded, Core Text preview code is available on macOS, and reusable new drawing controls are in YabaiUI. Searches found no SF Symbols, force unwrap/trap/unchecked-Sendable additions, feature `.sheet`/`.alert`, or numeric feature padding/radius calls. The three YabaiUI rule suites passed; see the separate UI animation-test failure below.

No Android execution, simulator build, phone run, full-package suite, screenshot/visual-layout judgment or device animation-performance assessment was performed. Unchanged slice-52 logic was not re-reviewed exhaustively; its tests were rerun with the target.

## Commands and observed results

All package test commands used `--disable-automatic-resolution`; no dependency fetch was permitted.

`scripts/kit-test.sh --disable-automatic-resolution --filter ReviewScratchTests` — exit 1, expected reproduced findings. Final lines:

```text
✔ Test openingWaitsForBothStoresAndFirstLocation() passed after 0.094 seconds.
✘ Suite ReviewScratchTests failed after 0.095 seconds with 9 issues.
✘ Test run with 9 tests in 1 suite failed after 0.096 seconds with 9 issues.
Note: Some test targets reported failures:
  - FeatureReaderEPUBTests (Swift Testing)
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests` — exit 1. AppLayoutRuleTest, DesignSystemRuleTest and FeatureMaterialImportRuleTest passed. The sole failure was unchanged `PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance`, line 141 (`log.widths.contains { $0 > 96 && $0 < 100 }`), a wall-clock entrance-animation assertion also noted as intermittent in the coder's report. No test was altered to hide it. Final lines:

```text
✔ Suite ComponentRenderTest passed after 8.865 seconds.
✘ Test run with 126 tests in 20 suites failed after 8.867 seconds with 1 issue.
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)
```

`scripts/kit-test.sh --disable-automatic-resolution --filter anchoredCardStartsItsOwnEntrance` — exit 0 on the isolated recheck:

```text
✔ Test anchoredCardStartsItsOwnEntrance() passed after 0.531 seconds.
✔ Suite PartTwoFixRoundOneTest passed after 0.531 seconds.
✔ Test run with 1 test in 1 suite passed after 0.532 seconds.
```

After deleting all scratch tests, the required final command, `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests`, **exited 0**. Final lines:

```text
✔ Test "Added: rotation cancels a tap curl animation and restores its live page" passed after 0.378 seconds.
✔ Suite EpubScreensAddedTests passed after 0.379 seconds.
✔ Test heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation() passed after 0.392 seconds.
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.394 seconds.
✔ Test run with 147 tests in 26 suites passed after 0.395 seconds.
```

The named fragment-restoration test was skipped with its Android-only reason. No review scratch test remained in the final suite.

Also ran `git status --short`, `git diff HEAD`, `git diff --check` (exit 0), targeted source/API reads and source/test inventories. `rg` was unavailable; searches used grep/Python within the project. The only observed compile warning was the existing ZIPFoundation manifest's deprecated watchOS `.v4`; no changed-target warning was identified. Logs: `epub-screens-review-scratch.log`, `epub-screens-review-webkit-probe.log`, `epub-screens-review-ui.log`, `epub-screens-review-ui-recheck.log`, `epub-screens-review-final.log` under `YabaiKit/.build/`.

## What IOS_PORT_PLAN.md should say

Slice 53 reviewed, **not ready to mark complete**: recognized-note handling, navigation lifetime, curl deadline and effective tap direction need fixes; the hydration-retry requirement needs an explicit resolution; the fetching step differs. Preserve regression cases for the fixes. Six instrumentation names are accounted for as owner adaptations, with weakened edge/Contents surface assertions; one Android fragment test remains legitimately disabled. Keep iOS compilation, typography, live navigator, Island/rotation/gestures and phone parity checks open. No design-system behavior change is proposed by this review. The plan and design-system files were not edited.
