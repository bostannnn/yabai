# Slice 23, lane A: catalog repositories

Implemented in `DataRepository`. The final offline all-target run passed: **716 reported tests in 128 suites**, with no compiler warnings. `FixRoundOneRenderTest.coverShadingIsNeutralAndThemeIndependent` passed too. No commits, dependency changes, signing changes, or edits outside the requested source/test directories and this report.

## 1. Files created or changed

Created:

- `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift`: `DatabaseRemoteCatalogRepository`, `CompositeCatalogRepository`, seven of the source contracts, collection/combination adapters, and private repository helpers.
- `YabaiKit/Sources/DataRepository/RemoteCatalogPaging.swift`: `LibraryGridPager`, explicit config, factory, mapped page/source, and paging constants.
- `YabaiKit/Sources/DataRepository/RemoteCatalogStore.swift`: the `Sendable` DAO protocol and `RemoteCatalogDao` conformance.
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift`: all ten Kotlin test ports, the protocol fake, and shared test helpers.
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift`: twenty additional test declarations, including parameterized sort and cancellation cases.
- `reviews/data-repository-catalog-swift.md`: this report.

Changed:

- `YabaiKit/Sources/DataRepository/LibraryRepository.swift`: exposed the existing `RepositoryStateFlow` as a read-only public `AsyncSequence` with synchronous `value`; added an internal atomic update operation. Its initializer and mutation API remain internal. Existing replay, conflation, and equality deduplication are retained.

The Kotlin production file is split into **three** new Swift files. `Package.swift` and `CoreDatabase` are unchanged.

## 2. Kotlin files covered

- `app/src/main/java/com/example/unifiedreader/RemoteCatalogRepositories.kt`: all declarations and branches, including the private helpers/constants. The source has **eight** interfaces, all ported; “nine” in the brief is a counting discrepancy.
- `app/src/test/java/com/example/unifiedreader/RemoteCatalogRepositoriesTest.kt`: all ten tests, retaining their descriptive names, inputs and assertions, with the authorized real-DAO adaptations below.

`RoomRemoteCatalogRepository` is named `DatabaseRemoteCatalogRepository`, with a comment naming the Kotlin class. No Hilt wiring or IO dispatcher is ported. No source functionality was left out beyond the prescribed Android mechanism substitutions.

## 3. Tests

**Kotlin: 10 tests; Swift ports: 10; skipped: 0; weakened: 0.**

Six ports use `FakeRemoteCatalogDao`, a fake of `RemoteCatalogStore`. Four use `RemoteCatalogDao` over `UnifiedReaderDatabaseFactory.inMemory()` because their Kotlin fake inherits transactional behavior:

| Kotlin test | Swift adaptation |
| --- | --- |
| persists cached remote libraries by source and account | Real `replaceCachedLibraries` transaction and repository readback. |
| applies source catalog delta | Real delta transaction; unchanged/new items, untouched other source, and sync group assertions retained. |
| getSeriesMemberItems resolves a series from a container or an issue | Real replacement and root-member derivation; both container and issue resolve the same two IDs; standalone stays empty. |
| chunks large source catalog delta deletes | Actually inserts and deletes all 1,200 items and groups, verifies retained same-source and other-source rows, and uses GRDB statement tracing to assert **[900, 300]** for both delete operations. |

`CoreDatabaseTests.SQLiteParityTests.manyBindings` already tests deletion across the 900-item boundary using 1,805 items, but does **not** pin the exact statement sizes or sync-group chunks. The ported repository test now pins both exact batch sizes without modifying that target.

**Added: 20 test declarations / 40 parameterized invocations.** Coverage:

- Every sort: config, empty-filter ordering, filtered ordering, domain field mapping, page sizes/keys/counts, invalid offset, and the forwarding default-filter overload through a protocol existential.
- Source invalidation and a fresh source from the factory after replacement.
- Every alphabet sort: initial nonempty rail, another emission after a write; non-rail sorts emit one empty list and finish.
- Every sort's ordered root IDs, zero/short/oversized limits, and Kotlin's title-order fallback.
- Backfill of an empty grid, no-op when populated, and a real SQLite trigger failure that rolls back and does not escape. Logger category/message routing was inspected in code; the test does not intercept Apple's unified log store.
- More than 900 root IDs, overlapping members across chunks, first-occurrence deduplication, source isolation, and empty input.
- 1,201 requested item IDs: per-chunk DAO order and chunk concatenation, including a duplicate across chunks.
- Live DAO observation of a write, cancellation and joining of both collectors, and no updates after observation stops.
- Real replace/read round trip, full versus 512-character descriptions, sync-group mapping, shelves input, and account/source/address cache isolation.
- Concurrent hydration executes reads once; both read failures still set hydrated; cancellation rethrows and still sets hydrated.
- Cold-seed no-ops for LOCAL, empty IDs, already-populated source, and hydrated catalog; a late bounded seed cannot shrink a source populated during its read.
- Startup seeding replaces only its source and retains the other sources' relative order.
- Kavita and Stump containers and issues; Grimmory/Local items; an empty series-member lookup.
- Cancellation during both seed methods before publication, including an I/O hook that returns normally despite task cancellation.
- Failure of either observation collector leaves the other running.
- Composite synchronous/observed sample-first order, delayed first-emission gating, subsequent emissions from each side, and repeated equal upstream emissions.

No Android/JVM test execution or new Kotlin-produced JSON fixture corpus is claimed. The brief supplied no Kotlin fixture runner; parity evidence here is the ten supplied test ports, real SQL tests, and additional Swift concurrency tests.

## 4. Mapping decisions, deviations, and Questions

### Prescribed platform mappings

- `observeCatalog()` uses two child tasks in the caller's lifetime. Initialization does no work. Cancellation returns normally; each collector logs its own non-cancellation error without cancelling the other.
- The store exposes exactly the DAO operations used here. Read/write/paging signatures match the concrete DAO. Observation return types are associated `AsyncSequence & Sendable` types with constrained elements: the actual DAO retains `AsyncValueObservation`, while the fake returns `ModelFlow`. This avoids touching `CoreDatabase` or creating a second database to drive fake observations.
- `RepositoryStateFlow` supplies synchronous hydration state and read-only public updates. Internal atomic updates prevent a suspended cold seed from replacing a newly populated source. `AsyncMutex` serializes hydration across suspension; `defer` preserves Kotlin's `finally`.
- Seed/backfill failure catches rethrow `CancellationError` and check `Task.checkCancellation()` before logging. Successful seed reads also check cancellation before publishing. Logging uses `os.Logger`, subsystem `yabai`, category `RemoteCatalogRepo`.
- The existing `RemoteCatalogWriter` protocol returns an optional `StoredRemoteCatalog`; this implementation conforms to that signature and always returns a value on success, matching Kotlin's non-null result.
- Alphabet mapping and combine create work only on subscription. Stream termination cancels the subscription task; combine uses structured child collectors, propagates errors, and cancels its sibling on failure. No detached tasks are used.
- Page mapping retains the DAO's keys/counts and invalidation stream. The later screen driver must register the initial invalidation generation, then request a new source after each subsequent invalidation. Placeholder handling, eviction, prefetch, and jumps are not implemented here.

Paging 3 constructor defaults relied on from the specified API contract (not a newly fetched AndroidX source): `prefetchDistance = pageSize`, `initialLoadSize = pageSize * 3`, `maxSize = MAX_SIZE_UNBOUNDED`, and `jumpThreshold = COUNT_UNDEFINED`. The latter two map to `nil`. Rail sorts explicitly use **60, 60, true, 180, 360, 180**; all other sorts use **60, 60, false, 180, nil, nil**. `enablePlaceholders` is explicit in both Kotlin branches, so its implicit default is not relied on.

### Questions — Kotlin behavior preserved

1. `orderedGridRootIds` uses title order for AUTHOR and SERIES, although unfiltered paging uses author/series columns. It also calls the DAO's raw-title query, while TITLE paging uses `sortTitleKey` before title. Should a later Android change align capture order with paging? This port deliberately retains the current branches; the added sort tests pin them.
2. Nonempty filters route through `buildFilteredGridRootsQuery`, whose AUTHOR/SERIES ordering is title order, not the corresponding unfiltered sort column. Preserved and tested.
3. `seedItemsByIds(orderedItemIds:)` does not reconstruct the requested order. `getItemsByIds` concatenates DAO results in 900-ID chunk order, with no global sort or deduplication. Repeated IDs in different chunks can appear twice. Preserved and tested.
4. Cold-start seeding and series-member lookup each send one whole ID list to the DAO, unlike the chunked general lookup. No extra chunking was added to these branches.
5. A failed or cancelled hydration attempt marks the catalog hydrated and later calls do not retry. Preserved as explicitly requested.

No iOS-only API was introduced. macOS Swift 6 strict-concurrency compilation passed; no simulator build was attempted.

## 5. Commands and final output

Required read-only inspections covered `AGENTS.md`, the plan's “The app split”, architecture rules, the complete Kotlin implementation/test, and the named Swift DAO/mapping/repository files. `rg` was unavailable, so scoped `grep`/`sed` reads were used. `git status --short` initially showed a clean worktree.

Focused tests:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter RemoteCatalogRepositories
✔ Suite RemoteCatalogRepositoriesAddedTests passed after 0.131 seconds.
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.146 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.146 seconds.
✔ Test run with 30 tests in 2 suites passed after 0.146 seconds.
```

During implementation, two compilation attempts exposed existential sequence type-erasure issues; private generic collection helpers resolved them. One added test initially assumed an SQL row order without an ORDER BY; it was corrected to assert the DAO order and first-occurrence behavior. All were resolved before the final run.

Formatting: `xcrun swift-format format --in-place` on the six changed/new Swift files (exit 0).

Final required command, exit **0**, no dependency fetching:

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Test "paging refresh and append report Room offsets and counts" passed after 0.052 seconds.
✔ Test "a failed derived-table write rolls back the entire source replacement" passed after 0.053 seconds.
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.046 seconds.
✔ Suite SchemaParityTests passed after 0.058 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.379 seconds.
✔ Suite SQLiteParityTests passed after 0.379 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.380 seconds.
```

The script reports each test target separately: **70 + 33 + 163 + 100 + 99 + 41 + 149 + 61 = 716 tests**, all passing. The 163-test run includes `DataRepositoryTests`. Full output is in `/tmp/yabai-catalog-all-tests.log`.

Known UI test:

```text
✔ Test coverShadingIsNeutralAndThemeIndependent() passed after 0.006 seconds.
```

`git diff --check`: exit 0, no output. Compiler-log checks found no `warning:`, `error:`, or failed-test markers. No other test failed in the final run.

## 6. Suggested IOS_PORT_PLAN.md update

Mark lane A, line 23 as **implemented, awaiting review**: catalog repositories from `RemoteCatalogRepositories.kt` now live in `DataRepository`; all eight contracts, DAO protocol/conformance, explicit paging factory/config, startup/cold hydration, bounded lookup, cache store, and composite flows are present. All 10 Kotlin tests are ported, 20 additional tests are added, and all 716 reported tests pass offline without warnings. Link this report.

Record the integration obligations: the app scope runs `observeCatalog()`; line 54 implements the paging window driver and source recreation after invalidation. Preserve the Kotlin ordering questions above for a separate Android/product decision. The plan itself was not edited.
