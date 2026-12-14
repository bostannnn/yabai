# CoreDatabase Swift port

Implemented the Room v37 database shape as iOS migration `v1`, all 11 DAOs, all 25 entity/projection structs, both mapper files, filtered SQL, observation and the requested limit/offset paging subset. The whole Swift package passes: **356 tests**, including **61 CoreDatabase tests**. No compiler warnings in the final run. No dependency fetch, commit, branch, signing or Android changes were made.

## 1. Files created or changed

All implementation files are in `ios/YabaiKit/Sources/CoreDatabase/`:

- Schema/opening: `UnifiedReaderDatabase.swift` (23 tables, 24 explicit indices, 47 verbatim statements).
- Records: `Entities.swift`, `LibraryTagChoiceEntity.swift`, `ListPreferenceEntities.swift`, `ServerListEntities.swift`, `UserListEntities.swift`.
- DAOs: `DownloadQueueDao.swift`, `ImportedComicArchiveDao.swift`, `ItemDetailsDao.swift`, `JournalDao.swift`, `LibraryTagChoiceDao.swift`, `ListPreferenceDao.swift`, `ReaderSessionStateDao.swift`, `ReadingProgressDao.swift`, `RemoteCatalogDao.swift`, `ServerListDao.swift`, `UserListDao.swift`.
- Mappers: `JournalEntityMappers.swift`, `RemoteCatalogEntityMappers.swift`.
- Supporting implementation: `DatabaseQuery.swift`, `LibraryAlphabetBucket.swift`, `LibraryFilteredGridRootsQuery.swift`, `LibraryGridPagingSource.swift`, `JournalCacheMerge.swift`, `RemoteCatalogTransactions.swift`.

All tests are in `ios/YabaiKit/Tests/CoreDatabaseTests/`:

- `UserListDaoTest.swift`, `ServerListDaoTest.swift`, `ListPreferenceDaoTest.swift`, `JournalDaoTest.swift`, `RemoteCatalogGridRootsTest.swift`, `RemoteCatalogGridPagingTest.swift`, `RemoteCatalogEntityMappersTest.swift`.
- `SchemaParityTests.swift`, `SQLiteParityTests.swift`, `MapperAndOpenTests.swift`, `TestSupport.swift`.

Removed `Sources/CoreDatabase/CoreDatabase.swift` and `Tests/CoreDatabaseTests/PlaceholderTest.swift`. The existing `Fixtures/room-schema-37.json` was read, not modified. This report is `ios/reviews/core-database-swift.md`.

**CoreModel additions: none.** Reused its string identity, ordered collections, trimming/case conversion, author normalization, sort keys, grouping and facet derivation. Package.swift, Package.resolved and IOS_PORT_PLAN.md already had workspace changes at the start; this work did not edit them.

The larger record/query files retain their Kotlin file grouping for comparison. Records require explicit public initializers and UTF-16 equality/hashing. Complex transactional behavior is extracted from the large DAOs into the two supporting files above.

## 2. Kotlin files covered

Read every main Kotlin/Java source and every test in `core/database` before implementation.

| Kotlin source | Swift coverage |
|---|---|
| `UnifiedReaderDatabase.kt` | Current entity set and opener; own v1 migration from the exported v37 schema |
| `entity/Entities.kt` | Every table record and both non-table projections |
| `entity/LibraryTagChoiceEntity.kt` | Complete |
| `entity/ListPreferenceEntities.kt` | Complete |
| `entity/ServerListEntities.kt` | Complete |
| `entity/UserListEntities.kt` | Complete |
| `entity/JournalEntityMappers.kt` | All six mapper directions and enum fallbacks |
| `entity/RemoteCatalogEntityMappers.kt` | All mapper directions, projections, metadata normalization, sort keys, facets and members |
| `dao/DownloadQueueDao.kt` | All methods and affected-row counts |
| `dao/ImportedComicArchiveDao.java` | All methods, including the batch overload |
| `dao/ItemDetailsDao.kt` | All methods |
| `dao/JournalDao.kt` | All queries, writes and cache-merge branches |
| `dao/LibraryTagChoiceDao.kt` | All methods |
| `dao/ListPreferenceDao.kt` | All queries and transactional preference changes |
| `dao/ReaderSessionStateDao.java` | All methods |
| `dao/ReadingProgressDao.java` | All methods |
| `dao/RemoteCatalogDao.kt` | All queries, source replacement/delta, derived tables, cache, paging and observations |
| `dao/ServerListDao.kt` | All queries and transactional methods, including replaceKind |
| `dao/UserListDao.kt` | All queries and transactional methods |
| `dao/LibraryFilteredGridRootsQuery.kt` | Same SQL construction, dimension order and bound arguments |

Intentionally excluded: all `MIGRATION_x_y` definitions in UnifiedReaderDatabase.kt, `allMigrations`, all eight `UnifiedReaderDatabaseMigration29To30.kt` through `UnifiedReaderDatabaseMigration36To37.kt` files, Android Room wiring and `room_master_table`. iOS does not migrate Android databases. No application database directory is selected by the opener.

## 3. Tests

The Kotlin module has **86 tests** in the nine supplied test classes. **48/48 requested portable tests** are ported with the original display names, inputs and assertions:

| Class | Kotlin | Swift ported | Weakened / missing |
|---|---:|---:|---:|
| UserListDaoTest | 4 | 4 | 0 / 0 |
| ServerListDaoTest | 3 | 3 | 0 / 0 |
| ListPreferenceDaoTest | 2 | 2 | 0 / 0 |
| JournalDaoTest | 16 | 16 | 0 / 0 |
| RemoteCatalogGridRootsTest | 10 | 10 | 0 / 0 |
| RemoteCatalogGridPagingTest | 11 | 11 | 0 / 0 |
| RemoteCatalogEntityMappersTest | 2 | 2 | 0 / 0 |

Each test starts with a fresh migrated in-memory database. Robolectric, runBlocking, Room builders and main-thread allowances are replaced by Swift Testing and async database access. Flow.first() reads the first sequence element. The alphabet observation test checks the same three successive states; Swift directly consumes the iterator instead of forwarding it through a coroutine channel.

Excluded as requested: the entire `UnifiedReaderDatabaseMigrationTest` class (35 tests) and `UnifiedReaderDatabaseSchemaTest` (3). The former also contains a catalog replacement case; equivalent replacement and stronger rollback coverage are present in the new suite. Neither the Android suite nor a Kotlin fixture writer was run; no Android fixture-writer file was authorized. The supplied Room JSON is consumed directly by the schema parity test.

**13 added tests:**

1. Schema parity: all 47 statements in order; columns in order, declared affinity, nullability and defaults; primary keys in order; explicit index names, uniqueness, columns and direction via table_info/index_list/index_xinfo; no unexpected tables or indices; only migration `v1`.
2. Mixed-case title ordering under SQLite NOCASE, including its non-ASCII case distinction.
3. Empty IN lists and 1,805 bound IDs; catalog delta crosses the Kotlin 900-item chunks and removes derived roots/facets/members.
4. Boolean database storage is integer 0/1 and round-trips.
5. Paging refresh, two appends, last page and empty source: data, previous/next keys and items before/after.
6. Observation: initial value, equal results, writes outside WHERE/selected columns, unrelated tables and rollback.
7. Filtered page invalidation on all four declared observed tables.
8. Failed derived-root insert rolls back the complete catalog replacement.
9. Moving an item rebuilds both its old and new library.
10. File pool uses WAL; reopen preserves data and applies v1 only once.
11. Journal mapper round-trips through records and enum fallbacks.
12. Catalog mapper normalization, description projection/full description, optional metadata, Kotlin's narrower grid projection, badge projection and cached library round-trip.
13. Exact filtered query text and argument order across all eight content dimensions, including apostrophes and the AUTHOR/SERIES ordering quirk.

**Negative check actually run:** temporarily expected INTEGER instead of TEXT for `libraries.id` in the schema test. The test exited 1 with exactly one failure reporting actual `TEXT`, expected `INTEGER`. Removed the mutation, then ran the whole package successfully.

## 4. Room behavior reproduced by hand, deviations and questions

- **Conflicts:** all 28 REPLACE annotations use GRDB insert with `.replace`; the single IGNORE annotation (`insertListIfMissing`) uses `.ignore`. The original built-in-list test proves that IGNORE preserves saved fields; the setting test proves replacement. There are no default ABORT insert annotations, @Upsert, @Update or @Delete annotations in this module. The IGNORE method returns Unit in Kotlin, so no ignored-row-ID return is used or exposed here. Query UPDATE/DELETE methods return SQLite changesCount where Kotlin returns Int.
- **Transactions:** each multi-statement public operation uses one DatabaseWriter.write transaction. Internal synchronous DAO methods share that transaction rather than nesting async writes. The catalog fault-injection test proves rollback across items, libraries and derived tables. All journal cache tests exercise the merge within one transaction.
- **Paging:** count and LIMIT/OFFSET data are read in one snapshot. Refresh without a key starts at 0; append consumes the previous nextKey. Previous key is the page's starting offset unless zero/empty; next key is offset + returned count unless empty/end. Counts before/after match the tested Room behavior. The query retains its own ORDER BY. Raw filtered paging tracks grid roots, facets, members and progress even when a particular filter query does not read all four.
- **Paging deliberately left out:** Room Pager/PagingData, prepend loads, anchor-based refresh keys, jumping, automatic invalidation/replacement of a paging source, placeholder UI, load-state adapters and remote mediators. `load(key:loadSize:)` implements the requested initial refresh and append/offset subset. Callers collect `invalidations()` before loading: its first element establishes observation, later elements mark the window stale. The sequence does not reload pages itself.
- **Observation timing:** GRDB ValueObservation with explicit whole-table regions and `requiresWriteAccess = true`; AsyncValueObservation delivers the current value first and then committed writes, with an unbounded buffer and no duplicate-removal reducer. Iteration owns observation lifetime/cancellation. Tests distinguish unrelated/rolled-back writes from matching committed writes and verify equal-value notifications.
- **Lists/sets:** transaction logic uses CoreModel's ordered UTF-16 collections, not Swift String-keyed sets. Boolean columns use integer persistence; Kotlin Long is Int64. Position increments use Int32 wrapping where Kotlin Int overflow can matter.
- **Schema:** iOS has one own migration, `v1`, whose 47 statements equal the v37 JSON. DatabasePool supplies WAL; tests use DatabaseQueue. Both are explicitly migrated by the opener.

No intended domain behavior changes. Kotlin quirks retained:

1. Filtered AUTHOR and SERIES queries order by title, even though the unfiltered paging methods use their precomputed author/series keys.
2. Grid records omit publishedYear, book moods and comic locations; converting a grid record back to a model therefore loses these fields, just as Android does.
3. Catalog invalid source strings default to KAVITA in mappers; journal invalid source strings default to LOCAL.
4. The journal merge can reuse cached review fields when the clean-cache lookup was enabled by rating-only preservation, even if review preservation itself was not requested; the branch follows Kotlin exactly.

**SQL exceptions:** none among the **121 @Query annotations**. An independent source-text comparison confirmed all 121 are byte-identical after evaluating Kotlin literal concatenations and READABLE_ITEM_LIBRARY_SELECT. Collection bindings necessarily replace `:list` with one named placeholder per element; empty lists yield SQLite's empty IN list. The paging adapter wraps the unchanged query in COUNT and LIMIT/OFFSET selects. The raw filtered builder interpolates only constant dimension names and placeholder lists, just like Kotlin.

Validation was on macOS system SQLite, not on an iPhone or Android runtime. No independent reviewer has reviewed this port yet.

## 5. Commands and final output

- Read-only inventory/source reads with find, cat, sed and grep (`rg` was unavailable).
- Scoped Python transformations for mechanical record/query/test transcription; the temporary test-conversion script was removed.
- Source audit: `Final SQL audit: 121 of 121 byte-identical`; all 48 original test display names matched.
- `xcrun swift-format format --in-place --recursive YabaiKit/Sources/CoreDatabase YabaiKit/Tests/CoreDatabaseTests` — exit 0.
- `scripts/kit-test.sh --disable-automatic-resolution --filter CoreDatabase` — first complete run: `✔ Test run with 57 tests in 9 suites passed after 0.375 seconds.` Four final mapper/open/query checks were added before the full run.
- `scripts/kit-test.sh --disable-automatic-resolution --filter SchemaParityTests` with the deliberate wrong expectation — exit 1, `✘ Test run with 1 test in 1 suite failed after 0.014 seconds with 1 issue.` Mutation removed.
- **Final:** `scripts/kit-test.sh --disable-automatic-resolution` — exit 0; automatic dependency resolution disabled, no fetch attempted. Final log `/tmp/core-database-full.log`, no warnings.

Whole-package suite totals:

```text
Build complete! (5,62 secs)
✔ Test run with 5 tests in 1 suite passed after 0.013 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.347 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.030 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.910 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.403 seconds.
```

Last lines:

```text
✔ Test "file opener uses WAL and migrates once across reopen" passed after 0.056 seconds.
✔ Suite MapperAndOpenTests passed after 0.056 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.385 seconds.
✔ Suite SQLiteParityTests passed after 0.403 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.403 seconds.
```

`git diff --check` — exit 0, no output. Production source scan found no try!, force unwrap, fatalError, precondition or unchecked Sendable.

## 6. Suggested IOS_PORT_PLAN.md update (reviewer applies)

Slice 4 / lane B: CoreDatabase implemented using the already-approved GRDB 7.12.1. iOS v1 matches Room v37: 23 tables and 24 explicit indices. All 11 DAOs, records, mappers, filtered SQL, transactional catalog/journal operations, observations and the specified paging subset are ported. All 48 requested Kotlin tests are preserved; 13 additional tests cover schema and platform semantics. Whole package: 356 passing tests, no warnings. Schema negative check confirmed. No CoreModel changes or dependency changes. Ready for the independent review; device verification remains later. Link this report and record the eventual review outcome before treating slice 4 as reviewed. Application database location remains app wiring work. Lane B's next planned slice remains 10.
