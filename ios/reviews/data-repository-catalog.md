# Slice 23 review: DataRepository catalog repositories

## Findings

**No P1, P2, or P3 findings demonstrated.** The slice passes this review within the scope and limits below. No production or permanent test changes were made by the reviewer.

Reviewed the complete `RemoteCatalogRepositories.kt`, its complete Kotlin test file, and all slice changes shown by `git status` / `git diff`:

- `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift`
- `YabaiKit/Sources/DataRepository/RemoteCatalogPaging.swift`
- `YabaiKit/Sources/DataRepository/RemoteCatalogStore.swift`
- The changes to `YabaiKit/Sources/DataRepository/LibraryRepository.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift`

Read `AGENTS.md`, the plan's “The app split”, architecture rules, the coder's report, the Swift DAO/transactions/paging/mappers and supporting contracts, and the Kotlin DAO's inherited transaction methods. Existing CoreDatabase and earlier DataRepository implementations were treated as dependencies, not reopened for review.

## Kotlin test accounting

**10 Kotlin tests; 10 faithfully ported with the prescribed platform adaptations; 0 weakened; 0 missing; 0 skipped.** Names, input values, and assertions were compared individually. All ten ports ran successfully.

| Kotlin test | Kotlin test line | Swift test line | Assessment |
| --- | ---: | ---: | --- |
| Hydrates cached libraries and items on demand | 42 | 12 | Same library/book fields and observed titles; also checks no initialization reads. |
| Startup seed reads selected source without hydrating | 117 | 41 | Same three-source setup, title sets, hydration flag, source-call list and zero full-item reads. Explicit observer startup replaces Kotlin initialization. |
| Cold seed loads requested IDs | 181 | 69 | Same four items, reversed subset, result set, exact requested-ID call and hydration flag. |
| Hydrated after initial item seed failure | 226 | 86 | Same failing item read and observed true hydration state. |
| Persists cached libraries by source/account | 251 | 95 | Same account, address, library and returned title; real DAO transaction. |
| Applies source catalog delta | 287 | 112 | Same unchanged/removed/inserted and other-source items, library inputs and sync-group assertion; real DAO transaction. |
| Bounded item lookup | 362 | 146 | Same existing/missing IDs, result set and empty input. |
| Series members from container or issue | 382 | 161 | Same two issues, container/group key, issue and standalone book; same membership assertions; real DAO derives the members. |
| Chunks large delta deletes | 437 | 191 | Same 1,200 item/group removal IDs and exact `[900, 300]` assertions, measured through SQL tracing. Also inserts the rows and checks retained same-source/other-source records. |
| Stored source catalog returns full rows | 463 | 242 | Same 2,000-character description, source filtering, whole-row equality and description assertion. |

Line columns refer to `../app/src/test/java/com/example/unifiedreader/RemoteCatalogRepositoriesTest.kt` and `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift` respectively.

The four real-DAO adaptations retain the Kotlin checks that depend on inherited `replaceCachedLibraries`, `applySourceCatalogDelta`, or `replaceSourceCatalog` behavior. `CoreDatabaseTests/SQLiteParityTests.swift:25` already tests deletion of 1,805 items across the chunk boundary, but does not assert exact batch sizes or sync-group batches. The ported repository test supplies both exact assertions.

The additional file has **20 test declarations / 40 parameterized cases**. Its tests ran, including paging/config, invalidation, alphabet updates, bounded lookup/deduplication, real observation, cold-start guards, hydration concurrency, collector failure isolation, and composite combination.

## Parity checks and execution evidence

**Read and exercised:** DAO routing and source isolation for every `LibrarySortMode`, with empty and nonempty filters, across LOCAL, KAVITA, GRIMMORY and STUMP. A temporary forwarding store recorded the selected DAO method while a real in-memory DAO held distinct rows for all four sources. All 28 source/sort combinations passed, including page keys/counts, filtered results, ordered-ID limits and a fresh factory call for each requested source.

**Read and exercised:** source replacement preserves other sources' relative order and appends the replacement; LOCAL seeding is a no-op; cold seeding does not shrink a populated source, including a source populated during the bounded read. Series-container and issue branches use the existing Kavita/Stump helpers; Grimmory/LOCAL and empty member lists return empty. General ID reads concatenate 900-ID chunks in DAO order; member reads deduplicate by literal ID with the first occurrence winning. Writes and cache methods forward their full argument lists to the DAO.

**Read and exercised:** hydration serializes concurrent callers, reads once, and sets hydrated in `defer` after failure/cancellation once inside the mutex. Temporary probes exercised all seven recovery sites: each hydration read, each startup-seed read, each cold-seed read, and backfill. Each was tested with a direct `CancellationError` and with a cancelled task whose DAO threw an unrelated error: **14 cases passed**, with no failed-read rows published and no subsequent DAO call. Existing tests also cover cancellation when a read returns normally.

**Read and exercised:** `observeCatalog` uses child tasks owned by its caller, performs no initialization work, retains the other collector after either collector fails, and stops on cancellation. Composite combination waits for both first values, emits sample followed by remote on either update, and retains the other side's latest value. Two further temporary probes verified upstream termination after consumer cancellation and after consuming one result and leaving the subscription.

**Read and exercised:** paging maps rows through `LibraryGridRootEntity.toDomain()` and preserves DAO keys/counts. Config is `(pageSize, prefetchDistance, placeholders, initialLoadSize, maxSize, jumpThreshold)` = `(60, 60, true, 180, 360, 180)` for TITLE/AUTHOR/SERIES and `(60, 60, false, 180, nil, nil)` otherwise. The Paging 3 defaults used are those explicitly supplied in the brief: prefetch = page size, initial load = three pages, unbounded max size, undefined jump threshold. AndroidX itself was not downloaded or executed. Source recreation is exposed through `makeSource`; the later screen driver owns invalidation handling and windowing, as prescribed.

**Read/static check:** no new force unwrap, `try!`, `fatalError`, precondition, `@unchecked Sendable`, detached task, or dependency on a higher target was found. The chunk subscript is bounded by the stride and input count. The public paging overload forwards to its requirement. Swift 6 compilation produced no warnings. The observed change list is confined to the authorized source/test folders and reports.

## Limits and questions

- No Android SDK run or Kotlin-produced fixtures were available. Kotlin results are established by source/test comparison; Swift behavior was run on macOS.
- Did not rerun the full package, UI suite, simulator build, or the previously reviewed CoreDatabase suite. The coder's all-target and known UI-test result was not independently reproduced.
- Did not capture the unified log store. Logger category, messages and recovery branches were inspected; thrown-error behavior was executed.
- No exhaustive concurrency interleaving/model checking, performance profiling, or exotic Unicode/date probing was performed.
- No new deviation or question identified. Kotlin's title fallback for ordered AUTHOR/SERIES IDs, filtered-query sort behavior, per-chunk DAO order, and hydration's no-retry behavior remain preserved. The prescribed Swift observer/paging substitutions are not defects.

## Commands and final output

Ran the required command offline for the baseline, scratch tests, and once more after deleting the scratch file:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
```

All runs exited **0** without dependency fetching or compiler warnings. Baseline: 163 tests / 25 suites. Final scratch run: 167 tests / 27 suites, including **4 temporary test declarations / 44 cases**. Scratch file `YabaiKit/Tests/DataRepositoryTests/Slice23ReviewScratchTests.swift` was deleted.

Final run, after scratch removal (`/tmp/yabai-slice23-review-final.log`):

```text
✔ Test memberItemsDeduplicateAcrossChunksInFirstOccurrenceOrder() passed after 0.066 seconds.
✔ Test itemIdReadsPreserveChunkAndDaoOrderAbove900() passed after 0.166 seconds.
✔ Suite RemoteCatalogRepositoriesAddedTests passed after 0.167 seconds.
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.193 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.195 seconds.
✔ Test run with 163 tests in 25 suites passed after 0.196 seconds.
```

Also used scoped file reads/searches, `git status --short`, `git diff`, and `git diff --check` (exit 0, no output). `rg` was unavailable; scoped grep/Python were used instead. No commit, branch, dependency or signing changes.

## Files changed and plan handoff

The only retained reviewer change is **`reviews/data-repository-catalog.md`**. Both named Kotlin files were covered completely; none was omitted. The Kotlin DAO was read for transaction context.

Suggested `../IOS_PORT_PLAN.md` update: mark slice 23 **reviewed, no demonstrated findings**, link this review, and record 10/10 faithful Kotlin test ports and the passing offline 163-test DataRepository run. Retain the integration obligations: application scope starts `observeCatalog`; the later library screen driver handles paging windows and recreates sources after invalidation. The plan was not edited.
