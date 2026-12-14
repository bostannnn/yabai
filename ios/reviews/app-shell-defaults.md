# Slice 71 review · App shell and iPhone defaults

## Findings

### P3 · The tablet-gutter test lost its Kotlin display name

**Ran** a scratch source comparison and the Swift test. Of 35 Kotlin test names present in HEAD, one no longer matches.

- **Input** — Look up the test by the name in `../feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryGridConfigurationTest.kt:104–117`, `large covers, the default, keep their column counts with the tablet gutter`.
- **Actual** — `YabaiKit/Tests/FeatureLibraryTests/LibraryGridConfigurationTest.swift:70–79` registers `large covers, the Android default, keep their column counts with the tablet gutter`. The original name no longer finds the Swift case. The function is still `gutter()`. Its five Large cases still return 2, 4, 4, 6 and 6 columns as Kotlin expects.
- **Expected** — Restore the exact Kotlin display name at line 70. Keep `largeLibraryGridCellSizeDp` at line 78 and put the Android-default clarification in a comment.

No P1 or P2 findings. I found no functional regression in the reviewed paths.

## Test counts

All **35** relevant Kotlin library cases have Swift counterparts. Counting by the behavior under review, **32 faithful, 3 adapted for the iPhone default, 0 weakened by this slice, 0 missing**. The name discrepancy above is included in the faithful behavior count.

| Kotlin suite | Faithful | Adapted for Small |
| --- | ---: | ---: |
| LibraryGridConfigurationTest | 14 | 0 |
| LibraryViewModeTest | 1 | 1 |
| LibraryBrowseOptionsSelectorTest | 4 | 1 |
| LibraryBrowsePreferencesStoreTest | 7 | 1 |
| LibraryBrowseStateCoordinatorTest | 6 | 0 |

The three adaptations cover the literal default, initial slider label and reset to an omitted key. Each has a `layout.md` comment. All five selector cases already exercise Swift state and callbacks in place of Compose interactions. Counting that platform adaptation too gives 28 unchanged logic cases and 7 adapted cases, with one overlap between the two kinds of adaptation.

Five existing Swift-only cases use 176 in place of 96 to keep exercising a stored non-default value in both codec round trips, default removal, silent setters and fallback. The five **new** Swift tests check app initialization, both preference stores, the exact thumbnail boundary, chip selection and both routes at 393 points. All ran. The seven Android splash tests have no direct Swift ports. I checked the two applicable static layering and device-palette cases against the resources and rendered pixels. The remaining five cover Android animation, theme styles, System Dynamic and handoff.

## Verification

### Library

Compared `git grep` at HEAD with the working tree. Of 12 source occurrences of `defaultLibraryGridCellSizeDp`, 11 define or use the default and one sets the Large thumbnail boundary. Of nine test occurrences, eight concern default inputs, reads or resets and one selects Large for the tablet gutter. The two screen and shelf-browser initializers previously spelled Small directly. The shelf strip remains fixed at Small.

Ran four temporary Swift tests. The fresh store, browse state, metrics and app state start at 96. I checked the live flow, both raw keys, both decoders and startup state on reopening. Returning to Small removed both keys. The chip column assumes default sort, no lock and no fade. The shelf browser's selection also followed the size.

| Size | Stored value | Thumbnail | Chip selected | All books / series columns |
| --- | ---: | --- | --- | --- |
| Tiny | 70 | Grid | Yes | 4 / 4 |
| Small | absent | Grid | No | 3 / 3 |
| Medium | 140 | Grid | Yes | 2 / 2 |
| Large | 176 | GridLarge | Yes | 1 / 1 |
| Huge | 240 | GridExtraLarge | Yes | 1 / 1 |

Both routes used eight issues, 393 points, two 16-point gutters and a 16-point gap at 2× and 3×. Two Large cells need 368 points inside the gutters and only 361 are available. The unchanged formula therefore gives one Large column at this width. `libraryGridPresentation` agreed with `libraryGridColumns` for every preset.

Compared inputs 1 through 300 against `LibraryGridConfiguration.kt:30–45,108–117,172–178,269–274`. Swift `LibraryGridConfiguration.swift:77–98,121–129,159–163` preserves both raw thumbnail boundaries (176 and 200), the Large fallback and the legacy 160 and 200 mappings to 176. The codec, store, state coordinator, sort and shelf rules match their Kotlin counterparts with the requested default change. No migration. Previously omitted Large and a fresh install both read Small.

### Launch and icon

- **Ran and inspected** all four PNGs. A scratch renderer reused the generator's path parser, applied the static XML's single nonidentity transform directly and drew fills and strokes separately in document order with the front-cover clip. All four reference PNGs matched byte for byte. At 3× the visible bounds are x 267–596 and y 205–658 on the 864-square canvas. Both scales give a 288-point image. Eye, head, body and cover samples were opaque. The corner was transparent. Paper and ink matched `#FFF8F0 / #405F6B` and `#101214 / #B7C7D9`.
- **Ran and inspected** the Android foreground, 1024-square RGB icon and compiled 120-pixel icon. The foreground spans rows 60–371. The centered 288 crop would cut 12 rows at each end. The centered 316 crop reduces the scale by 8.86% and leaves the horns and base inside the PNG. Artwork bounds are x 144–875 and y 5–1018 on `#FFF4E8`. No alpha channel.
- **Ran** standalone iPhone catalog compilation. The root and all three sets have valid metadata. The compiled catalog contains two LaunchBackground colors, four LaunchMark images and an opaque AppIcon from the single universal iOS entry. **Read** `Yabai/Info.plist:5–13` and the project diff. Both names match exactly, safe-area adjustment is false, and Debug and Release only add AppIcon and drop the empty launch generation flag. Signing and startup code are unchanged.
- **Ran** the generator offline against a scratch copy. All nine files matched. Altering the scratch image-set JSON made `--check` exit 1. The script uses Foundation, CoreGraphics and ImageIO.

### Commands and final output

From `ios/`. The initial scratch build needed a missing CoreModel import in the temporary test. After adding it the four scratch cases passed. The separate name comparison failed as described under P3.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice71Review
✔ Test run with 1 test in 1 suite passed after 0.152 seconds.
✔ Test run with 2 tests in 1 suite passed after 2.750 seconds.
✔ Test run with 1 test in 1 suite passed after 0.007 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'LibraryGridConfigurationTest|LibraryViewModeTest|LibraryBrowsePreferencesStoreTest|LibraryBrowseOptionsSelectorTest|LibraryBrowseStateCoordinatorTest|LibraryBrowsePreferencesCodecAddedTest|LibraryParityAddedTest|AppUiStateAddedTest|addedAllBooksAndSeriesStartWithThreeColumnsAt393Points'
✔ Test run with 1 test in 1 suite passed after 0.159 seconds.
✔ Test run with 57 tests in 7 suites passed after 3.179 seconds.
✔ Test run with 9 tests in 1 suite passed after 0.017 seconds.

python3 YabaiKit/Tests/FeatureLibraryTests/.slice71Names.py
AssertionError: ['large covers, the default, keep their column counts with the tablet gutter']

swift -module-cache-path YabaiKit/.build/module-cache scripts/gen-launch-assets.swift --check
Launch assets and app settings are current.
plutil -lint Yabai/Info.plist Yabai.xcodeproj/project.pbxproj
Yabai/Info.plist: OK
Yabai.xcodeproj/project.pbxproj: OK
git diff --check
(no output)
```

The standalone `xcrun actool --compile` run for `iphoneos` produced `Assets.car` and `partial.plist` despite unavailable CoreSimulator services. I inspected the compiled renditions with `xcrun assetutil --info`. The package build reported the existing ZIPFoundation watchOS deprecation.

Only `reviews/app-shell-defaults.md` remains from this review. All scratch files were deleted. For `../IOS_PORT_PLAN.md` line 71, record the static device-appearance launch assets, Android-derived icon and shared Small default without migration. Supersede the old 176 logic-default note. Keep the Large threshold at 176 and device verification pending.

## What I did not check

I did not run the full suite, Android tests, an Android rasterizer or an app build. The reference render shares the path parser. The store checks ran in one process. On the simulator, verify the bundled launch dictionary, centered art in both appearances, handoff to an opposite saved theme, the masked Home Screen icon, both three-column grids, and a Large choice across relaunch. On the phone, check snapshot caching after updates and appearance changes, cold-start timing with the real library, and icon sharpness, masking and derived variants.
