# Slice 17 — library covers and shelves logic

2026-12-10. Both targets are implemented. The final focused offline run passes all **72 tests**: **47 ported Kotlin unit cases and 25 additions**, with no warnings in the new targets. The full run registers 2,046 tests and exits 1 only for the unchanged, documented CoreCommon sandbox commit failure. No new test is skipped. The relative-localization limitation below remains explicit; this is not a claim of exhaustive locale parity.

## 1. Files created or changed

- `YabaiKit/Package.swift`: two library products, two production targets and their test targets only. `FeatureLibraryCovers` depends on `CoreModel`, `DataRepository`; `FeatureLibraryShelves` depends on `CoreModel`, `FeatureLibrary`. No new package, dependency resolution, CoreCommon or YabaiUI dependency.
- `YabaiKit/Sources/FeatureLibraryCovers/`: six Swift files, named after the six Kotlin files.
- `YabaiKit/Sources/FeatureLibraryShelves/`: eleven Swift files, named after the corresponding Kotlin files.
- `YabaiKit/Tests/FeatureLibraryCoversTests/`: the four Kotlin test files plus `CoverTestSupport.swift`.
- `YabaiKit/Tests/FeatureLibraryShelvesTests/`: the six Kotlin test files plus `ShelfTestSupport.swift` and `LibraryShelvesAddedTest.swift`.
- This report, `reviews/feature-library-covers-shelves-swift.md`.

**Existing targets changed: none. Visibility changes: none.** Existing CoreModel string collections, UTF-16 helpers, case comparison, root lowercase, trim, atomic file writing, search, facets, series keys and short date labels are reused. Existing FeatureLibrary progress, continuation and grid-variant types/functions and DataRepository's AsyncMutex are reused unchanged. The internal FeatureLibrary LRU has no declared initializer that can be exposed with an access modifier (its synthesized memberwise initializer remains internal); the small access-order get/put algorithm is copied into the shelves computer's private Cache, with limit 12. No changes outside `ios/`, no Android, design-system, plan, signing, branch, commit or push changes.

## 2. Kotlin declaration coverage

Bases: `feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/covers/` and `feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/`. Swift destinations below are under `YabaiKit/Sources/<target>/`. Data value declarations include every stored constructor property; enum declarations include all entries in declaration order. Companion members and supporting members are spelled out below. Local variables inside function bodies are not separate API declarations.

### FeatureLibraryCovers — all six files

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LibraryCoverVariant`, `fileKey`, `width`, `height`, five entries | `LibraryCoverVariant.swift`; String raw names, CaseIterable |
| `thumbnailDirectoryName` | `LibraryCoverVariant.swift` |
| `thumbnailDirectoryPrefix` | `LibraryCoverVariant.swift` |
| `thumbnailFileName` | `LibraryCoverVariant.swift`; last literal UTF-16 dot |
| `RemoteCoverStorageDirectory` | `RemoteCoverStorageDirectories.swift` |
| `KAVITA_COVER_DIRECTORY_NAME`, `KAVITA_LEGACY_COVER_DIRECTORY_NAME` | `RemoteCoverStorageDirectories.swift` |
| `STUMP_COVER_DIRECTORY_NAME`, `STUMP_LEGACY_COVER_DIRECTORY_NAME` | `RemoteCoverStorageDirectories.swift` |
| `GRIMMORY_COVER_DIRECTORY_NAME`, `GRIMMORY_LEGACY_COVER_DIRECTORY_NAME` | `RemoteCoverStorageDirectories.swift` |
| `CachedRemoteCoverFile` | `PersistentRemoteCoverStore.swift` |
| `PersistentRemoteCoverStore`, constructor and five concurrent collections | `PersistentRemoteCoverStore.swift`; injected directory URLs, one Mutex-protected State |
| `cachedCoverFile`, `cachedThumbnailFile` | `PersistentRemoteCoverStore.swift` |
| `persistentCoverFile`, `thumbnailCoverFile` | `PersistentRemoteCoverStore.swift` |
| `withStorageLock`, `storageMutex` | `PersistentRemoteCoverStore.swift`; per-name AsyncMutex; storageMutex internal for queue-based test coordination |
| `warmStorageDirectoryIndex`, `indexFiles` | `PersistentRemoteCoverStore.swift` |
| `deleteStorageDirectoriesWithPrefix` | `PersistentRemoteCoverStore.swift` |
| `moveLegacyCoverIfPresent` | `PersistentRemoteCoverStore.swift`; rename, then copy and nonrecursive source delete |
| `recordPersistentCoverFile`, `recordThumbnailFile` | `PersistentRemoteCoverStore.swift` |
| `clearStorageDirectory` | `PersistentRemoteCoverStore.swift` |
| `storageDirectory`, `existingStorageDirectory`, `legacyStorageDirectory` | `PersistentRemoteCoverStore.swift`; only storageDirectory creates folders |
| `LibraryCoverThumbnailGenerator`, `ensureThumbnail` | `LibraryCoverThumbnailGenerator.swift` |
| `Bitmap.scaleToFit`, `calculateInSampleSize` | `LibraryCoverThumbnailGenerator.swift`; CGImage, Float arithmetic |
| `THUMBNAIL_QUALITY` | `LibraryCoverThumbnailGenerator.swift`; 95 → 0.95 |
| `CachedCoverAsset` | `RemoteCoverCacheResolver.swift` |
| `RemoteCoverCacheResolver`, constructor | `RemoteCoverCacheResolver.swift` |
| `cachedCover`, `resolveCoverFile` | `RemoteCoverCacheResolver.swift` |
| `warmCacheIndexes`, `clearCachedCovers` | `RemoteCoverCacheResolver.swift` |
| `ensureThumbnailOrOriginal`, `findLegacyCachedCover` | `RemoteCoverCacheResolver.swift` |
| `VisibleLibraryCoverRegistry`, entries, viewportScrolling | `VisibleLibraryCoverRegistry.swift`; MainActor Observable, ignored map/scroll state |
| `presentedUriFor`, `resolvedUriFor`, `rememberDisplayedFallbackUri` | `VisibleLibraryCoverRegistry.swift` |
| `promoteResolvedUriImmediately`, `promoteResolvedUriWhenViewportIdle` | `VisibleLibraryCoverRegistry.swift` |
| `onViewportScrollingChanged`, `remove`, `entryFor` | `VisibleLibraryCoverRegistry.swift`; insertion order retained |
| `VisibleLibraryCoverKey` | `VisibleLibraryCoverRegistry.swift`; UTF-16 keys |
| `VisibleLibraryCoverEntry`, resolved/displayed/pending URIs, `presentedUri`, `promoteResolvedUri` | `VisibleLibraryCoverRegistry.swift`; only resolvedUri observable |

### FeatureLibraryShelves — logic and line 54 handoff

| Kotlin declaration | Swift destination, or deferral reason |
|---|---|
| `LibraryShelvesInput` | `LibraryShelvesState.swift` |
| `ContinueReadingShelfItem` | `LibraryShelvesState.swift` |
| `NextInSeriesShelfItem` | `LibraryShelvesState.swift` |
| `RecentlyFinishedShelfItem` | `LibraryShelvesState.swift` |
| `LibraryShelvesState`, `hasContent`, `allItems`, `asLoading`, `ready`, `placeholderLoading` | `LibraryShelvesState.swift` |
| `LibraryShelvesStateComputer`, `compute` | `LibraryShelvesStateComputer.swift` |
| `stateCache`, anonymous `removeEldestEntry` | `LibraryShelvesStateComputer.swift`; private access-ordered Cache, one Mutex, 12 entries |
| `buildContinueReadingShelf`, `buildNextInSeriesShelf`, `buildRecentlyFinishedShelf` | `LibraryShelvesStateComputer.swift` |
| `ItemProgressSummary.isComplete`, `.hasActivity` | `LibraryShelvesStateComputer.swift`; private extensions |
| `NextInSeriesShelfItem.seriesGroupKey`, `ReadableItem.localSeriesGroupKey` | `LibraryShelvesStateComputer.swift` |
| `SHELVES_STATE_CACHE_LIMIT`, `LibraryShelvesStateCacheKey` | `LibraryShelvesStateComputer.swift` |
| `IdentityBox`, `equals`, `hashCode` | `LibraryShelvesStateComputer.swift`; decided content equality/count hashing, no identity wrapper |
| `continueReadingSupportingText` | `LibraryShelvesText.swift` |
| `ContinueReadingShelfItem.tileSupportingText`, `.tileMetaText` | `LibraryShelvesText.swift` |
| `NextInSeriesShelfItem.tileSupportingText`, `.tileMetaText` | `LibraryShelvesText.swift` |
| `RecentlyFinishedShelfItem.tileSupportingText`, `.tileMetaText` | `LibraryShelvesText.swift` |
| `LibraryShelfBrowserEntry` | `LibraryShelfBrowserEntries.swift` |
| `ShelfBrowserSortMode`, its seven entries and `label` | `LibraryShelfBrowserEntries.swift` |
| `LibraryShelfBrowserState.browserEntries` | `LibraryShelfBrowserEntries.swift` |
| `List<LibraryShelfBrowserEntry>.searchedBy`, `.sortedFor` | `LibraryShelfBrowserEntries.swift` |
| `shelfBrowserSortModes` | `LibraryShelfBrowserEntries.swift` |
| `LibraryShelvesPerfLog`, `ENABLED`, `TAG`, `startNanos`, `logSince` | `LibraryShelvesPerfLog.swift`; Logger category LibraryPerf, ENABLED true |
| `LibraryShelfBrowserKind`, its three entries and `title` | `LibraryShelfItemsSheet.swift` |
| `LibraryShelfBrowserState`, `ContinueReading`, `NextInSeries`, `RecentlyFinished`, `kind`, `books`, `title`, `count` | `LibraryShelfItemsSheet.swift`; associated-value enum |
| `LibraryShelvesState.browserState`, `.browserTabs` | `LibraryShelfItemsSheet.swift` |
| `LibraryShelfItemsBrowser` | line 54: composable browser, layout/state/effects wiring |
| `ShelfBrowserHeader` | line 54: composable tabs row |
| `ShelfBrowserGrid` | line 54: composable grid |
| `ShelfBrowserList` | line 54: composable list |
| `ShelfBrowserGridCard` | line 54: composable tile |
| `ShelfBrowserEmptyState` | line 54: composable empty/search state |
| `Modifier.shelfSwitchEntrance` | line 54: entrance animation/modifier |
| `ShelfBrowserHeaderKey` | line 54: lazy layout row key, drawing-only use |
| `ShelfSwitchSlide`, `ShelfSwitchWindowMillis`, `ShelfSwitchFadeOutMillis` | line 54: entrance-animation constants |
| `LibraryShelfTab`, `label`, `browserKind`, three entries | `LibraryShelvesSections.swift` |
| `libraryShelfTabCounts` | `LibraryShelvesSections.swift`; ordered tuple array |
| `ShelfStripItemLimit`, `ShelfPreviewItemLimit` | `LibraryShelvesSections.swift`; 12 and 4 |
| `LibraryShelfTabsBand` | line 54: composable band |
| `ShelfStripCard` | line 54: composable strip tile |
| `LibraryShelfBrowserViewState`, constructor, sortModes, layouts, `sortMode`, `setSortMode`, `showsList`, `setShowsList`, `scrolled` | `LibraryShelfBrowserOptions.swift`; MainActor Observable, internal scrolled setter |
| `LibraryShelfBrowserViewState.Saver` | `LibraryShelfBrowserOptions.swift`; Codable LibraryShelfBrowserSavedForm, `save`, throwing `restore` |
| `SortSectionId`, `LayoutSectionId`, `GridOptionId`, `ListOptionId` | `LibraryShelfBrowserOptions.swift` |
| `rememberLibraryShelfBrowserViewState` | line 54: rememberSaveable lifecycle |
| `LibraryShelfBrowserOptionsButton` | line 54: composable options control |
| `shelfPreviewCoverPrefetchTargets` | `LibraryShelvesPreviewCoverPrefetcher.swift` |
| `ShelfPreviewCoverPrefetchTarget`, `SHELF_PREVIEW_PREFETCH_STAGGER_MILLIS` | `LibraryShelvesPreviewCoverPrefetcher.swift`; 24 ms |
| `LibraryShelvesPreviewCoverPrefetcher` | line 54: composable effects and remembered signaled-key set |
| `shelfBrowserCoverPrefetchTargets` | `LibraryShelfBrowserCoverPrefetcher.swift`; internal, tested |
| `shelfBrowserCoverImageVariant` | `LibraryShelfBrowserCoverPrefetcher.swift` |
| `ShelfBrowserCoverPrefetchTarget`, `ShelfBrowserCoverPrefetchRequest`, `ShelfBrowserCoverPrefetchScrollDirection` | `LibraryShelfBrowserCoverPrefetcher.swift` |
| `ShelfBrowserLeadingRows` | `LibraryShelfBrowserCoverPrefetcher.swift`; 1 |
| `ShelfBrowserCoverPrefetchMaxTargetsWhileScrolling` | `LibraryShelfBrowserCoverPrefetcher.swift`; 6 |
| `ShelfBrowserCoverPrefetchDelayMillis`, `ShelfBrowserCoverPrefetchStaggerMillis` | `LibraryShelfBrowserCoverPrefetcher.swift`; 48, 16 ms |
| `ShelfBrowserCoverPrefetchScrollDelayMillis`, `ShelfBrowserCoverPrefetchScrollStaggerMillis` | `LibraryShelfBrowserCoverPrefetcher.swift`; 96, 32 ms |
| `ShelfBrowserVisibleCoverPrefetcher` | line 54: composable viewport effects, collection and scheduling |
| `rememberLibraryShelfBrowserSearchQuery` | line 54: composable saved state |
| `LibraryShelfBrowserTopBar` | line 54: composable bar/focus/back handling; no separate non-drawing declaration in this file |
| `LibraryShelvesZone` | line 54: composable card/band/effect wiring |
| `CardBesideBand` | line 54: composable measurement/layout |
| `StackedSpacing`, `ShelfBesideCardCoverWidth` | line 54: drawing sizes |
| `ShelfCoverLayout` | line 54: drawing-only value, explicitly excluded |
| `ShelfPreviewCard`, `ShelfListRow`, `ShelfCover` | line 54: composable cards and cover |
| `LibraryShelvesSlotPlaceholderTag` | `LibraryShelvesPlaceholders.swift`; shared accessibility/test identifier |
| `ShelfPreviewPlaceholderRow`, `LibraryShelvesSlotPlaceholder` | line 54: composable skeletons |
| `ShelfPreviewPlaceholderCount` | line 54: skeleton drawing count |
| `CardSkeletonLineGap`, `CardSkeletonLineHeight`, `CardSkeletonTitleWidth`, `CardSkeletonLineWidth` | line 54: skeleton drawing sizes |
| `LibraryShelvesTopSlot` | line 54: composable loading/content slot, no separate non-drawing declaration |

`LocalLibraryCoverGeneration` is read only in the two deferred composable effect/remember keys (browser prefetcher and shelves zone). No ported pure target-selection function reads it or caches its results. Line 54 must pass the generation as an input to its effect/owner and rerun target selection when it changes; there is no Compose-local substitute or new hidden global here.

## 3. Tests

All 47 Kotlin unit names are retained as Swift Testing display names, one Swift file per Kotlin test file. No unit test is disabled or omitted. Robolectric file/image cases use isolated temporary roots, ImageIO encoded PNG/JPEG and decoded dimensions/pixels. The locked-clear test waits until AsyncMutex has an actual queued waiter; no timed sleep is used. Cache assertSame/NotSame become value plus internal hit-counter checks per the decided mapping.

| Test file | Kotlin | Ported | Added |
|---|---:|---:|---:|
| LibraryCoverThumbnailGeneratorTest | 4 | 4 | 4 |
| PersistentRemoteCoverStoreTest | 4 | 4 | 6 |
| RemoteCoverCacheResolverTest | 3 | 3 | 3 |
| VisibleLibraryCoverRegistryTest | 6 | 6 | 2 |
| LibraryShelvesStateComputerTest | 10 | 10 | 0 |
| LibraryShelfBrowserTabsTest | 4 | 4 | 0 |
| LibraryShelfItemsBrowserEntriesTest | 8 | 8 | 0 |
| LibraryShelfTabCountsTest | 2 | 2 | 0 |
| LibraryShelvesPreviewCoverPrefetcherTest | 4 | 4 | 0 |
| LibraryShelvesTextTest | 2 | 2 | 1 |
| LibraryShelvesAddedTest | — | — | 9 |
| **Total** | **47** | **47** | **25** |

Added coverage: small and sampled large thumbnails, EXIF orientation 6, invalid and empty files, untouched destination, blue decoded pixels; warm index eligibility and late recording, legacy fallback, prefix-only folder deletion, concurrent directory serialization, cancelled waiter, nonempty migration-destination preservation; resolver download/record/clear, migration/fallback and file names; observed promotion versus unobserved fallback, registry key isolation/removal; Codable flat-list roundtrip, unknown names, truncated rows, duplicate kinds and Boolean parsing; sole reading-card count, all seven sorts with case-only ties and leading articles, author/series search, available sorts and labels; non-UTC day/year boundaries, relative labels; content-equal cache hits, access promotion and eviction at 12; state helpers and browser prefetch offsets/filtering/dedupe/direction/limits; three source continuation paths.

The 10 instrumentation cases (five in `LibraryShelvesZoneActionsTest`, five in `LibraryShelvesTopSlotTest`) remain with line 54 as expressly requested: they require rendered screens, semantics, clicks, animation clocks and measured layout. No disabled stand-ins were added to this logic slice.

No Kotlin-generated JSON fixtures were produced. The brief supplies no Kotlin execution/fixture route for these Android modules and forbids Android changes; parity evidence is the original 47 case datasets/assertions plus the named added checks. This is not a claim that Kotlin executed on this Mac.

## 4. Mappings, deviations, Apple APIs and Questions

- File is a file URL. The shared `isNonemptyCoverFile` uses FileManager's directory flag and file size everywhere. Directory enumeration uses FileManager's native unspecified order, including the prefix-delete loop; all returned caller-facing candidate arrays retain Kotlin input order. Map construction does not rely on directory enumeration order. Enumerated child names are joined back to the supplied parent URL so warm-up does not canonicalize `/var` into `/private/var` and change URL identity. Additional clear directories retain the supplied array order.
- Async I/O entry points use `@concurrent`, run in the caller's task and create no detached work. All store dictionaries/sets sit behind one Synchronization Mutex, never across await. Per-directory AsyncMutex instances are created under that lock. Cancellation is rethrown, including task cancellation checked before migration fallback. Ignored mkdir/delete outcomes remain ignored.
- Thumbnail bounds are raw ImageIO pixel properties, no EXIF transform. Sample 1 decodes directly; larger samples use max-pixel-size ceil(long edge / sample), transform false. The Float fit never enlarges and returns the original CGImage when it already fits. Scaling uses 8-bit sRGB premultiplied-last CoreGraphics, high interpolation. JPEG uses quality 0.95 and the existing atomic writer with the exact target description and encode-error text. A sampled-size rounding difference of one pixel is permitted by the brief; encoder bytes/colour rounding are platform-dependent.
- The shelves cache intentionally uses content equality instead of reference identity, as decided. Rebuilt equal values may hit where Kotlin misses; outputs remain equal. All cache work is under one Mutex; stable sorting and insertion-ordered grouping preserve first-wins ties.
- The saver retains entries order and flat triples. **Unknown kind or sort throws**, matching Kotlin valueOf rather than silently defaulting. Incomplete triples throw rather than trapping. Duplicate kinds use the last sort and any true layout; Boolean parsing is case-insensitive `true` only. `scrolled` is not saved and restores false.
- `browserEntries` and continue-reading tile text throw because existing progress formatting throws for invalid Float values. Negative prefetch take limits throw where Kotlin evaluates take. No exception path is turned into a Swift trap.
- Apple-specific APIs: ImageIO (`CGImageSourceCreateWithURL`, `CGImageSourceCopyPropertiesAtIndex`, `CGImageSourceCreateImageAtIndex`, `CGImageSourceCreateThumbnailAtIndex`, `CGImageDestinationCreateWithURL`, `CGImageDestinationAddImage`, `CGImageDestinationFinalize` and pixel/orientation/thumbnail/quality keys); CoreGraphics (`CGImage`, `CGColorSpace.sRGB`, `CGContext`, premultiplied alpha, high interpolation); Observation (`@Observable`, `@ObservationIgnored`, test `withObservationTracking`); os (`Logger`, public debug interpolation); Synchronization (`Mutex`); Foundation (`URL`, FileManager, Date/TimeZone/Gregorian Calendar, relative/date/number formatters, Codable, DispatchTime); Darwin rename/remove for Java-like nonrecursive file moves/deletes. None is iOS-only. No simulator or device build was attempted.
- Android DateUtils' relative branch uses elapsed-minute/hour thresholds, then calendar-day distance in the **system zone**, even when a different `zone` argument was supplied to tileMetaText; only the older-date branch uses that argument. This is retained. The date branch reuses CoreModel's shortDayLabel. Relative formatting uses Foundation's locale-aware short units and beginning-of-sentence context. Source checked: [Android relative formatter](https://android.googlesource.com/platform/prebuilts/fullsdk/sources/+/refs/heads/main/android-35/android/text/format/RelativeDateTimeFormatter.java), [CLDR English international short units](https://raw.githubusercontent.com/unicode-org/cldr/release-44/common/main/en_001.xml). English zero minutes has an explicit past-direction correction because Foundation otherwise says “In 0 min”. Locale text can differ with the OS CLDR version; non-English sub-minute past direction remains an unresolved parity gap: Foundation formats zero as future, and the explicit correction currently covers English only.

### Questions — Kotlin behavior retained

1. A warmed directory deliberately stops discovering files written outside the store until another warm or explicit record; removed/bad indexed files do not trigger a fallback disk scan after warm.
2. Cached originals and legacy-base-name paths generate thumbnails outside the storage lock. Concurrent generation can share the atomic writer's deterministic `.tmp` name. Only migration/download is serialized; this port does not expand the lock's scope.
3. Preview prefetch deduplicates by item id, while browser prefetch deduplicates by prefetch key. Different preview items with the same key can therefore both be returned.
4. Saver restore throws on unknown names and malformed saved rows. It is not forward-compatible with unknown enum entries.
5. The tile date `zone` argument does not control relative-day formatting, and future timestamps pass the signed “less than a week” check into DateUtils even if far in the future.

## 5. Commands and final output

Final focused validation (exit 0):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'FeatureLibraryCoversTests|FeatureLibraryShelvesTests'
✔ Test run with 40 tests in 8 suites passed after 0.011 seconds.
✔ Suite LibraryCoverThumbnailGeneratorTest passed after 0.314 seconds.
✔ Test run with 32 tests in 6 suites passed after 0.314 seconds.
```

Full offline validation (exit 1): **2,046 registered tests, 346 suites, 20 pre-existing skips, one failed test, 2,025 passing tests**. All new tests pass again (40 shelves, 32 covers). The sole failure is `CoreCommonTests/LibraryPreferencesAdditionsTest.swift:66`, “Added: startup batch applies changes in order and preserves unrelated values”: `startup.commit(...)` returns false through `UserDefaults.synchronize()`. `AGENTS.md` explicitly documents this as a sandbox failure, not a slice blocker. No full rerun was used to hide it; the reviewer must run the same command outside this sandbox. The pre-existing animation test passed on this full run.

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.025 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.025 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
Exit 1
```

Final focused and full logs contain **zero warnings in either new production/test target**. The only final compiler warning is ZIPFoundation's existing manifest deprecation (`watchOS .v4`). The initial cold build also reported three pre-existing unnecessary-effect warnings in DataGrimmoryTests, not repeated in the final incremental runs. No existing warning was changed.

```text
git diff --check
(no output; exit 0)

swift format format --in-place --recursive YabaiKit/Sources/FeatureLibraryCovers YabaiKit/Sources/FeatureLibraryShelves YabaiKit/Tests/FeatureLibraryCoversTests YabaiKit/Tests/FeatureLibraryShelvesTests
(no output; exit 0)
```

The first complete focused run exposed warm-index URLs changing from `/var` to `/private/var`; the implementation now reconstructs each child from its supplied parent. Those unchanged Kotlin case assertions now pass. Three added search-order expectations were corrected after checking Kotlin `LibraryFilters.kt:148–190`: search ranks and then compares display labels; it does not preserve input order by default. No existing test was edited or weakened. The English relative zero-minute correction is covered by a named added regression.

Logs: `YabaiKit/.build/slice17-*.log` (ignored build artifacts). Commands used only cached package dependencies; no fetch permitted. Initial cold build began before all test files were present; its temporary empty-test-target manifest warning is not a final validation result. Standalone Foundation probes used `swift -module-cache-path YabaiKit/.build/module-cache -e …` to check relative formatting behavior; all test runs use the prescribed script.

## 6. What IOS_PORT_PLAN.md should now say

Suggested status: **slice 17 implemented, focused tests passed, awaiting review and outside-sandbox full verification**. The required full command fails only on the already documented CoreCommon sandbox assertion; do not state that this sandbox full run passed. Line 17 implements the six cover files and all non-drawing shelves declarations, with 47 Kotlin unit cases and 25 added cases. Keep line 54's screens/effects and ten instrumentation cases pending. Review the non-English sub-minute relative-time limitation before claiming complete localized parity. Record the URL/ImageIO/Observation/Mutex/saver mappings, the 12-entry content-key LRU, unchanged existing targets, native directory enumeration order and relative-localization limitation. Do not mark device parity or screen rendering complete.
