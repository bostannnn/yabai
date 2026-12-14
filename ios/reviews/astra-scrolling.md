# iOS library scrolling and remote covers

13 December 2026 · Slice 73 · Base `eaa967d3`

## Cover delivery

Files below are relative to `ios/YabaiKit/Sources`.

- `FeatureLibraryCovers/VisibleLibraryCoverRegistry.swift` keeps a separate set of pending entries, keyed by insertion order. An empty stop returns immediately. A stop with *p* pending covers sorts only those *p* entries and publishes in the same order as Kotlin. A later immediate promotion, removal or source reset cancels any queued value for the affected entry.
- `FeatureLibraryCovers/PersistentRemoteCoverStore.swift` and `RemoteCoverCacheResolver.swift` expose an in-memory thumbnail hint. The validated lookup still probes cold, original and legacy files. It removes an invalid hint only if it still refers to the same index record. Alternate names are computed lazily on a miss.
- `AppCore/RemoteCoverDataSource.swift`, `SourceCoverRepository.swift` and `RemoteCoverController.swift` separate synchronous presentation from storage validation. `AppKavita/KavitaCoverRepository.swift` and `AppGrimmory/GrimmoryCoverRepository.swift` forward the new protocol requirement so both production sources use the common index with their existing filename rules.
- Display can trigger one local validation per registry entry, including offline. Repeated reads can still pick up new index entries. Validation runs off the main actor under the existing four permits. A visible online prefetch can supersede an in-flight local lookup and fetch or rebuild a missing thumbnail. Cancellation, nonce and source generation checks protect publication. A queued file cannot bypass the scroll gate through a later index hit.

Compared with `VisibleLibraryCoverRegistry.kt`, `RemoteCoverController.kt`, `RemoteCoverDataSource.kt`, `SourceCoverRepository.kt`, `PersistentRemoteCoverStore.kt`, `RemoteCoverCacheResolver.kt` and the two server cover repositories, iOS now returns a known thumbnail URL without synchronous validation. A stale hint can briefly point to a missing file. Validation withdraws it or substitutes a valid original. Cold or legacy files can initially show the placeholder and appear after validation, at idle if scrolling. Local imports, paths, thumbnail sizes, remote access policy, layout and drawing are unchanged. No new iOS-only APIs or dependencies.

## Checks

The Android cover module has 17 unit tests and the Android controller has 15. No new Kotlin ports, omissions, disables or changes to existing assertions. Six Swift cases were added under `ios/YabaiKit/Tests`.

- `FeatureLibraryCoversTests/VisibleLibraryCoverRegistryTest.swift` measures empty stops at 180, 2,190 and 10,000 retained entries. A separate case queues four distinct updates among 2,190 entries, cancels two and checks the remaining publication order.
- `AppCoreTests/AddedCoverCoordinationTest.swift` checks that 20 display queries produce one background validation and zero downloads, five concurrent visibility requests produce one further validation and one download, and a reset discards the queued result. It also checks promotion of an outstanding cache-only request to a full prefetch.
- `AppCoreTests/SourceCoverRepositoryTest.swift` uses real files for cold offline display and removal, fallback, regeneration and reset of a thumbnail. `AppCoreTests/CoverTestSupport.swift` and `AppIntegrationTests/ServerFakes.swift` supply the index method for in-memory fakes.

## Follow-up for the port plan

Keep Release measurements on iPhone open. Test the combined changes with slice 76 on both servers, warm and cold, including offline startup, flings, reversals, stops, returning from a book and a cover reset. Compare late frames and main-thread file activity. Mac registry timings measure only the empty-stop code path. This change leaves image decoding and the prefetcher's retry policy untouched. No edits to slice 76, Android, the design system, the port plan or parity files.

## Verification

`swiftc -frontend -parse` covered all 13 changed Swift files above. `git diff --check` reported no whitespace errors. The combined command exited successfully with `swift parse and diff checks passed`. The coordinating session runs the kit builds and tests. Include `FeatureLibraryCoversTests|RemoteCoverControllerTest|AddedCoverCoordinationTest|SourceCoverRepositoryTest|AppViewModelLibraryTest` in the filter. The empty-stop diagnostic prints `Cover registry idle pair` and the mean duration over 1,000 pairs at each size.
