# iOS downloads and imports

13 December 2026. Three GPT-6.3 Astra sessions and an integration review in the isolated checkout based on `ios-port` at `dbee8b7a`. Includes the previous eight fixes and the sync and Library changes. Claude’s reader slice 74 is separate. The installed build 2 is unchanged.

## Changes

- [Download queue](astra-download-queue.md) covers relaunch, pause and cancellation, retry during cleanup, stale writes, shared files and unreadable saved jobs.
- [Remote files](astra-download-files.md) covers incomplete HTTP responses, safe publication, simultaneous reads and deletes, and storage errors in the reader cache.
- [Local imports](astra-import-store.md) covers coordinated Files access, rollback, duplicate detection, late cancellation, stale catalog loads and offline reopening.
- `AppCore/AppOwnerBooks.swift` and `AppToasts.swift` surface failed imports and local removals. `FeatureSettings/FilesImportPicker.swift` and `YabaiApp/UnifiedReaderRoute.swift` report picker failures while keeping cancellation silent. `CoreModel/FileStorageFailure.swift` recognizes wrapped storage errors. `FeatureDownloads/DownloadFailureMessage.swift` and the worker provide recovery guidance. `AppRemoteDownloadController.swift` checks actual local availability after removal and stops Download Again if the old copy is still present.

The final point deliberately extends the Android message handling in `AppViewModel.kt` and `RemoteDownloadWorkerRunner.kt`. The app still removes the previous copy before queuing Download Again. If a replacement transfer fails after a successful removal, retry is required. Existing cache keys stay unchanged.

## Verification

35 new Swift test functions across the three reviews and the integration checks. The integration cases cover storage errors and successful retry, private paths, provider rejection and cancellation, removal failures, and interrupted download messages. The shared test fakes changed in `AppOwnerTestSupport.swift` and `LibraryStateTestSupport.swift`.

The first compile caught a non-Sendable capture in import rollback. An early run used a queue object compiled before the last cancellation fix, and a missing temporary file raised a Cocoa error. The final run rebuilt the controller and checked ordinary missing temporary files separately from provider failures. Both cases passed with the original assertions.

```sh
ios/scripts/kit-test.sh -j 5 --disable-automatic-resolution --no-parallel --filter 'AppCoreTests|AppKavitaTests|AppGrimmoryTests|AppIntegrationTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureLibraryCoversTests|FeatureSettingsTests|YabaiAppTests|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest|FeatureReaderEPUBTests|DataLocalTests|DataRepositoryTests|CoreCommonTests|FeatureReaderComicsTests|FeatureReaderPDFTests|FeatureReaderCoreTests|FeatureDownloadsTests|CoreDatabaseTests|CoreNetworkTests|CoreModelTests|DataKavitaTests|DataGrimmoryTests'
ios/scripts/kit-test.sh -j 5 --disable-automatic-resolution --skip-build --filter 'FeatureDownloadsTests|DataLocalTests|LocalFileFeedbackTests|AppRemoteDownloadControllerAddedTest|AppViewModelRemoteDownloadsTest|SettingsFlowAddedTests|RemoteDocument|StreamingDownloadSupportTest|KavitaTransportRegressionTests|GrimmoryTransportRegressionTests|KavitaPlatformTests|GrimmoryPlatformTests|KavitaSourceAdditionsTest|GrimmorySourceAdditionsTest|SwiftParityTests|ReadableAccessResolverIntegrationTest|ColdLocalReaderTests|AppOwnerRecoveryAddedTest'
```

The broad run passed 3,075 tests across 23 bundles, with 34 skips and zero failures. Skips include Android-specific behavior, device cases, opt-in benchmarks and pre-existing disabled assertions. The last three lines were

```text
✔ Test resetWhileWaitingCancelsRetryAndLeavesNoCooldown() passed after 0.002 seconds.
✔ Suite VisibleCoverRetryTests passed after 0.033 seconds.
✔ Test run with 561 tests in 93 suites passed after 5.474 seconds.
```

The overlapping parallel run passed 313 tests with one existing Android-only skip. The shared YabaiUITests scheme built Yabai.app for generic iOS with Release and signing disabled. Xcode ended with `** BUILD SUCCEEDED **`.

## Remaining device checks

Use disposable data for the following checks. Download a multi-book series, interrupt a file, relaunch offline, reconnect and check that the completed books remain readable and the interrupted file restarts. Cancel during retry. Remove an offline copy and confirm that the original server book is unaffected. Import from iCloud and a third-party provider, lose connectivity, cancel and retry, then reopen offline after removing the provider copy. Check near-full storage and a forced exit during import. Repeat after reader integration.

The tests use temporary files, SQLite and simulated server responses. Background transfer while the app is suspended, real server behavior, provider availability and device storage pressure remain unverified. A hard exit between file installation and database commit can leave a file without a catalog row.
