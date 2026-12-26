# Brief 1 of 3: sheets from their edge, and the pieces Filters and Search are built of (iPhone)

For a fresh Codex session, 26 December 2026. Stage 2 of "The plan from here" in `../docs/plans/LOOP_NATIVE_PLAN.md`. Android has it.
Briefs 2 (Filters, Sort) and 3 (Search, empty pages) come after this one and use what you build here.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this
repository. Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test
goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal.
Leave `YabaiUITests/ZDriverScratch.swift` alone: it is a tool of the session that runs you and is deleted later.

**The specification** is the Kotlin, then the design system. Read before you write:

```bash
git diff 93b07d8a..3cb10d36 -- ../core/ui-components/src
```

In `../docs/design/system/project/components/`: `AppSideSheet`, `LoopJackets`, `LoopFacetButton`, `AppCheckRow`, `AppRangeSlider`, `AppTimeline`,
`LoopEmptyMessage`, `AppPanelHeader`. In `../docs/design/loop-system/implementation/STATUS.md` the section "Search, filters and sort".

## 1. The sheets: finish a trial that works

The working tree holds a trial, written and measured on the simulator (60 frames a second in both directions, with the grid of covers behind):
`AppSheetMotion.swift` (numbers), `AppSheetStage.swift` (UIKit), and changes in `AppSheet`, `AppSheetSurface`, `AppSheetBackdrop`,
`LoopColors.behindPage`, `YabaiRoot`. Read it all first. How it works, and stays:

- SwiftUI lays the sheet out once, in place. Core Animation brings the presentation's own layer in from the edge with a `sublayerTransform` and moves the
  app's root view the same way, with one spring and one start time. No frame, safe area or touch target changes, and nothing is laid out per frame.
- A sheet that closes, or whose owner simply drops it (Filters does), is ended at once; a picture of it slides away. So the page takes touches immediately.
- The page's corners are four small shapes in the colour behind the page, not a mask.
- **On the iPhone the page comes to rest with its top edge under the status bar**, not 4 below its middle position as on Android: there the edge would cut
  through the clock. `AppSheetMotion.page(depth:size:statusBar:)`.
- The finger moves the panel in SwiftUI as before; the page follows it one to one and settles with the same spring as the panel.
- The book page keeps its zoom out of the cover, its 22% and a still page. High Contrast, Increase Contrast and an open book keep the page still.
  Reduce Motion fades in 160 ms and moves nothing.

Make it finished code:

- **A sheet over a sheet.** The lower one steps back like Android's `sheetStepBack` (to 94%, 16 up; at the side 97%, 46 towards the start), follows the
  finger of the upper one and is dimmed as deep as the upper one has come in, with its own outline in sight. Do it the way the page does it, on the layer
  of the lower presentation, not with SwiftUI's `scaleEffect` as the trial has it. Best: one small type for "what lies under a sheet" with
  move, follow and settle, which the page and a presentation both are, handed down in the environment; then `dimParentSheet` goes. A sheet over the
  book page leaves it still, as on Android.
- **Sheets drawn inside a page** (`AppFloatingPanel` in the readers, `LoopFlowPanel`): in and out from their edge (the whole height or width of the
  panel) on `AppSheetMotion.arrive` and `.leave`; the page under them stays still; Reduce Motion fades.
- **The header leads**: in `AppSheetLayout` the content and the foot follow as one block, 76 later at the bottom, 74 at the side, and fade in
  (`SheetMotion.kt`: `blockFollowsSheet`, `FadeLead` 1.15). An offset and an opacity on the block, never a new layout of the rows; not with
  Reduce Motion, not for the book's zoom, not on the way out. Keep it in one place so it can be switched off if it costs frames.
- A sheet that changes sides because the phone was turned tells the page behind. A page that is still when a sheet opens stays still until it closes.
- Name things by what they do, drop what the trial left unused (`AppSheetMetrics.animation` where nothing needs it, `backdropOpacity(nested:)`), keep
  `AppSheetSurface` readable: if it grows past what one file should hold, split it.
- macOS builds only for tests: everything UIKit stays behind `#if os(iOS)`, the numbers and decisions stay testable on the Mac.
- Tests: the numbers (rest place with and without a status bar, side, corner lead, `time(covering:)` against the spring's own formula, a flick is faster),
  the owner rules in `AppSheetBackdrop` (a late callback of an old sheet, a second sheet that opens while the first leaves, follow and settle),
  the still page's four reasons, a Paper and a dark colour behind the page. Correct `AppSheetSurfaceTests` where it tests what is gone.

## 2. Pieces of the kit

Port them from the Kotlin; sizes are tokens or named `…Defaults`, as in the neighbours. Where a piece exists, extend it, don't add a second one.

- **`LoopJackets`**, `LoopJacketDefaults`, **`LoopJacketChoice`**, **`LoopJacketRow`** (`LoopJackets.kt`). The cover is a view the caller gives per index. The outline and
  the ring of a picked group follow the page in the design system. VoiceOver reads the name beside them, not the covers.
- **`AppCheckRow`**: `supporting`, `jackets`, `found` (marked letters), `share`, `indent`, `enabled`; at least 60 tall, 52 for an indented one, names to two lines.
  This replaces the iPhone's own 44/40 note. Look at every place that uses it (Lists' rules too) and keep them right.
- **`AppRangeSlider`** with round 24 handles on a 4 line, `AppHistogram` 92 tall, and **`LoopNumberField`** (`LoopNameField.kt`). Keep the keyboard and VoiceOver steps it has.
- **`AppTimeline`**, **`LoopFacetButton`** (today `LibraryFacetButtons.swift` in FeatureLibrary draws it), **`LoopCountBands`** (`LoopCatalogControls.kt`): bring to the Kotlin's look.
- **`AppSheetLabel`** with `more`/`onMore` ("All 19" with an arrow, 44 to touch without moving the words), its value in the muted colour; **`AppPanelHeader`** with `beside`.
- **`LoopEmptyMessage`**. `AppEmptyState` stays for a place that has nothing yet.
- `KitGallery`: the new pieces in; `AppTileGrid`, `AppCoverStack`, `AppLetterGrid` out of the gallery (brief 2 deletes them once Filters lets go of them).

Everything grows with the text size (`dynamicTypeSize`): at accessibility sizes a two-column choice is one column, names wrap, nothing is cut. High Contrast
and OLED follow the design system. Touch targets are at least 44. No SF Symbols, no literal sizes in features.

Render tests for the new pieces in Graphite, Paper and High Contrast, at the default and at an accessibility size, in the manner of `PartTwoRenderTest`.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureListsTests'`. A test with waits can fail on a
busy Mac: run such a group again with `--no-parallel` before you call it a fault.

**Report** in `reviews/loop-search-1-kit-swift.md`, short: what you changed by area, what differs from Android and why, questions, what only a
simulator can show, the commands and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
