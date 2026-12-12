# Slice 60 review — Settings and first launch

**Changes requested.** The five required Mac filters passed. The main risks are losing a pending first sync during restoration and sending edits to an obsolete callback.

Kotlin references below use the Settings package unless another module is named. Swift references use `YabaiKit/Sources/FeatureSettings` unless qualified. I read Kotlin and ran Swift probes on macOS. The scratch assertions characterize the observed results, so a passing probe can reproduce a defect.

## Findings

### 1. First launch cannot restore a pending sign-in or the original Back destination

**Ran** the mounted flow and a separate owner reconstruction. Kotlin `SourceStartFlow.kt:86–89,101–118,242–248,263–266` and `app/SourceStartRoute.kt:38–42,59–73`. Swift `SourceStartFlow+Views.swift:6–14,52–66,130–155,191–194`.

Choose Grimmory from first launch, tap Connect and save the screen state while sign-in is pending. Restore with the session now stored, connecting false and no previous sync. Kotlin saves the chosen page separately from the original direct-entry argument and saves the pending flag keyed by source. It calls `onServerConnected(.GRIMMORY)` then `onSync()` once. Back returns to choices.

Swift can retain the same owner in memory. A new owner starts with no pending sign-in and only accepts `initialServer`. Replaying the original request opens choices. Passing Grimmory to recover the page instead produced **zero** connected callbacks, “Sync now” and Back closing the flow. The continuously mounted control delivered one connected callback and cleared the flag. Line 46 has no public way to restore these values independently. Preserve the source and pending intent separately from the entry route. An ordinary saved session without that intent must still skip automatic sync.

### 2. Filter changes can go to the previous host callback

**Ran** with `NSHostingView`. Kotlin `FilterChipsSettingsPage.kt:94–109,118–131` and `core/ui-components/AppReorder.kt:37–39`. Swift `FilterChipsSettingsPage.swift:11–16,35–58,65–76,108–111`.

Mount Kavita with Library, Pages, Series and callback A. Replace the callback with B while keeping the panels equal, as when rebinding a preferences controller. Move Library below Pages, hide Series and tap Reset. Kotlin reads the latest move callback through `rememberUpdatedState` and binds the current click handlers. All three should reach B. The retained Swift owner sent **all three to A**. Updating both the panels and callback to C made the next change reach C. The owner refreshes its callback only when the panel map changes or on initial appearance.

**Also reproduced in the pre-existing Source order group.** Kotlin `feature/navigation/DrawerOrderSettingsGroup.kt:44–49` uses the same latest-callback helper. Swift `SettingsScreen.swift:110–111` passes the current closure, but `FeatureNavigation/SourceOrderSettingsGroup.swift:24–30,51–53` refreshes it on appearance or order change. The same replacement followed by a move called A, then C after the order changed. This second issue belongs to FeatureNavigation. The probes invoked the mounted owners' move callbacks, without simulating touch gestures.

### 3. Restoring a Settings page loses the user's selection and edit state

**Ran** page-key reconstruction and fresh-owner checks. Kotlin `FilterChipsSettingsPage.kt:57`, `SourceSettingsPage.kt:83`, `ServerConnectionForm.kt:88`, `SourceLibraryGroup.kt:147`. Swift `SettingsPage.swift:39–52`, `SettingsLayout+Views.swift:4–18`, `FilterChipsSettingsPage.swift:7,65–76`, `SourceSettingsPage+Views.swift:36–47`, `ServerConnectionForm+Views.swift:4–9,74`, `SourceLibraryGroup+Views.swift:71–82`.

Select Grimmory in Filter chips and restore the saved `filter_chips` page after the view state is gone. Kotlin's saveable selection is Grimmory. Swift recovered the page but selected **Kavita**, so further changes target that library. The same gap applies to a connected server with Edit open, password visibility toggled or failure details expanded. Those saveable flags each reset to false in newly constructed Swift owners. None can be supplied through `SettingsScreenState`. This concerns restoration of an existing screen, not an ordinary pop and fresh visit. The password itself is outside this state.

### 4. The System tile previews the forced app appearance

**Ran** 361-point content renders inside the production theme modifier, the content width at 393 points. Kotlin `ThemeSettingsPage.kt:137–141` and `ThemeMode.kt:19–29` use the option's own swatches. The iPhone-specific reference is `SettingsScreen/README.md`, Device → System, and `UnifiedReaderTheme.swift:4–23,43–54`. Swift `ThemeSettingsPage+Views.swift:13–20,28–38,60–66` reads the scheme set by `YabaiUI/UnifiedReaderThemeTokens.swift:14–16`.

With a dark enclosing appearance and Paper selected, System should preview Graphite. Its background pixel at (20, 125) matched System in light mode instead. With a light enclosing appearance and Graphite selected, the preview matched System in dark mode. The sampled BGRA values were [240, 248, 255, 255] and [20, 18, 16, 255] respectively. The page passes the overridden content scheme to the correct palette resolver. The test in `SettingsScreensAddedTests.swift:146–159` supplies the Boolean directly and misses this wiring.

### 5. Derived models are rebuilt while rendering

**Read the call sites and ran focused checks.** Kotlin `SettingsScreen.kt:82–84` remembers ordering by sources and order, and `SourceSettingsPage.kt:51–56` remembers joined defaults by the two library lists. Kotlin `SourceStartFlow.kt:101–114,279–286` needs status and first-sync information on the signed-in page. The brief also requires Swift bodies to bind previously derived models.

- Swift `SourceStartFlow+Views.swift:158–167,185–190,69–76,90–100` filters and maps choices or constructs a connect model during rendering. With a stored session and one Manga library, the probe found a joined defaults row and a Library presentation inside the first-sync model, though that screen displays neither. `SourceSettingsPage+Views.swift:26–32,50–56` rebuilds the join even when only connection progress changes.
- `ThemeSettingsPage+Views.swift:13–21,30–38` rebuilds all groups and resolves every preview on body evaluation. `FilterChipsSettingsPage.swift:21–25,91,101` refilters hidden panels. Two reads with unchanged Library and Series selection yielded equal ten-panel arrays in distinct buffers. `SettingsScreen.swift:50,68–72` and `SettingsHub+Views.swift:106–115` also sort on initialization and derive the hub in the container's content closure.

These are violations of the requested ownership rule. I did not measure frame times. The displayed group order and counts matched the reference.

### 6. Fast sync duplicates an existing source policy

**Read and ran the two profile cases.** Kotlin `app/SourceStartRoute.kt:105–109` obtains this decision from the profile and `SourceLibraryGroup.kt:77–85` uses the supplied action. Swift `SourceLibraryGroup+Views.swift:25` hard-codes `.KAVITA` despite `CoreModel/SourceProfiles.swift:179,212` already exposing `showsSettingsFastSyncAction`. Both approaches currently produce Kavita only. This is a source-ownership issue under `ARCHITECTURE_RULES.md:59–70`. Using the profile would preserve the requested gate even when a host passes both callbacks.

### 7. The coder's report omits three existing tests from its totals

**Ran** a name and disabled-test inventory. `reviews/settings-screens-swift.md:70` reports 52 Kotlin and 49 executable ports. Kotlin `src/test/…/SourceSettingsOrderTest.kt:18,30,38` and Swift `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift:37,80,86` add three matching order, fallback and summary cases. The actual totals are **55 and 52**. This is a reporting error only.

## Test fidelity and verification

- **Slice 60 composables** have 0 Kotlin tests, 0 to port, 0 weakened and 0 missing. The slice adds 15 Swift tests across SettingsScreensAddedTests (8), SettingsFlowAddedTests (6) and SettingsRendersAddedTests (1). They check actual labels, state, ordering, action gates, callback sequences, picked URLs, notice blocks and render dimensions and pixel variation. The notices test checks headings and shared content, so I verified source bytes independently.
- **Whole Settings module** has 55 Kotlin cases, 52 faithful executable ports, 0 weakened, 0 missing and 3 previously disabled by decision. The skips cover legacy SharedPreferences migration and two Expanded side-pane cases. I matched all 55 names, used the slice 19 review for the unchanged 49 executable cases and compared the three subsequent order tests directly. No existing tests changed.
- **Coverage** included all 13 requested Kotlin files and Swift counterparts, grouped in the findings and checks below. No in-scope file was omitted. Expanded layouts, the updater, actual Tags content and app integration remain outside this slice.
- **Routing and effects.** Checked parent and notice bindings, transition selection, scroll callbacks, the sign-in task keys and callback order, Translation observation and notice loading. The mounted Tags probe reported false, true with the current callback, then false on pop. A cancelled first-sync task delivered no connection callback and the cancelled notices load published nothing. No new detached task found. The existing Translation service owns its longer-lived work through the supplied scope.
- **Content.** Checked `SettingsHub.kt`, `SettingsLayout.kt`, `SettingsPage.kt`, `ReadingDefaultsGroup.kt`, `SyncStatusSettingsPage.kt`, `LicensesSettingsPage.kt` and the other seven files cited above. Inspected the hub, connected server, both native forms, launch choices, first sync, theme and queue renders. Checked optional rows, edit controls, error and failed-cover states, menu actions, Connect validation, stacked defaults, the six-row queue cap, gone books, retry and Keep. No additional copy mismatch found. Production Settings has no “tablet” occurrence. The agreed System, source menu, About and iOS notices mappings apply.
- **Notices.** The bundled parser produced Manrope, Material Symbols Rounded, GRDB.swift, Readium Swift Toolkit, ZIPFoundation, Unrar.swift, CryptoSwift, DifferenceKit, Fuzi, SwiftSoup and Zip. A local byte comparison matched the exact 13 files under the corresponding full-text headings, including the OFL, all nine package licences, UnRAR and both Navigator font licences. The MiniZip and SDK zlib extracts and the Android icon wording matched. Checked all 11 pins and manifests. GCDWebServer and SQLite.swift are only reachable through the two unused Readium adapters. No linked package missing or test-only package listed.
- **Boundaries.** The manifest adds exactly FeatureNavigation, FeatureTranslation and the copied resource. No cycle or theme-file change. The only kit change is the defaulted optional field role and its iOS modifiers. The picker requests one `.item`, passes the original URL and ignores failure and cancellation. The three source-rule suites include FeatureSettings and passed. No new Stump reference, SF Symbol, raw sheet, alert, confirmation dialog or literal feature font size found.

## Commands and final lines

Ran `git status --short`, `git diff HEAD`, source and manifest inspections, local Python byte comparisons and `git diff --check` (silent). Each test command used the existing offline resolution.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Test run with 103 tests in 21 suites passed after 3.602 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureNavigationTests
✔ Test run with 21 tests in 5 suites passed after 0.014 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureTranslationTests
✔ Test run with 92 tests in 12 suites passed after 0.885 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
━ Test run with 140 tests in 24 suites passed after 2.914 seconds with 9 known issues.
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test run with 302 tests in 48 suites passed after 0.340 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter Slice60ReviewScratch
✔ Suite Slice60ReviewScratch passed after 1.519 seconds.
✔ Test run with 9 tests in 1 suite passed after 1.519 seconds.
```

The nine known issues are in the existing AppThemeAddedTests. The only build warning seen was ZIPFoundation's deprecated watchOS v4 declaration. An intermediate scratch run failed to reflect a private Edit wrapper. I replaced that check with direct owner reconstruction and reran all nine probes. Deleted `YabaiKit/Tests/FeatureSettingsTests/Slice60ReviewScratch.swift`. The only review file left is `reviews/settings-screens.md`.

## Limits and plan handoff

No full suite, Android execution, simulator, device or linked iOS binary check. The reconstruction tests model saved inputs and fresh owners. They do not simulate OS process termination. The Mac probes do not establish native interactive swipe or nested restoration behavior, keyboard AutoFill, drag versus scrolling, menu touch behavior, Files provider access, live server sync or Translation prompts.

Keep line 60 open for the findings and device checks. Line 46 still owns scene persistence, the first-launch gate, controllers, callback wiring, sync projection and the persistent Files presenter. No plan or design-system edit made.
