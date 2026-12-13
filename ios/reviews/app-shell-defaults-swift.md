# Slice 71 · App shell and iPhone cover defaults

Walkthrough 1 findings 2, 11, 5 and 7. The system launch screen uses the static Android resting pose in the device appearance. The Home Screen icon uses the Android foreground. All books and series issues share Small as their starting size.

## 1. Files created or changed

Paths are relative to `ios/`. Each brace lists separate files.

- Changed `Yabai.xcodeproj/project.pbxproj` and `Yabai/Info.plist`. Both app configurations select AppIcon and drop the empty launch-screen generation flag. The existing plist supplies the launch dictionary. Signing, target membership and startup code are unchanged.
- Added `scripts/gen-launch-assets.swift` and `reviews/app-shell-defaults-swift.md`.
- Added under `Yabai/Assets.xcassets/`
  - `Contents.json`
  - `LaunchBackground.colorset/Contents.json`
  - `LaunchMark.imageset/{Contents.json,LaunchMark@2x.png,LaunchMark@3x.png,LaunchMark-dark@2x.png,LaunchMark-dark@3x.png}`
  - `AppIcon.appiconset/{Contents.json,AppIcon.png}`
- Changed under `YabaiKit/Sources/`
  - `FeatureLibrary/{LibraryGridConfiguration.swift,LibraryScreenState.swift}`
  - `FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift`
- Changed under `YabaiKit/Tests/`
  - `AppCoreTests/AppUiStateAddedTest.swift`
  - `FeatureLibraryTests/{LibraryBrowseOptionsSelectorTest.swift,LibraryBrowsePreferencesCodecAddedTest.swift,LibraryBrowsePreferencesStoreTest.swift,LibraryGridConfigurationTest.swift,LibraryParityAddedTest.swift,LibraryViewModeTest.swift}`
  - `YabaiAppTests/AppFrameTests.swift`

## 2. Android sources and coverage

This is a correction to existing ports. There is no new Kotlin module. I checked the Android grid behavior in `LibraryGridConfiguration.kt`, `LibraryBrowsePreferencesStore.kt`, `LibraryBrowsePreferencesCodec.kt`, `LibraryBrowseStateCoordinator.kt`, `LibrarySortControls.kt`, `LibraryScreen.kt`, `LibrarySupport.kt`, `LibraryShelfItemsSheet.kt`, `LibraryShelfBrowserOptions.kt` and `AppUiState.kt`. The app already passes its size through `LibraryScreenBinding.swift:77` into the home and series branches of `LibraryRoute.update`. `LibrarySeriesPageState.configure` keeps it. Both render `LibraryScreen.swift:59–61`, which calls `libraryGridColumns` with the screen width less two gutters. The fixed Small in the series header sizes the reading card only. The shelf strip also stays fixed at Small.

### Every use of `defaultLibraryGridCellSizeDp`

Line numbers refer to the resulting Swift files. Entries moved to the Large constant are included.

| File | Line and meaning |
| --- | --- |
| FeatureLibrary/LibraryGridConfiguration.swift | 22, default metrics. 77, iPhone default defined as `LibraryCoverSize.Small.cellSizeDp` (96). 161, formerly a threshold, now `largeLibraryGridCellSizeDp` (176) defined at 78. The same constant supplies the Large case at 90 and sanitization fallback at 127. `of` retains its `.Large` fallback. |
| AppCore/AppUiState.swift | 101, app's initial grid size. |
| FeatureLibrary/LibraryBrowsePreferencesStore.swift | 16, preferences constructor default. |
| FeatureLibrary/LibraryBrowseStateCoordinator.swift | 16, browse state constructor default. |
| FeatureLibrary/LibraryBrowsePreferencesCodec.swift | 34, shared missing-key read. 195, omit the default in DataStore. 244, remove the default in the startup batch. |
| FeatureLibrary/LibrarySortControls.swift | 6, initial slider size. 27, compare sanitized size with the default for chip selection. |
| FeatureLibrary/LibraryScreenState.swift | 24, screen input default, previously spelled Small directly. |
| FeatureLibraryShelves/LibraryShelfItemsBrowserState.swift | 51, See all default, previously spelled Small directly. 149, chip selection against the default. |
| AppCoreTests/AppUiStateAddedTest.swift | 33, app state agrees with the shared default. |
| FeatureLibraryTests/LibraryBrowseOptionsSelectorTest.swift | 7, initial selection. 61, default input for the generic menu. |
| FeatureLibraryTests/LibraryBrowsePreferencesCodecAddedTest.swift | 148, write the default to clear the key. |
| FeatureLibraryTests/LibraryBrowsePreferencesStoreTest.swift | 71, reset to default. 74 and 75, wait for that default and assert it. |
| FeatureLibraryTests/LibraryViewModeTest.swift | 10, literal iPhone default assertion. |
| FeatureLibraryTests/LibraryGridConfigurationTest.swift | 78, Android Large preset for tablet gutter counts, now uses the Large constant. |

### Launch art and icon

The macOS Swift generator uses Foundation XML, CoreGraphics and ImageIO. It reads `drawable/launch_mark.xml` from Android resources, preserves XML drawing order, saves and restores each group's transform and clip, and applies translation, pivot rotation and scale in the 288 × 288 viewport. It draws the original lines, cubic and quadratic curves, fills, stroke caps, joins, alpha and front-cover clip. Transparent fills stay transparent. The device aliases in `values/launch_colors.xml` and `values-night/launch_colors.xml` resolve to Paper (#FFF8F0, #405F6B) and Graphite (#101214, #B7C7D9). The PNGs are 576 and 864 pixels square for a 288-point image. `UILaunchScreen` names LaunchBackground and LaunchMark with `UIImageRespectsSafeAreaInsets` false. The existing theme ground takes over when iOS hands off. No hold or app splash was added.

I opened all four generated launch PNGs. The eyes and body are solid, no page shows through, the paws sit above the front cover and the artwork is clear of every edge. A separate ImageIO readback confirmed alpha 255 and the expected colors at both eyes, head, body and front cover in each rendition, and zero alpha at the corner. Visible bounds at 3× were x 267–596 and y 205–658.

I checked `mipmap-anydpi-v26/ic_launcher.xml` and `drawable/ic_launcher_background.xml`. The generator fills #FFF4E8 from `values/colors.xml` and upscales the only color foreground, `drawable/ic_launcher_foreground.png` (432 × 432). Nonzero alpha occupies rows 60–371. The usual 288 crop would remove 12 rows at each end. A centered 316 crop fits all 312 rows plus two source pixels per side for interpolation. Scale is 1024/316 = 3.241× instead of 1024/288 = 3.556×, **8.86% smaller**. I opened the resulting 1024 RGB PNG and the compiled 120-pixel icon. Horns and base fit, with non-background pixels spanning rows 5–1018 in the source icon. iOS derives dark and tinted icons. Android's `ic_launcher_monochrome.png` remains available for a later tinted variant.

## 3. Tests

The five relevant Kotlin library test files already have Swift counterparts for all 35 cases. `LibraryGridConfigurationTest` has 14, `LibraryViewModeTest` 2, `LibraryBrowseOptionsSelectorTest` 5, `LibraryBrowsePreferencesStoreTest` 8 and `LibraryBrowseStateCoordinatorTest` 6. No library case added from Kotlin or skipped in this slice.

Existing tests changed and why

- `LibraryViewModeTest.test1` and `LibraryBrowseOptionsSelectorTest.browseMenuShowsAndUpdatesGridCellSize` assert 96 and “Small” respectively. Both old default assertions are marked adapted for the iPhone in `layout.md`.
- `LibraryBrowsePreferencesStoreTest.defaultSize` has an adaptation comment. The same reset and omitted-key assertions now run at 96.
- `LibraryGridConfigurationTest.gutter` explicitly requests Android Large. All five width/count cases stay the same. Threshold, old-size sanitization and explicit Large expectations remain unchanged.
- `LibraryBrowsePreferencesCodecAddedTest.dataStoreRoundTrip`, `startupRoundTrip` and `removesDefaults` use 176 as the non-default stored value. This keeps both raw-key round trips and removal meaningful.
- `LibraryParityAddedTest.silentSetters` and `fallbackAndCancellation` also use 176 so a missing write cannot pass as a default read.

Five new Swift tests

- `AppUiStateAddedTest.addedIPhoneLibraryStartsAtSmall` pins the app value to 96 independently of the constant.
- `LibraryBrowsePreferencesCodecAddedTest.addedMissingGridKeyReadsSmallAndPickingLargePersistsInBothStores` exercises browse state, preferences, an empty store and both raw keys and decoded values after choosing Large.
- `LibraryGridConfigurationTest.addedSmallDefaultKeepsLargeThumbnailThreshold` checks metrics, Grid at 96 and 175, and GridLarge at 176.
- `LibraryBrowseOptionsSelectorTest.addedSortChipIsClearAtSmallAndSelectedAtLarge` checks both chip states.
- `AppFrameTests.addedAllBooksAndSeriesStartWithThreeColumnsAt393Points` passes app state through the real routes, computes both grids at 393 points and 3× display scale, then verifies a Large choice reaches the series.

The added generator `--check` compares all nine generated files, decodes the icon to check dimensions and alpha, and checks both project configurations and the plist. Of the seven Android launch tests (`AppLaunchSplashResourceTest.kt` 3, `AppLaunchSplashThemeTest.kt` 4), the static layering and device-palette cases are covered by asset generation, inspection and pixel checks here. No direct JVM test port. The other five cover Android animated vectors, theme styles, System Dynamic and the Android handoff, which do not run on iOS.

## 4. Deviations and questions

The iPhone starts at Small. Android's Large preset, legacy 160/200 mapping, 176 image threshold and 200 extra-large threshold are intact. No migration. The old writer removed the key for Large, including an explicit Large choice, so the two histories are indistinguishable. The user never picked Large. An absent key now reads Small, a new Large choice persists as 176, and returning to Small removes the key. No change to Android or the design system.

The iOS launch screen is static and follows the device. Android's saved-theme selection, animated vector and splash hold are omitted by design. No new iOS-only Swift API. System integration uses the launch plist keys and the app asset catalog. The walkthrough's separate launch performance finding is outside this slice.

## 5. Commands and results

Run from `ios/`. Generator commands used `-module-cache-path YabaiKit/.build/module-cache` in the sandbox.

```text
swiftc -typecheck -swift-version 6 -warnings-as-errors -module-cache-path YabaiKit/.build/module-cache scripts/gen-launch-assets.swift
(no diagnostics)
swift -module-cache-path YabaiKit/.build/module-cache scripts/gen-launch-assets.swift
Generated and verified launch assets and AppIcon.
swift -module-cache-path YabaiKit/.build/module-cache scripts/gen-launch-assets.swift --check
Launch assets and app settings are current.
plutil -lint Yabai/Info.plist Yabai.xcodeproj/project.pbxproj
Yabai/Info.plist: OK
Yabai.xcodeproj/project.pbxproj: OK
xcrun actool --compile YabaiKit/.build/slice71-assets --platform iphoneos --minimum-deployment-target 26.0 --target-device iphone --app-icon AppIcon --output-partial-info-plist YabaiKit/.build/slice71-assets/partial.plist --warnings --errors --notices --output-format human-readable-text Yabai/Assets.xcassets
…/slice71-assets/Assets.car
…/slice71-assets/partial.plist
xcrun assetutil --info YabaiKit/.build/slice71-assets/Assets.car  (checked names, counts, scales, sizes and opacity)
Compiled catalog verified
```

Standalone device catalog compilation succeeded. The tool logged an unavailable CoreSimulator service on stderr. No app or simulator build was run.


```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 5.444 seconds.
✔ Suite LibraryScreenTopContentTest passed after 5.448 seconds.
✔ Test run with 369 tests in 68 suites passed after 5.449 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 1.970 seconds.
✔ Suite ListsRouteAddedTest passed after 1.974 seconds.
✔ Test run with 521 tests in 82 suites passed after 1.975 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.140 seconds.
✔ Suite AppListsHostsTests passed after 8.617 seconds.
✔ Test run with 82 tests in 13 suites passed after 8.617 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.034 seconds.
✔ Suite ComponentRenderTest passed after 2.397 seconds.
━ Test run with 141 tests in 25 suites passed after 2.398 seconds with 9 known issues.

git diff --check
(no output)
```

All four filters exited 0 on their final run. The first AppCore run failed only at `DownloadedRemoteComicPageSourceTest.swift:170` (`current != old`, solid RAR cache invalidation). This is listed in the plan's Open questions. It passed on the unchanged rerun. No archive code or tests were edited. The nine known issues are in `AppThemeAddedTests` (six surface aliases and three alpha expectations). Two existing FeatureLibrary device checks require iPhone UI automation for skeleton accessibility and initial grid position. Three AppCore skips cover Android content-URI archive copies. No new skips.

No warnings in changed targets. The build reported an existing ZIPFoundation watchOS version deprecation and redundant try/await warnings in DataGrimmoryTests. Dependencies came from the offline build cache. The full suite was left to Claude outside the sandbox.

## 6. Plan and verification handoff

For `../IOS_PORT_PLAN.md` line 71, record the system launch dictionary, device-appearance assets, Android-derived opaque icon and shared Small default for All books, See all and series issues. Mark the Mac checks passed and leave phone parity pending. Update the earlier FeatureLibrary decision that left 176 as the logic default. Record the no-migration rationale above. Keep 176 for Large, legacy sanitization and thumbnail selection. The shelf strip remains fixed at 96 even with a larger grid.

For the design system, document under `AppLaunchSplash` the iOS 288-point static device fallback, the transition to the saved theme ground without a timer, and the single iOS icon from the centered 316-pixel Android crop. Include the generator and its `--check` command. The existing iPhone Covers rule already specifies Small. Clarify that series issues follow the global size and that Large as a default applies to Android. No plan, parity checklist or design files were edited here.

Claude's simulator checks

1. Build the app and confirm the bundled plist and catalog resolve the named launch image, color and icon. Cold launch in light and dark. Check the centered mark, Paper and Graphite grounds, and handoff to the saved theme without a timed overlay. Also test a saved theme opposite to the device.
2. Check the Home Screen for the actual icon and visible horns and book base after the system mask.
3. At 393 points in portrait with no saved size, verify Small in Sort and view, an unselected chip, three All books columns and three issue columns inside a populated series. Select Large, relaunch and verify both grids follow it. Reset to Small and confirm the shelf strip never changes size.

On the phone, check launch snapshot caching across updates, appearance changes and repeated cold starts, handoff timing with the real library, and icon sharpness, masking and system-derived variants at Home Screen size. These checks are still open.
