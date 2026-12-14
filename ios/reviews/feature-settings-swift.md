# Slice 19 — FeatureSettings logic

Implemented the requested settings logic in `FeatureSettings`. The targeted and full offline suites pass;
there are no compiler warnings in the final runs. No Android, design-system, other-target source, signing,
branch, or dependency changes were made.

## 1. Files created or changed

Changed `YabaiKit/Package.swift` by three lines only: the library product, target, and test target.
`FeatureSettings` depends on `CoreModel`, `CoreCommon`, `YabaiUI`, and `FeatureReaderPreferences`.
Neither `FeatureNavigation` nor `FeatureTranslation` is imported by the ported logic, so neither is a dependency.

Created 24 files under `YabaiKit/Sources/FeatureSettings/`, named after their Kotlin counterparts:

- `ThemeMode.swift`
- `SettingsPreferencesStore.swift`
- `SettingsStateCoordinator.swift`
- `SettingsFormatting.swift`
- `SourceSettingsEntry.swift`
- `SourceStartModel.swift`
- `CoverPreloadUiState.swift`
- `SyncProgressFill.swift`
- `direction/ComicReadingDirectionLibraryRows.swift`
- `direction/ReadingDirectionLibraryUiState.swift`
- `mode/ComicReaderModeLibraryRows.swift`
- `mode/ReaderModeLibraryUiState.swift`
- `SettingsPage.swift`
- `ServerConnectionForm.swift`
- `SyncStatusSettingsPage.swift`
- `LicensesSettingsPage.swift`
- `ThemeSettingsPage.swift`
- `ReadingDefaultsGroup.swift`
- `SettingsHub.swift`
- `SourceLibraryGroup.swift`
- `SourceSettingsPage.swift`
- `SourceStartFlow.swift`
- `SettingsScreen.swift`
- `SettingsLayout.swift`

Created `YabaiKit/Tests/FeatureSettingsTests/`: the 14 matching Kotlin test filenames listed below,
`AddedSettingsParityTests.swift`, and `SettingsTestSupport.swift`. Created this report.

**CoreModel helpers made public: none.** Existing public string, collection, clock, and date helpers suffice.
No other target's sources changed. No iOS-only API is used by this slice; no simulator build was run.

## 2. Kotlin coverage and exclusions

Read `feature/settings` main sources and all its tests, the navigation preferences-store implementation,
the port-plan decisions, architecture rules, and the settings design-system description.

The first twelve files in the list above cover the twelve whole-file ports from the brief, with the explicit
store and theme mappings below. The remaining twelve contain only the declarations requested from mixed
Compose files, together with the private helpers they need:

| Kotlin file | Logic covered |
|---|---|
| `SettingsPage.kt` | All page cases, key/title, key restoration, parent |
| `ServerConnectionForm.kt` | Form state, action enum, action state and builder |
| `SyncStatusSettingsPage.kt` | State/group/item/gone/queue values, grouping, labels, six-row display-limit constant |
| `LicensesSettingsPage.kt` | Asset name, notice values and both parsers |
| `ThemeSettingsPage.kt` | Ordered nonempty Device/Light/Dark groups |
| `ReadingDefaultsGroup.kt` | Direction/mode join and explanatory note |
| `SettingsHub.kt` | Source-order and filter-count summaries |
| `SourceLibraryGroup.kt` | Failed-cover title and distinct-title summary |
| `SourceSettingsPage.kt` | Connection status and account/backup line |
| `SourceStartFlow.kt` | Start mode and per-source choice text |
| `SettingsScreen.kt` | All six Android default URL constants, verbatim |
| `SettingsLayout.kt` | Both breakpoints, adaptive value and resolver |

Excluded as instructed: every composable (including all of `FilterChipsSettingsPage.kt`),
`SettingsTagsPage`, `SettingsPageSaver` itself, `SettingsScrollReporter` and its composition local,
`settingsUsesSidePane`, visual-only constants, bundled-license loading, and the app's sync-settings projection.
Nothing from `feature:updates` was ported. Bundling/loading and settings screens remain line 60; the app
projection remains line 46. Source order and Translation UI remain with their owning features.

## 3. Tests

The Kotlin module has **52 tests**. All names are retained as Swift Testing display names in the matching files:
**49 executable cases ported faithfully, 3 explicitly disabled, 0 weakened, 0 missing**. There are
**22 added tests**, marked `added:`. The final target reports **74 registered tests in 15 suites**:
71 executed and passed, 3 disabled.

| Kotlin/Swift test file | Kotlin count | Executable ports | Disabled |
|---|---:|---:|---:|
| `SettingsHubLabelsTest` | 10 | 10 | 0 |
| `ReadingDefaultsRowsTest` | 1 | 1 | 0 |
| `ThirdPartyNoticesTest` | 2 | 2 | 0 |
| `SyncProgressFillTest` | 4 | 4 | 0 |
| `SourceStartModelTest` | 6 | 6 | 0 |
| `SettingsPreferencesStoreTest` | 3 | 2 | 1 |
| `SettingsStateCoordinatorTest` | 4 | 4 | 0 |
| `ServerConnectionFormTest` | 6 | 6 | 0 |
| `SettingsPageTest` | 2 | 2 | 0 |
| `SettingsFormattingTest` | 2 | 2 | 0 |
| `ThemeSettingsPageTest` | 1 | 1 | 0 |
| `NoticeBlocksTest` | 1 | 1 | 0 |
| `direction/ComicReadingDirectionLibraryRowsTest` | 5 | 5 | 0 |
| `SettingsLayoutTest` | 5 | 3 | 2 |

Disabled by their original names:

- `legacy shared preferences migrate into data store`: there is no older iOS install or legacy store.
- `only expanded windows keep the hub beside the page`: no window-size-class side pane on the phone.
- `tablet portrait on the emulator stacks and landscape keeps the side pane`: same phone navigation decision.

The saver round trip uses `page?.key ?? ""` followed by `fromKey`. The test named
`System Dynamic gets its own group, not Light` checks `.system`. Fixed moments use a Gregorian calendar
and the same zone as the production call. The IO-recovery test additionally proves that fallback does not
write the startup cache and a collected data-store value does write it.

Added coverage (18 tests in `AddedSettingsParityTests`, 4 in `SettingsPreferencesStoreTest`):

- Every theme storage value, unknown/nil fallback, twelve visible entries in order, hidden legacy entries,
  System wording/flags, and shared legacy swatches.
- Empty license names, lowercase/empty source names, remaining page round trips and all titles.
- Both formatters across 31 Dec 2025 / 1 Jan 2026; fixed UTC+05:30 dates, including forwarding through
  `remoteSourceHubStatus` and `firstSyncState`.
- Host labels with surrounding whitespace and no scheme; failed-cover summaries with zero/two titles.
- Queue and gone rows beyond the six-row display limit, grouping keys, order, duplicate artifacts,
  last update label, first book title/source, and failed-state separation.
- All sync-label branches and empty projections.
- Reader-mode rows, source filtering, mixed types, paged defaults, saved modes, empty/stale inputs,
  and stable case-insensitive title order for both mode and direction.
- Connection validation, every form field, Local defaults, cover action gates, connected status,
  per-source choice text and whitespace-preserving account text.
- First-sync precedence, nil active action, blank errors, and every sync action.
- Notice line endings, no rule, empty input, uppercase full-text marker and missing description.
- Literal UTF-16 grouping/equality/hash identity; inclusive layout boundaries, empty theme groups,
  and filter-summary fallback source order.
- Nil startup, unknown startup/data-store values, committed startup writes before `setThemeMode` returns
  even without observation, and edit cancellation propagation without a cache write.

No Kotlin fixtures were created or executed: this is an Android module and the Mac has no Android SDK,
as specified in the brief. Evidence is the ported Kotlin assertions plus the added Swift cases; it is not
an Android runtime or on-device UI comparison.

## 4. Deliberate differences and questions

Deliberate platform mappings:

- `SystemDynamic` becomes `.system`, still stored as `"system"`, labelled `System`, with the exact requested
  phone description. `usesDynamicColor` is always false; only `.system` follows the device. All fourteen
  entries, other text, swatches, darkness and visibility flags retain Kotlin values and order. Resolving
  actual phone light/dark appearance belongs to screen/theme wiring, not this logic slice.
- `ThemePreviewSwatches` uses `UInt32` ARGB values instead of Kotlin `Long`.
- `UserDefaultsSettingsPreferencesStore` uses the two specified `CoreCommon` suites and an injected
  `TaskScope`; no Android context, dispatcher, legacy store, migration or migration test-access object.
  The initial flow value is the startup snapshot. Only `PreferencesIOError` retries, emitting the latest
  startup value without rewriting it, then delaying (default 1000 ms). Every collected data-store value
  commits the startup cache before publication. `setThemeMode` also commits before returning.
- Kotlin StateFlow is `CurrentValueFlow`; async writes throw and cancellation is propagated. The store
  introduces no new lock or detached task. Test-double continuation calls occur outside its lock.
- Date formatting adds a defaulted `zone: TimeZone = .current` for deterministic testing, passed through
  to `shortDayLabel`. Gregorian calendar and `en_US_POSIX` `HH:mm` retain the specified device-zone behavior.
- The Compose saver maps to keys; a nil page is the hub. No window size classes or side pane are added;
  resolver points stand in for dp, while the future phone form must remain one column.
- `RemoteSourceSettingsActions` uses `@Sendable` closures, and it and `SourceSettingsEntry` are Sendable
  without Hashable conformance, as requested. The connection initializer uses optional name/URL arguments
  solely to represent source-dependent defaults; the stored fields remain nonoptional strings.
- `startChoiceLine` and `MaxVisibleSyncRowsPerSource` are internal so the later screen code and tests can
  share them; the Kotlin declarations are private. Other requested internal declarations remain internal.
- No UI, license loading, updater behavior, or Android process-death mechanism is implemented in this slice.

Kotlin details retained deliberately:

- A prior-year 31 December is never `yesterday` on 1 January.
- A nil active action while busy means `Connecting` on the hub but counts as syncing in `firstSyncState`.
- Queue grouping uses title/artifact/state, not subtitle or a book ID, and takes the last member's update label.
- `queueRows` and `goneRows` return every grouped row. Only the deferred queue composable truncates to six;
  the gone-book composable does not truncate.
- An unknown startup theme yields System. Legacy `light` and `dark` still restore but stay hidden in normal
  settings entries. A commit's Bool return is ignored, as in Kotlin.
- Terminal 95, Crimson Court and VHS Night remain fully represented here even though their design tokens
  are still missing. Line 60 must resolve that existing design-system gap.

Questions: no new blocking ownership or behavior questions. The existing missing-theme-token question remains.

## 5. Commands and final output

Both required commands completed with exit code 0, offline from the existing `.build` resolution:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Test "data store persists theme mode for startup cache reads" passed after 0.006 seconds.
✔ Suite SettingsPreferencesStoreTest passed after 0.006 seconds.
✔ Test run with 74 tests in 15 suites passed after 0.006 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.032 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.033 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.033 seconds.
```

The full script runs a separate test executable per target. Its successful target totals were:
`125 + 69 + 74 + 35 + 81 + 17 + 33 + 163 + 100 + 99 + 41 + 153 + 61 + 9 = 1,060` registered tests.
There were eight disabled/opt-in cases overall, including this slice's three; all executable tests passed.
Logs: `/tmp/feature-settings-targeted.log` and `/tmp/feature-settings-full.log`.
Final log checks found no `warning:`, `error:` or failing-test markers.

Also ran `xcrun swift-format format --in-place --recursive` on this target's source and test directories only
(no output; exit 0), and `git diff --check` (no output; exit 0). An intermediate test build warned about ignored
commit results in the test double; adding its protocol's `@discardableResult` annotation removed them before
both final runs. `rg` is unavailable here, so bounded `find`/`grep`/`sed` and direct reads were used.

## 6. Port-plan and parity handoff

The reviewer should mark line 19's **logic** complete with 24 source files, 49 faithful executable Kotlin
ports, 3 named disabled tests, 22 additions, and passing targeted/full offline validation. Keep screen rendering,
license bundling/loading, appearance wiring and the missing three theme token sets with line 60; keep the
app's sync-settings projection with line 46. Record the new product and its four dependencies.

For `parity/journal-lists-downloads-settings.md`, **Settings**, record partial coverage, leaving UI rows unchecked:

| Checklist line | Covered by this slice | Still pending |
|---|---|---|
| Hub groups | Source statuses, order/filter summaries, sync summary and theme label | Groups, rows, preview, navigation and Version-only About |
| Layout | Page key restoration and parent; adaptive form/choice resolver | Phone pushed pages and restoration integration; no tablet side pane |
| Source page, connected | Server/account lines, cover state/failure labels, reading-default joins, monotonic sync fill | Rendering, actions and menus |
| Source page, not connected | Connection/form state and validation | Form-only rendering |
| Sign-in form | All values, six default URLs, submit/sync gates and explicit actions | Controls, password autofill and one-column phone form |
| Reading progress sync page | All presentation values, ordered grouping, counts and labels | UI and app projection/dispatch |
| Filter chips page | Hub count summary only | Settings screen controls/reordering/reset |
| Source order / Tags / Translation | Page identities and source-order summary only | Owning-feature screens/integration |
| Theme page | Fourteen entries, twelve visible choices, descriptions/swatches and ordered groups | Tiles and phone appearance wiring |
| Licenses | Both parsers, component/full-text model and parent navigation | Bundle loading and rendered notices |
| Theme persistence | Complete requested UserDefaults/DataStore/startup-cache mapping and coordinator | App construction and cold-start wiring |

Also record `SourceStartMode`, the choice blurbs and first-sync states as the logic part of the First launch
checklist. Correct the Theme system count when updating that document: Kotlin has **14 total / 12 visible**,
not its current "13 selectable plus 2 hidden" wording. System replaces System Dynamic on iPhone.

`IOS_PORT_PLAN.md`, the parity checklist, and the design system were not edited.
