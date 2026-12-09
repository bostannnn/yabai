# FeatureLibrary part 2 — slice 16 review

Reviewed 2026-12-09 against the uncommitted implementation, the Kotlin sources, `AGENTS.md`, the port plan and the coder's brief/report. The brief's mapping decisions are treated as given.

## Findings

**No actionable findings in the reviewed slice.** I found no demonstrated behavioral mismatch outside the accepted mappings, missing assigned declaration, or dropped/weakened Kotlin test. This is a source review plus Mac test result, not device or screen acceptance.

**The full-suite gate remains blocked outside this change.** My full offline run reproduced the existing failure in `YabaiKit/Tests/CoreCommonTests/LibraryPreferencesAdditionsTest.swift:66`: the startup batch's `commit` returns false. The underlying return is `defaults.synchronize()` in `YabaiKit/Sources/CoreCommon/StartupPreferences.swift:44`. This is the only recorded issue; the later assertions do not fail. Neither file belongs to this slice's diff. This is a reproduced validation blocker, not a new slice-16 finding; its cause was not investigated here.

## Kotlin test parity

Compared the input data, branches and assertions, including helper assertions and loop cases, rather than counting test names alone. All **124 assigned cases are faithfully ported; 0 weakened, 0 missing, 0 skipped** under the agreed mappings.

| Test file stem | Kotlin cases | Faithful | Weakened | Missing |
|---|---:|---:|---:|---:|
| LibraryDerivedStateComputerTest | 17 | 17 | 0 | 0 |
| LibraryBookPageModelTest | 18 | 18 | 0 | 0 |
| LibraryItemCardsTest | 13 | 13 | 0 | 0 |
| LibraryCoverPlaceholderTest | 10 | 10 | 0 | 0 |
| LibraryReadingCardModelTest | 9 | 9 | 0 | 0 |
| LibraryScrollRestoreTest | 8 | 8 | 0 | 0 |
| LibrarySeriesContinuationResolverTest | 7 | 7 | 0 | 0 |
| LibraryTileProgressTest | 6 | 6 | 0 | 0 |
| LibraryCoverPaletteTest | 5 | 5 | 0 | 0 |
| LibraryCoverImageRequestsTest | 5 | 5 | 0 | 0 |
| LibraryDownloadSelectionTest | 4 | 4 | 0 | 0 |
| LibraryVisibleCoverPrefetcherTest | 4 | 4 | 0 | 0 |
| LibraryWindowBadgesTest | 3 | 3 | 0 | 0 |
| LibraryHeaderTest | 3 | 3 | 0 | 0 |
| LibraryCoverPreloadTargetsTest | 2 | 2 | 0 | 0 |
| LibraryRatingBadgeStateTest | 2 | 2 | 0 | 0 |
| LibraryBookPageTagRowsTest | 1 | 1 | 0 | 0 |
| LibraryWindowBadgesResolveTest | 1 | 1 | 0 | 0 |
| BookDescriptionRepositoryTest (app) | 6 | 6 | 0 | 0 |
| **Total** | **124** | **124** | **0** | **0** |

The 118 feature cases are the assigned remainder of the module's 224 Kotlin cases; the other 106 belong to part 1. The three cache identity assertions correctly become output equality plus a hit-counter assertion. Paging keeps the original placeholder positions. The badge recomposition test uses the explicitly agreed two-call async resolve mapping. Palette comparisons retain their channel tolerances and alpha checks. Kotlin test names are retained as Swift Testing display names.

The coder also supplied 18 added FeatureLibrary cases and one CoreModel hash case. All passed. Nine reviewer scratch cases were added temporarily, passed, and were deleted; no reviewer test remains in the tree.

## Scope and evidence

Read and compared all 18 assigned whole Kotlin files: `LibraryDerivedStateComputer`, `LibraryDerivedState`, `LibraryPageCounts`, `LibrarySourceIndex`, `LibraryOrderedItemScope`, `LibrarySeriesContinuationResolver`, `LibrarySeriesNext`, `LibraryRatingBadgeState`, `RemoteDownloadActionAvailability`, `LibraryItemActionContext`, `LibraryItemCards`, `LibraryDownloadSelection`, `LibraryCoverPreloadTargets`, `LibraryBookPageModel`, `LibraryReadingCardModel`, `LibraryScrollRestore`, `LibraryScrollPosition`, and `LibraryPerfLog`.

Compared the assigned declarations and required helpers in `LibraryWindowBadges`, `LibraryHeader`, `LibraryBookDescription`, `LibraryCoverImageRequests`, `LibraryCoverPalette`, `LibraryCoverPlaceholder`, `LibraryBookPageAbout`, `LibraryVisibleCoverPrefetcher`, `LibraryCover`, `LibraryTopBarControls`, and `LibrarySearchPanel`. From app, compared the source-neutral `BookDescriptionRepository`, `LibraryRefreshTopBarState` in `LibraryTopBar`, and both host rule sets against their original composables.

Checked every derived-state pass, both 24-entry access-order caches and their keys, quick/full and paged branches, source/ordered-scope selection, progress/rating/page/last-read rollups, download expansion, facets and browse-key encoding. The content-equality/count-hash replacement of identity keys is the accepted deviation. Source indexing reuses the existing CoreModel grouping and container builders; the distinct Kavita/Stump cover, remote-file and location fields remain intact.

Also checked related-row filtering/order/limits, local-day arithmetic, language mapping, description regexes/entities, chapter-title matching, placeholder hash/palette/word rules, palette bucket/cluster Float calculations and tie order, disk text/SHA-1 names, image sizes/decode policies, prefetch selection, window overlays, rating rounding, repository freshness/storage/fallback/cancellation, and the two host rule sets. Order-bearing string maps/sets use the existing literal-keyed ordered collections.

The temporary `Slice16ReviewScratchTest.swift` independently exercised these expected results from the Kotlin source:

- Kavita versus Stump container fields, member order and tracked download-ID order.
- Same-count progress/page changes invalidate caches; an identical repeat hits; quick output leaves download availability empty.
- Ordered scopes deduplicate in first-seen order; non-ASCII query and scope keys use the expected Base64url; filter values sort before encoding.
- Equal-population blue/green/red buckets choose blue then green, with blue winning the accent tie; a same-bucket mean truncates before Float conversion.
- Equal last-read timestamps choose the first issue; a zero-progress record is excluded from unstarted continuation; bulk result insertion order is retained.
- Uppercase Cyrillic generic chapter titles disappear, named chapters remain, and markup/entity/newline handling matches the Kotlin sequence.
- Prefetch handles unloaded/out-of-range slots, duplicate keys, local items, and all three scrolling directions.
- A description at 30 days minus 1 ms stays cached; at exactly 30 days it is fetched and stored with the new timestamp.
- Palette memory holds 256 entries, promotes reads, evicts the least recently used entry, and reloads an evicted disk entry without decoding.

All nine matched. Kotlin expectations were derived from the checked source; I did not execute Android/JVM tests or generate Kotlin fixtures.

## Changes and boundaries

The only lasting reviewer change is this report, `ios/reviews/feature-library-2.md`. Scratch tests were removed. Production code, existing tests, the coder's report, Android, signing, branches and commits were not changed.

Verified the tracked slice diff: `Package.swift` adds only `FeatureReaderPreferences`; the only changed part-1 source is the requested extension of `LibraryCoverImageRequests.swift`; the only lower-target source change is the appended five-line `kotlinStringHashCode` helper in CoreModel. No visibility changes or further lower-target edits are present.

## Commands and final output

All test runs used the prescribed script and `--disable-automatic-resolution`. No dependency fetch was allowed. No compiler warnings appeared in the three run logs.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryBrowsePreferencesStoreTest passed after 0.684 seconds.
✔ Test run with 266 tests in 44 suites passed after 0.684 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
# With the nine temporary reviewer scratch cases:
✔ Suite Slice16ReviewScratchTest passed after 0.235 seconds.
✔ Suite LibraryBrowsePreferencesStoreTest passed after 1.058 seconds.
✔ Test run with 275 tests in 45 suites passed after 1.059 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution
# After deleting the scratch file; relevant target summaries:
✔ Test run with 266 tests in 44 suites passed after 1.183 seconds.
✔ Test run with 154 tests in 51 suites passed after 5.812 seconds.
✘ Test run with 14 tests in 3 suites failed after 0.231 seconds with 1 issue.
# Final lines:
✔ Suite SourceContractsAddedTest passed after 0.010 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.010 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
Exit 1

git diff --check
(no output; exit 0)
```

Full suite: 1,557 registered, nine existing skips, 1,548 executed, 1,547 passed, one failed. CoreModel's 152 executable cases passed, including the added Java hash test; its two existing source-scanner skips remain. Logs: `/tmp/slice16-review-baseline.log`, `/tmp/slice16-review-scratch.log`, `/tmp/slice16-review-full.log`.

## Not checked and plan update

No simulator/device build, UI rendering, Compose lifecycle integration, real cover decoding/networking, or on-device performance measurement. Excluded composables, drawing/animation, screen controller and concrete-source repository wiring remain outside this slice. Part 1 and lower targets were not broadly re-reviewed; only the changed declarations and dependencies needed to understand this slice were inspected. No exhaustive locale/Unicode, malformed-cache, or concurrency stress audit was performed. The CoreCommon failure's persistence/environment cause remains unknown.

No new behavior deviation or product question needs resolution from this review. `../IOS_PORT_PLAN.md` should record: **slice 16 reviewed, no actionable findings, all 124 assigned Kotlin cases faithful; FeatureLibrary passes 266 tests; full offline gate still blocked by the unchanged CoreCommon startup-commit assertion, independently reproduced.** Keep Done and phone parity acceptance pending. The plan was not edited.
