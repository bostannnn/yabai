# Server source refactor plan

Live handoff for making servers pluggable, so that BookOrbit can be added beside Kavita, Stump and Grimmory, and a
server can later be removed by deleting its module. A fresh session reads this file first and continues from
"Status".

Steps 1-3 and the guard: branch `claude/source-refactor`, merged into `main` and released as 0.48.0 (`739ff39d`).
Step 4: branch `claude/source-refactor-step4`, cut from `main` at `739ff39d`. Not pushed, not merged: the user
decides the merge.

## Decisions (by the user, 2026-12-09)

- Refactor now, not after the iOS port. The iOS port holds queue lines 30, 31, 33, 35, 36, 38, 39-43 and 45 in
  `IOS_PORT_PLAN.md` (on `ios-port`) until this work lands. This branch never touches `ios/`.
- Grimmory stays; BookOrbit is added beside it.
- Scope of this round: steps 1 to 3 below, plus the unknown-`SourceType` guard. Steps 4 and 5 wait until the user
  has seen 1 to 3.
- Step 3's home: new Android modules `source:core` plus `source:kavita`, `source:grimmory`, `source:stump`, not
  the `data:*` modules. `data:kavita`, `data:grimmory`, `data:stump` stay pure JVM API clients (the iOS
  `DataKavita`, `DataGrimmory`, `DataStump` ports and their Kotlin fixture writers rest on that). This mirrors the
  iOS split: `DataRepository` / `AppCore` / `AppKavita`, `AppGrimmory`, `AppStump`.
- Every step changes no behaviour. Each step ends with the full suite plus `detekt lintDebug` green and its own
  commit.

## Decisions for step 4 (by the user, 2026-12-10)

- Go ahead with step 4 (relayed by the iOS-port session, after the user had tested 0.48.0). No step 5 yet.
- Server order: one order everywhere, the rail order the user sets (default: `SourceType` declaration order, so
  Kavita, Stump, Grimmory; a new server goes last until moved). Visible change: the smart-list source picker,
  Grimmory-first until now, follows the rail order.
- Data from a server this build does not know (a stored source-type string that is not a `SourceType`): left out,
  never relabelled and never a crash. Downloads, server shelves and Journal history hide such rows; nothing is
  deleted, and they come back after updating to a build that knows the server. Same rule as the 0.48.0 catalog guard.

## Decisions (by the user, 2026-12-10 and 2026-12-11)

- 2026-12-10: step 5 (BookOrbit) is paused until the iOS port is done ("Let's pause step 5 for now. We can continue
  with port and add book orbit after that.").
- 2026-12-11: Stump is removed from the app ("Let's remove stump"). Its modules, `SourceType.STUMP`, profile, icon and
  default addresses go; stored Stump rows (catalog, downloads, server shelves, Journal) are left in the database and
  hidden by the unknown-source guard from 4e, not deleted. The iOS port mirrors the removal in a catch-up slice.
- 2026-12-11, proposed and not yet decided: Grimmory and BookOrbit read the same book folder, so the app should keep
  one of them active (a "Book server" choice), carrying downloads, lists, Journal and reading positions over by
  matching books (file path, then ISBN, then title and author) on a switch.

## Target layout

| Layer | Android module | iOS counterpart | Holds |
|---|---|---|---|
| API clients | `data:kavita`, `data:grimmory`, `data:stump` (unchanged) | `DataKavita`, `DataGrimmory`, `DataStump` | DTOs, HTTP, mapping |
| Shared server access | `data:repository` | `DataRepository` (line 22) | stored sessions and session stores, address failover, token renewal, URL validation, connectivity policy, shared cache-name helpers |
| Server contract | `source:core` (new) | `AppCore` (line 28) | `RemoteSource`, `SourceCapability`, the sync requests, preparations and results, the shared connect and refresh helpers |
| One server each | `source:kavita`, `source:grimmory`, `source:stump` (new) | `AppKavita`, `AppGrimmory`, `AppStump` (lines 39-42) | the server's coordinator, catalog sync, progress sync, content, covers, credentials, descriptions, list and journal adapters, health check, and its `RemoteSource` implementation |
| Wiring | `app` | app target | one generic connection controller driven by `RemoteSource`, the Hilt map, state |

A module may depend only on modules above it in this table, plus `core:*` and the `feature:*` modules it already
uses through the moved code.

## The contract (step 1)

- `RemoteSource`: one per server, non-generic at the surface so Hilt can collect them. Says which `SourceType` it
  is, its `SourceCapability` set, its stored-session flow, and the server-specific half of connect and sync
  (prepare connect, prepare refresh, refreshed connection state, execute connect, execute sync, start progress,
  messages) that today lives in the three `App…RemoteSourceController` subclasses.
- `SourceCapability`: what a server can do, so later code asks for a capability instead of naming a server.
  Declared per server to match today's behaviour and pinned by a test. Not consumed by anything in this round
  except where step 1 needs it.
- Hilt: each server binds its `RemoteSource` `@IntoMap` under a `SourceType` key. `app` reads
  `Map<SourceType, RemoteSource>`; `AppRemoteSourcesCoordinator` loops or looks up instead of naming three
  controllers.

## Steps

1. **Contract.** Create `source:core` with the contract and the sync contract types it needs; turn the three
   controller subclasses into `RemoteSource` implementations driven by one generic controller in `app`; collect
   them with Hilt. Public `onKavita…`/`onStump…`/`onGrimmory…` entry points stay as thin delegation until step 2.
2. **Keyed state.** `AppUiState.kavitaConnection`, `stumpConnection`, `grimmoryConnection` become one
   `Map<SourceType, RemoteSourceConnectionUiState>` (with a lookup helper); the per-server form events become keyed
   ones (`onServerDisplayNameChanged(source, value)` and so on); the `when` blocks in
   `RemoteSourceConnectionController` that pick a named field go away.
3. **Move**, in four commits:
   - 3a. The shared pieces the server classes use move down first, following the iOS plan's "Contract owners"
     table (`IOS_PORT_PLAN.md` on `ios-port`, section "The `app` split"): shared server access (encrypted session
     and credential stores, the credential cipher now in `GrimmoryCredentialStore.kt` but used by all three, address
     failover, token renewal, URL validation, connectivity policy, shared cache-name helpers) to `data:repository`;
     the contracts a server implements or calls (coordinator support, cover data source and the shared cover
     repository base, the progress-push and download contracts) to `source:core`; the remote comic page source to
     `feature:reader-comics` and the description source contract to `feature:library`, if their dependencies allow.
     No server file moves in 3a.
   - 3b. Stump's classes to `source:stump` (smallest; proves the pattern, including its Hilt module).
   - 3c. Grimmory's to `source:grimmory`.
   - 3d. Kavita's to `source:kavita`.
- **Guard.** `RemoteCatalogEntityMappers.kt` maps an unknown stored source type to `KAVITA`
  (`enumValueOfOrDefault(defaultValue = SourceType.KAVITA)`). A build that meets a source type it does not know (a
  downgrade after BookOrbit) must not show those rows as Kavita books.
4. **Per-server facts in one place.** Code outside `source:*` stops naming servers, in these commits:
   - 4a. `SourceProfile`: one entry per `SourceType` in `core:model` (`SourceProfiles.kt`) holding the facts shared
     code needs: display name, start-screen line, default addresses, the `SourceCapability` set (the enum moves
     down to `core:model`; `RemoteSource.capabilities` reads the profile), reader formats, manual read status,
     printed page counts, filter panels, journal sync state. The scattered `when (sourceType)` blocks that pick
     those facts read the profile. The source icon stays a kit function (`core:ui-components`).
   - 4b. Series grouping: Kavita's and Stump's twin series code (`selectedKavitaSeriesKey` /
     `selectedStumpSeriesKey`, `kavitaSeriesGroupKey` / `stumpSeriesGroupKey`, container ids, issue groups) becomes
     one keyed path driven by a series-grouping entry in the profile.
   - 4c. Per-server objects that `app` picks by name (page sources, description sources, cover URLs, failover
     addresses, the Settings actions in `SourceStartRoute.kt`) come from keyed maps or loops.
   - 4d. Server order: every screen uses the rail order (the one product change of this step).
   - 4e. Unknown stored source types in downloads, server shelves and Journal are left out (see decisions).
   Server-specific code that stays named is fine where it is that server's own: `data:{kavita,stump,grimmory}`,
   `source:*`, and Kavita-only or Grimmory-only features reached through a capability.
5. *(later, waits for the user)* `source:bookorbit` with `data:bookorbit`.

## How the work is run

Codex writes the Kotlin from short briefs (`codex exec`, see the iOS plan for the command); Claude reviews the
diff, runs Gradle (Codex's sandbox cannot) and commits. No Claude subagents. Build environment:
`JAVA_HOME=/opt/homebrew/opt/openjdk@21`, `ANDROID_HOME=/opt/homebrew/share/android-commandlinetools`.

## Status

**2026-12-11, Stump removed** on branch `claude/remove-stump` from `main` at `09029a17` (0.49.0). Not merged: the user
decides the merge. Removed `source:stump`, `data:stump`, `SourceType.STUMP`, `StumpProfile`, `StumpSeriesGrouping`,
the Stump cover directory names, the rail icon branch and the CI test task; `KNOWN_CATALOG_SOURCE_TYPES_SQL` no longer
lists `STUMP`; the saved Stump series key is removed on the next route save. Room stays v37 (the 2026-era migration
that names `'STUMP'` in SQL is history and stays). The servers left are Kavita, Grimmory and Local. Codex rewrote 55 test files (17
Stump-only tests deleted, one guard test added for a stored `STUMP` catalog row); Claude fixed three of its
expectations and deleted a cover-fallback test that only Stump could reach (Kavita and Grimmory both turn the remote
display fallback off). 1,969 tests, 0 failures; `detekt lintDebug` pass. The `app` and `feature:library` detekt
baselines were re-keyed for two changed signatures (`createViewModel`, `GridCoverCard`); the regenerated `app`
baseline adds no finding and drops entries that matched nothing.

**2026-12-10, 4e implementation complete; review/build/test pending.** Unknown stored source names now
hide download batches, server shelves and all three Journal row kinds at nullable mapping boundaries.
An unknown nested download action hides its whole batch; saved source-start requests also reject unknown
servers. Known values retain their mappings. No SQL aggregates/paging exist for downloads, shelves or Journal
in this checkout: their displayed counts derive from the filtered models. Catalog SQL and its allowlist pinning
test remain unchanged. Room stays v37. No Gradle runs, baseline edits, git writes, commits or `ios/` changes.
The reviewing agent owns build, tests, detekt and lint. See the 4e handoff below.


**2026-12-10, 4c implementation complete; review/build/test pending.** Per-server collaborators now come from
SourceType-keyed Hilt maps contributed by the owning source modules. Settings/reader-library actions and
hydration use loops; failover asset paths use profile facts. All existing orders and strings are preserved.
Stump partial-catalog support and its test moved to source:stump. No Gradle runs, git writes, commits or ios
changes in this session. See the 4c handoff below; the reviewing agent owns build, tests, detekt and lint.
Steps 4d/4e are not implemented here.

**2026-12-10, 4b implementation complete; review/build/test pending.** Series grouping now uses the
`SourceProfile.seriesGrouping` policy and generic model APIs; selection and issue-index state are keyed by
`SourceType`. Container ids, group keys, cover/metadata shapes, browse keys and legacy active-route preferences
are preserved. Added 14 tests across model, library and route persistence; existing tests were mechanically
updated without dropping assertions. No Gradle/build/test/detekt/lint execution in this session. Static import,
call-site, hotspot, baseline and `git diff --check` audits pass. No dependencies or `ios/` changes, no git writes
or commit. Only one existing detekt entry moved with the unchanged cover helper (details below). Steps 4c–4e
remain out of scope. The reviewing agent builds, tests and decides the commit.

**2026-12-10, 4a implementation complete, validation pending.** Resumed the uncommitted partial tree and
finished the profile-backed capability default, list destinations and callers. `SourceProfilesTest` pins every
fact for all four sources; additional assertions cover cross-source filter order, Kavita series-container manual
status, and new-list order/wording. Source review and `git diff --check` pass. Gradle, tests, detekt and lint were
not run (the reviewing agent owns those checks). No dependency or baseline changes, no git writes, no `ios/`
changes. Next: review/build/test 4a before proceeding to 4b; 4b–4e are not implemented here.

**2026-12-10, step 4: complete (4a-4e); stopped for the user's review. Step 5 (BookOrbit) waits for the user.**
Outside `source:*` and `data:{kavita,stump,grimmory}`, main code naming a server went from about 250 lines to 24,
all deliberate: the `SourceProfile` table and the Kavita/Stump `SeriesGrouping` entries (`core:model`), the sample
catalog (`SampleCatalogRepository`), the saved-route preference keys that must keep their names
(`AppActiveRouteStore`), the rail icons (`SourceNavigationDrawer`), and Kavita's collections, a Kavita-only feature
behind `SERVER_COLLECTIONS` (`CollectionSeries`, `UserListPage:315`, `ListsRoute:150`,
`LibraryDerivedStateComputer:408`, `kavitaCatalogSeriesKey`). Adding BookOrbit now takes: a `SourceType` entry, its
`SourceProfile` (the compiler asks for every fact), `KNOWN_CATALOG_SOURCE_TYPES_SQL`, an icon, and
`source:bookorbit` with its `{Server}SourceModule` contributions.

**2026-12-10, 4e (unknown stored source types): done.** Downloads, server shelves and Journal leave out rows whose
stored source type this build does not know, instead of crashing (downloads) or showing them as Grimmory (shelves)
or as a device file (Journal). A download batch with any unknown item is left out whole. Nothing is deleted: the
download cleanup paths only see shown entries, and journal pushes read known-source queries only. A saved
first-launch request naming an unknown server is dropped instead of crashing. Review fix by Claude: the new
download decoder failed detekt `ReturnCount`; split into a per-line decoder. 2,030 tests (11 new), 0 failures;
`detekt lintDebug` pass.

**2026-12-10, 4d (rail order): done.** Every fixed list of servers on screen follows the rail order
(`Iterable<SourceType>.inRailOrder(sourceOrder)` in `core:model`): Lists (chips, sections, New list, magic shelves,
smart-list sources), Settings entries, the first-launch choices, Filter chips and Tags tabs, sync-status groups,
Journal's per-source counts. Default-visible change: only the smart-list source picker (Grimmory, Kavita, Stump →
Kavita, Stump, Grimmory). Left as they are because they order by content, not by server: the Source rule picker
(by book count), a mixed list's header (book order), sync-failure notices (arrival order). 2,019 tests (13 new),
0 failures; `detekt lintDebug` pass (three existing detekt findings re-keyed because their function gained a
`sourceOrder` parameter; counts unchanged). 

**2026-12-10, 4c (keyed per-server objects): done.** Each server contributes its parts (covers, health check,
downloads, progress sync, address preference, page source, descriptions, journal pusher, list stores, read cache)
through `@IntoMap @RemoteSourceKey` maps from its own `{Server}SourceModule`; `app` assembles them in `SourceType`
declaration order. Review fix by Claude: Codex's assembly iterated fixed `listOf(KAVITA, STUMP, GRIMMORY)` lists,
which would silently drop a new server's parts; now `SourceType.entries` (same order today; download sources
match only their own server's items, so their order never mattered). `AppModule.kt` 651 → 473 lines.
`StumpPartialCatalogFetchSupport` moved to `source:stump`. 2,006 tests (8 new), 0 failures; `detekt lintDebug` pass.


**2026-12-10, 4b (one series-grouping path): done.** Kavita's and Stump's twin series code is one keyed path
(`SourceProfile.seriesGrouping`, `selectedSeriesKeys: Map<SourceType, String>`); saved routes keep the old
preference keys. 1,998 tests (14 new), 0 failures; `detekt lintDebug` pass. 

**2026-12-10, 4a (server facts in `SourceProfile`): done.** Codex stopped once at its usage limit; the user chose
to wait, and it finished the rest after the reset. 1,984 tests (7 new), 0 failures; `detekt lintDebug` pass.


**2026-12-10, step 4: started** on `claude/source-refactor-step4` from `739ff39d`. Decisions above.


**2026-12-09, guard: done. Steps 1-3 and the guard are complete; stopped for the user's review before steps 4
and 5.** Unknown catalog source strings now map to nothing instead of Kavita (all six mappers); plain lists drop
them, and the two queries that read across sources (`countGridRoots`, `getMemberItemIds`) exclude them in SQL.
Codex first added the SQL allowlist to 18 queries; Claude removed it from the 15 that already pin `sourceType` to a
bound value (always a `SourceType` name), so the library's per-source paging, count and facet queries are
unchanged. 1,977 tests, 0 failures; `detekt lintDebug` pass.

**2026-12-09, step 3d (Kavita): done.** `source:kavita` holds Kavita; `RemoteSourcesModule` is gone (each server
binds itself into the map). 1,971 tests, 0 failures (100 now run in `source:kavita`); `detekt lintDebug` pass; 30
detekt findings moved with their files, totals unchanged. No server-named file is left in `app`; `AppModule.kt`
882 → 651 lines over steps 1-3. Next: the unknown-`SourceType` guard, then a stop for the user's review before
steps 4 and 5.

**2026-12-09, step 3c (Grimmory): done.** `source:grimmory` holds Grimmory; 1,971 tests, 0 failures (50 now run
in `source:grimmory`); `detekt lintDebug` pass; 23 detekt findings moved with their files, totals unchanged.
Next: 3d (Kavita).

**2026-12-09, step 3b (Stump): done.** `source:stump` holds Stump; 1,971 tests, 0 failures (31 now run in
`source:stump`); `detekt lintDebug` pass; the three Stump lint findings moved with their file. Next: 3c (Grimmory).

**2026-12-09, step 3a (shared pieces down): done.** 26 files moved with `git mv`, 11 split out; 1,971 tests, 0
failures (moved tests counted once); `detekt lintDebug` pass; baseline totals unchanged (detekt 1,599, lint 154
findings, only moved with their files). Codex's sandbox cannot write the git index, so it hands over a patch plus an
apply script (`git apply` + `git mv`); Claude reads the script, then applies it. Next: 3b (Stump).

**2026-12-09, step 2 (keyed state): done.** 1,971 tests (10 new), 0 failures; `detekt lintDebug` pass.
`AppViewModel.kt` 1,150 → 1,039 lines, `AppRemoteSourcesCoordinator.kt` 193 → 99. Next: step 3 (move).

**2026-12-09, step 1 (contract): done.** Codex wrote it, Claude reviewed the diff against the old controllers.
`:app:assembleDebug`, `testDebugUnitTest` plus the five JVM `test` tasks (1,961 tests, 0 failures: the 1,945 of the
baseline plus 16 new) and `detekt lintDebug` pass.

Baseline before any change: `:app:assembleDebug` builds; 1,945 tests, 0 failures.

Local build trap: after a class moves from `app` to another module, `:app:kspDebugUnitTestKotlin` can fail with a
KSP "Error while resolving FirRegularClassImpl" caused by `FileNotFoundException …classes.jar!/…/<Moved>.class`.
It is a stale incremental cache, not a code error: delete `app/build/kspCaches` and `app/build/generated/ksp`.

## For the iOS port: files moved or renamed, signatures changed

### Step 4e (unknown stored source types)

Implemented in place; build, tests, detekt and lint are pending with the reviewing agent. No files moved,
no dependency or schema changes (v37), no baseline edits, no `ios/` changes. Existing assertions are unchanged.

#### Mapping and conversion audit

Paths abbreviate each module's `src/main/{java,kotlin}/com/example/unifiedreader/` prefix. Lines are after 4e.

| Site | Before → after; boundary |
|---|---|
| `feature/downloads/…/DownloadEntryEntityMapper.kt:8,87` | Queue source and encoded action source threw → nullable mapping; an unknown action hides the entire batch so it cannot be partially processed or cleared. `RoomDownloadQueueStore` uses `mapNotNull` and nullable single lookup throughout. |
| `feature/lists/…/ServerShelves.kt:389,395` | Unknown source fell back to Grimmory → null; shelves use `mapNotNull`. Existing per-source/kind filtering remains. |
| `core/database/…/JournalEntityMappers.kt:13,58,107,146` | Event, session and review source fell back to LOCAL → null. All repository lists, snapshots (including write state), item lookups and push reads use nullable mapping. |
| `app/…/SourceStartRoute.kt:133` → `SourceStartRequestRestore.kt:6` | Saved request source threw → omit the request. Empty server and all known mode/source pairs restore as before. |
| `core/database/…/RemoteCatalogEntityMappers.kt:259` | Already null for unknown sources in all six catalog mappers → unchanged. Other `enumValueOfOrDefault` uses here concern format/kind/content type, not source. |
| `core/database/…/dao/RemoteCatalogDao.kt:394,415` | Caught `valueOf`, then skipped unknown source rebuild/delta → unchanged; these are synchronous methods. |
| `app/…/AppActiveRouteStore.kt:58,134` | Generic nullable enum parse drops unknown active route/item → unchanged. |
| `feature/navigation/…/SourceNavigationPreferencesStore.kt:189` | Null; order/connected/hidden source sets drop unknown names → unchanged. |
| `feature/library/…/tags/LibraryTagChoiceStore.kt:63` | Null plus `mapNotNull` drops unknown tag-choice source → unchanged. |
| `feature/lists/…/SmartLists.kt:178`, `UserListStore.kt:218`, `ListPreferences.kt:185` | Unknown legacy smart-list source / list-item source / preference source returns null or is skipped → unchanged. |
| `feature/lists/…/ListsBrowse.kt:30` | Unknown saved filter opens All (navigation fallback, not a row relabel) → unchanged. |
| `feature/settings/…/SettingsPage.kt:74` | Unknown source page restores null → unchanged. |
| `core/model/…/DomainModels.kt:128` | Unknown item-id source prefix returns null → unchanged. |
| `core/model/…/ListRules.kt:253` | Unknown source rule's display label stays the raw string; no substitute source → unchanged. |

No new SQL filter: `DownloadQueueDao`, `ServerListDao` and `JournalDao` have no count/total/offset/paging
queries. Download button/list counts and Journal month/year/per-source stats consume mapped lists;
server-list counts consume mapped shelves. `KNOWN_CATALOG_SOURCE_TYPES_SQL` stays catalog-only with its
existing `RemoteCatalogSourceGuardTest` pin. Catalog cross-source `countGridRoots` and `getMemberItemIds`
already filter in SQL. Queries bound to `:sourceType` were not touched.

#### Preservation through cleanup and sync

- Downloads: `ensureScheduled` (including Canceling settlement), `waitingSourceTypes`, retry and
  `clearCompleted` consume `getEntries`, so unknown batches never participate. `remove` and already-enqueued
  workers use `getEntry`; null returns before any file deletion, status/progress update or completion effect.
  The raw DAO still returns/preserves every row. There is no separate orphan-file reconciliation pass in this
  checkout. Source-owned document deletion requires a known `ReadableItem`; the catalog guard supplies those.
- Journal: Grimmory session push reads `getDirtyReadingSessionsForSource(GRIMMORY)`, and both servers' review
  pushes read their own typed source. These reach source-bound DAO queries, then nullable mapping. Local-session
  clean/retention and cache replacement queries are source-bound too. `KeepUploadsOnDeviceUseCase` iterates
  known sources. Unknown rows cannot enter these push/settlement paths or be re-dated/re-encoded by them.
  Item session reads and write-state snapshots also drop unknown rows. No sync protocol or known-source
  handling changed.

#### Declaration changes for the port

- `DownloadQueueEntryEntity.toDomain(): DownloadEntry` → internal
  `toDomainOrNull(): DownloadEntry?` in `feature:downloads`.
- Private `String.decodeQueuedDownloadItems(): List<QueuedDownloadItem>` →
  `decodeQueuedDownloadItemsOrNull(): List<QueuedDownloadItem>?` (null if any action has an unknown source).
- Private `ServerListEntity.toModel(List<ServerListItemEntity>): ServerShelf` → internal
  `toModelOrNull(List<ServerListItemEntity>): ServerShelf?`; visibility permits the focused mapper test.
- In `core:database` and the forwarding extensions in `feature:journal`, each of
  `JournalReadingEventEntity`, `JournalReadingSessionEntity`, `ItemJournalEntryEntity` changes its public
  `toDomain(): T` to `toDomainOrNull(): T?`, where T is the corresponding journal domain type.
- Private Journal mapper `String.toSourceTypeOrDefault(): SourceType` →
  `toSourceTypeOrNull(): SourceType?`.
- Added internal `restoreSourceStartRequest(saved: String): SourceStartRequest?` in new
  `app/…/SourceStartRequestRestore.kt`; the private Saver delegates its restore lambda to it.
- No DAO, repository interface, SQL constant or constructor signatures change. No new production class.

#### Tests and verification

Added 11 tests in five files: `core:database/JournalSourceGuardTest` (2),
`feature:downloads/UnknownDownloadSourceTest` (3), `feature:lists/ServerShelfSourceGuardTest` (3),
`app/SourceStartRequestRestoreTest` (1), `app/UnknownJournalSourceIntegrationTest` (2).
The app integration test uses its existing dependencies on Room, Journal and both servers' real push
implementations; no feature acquires an upward dependency. Mapper/store tests stay in their owning modules.

Coverage: every known SourceType round-trips; BOOKORBIT is omitted; legacy 9-field and current 14-field
queued actions; whole-batch hiding when known and unknown actions coexist; download button counts;
all download statuses surviving scheduling, worker invocation, retry, remove and clear; real temporary files
survive hidden-row cleanup while a known canceled download is removed; shelf fields/order/counts and
existing non-source enum defaults; Journal snapshots, source counts, finished totals and reading time;
known session push timestamps preserved, hidden raw event/session/review values unchanged after both
server push paths and source-cache replacement.

Static caller/signature, SQL/count and cleanup/push-path audits plus `git diff --check` completed.
No known unresolved Kotlin symbol from source review; compilation and generated Room code remain unverified
because Gradle is explicitly delegated. No Room query was changed, so there is no new query-validation risk.


### Step 4d (rail order)

- Added `fun Iterable<SourceType>.inRailOrder(sourceOrder: List<SourceType>): List<SourceType>` (`core:model`;
  sources missing from `sourceOrder` last, in declaration order), `orderedSourceSettingsEntries(entries,
  sourceOrder)` (`feature:settings`), internal `JournalStats.withSourceOrder(sourceOrder)` (`feature:journal`).
- New `sourceOrder: List<SourceType>` parameters: `newListServers(sources, sourceOrder = entries)`,
  `magicShelfServers(connected, listsViewModel, sourceOrder)`, `ListsCatalog(…, sourceOrder = entries)`,
  `FilterChipsSettingsPage`, `LibraryTagsSettingsContent`, `rememberSettingsTagsPage(context, source, sourceOrder,
  onSourceChanged)`, `JournalScreen` and `JournalStatsContent` (after `snapshot`), `JournalStateComputer.snapshot`
  and `computePeriodOverview` (`= entries`), `toSyncSettingsUiState(sourceOrder)` (was private, now internal).
- `smartListSources` and `connectedListServers` read `uiState.sourceOrder`.

### Step 4c (keyed server contributions)

Implemented in place; build, tests, detekt and lint belong to the reviewing agent and were not run here.
No behaviour, UI strings, server order, unknown-source fallback or `ios/` changes. No git writes or commit.

Paths below: `A` = `app/src/main/java/com/example/unifiedreader/`, `AT` = the corresponding `app/src/test/java/`
package directory, `AS` = the corresponding `app/src/sharedTest/java/` package directory; `C`, `K`, `S`, `G` =
`source/{core,kavita,stump,grimmory}/src/main/java/com/example/unifiedreader/`; `ST` = Stump's test package;
`R` / `RT` = `data/repository/src/{main,test}/kotlin/com/example/unifiedreader/`; `M` / `MT` =
`core/model/src/{main,test}/kotlin/com/example/unifiedreader/core/model/`. Old line numbers refer to pre-4c HEAD.

#### Sites and ownership

| Old site | Replacement |
|---|---|
| `A/AppModule.kt:222`: Kavita and Grimmory journal wrappers | `K/KavitaSourceJournalPusher`, `G/GrimmorySourceJournalPusher`, keyed `SourceRemoteJournalPusher` contributions; generic list assembly in `A/RemoteSourceContributionsModule` |
| `A/AppModule.kt:396`, `:407`, `:418`: named health checks, downloads and progress syncs | Each source module binds its own implementation; generic map-to-list assembly preserves K/S/G, G/K/S, K/S/G respectively |
| `A/AppModule.kt:537`, `A/ComicPageSourceCacheController.kt:38`, `:162` | `SourceComicPages` map supplied by Kavita/Stump; lookup/iteration uses the original page-source instances for routing, cache retention, clearing and diagnostics |
| `A/AppModule.kt:588`, `A/RemoteItemLocalAvailability.kt:9`: concrete Grimmory `RemoteDocumentReadCache` | `SourceDocumentReadCache` map, contributed by Grimmory's delegating adapter; factory registration moves to `A/AppReaderModule` |
| `A/AppListsModule.kt:58`: four named list clients | Each source module's nested `Lists` module constructs its ordered store list; app flattens K then G, preserving reading lists/collections/magic shelves/shelves |
| `A/BookDescriptionRepository.kt:28`: Grimmory/Kavita description parameters | `Map<SourceType, RemoteBookDescriptionSource>`; Stump/local contribute nothing, preserving catalog-only behaviour |
| `A/RemoteCoverController.kt:28`, `:392`, `:430`; `A/RemoteCoverPreloader.kt:65` | Keyed cover data sources and `SourceCoverAccess`; source adapters retain session URL rewriting; shared versioning is unchanged; every remote source is marked reachable in the default policy |
| `A/DownloadedRemoteCoverCacheBackfillSideEffect.kt:44`, `:218` | `SourceCoverAccess.backfillTarget` owns each server's exact storage directories, file names and session-aware legacy names |
| `A/AppNetworkChangeCoordinator.kt:15` | Keyed `RemoteServerAddressPreference` contributions; generic session adapter clears only activeBaseUrl when invoked; app iterates enum order K/S/G |
| `R/RemoteServerAddressFailover.kt:187` | Same substring and regex matches from `SourceProfile.serverAssetPathFragments` / `serverAssetPathPattern` |
| `R/StumpPartialCatalogFetchSupport.kt:19` | Whole file and test move to Stump; only Stump coordinator/catalog sync uses these declarations |
| `A/SourceStartRoute.kt:88` | Actions built for every remote source, same ViewModel method and source argument; `showsSettingsFastSyncAction` preserves Kavita-only Settings action despite Grimmory's FAST_SYNC capability |
| `A/UnifiedReaderScaffold.kt:334` | Direction/mode library maps built for COMIC_PAGE_STREAMING sources, exactly Kavita/Stump; Settings receives entries and callbacks instead of forwarding its ViewModel |
| `A/AppLibraryStateAssembler.kt:188` | All `SourceType.entries` except LOCAL, the same hydrated set |

#### Hilt contributions

Every entry uses `@IntoMap @RemoteSourceKey(SourceType.<server>)` in that server's `{Server}SourceModule`.
Nested `Pages` and `Lists` modules are installed in SingletonComponent alongside the parent; no dependency
on `app` or another server module. `A/EmptyRemoteSourceContributionsModule` and nested `Operations` declare
all maps with `@Multibinds`, including the existing RemoteSource map.

| Value type | Kavita | Stump | Grimmory |
|---|---|---|---|
| `RemoteCoverDataSource` | `KavitaCoverDataSource` | `StumpCoverDataSource` | `GrimmoryCoverDataSource` |
| `SourceCoverAccess` | `KavitaCoverAccess` | `StumpCoverAccess` | `GrimmoryCoverAccess` |
| `RemoteSourceHealthCheck` | `KavitaRemoteSourceHealthCheck` | `StumpRemoteSourceHealthCheck` | `GrimmoryRemoteSourceHealthCheck` |
| `RemoteItemDownloadDataSource` | `KavitaContentRepository` | `StumpContentRepository` | `GrimmoryContentRepository` |
| `SourceProgressSync` | `KavitaProgressSyncService` | `StumpProgressSyncService` | `GrimmoryProgressSyncService` |
| `RemoteServerAddressPreference` | generic adapter + Kavita store | generic adapter + Stump store | generic adapter + Grimmory store |
| `SourceComicPages` | wrapper around `KavitaPageSource` | wrapper around `StumpPageSource` | absent |
| `RemoteBookDescriptionSource` | `KavitaBookDescriptionSource` | absent | `GrimmoryBookDescriptionSource` |
| `SourceRemoteJournalPusher` | `KavitaSourceJournalPusher` | absent | `GrimmorySourceJournalPusher` |
| `List<ServerShelfStore>` | reading lists, collections | absent | magic shelves, shelves |
| `SourceDocumentReadCache` | absent | absent | `GrimmoryDocumentReadCache` |

`SourceComicPages` is a non-generic Hilt value carrying the existing `RemoteComicPageSource<*>`; it does not
wrap/delegate the ComicPageSource interface, so source identity and diagnostic class names stay unchanged.
Journal callbacks and address-reset operations run on invocation, never during provider construction.

#### Files moved, created or deleted

Whole-file moves (plain `mv`, byte-for-byte unchanged, packages/visibility/signatures unchanged):

- `R/StumpPartialCatalogFetchSupport.kt` → `S/StumpPartialCatalogFetchSupport.kt`.
- `RT/StumpPartialCatalogFetchSupportTest.kt` → `ST/StumpPartialCatalogFetchSupportTest.kt`.

New production files:

- `A/AppReaderModule.kt`, `A/RemoteSourceContributionsModule.kt`, `A/EmptyRemoteSourceContributionsModule.kt`.
- `C/RemoteServerAddressPreference.kt`, `C/SourceComicPages.kt`, `C/SourceCoverAccess.kt`, `C/SourceDocumentReadCache.kt`.
- `K/KavitaCoverAccess.kt`, `K/KavitaSourceJournalPusher.kt`.
- `S/StumpCoverAccess.kt`.
- `G/GrimmoryCoverAccess.kt`, `G/GrimmorySourceJournalPusher.kt`, `G/GrimmoryDocumentReadCache.kt`.

New test files: `AT/RemoteSourceContributionsContractTest.kt`, `AT/RemoteSourceAssemblyTest.kt`.
No other files deleted. The original source/test locations above disappear only because of the moves.

#### Public/internal declaration changes

Unmentioned parameters/defaults/return types stay unchanged; Kotlin packages remain unchanged.

- New `SourceCoverAccess` interface: `remoteCoverUrl(ReadableItem): String?` and
  `backfillTarget(ReadableItem): DownloadedRemoteCoverBackfillTarget`.
- `DownloadedRemoteCoverBackfillTarget(storage: RemoteCoverStorageDirectory, baseFileName: String,
  legacyBaseFileNames: List<String>)`: private in app → public data class in `C/SourceCoverAccess.kt`;
  all three properties and constructor unchanged otherwise.
- `RemoteServerAddressPreference` and its `suspend preferPrimaryAddresses(): Unit`: moved from
  `A/AppNetworkChangeCoordinator.kt` to `C/RemoteServerAddressPreference.kt`, unchanged.
- New `SourceSessionServerAddressPreference<Session : StoredSourceSession>(store: SourceSessionStore<Session>,
  clear: (Session) -> Session) : RemoteServerAddressPreference`, implementing `preferPrimaryAddresses()`.
  It owns the operation formerly in app's private `clearActiveBaseUrl` extension (that private extension is removed).
- New `SourceComicPages(val pageSource: RemoteComicPageSource<*>)`.
- New `SourceDocumentReadCache`: `hasCachedDocument(ReadableItem): Boolean` and
  `suspend documentUriForReading(ReadableItem): Uri?`.
- New public `KavitaCoverAccess`, `StumpCoverAccess`, `GrimmoryCoverAccess`: @Inject constructor with their
  own credential-store type; implement both `SourceCoverAccess` methods with the signatures above.
- New public `KavitaSourceJournalPusher` / `GrimmorySourceJournalPusher`: @Inject constructors taking their
  own journal session adapter plus `JournalRepository`; implement `SourceRemoteJournalPusher`, exposing
  `sourceType: SourceType`, `supportedArtifacts: Set<RemoteSyncArtifact>`, and
  `suspend pushPendingJournalEntries(List<ReadableItem>, Set<RemoteSyncArtifact>): List<Throwable>`.
- New public `GrimmoryDocumentReadCache(cache: RemoteDocumentReadCache) : SourceDocumentReadCache`, implementing
  both interface methods. Existing `RemoteDocumentReadCache` is untouched.
- All three `{Server}SourceModule` classes gain @Binds methods: `coverDataSource(own CoverDataSource): RemoteCoverDataSource`,
  `coverAccess(own CoverAccess): SourceCoverAccess`, `healthCheck(own RemoteSourceHealthCheck): RemoteSourceHealthCheck`,
  `downloadDataSource(own ContentRepository): RemoteItemDownloadDataSource`, `progressSync(own ProgressSyncService): SourceProgressSync`;
  their companions gain `provideAddressPreference(own CredentialStore): RemoteServerAddressPreference`.
- Kavita/Grimmory modules additionally gain `description(own BookDescriptionSource): RemoteBookDescriptionSource` and
  `journalPusher(own SourceJournalPusher): SourceRemoteJournalPusher`. Grimmory additionally gains
  `documentReadCache(GrimmoryDocumentReadCache): SourceDocumentReadCache`.
- Kavita/Stump modules gain public nested `Pages` modules with `comicPages(own PageSource): SourceComicPages`.
- Kavita/Grimmory modules gain public nested `Lists` modules with `provideServerListStores(database, own two clients):
  List<ServerShelfStore>`; parameter order is database/readingLists/collections or database/magicShelves/shelves.
- New public `EmptyRemoteSourceContributionsModule` has map declarations `documentReadCaches`, `remoteSources`,
  `covers`, `coverAccess`, `descriptions`, `comicPages`; nested public `Operations` has `healthChecks`, `downloads`,
  `progressSyncs`, `journalPushers`, `addressPreferences`, `serverLists`. All are zero-argument functions returning
  `Map<SourceType, value>` for the value types above (remoteSources uses the existing `RemoteSource`).
- `AppModule.provideSourceRemoteJournalPushers`, `provideRemoteSourceHealthChecks`, `provideRemoteItemDownloadDataSources`,
  `provideSourceProgressSyncs` → same names on new public `RemoteSourceContributionsModule`, each replacing
  named concrete inputs with `Map<SourceType, value>` and preserving its `List<value>` return.
- `AppModule.provideCompositeComicPageSource` → `RemoteSourceContributionsModule.provideCompositeComicPageSource`;
  Kavita/Stump parameters become `remotePageSources: Map<SourceType, SourceComicPages>`.
- `AppModule.provideReaderFactories` → new public `AppReaderModule.provideReaderFactories`;
  `remoteDocumentReadCache: RemoteDocumentReadCache` becomes `documentReadCaches: Map<SourceType, SourceDocumentReadCache>`.
- `AppListsModule.provideServerListStores(database, four concrete clients)` →
  `provideServerListStores(sources: Map<SourceType, List<ServerShelfStore>>): ServerListStores`.
- `CompositeComicPageSource` constructor: `kavitaPageSource`, `stumpPageSource` →
  `remotePageSources: Map<SourceType, SourceComicPages>`.
- `BookDescriptionRepository` @Inject constructor: `(database, grimmory, kavita)` →
  `(database, sources: Map<SourceType, RemoteBookDescriptionSource>)`; internal test constructor is unchanged.
- `RemoteCoverController` constructor: three concrete cover sources plus three credential stores →
  `coverDataSources: Map<SourceType, RemoteCoverDataSource>`, `coverAccess: Map<SourceType, SourceCoverAccess>`.
- `RemoteCoverPreloader` constructor: three cover sources → `coverDataSources: Map<SourceType, RemoteCoverDataSource>`.
- `DownloadedRemoteCoverCacheBackfiller` constructor: three credential stores →
  `coverAccess: Map<SourceType, SourceCoverAccess>`.
- `StoredSessionServerAddressPreference` constructor: three credential stores →
  `preferences: Map<SourceType, RemoteServerAddressPreference>`.
- `RemoteItemLocalAvailability` constructor: optional `remoteDocumentReadCache: RemoteDocumentReadCache? = null` →
  `documentReadCaches: Map<SourceType, SourceDocumentReadCache> = emptyMap()`.
- Internal `rememberSourceSettingsEntries`: four named library lists →
  `readingDirectionLibrariesBySource: Map<SourceType, List<ReadingDirectionLibraryUiState>> = emptyMap()` and
  `readerModeLibrariesBySource: Map<SourceType, List<ReaderModeLibraryUiState>> = emptyMap()`.
- `SourceProfile` gains constructor/property fields `showsSettingsFastSyncAction: Boolean`,
  `serverAssetPathFragments: List<String>`, `serverAssetPathPattern: String?` (including corresponding generated
  data-class copy/component API changes). Every profile and its expected test instance states all three explicitly.
- Moved Stump public declarations, unchanged: `StumpPartialCatalogFetchResult`, `StumpPartialCatalogWarning`
  (including `affectedSeriesCount`), `fetchStumpCatalogWithPartialSeriesRecovery`; test class
  `StumpPartialCatalogFetchSupportTest` and its existing test method are unchanged.
- New public test classes: `RemoteSourceContributionsContractTest` (five @Test methods pin cover/connectivity,
  downloads/progress/journal, reader subsets, list clients, and empty maps) and `RemoteSourceAssemblyTest`
  (three @Test methods pin order, empty assembly and deferred address reset). Their helpers are private.
  No existing public/internal test helper signatures changed; only constructor arguments were updated.
  The new public @Test method names are:
  `every server contributes its cover and connectivity implementations`,
  `every server contributes downloads and progress but only journal servers contribute pushers`,
  `reader contributions preserve each server's implemented subset`,
  `list contributions retain their server and client order`,
  `all contribution maps have empty multibinding declarations`,
  `health checks keep the existing order regardless of map iteration order`,
  `absent source contributions assemble empty collections`, and
  `address preferences run only when requested and in existing source order`.

Private `SettingsRoute` now consumes sources and the same seven ViewModel callbacks rather than the ViewModel
and per-server library parameters. This removes the affected ViewModelForwarding finding without a suppression
or baseline change. No source-specific callback target changes.

#### Remaining names and validation

Kept: order lists in Settings, Lists, list-store assembly and the new generic assembly module (4d); legacy
Kavita/Stump active-route persistence keys; Kavita collection/ordered-list-specific paths in ListsRoute,
LibraryDerivedStateComputer, CollectionSeries and UserListPage; SampleCatalogRepository; SourceNavigationDrawer
icons; ServerShelves' unknown-source fallback (4e); named session/credential declarations, cover directory
constants, existing UI wording and explanatory comments. None selects a concrete per-server collaborator in app.
The existing single-source Want-to-read implementation already comes from KavitaSourceModule.

Dependency changes: none added. Removed `data:repository` → `data:stump` after moving its last API consumer.
All module edges remain acyclic. Seven exact detekt entries moved from data/repository to source/stump with
StumpPartialCatalogFetchSupport and its test; the combined finding multiset is unchanged. No lint/design baseline edits.

Static checks: `git diff --check`; both moved files byte-for-byte; 132 complete existing assertion expressions
unchanged across mechanically edited app tests; no new >140-character lines or literal dp; no ios changes;
all changed app hotspot files shrink (`AppModule` 651→473, `UnifiedReaderScaffold` 919→898).
Eight new tests written, not executed. No known unresolved symbol/signature issue from source review; Hilt/KSP,
Compose compilation, full tests, detekt and lint require the reviewing agent's Gradle run.

### Step 4b (series grouping)

All packages and module dependencies stay unchanged. `ios/` is untouched. New production file:
`core/model/src/main/kotlin/com/example/unifiedreader/core/model/SeriesGrouping.kt`. No production file is
removed. Every added/removed/renamed public or internal production declaration and changed signature follows.

Model API (all public unless noted):

| Removed twins | Replacement |
|---|---|
| `ReadableItem.kavitaSeriesGroupKey()` / `stumpSeriesGroupKey(): String?` | `ReadableItem.seriesGroupKey(): String?` |
| `ReadableItem.isKavitaSeriesContainer()` / `isStumpSeriesContainer(): Boolean` | `ReadableItem.isSeriesContainer(): Boolean` |
| `kavitaSeriesContainerId(seriesKey)` / `stumpSeriesContainerId(seriesKey): String` | `seriesContainerId(sourceType: SourceType, seriesKey: String): String` |
| `ReadableItem.belongsToKavitaSeries(seriesKey)` / `belongsToStumpSeries(seriesKey): Boolean` | `ReadableItem.belongsToSeries(seriesKey: String): Boolean` |
| `buildKavitaSeriesContainer(seriesKey, issues)` / `buildStumpSeriesContainer(seriesKey, issues): ReadableItem` | `buildSeriesContainer(sourceType: SourceType, seriesKey: String, issues: List<ReadableItem>): ReadableItem` |
| `deriveKavitaSeriesGrouping(kavitaItems)` / `deriveStumpSeriesGrouping(stumpItems): LibrarySeriesGrouping` | `deriveSeriesGrouping(sourceType: SourceType, items: List<ReadableItem>): LibrarySeriesGrouping` |

- `SourceProfile` adds the required public constructor property `seriesGrouping: SeriesGrouping?` (and the
  corresponding generated data-class constructor/copy/component API). Kavita and Stump have a policy;
  Grimmory and Local have null. The generic grouping of an unsupported source returns its original items
  list and an empty issue map; its items have no series key/container status/preference key. Explicit container
  construction/id creation requires a non-null policy.
- Added public `class SeriesGrouping` with an **internal** constructor and four internal properties:
  `containerIdPrefix: String`, `coverUrl: (ReadableItem) -> String?`, `usesRemoteFileId: Boolean`,
  `includesLocations: Boolean`. Added internal `KavitaSeriesGrouping: SeriesGrouping` and
  `StumpSeriesGrouping: SeriesGrouping`. Prefixes are cached `${source.name.lowercase()}:series:` strings.
  Kavita retains derived image URL/fallback and aggregated locations; Stump retains `remoteFileType` as
  container `remoteFileId`, its nonblank `seriesCoverUrl`, and no locations.
- `ReadableItem.comicSeriesPreferenceKey()`, `kavitaCatalogSeriesKey()`,
  `supportsManualReadStatusAction()`, `deriveGridRootsWithMembers()`, `resolveRemoteDownloadActionItems()`
  and `trackedRemoteDownloadItemIds()` retain their signatures and behavior. `kavitaCatalogSeriesKey()`
  remains Kavita-only and still accepts books. Private `kavitaSeriesCoverUrl()` moves unchanged from
  `DomainModels.kt` to `SeriesGrouping.kt`.

State and wiring:

- Public `AppUiState`, `AppActiveRouteSnapshot`, and `LibraryDerivedStateInput` replace public constructor
  properties `selectedKavitaSeriesKey: String?` / `selectedStumpSeriesKey: String?` with
  `selectedSeriesKeys: Map<SourceType, String> = emptyMap()`; their generated constructor/copy/component
  APIs change accordingly. Absent entries represent null; blank strings remain values.
- `AppUiState.selectedKavitaSeriesTitle` / `selectedStumpSeriesTitle` are removed. Added public
  `AppUiState.selectedSeriesTitle(sourceType: SourceType): String?`. The existing public
  `selectedSeriesTitle: String?` property remains and delegates for the selected source. Titles are resolved
  on demand from the keyed selections, keeping the previous one-source catalog scan.
- Internal `LibrarySourceIndex` constructor replaces private `kavitaIssuesBySeriesKey` /
  `stumpIssuesBySeriesKey: Map<String, List<ReadableItem>>` with private
  `issuesBySource: Map<SourceType, Map<String, List<ReadableItem>>>`. Its effectively internal
  `sourceItems(selectedSource, selectedKavitaSeriesKey, selectedStumpSeriesKey)` becomes
  `sourceItems(selectedSource: SourceType, selectedSeriesKeys: Map<SourceType, String>): List<ReadableItem>`.
  Generated constructor/copy/component signatures change; `issueGroupsFor` and other method signatures do not.
- Internal `retainedSeriesKey(seriesKey: String?, seriesSource: SourceType, selectedSource: SourceType,
  items: List<ReadableItem>, hydratedSources: Set<SourceType>, belongsToSeries: (ReadableItem, String) -> Boolean): String?`
  becomes `retainedSeriesKeys(seriesKeys: Map<SourceType, String>, selectedSource: SourceType,
  items: List<ReadableItem>, hydratedSources: Set<SourceType>): Map<SourceType, String>`. It retains only the
  selected source just as before, verifies source plus membership after hydration, and reuses a retained
  one-entry map.
- Public `AppCatalogStateCoordinator.updateLibraryState` removes unused override parameters `themeMode`,
  `selectedKavitaSeriesKey`, `selectedStumpSeriesKey`, and the `topLevel` override parameter. It now takes
  `(currentState: AppUiState, updateState: AppUiStateUpdater, selectedSource: SourceType = currentState.selectedSource,
  selectedItemId: String? = currentState.selectedItemId, activeReader: FormatType? = currentState.activeReader): Unit`.
  Theme, series selections and top-level destination come from `currentState`; the sole top-level override
  caller passes that field in `currentState.copy(...)`. This keeps the changed method below detekt's parameter
  threshold without changing a baseline allowance; `AppViewModel.kt` shrinks by one line.
- Private cache/signature classes `LibraryFilterFacetsCacheKey`, `LibraryDerivedStateCacheKey` (including its
  secondary constructor), `LibraryPresentationViewKey`, and `AppLibraryDerivedStateSignature` replace the
  same two keys with the content-compared map. Both selections still participate in identity. Ordered
  browse keys remain Kavita-only; root/series prefixes and the entire suffix format are unchanged.

Persistence and source-specific remnants:

- `SharedPreferencesAppActiveRouteStore` still writes/reads exactly `selected_kavita_series_key` and
  `selected_stump_series_key`, including empty strings and removal for absent values. Both can coexist.
  No JSON format or preference filename changes. `RemoteSourceConnectionForm` subtracts exactly
  `remoteSource.seriesToCloseOnSync`; Kavita closes Kavita, Stump closes both, Grimmory closes neither.
- Named code remains for the two profile policies, the private Kavita cover-URL rule, and the independent
  `kavitaCatalogSeriesKey`. `CollectionSeries.kt` retains `KavitaSeriesIdPrefix` and explicit Kavita container
  construction for Kavita collections, which may contain book series. `ListsRoute`/`UserListPage` keep their
  Kavita-only collection-series navigation/display guards. `LibraryDerivedStateComputer` keeps the Kavita-only
  ordered-list browse-key guard. Legacy preference constants remain named. Source-owned API implementations,
  test fixture names and explanatory comments retain their source names.
- `AddToListHost` uses generic container recognition within the existing `newListKind` guard. The downloaded
  comic diagnostic gate in `ComicPageSourceCacheController` reads `COMIC_PAGE_STREAMING`, preserving the same
  two eligible sources. No step 4c object-routing changes are made.

Validation and cost:

- Grouping retains its existing map/filter/group/metadata passes and list ordering; no new catalog pass or
  item-list copy. The index groups raw items once and derives each grouping-capable source once. Container
  and browse prefixes are initialized once. Paging, bounded badge resolution, presentation commit timing,
  sorting and memo identity policies are unchanged.
- Existing tests retain all assertions (container assertions retain their original source check). Added
  public test classes `SeriesGroupingTest` (8 test methods), `LibrarySeriesStateTest` (3), and
  `AppActiveRouteStoreTest` (3 plus public `clearPreferences(): Unit` setup); their descriptive zero-argument
  test method names are in the files. Helpers/fixtures in these new files are private.
- Only baseline edit: move `ReturnCount:DomainModels.kt$private fun ReadableItem.kavitaSeriesCoverUrl(): String?`
  to `ReturnCount:SeriesGrouping.kt$private fun ReadableItem.kavitaSeriesCoverUrl(): String?`. No new suppression
  or finding. No lint/design baseline edits.
- Touched hotspots shrink: `AppViewModel.kt` 1039 → 1038, `AppLibraryStateRecomputeCoordinator.kt` 407 → 405,
  `AppReaderCoordinator.kt` 528 → 509. Other listed hotspots are unchanged.
- Static import/call-site audit and `git diff --check` pass. No known unresolved compile symbol or signature
  issue from source review. Build/tests/detekt/lint are **not run** and remain the reviewing agent's gate.

### Step 4a (server facts)

- Added `core/model/.../core/model/SourceProfiles.kt`: `data class SourceProfile` (19 required properties:
  `displayName`, `startChoiceLine`, `defaultServerUrl`, `defaultBackupServerUrl`, `capabilities`,
  `remoteStreamFormats`, `downloadFormats`, `supportsManualReadStatus`, `epubHasPrintedPageCount`, `filterPanels`,
  `localJournalWriteSyncState`, `remoteReadingSessionSyncState`, `libraryGridPagesFromDatabase`,
  `libraryRecomputeOffMain`, `libraryShelvesFromDatabase`, `newListKind`, `sharedListsTitle`,
  `sharedListsUsePromotedCount`, `emptyListsTitle`), `enum class SourceListKind { ReadingList, Shelf }`, and
  `val SourceType.profile`. The one `when` over servers for these facts is there; `SourceProfilesTest` pins every value.
- Two journal facts stay separate because they differ today: a journal write on Kavita starts DIRTY, a recorded
  Kavita reading session starts CLEAN (Grimmory: DIRTY both; Stump and Local: CLEAN both).
- `SourceCapability` moved from `source:core` to `core:model`, package `com.example.unifiedreader` unchanged.
  `RemoteSource.capabilities` now defaults to `sourceType.profile.capabilities`; the three servers' overrides are gone.
- The six `Default{Kavita,Stump,Grimmory}{,Backup}ServerUrl` constants moved from `feature:settings`
  `SettingsScreen.kt` to `SourceProfiles.kt` (same names, values, visibility).
- `LibraryFilterPanels.kt`: panel lists became `AllLibraryFilterPanels` (public; Grimmory's, and the order lists
  spanning sources use), `ComicLibraryFilterPanels`, `LocalLibraryFilterPanels` (internal);
  `availableLibraryFilterPanels(source)` reads the profile.
- `AddToListHost(grimmoryConnected: Boolean, kavitaConnected: Boolean, …)` → `AddToListHost(connectedSources:
  Set<SourceType>, …)`. The Lists helpers (`connectedListServers`, `newListServers`, `magicShelfServers`, shelf
  names), auto refresh, smart-list save, the Kavita-only DB paging and off-main recompute, reader and download
  formats, manual read status and printed page counts read the profile or a capability. The default selected
  source is `SourceType.entries.first()` instead of a literal `KAVITA` (same value).

### Guard

No files moved. In `core/database/.../entity/RemoteCatalogEntityMappers.kt`, these public extensions change from
`toDomain(): T` to `toDomainOrNull(): T?` (null for a source type this build does not know): `LibraryEntity` and
`RemoteLibraryCacheEntity` (`T = Library`), `ReadableItemEntity`, `ReadableItemLibraryEntity`,
`LibraryGridRootEntity` and `LibraryMemberBadgeProjection` (`T = ReadableItem`). Callers use `mapNotNull` or a
null lookup (`app/…/RemoteCatalogRepositories.kt`, `feature/journal/…/JournalStore.kt` for its catalog input only,
the Kavita test fixture). New internal `const val KNOWN_CATALOG_SOURCE_TYPES_SQL` in
`core/database/.../dao/CatalogSourceTypes.kt`, pinned to `SourceType.entries` by a test: adding a `SourceType`
(BookOrbit) fails that test until the constant lists it. It filters only `RemoteCatalogDao.countGridRoots()` and
`getMemberItemIds(rootId)`, the queries not already limited to one bound source; no query signature changed and
`LibraryFilteredGridRootsQuery.kt` is unchanged. New `core:database` test `RemoteCatalogSourceGuardTest` (six
tests). Journal history, downloads and server shelves keep their own fallbacks (see "Open questions").

No files moved. In `core/database/.../entity/RemoteCatalogEntityMappers.kt`, these public extensions change
from `toDomain(): T` to `toDomainOrNull(): T?`: `LibraryEntity` and `RemoteLibraryCacheEntity` (`T = Library`),
`ReadableItemEntity`, `ReadableItemLibraryEntity`, `LibraryGridRootEntity` and `LibraryMemberBadgeProjection`
(`T = ReadableItem`). Added internal `const val KNOWN_CATALOG_SOURCE_TYPES_SQL: String` in
`core/database/.../dao/CatalogSourceTypes.kt`; it is the Room-compatible SQL allowlist. No DAO, query-builder,
repository or interface signature changes. Only mapper callers changed in app, journal's catalog input, and
the Kavita test fixture; journal history's fallback is unchanged. New test class `RemoteCatalogSourceGuardTest`
contains setup/teardown and six tests; all its supporting fixture functions are private. `ios/` is untouched.

Filled in per step. Each entry: old path → new path, and every public or internal signature that changed.

### Step 1 (contract)

What it is: `source:core` holds `RemoteSource` (non-generic; Hilt map value), `TypedRemoteSource<Request, Session>`
(each server's typed base; binds the typed preparation to its execution, no casts), `RemoteSourcePreparation`
(`Invalid`, `MissingSession`, `Ready` with `request`, `activeConnection`, `executeConnect`, `executeSync`),
`SourceCapability` and the map key `RemoteSourceKey(SourceType)`. `app` has one concrete
`RemoteSourceConnectionController` built per source by `RemoteSourceConnectionControllerFactory`; the form events
live in `RemoteSourceConnectionForm`. `RemoteSourcesModule` binds the three sources `@IntoMap`.

Capabilities (pinned by `RemoteSourcesContractTest`): all three `BOOK_DESCRIPTIONS`, `PROGRESS_SYNC`; Kavita and
Stump `LIBRARY_LIST`, `COMIC_PAGE_STREAMING`; Kavita and Grimmory `FAST_SYNC`, `JOURNAL_SESSION_PUSH`; Kavita only
`SERVER_COLLECTIONS`, `READING_LISTS`, `WANT_TO_READ`; Grimmory only `SERVER_SHELVES`, `SMART_SHELVES`.
`LIBRARY_LIST` is the only one read so far (it switches on the library-list cache the Kavita and Stump controllers
were given before).

Per-server policy now on the contract: `libraryRefreshAction` (Kavita and Grimmory refresh in place with
`FastSync`, Stump with `Sync`), `seriesToCloseOnSync` (Kavita closes the Kavita series, Stump closes both, Grimmory
none: the old `withoutOpenSeries` overrides), `progressAfter` (Stump overrides), `syncingMessage` and
`missingSessionMessage` (Kavita's fast-sync wording).

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `T` = `app/src/test/java/com/example/unifiedreader/`,
`S` = `source/core/src/main/java/com/example/unifiedreader/`, `D` = `data/repository/src/main/kotlin/com/example/unifiedreader/`.
Every moved file keeps package `com.example.unifiedreader`.

Moved or renamed:

- `A/SourceSyncResults.kt` → `S/SourceSyncResults.kt`
- `A/SourceSessionContracts.kt` → `D/SourceSessionContracts.kt`
- `A/AppKavitaRemoteSourceController.kt` → `A/AppKavitaRemoteSource.kt` (now `AppKavitaRemoteSource : TypedRemoteSource`)
- `A/AppStumpRemoteSourceController.kt` → `A/AppStumpRemoteSource.kt`
- `A/AppGrimmoryRemoteSourceController.kt` → `A/AppGrimmoryRemoteSource.kt`

New: `source/core/build.gradle.kts`, `source/core/lint-baseline.xml` (empty form), `S/RemoteSource.kt`,
`S/RemoteSourceKey.kt`, `S/RemoteSourcePreparation.kt`, `S/SourceCapability.kt`, `S/TypedRemoteSource.kt`,
`source/core/src/test/.../TypedRemoteSourceTest.kt`, `A/RemoteSourceConnectionControllerFactory.kt`,
`A/RemoteSourceConnectionForm.kt`, `A/RemoteSourceLibraryLists.kt` (extracted unchanged from the controller file),
`A/RemoteSourcesModule.kt`, `T/RemoteSourceConnectionControllerTest.kt`, `T/RemoteSourceConnectionLifecycleTest.kt`,
`T/RemoteSourceTestFixture.kt`, `T/RemoteSourcesContractTest.kt`.

Changed: `settings.gradle.kts`, `app/build.gradle.kts`, `A/AppRemoteSourcesCoordinator.kt`,
`A/RemoteSourceConnectionController.kt`, `app/src/sharedTest/.../AppViewModelTestSupport.kt`.

Signatures:

- `AppRemoteSourcesCoordinator` constructor: `Map<SourceType, @JvmSuppressWildcards RemoteSource>` and
  `RemoteSourceConnectionControllerFactory` instead of the three controllers. Every public method keeps its
  signature (one-line delegation until step 2).
- `RemoteSourceConnectionController<Request, Session>` (abstract, generic) → `RemoteSourceConnectionController`
  (concrete, non-generic), constructor `(RemoteSource, RemoteCoverController, SourceSyncTimeStore,
  RemoteSourceLibraryLists)`; `refresh(…, inPlace)` and `fastRefresh(…, preserveLibraryContext)` now live on it;
  `sync` is private. Its five form methods (`onDisplayNameChanged`, `onBaseUrlChanged`, `onBackupBaseUrlChanged`,
  `onUsernameChanged`, `onPasswordChanged`) moved to `RemoteSourceConnectionForm`, same parameters.
- The abstract members `prepareConnect`, `prepareRefresh`, `executeConnect`, `executeSync` moved to the contract;
  typed hooks are `prepareConnectRequest`, `prepareRefreshRequest`, `executeConnectRequest`, `executeSyncRequest`
  on `TypedRemoteSource`. `withoutOpenSeries` → `seriesToCloseOnSync`.
- Each `App…RemoteSource` constructor takes only its coordinator and credential store.
- `internal` → public, otherwise unchanged: `SourceSyncProgress`, `SourceSyncPreparation`,
  `SourceSyncExecutionResult`, `SourceConnectExecutionResult`; `SourceSessionStore<T>.activeSessionFor(ReadableItem)`,
  `StoredSourceSession.matchesServerIdentity(String, String?, String)`, `configuredBaseUrlCandidates()`,
  `baseUrlCandidates()`, `List<ReadableItem>.forSource(SourceType)`.


### Step 2 (keyed state)

`AppUiState`'s `kavitaConnection`, `stumpConnection`, `grimmoryConnection` → one
`connections: Map<SourceType, RemoteSourceConnectionUiState>` (default: one entry per remote source, built as the old
defaults). New internal helpers in `A/AppConnectionState.kt`: `AppUiState.connection(source)` (entry or the
source's default), `AppUiState.withConnection(source, connection)` (no-op for `LOCAL`),
`AppUiState.orderedRemoteConnections()` (Kavita, Stump, Grimmory, by `SourceType.entries`).

Display orders are unchanged and now written out where they differ from that: Settings lists Kavita, Grimmory, Stump
(`SourceStartRoute.kt`, `rememberSourceSettingsEntries`); smart lists offer Grimmory, Kavita, Stump, then this
device (`ListsRoute.kt`, `smartListSources`); the rail and drawer follow `serverSessions` (Kavita, Stump, Grimmory,
then the user's saved order). Step 4 should decide where a display order lives (the contract, or one list in `app`).

Keyed methods, same in `AppViewModel` and `AppRemoteSourcesCoordinator`, each with `source: SourceType` added first
and every other parameter unchanged (`{X}` = Kavita, Stump, Grimmory):

| Old | New |
|---|---|
| `on{X}DisplayNameChanged` | `onServerDisplayNameChanged(source, …)` |
| `on{X}BaseUrlChanged` | `onServerBaseUrlChanged(source, …)` |
| `on{X}BackupBaseUrlChanged` | `onServerBackupBaseUrlChanged(source, …)` |
| `on{X}UsernameChanged` | `onServerUsernameChanged(source, …)` |
| `on{X}PasswordChanged` | `onServerPasswordChanged(source, …)` |
| `connect{X}Server` | `connectServer(source, …)` |
| `refresh{X}Library` | `refreshServerLibrary(source, …)` (Settings' full sync) |
| `fastSyncKavitaLibrary` | `fastSyncServerLibrary(source, …)` |

`AppUiState`'s constructor and `copy` lose the three parameters and gain `connections`. Nothing about connections is
persisted from `AppUiState`; the encrypted per-server stores are untouched. No `feature:*` API changed: `app` call
sites adapt (`{ viewModel.onServerBaseUrlChanged(SourceType.KAVITA, it) }`).

Files: new `A/AppConnectionState.kt`, `T/AppConnectionStateTest.kt`, `T/RemoteSourceConnectionFormTest.kt`; changed
`A/AppCoverPreloadController.kt`, `A/AppLibraryRefreshState.kt`, `A/AppNavigationStateBridge.kt`,
`A/AppRemoteSourcesCoordinator.kt`, `A/AppUiState.kt`, `A/AppViewModel.kt`, `A/LibraryRoute.kt`, `A/ListsRoute.kt`,
`A/RemoteSourceConnectionForm.kt`, `A/SourceStartRoute.kt`, `A/UnifiedReaderScaffold.kt` and five test files. Nothing
moved or renamed.

### Step 3a (shared pieces down)

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `D` = `data/repository/src/main/kotlin/com/example/unifiedreader/`,
`S` = `source/core/src/main/java/com/example/unifiedreader/`, `C` = `feature/reader-comics/src/main/java/com/example/unifiedreader/`,
`L` = `feature/library/src/main/java/com/example/unifiedreader/`. Packages unchanged.

Whole files moved:

| Old → new | Why there |
|---|---|
| `A/EncryptedCredentialStore.kt` → `D/` | shared credential persistence |
| `A/EncryptedSourceSessionStore.kt` → `D/` | shared encrypted session store |
| `A/RemoteAccessSessionSupport.kt` → `D/` | token renewal, authenticated requests |
| `A/RemoteServerAddressFailover.kt` → `D/` | address failover |
| `A/TokenRefresh.kt` → `D/` | token renewal |
| `A/RemoteSourceConnectivityPolicy.kt` → `D/` | connectivity policy |
| `A/ServerBaseUrlValidation.kt` → `D/` | URL validation |
| `A/DownloadedRemoteComicCacheInvalidationDispatcher.kt` → `S/` | download and reader integration |
| `A/RemoteCoordinatorSupport.kt` → `S/` | coordination contracts |
| `A/RemoteCoverDataSource.kt` → `S/` | server cover contract |
| `A/SourceCoverRepository.kt` → `S/` | shared cover repository base |
| `A/RemoteCoverVariants.kt` → `S/` | library-to-covers adapter |
| `A/PendingProgressPush.kt` → `S/` | progress-push contract |
| `A/ProgressPushPlan.kt` → `S/` | progress-push execution |
| `A/RemoteDocumentDownloadRepository.kt` → `S/` | shared download base |
| `A/ReaderSessionProgressStoreAdapter.kt` → `S/` | reader and progress integration |
| `A/RemoteComicPageSource.kt` → `C/` | remote page-source base (as iOS line 26) |
| `A/ComicPageMemoryCaches.kt` → `C/` | needed by the page-source base |
| `A/ComicPagePrefetchJobs.kt` → `C/` | needed by the page-source base |

Split (new file ← declarations taken from):

| New file | From |
|---|---|
| `D/GrimmoryCredentialCipher.kt` | `GrimmoryCredentialCipher`, `AndroidKeystoreGrimmoryCredentialCipher` from `A/GrimmoryCredentialStore.kt` (used by all three servers; names, key alias, algorithm and format unchanged) |
| `D/RemoteCacheNames.kt` | the shared helpers of `A/GrimmoryCacheHelpers.kt` and the naming helpers of `A/SourceCoverRepository.kt` |
| `S/ReaderProgressEntityCodec.kt` | the progress conversions of `A/ReaderSessionEntityCodec.kt` |
| `S/RemoteSourceConnectionSupport.kt` | `withStoredSession` from `A/AppViewModelSupport.kt` |
| `S/RemoteSourceErrorMessage.kt` | `userFacingMessage` from `A/AppViewModelSupport.kt` |
| `S/ProgressPushWarningMessage.kt` | `progressPushWarningMessage` from `A/AppProgressSyncNoticeController.kt` |
| `C/ReaderMemoryTrimRequest.kt` | three value types from `A/ReaderMemoryTrim.kt` |
| `L/RemoteBookDescriptionSource.kt` | `FetchedDescription`, `RemoteBookDescriptionSource` from `A/BookDescriptionRepository.kt` (the repository stays in `app`) |
| `A/KavitaSessionConversions.kt`, `A/StumpSessionConversions.kt`, `A/GrimmorySessionConversions.kt` | the three `toStoredSession` functions from `A/AppViewModelSupport.kt` (move with their servers in 3b-3d) |

Tests moved unchanged from `app/src/test/…`: `RemoteAccessSessionSupportTest`, `RemoteServerAddressFailoverTest`,
`RemoteSourceConnectivityPolicyTest`, `EncryptedSourceSessionStoreTest` → `data:repository`;
`RemoteCoordinatorSupportTest`, `RemoteDocumentDownloadRepositoryTest` → `source:core`; `ComicPagePrefetchJobsTest` →
`feature:reader-comics`.

Visibility, names and signatures otherwise unchanged:

- `internal` → public: `StoredSessionFields`, `EncryptedCredentialStore`, `Context.credentialPreferences`,
  `AccessTokenStoredSession`, `AccessTokenSessionRequestRunner`, `GrimmoryCredentialCipher`,
  `AndroidKeystoreGrimmoryCredentialCipher`, `RemoteServerAddressResult`, `runWithServerAddressFailover`,
  `runWithStoredSessionAddressFailover`, `isRemoteServerAddressRetryableFailure`, `rethrowIfServerAddressUnreachable`,
  both URL-rewrite functions, `TokenRefreshResult`, `TokenRenewal`, `RefreshingTokens`, `runWithTokenRefresh`,
  `TokenRenewal.run`, `HTTP_WARNING_MESSAGE`, `normalizeServerBaseUrl`, `validateServerBaseUrl`,
  `ServerBaseUrlValidation`, `String.toSafeFileSegment`, `ReadableItem.coverIdentityFileSegment()`,
  `remoteCacheFileName`, `remoteLegacyCacheFileNames`, `RemoteConnectionInput`, `RemoteConnectionInputPreparation`,
  `StoredSessionRefreshInputPreparation`, the backup-address overloads of `refreshedRemoteConnectionState`,
  `prepareRemoteConnectInput`, `persistRemoteSession`, `prepareRemoteRefreshInput`, `connectionSuccessMessage`,
  `LibraryCoverImageVariant.toCoverAssetVariant`, `PendingProgressPush`, `ReaderProgressSnapshot.newerServerCopy`,
  `ProgressPushPlan`, `pushDirtyProgress`, `ReadingProgressEntity.toSnapshot`, `ReaderProgressSnapshot.toEntity`,
  `RemoteSourceConnectionUiState.withStoredSession`, `Throwable.userFacingMessage`, `progressPushWarningMessage`,
  `ComicPageMemoryCaches`, `ComicPagePrefetchJobs`.
- `SourceCoverRepository`'s constructor and its abstract `coverCacheFileName`, `legacyCoverCacheFileNames`,
  `downloadCover`: `internal` → `protected`.
- `AccessTokenSessionRequestRunner.isUnauthorized`, `renewEarlyIfDue`, `refreshSessionAfterUnauthorized`: private →
  `@PublishedApi internal` (the public inline `run` needs them).

New module dependencies: `data:repository` → `core:network`; `feature:reader-comics` → `data:repository`;
`source:core` → `core:database`, `feature:library`, `feature:library-covers`, `feature:reader-core`,
`feature:reader-comics`, `feature:downloads` (as the iOS `AppCore` sits above the features). Test-only:
Robolectric and androidx test core for `data:repository` and `source:core`.

Still in `app` on purpose: `BookDescriptionRepository` (injects the concrete servers' description sources), the app
state helpers, notices, the Android memory-trim policy, the reader-session preference conversions.

### Step 3b (Stump)

New module `source:stump` (`com.example.unifiedreader.source.stump`), Android library with the new
`yabai.android.hilt` convention plugin (`build-logic/convention/.../AndroidHiltConventionPlugin.kt`: applies KSP and
Hilt; registered in `build-logic/convention/build.gradle.kts` and `gradle/libs.versions.toml`). Depends on
`source:core`, `data:stump`, `data:repository`, `core:common`, `core:model`, `feature:library-covers`,
`feature:reader-core`, `feature:reader-comics`, `feature:settings`. Only `app` depends on it.

Moved byte for byte from `app/src/main/java/com/example/unifiedreader/` to
`source/stump/src/main/java/com/example/unifiedreader/` (package unchanged): `AppStumpCoordinator.kt`,
`AppStumpRemoteSource.kt`, `SharedPreferencesStumpCredentialStore.kt`, `StumpAuthHelpers.kt`,
`StumpCatalogSyncService.kt`, `StumpContentRepository.kt`, `StumpCoverRepository.kt`, `StumpPageSource.kt`,
`StumpProgressSyncDiagnostics.kt`, `StumpProgressSyncService.kt`, `StumpProgressSyncSupport.kt`,
`StumpSessionContracts.kt`, `StumpSessionConversions.kt`.

Split from `A/RemoteSourceConnectivityStartupCoordinator.kt`: `StumpRemoteSourceHealthCheck` →
`source/stump/…/StumpRemoteSourceHealthCheck.kt`; `RemoteSourceHealthCheck`, `RemoteSourceHealthCheckResult`,
`RemoteSourceConnectivityProbeResult` → `source/core/…/RemoteSourceHealthCheck.kt` (unchanged).

Hilt: new `StumpSourceModule` (`SingletonComponent`) holds the six former `AppModule.provideStump…` providers
(same parameters, returns, scopes), a new `provideStumpRemoteSourceHealthCheck(StumpApiFactory,
StumpCredentialStore)`, and the `@IntoMap @RemoteSourceKey(SourceType.STUMP)` binding that was in
`RemoteSourcesModule`. `AppModule.provideRemoteSourceHealthChecks` now takes `stumpHealthCheck:
StumpRemoteSourceHealthCheck` instead of `stumpApiFactory` and `stumpCredentialStore`. Providers that combine
servers (health-check, download-source and progress-sync lists, the composite page source,
`BookDescriptionRepository`) stay in `app`. No declaration changed name, signature or visibility.

Tests moved to `source/stump/src/test/…`: `AppStumpCoordinatorTest`, `StumpAuthHelpersTest`,
`StumpCatalogSyncServiceTest`, `StumpCoverRepositoryTest`, `StumpCredentialStoreTest`, `StumpPageSourceTest`,
`StumpProgressSyncSupportTest` (31 cases); new `StumpTestSupport.kt` copies `FakeStumpCatalogSyncer`,
`FakeStumpCredentialStore` and `sampleItem` (the originals stay for `app` tests). `RemoteSourcesContractTest` now
reads the server bindings from every module that has them.

### Step 3c (Grimmory)

New Android library `source:grimmory`, namespace `com.example.unifiedreader.source.grimmory`, using
`yabai.android.library` and `yabai.android.hilt`, following `source:stump`. Only `app` depends on it.

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `G` =
`source/grimmory/src/main/java/com/example/unifiedreader/`; test files move between the corresponding
`src/test/java/com/example/unifiedreader/` directories. All Kotlin packages remain `com.example.unifiedreader`.

Whole files moved `A/<name>` → `G/<name>`:

- `AppGrimmoryCoordinator.kt`, `AppGrimmoryRemoteSource.kt`, `GrimmoryAuthHelpers.kt`,
  `GrimmoryBookDescriptionSource.kt`, `GrimmoryCacheHelpers.kt`, `GrimmoryCatalogSyncService.kt`,
  `GrimmoryCatalogSyncUploads.kt`, `GrimmoryContentRepository.kt`, `GrimmoryCoverRepository.kt`,
  `GrimmoryCredentialStore.kt`, `GrimmoryJournalSessionClientAdapter.kt`, `GrimmoryMagicShelfClientAdapter.kt`,
  `GrimmoryProgressSyncService.kt`, `GrimmoryProgressSyncSupport.kt`, `GrimmorySessionConversions.kt`,
  `GrimmoryShelfClientAdapter.kt`, `GrimmorySingleServerSupport.kt`, `GrimmorySyncSteps.kt`.
- `RemoteDocumentReadCache.kt`: despite the generic name, it only supports Grimmory EPUB/PDF documents;
  its app consumers still inject it.

Split unchanged: `GrimmoryRemoteSourceHealthCheck` from `A/RemoteSourceConnectivityStartupCoordinator.kt` →
`G/GrimmoryRemoteSourceHealthCheck.kt`. No additional declaration moved to `source:core` or another lower
module, and no new app-state interface was needed. The credential cipher remains in `data:repository`.

Visibility changes: `ReadableItem.grimmoryCacheFileName(extension: String, coverUrl: String? = this.coverUrl): String`
and `ReadableItem.grimmoryLegacyCacheFileNames(extension: String, session: StoredSourceSession? = null): List<String>`
are now public rather than internal, because app's cover backfiller and mixed-source tests call them. Their names,
parameters, defaults and implementations are unchanged. No other moved production declaration changes name,
signature or visibility.

Hilt: new `G/GrimmorySourceModule.kt` (`SingletonComponent`) owns the seven former `AppModule` providers:
`provideGrimmoryCredentialStore`, `provideGrimmoryApiFactory`, `provideGrimmoryCatalogSyncService`,
`provideGrimmoryContentRepository`, `provideGrimmoryContentDataSource`, `provideGrimmoryCoverRepository`,
`provideGrimmoryProgressSyncService`. Parameters, return types, scopes and construction are unchanged; their
owner is now `GrimmorySourceModule.Companion`. The `grimmory(AppGrimmoryRemoteSource): RemoteSource` binding
moves unchanged from `RemoteSourcesModule` with `@IntoMap @RemoteSourceKey(SourceType.GRIMMORY)`.
New unscoped provider `provideGrimmoryRemoteSourceHealthCheck(GrimmoryApiFactory, GrimmoryCredentialStore)`
constructs the extracted health check, as Stump's module does.

`AppModule.provideRemoteSourceHealthChecks` replaces its `grimmoryApiFactory` and `grimmoryCredentialStore`
parameters with `grimmoryHealthCheck: GrimmoryRemoteSourceHealthCheck`; its list remains Kavita, Stump, Grimmory.
The description source, journal adapter, read cache, shelf and magic-shelf adapters already had `@Inject`
constructors in this checkout, rather than explicit providers; they move intact and are processed in the new
module. `AppListsModule` needs no edits: it already takes the adapters by injection. All combined providers,
`BookDescriptionRepository`, journal recording and reader wiring stay in `app`; all list orders are unchanged.

Tests moved unchanged (50 cases): `AppGrimmoryCoordinatorTest.kt`, `GrimmoryCatalogSyncServiceTest.kt`,
`GrimmoryCredentialStoreTest.kt`, `GrimmoryEpubProgressUploadTest.kt`, `GrimmoryProgressSyncServiceTest.kt`,
`RemoteDocumentReadCacheTest.kt`. New `GrimmoryTestSupport.kt` copies only `FakeGrimmoryCatalogSyncer` and
`FakeGrimmoryCredentialStore` from app shared test support; the originals remain for app tests. App's
`RemoteSourcesContractTest` includes `GrimmorySourceModule`. Mixed-source cache-name, startup health-check,
cover, access, download, connection and ViewModel tests remain in app because they also exercise app/Kavita
classes. No assertions changed.

Dependencies: `app` → `source:grimmory`; `source:grimmory` → `source:core`, `data:grimmory`, `data:repository`,
`core:model`, `core:ui-components` (the existing `appCount` formatter), `feature:library`, `feature:library-covers`,
`feature:reader-core`, `feature:downloads`, `feature:lists`, `feature:settings`. Libraries and test libraries follow
Stump: coroutines, Ktor core, Hilt/KSP; JUnit, AndroidX test core, Robolectric and coroutines-test.

Created module build file and baselines; registered in `settings.gradle.kts` and `app/build.gradle.kts`.
Transferred 23 exact detekt entries from app; the lint baseline is the existing empty-file form because none of
the moved files had lint issues. No moved file had a design-ratchet entry. Exact global finding multisets are
unchanged. No files under `ios/` changed. Build, tests, detekt and lint verified by Claude.

### Step 3d (Kavita)

New Android library `source:kavita`, namespace `com.example.unifiedreader.source.kavita`, using
`yabai.android.library` and `yabai.android.hilt`, following `source:stump` and `source:grimmory`.
Only `app` depends on it. No behavior, strings, UI or files under `ios/` changed.

Paths: `A` = `app/src/main/java/com/example/unifiedreader/`, `K` =
`source/kavita/src/main/java/com/example/unifiedreader/`; `AT` =
`app/src/test/java/com/example/unifiedreader/`, `KT` =
`source/kavita/src/test/java/com/example/unifiedreader/`. All Kotlin packages remain `com.example.unifiedreader`.

Whole production files moved byte for byte (Kavita owns these coordinators, session/authentication helpers,
API adapters, catalog/progress synchronization, downloads, covers and comic pages):

| Old path | New path |
|---|---|
| `A/AppKavitaCoordinator.kt` | `K/AppKavitaCoordinator.kt` |
| `A/AppKavitaRemoteSource.kt` | `K/AppKavitaRemoteSource.kt` |
| `A/KavitaAuthHelpers.kt` | `K/KavitaAuthHelpers.kt` |
| `A/KavitaBookDescriptionSource.kt` | `K/KavitaBookDescriptionSource.kt` |
| `A/KavitaCatalogFetch.kt` | `K/KavitaCatalogFetch.kt` |
| `A/KavitaCatalogSyncService.kt` | `K/KavitaCatalogSyncService.kt` |
| `A/KavitaCollectionClientAdapter.kt` | `K/KavitaCollectionClientAdapter.kt` |
| `A/KavitaContentRepository.kt` | `K/KavitaContentRepository.kt` |
| `A/KavitaCoverRepository.kt` | `K/KavitaCoverRepository.kt` |
| `A/KavitaJournalSessionClientAdapter.kt` | `K/KavitaJournalSessionClientAdapter.kt` |
| `A/KavitaPageSource.kt` | `K/KavitaPageSource.kt` |
| `A/KavitaProgressSyncService.kt` | `K/KavitaProgressSyncService.kt` |
| `A/KavitaProgressSyncSupport.kt` | `K/KavitaProgressSyncSupport.kt` |
| `A/KavitaReadingListClientAdapter.kt` | `K/KavitaReadingListClientAdapter.kt` |
| `A/KavitaSeriesMetadataFetch.kt` | `K/KavitaSeriesMetadataFetch.kt` |
| `A/KavitaSessionContracts.kt` | `K/KavitaSessionContracts.kt` |
| `A/KavitaSessionConversions.kt` | `K/KavitaSessionConversions.kt` |
| `A/KavitaSessionSaving.kt` | `K/KavitaSessionSaving.kt` |
| `A/KavitaSyncSteps.kt` | `K/KavitaSyncSteps.kt` |
| `A/KavitaWantToReadAdapter.kt` | `K/KavitaWantToReadAdapter.kt` |
| `A/SharedPreferencesKavitaCredentialStore.kt` | `K/SharedPreferencesKavitaCredentialStore.kt` |

Split unchanged: `KavitaRemoteSourceHealthCheck` from `A/RemoteSourceConnectivityStartupCoordinator.kt` →
`K/KavitaRemoteSourceHealthCheck.kt`. Its constructor, `@Inject`, source key and check implementation are
unchanged. The startup coordinator remains in app; the health-check contract already lives in `source:core`.

Additional-file audit: no other app class qualified as a Kavita-only implementation without app-state
coupling. `A/AppCblImport.kt` stays: it imports a local reading-order list using `AppUiState` and
`AppListsViewModel`, with parsing/matching already in `feature:lists`. `AppListLibraryModes.kt`,
`AppListsCatalogData.kt`, list/reader/library routes and state coordinators remain app composition and state;
`RemoteCatalogRepositories.kt`, cover orchestration and `BookDescriptionRepository.kt` combine sources;
`LocalDocumentSupport.kt` owns local import even where comments mention server format support. No declaration
needed moving to `source:core` or any other lower module, and no new app-state interface was needed.

Created: `source/kavita/build.gradle.kts`, `source/kavita/detekt-baseline.xml`,
`source/kavita/lint-baseline.xml`, `K/KavitaSourceModule.kt`, `K/KavitaRemoteSourceHealthCheck.kt`,
`KT/KavitaTestSupport.kt`. Deleted `A/RemoteSourcesModule.kt` after extracting its last binding.
Also changed: `settings.gradle.kts`, `app/build.gradle.kts`, `app/detekt-baseline.xml`, `A/AppModule.kt`,
`A/AppListsModule.kt`, `A/RemoteSourceConnectivityStartupCoordinator.kt`, `AT/RemoteSourcesContractTest.kt`,
and this plan. No other module's implementation or baseline changed.

For the iOS port — names, signatures, visibility and interfaces:

- No moved production declaration changes name, parameters, defaults, return type or visibility. Existing
  `internal` helpers remain internal to Kavita; shared callees already have usable public/protected APIs.
- Six public provider functions move from `AppModule` to `KavitaSourceModule.Companion`, unchanged:
  `provideKavitaCredentialStore`, `provideKavitaApiFactory`, `provideKavitaCatalogSyncService`,
  `provideKavitaCoverRepository`, `provideKavitaProgressSyncService`, `provideKavitaPageSource`.
- `AppListsModule.provideServerWantToRead(KavitaWantToReadAdapter): ServerWantToRead` →
  `KavitaSourceModule.Companion.provideServerWantToRead(KavitaWantToReadAdapter): ServerWantToRead`.
- `RemoteSourcesModule.kavita(AppKavitaRemoteSource): RemoteSource` →
  `KavitaSourceModule.kavita(AppKavitaRemoteSource): RemoteSource`.
- `AppModule.provideRemoteSourceHealthChecks(kavitaApiFactory: KavitaApiFactory,
  kavitaCredentialStore: KavitaCredentialStore, stumpHealthCheck: StumpRemoteSourceHealthCheck,
  grimmoryHealthCheck: GrimmoryRemoteSourceHealthCheck)` →
  `AppModule.provideRemoteSourceHealthChecks(kavitaHealthCheck: KavitaRemoteSourceHealthCheck,
  stumpHealthCheck: StumpRemoteSourceHealthCheck, grimmoryHealthCheck: GrimmoryRemoteSourceHealthCheck)`.
  Return type remains `List<@JvmSuppressWildcards RemoteSourceHealthCheck>`.
- New public abstract class `KavitaSourceModule` and its companion; new public unscoped provider
  `provideKavitaRemoteSourceHealthCheck(kavitaApiFactory: KavitaApiFactory,
  kavitaCredentialStore: KavitaCredentialStore): KavitaRemoteSourceHealthCheck`.
- No new interface or app implementation of an interface. Test-only helpers are copies with unchanged
  signatures/visibility: `FakeKavitaCatalogSyncer`, `FakeKavitaCredentialStore`, `sampleItem`.

Hilt: `KavitaSourceModule` is installed in `SingletonComponent`. All seven moved providers retain their
construction, scopes and qualifiers; the map binding retains `@Binds @IntoMap
@RemoteSourceKey(SourceType.KAVITA)`. The unscoped health-check provider follows Stump and Grimmory.
Injectable coordinator, remote source, content, descriptions and list/journal adapters retain their existing
constructors and annotations, now processed by the new module's Hilt/KSP plugin.

Combined providers remain in app because they assemble multiple sources: health checks (Kavita, Stump,
Grimmory), progress syncs (Kavita, Stump, Grimmory), download data sources (Grimmory, Kavita, Stump), journal
pushers (Kavita, Grimmory), the composite comic page source and reader wiring. `BookDescriptionRepository`
keeps its injected description sources. `AppListsModule.provideServerListStores` still takes the two Kavita
adapters by injection and builds the list in the same order: Kavita reading lists, Kavita collections,
Grimmory magic shelves, Grimmory shelves. The user-list and preferences stores and `AppListsViewModel` stay
in app. No list order or combined construction changed except injecting the already-constructed health check.

Tests moved byte for byte, 100 `@Test` cases in nine files:

| Old path | New path |
|---|---|
| `AT/AppKavitaCoordinatorTest.kt` | `KT/AppKavitaCoordinatorTest.kt` |
| `AT/KavitaAuthHelpersTest.kt` | `KT/KavitaAuthHelpersTest.kt` |
| `AT/KavitaCatalogSyncServiceTest.kt` | `KT/KavitaCatalogSyncServiceTest.kt` |
| `AT/KavitaCoverRepositoryTest.kt` | `KT/KavitaCoverRepositoryTest.kt` |
| `AT/KavitaCredentialStoreTest.kt` | `KT/KavitaCredentialStoreTest.kt` |
| `AT/KavitaEpubProgressTest.kt` | `KT/KavitaEpubProgressTest.kt` |
| `AT/KavitaPageSourceTest.kt` | `KT/KavitaPageSourceTest.kt` |
| `AT/KavitaProgressSyncSupportTest.kt` | `KT/KavitaProgressSyncSupportTest.kt` |
| `AT/KavitaSyncStepsTest.kt` | `KT/KavitaSyncStepsTest.kt` |

These tests need only Kavita and its lower-module dependencies. New `KT/KavitaTestSupport.kt` copies only
`FakeKavitaCatalogSyncer`, `FakeKavitaCredentialStore` and `sampleItem` from app shared test support; the
originals stay for app tests. `testJwt` moves with `KavitaCatalogSyncServiceTest.kt` and remains available to
`KavitaAuthHelpersTest.kt`. No assertions were changed or deleted.

Tests/fixtures referencing moved types that remain in app:

- `RemoteSourceConnectivityStartupCoordinatorTest.kt`: the app startup coordinator and all three health checks.
- `RemoteCoverControllerTest.kt`, `RemoteCoverPreloaderTest.kt`: app-owned orchestration of all three sources.
- `AppViewModelTest.kt`: app state and ViewModel integration.
- `RemoteSourcesContractTest.kt`: the all-server binding/capability contract; its module list replaces
  `RemoteSourcesModule::class.java` with `KavitaSourceModule::class.java`.
- `RemoteSourceTestFixture.kt` and the connection/lifecycle tests using it: the app-owned connection controller
  and the complete server map. `app/src/sharedTest/.../AppViewModelTestSupport.kt` remains app test support.

New module dependencies: `app` → `source:kavita`; `source:kavita` → `source:core`, `data:kavita`,
`data:repository`, `core:common`, `core:model`, `core:database`, `core:ui-components`, `feature:library`,
`feature:library-covers`, `feature:reader-core`, `feature:reader-comics`, `feature:reader-epub`,
`feature:downloads`, `feature:lists`, `feature:settings`. The EPUB dependency is for the existing public
`epubReadingOrderIndexOf` helper; UI-components supplies `appCount`; journal contracts come from `core:model`.
Libraries follow the sibling source modules: coroutines core, Ktor core, Hilt and KSP; test-only JUnit 4,
AndroidX test core, Robolectric and coroutines-test. No dependency on app or on another server source module.

Baselines: transferred 30 exact existing detekt IDs from app (including moved tests); copied the sibling's
empty lint-baseline form because no moved file has a lint issue. No moved file has a design-ratchet entry,
so the design baselines are untouched. Checked exact global finding multisets before/after: 1,599 detekt
entries and 132 lint issues in this checkout, unchanged.

Validation: compared all 21 production and nine test files byte for byte with HEAD, checked the health-check
extraction and moved provider bodies, traced imports and shared declarations to their owning modules, checked
that only app depends on the new module, and ran `git diff --check`. No known unresolved Kotlin symbol,
visibility or signature issue from source review. Build, Hilt generation, tests, detekt and lint verified by Claude.

## Open questions

- Kavita's collections still name Kavita in shared code (`CollectionSeries`, `UserListPage`, `ListsRoute`,
  `LibraryDerivedStateComputer`): fine while only Kavita has collections; generalise if BookOrbit's collections
  are shown the same way.

- `RemoteSourceConnectionUiState` lives in `feature:settings`, so `source:core` depends on `feature:settings`.
  Acceptable for now; moving the type lower is a later cleanup.
