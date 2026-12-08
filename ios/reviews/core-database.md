# CoreDatabase independent review

Reviewed 2026-12-08 against `../core/database/src/main` and `src/test`, the uncommitted Swift slice, and `YabaiKit/Tests/CoreDatabaseTests/Fixtures/room-schema-37.json`.

## Findings

**No demonstrated parity defects found in the requested scope.** No production changes are requested by this review. This conclusion includes source comparison and independent scratch tests; it does not claim that Room ran on this Mac.

### DAO and SQL coverage

All **169 DAO methods** are present, including Java overloads, protected query methods, the filtered raw query, and transactional methods: 121 `@Query`, 29 `@Insert`, one `@RawQuery`, and 18 `@Transaction` methods.

An independent Python extractor evaluated Kotlin string literals, concatenations, and `READABLE_ITEM_LIBRARY_SELECT`, then compared each query with the corresponding Swift method's decoded string. **121/121 are byte-identical; there are no SQL exceptions to list.** Whitespace was preserved, not normalized away.

| DAO | Annotated queries | Result |
|---|---:|---|
| DownloadQueueDao | 7 | Identical |
| ImportedComicArchiveDao (Java) | 4 | Identical |
| ItemDetailsDao | 2 | Identical |
| JournalDao | 29 | Identical |
| LibraryTagChoiceDao | 1 | Identical |
| ListPreferenceDao | 3 | Identical |
| ReaderSessionStateDao (Java) | 5 | Identical |
| ReadingProgressDao (Java) | 5 | Identical |
| RemoteCatalogDao | 42 | Identical |
| ServerListDao | 13 | Identical |
| UserListDao | 10 | Identical |
| **Total** | **121** | **Identical** |

**Ran:** 121 generated scratch probes called the Swift DAO methods against populated databases. Their reference side used SQL extracted directly from Kotlin, with an independent positional parameter/list expansion. SELECT probes compared returned records/scalars, observations' first values, or page data. UPDATE/DELETE probes compared final table contents and affected-row counts where exposed. All passed. This checks bindings and wrappers as well as query text; the reference execution was macOS SQLite, not Room.

The dynamic filtered-query builder was compared separately: all eight dimensions, argument order, empty dimensions, LAST_READ join/source binding, and each ordering branch match. Its original tests, including exact SQL/arguments and the filtered result cases, passed. AUTHOR/SERIES filtered ordering by title is also Kotlin's behavior.

### Room behavior

- **Conflicts — ran:** all 29 annotated insert entry points were exercised with an existing primary key and changed saved data. All 28 REPLACE paths restored every stored field from the incoming record; the one IGNORE path retained saved data. Single and batch Java overloads were included. The IGNORE method returns Kotlin `Unit`, so there is no `-1` row-ID contract here. There are no `@Upsert`, `@Update`, `@Delete`, or default-ABORT insert annotations in this module.
- **Transactions — source comparison plus runtime probes:** all 18 transactional operations use a single writer transaction, and nested helpers use the same `Database`. Catalog rebuild/delta, journal preservation and overlap branches, list ordering, source/kind replacement, and preference updates retain Kotlin's statement/branch order. The existing derived-table fault-injection test passed. An additional scratch batch test failed the second insert with `RAISE(ABORT)` and verified that the first insert was rolled back too.
- **IN lists/counts/nulls — ran:** query probes verified bound values and affected counts. Additional probes checked missing single rows for all ten nullable record/string lookup methods, empty lists on progress/session/preferences queries and journal deletion, and deletion of a missing download entry. All returned the expected nil/empty/zero results. The existing 1,805-ID/chunking test also passed.
- **Booleans/enums — ran and read:** stored Boolean values round-trip as SQLite 0/1; enum mappings use the same uppercase names and fallback values. Populated record insertion probes covered all 23 persisted entity types. Journal/catalog mapper scratch tests exercised populated optional fields, not just nil defaults.

### Observation and paging

**Ran:** a scratch observation test registered the initial empty value, committed 40 transactions containing two writes each, then drained the iterator only after all writes finished. It received exactly `commit-1` through `commit-40`, without intermediate states or lost snapshots. The same test passed with both `DatabaseQueue` and a file-backed WAL `DatabasePool`. A subsequent rolled-back write and unrelated-table write produced no extra value before the final committed marker.

The existing tests also passed for equal-result notifications, writes outside the WHERE predicate/selected columns, and filtered paging invalidation on each of `library_grid_roots`, `library_root_facets`, `library_root_members`, and `reading_progress`. Observation regions were checked against the tables read by their SQL.

Page contents/order passed the Kotlin-derived tests and independent query probes. The added refresh/append test verifies previous/next keys and items-before/items-after across first, middle, last, and empty pages. Count and window reads share a database snapshot. The filtered source explicitly observes all four declared tables even when its current SQL uses fewer.

The Swift API is the documented limit/offset subset: initial refresh and keyed append, with a separate stale-window sequence that callers register before loading. This review does not certify full Android PagingSource/Pager behavior outside that subset.

### Records, mappers, and schema

**Read/mechanically compared:** all 25 entity/projection structs have matching property names, mapped types, constructor defaults, initializer assignments, and equality field coverage. Both mapper files preserve the fields and fallback branches of their Kotlin counterparts. The narrower grid and badge projections retain Kotlin's omissions. String identity, trimming, case mapping, ordered collections, author normalization, sort keys, facets, and grouping reuse CoreModel helpers; no second implementation of those helpers was found.

**Ran:** fully populated journal event/session/entry records survived domain round-trips; populated catalog records survived entity/domain round-trips and agreed with the library projection. Existing normalization, enum fallback, projection omission, and full-description tests passed.

The schema test checks the actual database's columns, types, nullability, defaults, primary keys, explicit index columns/order/uniqueness, and unexpected tables/indices, as well as all 47 creation statements. The current schema matches **23 tables and 24 explicit indices**.

**Negative checks ran:** a scratch copy of the existing schema test retained its assertion body unchanged and opened a database built with one altered DDL statement per case:

| Injected defect | Observed failure |
|---|---|
| `libraries.title`: TEXT → BLOB | Column affinity assertion failed |
| `index_readable_items_libraryId`: indexed `title` instead of `libraryId` | Index-column assertion failed |
| `reading_progress.isExplicitUnreadReset`: DEFAULT 0 → DEFAULT 1 | Column-default assertion failed |

The run failed with exactly these three issues. The original implementation, schema test, and fixture were never mutated. The scratch copy was deleted afterwards.

## Kotlin test accounting

Compared test bodies, helper inputs, expected values, ordering/set assertions, and branch flags, not only display names. All 48 portable tests preserve their behavioral assertions. Their **113 assertion sites** are retained across the seven Swift test files. Flow collection uses Swift iterators; Room/Robolectric setup and paging result casts are replaced by the corresponding Swift mechanisms.

| Kotlin test class | Kotlin tests | Faithful | Weakened | Missing |
|---|---:|---:|---:|---:|
| UserListDaoTest | 4 | 4 | 0 | 0 |
| ServerListDaoTest | 3 | 3 | 0 | 0 |
| ListPreferenceDaoTest | 2 | 2 | 0 | 0 |
| JournalDaoTest | 16 | 16 | 0 | 0 |
| RemoteCatalogGridRootsTest | 10 | 10 | 0 | 0 |
| RemoteCatalogGridPagingTest | 11 | 11 | 0 | 0 |
| RemoteCatalogEntityMappersTest | 2 | 2 | 0 | 0 |
| **Total** | **48** | **48** | **0** | **0** |

The module contains 86 Kotlin tests overall. The 35 migration tests and three Android schema tests are excluded/replaced by the schema parity test as authorized; they are not counted as missing. The checked-in Swift slice has **61 tests: 48 ports and 13 additions**.

This review temporarily added 154 passing scratch test functions: 121 SQL probes, 29 conflict/record probes, and four behavior/mapper tests (the observation test ran for both queue and pool). A separate schema mutation test ran three deliberately failing cases. All scratch files were removed; no permanent tests were added.

## Coverage and limits

Covered every in-scope main source: all 11 Kotlin/Java DAOs; `LibraryFilteredGridRootsQuery.kt`; the five entity files (`Entities`, `LibraryTagChoiceEntity`, `ListPreferenceEntities`, `ServerListEntities`, `UserListEntities`); both mapper files; and the current entity set/version/factory responsibilities of `UnifiedReaderDatabase.kt`. All corresponding Swift source/test files were included.

Intentionally left out: historical migrations inside `UnifiedReaderDatabase.kt`, the eight `UnifiedReaderDatabaseMigration29To30.kt` through `UnifiedReaderDatabaseMigration36To37.kt` files, Android lifecycle/wiring, `room_master_table`, and the two excluded test classes' migration/schema behavior.

Not checked: executing Android Room or generating Android fixture outputs; iPhone/simulator execution and performance; full Pager/PagingData, prepend/jumping/anchor refresh, automatic source replacement, or UI integration. Runtime probes are representative of branch behavior, not exhaustive combinations of all journal options or fault injection at every transaction statement. The whole Swift package was not rerun in this review, so the coder's 356-test whole-package claim is not independently certified here. No new behavior deviation or open question was established.

## Files and validation commands

Only `ios/reviews/core-database.md` is retained from this review. SHA-256 comparison confirmed all **37 original CoreDatabase implementation/test/fixture files** were unchanged after scratch cleanup. Package manifests/resolution, Android files, the coder's report, and `IOS_PORT_PLAN.md` were not edited. No fetch, commit, push, branch, dependency, or signing changes were made.

Commands included repository-root `git status --short`, `git diff --stat`, and `git diff`; scoped source reads and Python SQL/entity/test audits (`rg` was unavailable); and the prescribed test script with automatic dependency resolution disabled.

Scratch probes, after removing the deliberate schema mutations:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter CoreDatabaseTests
✔ Suite ReviewerBehaviorTests passed after 0.161 seconds.
✔ Test run with 215 tests in 13 suites passed after 0.459 seconds.
```

Schema negative-check run: exit 1, expected three failures for the three injected defects. Its last summary was:

```text
✘ Test run with 215 tests in 14 suites failed after 0.492 seconds with 3 issues.
```

Final run, after deleting every scratch test: exit 0. Log: `/tmp/core-database-review-final.log`.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter CoreDatabaseTests
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.051 seconds.
✔ Suite SchemaParityTests passed after 0.056 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.368 seconds.
✔ Suite SQLiteParityTests passed after 0.368 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.369 seconds.
```

## Suggested IOS_PORT_PLAN.md update

Slice 4 / lane B: CoreDatabase independently reviewed against the Kotlin/Java DAOs, mappers, tests, and Room v37 export; no findings in the requested scope. GRDB 7.12.1 remains the approved dependency. All 121 annotated SQL queries match; all 48 portable Kotlin tests retain their assertions; all 61 CoreDatabase tests pass. Independent SQL/conflict/observation probes and negative schema checks passed their intended criteria and were removed. Mark this slice reviewed, link this report and the coder's report, and retain device/integration verification and the documented paging subset as later work. Do not retain the stale “blocked on GRDB approval” status. This review did not edit the plan.
