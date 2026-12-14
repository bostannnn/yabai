# Slice 17 review — FeatureLibraryCovers and FeatureLibraryShelves

2026-12-10. **Two findings: one P2 and one P3; no P1.** Both reproduced in temporary Swift tests. The original focused suite passes all 72 tests after the scratch tests were removed. Production code and permanent tests were not changed.

## Findings

### P2 — Recently finished timestamps lose their past direction below one minute outside English

- Kotlin: [`LibraryShelvesText.kt:35–42`](../../feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/LibraryShelvesText.kt#L35).
- Swift: [`LibraryShelvesText.swift:39–42,68–79`](../YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesText.swift#L39).
- Input: locale `ru_RU`, `nowEpochMillis = 1_800_000_000_000`, a finished book with `lastReadAtEpochMillis = now - 30_000`. Also reproduced with elapsed time 0 and 59,999 ms.
- Kotlin result: `0 мин. назад` (past).
- Swift result: `+0 мин` (future).

The integer minute component loses its sign at zero. The explicit correction at line 70 is restricted to English, so another locale receives Foundation's future-zero formatting. A book just finished is therefore shown with the wrong temporal direction. Preserve Android's independent past/future decision for every locale, including zero; changing the abbreviation style alone does not address the lost direction.

**Verification: ran** `Slice17ReviewScratch.recentRussianFinishRetainsPastDirection`. All three expectations failed with actual `+0 мин`. The scratch file was deleted. Android was not executed: the expected direction was traced through the Kotlin call into [Android's formatter](https://android.googlesource.com/platform/prebuilts/fullsdk/sources/+/refs/heads/main/android-35/android/text/format/RelativeDateTimeFormatter.java), which retains `LAST` when `now >= time`, and the [Russian CLDR minute-short patterns](https://raw.githubusercontent.com/unicode-org/cldr/release-44/common/main/ru.xml).

### P3 — Relative-time units use the narrow form instead of Android's short form

- Kotlin: [`LibraryShelvesText.kt:37–41`](../../feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/LibraryShelvesText.kt#L37).
- Swift: [`LibraryShelvesText.swift:34–36`](../YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesText.swift#L34).
- Input: locale `ru_RU`, `nowEpochMillis = 1_800_000_000_000`, `lastReadAtEpochMillis = now - 90_000`.
- Kotlin result: `1 мин. назад`.
- Swift result: `-1 мин`.

`FORMAT_ABBREV_RELATIVE` selects Android ICU's `SHORT` style. Foundation's `.abbreviated` selects a different output here. This affects ordinary nonzero durations, independently of P2; it is not merely variation between OS language-data versions. Use the corresponding short style while retaining the existing time thresholds and named-day rules.

**Verification: ran** `Slice17ReviewScratch.russianMinutesUseAndroidShortStyle`. The production call failed against `1 мин. назад`, returning `-1 мин`. A control assertion using the same Foundation formatter with `.short`, numeric mode and beginning-of-sentence context passed with `1 мин. назад`. Expected Android text was source-checked using the two primary references above, not executed on Android. The scratch file was deleted.

## Test parity

Compared every Kotlin unit-test body and its Swift counterpart, including inputs, helper construction and assertions. A name scan also confirmed that every Kotlin test has the exact Swift Testing display name.

| Kotlin test file | Kotlin cases | Faithful under agreed mappings | Weakened | Missing | Permanent additions |
|---|---:|---:|---:|---:|---:|
| LibraryCoverThumbnailGeneratorTest | 4 | 4 | 0 | 0 | 4 |
| PersistentRemoteCoverStoreTest | 4 | 4 | 0 | 0 | 6 |
| RemoteCoverCacheResolverTest | 3 | 3 | 0 | 0 | 3 |
| VisibleLibraryCoverRegistryTest | 6 | 6 | 0 | 0 | 2 |
| LibraryShelvesStateComputerTest | 10 | 10 | 0 | 0 | 0 |
| LibraryShelfBrowserTabsTest | 4 | 4 | 0 | 0 | 0 |
| LibraryShelfItemsBrowserEntriesTest | 8 | 8 | 0 | 0 | 0 |
| LibraryShelfTabCountsTest | 2 | 2 | 0 | 0 | 0 |
| LibraryShelvesPreviewCoverPrefetcherTest | 4 | 4 | 0 | 0 | 0 |
| LibraryShelvesTextTest | 2 | 2 | 0 | 0 | 1 |
| LibraryShelvesAddedTest (Swift-only) | 0 | 0 | 0 | 0 | 9 |
| **Total** | **47** | **47** | **0** | **0** | **25** |

The two identity-cache assertions are adapted to the agreed content-cache mapping: value equality/inequality plus hit-counter assertions. The clear-waits test observes an actual queued AsyncMutex waiter instead of relying on a timeout; it still checks that clear cannot complete while the directory lock is held. Neither adaptation weakens the relevant contract.

The Robolectric ports exercise the real filesystem and ImageIO: they encode source images, invoke the production generator/resolver, decode output dimensions, and check files and migration bytes. Additional tests also inspect blue pixels and EXIF metadata. No mock thumbnail generator substitutes for ImageIO.

`LibraryShelvesZoneActionsTest` and `LibraryShelvesTopSlotTest` contain five instrumentation tests each. All ten remain deliberately deferred to line 54, as requested; they are not missing unit tests.

## Coverage and additional checks

Reviewed all six Kotlin cover files against their same-named Swift files:

- `PersistentRemoteCoverStore`, `RemoteCoverCacheResolver`, `LibraryCoverThumbnailGenerator`.
- `VisibleLibraryCoverRegistry`, `LibraryCoverVariant`, `RemoteCoverStorageDirectories`.

Reviewed the in-scope declarations in eleven Kotlin shelves files against their Swift counterparts:

- `LibraryShelvesState`, `LibraryShelvesStateComputer`, `LibraryShelvesText`, `LibraryShelfBrowserEntries`.
- `LibraryShelfItemsSheet`, `LibraryShelfBrowserOptions`, `LibraryShelvesSections`.
- `LibraryShelfBrowserCoverPrefetcher`, `LibraryShelvesPreviewCoverPrefetcher`, `LibraryShelvesPerfLog`, `LibraryShelvesPlaceholders`.

The remaining shelves files (`LibraryShelfBrowserTopBar`, `LibraryShelvesCards`, `LibraryShelvesTopSlot`, `LibraryShelvesZone`) contain the deferred Compose/drawing declarations. Their screen behavior, and the drawing/effect portions of the mixed files above, were not reviewed as implemented functionality. `ShelfCoverLayout` is drawing-only and explicitly outside this slice.

No additional discrepancy found in the inspected lookup/index/record/migration/clear/prefix-deletion paths, thumbnail early returns and fit arithmetic, registry promotion/key rules, shelf membership/order/grouping, browser search/sort/tabs, saved triples, or prefetch target selection. State Mutex regions are synchronous; the per-directory AsyncMutex spans the same serialized operations as Kotlin. The cached-original and legacy-base thumbnail paths remain outside that lock, as in Kotlin.

Eight temporary tests were run in the two target test directories: the two failing tests above and six passing checks:

1. Index priority over a disk candidate; unwarmed fallback; warmed misses; explicit record; clear retaining warmed-empty indexes.
2. The intentional resolver asymmetry: `cachedCover` prefers the same-name legacy cover, while `resolveCoverFile` can select an old base name before same-name migration.
3. Cancellation thrown by the original downloader propagates.
4. An already-cancelled thumbnail operation throws; an invalid destination parent produces a write error and preserves the existing file.
5. A relative interval below seven elapsed days spanning seven calendar dates remains `7 days ago`.
6. Title, cover URLs, page count, series identity, added time, comic metadata, book metadata and progress/chapter changes invalidate the shelf cache and return updated values.

All eight temporary tests were removed. No permanent tests were added by this review.

## Commands and results

Baseline, scratch runs, and final clean run all used the required command, with cached dependencies only:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter 'FeatureLibraryCoversTests|FeatureLibraryShelvesTests'
```

The last scratch run exited 1, with exactly the two reproduced finding tests failing (four assertions):

```text
✘ Test run with 44 tests in 9 suites failed after 0.006 seconds with 4 issues.
✔ Test run with 36 tests in 7 suites passed after 0.113 seconds.
Note: Some test targets reported failures:
  - FeatureLibraryShelvesTests (Swift Testing)
```

After deleting scratch tests, the final command exited 0:

```text
✔ Test run with 40 tests in 8 suites passed after 0.004 seconds.
✔ Test "Added: small source keeps its size and sampled large source fits its proportions" passed after 0.107 seconds.
✔ Suite LibraryCoverThumbnailGeneratorTest passed after 0.108 seconds.
✔ Test run with 32 tests in 6 suites passed after 0.108 seconds.
```

Logs: `/tmp/slice17-review-baseline.log`, `/tmp/slice17-review-scratch.log`, `/tmp/slice17-review-final.log`. Read-only comparison used `cat`, `sed`, `grep`, `find`, Python name enumeration, `git diff` and `git status`; `rg` was unavailable. No dependency fetch, branch, commit, signing or Android modification was performed.

## Limits, files changed, and plan handoff

- **Only retained review change:** `ios/reviews/feature-library-covers-shelves.md`. The coder's existing Package.swift edit, source/test directories and report were left unchanged.
- Did not run Kotlin/Robolectric or generate cross-platform JSON fixtures. Kotlin test parity was checked by comparing the original cases; the relative-time oracle additionally uses Android/CLDR source. No claim of executed Android parity.
- Did not run the full package suite, a simulator/device build, rendered screens, all locales, performance benchmarks, or an exhaustive cancellation/race matrix. Cancellation during an arbitrary synchronous decode/copy was not deterministically injected. No iOS-only API was introduced or exercised by this review.
- The stipulated URL, ImageIO, Observable, AsyncMutex, content-LRU, saver and deferred-Compose mappings are not findings. No additional behavior change is proposed beyond correcting the two relative-time differences.
- `../IOS_PORT_PLAN.md` should say: **slice 17 reviewed; 47 faithful Kotlin unit cases plus 25 additions pass the focused offline suite; one P2 and one P3 relative-time finding remain to fix or explicitly accept.** Keep line 54's screens/effects and ten instrumentation cases pending. Do not mark localized parity complete or claim full-suite/device verification from this review. The plan was not edited.
