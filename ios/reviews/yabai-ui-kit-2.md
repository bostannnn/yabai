# Slice 48 review — YabaiUI kit, part 2

Seven findings: **2 P2, 5 P3; no P1**. The suite passes, but the findings below prevent an unqualified parity sign-off.

Reviewed the working tree, `AGENTS.md`, the coder's `yabai-ui-kit-2-swift.md`, the architecture rules, the plan's dated decisions, the phone layout, and the applicable component guidelines. Phone decisions override Android presentation where specified. Paths below are relative to `ios/`; Kotlin component paths abbreviated as **K/** mean `../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/`.

## Findings

### P2 — 1. `onLongClick` requires another action instead of running on the long press

- **Kotlin:** `K/AppListRow.kt:94–98`, the `combinedClickable` registration (contract at lines 49–52).
- **Swift:** `YabaiKit/Sources/YabaiUI/AppListRow.swift:80–86`.
- **Input:** a `Saga` row, `line = "Reading list"`, `onLongClick` that opens the caller's menu, and no custom `contextMenu` builder. Invoke the row's context-menu gesture.
- **Kotlin result:** the gesture invokes `onLongClick` directly, opening the caller's menu.
- **Swift result:** the native menu contains a single **Actions** item; the callback count is still **0**. Selecting that item changes it to **1**. Supplying a custom menu instead also does not invoke `onLongClick` on opening.
- **Evidence: ran.** `nativeMenuCallbackProbe` hosted the actual row in an `NSHostingView`, requested its native context menu, asserted its item title and callback count, then performed its action. This exercises the Mac native context-menu route; it is not an iPhone touch recording.

The native menu builder is a useful phone API, but the retained callback does not preserve its advertised trigger. The fallback needs to invoke the callback on the initiating gesture, or the API migration needs an explicit change of contract rather than a second menu layer.

### P2 — 2. An outgoing toast's action is silently discarded after replacement

- **Kotlin:** `K/AppToast.kt:201–203`; `dismiss` at lines 124–128 guards dismissal, not the subsequent action invocation.
- **Swift:** `YabaiKit/Sources/YabaiUI/AppToast.swift:42–44`, wired into the view at lines 89–90.
- **Input:** show toast A with **Undo**, show B while A is being replaced, then deliver A's already-created action callback (the outgoing notice has an exit transition).
- **Kotlin result:** attempt to dismiss A is a no-op, **A's action runs once**, B remains current.
- **Swift result:** `performAction(id: A.id)` returns before invoking the action: **0 calls**, B remains current.
- **Evidence: ran.** `retiredToastActionIsSuppressed` executed the actual Swift state method and the two statements of Kotlin's action callback against the same stale-ID state; results were 0 versus 1, with B retained in both. No claim is made that an iPhone tap during the removal animation was dispatched in this test.

Keep the original message/action in the rendered callback; the stale-ID guard should protect the current toast from dismissal, not erase the callback. The added Swift test asserting repeated action suppression is additional behavior coverage, not evidence that Kotlin has that contract.

### P3 — 3. Tile rows expand to the available height rather than their intrinsic height

- **Kotlin:** `K/AppTileGrid.kt:59–72` (`height(IntrinsicSize.Min)` on each row); minimum height at lines 97–98 and 140.
- **Swift:** `YabaiKit/Sources/YabaiUI/AppTileGrid.swift:29–39,50–51` (`maxHeight: .infinity` without constraining the grid to its intrinsic height).
- **Input:** width 361; tiles **Books / 1,474**, **Comics / 128**, and More **4 more**. The parent offers 100 or 300 points of height rather than requiring it as a minimum.
- **Kotlin result:** one **56-point** row, sized to its tallest cell.
- **Swift result:** **100** or **300** points respectively; an unspecified-height proposal gives the expected **56**. This changes layout when the grid is placed in a bounded parent.
- **Evidence: ran.** `tileNaturalHeightProbe` rendered the production grid with all three proposals and asserted its actual sizes. `gridsHaveEqualColumnWidths` separately confirmed equal columns; this finding is about vertical expansion, not column width.

Preserve equal cell heights within a row without making the grid consume every offered point vertically.

### P3 — 4. Disabling a settings row fades its selection surface and custom slots

- **Kotlin:** `K/AppSettingsList.kt:122–141,151,168,182,193–208,212–223`.
- **Swift:** `YabaiKit/Sources/YabaiUI/AppSettingsList.swift:82–83`.
- **Input:** Paper, selected **Source** row, `enabled = false`, opaque red 20×20 content in `trailing`, width 300.
- **Kotlin result:** the selection background remains opaque; only the built-in text/icons receive the disabled alpha. The caller's explicitly coloured trailing content remains opaque.
- **Swift result:** opacity is applied after the background to the entire row. Rendered premultiplied RGBA at a background-only pixel is **[106,115,119,128]**, versus **[211,231,239,255]** while enabled. The custom red slot becomes **[181,57,59,192]**, versus opaque **[255,0,0,255]**.
- **Evidence: ran.** `disabledSettingsSlotsAndBackground` rendered both production states and asserted the alpha and pixel differences. The 192 alpha at the slot reflects overlapping faded layers; it is not an opaque custom control.

Apply the Kotlin disabled treatment to the owned foregrounds, leaving the selected surface and caller-supplied slot colours intact.

### P3 — 5. Disabled form rows apply an extra opacity to controls that own their colours

- **Kotlin:** `K/AppFormRows.kt:41–46,58,70,94–99`.
- **Swift:** `YabaiKit/Sources/YabaiUI/AppFormRows.swift:44–48`; nested disabled controls at lines 61–64 and 99–105.
- **Input:** `AppFormRow("Font", enabled: false)` with an explicitly opaque red 40-point control, width 393.
- **Kotlin result:** only the inherited `LocalContentColor` is replaced with alpha 0.42. An explicitly coloured control remains **[255,0,0,255]**. Supporting text explicitly replaces alpha with **0.7**, including when disabled.
- **Swift result:** the whole control becomes **[107,0,0,107]** (0.42 opacity); supporting text is multiplied to **0.294**. A disabled `AppChoiceRow` additionally multiplies the child segment's own disabled opacity by 0.42.
- **Evidence: ran.** `disabledFormRowFadesOpaqueControl` rendered the actual enabled/disabled forms and asserted the opaque versus 107-alpha control. Supporting-text and nested-control multiplication are read directly from the same blanket opacity and the child modifiers; they were not separately pixel-sampled.

Use inherited foreground colour for the form's disabled treatment rather than a second opacity over independently styled controls.

### P3 — 6. Anchored cards have a transition declaration but no entry animation

- **Kotlin:** `K/AppAnchoredCard.kt:56,74–77` initializes an internal false→true visibility transition; fade uses `AppMotion.effects`, scale uses `AppMotion.spatial` from 0.96.
- **Swift:** `YabaiKit/Sources/YabaiUI/AppAnchoredCard.swift:43–54`; the ordinary toggle used by the gallery is `KitGalleryPartTwo.swift:85,91`.
- **Input:** insert the card normally, without a caller `withAnimation`, at anchor `(150,100,40,20)` in a 393×852 host.
- **Kotlin result:** the card itself initiates its fade/scale entrance.
- **Swift result:** it appears without an animated transaction. `.transition(...)` alone does not initiate the transition; neither an internal visibility change nor an animation is supplied.
- **Evidence: ran.** `anchoredCardHasNoOwnEntryAnimation` mounted the production card in `NSHostingView` with a representable reporting its transactions: **[false,false]**, one appearance. A source assertion checked that the card has a transition but no `.animation` or `withAnimation`. No frame-by-frame iPhone recording was made.

The component needs to own the specified entrance, as Kotlin does, rather than relying on undocumented caller animation.

### P3 — 7. Floating panels use a full-host move and the spatial spring for the fade

- **Kotlin:** `K/AppFloatingPanel.kt:320–338`: a bottom sheet moves by **one third of its own height**; an edge panel moves by **28**. Alpha uses `AppMotion.effects`, translation uses `AppMotion.spatial`.
- **Swift:** `YabaiKit/Sources/YabaiUI/AppFloatingPanel.swift:68–75,123`.
- **Input:** portrait host 393×852 with a measured 280-point panel; landscape host 852×393, top-bar inset 64.
- **Kotlin result:** portrait translation is **93 integer pixels** for height 280; the landscape edge-panel translation is **28**. Fading has the effects spring.
- **Swift result:** `.move` is attached to `PhoneFloatingPanelLayout`, which reports the **entire host size**. Its travel is therefore the host's height/width, **852** in these examples, rather than the panel's short offset. Fade and movement both inherit the spatial animation. `slideDistance = 28` is declared but unused.
- **Evidence: source-contract and geometry scratch test ran; animation travel was inferred from the transition's size, not sampled over time.** `panelTransitionUsesFullSlotInsteadOfKotlinDistance` asserted the actual `.move` wiring, the full-container layout size, the unused constant and animation choice, and ran the production placement helper. The layout requirements themselves passed: landscape `(492,64,360,329)`; portrait anchored to the bottom.

The phone decision changes where the panel sits; it does not specify replacing these motion constants. Apply the transition to the panel with the specified offsets and separate fade animation.

## Kotlin tests: 20 faithful, 0 weakened, 0 missing

Checked case names, every input, assertion, tolerance and loop domain. The four classes contain 20 individual Kotlin tests, all represented faithfully in Swift. Geometry type and naming changes are mechanical. The five additional tests in these files do not replace any Kotlin assertion.

| Kotlin class | Case | Result |
|---|---|---|
| AppAnchoredCardPlacementTest | sits under the word, centred on it | Faithful: (360,342) |
| AppAnchoredCardPlacementTest | goes over the word near the bottom of the page | Faithful: (360,1288) |
| AppAnchoredCardPlacementTest | stays inside the gutter at the page edge | Faithful: x=24 |
| AppAnchoredCardPlacementTest | centres without an anchor | Faithful: (410,750) |
| AppFloatingPanelLayoutTest | every placement is a full-width bottom sheet in a compact window | Faithful: all 3 placements, all 4 properties |
| AppFloatingPanelLayoutTest | medium and expanded windows get edge panels | Faithful: both widths |
| AppFloatingPanelLayoutTest | start and end placements are full-height edge panels at the requested width | Faithful: both layouts, all 4 properties |
| AppFloatingPanelLayoutTest | top-end placement is a content-sized card under the bar | Faithful: all 4 properties |
| AppFloatingPanelLayoutTest | default widths match the side sheet for end placements and the contents panel for start | Faithful: 360/400/400 |
| AppReorderTest | an item stays put until its centre crosses a neighbour's centre | Faithful: 90,31,149 |
| AppReorderTest | crossing a neighbour moves one step in that direction | Faithful: 29,151 |
| AppReorderTest | the ends of the list have nowhere further to go | Faithful: -500,500 |
| AppReorderTest | movedItem shifts one element and ignores bad indices | Faithful: all 5 moves/no-ops |
| AppCoverColorsTest | hsl survives a round trip | Faithful: all 5 colours × 3 channels, ≤1 |
| AppCoverColorsTest | dark themes get deep tints and a light accent with dark text | Faithful: all lightness, contrast and hue assertions |
| AppCoverColorsTest | light themes get pale tints and a dark accent with white text | Faithful: both lightness checks, white, contrast |
| AppCoverColorsTest | a light theme's selected container stands off the cream track | Faithful: lightness and both contrast bounds |
| AppCoverColorsTest | a cover without an accent keeps the theme's | Faithful: both fallback ARGB values |
| AppCoverColorsTest | an accent whose text would be too faint keeps the theme's | Faithful: yellow input and contrast ≥4.5 |
| AppCoverColorsTest | contrast ratio follows WCAG | Faithful: 21±0.01 and 1±0.001 |

The yellow-accent Kotlin test checks contrast only, despite its name; Swift preserves that exact assertion. It was not weakened in the port, but neither version's assertion alone proves that the fallback branch was selected.

Added by the coder: 28 tests (5 in those four files, 6 in `PartTwoBehaviorTest`, 17 in `PartTwoRenderTest`). Total YabaiUI tests: 118. No Kotlin test from this slice was skipped. The three logged package skips predate it: the opt-in CoreNetwork benchmark and two CoreModel Kotlin syntax-scanner tests.

## What was not checked

- No Android/Compose execution or newly generated Kotlin JSON fixtures. Kotlin results above come from the owning source and original tests; where a short Kotlin callback or arithmetic branch was transcribed into a scratch test, that is identified explicitly. Do not treat the scratch tests as a Kotlin JVM run.
- No iOS simulator/device build or run, as required by the review boundary. Real touch gesture arbitration, VoiceOver narration, keyboard focus/avoidance, native search-tab cancellation/restoration, navigation Back behavior, Dynamic Island insets and rotation with an actual reader bar remain device checks.
- Native range-slider pointer/AX probes in an offscreen Mac host did not dispatch an interaction or expose the thumb actions. They establish no callback or mapping result. The range formula and its clamp/snap branches were inspected, and the shipped raster tests ran; exact Material RangeSlider gesture arbitration, overlap/tie selection and accessibility adjustment parity are **not established** by this review. There is no independent Material runtime fixture in this slice.
- The synthetic reorder state and swap arithmetic were exercised; dragging the moving handle inside a scrolling phone container was not.
- Real toast hold/swipe gestures and system accessibility-timeout adaptation were not exercised. Real host timers were exercised. Animation frames were not captured; the precise evidence limits are given in findings 6 and 7.
- ImageRenderer cannot render native switches, text fields or scrolling content faithfully. Its yellow placeholders in the gallery are not a component defect or evidence of native correctness.

## Coverage and phone rules

All 21 requested Kotlin files were read and compared with their Swift counterparts; none was omitted. Also inspected the changed segmented/status/tab-bar wiring, the gallery, relevant shared controls, and the source-rule implementations. No exotic-input search was performed.

| Files / area | Checked result and limits |
|---|---|
| AppSettingsList, AppFormRows | Slots, selected/error/status colour branches, chevrons, widths, stacking and defaults compared. Actual 64/52 settings-row sizes and phone/wide form rasters pass. Disabled rendering differs as above. |
| AppCheckRow | Checked/unchecked box, count, share clamp, indent and defaults compared. Both row variants are 52 on the phone, intentionally overriding Android's 44/40. |
| AppBookRow | 40×60 cover, title 15/20 SemiBold, supporting 13/18 with one line by default, number, padding, optional slots/actions. Shipped raster assertions passed. |
| AppListRow | Progress, marks and labels, selection/pressed backgrounds, highlight matching, divider and segment shape compared. Long-click finding above. |
| AppListCover, AppCoverStack | Empty / 1–3 / 4+ mosaic branches, index order, cover count clamp, offsets, rotations, ring, text and optional line checked; shipped LTR/RTL rasters pass. |
| AppCoverColors | Swatch/value contracts, Float HSL conversion, wrapping/truncation, packed ARGB, luminance/contrast, candidate rejection, fallback, tint/container/content/track constants and nullable accent wrapper compared. Original 7 tests and additional arithmetic test pass. No arithmetic difference found in the checked cases. |
| AppTileGrid | Column rule, count including More, two-line labels, role colours, callback routing, equal row cells and selected/More branches compared. Extra height expansion reproduced. |
| AppLetterGrid, AppLetterStrip | Available alphabets, disabled keys, labels/actions, present/missing/current states, downward-first hit testing, bubble offsets, Compact 15-point height checked. Scratch tests cover normal/out-of-range y and empty/present sets; shipped bubble/RTL tests pass. |
| AppTimeline | Preserves input order; no sorting/date conversion is part of this component. Counts, selected/period styles, 40-point rows, first/last rail endpoints, 10/8/14 dots and callbacks compared. Scratch raster verified a three-row timeline, endpoint transparency and the three dot colour roles. |
| AppAnchoredCard | Placement branch order, half rounding, clamp, no-anchor centre, 380 cap, 16 gutter, dismissal/pass-through wiring compared. Additional 72 placement inputs passed an independent transcription of Kotlin's placement formula. Entry animation differs. |
| AppFloatingPanel | Original resolver retained and all five original tests pass. Phone resolver is deliberately separate: portrait 393×852 → bottom sheet capped at 596.4 (70%); landscape 852×393 with 64 inset → (492,64,360,329). Physical right edge holds in RTL. No swipe-down gesture is introduced. Transition differs. |
| AppRangeSlider | Read fraction mapping, clamping, step rounding, thumb selection, callbacks, disabled/RTL paths, histogram square-root heights and scale placement. Raster tests passed for handles/fill, histogram, scale and RTL. Material gesture equivalence is limited as stated above. |
| AppReorder | Adjacent strict-centre crossings, bounds prediction, unequal heights, offset correction, multiple swaps and invalid moves match the checked Kotlin logic. Scratch coverage includes 1,089 array moves/no-ops; shipped state tests pass. Explicit handle and named accessibility moves are present. |
| AppEmptyState, AppTabPill | Drawing geometry and fill, title/body/actions, dimensions, type, colour and count defaults compared; pill selection and effects animation present. Gallery inspected for Paper. |
| AppSearchPanel | Full-screen content with bottom safe-area field, content→footer order, field defaults, explicit Close restoring entry query, and state dismissal callback inspected. The Android anchored-window/keyboard-hidden footer form is intentionally replaced. Native search-role integration remains unverified. |
| AppToast, AppSnackbar | Message/default/icon branches, labels, 4,000/6,000 ms durations, latest-host state, stale dismissal, action/replacement callbacks, obstruction and swipe thresholds compared. Actual toast hosts: both present at 150 ms; normal dismissed/error retained at ~4.25 s; error dismissed by ~6.35 s. Snackbar itself has no timer in either implementation. Outgoing-toast action differs. |

The 1,197 additional pure-logic scratch comparisons were 72 anchored placements, 36 letter hits and 1,089 array moves. They supplement the original tests; they are not generated Kotlin fixtures.

The three source rules and `UISourceRules.swift` are unchanged relative to HEAD. Scratch mutation strings were rejected by all three scanners (own content-top, literal padding, raw Button and SF Symbol), and the real source scans passed. No new SF Symbols, unguarded iOS-only API, feature-level raw controls or feature-level literal tokens were found in this diff. Raw SwiftUI primitives and Kotlin-specific constants inside the kit itself are not the forbidden feature-level usage. Generated token/icon files are untouched.

The new code uses cross-platform SwiftUI. Existing iOS-specific `glassEffect` and `tabBarMinimizeBehavior` paths remain guarded in their owners; Mac Exit/Move command handlers are guarded by `#if os(macOS)`. An iOS compilation still belongs to Claude.

### API/platform differences that need to remain visible in the handoff

- `AppFloatingPanel` drops Android's `width` and `contentPadding`, ignores the retained placement when selecting the phone form, and supplies a header/top-bar inset. The fixed phone form explains the width/placement change; callers must supply the actual bar inset. Its `containerColor` accepts only a token, while Kotlin accepts an arbitrary `Color`.
- `AppSearchPanel` drops `anchor` and the Compose `LazyListState` input in favor of a full-screen SwiftUI scroll container. This is not a port of the floating Android search window. Both native-field and kit-field routes exist; only the kit field has the explicit Close restoration implementation here.
- `AppSnackbar` has no default for `actionContentColor` on its action-bearing initializer (`AppSnackbar.swift:16–18`, versus `K/AppSnackbar.kt:29`). The coder reports the missing inverse-primary token. This is an unresolved design-system/API gap, not evidence of default-colour parity. The review does not choose a new token or alter the system.
- `AppCoverAccentTheme` exposes the full calculated colours via `appCoverColors` and overrides existing primary/selected roles, but cannot override missing generated `readerAccent` roles. Preserve that existing palette gap in the plan.
- Foundation/SwiftUI bindings, builders, geometry and caller-owned observable state replace Compose mechanisms. The additional speech/action labels are present in source; their actual VoiceOver grouping was not tested.

## YabaiUI → CoreModel dependency

`YabaiKit/Package.swift:54` adds this edge; Android `core/ui-components/build.gradle.kts:10–16` depends on ui-theme and libraries, not core:model. Actual production uses:

| Swift file / lines | CoreModel use | Is exact Kotlin string behavior needed on realistic data? |
|---|---|---|
| AppListRow.swift:24,30 | `trimmed`, `caseInsensitiveCompare` for search highlighting | Case-insensitive matching is required: `Night and NIGHT` with query ` night ` produces two matches. Plain `==` is insufficient. Kotlin-compatible helpers avoid locale/Unicode discrepancies. Ordinary whitespace trimming could use Foundation with the same result for normal queries, but a plain equality comparison cannot replace the matching algorithm. |
| AppTileGrid.swift:7–8 | `textEquals`, `textKey` for equality/hash of key, label and supporting | Synthesized equality/hash give the same result for ordinary IDs and normally encoded library labels. The difference guarded here is canonical-equivalence identity, not a demonstrated realistic-data requirement. |
| AppTimeline.swift:7–8 | `textEquals`, `textKey` for equality/hash of key and label | Same conclusion as AppTile. No calendar or chronology logic needs CoreModel. |
| AppLetterGrid.swift:14–20,41 | `ModelStringSet` for available letters | For the supplied one-character Latin/Cyrillic alphabets, ordinary `Set<String>` membership gives the same result. Its ordered-set property is not used to determine the grid's order. |
| AppLetterStrip.swift:14 | `trimmed` before taking the first UTF-16 unit | Leading whitespace must be removed; a plain comparison alone cannot do it. Kotlin's trim versus trimStart does not change the first remaining character. Normal names can be handled without a CoreModel dependency using equivalent trimming, but exact whitespace/character semantics are the purpose of the helper. |
| AppLetterStrip.swift:19–24 | `ModelStringSet`, `textLess` for extras and hits | Ordinary set membership and lexical sorting give the same outputs for these realistic single-letter alphabets. Exact UTF-16 ordering matters outside that domain. |
| AppLetterStrip.swift:46,61,69 | `textEquals` for deduplication, current/bubble selection | Ordinary `==` gives the same result for the generated single-letter keys. |

`KitGalleryPartTwo.swift:2` also imports CoreModel, but contains no direct helper invocation; its available-letter literals are inferred by the component initializers. `PartTwoBehaviorTest` imports it in tests.

This is a new edge relative to Android, but it does not violate the stated dependency ordering or create a back-edge. `AGENTS.md` explicitly says to reuse the existing Kotlin helpers rather than duplicate them when exact string semantics are required. The search matcher is a substantive use; most other uses only preserve distinctions outside the realistic-data domain requested for this review. Do not describe every import as necessary for ordinary alphabet membership or ID comparison.

## Spine test changed by Claude

`FixRoundOneRenderTest.swift:139–146` still compares every channel of every spine pixel and checks buffer sizes. Its tolerance of **1** is bounded; it does not reduce the check to a few sample pixels.

**Yes, it still rejects meaningful theme-dependent shading.** Scratch `spineToleranceRejectsThemeDependentShading` rendered the current production spine for Paper/Sepia/Graphite and applied the exact predicate. It then rendered a mutant with the same gradient stops, alphas and reach, substituting each theme's `onSurface`/`surface` for neutral black/white. The predicate rejected the mutant; Paper versus Graphite had a maximum channel difference of **42**. The current spine passed.

A dependency whose entire rendered effect stays within one channel unit would pass by definition. That is the deliberate noise tolerance, not proof of mathematical theme independence. No production source or existing test was modified for this mutation check. The coder's earlier statement that the assertion was unchanged is superseded by Claude's explicitly identified later diff.

## Files changed, commands and final output

Only persistent review change: **`ios/reviews/yabai-ui-kit-2.md`**. One temporary file, `YabaiKit/Tests/YabaiUITests/Slice48ReviewScratch.swift`, was created and deleted. No source, existing test, plan, Android file, dependency pin, signing, branch or commit changes were made. Logs and renderer artifacts are ignored files under `YabaiKit/.build/`.

Commands run:

- `git status --short`, scoped `git diff`, source/doc reads and line-number inspections. `rg` was unavailable; scoped `grep`, `find` and Python were used.
- `scripts/kit-test.sh --disable-automatic-resolution` before scratch tests: exit 0.
- Scratch runs with `scripts/kit-test.sh --disable-automatic-resolution --filter Slice48ReviewScratch`. Early probe assumptions were corrected (system red was not pure sRGB red; a SwiftUI transaction modifier did not report initial mounting), then the final probes passed. Native pointer/AX probes were inconclusive and removed, as noted above.
- Final scratch result, before deletion:

```text
TIMERS both visible at 150ms; done expired/error retained at 4250ms; error expired at 6350ms
✔ Test toastHostsUseFourAndSixSecondTimers() passed after 6.508 seconds.
✔ Suite Slice48ReviewScratch passed after 6.937 seconds.
✔ Test run with 13 tests in 1 suite passed after 6.937 seconds.
```

- Deleted the scratch file, then ran **`scripts/kit-test.sh --disable-automatic-resolution`** again: **exit 0**. Eight product summaries total **663 tests** (including 118 YabaiUI); the three pre-existing skips are logged. No dependency fetch/resolution was requested.
- `git diff --check`: exit 0, no output.
- `git diff --exit-code` for the three rule files and `UISourceRules.swift`: exit 0, no output.

Final full-suite output lines:

```text
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.051 seconds.
✔ Suite SchemaParityTests passed after 0.051 seconds.
✔ Test "file opener uses WAL and migrates once across reopen" passed after 0.035 seconds.
✔ Suite MapperAndOpenTests passed after 0.054 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.350 seconds.
✔ Suite SQLiteParityTests passed after 0.365 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.365 seconds.
```

Evidence logs: `YabaiKit/.build/slice48-review-baseline.log`, `slice48-review-scratch-final.log`, `slice48-review-tiles.log`, `slice48-review-final.log`.

## What IOS_PORT_PLAN.md should now say

Record the independent slice-48 review as complete with **2 P2 and 5 P3 findings awaiting fixes**; retain the implemented-on-Mac status, 20 faithfully ported Kotlin tests and passing package suite. Do not mark iOS/native interaction parity complete. Record that the tolerance-one spine check passed and rejected the theme-dependent mutation; no new spine source fix was needed in this review. Keep the missing inverse-primary/reader colour roles, the CoreModel edge rationale, and the range/native interaction verification limits visible. No plan edit was made.
