# Slice 19 review — FeatureSettings logic

## Findings

**No findings.** I found no demonstrated behavior mismatch outside the brief's accepted mappings, missing in-scope declaration, weakened executable Kotlin test, or new lock-cycle violation.

Reviewed the uncommitted `FeatureSettings` source and tests, the three-line `Package.swift` change, and `reviews/feature-settings-swift.md` against the Kotlin sources and tests. The package adds only the product, target and test target, with the four requested dependencies. There is no `CoreModel` change.

The following checks support that conclusion:

- **Theme:** compared all fourteen entries' order, storage values, labels, descriptions, four swatches, darkness, visibility and flags. A temporary test used an expected table extracted from `ThemeMode.kt`, applying only the prescribed System label/description/flags; all entries passed. The existing added tests also cover storage round trips, fallback and the twelve visible entries.
- **Preferences:** the initial value is the startup snapshot. Only `PreferencesIOError` retries; the latest startup value is published before the delay without a cache write. Every data-store value commits before publication, including repeated identical themes; `setThemeMode` commits before returning independently of observation. Temporary tests exercised these paths, non-IO failure, scope cancellation during observation and during the default retry delay. The existing edit-cancellation test passed. The store uses the caller's `TaskScope` and introduces no lock or detached task.
- **Flow locking:** inspected `CurrentValueFlow`, `UserDefaultsPreferencesDataStore` and the test double. The shared publishers use the prescribed nonblocking termination cleanup; the test double yields/finishes outside its lock. A temporary test cancelled thirty collectors during three hundred real settings writes and completed without a deadlock. This is bounded evidence, not proof of every possible interleaving.
- **Dates:** both formatters compare year and day-of-year in the supplied/default device zone and use `HH:mm`. The zone reaches `shortDayLabel`, `remoteSourceHubStatus` and `firstSyncState`. Existing tests cover the year boundary and UTC+05:30; temporary tests also passed across a daylight-saving transition and leap day.
- **Presentation logic:** compared the complete branch ordering of hub and first-sync states, form/cover action gates, page key restoration and parent, library source filtering and stable lowercase-title sorting, reading-default joins, source/account labels, defaults and layout boundaries. No omitted branch found.
- **Sync rows and labels:** grouping preserves first-seen book/artifact order, first title/source and last queue update label; plurals and summary/detail/pill precedence match. `queueRows()` and `goneRows()` intentionally return all rows. Kotlin applies the six-row cap only in the deferred queue composable (`SyncStatusSettingsPage.kt:179`), not either builder or the gone-book composable.
- **Notices:** compared heading/title handling, first-rule splitting, duplicate rules, paragraph reflow, backtick replacement, parenthesized descriptions and the full-text marker. The original parser tests and added CR/LF, empty/no-rule and uppercase-marker cases passed.

## Test fidelity

**52 Kotlin tests: 49 faithful executable ports, 0 weakened, 0 missing, 3 explicitly disabled by decision.** Compared cases and assertions, not only test names. All 52 names are retained as Swift Testing display names.

| Test file | Kotlin | Faithful executable | Disabled |
|---|---:|---:|---:|
| SettingsHubLabelsTest | 10 | 10 | 0 |
| ReadingDefaultsRowsTest | 1 | 1 | 0 |
| ThirdPartyNoticesTest | 2 | 2 | 0 |
| SyncProgressFillTest | 4 | 4 | 0 |
| SourceStartModelTest | 6 | 6 | 0 |
| SettingsPreferencesStoreTest | 3 | 2 | 1 |
| SettingsStateCoordinatorTest | 4 | 4 | 0 |
| ServerConnectionFormTest | 6 | 6 | 0 |
| SettingsPageTest | 2 | 2 | 0 |
| SettingsFormattingTest | 2 | 2 | 0 |
| ThemeSettingsPageTest | 1 | 1 | 0 |
| NoticeBlocksTest | 1 | 1 | 0 |
| direction/ComicReadingDirectionLibraryRowsTest | 5 | 5 | 0 |
| SettingsLayoutTest | 5 | 3 | 2 |

Disabled cases retain their original names and reasons:

- `legacy shared preferences migrate into data store`: no older iOS installation or legacy migration.
- `only expanded windows keep the hub beside the page`: no phone side pane/window-size-class port.
- `tablet portrait on the emulator stacks and landscape keeps the side pane`: the same decision.

Accepted test adaptations: the saver is `key`/`fromKey`, System Dynamic assertions use `.system`, date construction uses the matching calendar/zone, and the preferences fixtures use the prescribed CoreCommon interfaces. The IO recovery test retains the original assertions and adds cache-write assertions.

The implementation adds **22 permanent tests**, including all additions requested by the brief. The target registers **74 tests: 71 executable and 3 disabled**. I added and ran **7 temporary review tests**, then deleted `ReviewScratchTests.swift`; no review tests remain in the target.

## Scope and limits

Whole Kotlin files reviewed against their Swift counterparts:

`ThemeMode`, `SettingsPreferencesStore`, `SettingsStateCoordinator`, `SettingsFormatting`, `SourceSettingsEntry`, `SourceStartModel`, `CoverPreloadUiState`, `SyncProgressFill`, `direction/ComicReadingDirectionLibraryRows`, `direction/ReadingDirectionLibraryUiState`, `mode/ComicReaderModeLibraryRows`, `mode/ReaderModeLibraryUiState`.

Reviewed all requested declarations and their helpers in these mixed Compose files:

`SettingsPage`, `ServerConnectionForm`, `SyncStatusSettingsPage`, `LicensesSettingsPage`, `ThemeSettingsPage`, `ReadingDefaultsGroup`, `SettingsHub`, `SourceLibraryGroup`, `SourceSettingsPage`, `SourceStartFlow`, `SettingsScreen`, `SettingsLayout`.

The enumerated brief contains twelve mixed files, despite its introductory description saying eleven; all twelve are covered, for **24 Swift source files** total.

Not checked or implemented here: composable/screen behavior, simulator or device execution, actual appearance switching, bundle loading of notices, app-level sync projection, process-death integration, or exhaustive concurrency schedules. No Android/Kotlin tests or JVM fixtures were run; Kotlin results were established by source/test comparison. The Android SDK is unavailable under the supplied brief. There is no iOS-only API in this logic slice.

The System theme replacement, no legacy preferences, CoreCommon store mapping, device-zone dates and omitted `settingsUsesSidePane` are accepted requirements, not findings. No additional behavior deviation or new question was found. Missing design tokens for Terminal 95, Crimson Court and VHS Night remain deferred to the screen slice.

## Commands and results

All test commands used the existing offline package resolution; no fetch was permitted.

Baseline:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Suite SettingsPreferencesStoreTest passed after 0.012 seconds.
✔ Test run with 74 tests in 15 suites passed after 0.013 seconds.
```

With the seven temporary review tests:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Test "review: observers cancel during settings updates without a lock cycle" passed after 0.162 seconds.
✔ Test "review: IO fallback precedes the default delay and scope cancellation stops retry" passed after 1.148 seconds.
✔ Suite ReviewScratchTests passed after 1.148 seconds.
✔ Test run with 81 tests in 16 suites passed after 1.149 seconds.
```

After deleting the scratch file:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Test "data store persists theme mode for startup cache reads" passed after 0.035 seconds.
✔ Suite SettingsPreferencesStoreTest passed after 0.036 seconds.
✔ Test run with 74 tests in 15 suites passed after 0.036 seconds.
```

All three commands exited 0. Logs are `/tmp/feature-settings-review-baseline.log`, `/tmp/feature-settings-review-scratch.log` and `/tmp/feature-settings-review-final.log`. No compiler warning/error appeared in these runs. `git diff --check` exited 0 without output.

Full suite after scratch removal:

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.099 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.100 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.100 seconds.
```

Exited 0; **1,060 registered tests** across fourteen test executables, with the existing disabled cases retained. No compiler warnings, errors or failing-test markers. Full log: `/tmp/feature-settings-review-full.log`.

## Files and plan handoff

The only retained review change is **`ios/reviews/feature-settings.md`**. Production code, permanent tests, the coder's report, Android, design documents, signing and `Package.swift` were not edited by this review. No commit, branch or push was made.

`../IOS_PORT_PLAN.md` should record slice 19's logic as reviewed with no findings, 24 source files, 49 faithful executable Kotlin ports, 3 required disabled tests, 22 additions and passing targeted/full offline suites. Keep settings screens, appearance wiring, license bundling/loading and the missing theme tokens on line 60, and app sync-settings projection on line 46. The plan and parity files were not edited.
