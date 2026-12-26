# Stage 2 · iPhone sheets and catalog controls

26 December 2026 · Brief 1 of 3

## Changes

- **Sheets.** Finished the trial in `AppSheet`, `AppSheetSurface`, `AppSheetMotion`, `AppSheetStage`, `AppSheetBackdrop`, `LoopColors` and `YabaiRoot`. Split out `AppSheetMetrics` and `AppSheetUnderlays`. Each presentation drives just the layer and tint immediately below it. The rim stays above the tint. Rotation updates the edge. The header leads the body and footer as one block. `SheetPanGesture` handles side pulls. `LibraryBookPage` explicitly keeps book details still even without a cover anchor. Inline readers and `LoopFlowPanel` use a full-panel transition. Updated `LoopFlowControls` and `LoopControlSpecimens` so footer actions also animate out.
- **YabaiUI.** Added `LoopJackets` with its choice and row, `LoopFacetButton` and `LoopEmptyMessage`. Updated `AppBookRow`, `AppCheckRow`, `AppFlowRow`, `AppPanelHeader`, `AppSheetSections`, `AppRangeSlider`, `AppTimeline`, `LoopNameField` and the count bands in `LoopCatalogControls`. Updated `KitGalleryPartTwo`. The three old grids and stacks remain available to existing callers.
- **Library.** `LibraryFacetButtons` uses kit chips and choices. The current model supplies one genre jacket. Brief 2 can fill both reserved slots. `LibraryPagesFilterSection` uses the number fields and a single histogram, including an empty highlighted range. Lists already uses the same settings row and round check as Kotlin.

## Parity and questions

Compared with `93b07d8a..3cb10d36` in `core/ui-components`. The like-named controls above follow Kotlin. The sheet equivalents cover `AppSheet`, `AppSideSheet`, `AppEdgeSheet`, `AppSheetStack`, `BottomSheetMotion`, `SheetMotion` and `SheetStepBack`. Android dialog wiring, retired component removal and remaining Sort and Filters work are outside this brief.

The iPhone clears the clock, uses one Core Animation clock without frame skipping, and releases native presentations immediately while a snapshot leaves. Book zoom keeps its original timing. Side drags start in the header to protect horizontal controls. Inline panels can dim under a chooser but have no separate presentation layer to move. The kit uses Loop font weights and lets text wrap at accessibility sizes. No open design questions.

Of 68 Kotlin unit tests, 10 changed in `SheetMotionTest`. Five have direct equivalents for page movement, stacking, stillness, flicks and resistance. The five Android-specific cases cover Material offsets and keyboard anchors, individual row delays, frame quantization and early page settling. Swift tests cover measured travel, detents, the single block delay and spring timing instead. Added `AppSheetMotionTests` and `LoopCatalogRenderTests`, updated `AppSheetSurfaceTests`, `PartTwoFixRoundOneTest` and `PartTwoRenderTest`. Checked Graphite, Paper, High Contrast and OLED at default and accessibility sizes.

## Verification

The requested selection passed with 839 tests and nine existing theme issues. The focused run includes eight reader checks outside that selection. Final results by test target follow.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'jacketSlotsStayPut|catalogPiecesFit'
✔ Test run with 2 tests in 1 suite passed after 0.368 seconds.

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureListsTests'
━ Test run with 229 tests in 39 suites passed after 1.613 seconds with 9 known issues.
✔ Test run with 144 tests in 29 suites passed after 2.279 seconds.
✔ Test run with 466 tests in 86 suites passed after 13.940 seconds.

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'AppSheetMotionTests|AppSheetSurfaceTests|AppContentSheetRound2Tests|ReaderPanelHeaderAddedTests|ComicSettingsHeaderTests|EpubSettingsHeaderTests'
✔ Test run with 21 tests in 3 suites passed after 0.109 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.246 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.248 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.190 seconds.
```

**iPhone checks pending.** No iOS build or simulator run. Check the full-screen cover and UIKit presentation probe, window snapshots and touch release, layer timing and corners during rotation, nested drags, cover zoom, reader transitions, Reduce Motion and frame rate over the cover grid. Check real Dynamic Type, VoiceOver announcements and adjustments, and the number pad’s Done toolbar. Mac gallery snapshots use read-only numbers because ImageRenderer cannot draw the native editor.

**Suggested IOS_PORT_PLAN.md update.** Stage 2 shared iPhone kit implemented and Mac tests passed. Filters and Sort, then Search and empty pages, remain for briefs 2 and 3. Verify motion and accessibility on iPhone.
