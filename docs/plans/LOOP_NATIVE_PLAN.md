# Yabai · Loop on iOS and Android

**20 December 2026 · Paused · Phase 0.3 needs a fidelity pass**

Bring the native apps to [Loop](../design/loop-system/index.html) one complete screen at a time. Work on iOS and Android together. Start with Library on iPhone and Android tablet in landscape. Include an Android phone for the dock. Extend the shared components as each screen needs them.

**Resume here when requested.** Design work is deferred. The current Phase 0.3 implementation is a baseline for comparison and has not received visual approval. Pause Phase 1. Start the next design session with the [Phase 0.3 fidelity pass](#fidelity-pass). Then revisit Library 1.1–1.4 on both platforms. Keep 1.5 and 1.6 on hold until the corrected components and Library have been reviewed and approved. Installing or testing a build does not imply design approval.

## What governs the work

- **Visual target.** The rendered [Loop prototype](../design/loop-system/screens/Yabai.html?view=library&mode=graphite) and its live component examples govern appearance and states. Keep the approved glass dock behavior. Obtain the user's approval before introducing or retaining any other intentional visual difference, including native platform conventions. Record the screen, state, rationale and decision.
- **Written rules.** Cross-check [Library](../design/system/project/components/LibraryHome/README.md), [dock](../design/system/project/components/AppTabBar/README.md) and component notes against Loop. Some notes were changed to describe the first native pass. Review those edits and correct conflicting guidance using the rendered reference and approved exceptions. Never adjust Loop or acceptance criteria solely to make the current build pass.
- **Scope.** Preserve library data, permissions, progress, downloads, sync, account state, source behavior, rendering engines, saved preferences and existing gestures. Keep fallback views available where practical. Review intentional behavior changes separately.
- **Tracking.** This plan sets the review order. The [older roadmap](../design/loop-system/implementation/ROADMAP.md) starts with Book details. Its step IDs below still point to the [192 reference states and native entry points](../design/loop-system/implementation/coverage.csv). Those states include errors and variations of the same screen. Record build-specific results in the [delivery log](../design/loop-system/implementation/STATUS.md).

## Delivery order

Check a phase only after its visual review and relevant behavior checks on both platforms. Existing work can pass by verification.

| Done | Phase | What to deliver | Earlier steps |
|---|---|---|---|
| [ ] | 0 · Foundations and navigation | Type, colour, spacing, surfaces, shared controls and motion needed for Library. Glass phone dock and stable tablet rail. | 0.1–0.2, 2.1 |
| [ ] | 0.3 · Shared components · deferred | Reopen the first pass. Measure Loop, correct the shared components on both platforms, review each state at the same scale and recheck Library 1.1–1.4. | Cross-screen |
| [ ] | 1 · Library | Continue reading, shelves, grid, toolbar, tablet layout, transitions and all key states. | 2.1–2.3 |
| [ ] | 2 · Book details | Reversible cover transition, title hierarchy, primary action, download, membership, issues and adaptive sheets. Return to the same shelf position. | 1.1–1.3 |
| [ ] | 3 · EPUB | Immersive reading, continuous scroll, pages, spread, controls, contents, typography, notes, translation, progress and recovery. | 6.1–6.3, 6.6 |
| [ ] | 4 · Comics and PDF | Page picker, zoom, direction, spreads, continuous comics, last position and format-specific recovery. | 6.4–6.6 |
| [ ] | 5 · Search, filters and sort | Results, counts, active values, clear, dismiss, selection, saved filters, sort and empty states. | 2.3–2.5 |
| [ ] | 6 · Lists | Browse, manual order, smart rules, membership, import and failed edits. | 4.1–4.5 |
| [ ] | 7 · Journal | Aurora overview, periods, day and session detail, ratings, history and accessible charts. | 3.1–3.3 |
| [ ] | 8 · Settings, sources and downloads | Appearance, accounts, import, sync, transfer queue, retries, offline access and Android-only updates. | 5.1–5.5, 7.1–7.3 |
| [ ] | 9 · Final review | Cross-screen consistency, remaining states, themes, performance, accessibility, device checks and regressions. Track release separately. | 8.1 |

## Parallel work

Start each screen with the same reference states. One person integrates the results and resolves differences before the next screen. Keep shared rules under one owner so two platform changes cannot silently redefine the same interaction.

| Owner | In parallel now | After baseline review |
|---|---|---|
| Design and shared behavior | Capture Loop, record measurements, align fixtures and define checks. | Review both builds side by side. Record decisions before updating written rules. |
| iOS | Verify the iPhone layout, native tabs, safe areas and Dynamic Type. | Work in SwiftUI under `ios/`, using `YabaiUI` and the owning feature targets. |
| Android | Verify the landscape tablet, phone dock, system insets and font scaling. | Work in Compose using `core/ui-theme`, `core/ui-components` and the owning features. |

Once Library is stable, the next screen’s captures and test cases can start during the current review. Keep changes to the same navigation host, sheet or shared control together. Complete one reader shell before splitting EPUB, comics and PDF work.

## Phase 0.3 · Shared components

### Fidelity pass

The [first implementation log](../design/loop-system/implementation/STATUS.md#20-december-2026--phase-03--shared-components) records what shipped in the local build. Its intentional differences are open questions. Preserve the first comparison gallery as the before state.

1. **Capture and measure.** Start with Downloads and cover marks. For each state, record the Loop view, platform, viewport, density, theme, text scale, sample data and screenshot. Extract icon paths, stroke widths, control bounds, insets, gaps, corner radii, material, colours, type metrics and motion from the rendered example and its source. Flag conflicts between CSS and the visible result.
2. **Implement shared controls.** Use one reference for SwiftUI and Compose. Extend or replace existing primitives where they diverge. Keep native accessibility, larger touch targets, user data and actions intact. Separate the visible control from its hit area. If a necessary state is absent from Loop, show the proposed treatment and obtain approval before implementing it.
3. **Review one component at a time.** Compare Loop, iPhone and Android at the same logical scale with matching artwork, content and state. Include enlarged crops and the uncropped screens. Check both the isolated primitive and its production use. Document any test-only layout or override. Track visual acceptance separately from build, interaction and accessibility tests.
4. **Revisit Library.** Once approved, use the corrected primitives in 1.1–1.4. Recheck the frame, Continue reading, shelf strip, See all and grid across all densities on iPhone, Android phone and landscape tablet. Compare Loop, before and after. Resolve discrepancies or record approved exceptions before resuming the toolbar and tablet phases.

| Open discrepancy | What to verify on both platforms |
|---|---|
| Icons and toolbar surfaces | Match Loop's path geometry, stroke, weight, glyph size, backdrop and spacing. Replace mismatched system glyphs, including Auto, Single and Spread. Check shelf and pane directions, Search, More, Close and Back. |
| Downloads | Capture idle, active, unknown progress, failed and mixed queues. Graphite currently hides the ring defined in CSS. Review the visible iOS ring and failure symbol and Android fractional ring and dot against that reference. Agree on one treatment before changing it. |
| Cover marks and progress | Match position, priority, contrast and selection outline. Loop uses one leading mark for issue count, download or completed score. Review extra finished checks, secondary badges, the Details affordance, Tiny collisions and reading versus transfer progress. |
| Buttons, typography and spacing | Check font family, size, weight, tracking, baseline, line height, action height, alignment and gaps. Compare primary, tonal, secondary, destructive, disabled, busy and pressed states, including the sheet footer. |
| Choices and switches | Match the underlined tab, segmented selection fill and edge, illustrated choices, selection circles, switch track, thumb and checkmark. Inspect native defaults and large text. |
| Filters and sort | Compare Loop's grouped control, icons, separators, active counts, chips and checks against the separate native buttons. Preserve access to each action. Check the truncated Android search hint while scrolled. |
| Fields and feedback | Compare name, description and search fields, placeholder and focus styling, validation, Clear, loading, errors, notices and retry. |
| Menus, sheets and tablet layout | Compare the iPhone More popup with Loop's sheet and the Android menu with Loop's panel. Check scrim, blur, headers, rows, dismissal and focus. Revisit which pane filters replace on tablet. Track full filter editing in phase 5. |

### Component review checklist

Use the [Loop component examples](../design/loop-system/components/specimens.js) and the [Library](../design/loop-system/screens/Yabai.html?view=library&mode=graphite). Put reusable SwiftUI controls in `YabaiUI` and Compose controls in `core/ui-components`. Keep transfer state, permissions and book data in the owning features. Use native test fixtures to show states that are hard to catch live. Label any state missing from Loop.

- [ ] **Icons and buttons.** Compare shelf visibility, Search, Downloads, More, Close and Back. Check glyph size, stroke, surface, touch target and accessible name. Include idle, active and failed transfers.
- [ ] **Covers and progress.** Check downloaded, downloading, finished with and without a rating, selected and unselected. Test competing marks, Details, busy artwork and Tiny covers. Distinguish reading progress from transfer progress.
- [ ] **Actions and feedback.** Compare primary, secondary, tonal, destructive, disabled and busy actions. Check progress, loading placeholders, notices, errors and retry behavior on their owning screens.
- [ ] **Choices.** Distinguish view tabs, single-choice segments, filter chips, counts, multi-select checks and switches. Check selection by touch and accessibility action.
- [ ] **Inputs.** Compare a single line, description and search. Check placeholder, focused, filled, clear, disabled, error, multiline and keyboard behavior.
- [ ] **Containers and navigation.** Check menu rows, sheet headers and footers, dialogs, dock, tablet rail and dismissal in context. Keep the approved dock behavior from 0.2.

Review the controls first and then check the same code in its real screen. Record which controls were reused, changed or deferred. A sample alone cannot close a screen or establish visual acceptance.

## First review · Library

[Loop iPhone](../design/loop-system/screens/Yabai.html?view=library&size=0&os=iOS&mode=graphite) · [Loop Android landscape](../design/loop-system/screens/Yabai.html?view=library&size=2&os=Android&mode=graphite) · [Earlier native comparisons](../design/loop-system/implementation/native/acceptance/index.html#library)

- [ ] **1.1 Frame.** Match gutters, safe areas, scroll position, toolbar and navigation. Check the first and last rows with the dock expanded and hidden.
- [ ] **1.2 Continue reading.** Compare cover scale, ambient colour, title, author, progress and time remaining. Try neutral art, missing art, long names and large type.
- [ ] **1.3 Shelves.** Check In progress, Up next and Finished, counts, order, See all, single-book cases and independent scroll positions.
- [ ] **1.4 Grid.** Compare cover proportions, type hierarchy, metadata, progress, badges and actions at each density. Verify large text and long translated titles.
- [ ] **1.5 Toolbar.** Check source switching, shelf visibility, menus, search, filters, sort and selection entry points. Full results and editing flows belong to phase 5.
- [ ] **1.6 Tablet.** Verify reading pane and grid alignment, rail, docked filters, rotation and the transition to stacked content.
- [ ] **1.7 Motion and states.** Record scroll, cover opening and return, loading, empty, offline and error recovery. Check reduced motion and focus restoration.

### Before Phase 0 · findings from the initial review

**Phone dock.** Use a floating Liquid Glass dock. Hide it fully as the reader moves down the list and reveal it when scrolling up or returning to the top. Content should flow beneath the glass without jumping. Keep navigation accessible with reduced motion, reduced transparency and high contrast. Keep the wide tablet rail.

- **Loop.** Change the phone `nav` in `screens/base/app.js` and `styles.css`, keeping routing in `screens/flows/shell.js`. The prototype’s `.dock` is the tablet filter panel. Rebuild through `build.cjs` and compare the expanded, hidden and returning states.
- **iOS.** [AppTabBar.swift](../../ios/YabaiKit/Sources/YabaiUI/AppTabBar.swift) already uses system glass tabs. Scrolling down currently leaves Library and Search visible. Preserve Search, tab reselection and accessibility fallbacks when adding full hiding. Update [the current minimized-bar test](../../ios/YabaiUITests/LoopAccessibilityTests.swift) to check visibility, upward return and the last row.
- **Android.** Reuse [SourceNavigationDock.kt](../../feature/navigation/src/main/java/com/example/unifiedreader/feature/navigation/SourceNavigationDock.kt) and the existing glass treatment. Coordinate scroll with the visibility rules in `UnifiedReaderScaffold.kt` and measured insets in `LibraryViewport.kt`. Exercise keyboard, selection, editing and tab return on a phone.

**iPhone Library.** The saved Local example has three books and a Small grid. Loop shows 36 Grimmory books with a two-column grid. Compare like for like before changing defaults. Check whether the title needs the full width above More in [LibraryCoverActionCard.swift](../../ios/YabaiKit/Sources/FeatureLibrary/LibraryCoverActionCard.swift). “Harbour Lights” is already truncated at standard size. Review the stacked reading card at large type. Preserve the deliberate choice to keep the current book in shelf order and the separate Filters and Sort controls.

**Android tablet Library.** The saved 12-book example uses generated jackets and shows three columns. Loop shows four with full artwork. Compare the same logical width and density. Check the cost of the separate toolbar row, the reading pane width, clipped shelf titles and space for author and progress in [the grid](../../feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryGridCoverCard.kt). Preserve the newer search and shelf controls, independent pane scrolling, saved cover sizes and scroll anchor through resize and filtering.

Existing local evidence is in `output/library-controls-review/native/index.html` in the original working tree. These files are untracked. Record fresh captures with the build identifier before relying on them for acceptance.

### Reader and filter cases to carry forward

- [Continuous EPUB](../design/loop-system/screens/Yabai.html?view=scroll) fills the viewport vertically. Chapter spacing scrolls with the content. Verify that progress never covers a line and that the [contents sheet](../design/loop-system/screens/Yabai.html?view=chapters), title and slider agree as the chapter changes. Test chapter jumps and reopening at the saved position. These issues were observed in the prototype. Check each app separately.
- [Filters](../design/loop-system/screens/Yabai.html?view=filters) currently keep Fantasy after either Escape or Show 8 books. The latter can hide the chip under the toolbar. Agree on dismiss behavior before changing it. Verify that active filters remain discoverable and removable.

## Review checklist for every screen

1. Save Loop, native before and native after side by side for each device. Record the OS, build, local edits, viewport, fixture, theme, density and text scale. List any remaining differences explicitly.
2. Inventory the screen’s controls against 0.3. Reuse shared components, compare any new variants side by side and document platform exceptions. Check layout, type, colour, placement and interaction. Record short clips for motion, gestures, dismissal and returning to the same position.
3. Exercise normal, empty, long text, loading, offline and recovery states where applicable. Check Graphite, Paper, High Contrast, large text, screen reader focus, reduced motion and rotation. Recheck all palettes after shared changes.
4. Run the affected Android module tests, UI checks, architecture checks and debug build. Run `ios/scripts/kit-test.sh`, the affected app scheme and simulator UI tests. Separate simulator results from physical-device checks. Verify performance and data preservation.
5. Record what passed, what remains unverified and the next action. Review both platforms together and get visual approval before marking the screen complete.

| Screen | Loop target | iOS before / after | Android before / after | Review | Next action |
|---|---|---|---|---|---|
| Shared components | [Examples](../design/loop-system/components/specimens.js) | SwiftUI simulator gallery | Compose instrumentation gallery | 0.3 deferred | Restart with Downloads and cover marks when requested. Resolve each discrepancy against Loop. |
| Library | Linked above | iPhone 17 · Small | Tablet and phone · Large | Phase 1 paused | Revisit 1.1–1.4 after component approval. Hold 1.5 and 1.6 until visual review passes. |
