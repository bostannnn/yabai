# Loop shared look — iOS review

**Keep finishing step 2 open.** Selected lists lose contrast in Blueprint, smart rules never display their new icons, and the reorder target shrank. The first two errors survive the updated palette and icon tests.

Reviewed the uncommitted iOS changes against the specified Kotlin changes, tokens and iPhone brief. File references below use the source filename within its named module. Swift sources are under `ios/YabaiKit/Sources` and tests under `ios/YabaiKit/Tests`. Kotlin is the reference only. “Ran” identifies what the temporary Swift tests exercised. Source checks establish wiring only.

## Findings in priority order

### 1. High — Blueprint selected list metadata falls below 4.5:1

Select a list in the Lists row layout. Kotlin `ListsScreen.kt:263,397–399` uses `AppPanelDefaults.containerColor`, which resolves to `soft` in `AppPanel.kt:83–85`. `AppListRow.kt:73–79,110` draws the wash and supporting line over that surface. The contrast target is in `LoopColorsTest.kt:38–41`.

Swift `FeatureLists/ListsScreen+Views.swift:169–184,236–241` still paints `surfaceContainer` behind the row. `YabaiUI/AppListRow.swift:60–67,74–76` correctly uses `mutedOnWash`, but its translucent wash exposes that different base. **Ran** a selected-row render and the same contrast calculation as `YabaiUITests/LoopColorsTest.swift:35–38`. Blueprint gives **4.29:1** on the actual base and **4.52:1** on Loop soft. The rendered background samples were RGB (36, 80, 122) and (42, 77, 110), respectively. The existing test only checks background, soft and raised. Use the shared panel fill for these segments and cover the actual row background.

### 2. High — Smart-list rule icons are mapped but never displayed

Edit a list with an Author rule for Le Guin. Kotlin `SmartListEditorParts.kt:105–110,223–230,265–275` passes the field icon and a 20 dp outer inset. Swift `FeatureLists/SmartListEditorParts+Views.swift:27–31,92–102,105–119` defines `listIcon` but omits the icon argument and forces the top-level inset to zero. Grouped rules also omit the icon. The divider still reserves space for it.

**Ran** a production `SmartListRulesPanel` render. The leading 55 × 60 pixels matched a zero-inset row without an icon and differed from the Author reference. The helper itself returned Author, Clock for Last Read, and Date for Published and Added. Pass `rule.field.listIcon` and the supplied inset to the row.

### 3. Medium — The drag target shrank with the drawing

Drag a filter chip or reorder two sources. Kotlin `AppReorder.kt:162–173` and `AppSettingsList.kt:264–269` now give 22 + 2 × 8 = 38. Swift `YabaiUI/AppSettingsList.swift:8–11`, `AppLayout.swift:17` and `AppReorder.swift:73,100–103` also produce 38 × 38 pt. The iPhone brief requires preserving the previous **40 × 40 pt** hit area. The gesture uses the frame's rectangular content shape. The outer strip of the former target is lost.

**Ran** a two-source handle render at 38 × 38. Read the gesture attachment and the previous 40 pt expectation. `YabaiUITests/PartTwoRenderTest.swift:136–142` now enforces the smaller frame. Keep the 22 pt visual and size the drag target independently.

### 4. Medium — Sheet row dividers lost the Increase Contrast response

Open Reading defaults with two libraries and Increase Contrast enabled in a regular theme. Kotlin `ReadingDefaultsGroup.kt:100–106` and `AppSettingsList.kt:246–253` route the line through the shared divider with Loop hair. The phone previously applied its accessibility override through `YabaiUI/AppDivider.swift:7,14–17` in a Loop sheet. Swift `FeatureSettings/ReadingDefaultsGroup+Views.swift:18,27–30` now reaches a direct rectangle in `YabaiUI/AppSettingsList.swift:165–172`. It only observes the theme.

**Ran** a source and resolved-color check. On Paper the new line has alpha 0.11 even when the previous increased-contrast path would produce 0.75 × 0.6 = 0.45. This is separate from selecting the High Contrast theme. I did not toggle the system setting on a phone.

### 5. Medium — The new weight rule accepts common legacy overrides

Kotlin `UnifiedReaderDesignTokens.kt:41–47` maps semibold and bold to 690 and 780. Swift `YabaiUITests/UISourceRules.swift:69–76` assumes integer size arguments and excludes parentheses from the conditional expression. **Ran** these inputs through `inspect(.weights, …)` for a kit source file. Each returned zero violations.

```swift
LoopControlType.style(12.5, 600, -0.3)
LoopReaderType.style(size, 18, 700)
style.adjusted(weight: isActive() ? 600 : 510)
```

The first two helpers pass the weight through directly in `YabaiUI/LoopFlowControls.swift:5–7` and `LoopReaderControls.swift:16–19`. A direct `.fontWeight(.semibold)` did trigger the rule. Also, the only test invoking the new scan, `YabaiUITests/AppWeightRuleTest.swift:4–8`, is untracked. It ran locally but is absent from `git diff HEAD -- .`. Include that file with the change.

### 6. Medium — Native menu actions bypass the template images

Open Lists → More options → Select several, or a list's context menu → Edit. Kotlin `ListsParts.kt:221–227` supplies the SelectAll and Edit vectors. Swift `FeatureLists/ListsScreen+Views.swift:315–323` and `ListsScreenState.swift:338–340` supply the matching names. Both native action builders still put the custom `AppIcon` view in an HStack, in `YabaiUI/AppNativeMenu.swift:21–24` and `AppCoverControls.swift:55–62`. Neither supplies an Image through `templateImage()` as the tab bar does in `AppTabBar.swift:96–102`.

**Ran** source checks and rendered the 65 template images at 24 × 24 pt. The missing menu integration is confirmed. Whether UIKit drops a particular glyph on device remains unverified.

### 7. Medium — The book's reading choices use navigation and sorting glyphs

Open a comic series and inspect Direction and Open as. Kotlin `LibraryBookPage.kt:174,184` uses Next/Prev and Book/ScrollY. Swift `FeatureLibrary/LibraryBookPageLists.swift:37,47` and `YabaiUI/LoopBookLayout.swift:41–46` pass the generic icons straight through. Right-to-left shows a left chevron, Paged a document, and scrolling a sort symbol. Left-to-right matches.

**Ran** path comparisons for all three mismatches against `LoopIcons.kt:17–18,119–120,137–138`. The current Swift paths are in `Generated/AppIconPaths.swift:73,86,129`. These choices need contextual glyphs while ordinary Back keeps its chevron.

### 8. Low — Sync status uses the group inset outside groups

Show a failed upload or a book removed from the server. Kotlin `AppSettingsList.kt:256–261` resolves the inset to 8 inside a group and 20 elsewhere. In `SyncStatusSettingsPage.kt:138–155,201–225` only the “and N more” line is inside the group. Swift `YabaiUI/AppSettingsList.swift:4–7` makes `rowInset` a constant. `FeatureSettings/SyncStatusSettingsPage+Views.swift:87–108` now gives the last error, explanation and Keep on this device button 8 pt too. They sit 12 pt farther out than intended.

**Ran** the two inset values and checked all four call sites. Preserve 20 pt on the three siblings outside the group.

### 9. Low — Sheet and theme separators use different inks from the kit

Kotlin `AppDivider.kt:12–17`, `AppSheetSections.kt:73–76` and `ThemeSettingsPage.kt:79` use Loop hair. Swift `YabaiUI/AppSheetSections.swift:17–19` applies a second 0.6 opacity multiplier. Outside a sheet, `FeatureSettings/ThemeSettingsPage+Views.swift:74` gets opaque outlineVariant from `YabaiUI/AppDivider.swift:11–17`.

**Ran** Paper divider renders. The sheet separator's alpha was 17/255 versus 28/255 for the row hairline. The theme page resolves to opaque RGB (210, 200, 188) versus Loop ink (27, 28, 31) at 11%. Use a common hairline implementation that preserves the accessibility override.

### 10. Low — Primary actions inherit the generic stroke widths

Use Save rule or Open library. Kotlin `SmartListRuleSheets.kt:164`, `SourceStartFlow.kt:442`, `LoopBookControls.kt:146–147` and `LoopIcons.kt:197–198` specify a 19-unit end glyph with a 2.1-unit stroke in the 24-unit viewport. Swift `FeatureLists/SmartListRuleSheets+Views.swift:139`, `FeatureSettings/SourceStartFlow+Views.swift:431` and `YabaiUI/LoopBookControls.swift:155–156` use the generic 20 pt icon. **Ran** size and stroke checks. The check is 2.7 and the arrow 1.75, yielding 2.25 and 1.46 pt versus 1.66 pt for both Kotlin actions. The shared scaling formula in `LoopGlyph.swift:26–36` is correct.

### 11. Low — List and book titles inherit row-title tracking

For a 15 pt list or book title, Kotlin `AppListRow.kt:103–107` and `AppBookRow.kt:40,59–61` copy titleSmall, whose spacing is −0.020 em in `UnifiedReaderDesignTokens.kt:70`. Swift `YabaiUI/AppListRow.swift:66` takes `AppBookRowDefaults.titleStyle` from `AppBookRow.swift:9`, which copies rowTitle at −0.0225 em. **Ran** the style comparison. Size, line height and weight agree at 15/20/690. Swift tracks at −0.3375 pt versus −0.3000 pt. `PartTwoRenderTest.swift:95–96` uses the same rowTitle reference and misses the difference. This concerns chrome only.

## Test accounting and coverage

The reference diff touches **six Kotlin test methods**. **Five** have faithful coverage for applicable iPhone behavior, **zero** applicable cases are weakened or missing, and **one** wallpaper-only grouping case is excluded by the brief. The five cover selected contrast, changing from system to Graphite, Dark before Light, resolving device appearance while retaining a fixed theme, and reading the old system value. The mixed resolution case omits its Android wallpaper assertion. `UnifiedReaderThemeAddedTests.swift:10–27` separately pins Sepia to its exact palette.

One existing Swift regression check relaxed the previous touch-area requirement (finding 3). The weight rule has demonstrable blind spots (finding 5). I found no deleted applicable Swift test without replacement. Both selected row types consume `mutedOnWash` for Panel Pop, Blueprint, Terminal 95 and VHS Night. Library and Lists sort choices use the correct Author, Date, Clock and Issues mappings where applicable. All 15 Material roles match. I found no changes to reader book-body text, navigation callbacks, identifiers or explicit accessibility labels in the reviewed diff.

## Verification and limits

Only `ios/reviews/loop-shared-look.md` remains from this review. I removed the two review scratch files and left all pre-existing work untouched. No Android execution, whole-package test run, simulator, device, VoiceOver session or live interaction testing. The scope was the shared-look changes and their consumers. Android wallpaper, splash and toolbar behavior were excluded.

A macOS ImageRenderer probe gave 67 pt for both Large and Accessibility 3. This was inconclusive for system Dynamic Type. Injecting the kit's scale as its accessibility tests do grew the row from 67 to 108 pt at 2×. The Settings title follows the brief's explicit Loop exception to the older screen-title rule.

Ran both requested `git diff HEAD` scopes and `git diff --check HEAD -- .` (clean). Generator checks and final focused run, including ten temporary review tests, gave **101 passed with nine existing known issues**. The scratch assertions verified the observed differences.

```text
python3 scripts/gen-icons.py --check
AppIconPaths.swift is up to date.
python3 scripts/gen-tokens.py --check
DesignTokens.swift is up to date.
python3 scripts/test-gen-icons.py
Ran 5 tests in 0.009s
OK
python3 scripts/test-gen-tokens.py
Ran 17 tests in 0.081s
OK
scripts/kit-test.sh --disable-automatic-resolution --filter 'ReviewLoopSharedScratch|AppWeightRuleTest|IconParserTest|PartTwoRenderTest|LoopColorsTest|TypographyAndCountTest|AppThemeAddedTests|ThemeSettingsPageTest|SettingsStateCoordinatorTest|SourceNavigationScreensTest|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest|ControlsAccessibilityTests|ReviewLoopRulesScratch|UnifiedReaderThemeAddedTests|AppSectionHeadingRenderTests|FixRoundOneRenderTest|DesignTokensTests'
Build complete! (5,01 secs)
━ Test run with 84 tests in 14 suites passed after 1.172 seconds with 9 known issues.
✔ Test run with 13 tests in 3 suites passed after 0.027 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.003 seconds.
✔ Test run with 1 test in 1 suite passed after 0.158 seconds.
```

**Suggested IOS_PORT_PLAN.md entry** — Shared Loop styling implemented, review open. Resolve selected-row contrast, rule icons, interaction and remaining parity findings before device acceptance.
