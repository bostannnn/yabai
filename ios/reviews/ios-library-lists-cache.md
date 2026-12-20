# iOS Library and Lists cache review

## Fixes and verification on iOS

The implementation now resolves incomplete list entries against the local catalog before fetching covers. It keeps a partial lookup separate from the complete item so a late miss cannot clear a successful result. With no catalog row, only a local lookup is allowed. The Library and Lists design and layout are unchanged.

- `AppCore/RemoteCoverController.swift` and `YabaiApp/AppStateAssembly.swift` handle the catalog lookup and start local index warming even while checking connectivity.
- `YabaiApp/AppCoverWarmup.swift` prepares the first grid items and up to two saved list previews. It reads local files only. Grid warmup is capped at 12 regular, seven large or four extra-large covers.
- `FeatureLibraryCovers/DecodedCoverCache.swift` shares decoded images and limits concurrent local decoding to four lanes. Its retained pixel budget is 40 MiB and its entry limit is 96. `YabaiApp/AppCoverLoader.swift` checks the file revision off-main. `FeatureLibrary/LibraryCover+Views.swift` can display a memory hit immediately while validation runs.
- `FeatureLibraryCovers/ThumbnailRepair.swift` rebuilds an unreadable generated thumbnail from its stored original, verifies the failed revision and atomically replaces the file. The loader retries decoding once. If no usable original exists, this repair cannot reconstruct the image.

**Test results** — The new tests in `CoverSnapshotTests`, `DecodedCoverCacheTests` and `CoverReopenTests` cover both server types, launch before catalog hydration, file replacement, clearing, bounded memory, competing requests and repair. Nine test functions were added, one parameterized over both sources. A fresh app graph over 12 saved thumbnails indexed all 12 and decoded the first seven at the default large size without a view requesting them. The test waits for asynchronous preparation. It does not measure first-frame latency.

The focused macOS package run passed 226 tests. The expanded run passed 308 tests in 67 suites, including the new tests. The two runs overlap. SwiftPM used the isolated `.build/cover-only` folder to avoid the other build. Final output was `Test run with 308 tests in 67 suites passed after 35.444 seconds.`

The 30 tests in the cache, retry and controller suites passed in five consecutive concurrent runs. The unsigned Release build for generic iOS finished with `** BUILD SUCCEEDED **`. No app was installed. Physical-device launch timing and memory pressure still need measurement.

To repeat the focused tests from the repository root, use `ios/scripts/kit-test.sh -j 4 --disable-automatic-resolution --scratch-path .build/cover-only --filter 'Cover|ListPreview|ColdStartLibrary|ListsRoute|YabaiAppTests.YabaiAppTests|SyntheticLibrarySeederTests|AppListsHostsTests|AppFrameTests|LibraryObservationTests|LibraryGridPagingWindow|RemoteCatalogRepositories' --no-parallel`. The verified Mac run also used `--build-system native --skip-update` in the isolated folder. For the phone build, use the unsigned compile step in `.github/workflows/ios.yml` with a separate DerivedData path.

**Port plan follow-up** — Record the iOS warmup and decoded-image cache, plus list resolution and thumbnail repair on both platforms. Retain the physical-device cold and warm scroll checks.

## Android follow-up

Android already looks up disk files before indexing finishes and shares decoded images through Coil. Lists now resolves incomplete entries through the local catalog. Both screens can warm local indexes while disconnected and retry visible misses when the server becomes reachable. After a decode failure, Coil can rebuild a managed thumbnail from its stored original and retry once.

The Android regression tests cover both repositories online and offline, a missing or mismatched catalog entry, startup connectivity, and native image decoding on Robolectric API 35. Eight concurrent shelf requests reproduced a missing temporary file during generation. Synchronizing generation, indexing, repair and clearing by thumbnail directory fixed that test. All 1,921 Android debug unit tests passed, including nine new cases. The debug APK built successfully. Physical-device launch timing remains unmeasured.

## Original diagnosis before the fixes

Reviewed the shared Swift package at baseline `4672a0fa`. All Swift source references below are relative to `ios/YabaiKit/Sources`. Android comparisons are by inspection.

## 1. Lists can miss an existing cover and request it again

**Reproduced with a stored list entry and an empty catalog lookup.** A list preview uses the catalog item when available, otherwise it reconstructs the item from the entry (`FeatureLists/ListPreviews.swift:11–12`). The saved fields omit the remote file type, file ID and book ID (`FeatureLists/UserListModels.swift:237–250`). The list and the catalog item can therefore use different disk names even with identical item IDs and cover URLs.

- Kavita keys issue covers by remote file type, which holds the series ID (`DataKavita/KavitaDtos.swift:1322`, `DataRepository/RemoteCacheNames.swift:52–70`). In the shared repository probe the full item hit a cached Grid thumbnail. The entry reconstructed from it made one extra download through the test driver.
- Grimmory uses the remote file ID in the filename and needs the remote book ID for a download (`AppGrimmory/GrimmoryCacheHelpers.swift:8–10`, `AppGrimmory/GrimmoryCoverRepository.swift:51–66`).
- The controller treats both representations as the same request (`AppCore/RemoteCoverController.swift:9–18,139–146,171–173,211`). A failed request can suppress an online retry for 30 seconds. The retry timing is a code observation. This case requires an incomplete lookup and does not apply when the full item is already available.

**Verified with both production repositories and stub APIs.** Seed a valid original, resolve Grid for the full book, then resolve Grid for its saved entry converted back to a book. Kavita made one additional API call and wrote a different thumbnail. Grimmory missed the cached file and returned “Unable to resolve Grimmory book id.” The tests exercised this ordering directly. They do not measure how often it happens on a phone.

Android has the same fallback and naming inputs in `ListsParts.kt:77`, `UserListModels.kt:154`, `RemoteCacheNames.kt:70–79`, `GrimmoryCacheHelpers.kt:8` and `GrimmoryCoverRepository.kt:43`.

**Recommendation** — Resolve missing preview items from the local catalog by ID before permitting a download. Retain the source-specific cover identity for offline entries. Treat arrival of a complete item as a new opportunity to resolve the cover, including after an earlier failure. Test lists-first launch with both sources, online and offline.

## 2. A warm disk cache can still show placeholders on both screens

**Reproduced with 12 distinct persisted Grid thumbnails.** I recreated the store, repository, registry and controller over the same files, requested the 12 URLs in one main-actor pass and then signaled visibility. The immediate result was 0/12. After local work completed it was 12/12 with zero download calls. A fresh controller over the warmed index returned 12/12 immediately. These counts measure URL availability, not visible frames or iPhone latency.

Library and Lists share the controller (`YabaiApp/AppHostBindings.swift:18–20`, `YabaiApp/ListsRoute.swift:231–235`). On a cold index the immediate lookup only checks memory. Validation runs asynchronously with four permits, and publication can wait for scrolling to stop (`AppCore/RemoteCoverController.swift:21,77–103,176–186`, `FeatureLibraryCovers/PersistentRemoteCoverStore.swift:67–85`, `FeatureLibraryCovers/VisibleLibraryCoverRegistry.swift:61–86`). Android checks the disk-backed lookup synchronously in `RemoteCoverController.kt:81,348–353` and `PersistentRemoteCoverStore.kt:77–85`.

**Reproduced separately with one 480 × 720 JPEG.** Repeating the same request on the same app loader returned two distinct images. After replacing the file with garbage, the next request returned nil. Each view holds its own image and the shared loader opens and decodes each request again (`FeatureLibrary/LibraryCover+Views.swift:10,68–70,98–111`, `YabaiApp/AppCoverLoader.swift:12–46`). Android hands display to Coil in `LibraryCover.kt:214–224`. No Android latency measurement was made.

**Recommendation** — Start local lookup and decoding for visible items during catalog restoration, independently of server health checks. Share in-flight requests and a bounded decoded-image cache across screens, keyed by source, asset revision and target size. Invalidate on replacement and source reset. Keep disk operations off the main thread. A memory cache alone will not survive process termination.

## 3. A damaged thumbnail can stay blank

**Reproduced.** I replaced one thumbnail with three invalid bytes, leaving its original intact. With a fresh store, the controller returned the broken thumbnail and left it unchanged. The loader could not decode those bytes. The file check only requires a nonempty regular file and an exact variant hit returns before repair (`FeatureLibraryCovers/PersistentRemoteCoverStore.swift:17–25`, `AppCore/RemoteCoverController.swift:182–186`). The view receives no replacement image (`FeatureLibrary/LibraryCoverImageRequests+Views.swift:86–101`). Android also accepts a nonempty thumbnail in `PersistentRemoteCoverStore.kt:77–85` and `RemoteCoverCacheResolver.kt:32`. I did not reproduce corruption on the user's device.

**Recommendation** — On a confirmed decode failure, invalidate only the failed revision and regenerate once from the original. Bound retries, distinguish cancellation from corruption and preserve newer writes.

## Other work on reopen

By inspection, Library restores up to 240 ordered IDs and resolves the rows asynchronously while the full catalog loads (`AppCore/ColdStartLibraryOrderStore.swift:4`, `AppCore/AppColdStartLibraryViewCoordinator.swift:18–31`, `AppCore/AppOwnerStartup.swift:13–26`). Lists observes saved lists and shelves independently (`AppCore/AppListsModule.swift:50–58`). Connected Lists can check server metadata on entry, with a five-minute in-memory cooldown. Library can auto-refresh an eligible source after 15 minutes (`AppCore/ListsRoute.swift:63–78,124–128`, `FeatureLists/ServerShelves.swift:239–283`, `AppCore/AppLibraryAutoRefreshCoordinator.swift:4–32`). These checks alone do not establish that images were downloaded.

## Original review probes

The macOS package run used `ios/scripts/kit-test.sh --filter 'Reopen|reopen.*ReviewProbe|Cover|ListPreview|ColdStartLibrary|ListsRoute'`. All 218 selected tests passed outside the sandbox, including two temporary probes. An earlier sandboxed run had file-type and app-flow failures that cleared in the host run. The last suite result was `Test run with 82 tests in 17 suites passed after 0.558 seconds.`

With both adapter probes added, `ios/scripts/kit-test.sh --filter 'reopen.*ReviewProbe'` passed all four temporary tests. The last result was `Test run with 1 test in 0 suites passed after 0.202 seconds.` All four probes were removed after verification.

The dedicated library-covers module has 17 Kotlin cases and 34 Swift tests, with 17 matching cases by name and purpose. No existing tests were changed, weakened or removed. No new port was assigned. The comparison covered test names and purposes only. I did not measure device performance, inspect crash logs or capture live server traffic. Keep the port plan unchanged pending a fix and device verification.
