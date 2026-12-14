# iOS progress and Library reliability

13 December 2026. Based on `ios-port` at `dbee8b7a` with the eight changes in iPhone build 2. This work is in the isolated integration checkout. Claude’s separate reader slice 74 is excluded.

## Review and fixes

- [Progress synchronization](astra-progress-sync.md) covers competing uploads, outdated responses from Kavita and Grimmory, clearing a position while the database is loading and sending changes after a throttle or reconnect delay.
- [Library paging](astra-library-retry.md) distinguishes a failed page or server refresh from an empty collection. A retry belongs to the displayed source and visit. A failed append leaves the existing books visible.
- [Cover recovery](astra-cover-retry.md) gives selected temporary network errors one extra attempt after 750 ms. After another failure a later visibility pass can retry after 30 seconds. A stationary screen can still show a placeholder until that pass.
- Local document restore now waits for the shared catalog load on a cold miss. A document already in memory can open immediately. Missing records return nil after a successful load. Load errors propagate. Remote lookups skip the wait.

The local change is in `Sources/AppCore/ReaderDocumentResolver.swift`. `Tests/AppCoreTests/LibraryStateTestSupport.swift` supplies the fake hydrator and `ColdLocalReaderTests.swift` adds three regressions. The cold PDF case uses an imported test file and an in-memory GRDB database. All three failed against the old resolver. Android’s `AppReaderModule.kt` and `LocalDocumentRepository.kt` use a synchronous lookup. Waiting for the iOS catalog on restore is intentional.

## Verification

The shared regression run exposed a problem with the test clock. Its new retry instrumentation hid the reader’s two-second timer. `PendingSyncTestHarness.swift` now injects a separate sleep method for sync. `PendingSyncTestSupport.swift` keeps ordinary timer registration intact. The original reader timeout assertion stays in place. A second run exposed a race between two virtual clocks. The throttle test in `AppPendingSyncAddedTest.swift` now waits for registration of the one-millisecond retry before advancing to the boundary. It retains the upload count and timestamp checks.

```sh
ios/scripts/kit-test.sh -j 4 --disable-automatic-resolution --filter 'AppCoreTests|AppKavitaTests|AppGrimmoryTests|AppIntegrationTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureLibraryCoversTests|FeatureSettingsTests|YabaiAppTests|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest|FeatureReaderEPUBTests|DataLocalTests'
```

The final serial run used the same filter with `--skip-build --no-parallel`. Across 12 test bundles, 1,841 tests passed, 21 skipped and none failed. The skips cover optional benchmarks, device checks, Android-only behavior and previously disabled shelf assertions. The last three lines were

```text
✔ Test resetWhileWaitingCancelsRetryAndLeavesNoCooldown() passed after 0.002 seconds.
✔ Suite VisibleCoverRetryTests passed after 0.028 seconds.
✔ Test run with 556 tests in 92 suites passed after 3.385 seconds.
```

One parallel run exceeded the five-second wait for the synthetic Continue Reading shelf. It passed serially in 1.824 seconds. The parallel rerun with `--skip-build` passed all 1,841 active tests with the same 21 skips. The timeout and assertion are unchanged. The package manifest has an existing ZIPFoundation watchOS version warning.

Xcode built the app target in the shared YabaiUITests scheme for generic iOS, Release, with code signing disabled. The last line was `** BUILD SUCCEEDED **`. Build 2 on the phone was left in place.

## Device checks still open

Test with disposable accounts on both servers. Change pages offline, reconnect during the retry delay and compare the final position and Journal on another device. Mark unread before relaunch and check that the previous page stays cleared. Repeat across a force quit. Interrupt cover downloads, return to the same shelf after the cooldown and check scrolling on the real device. Force a first-page error, switch sources during a retry and confirm the next catalog is unaffected. Reopen imported PDFs and EPUBs on launch with a slow local store. Repeat the checks after integrating Claude’s reader work.
