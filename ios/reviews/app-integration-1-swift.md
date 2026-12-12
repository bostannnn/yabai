# Slice 43 · App integration tests, part 1

All 55 requested cases are enabled. Three consecutive offline runs passed, followed by all 750 tests across the three dependency suites. Two ordering risks observed during development are recorded in section 4.

## 1. Files and ownership

Added only the `AppIntegrationTests` test target to [Package.swift](../YabaiKit/Package.swift). It joins real Kavita and Grimmory implementations to the real AppCore owner. No production files, existing tests, Android files, signing settings, dependency pins, generated files or plan edits. This report is `reviews/app-integration-1-swift.md`.

| New file under `YabaiKit/Tests/AppIntegrationTests/` | Swift lines | Role |
|---|---:|---|
| [AppViewModelRemoteDownloadsTest.swift](../YabaiKit/Tests/AppIntegrationTests/AppViewModelRemoteDownloadsTest.swift) | 275 | 15 remote download cases |
| [AppViewModelTest.swift](../YabaiKit/Tests/AppIntegrationTests/AppViewModelTest.swift) | 727 | 40 owner cases |
| [AppViewModelTestSupport.swift](../YabaiKit/Tests/AppIntegrationTests/AppViewModelTestSupport.swift) | 232 | Manual assembly, lifetime and common sample items |
| [CatalogFakes.swift](../YabaiKit/Tests/AppIntegrationTests/CatalogFakes.swift) | 184 | Catalog, readiness, local documents, route, preferences and empty grid |
| [ReaderFakes.swift](../YabaiKit/Tests/AppIntegrationTests/ReaderFakes.swift) | 164 | Reader, comic preferences, cache, journal and sessions |
| [DownloadFakes.swift](../YabaiKit/Tests/AppIntegrationTests/DownloadFakes.swift) | 252 | Queue, scheduler, storage and blocked worker |
| [ProgressFakes.swift](../YabaiKit/Tests/AppIntegrationTests/ProgressFakes.swift) | 167 | Virtual clock, bounded observations, gates and sync failures |
| [ServerFakes.swift](../YabaiKit/Tests/AppIntegrationTests/ServerFakes.swift) | 321 | Server syncers, credentials, API stubs, covers, network and health checks |
| **Total** | **2,322** | **1,002 suite lines and 1,320 shared support lines** |

Direct dependencies are `AppCore`, `AppKavita`, `AppGrimmory`, `CoreCommon`, `CoreDatabase`, `CoreModel`, `DataKavita`, `DataGrimmory`, `DataLocal`, `DataRepository`, `FeatureDownloads`, `FeatureLibrary`, `FeatureLibraryCovers`, `FeatureLibraryShelves`, `FeatureNavigation`, `FeatureReaderComics`, `FeatureReaderCore`, `FeatureReaderPreferences`, `FeatureSettings`, `YabaiUI` and the existing GRDB product. There is no dependency on YabaiApp or another test target.

## 2. Kotlin coverage

Paths below are relative to `app/src/`, within `java/com/example/unifiedreader/` in each source set.

- Shared test support covers all 1,645 lines of `sharedTest/.../AppViewModelTestSupport.kt`. Checked all 41 parameter labels of `createViewModel` and all 33 named fake/support classes against the Swift sources. The graph also implements teardown, the online policy, sample items, item lookup, the grid and the no-op startup, address and cold-start collaborators. The fake journal maps local writes to clean and both servers to dirty.
- `test/.../AppViewModelRemoteDownloadsTest.kt` covers all 15 cases plus the counting check and waiting helper.
- `test/.../AppViewModelTest.kt` covers the 40 requested cases between lines 63 and 1434 and their helpers. The file has 87 tests. Slice 38 already covered line 154, “shared preferences active route store persists fallback reader item”. Line 64 owns the remaining 46 starting at line 1435, “refresh progress rebuilds summaries from stored progress”.
- There are 102 tests in the two Kotlin suites, of which 101 were deferred by slice 38. This slice accounts for 55 of the 101. Stump tests, fakes and branches left out **0**. A case-insensitive search of the three supplied files found no Stump names. No Android fixtures or additional Swift-only tests.

### Assembly and reuse

`AppViewModelTestSupport` builds `AppStateServices`, creates and starts `AppViewModel` with its own scope, and retains each owner for cleanup. The two real remote sources each receive their own real coordinator and fake credential store, with the shared policy used by downloads and reading. The health check list defaults to empty as in Kotlin. The six cases that need a probe supply it explicitly. Pending flushes use their own fresh reader tracker. The manual read-status use case receives only the progress store. The default content source is the supplied Grimmory repository. Dependent defaults for settings, browse, downloads and catalog are resolved inside the factory.

Reused or adapted the assembly pattern of `AppCoreTests/AppOwnerHarness.swift` and `Sources/YabaiApp/AppStateAssembly.swift`, the server modules and source ordering. The owner itself never goes through the app graph. Reused the following test code and patterns locally.

- From AppCoreTests, the grid pager from `LibraryGridPagingCacheTest.swift`, the navigation and route stores from `AppInitialUiStateFactoryTest.swift`, the catalog and document patterns in `LibraryStateTestSupport.swift`, the page/cache and grid patterns in `AppOwnerTestSupport.swift`, the lookup in `AppPagedWindowBadgeResolverTest.swift`, the cancellation-aware gate in `ReaderPersistenceTestSupport.swift` and the two preference fakes from `AppComicPreferenceTestSupport.swift` without their delay options.
- From AppKavitaTests, `FakeKavitaCatalogSyncer` and `sampleItem` from `KavitaTestSupport.swift`, plus the credential and API stub patterns in `KavitaAuthHelpersTest.swift`. From AppGrimmoryTests, the syncer, credential store and API stub in `GrimmoryTestSupport.swift`. Dropped the extra sync progress scripts. The Grimmory gate takes an async throwing closure, so line 64 can pass `gate.wait`.
- The two download fakes accept shared `FakeDownloadStorage`. Local repositories can share `FakeLocalDocumentRepository.Storage` while keeping separate snapshot flows. The download store publishes a fresh snapshot on each change and atomically checks overlaps. Each scheduled job uses the caller's application scope and a generation so completion of an old job cannot remove a new job. No network, Keychain or actual document files are used. The empty pager uses a private in-memory CoreDatabase. The active route, content URIs and preferences are in-memory fakes in Kotlin. Its null sync-time provider maps to `SourceSyncTimeStore(suiteName: nil)`. No included test opens SharedPreferences or writes Context files, so there is no UserDefaults domain or file directory to clean up.

## 3. Test mapping

All 55 preserve the Kotlin inputs, names and expected results. Counting one classification per case gives **5 faithful without case-specific adaptations, 50 adapted, 0 disabled, 0 Stump omissions**. The download suite has 15 adapted cases. The owner suite has 5 faithful and 35 adapted cases. All cases share MainActor setup and teardown. A local comparison checked display names and assertion counts per case. The 44 download assertions and 161 owner assertions correspond to 205 Swift `#expect` checks, plus throwing requirements for waits, URLs and single elements. Two download cases express their success criteria entirely through the original bounded waits.

“Wait” uses observable completion in place of looper idling or an immediate Android presentation. “Clock” also advances virtual time. “Memory” maps Android trim constants. “URL” maps Android URI inputs. “Error” maps a JVM failure. Additional details follow the tables. Line numbers identify the function declarations.

### AppViewModelRemoteDownloadsTest

| Kotlin line | Kotlin name and Swift display name | Swift function | Swift line | Port |
|---:|---|---|---:|---|
| 26 | download grimmory item marks it local and enables location filter | `downloadGrimmoryItem` | 33 | Wait |
| 60 | download from a source nothing has reached yet checks the source and starts | `downloadFromUnknownSource` | 48 | Wait |
| 89 | download again marks the item downloaded while its first download is still listed | `downloadAgain` | 63 | Wait |
| 117 | download grimmory failure is recorded in downloads snapshot | `recordFailure` | 76 | Wait + error |
| 146 | remove failed download clears it from downloads snapshot | `removeFailure` | 87 | Wait + error |
| 180 | download grimmory success remains successful when progress sync fails | `successfulDownloadDespiteSyncFailure` | 100 | Wait + error |
| 206 | download kavita item marks it local and enables location filter | `downloadKavitaItem` | 109 | Wait |
| 244 | download kavita series container downloads all child issues and marks series local | `downloadSeries` | 129 | Wait |
| 298 | download selected kavita issues enqueues one batch and marks all local | `downloadBatch` | 151 | Wait |
| 342 | partially downloaded kavita series stays local but still exposes series download action | `partiallyAvailableSeries` | 167 | Wait |
| 389 | partially downloaded kavita series reports already local and failed downloads separately | `failedRemainingIssue` | 187 | Wait |
| 439 | remove failed partial series download clears downloaded local state | `removeFailedSeries` | 201 | Wait |
| 495 | series download tracks root and child ids and blocks duplicate child request | `duplicateChild` | 223 | Wait |
| 542 | download stopped without a user cancel stays queued and shows no error | `stoppedDownload` | 241 | Wait |
| 578 | delete grimmory local file removes downloaded state | `deleteGrimmoryFile` | 258 | Wait |

### AppViewModelTest

| Kotlin line | Kotlin name and Swift display name | Swift function | Swift line | Port |
|---:|---|---|---:|---|
| 63 | on item selected opens reader and back returns to library | `openAndBack` | 22 | Faithful |
| 79 | persisted active reader route restores selected item and progress on recreation | `restoreReaderProgress` | 35 | Faithful |
| 120 | persisted off catalog active reader route restores fallback reader item | `restoreFallback` | 52 | Faithful |
| 188 | persisted library series sub-screen restores on recreation | `restoreSeries` | 70 | Wait |
| 231 | reader route restores after process death before the catalog has loaded | `restoreReaderBeforeCatalog` | 85 | Wait |
| 271 | series route survives process death until the catalog has loaded | `restoreSeriesBeforeCatalog` | 106 | Wait + intermittent known issue |
| 318 | restored series route is dropped once the loaded catalog lacks it | `dropMissingSeries` | 139 | Wait |
| 350 | app stop persists active route and clears reader memory caches | `stopAndClearCaches` | 155 | Faithful |
| 375 | ui hidden trim drops previews and distant pages around active reader page | `trimHidden` | 170 | Memory |
| 410 | back from reader drops previews and distant pages before returning to library | `trimOnBack` | 187 | Faithful |
| 445 | critical trim clears reader memory caches | `trimCritical` | 204 | Memory |
| 458 | on item selected waits for remote progress sync before opening reader | `waitForProgress` | 227 | Wait |
| 487 | on downloaded item selected opens reader without waiting for remote progress sync | `openDownloadedComicImmediately` | 243 | Wait |
| 520 | downloaded EPUB opens after its progress pull | `openAfterPull` | 255 | Wait |
| 548 | downloaded EPUB opens without its progress pull once the pull times out | `openAfterTimeout` | 270 | Clock |
| 574 | downloaded EPUB opens when its progress pull fails | `openAfterFailedPull` | 284 | Wait + error |
| 597 | downloaded item network progress failure opens reader silently and marks source unavailable | `downloadedNetworkFailure` | 295 | Wait + error |
| 633 | downloaded item non-network progress failure opens reader and shows notice | `downloadedSyncFailure` | 309 | Wait + error |
| 671 | downloaded item stale progress failure does not show against new selection | `staleFailure` | 323 | Wait + error + URL |
| 715 | remote item open waits while source probe is checking | `checkingSource` | 342 | Wait |
| 748 | retry selected source connection checks offline source again | `retrySelectedSource` | 360 | Wait |
| 770 | network availability retries pending remote sync automatically | `automaticRetry` | 392 | Clock |
| 823 | network availability flushes pending remote sync after failed online attempt | `retryAfterFailure` | 415 | Clock + error |
| 879 | initial network availability does not retry pending offline source until network returns | `initialAvailability` | 440 | Clock |
| 934 | a wifi to cellular handoff retries an unavailable source | `handoff` | 467 | Clock |
| 988 | offline read status change queues pending progress without notice or sync attempt | `queueOfflineProgress` | 490 | Clock |
| 1023 | offline journal save queues pending journal entry without notice or sync attempt | `queueOfflineJournal` | 511 | Clock |
| 1063 | online read status sync failure shows notice after real attempt | `noticeAfterAttempt` | 533 | Clock + error |
| 1096 | startup pending progress pushes downloaded remote items when source is online | `startupPush` | 551 | Clock |
| 1139 | remote progress sync non-network failure still opens reader and shows notice | `openWithNotice` | 568 | Wait + error |
| 1166 | remote progress sync network failure keeps reader closed and marks source unavailable | `networkFailure` | 580 | Wait + error |
| 1198 | remote progress sync network failure prevents remote file preparation | `noPreparation` | 596 | Wait + error |
| 1236 | series selection prevents stale remote open from previous item | `staleOpening` | 618 | Wait |
| 1283 | import success adds item and opens reader | `importComic` | 635 | URL |
| 1308 | import failure leaves selection closed | `failedImport` | 649 | URL |
| 1320 | import failure from settings stays on settings | `failedImportInSettings` | 659 | URL |
| 1334 | open library source returns to library and switches source | `openSource` | 671 | Wait |
| 1347 | imported epub opens local reader | `importEPUB` | 684 | URL |
| 1377 | local library item selection opens reader without remote connectivity | `localWithoutConnection` | 700 | URL |
| 1407 | import success preserves comic metadata on imported item | `importMetadata` | 715 | URL |

## 4. Adaptations, observations and questions

- Every case defers `clearViewModel()` before construction. It calls `onCleared()` on every created owner, including both owners in recreation cases, and cancels the application scope. Swift uses MainActor isolation and explicit `start()` instead of Robolectric and resetting Main. No iOS-only APIs.
- The owner test file uses `@testable import AppCore` for `AppViewModel.swift:168` (the suspending import operation). The catalog support file uses `@testable import DataRepository` for `LibraryRepository.swift:47–49` (the readiness flow constructor and setter), following slice 38. No declaration needed widening.
- Observable waits yield to other tasks and fail at the call site after a ten-second safety deadline. No fixed sleeps. Download tests wait for publication of the relevant entry, local state, filters and derived actions. The extra wait before deleting the Grimmory file stands in for Robolectric’s looper idle because the user cannot reach Delete until the refresh finishes. For duplicate and stopped work they observe the running worker, the second enqueue attempt where applicable, and the final queued state after throwing cancellation. The two stale-selection tests and the downloaded network failure case use a task-local completion signal so negative assertions occur after the original selection's work returns.
- The injected clock advances 3,000 ms for the 2,000 ms EPUB pull timeout. Network recovery, pending progress and journal cases advance 2,000 ms over the 1,500 ms debounce. The virtual interval stays open through publication so a replaced debounce can finish when its Swift task registers late. The startup test waits for the push before advancing 2,000 ms to publish the recorded attempt, including the notice on a non-network failure. Network transitions use the same availability and default-network IDs as the fake monitor in Kotlin. The reconnect case waits for the owner to consume the initial and offline states before each transition.
- Android UI-hidden and running-critical trim map to `.appBackgrounded` and `.memoryWarning`. All original content URI strings are retained as Foundation URLs. JVM illegal-state errors use a localized Swift error with the same message. Network errors use `URLError` with the corresponding code and message. Swift's optional single-element helper and throwing requirements enforce Kotlin cardinality. The online checks share one implementation.

### Ordering risks seen in the initial runs

1. **Series restore during hydration.** `AppViewModelTest.kt:304–314` emits the matching issue and then readiness after a partial catalog. Kotlin expects the saved series and only chapter 1. In a Swift run with back-to-back sends the key was lost and the visible IDs failed that assertion. `Sources/AppCore/ObserveAppCatalogSnapshotsUseCase.swift:65–69` consumes items and readiness in independent tasks. A ready snapshot of the partial catalog can drop the key at `AppActiveRouteStateBridge.swift:40–48`, the same retention rule as `AppActiveRouteStateBridge.kt:68–82`. The port sends the matching issue and readiness back to back, then waits for the final hydrated catalog. Only the two final expectations are intermittent known issues when the key is missing.
2. **Deletion before the initial actions are ready.** `AppViewModelRemoteDownloadsTest.kt:595–607` expects empty downloaded IDs and the server facet after removing the stored Grimmory EPUB. In a Swift run that deleted after IDs appeared, the IDs cleared but the facet remained local through the timeout. Compare Kotlin `AppRemoteDownloadController.kt:173–204` and `AppLibraryStateRecomputeCoordinator.kt:126–143` with Swift `Sources/AppCore/AppRemoteDownloadController.swift:145–158` and `AppLibraryStateRecomputeCoordinator.swift:74–82,112–119`. The ID update is optimistic and the quick presentation can precede the full action calculation. The port waits for the initial local facet, settled availability and delete action before deletion, then requires empty IDs and the server facet together. The series download tests also wait for the full action set. The earlier failure required calling Delete before the action was available.

Both differences were observed against Kotlin test expectations. The Android tests were not run here. The exact production interleavings were not independently traced. The series selection question awaits the Android check in the port plan. No production changes were made.

## 5. Verification

The initial implementation runs below used cached resolution from `ios/`. See [round 1](app-integration-1-round-1.md) for the controls and repeat runs after review.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.447 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.448 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.448 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.388 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.389 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.389 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.454 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.455 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.456 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 1.181 seconds.
✔ Suite ListsRouteAddedTest passed after 1.186 seconds.
✔ Test run with 520 tests in 82 suites passed after 1.187 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests
✔ Test "sync fetches kavita series details serially" passed after 0.062 seconds.
✔ Suite KavitaCatalogSyncServiceTest passed after 0.064 seconds.
✔ Test run with 146 tests in 14 suites passed after 0.064 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppGrimmoryTests
✔ Test addedHistoryKeepsInputOrderAcrossFourSlots() passed after 0.019 seconds.
✔ Suite GrimmoryCatalogSyncServiceTest passed after 0.019 seconds.
✔ Test run with 84 tests in 10 suites passed after 0.019 seconds.
```

No new-target warnings. The initial package build emitted the existing ZIPFoundation manifest warning about the deprecated watchOS v4 deployment target. `git diff --check` exited successfully with no output. The full package suite was intentionally left to the outside-sandbox reviewer.

## 6. Suggested plan update

Mark line 43 complete for the shared graph, all 15 remote download cases and the first 40 deferred AppViewModel cases, over Kavita and Grimmory. Keep the saved series selection question open until the Android check. Keep line 64 open for the remaining 46 AppViewModel cases, reusing this test target. The pre-refactor three-server wording and old line counts on line 43 are stale. No design-system change is needed.
