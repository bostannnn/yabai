# iOS accessibility and navigation reliability

Three GPT-6.3 Astra sessions worked in the isolated integration checkout based on `ios-port` at `dbee8b7a`. This round adds 22 Swift tests. The changes cover 57 source and 10 test files in YabaiKit. The three reviews list the individual files, Android comparisons and remaining device checks.

- [Navigation](astra-navigation.md) covers search previews, late native field edits, switching tabs, series Back, pending book pages and scene restoration.
- [Library and Downloads](astra-library-accessibility.md) covers VoiceOver actions and labels, selection, reading progress, lists, download status, motion and larger layouts. Download controls wrap locally in FeatureDownloads. The shared AppBookRow stays unchanged.
- [Shared controls and Settings](astra-controls-accessibility.md) covers full keyboard actions, reordered lists, focusable controls, status and password labels, text scaling and progress with Reduce Motion.

## Additional integration fixes

**First launch and Add Source.** In Android `SourceStartRoute.kt` lines 63–67, choosing Files completes setup and selects Local before the picker returns. With the same order on iOS, dismissing Files or importing an unreadable book left the user outside setup. In `Sources/YabaiApp/{SourceStartRoute,UnifiedReaderRoute}.swift`, the picker keeps the original destination. `Sources/AppCore/{AppViewModel,AppOwnerBooks}.swift` reports the import result through the existing task scope. Only a successful import completes this flow. An explicit close still works. Cancel or change the destination to invalidate the pending task. `Tests/YabaiAppTests/SetupImportNavigationTests.swift` adds three cases for failure and retry, cancellation with repeated picks and changing destination. These exercise the owner and routing state. They do not operate the Files picker or render a PDF.

**Search results.** Android `LibrarySearchPanel.kt` lines 88–100 computes tags asynchronously. A previous suggestion could still be tapped in Swift after the query changed. `Sources/FeatureLibrary/LibrarySearchPanelState.swift` clears the old tags immediately. `LibrarySearchPanel+Views.swift` binds tag, book and Show All actions to the displayed query. `Tests/FeatureLibraryTests/LibraryScreens2SearchTagsAddedTests.swift` checks the interval before new suggestions arrive.

These iOS changes intentionally tighten callback timing and preserve setup after cancellation. No Kotlin tests were ported, removed or weakened. No new iOS-only framework dependencies. No changes to Android, signing, generated tokens or the port plan.

## Verification

```sh
ios/scripts/kit-test.sh -j 5 --disable-automatic-resolution --no-parallel --filter '.*'
xcodebuild -project ios/Yabai.xcodeproj -scheme YabaiUITests -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$d/dd" -clonedSourcePackagesDirPath "$d/packages" -disableAutomaticPackageResolution -skipPackageUpdates -jobs 6 CODE_SIGNING_ALLOWED=NO CURRENT_PROJECT_VERSION=3 build
git diff --check
```

The Mac run exited 0 across all 28 test bundles. Of 3,668 cases, 3,631 passed cleanly, three passed with nine previously documented theme differences, and 34 were skipped. Zero unexpected failures. All 22 added tests passed cleanly, checked by function name. Skips include Android-specific behavior, tablet cases and opt-in benchmarks. The known issues in `YabaiUITests/AppThemeAddedTests.swift` are surface colors and opacity differences already marked in the base revision. Early compilation caught a missing return and a stale module during editing. Both the complete kit run and final unsigned Release build used the corrected sources.

```text
✔ Test resetWhileWaitingCancelsRetryAndLeavesNoCooldown() passed after 0.002 seconds.
✔ Suite VisibleCoverRetryTests passed after 0.047 seconds.
✔ Test run with 561 tests in 93 suites passed after 5.967 seconds.

** BUILD SUCCEEDED **
```

The test summary above is for the final bundle. The shared YabaiUITests scheme built Yabai.app for arm64. No UI test action was run. The whitespace check exited 0.

## Integration boundary

Claude's reader branch at `a18fb9ce` is separate. A read-only three-way check against `dbee8b7a` found ten conflicting regions with earlier EPUB changes across `EpubNavigatorDriving.swift`, `EpubNavigatorSurface+Readium.swift`, `EpubReaderScreenEffects.swift` and `EpubReaderScreenState.swift`. The two overlapping fixture files merged cleanly in the check. No files changed by this round overlap those reader edits. Reconcile the reader logic and rerun continuous scrolling, location restoration and completion checks once the reader branch is ready.

## Open checks for the port plan

1. On a narrow iPhone with maximum text size, start setup, cancel Files, retry an unsupported file, then import a valid book. Check focus returns to the choices and the reader opens only on success.
2. With VoiceOver enabled, check each cover has one focus stop, the actions rotor includes the expected commands, and selecting a list membership toggles it once. In Downloads compare opening details with reading, retrying and cancelling.
3. With Reduce Motion and Full Keyboard Access, check source reordering, sliders, sign-in, progress and tab changes. Dense grid labels are still bounded. Text scaling coverage is partial.
4. Type and immediately submit a second query. Switch tabs during dismissal, back out of a series interactively, relaunch with a book or Downloads open and check that old sheets stay dismissed.

The unsigned build is a compile check. No simulator, device installation or physical assistive-technology testing in this round. Keep these checks open until tested on iPhone.
