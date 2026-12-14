# Slice 12 implementation report

Implemented and ready for review. The final full kit run exited 0: **803 tests passed** across 11 test targets. The final build emitted no warnings.

## 1. Files created or changed

- Changed `YabaiKit/Package.swift`: added three library products, three targets and three test targets. `CoreCommon` depends only on `CoreModel`; both feature targets depend only on `CoreModel` and `CoreCommon`.
- Moved `CurrentValueFlow` unchanged from `YabaiKit/Sources/DataRepository/SourceSessionContracts.swift` to `YabaiKit/Sources/CoreModel/CurrentValueFlow.swift`. A comparison with the original confirms the class body is byte-for-byte unchanged. Existing consumers already imported CoreModel. The removal is the entire DataRepository diff; its tests remain in place.
- Added `YabaiKit/Tests/CoreModelTests/CurrentValueFlowTest.swift`.
- `YabaiKit/Sources/CoreCommon/`: `AppStartupTasks.swift`, `PreferencesDataStore.swift`, `StartupPreferences.swift`, `TaskScope.swift`.
- `YabaiKit/Sources/FeatureReaderPreferences/`: `ComicPreferenceKeyCodec.swift`, `ComicReaderMode.swift`, `ComicReaderModeNormalization.swift`, `ComicReaderModePreferencesStore.swift`, `ComicReaderModeResolver.swift`, `ComicReadingDirection.swift`, `ComicReadingDirectionNormalization.swift`, `ComicReadingDirectionPreferencesStore.swift`, `ComicReadingDirectionResolver.swift`, `ReaderPageColorPreferencesStore.swift`, `ReaderPageNumberPreferencesStore.swift`.
- `YabaiKit/Sources/FeatureNavigation/`: `SourceNavigationDestination.swift`, `SourceNavigationPreferencesStore.swift`, `SourceNavigationSources.swift`, `SourceNavigationStateCoordinator.swift`.
- `YabaiKit/Tests/CoreCommonTests/`: `CoreCommonTests.swift`, `TestSupport.swift`.
- `YabaiKit/Tests/FeatureReaderPreferencesTests/`: `ComicPreferenceKeyCodecTest.swift`, `ComicReaderModePreferencesStoreTest.swift`, `ComicReaderModeResolverTest.swift`, `ComicReadingDirectionNormalizationTest.swift`, `ComicReadingDirectionPreferencesStoreTest.swift`, `ComicReadingDirectionResolverTest.swift`, `ReaderPageColorPreferencesStoreTest.swift`, `ReaderPageNumberPreferencesStoreTest.swift`, `ReaderPreferencesEdgeCasesTest.swift`, `TestSupport.swift`.
- `YabaiKit/Tests/FeatureNavigationTests/`: `SourceNavigationPreferencesStoreTest.swift`, `SourceNavigationSourcesTest.swift`, `SourceNavigationStateCoordinatorTest.swift`, `SourceOrderReorderTest.swift`, `TestSupport.swift`.
- Added this report, `reports/slice-12.md`.
- `scripts/kit-test.sh` has no target list and needed no changes.

## 2. Kotlin files covered and exclusions

- `core/common/.../ApplicationScope.kt` → `CoreCommon/TaskScope.swift` (caller-owned tracked tasks, sticky cancellation, removal on completion).
- `app/src/main/java/com/example/unifiedreader/AppStartupInitializer.kt:11–13` → `CoreCommon/AppStartupTasks.swift`; no other initializer code was ported.
- `PreferencesDataStore.swift` and `StartupPreferences.swift` are the new platform adapters requested in the brief, without Kotlin counterparts. A suite uses an ordered entry array so persistent snapshots retain Kotlin insertion order and literal string-key identity. Stores sharing a suite share edit serialization and observation.
- All 11 main files in `feature/reader-preferences` have same-named Swift files. This includes both preference enums, both resolvers, both normalization plans, both comic stores, both page-display stores, the codec, the in-memory implementations and `ReaderDisplayPreferences`.
- `feature/navigation/.../SourceNavigationPreferencesStore.kt`, `SourceNavigationStateCoordinator.kt` and `SourceNavigationSources.kt` have same-named Swift files. `SourceNavigationDrawer.kt:37–51` became `SourceNavigationDestination.swift`.
- Excluded as requested: `AppDispatchers.kt`; `SourceNavigationFrame.kt`; `SourceNavigationRail.kt`, including `sourceNavigationUsesRail`; `DrawerOrderSettingsGroup.kt`; drawer composables and `navigationIcon()`. Screens remain for line 49. Kotlin's test-access wrapper is replaced by direct `@testable` access to the corresponding functions.

No Android, design-system, generated, signing or YabaiUI files were changed. No dependencies were added, resolved or fetched. No commit, push or branch creation was performed.

## 3. Tests

| Target | Kotlin cases | Ported | Added | Total in this slice |
|---|---:|---:|---:|---:|
| FeatureReaderPreferencesTests | 22 | 22 | 13 | 35 |
| FeatureNavigationTests | 13 | 13 | 4 | 17 |
| CoreCommonTests | 0 | 0 | 8 | 8 |
| CoreModelTests (new flow tests only) | — | — | 2 | 2 |
| **Total** | **35** | **35** | **27** | **62** |

No Kotlin feature tests were skipped or weakened. Test display names preserve all 35 Kotlin names; a source inventory comparison confirmed 22/22 and 13/13. Real-store tests use unique UserDefaults suites and remove their domains afterwards. Flow waits have a three-second timeout. Test scopes are cancelled at teardown.

Added coverage:

- Scope cancellation reaches running and later tasks; completed and failed tasks are forgotten.
- Persistence reaches current/new collectors and separate store instances; removals, reopen, concurrent edits, atomic failed edits, insertion order and literal key identity.
- Every store's IO fallback/retry, including navigation's reread of the current startup cache. Non-IO errors terminate collection.
- Navigation synchronous commit versus apply, connection snapshots, reorder state preservation and literal source-name parsing.
- Base64 non-ASCII round trips, complete/absent/partial/excess padding, illegal characters, and Java's malformed UTF-8 replacement grouping.
- Defaults, in-memory display stores, reconciliation edge cases, invalid stored preference entries, and CoreModel flow replay/conflation.

No Kotlin fixtures were created, as explicitly waived for this slice. No Android tests were executed. The Mac has no Java runtime either; the decoder rules were checked against the [Java decoder contract](https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/util/Base64.Decoder.html) and [OpenJDK UTF-8 decoder source](https://raw.githubusercontent.com/openjdk/jdk17u/master/src/java.base/share/classes/sun/nio/cs/UTF_8.java), then exercised by Swift tests.

## 4. Deviations and questions

No intentional product-behavior changes and no unresolved ownership edges.

The requested platform substitutions are explicit: TaskScope for the application CoroutineScope, ModelFlow/CurrentValueFlow for Flow/StateFlow, and UserDefaults suites for DataStore and the separate startup SharedPreferences cache. UserDefaults does not expose Android-style IOException failures; `PreferencesIOError` is part of the adapter contract and retry behavior is exercised with failing stores.

Navigation retains its two-layer behavior: construction uses the synchronous startup snapshot; collected data updates the public flow and commits the cache; setting an order writes DataStore then synchronously commits the startup cache; an IO failure rereads that cache rather than emitting default order. Connected-source snapshots use apply.

Java's decoder accepts valid Base64 whose decoded bytes are malformed UTF-8; it substitutes replacement characters rather than returning nil. That behavior is preserved, including surrogate-byte grouping. Source names use the existing CoreModel UTF-16 equality helper rather than Swift canonical equality.

No iOS-only APIs were introduced; everything was built and tested on macOS. Simulator validation was not run, per the brief.

## 5. Commands and results

- `scripts/kit-test.sh --skip-update --disable-automatic-resolution` — initial build/run, exit 0. `--skip-update` was deprecated and was removed from subsequent commands. Before the new test files existed, SwiftPM also warned about empty test targets. That first broad compilation exposed three existing warnings in `DataGrimmoryTests` (`GrimmoryMagicShelfRulesTest.swift:102,129` and `GrimmoryJournalSyncSupportTest.swift:518`); those files were outside this slice and were left unchanged.
- `scripts/kit-test.sh --disable-automatic-resolution --filter 'CoreCommonTests|FeatureReaderPreferencesTests|FeatureNavigationTests|CoreModelCurrentValueFlowTest'` — initial targeted run passed 54 tests. The unused-result warning found there was fixed on the startup adapter's commit implementation.
- `xcrun swift-format format --in-place ...` — formatted only new CoreCommon/feature source files and their tests; the moved flow was not reformatted.
- `java --version` — no Java runtime installed; no installation attempted.
- `git diff --check` — exit 0, no output.
- Final `scripts/kit-test.sh --disable-automatic-resolution` — **exit 0, 803 tests passed, no warnings**. A new source-parser regression initially failed, caught the canonical-equivalence issue, and passed after the literal comparison fix.

Final output lines:

```text
✔ Suite TaskScopeTests passed after 0.084 seconds.
✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.088 seconds.
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.100 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.100 seconds.
✔ Test run with 8 tests in 2 suites passed after 0.101 seconds.
```

The script runs separate test executables; the final eight-test line is CoreCommonTests, not the overall total. All target totals were:

```text
✔ Test run with 125 tests in 19 suites passed after 2.302 seconds.
✔ Test run with 35 tests in 9 suites passed after 0.053 seconds.
✔ Test run with 17 tests in 4 suites passed after 0.028 seconds.
✔ Test run with 33 tests in 5 suites passed after 1.078 seconds.
✔ Test run with 133 tests in 23 suites passed after 0.057 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.300 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.895 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.092 seconds.
✔ Test run with 151 tests in 49 suites passed after 10.137 seconds.
✔ Test run with 61 tests in 10 suites passed after 1.243 seconds.
✔ Test run with 8 tests in 2 suites passed after 0.101 seconds.
```

## 6. Suggested IOS_PORT_PLAN.md update

Mark line 12 **implemented, awaiting review**:

> Added CoreCommon (TaskScope, AppStartupTasks, PreferencesDataStore and startup cache adapters), FeatureReaderPreferences (all 11 main files) and FeatureNavigation logic (three logic files plus destination types). Moved CurrentValueFlow unchanged to CoreModel. Ported all 35 Kotlin tests and added 27 tests; full kit: 803 passed under Swift 6. No fixtures for this Android-only slice. No new ownership edge. Navigation UI remains for line 49; no dispatchers ported. See ios/reports/slice-12.md for coverage and verification.

The plan itself was not edited.

## Fix round 1 (Claude, directly)

The review's one P2 (`reviews/reader-preferences-navigation.md`): `TaskScope.cancel()` called `Task.cancel()` on each
child while holding the scope's mutex, so a cancellation handler that launches on the same scope deadlocked and
crashed the test process. `cancel()` now sets the flag and copies the handles under the lock and cancels them after
it; `launch` still cancels a task started after the flag while holding the lock (safe: the task's body waits on the
lock first, so no handler is installed yet). Regression `TaskScopeTests.cancellationHandlerCanReenterScope` (the
reviewer's case, plus a check that the re-entering launch starts cancelled) crashed `CoreCommonTests` before the fix
and passes after. Full `kit-test.sh`: 804 pass, no warnings.
