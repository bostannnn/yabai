# iOS library and reader fixes

13 December 2026 · Base `ios-port` at `eaa967d3` · Implemented in `ios-slice-lane-a-73`

Three GPT-6.3 Astra sessions handled list editing, EPUB completion and local imports. The coordinating session handled write recovery, integration checks and the follow-up plan. Apply the changes together with their new files. No Android changes, new dependencies or iOS-only APIs.

## Changes and intentional differences from Android

All Swift paths below are under `ios/YabaiKit`.

- **List membership.** `Sources/FeatureLibrary/LibraryScreenState.swift`, `Sources/YabaiApp/AppListLibraryModes.swift` and `LibraryScreenBinding.swift` keep explicit edits for the entire Add books session. Changing sort, changing filters and receiving a later page leave untouched membership alone. Done saves edits even when hidden. Cancel discards them. Compare `UnifiedReaderScaffold.kt` and `AppListLibraryModes.kt`. Four new cases in `Tests/YabaiAppTests/ListAddingSessionTests.swift` share helpers from `AppListsHostsTests.swift`.
- **EPUB completion.** `Sources/FeatureReaderEPUB/EpubReaderScreenState.swift` and `EpubReaderScreenEffects.swift` use the navigator's end state on exit, preserving an exact resume locator. Compare `EpubReaderEntry.kt`. Six new tests in `Tests/FeatureReaderEPUBTests/EpubCompletionPersistenceTests.swift` exercise eight cases. See [EPUB notes](astra-epub.md).
- **Progress and reader settings.** `Sources/AppCore/RoomReaderSessionStore.swift` and `ReaderWriteRecovery.swift` retain the IDs of failed writes. Each flush tries each failed row once, reads the latest value under the writer lock and reports unresolved failures to its caller. A newer save or deletion supersedes the earlier value. `Sources/AppCore/AppToasts.swift` and `Sources/YabaiApp/YabaiAppGraph.swift` show Retry through the existing toast host. Compare `RoomReaderSessionStore.kt` and its job joins. Four new tests in `Tests/AppCoreTests/ReaderWriteRecoveryTests.swift` inject SQLite failures for inserts and deletes, exercise partial recovery and invoke the Retry action. Unsaved changes remain in memory. Terminating the process while storage still rejects writes can lose those changes.
- **Two import fixes.** `Sources/DataLocal/LocalDocumentStore.swift` and `LocalDocumentRepository.swift` skip malformed page metadata for the affected book and protect existing records from a filename hash collision. Reimport can repair metadata. Already overwritten rows cannot be recovered automatically. Compare `LocalDocumentImportProbe.kt`, `LocalDocumentRepository.kt` and `LocalDocumentStore.kt`. Two new tests in `Tests/DataLocalTests/LocalImportRecoveryTests.swift` cover reload and repair. See [import notes](astra-local.md).

Existing Kotlin test mappings remain in place. The affected suites include 4 list-mode tests, 14 session store tests, 110 EPUB unit tests and 6 instrumentation cases, and 30 local import cases. The Android FragmentActivity and content-URI cache cases have no iOS equivalents and remain disabled. This change adds 16 Swift tests with 18 cases. No prior tests were removed or newly disabled.

## Integration

The user requested the later reviews in `IOS_PORT_PLAN.md`. Its status, queue lines 77–80 and discussion log record the remaining work. No parity checklist or Claude worktree was edited. Verify the integrated app on iPhone, including sort → sort back → Done, closing before the last line, failed save → Retry → relaunch, and importing two colliding files. Scrolling across EPUB files, 105% type and Release frame measurements are still open.

## Verification

The targeted macOS run exited 0 with **673 passed, 6 skipped, 0 failed** across seven test bundles. All 16 new tests ran. The skips cover Android activity restoration, an Android copy cache, two iPhone-only layout checks and two opt-in benchmarks.

The first build began before the new recovery source was added. A subsequent build caught missing `try` markers in the import tests, corrected before verification. The package built with the following filter. The sandboxed import run stalled inside macOS LaunchServices during a file type lookup. The same compiled suites passed outside the sandbox with `--skip-build`.

```sh
ios/scripts/kit-test.sh -j 4 --disable-automatic-resolution --filter 'ReaderWriteRecoveryTests|RoomReaderSessionStoreTest|ReaderPersistenceAddedTest|AppToastsTest|DataLocalTests|FeatureReaderEPUBTests|AppListsHostsTests|AppListLibraryModesTest|FeatureLibraryTests|ReaderSessionProgressStoreAdapterAddedTest|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
ios/scripts/kit-test.sh -j 4 --disable-automatic-resolution --skip-build --filter 'ReaderWriteRecoveryTests|RoomReaderSessionStoreTest|ReaderPersistenceAddedTest|AppToastsTest|DataLocalTests|FeatureReaderEPUBTests|AppListsHostsTests|AppListLibraryModesTest|FeatureLibraryTests|ReaderSessionProgressStoreAdapterAddedTest|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
```

```text
✔ Test run with 9 tests in 3 suites passed after 1.554 seconds.
✔ Test run with 25 tests in 1 suite passed after 6.607 seconds.
✔ Test run with 166 tests in 29 suites passed after 2.176 seconds.
✔ Test run with 5 tests in 1 suite passed after 0.010 seconds.
✔ Test run with 383 tests in 73 suites passed after 13.456 seconds.
✔ Test run with 56 tests in 8 suites passed after 1.952 seconds.
✔ Test run with 35 tests in 5 suites passed after 0.137 seconds.
```

`git diff --check` passed. The full patch passed `git apply --check` separately in the slice 74, 75 and 76 worktrees. This checks patch compatibility only. The integrated app and a physical device were outside this test run.
