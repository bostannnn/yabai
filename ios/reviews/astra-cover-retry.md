# Library cover recovery on iOS

## Finding

A visible book with a cold cache and a dropped connection could keep its placeholder for an entire browse context. The grid and both shelf prefetchers remembered the signal before learning the outcome. The controller removed the outstanding request but kept returning the same key. Android has the same one-shot behavior in `LibraryVisibleCoverPrefetcher.kt` lines 37 and 85, `LibraryShelvesPreviewCoverPrefetcher.kt` lines 19 and 30, `LibraryShelfBrowserCoverPrefetcher.kt` lines 35 and 109 and `RemoteCoverController.kt` lines 102–111. The registry defers display while scrolling and needs no change.

## Changes and limits

- `AppCore/RemoteCoverController.swift` and new `RemoteCoverRetry.swift` give an online request one automatic retry after 750 ms for selected connection, DNS and timeout errors. The wait holds no permit. Both attempts use the original task, source version, request nonce and four-permit limit. The controller checks connectivity after acquiring a permit. Source reset or item removal cancels requests and clears their retry state.
- A final error or empty result makes that item, cover identity and variant eligible for a new key after 30 seconds. An offline pass leaves the next online pass eligible, including when connectivity drops during the stagger. No polling, global generation change or extra work on display reads.
- `FeatureLibrary/LibraryVisibleCoverPrefetcher.swift` and its `+Views` file, plus `FeatureLibraryShelves/LibraryShelfBrowserCoverPrefetcher+Views.swift` and `LibraryShelvesPreviewCoverPrefetcher+Views.swift`, remember only the latest key per item and variant. Repeated failures do not accumulate historical keys.
- This deliberately extends Android behavior. After the automatic retry, recovery needs another normal visibility pass after the cooldown. A static screen may still show the placeholder. An already requested cover may complete offscreen. Image decoding, malformed image files and bulk preload are outside this fix. No new iOS-only API. Suggested port-plan follow-up is to check a stationary grid and shelves on both servers under interrupted connectivity on a device.

## Tests

`AppCoreTests/VisibleCoverRetryTests.swift` adds six Swift cases covering delayed success with scroll gating and deduplication, cooldown and isolation, empty and authentication results, offline recovery, loss during stagger and reset during the delay. `FeatureLibraryTests/LibraryVisibleCoverPrefetcherTest.swift` uses the new history for the existing exclusion test with the same assertion. Android has 15 controller, 6 registry, 4 grid prefetch and 4 preview prefetch unit tests. No new Kotlin ports or skipped cases in this fix.

`swiftc -frontend -parse` on all eight touched Swift files and scoped `git diff --check` finished with `Cover parse and whitespace checks passed`. The coordinating session runs the shared kit tests. Android and device builds were not run in this review.
