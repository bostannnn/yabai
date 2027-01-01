**I recommend A — a separate Room table for On hold and Dropped, feeding the existing progress-summary pipeline.** Keep catalogue identity stable across status changes. That removes both the expensive Room read and the reason to rebuild catalogue-dependent state.

The supplied trace supports a **rough target of 400–700 ms** for the library. It does not yet prove that target, particularly for self-filling lists.

I read the three requested documents, the Kotlin implementation and the rejected patch. No files changed, Gradle or network calls.

## 1. Why Room reads 35,402 books

`setAside` is a Kotlin property, **not a database column**.

| Layer | Implementation |
|---|---|
| Domain | `ReadableItem.setAside`, `DomainModels.kt:66–90` |
| Storage | `readable_items.remoteFileType`, also `library_grid_roots.remoteFileType`. `Entities.kt:50–63,178–192` |
| Encoding | Prefix `\|hold\|` or `\|drop\|`, followed by the file type and optional BookOrbit series descriptor. `RemoteSeriesStorage.kt:8–46` |
| Write | Read descriptors by ID, skip unchanged values, partially update both tables in one transaction. `ReadingStatusDao.kt:16–45` |
| Observation | `observeLibraryItems()` selects the entire library projection, ordered by `title COLLATE NOCASE`. `RemoteCatalogDao.kt:53–57`, `LibraryItemSelect.kt:3–44` |
| Publication | Map every entity and assign the resulting list to `itemsState`. `RemoteCatalogRepositories.kt:191–202` |

Room invalidates observable queries at **table granularity**. One changed descriptor invalidates the entire query. The projection includes metadata JSON and the first 512 characters of descriptions. There is no title-order index (`Entities.kt:50–54`).

### Other writers

| Source | Catalogue writes |
|---|---|
| Kavita | Full sync replaces the source. Fast sync applies changed series and removals. `KavitaCatalogSyncService.kt:145–165,220–258` |
| Grimmory | Both sync and refresh compare stored rows and write differences. Progress reconciliation also updates set-aside status. `GrimmoryCatalogSyncService.kt:162–180`, `GrimmoryProgressSyncService.kt:47`, `GrimmoryProgressSyncSupport.kt:60–75` |
| BookOrbit | Full sync writes differences. Light refresh upserts changed cards and reordered siblings. Regrouping changes descriptors. Reading pulls and uploads also change status. `BookOrbitCatalogSyncService.kt:68–76,165–215`, `OrbitLightCatalog.kt:61–75`, `BookOrbitReadingStatusWriter.kt:38–40`, `BookOrbitProgressUploads.kt:94,269–278` |

The common write boundary is `RemoteCatalogSyncSupport.kt:73–120` and `RemoteCatalogDao.kt:325–335,382–446`. A real catalogue change can additionally rebuild affected grid roots, facets and memberships.

All three sources support automatic refresh. The selected connected source is checked **two seconds after the library becomes visible**, with a **15-minute minimum interval** since sync or attempted refresh. Manual sync and reading reconciliation are additional triggers. There is no simultaneous three-server polling loop.

`UnifiedReaderRoute.kt:401–418`, `AppLibraryAutoRefreshCoordinator.kt:9–47`, `SourceProfiles.kt:74,110,145`.

### What the tablet actually measured

| Interval | Time | Includes |
|---|---:|---|
| Tap → DAO return | 65 ms | Server, local write, callback |
| DAO return → entities delivered | **2,371 ms** | Invalidation, scheduling, SQLite execution/sort, cursor reads, entity construction, delivery |
| Entities → domain objects | **262 ms** | Descriptor decoding, metadata decoding, `ReadableItem` allocation |
| Mapping → snapshot comparison | 18 ms | StateFlow publication, combination, dispatch |
| Snapshot comparison → derived start | **2,078 ms** | Section 2 |
| Derived compute | 333 ms | Index, projection, facets, ordering, badges |
| Publish | 11 ms | Presentation merge and publication |
| **Total** | **5,138 ms** | Tap → library publication |

`AppCatalogPerf.kt:45–61` starts timing **after Room has returned the entity list**. `LibraryStatusPerf.kt:52–58,83–88` records DAO completion.

There is no measurement separating SQLite from cursor-to-entity conversion. Assigning either a specific share of those 2,371 ms would be speculation.

## 2. What happens in the second gap

`13.774 − 333 ms − 11.363 = 2,078 ms`.

`snapshotMs=0.05` measures the equality check alone. Almost all snapshot construction follows that log.

| Step | Work | Needed for status alone? |
|---|---|---|
| `ObserveAppCatalogSnapshotsUseCase.kt:66–115,155` | Sample progress/session maps. Compare catalogue and imports. Changed `setAside` makes equality fail. | Sample current reader inputs. |
| `AppLibraryStateAssembler.kt:129–181,210–225` | Concatenate catalogue and imports. Load cached availability even with `includeRemoteItemLocalState=false`. | No structural rebuild. |
| `RemoteItemLocalStateCache.kt:76–93,132–158` | Group remote books by source/library, build ID and series sets, read preferences, parse JSON and intersect cached sets. | No. |
| `AppProgressSummaries.kt:17–55` | Visit every book, look up progress and sessions, derive page/percent/CFI summaries, attach status, create status-only summaries. | Changed books, plus any changed reader inputs. |
| `AppLibraryStateAssembler.kt:235–247`, `AppUiState.kt:289–325` | Materialize item, availability, library, active and known-ID sets. Several catalogue passes. Scope cache keys on list identity. | No. |
| `AppCatalogStateCoordinator.kt:77–94,196–204` | Reconcile intervening imports, resolve scopes, prune missing cover requests. `RemoteCoverController.kt:293–302` scans tracked cover keys. | Preserve import reconciliation. No cover pruning for identical membership. |
| `AppCatalogStateCoordinator.kt:95–171` | Compare scope sets, retain/intersect downloaded IDs, merge cached availability, retain series selection, update state and request another scan. | No availability rebuild or series validation. |
| `AppLibraryStateRecomputeCoordinator.kt:112–169,319–364` | Compare derived and shelves signatures, pause warmup, choose immediate or asynchronous projection. New item-list identity invalidates both signatures. | Yes, for changed summaries. |
| `AppLibraryPendingRecompute.kt:35–76,94–128` | Cancel superseded work, launch, dispatch to Default, acquire shared computer mutex, construct derived input. | Yes, but measure contention. |

`retainedSeriesKeys` can scan all items when a series is selected (`AppActiveRouteStateBridge.kt:68–80`). On this landing screen it returns immediately.

**There is no fixed two-second recompute delay.** A cancelled CPU computation can still own the mutex. The 250 ms delay belongs to speculative warmup (`AppLibraryPresentationWarmup.kt:47–74,85`).

### Missing measurements

Add one operation-correlated line per pass with these intervals:

- Room invalidation → query start → first row → last row/entity list → collector. Use a diagnostic cursor/materialization benchmark and Perfetto to separate SQLite activity from Kotlin allocation. Room's SQL callback alone cannot give query duration.
- `concatMs`, `cacheScopesMs`, `cacheLoadMs`, `summariesMs`, `snapshotScopesMs`.
- `collectorWaitMs`, `importsMs`, `coverPruneMs`, `availabilityMergeMs`, `stateTransformMs`.
- `scheduleWaitMs`, `defaultWaitMs`, `computerMutexWaitMs`, `derivedInputMs`, including cancelled passes.
- `shelfResolveMs`, `shelvesComputeMs`, `listsComputeMs`, `listsPublishedMs`, first presented frame.

Two important timing details:

- The 569 ms availability scan started around `13.440`. It overlaps derived compute. Subtracting it from the 5,138 ms would double-count time.
- The 41 ms shelves query completed **366 ms after publication**. It cannot be the awaited shelf query of that publication. Warmup can issue another query. Log source, pass ID and foreground/preparation explicitly.

BookOrbit uses database shelves even when the grid is unpaged (`SourceProfiles.kt:163–165`, `AppLibraryShelvesInputResolver.kt:29–42`).

## 3. Where each status comes from

| Status | Storage and change path |
|---|---|
| Not started | Missing progress, explicit unread reset or just-started position. Manual reset saves dirty 0% progress and clears the reader position. |
| In progress | An unfinished saved position. Selecting it manually means **resume a held/dropped book** through the server and clear `setAside`. Requires an existing started position. |
| Finished | `isFinished`, or eligible fraction-based completion. BookOrbit disables fraction inference. Manual finish saves dirty 100% progress. |
| On hold / Dropped | Server-confirmed catalogue descriptor overrides the saved position, which remains available for resume. |

`Entities.kt:269–280`, `LibraryProgress.kt:5–35`, `LibrarySupport.kt:53–60`, `AppProgressSummaries.kt:22–60`, `LibraryStatusScope.kt:35–61`.

### Readers

The bridge between the two representations is `AppProgressSummaries.kt:48–55`. It copies `item.setAside` into the progress summary, including a zero-position summary when necessary.

| Input | Readers, with line numbers |
|---|---|
| Catalogue status directly | `AppLibraryReadStatusController.kt:57–65,93`; `LibraryStatusScope.kt:22–26,48–50`; `LibraryGridCoverCard.kt:70`; `LibraryPileModel.kt:103`; `AppLibraryProgressRefreshCoordinator.kt:80–87` |
| Reader persistence and server reconciliation | `RoomReaderSessionStore.kt:132`; `BookOrbitReadingStatusWriter.kt:38–40`; `BookOrbitProgressUploads.kt:94,273–277`; `GrimmoryProgressSyncService.kt:47`; `GrimmoryProgressSyncSupport.kt:49,60–75`; `GrimmoryDtos.kt:360` |
| Summary construction for bounded lookups | `AppLibraryShelvesInputResolver.kt:32–41`; `AppPagedWindowBadgeResolver.kt:50–62`; `AppSeriesStackResolver.kt:25–33,42–51`; `AppReaderNextItemResolver.kt:20–37` |
| Pile and shelves | `LibraryShelvesStateComputer.kt:42–75`; `LibraryPileEntries.kt:33–45`; `LibraryPileModel.kt:103–119,163` |
| Series and grid status | `LibraryVisibleProjection.kt:75–101`; `LibraryWindowBadges.kt:145–148`; `LibrarySeriesNext.kt:22–39`; `LibrarySeriesRead.kt:35–40`; `LibraryProgress.kt:26–35` |
| Filtering and counts | `LibraryBrowseItems.kt:23–33`; `LibraryDerivedStateComputer.kt:170–193`; `LibraryFilters.kt:135,232`; `ContextualFacetTally.kt:44`; `LibraryView.kt:90–130`; `LibraryGridHeading.kt:74–98`; `LibraryFilterSections.kt:41–64` |
| Search, cover and control | `LibrarySearchResults.kt:163,244–249`; `RecentSearchCovers.kt:73`; `StatusByline.kt:21`; `LibraryGridCoverCard.kt:70`; `LibraryStatusPicker.kt:34–64`; `AppReadingStatus.kt:38–63` |
| Lists | `SmartLists.kt:67–75,134–146`; `ListRules.kt:152`; `SmartListRuleSheets.kt:209`; `ListNarrowing.kt:42–90`; `FinishedBooks.kt:43`; `UserListBooks.kt:80`; `UserListHeader.kt:192` |

Some readers intentionally use underlying completion rather than effective status. Examples include next-unread selection, unread downloads and completed-series progress (`LibrarySeriesContinuationResolver.kt:146–156`, `LibrarySeriesDownloads.kt:31`, `LibraryDerivedStateComputer.kt:230–237`). Preserve that distinction.

### How fast are Finished and Not started?

For an **ordinary book**, the path is already much shorter:

1. `ApplyReadStatusChangeUseCase.kt:30–58` saves dirty progress immediately.
2. `RoomReaderSessionStore.kt:113–155` updates the in-memory map and persists asynchronously.
3. Journal writes finish, then `AppLibraryReadStatusController.kt:78–112` invokes the callback.
4. `AppViewModel.kt:687–698` calls `refreshProgress()`.
5. `AppLibraryProgressRefreshCoordinator.kt:30–53` rebuilds summaries, updates the library and requests availability.

Writing `reading_progress` does **not** invalidate `observeLibraryItems()`. It can invalidate progress-dependent paging queries (`RemoteCatalogDao.kt:155–172`).

The upload debounce of 1,500 ms is separate from local presentation (`AppPendingProgressFlushCoordinator.kt:88,256`).

**Estimated ordinary finish/reset latency:** several hundred milliseconds plus journal, summary, scheduling and shelves time. There is no supplied tablet measurement for these operations. The 333 ms is a useful reference, and the unchanged catalogue can reuse its source index.

**Finishing or resetting a held/dropped book takes the expensive path too.** Server confirmation clears the descriptor before applying ordinary progress (`AppLibraryReadStatusController.kt:57–65,93–101`). Expect the same approximately five-second catalogue tail today.

## 4. Options for eliminating the Room read

Sizes below are rough production Kotlin/SQL estimates, excluding tests and generated schemas.

| Option | Room | Size | Likely result |
|---|---|---:|---|
| **A. Separate sparse status table** | v40 | 350–600 lines | Removes the full read and permits stable catalogue identity. |
| B. Ordered repository reducer | v39 | 180–320 lines | Faster foreground publication. Full read and background contention remain. |
| C. Narrow change observation | v39 with strict writer guarantees, otherwise v40 | 300–550 lines | Potentially faster. More correctness obligations than A. |

### A. Separate status table — recommended

Add `reading_set_aside(itemId PRIMARY KEY, status)` containing only held or dropped books. Absence means no override.

**Database**

- New entity and migration file. Register v40 and the migration in `UnifiedReaderDatabase.kt:74–82,1029`, extracting existing declarations so the hotspot shrinks.
- Migration copies supported prefixes from `readable_items`, strips them from books and roots, preserves raw file types, nulls and `|series1|` suffixes. The book row supplies the authoritative migrated status.
- Replace `ReadingStatusDao.kt:21–44` with transactional upsert/delete and a sparse observable query. Retain source eligibility, batching and unchanged-write suppression.
- Remove descriptor status encoding from `RemoteSeriesStorage.kt:12–46` and `RemoteCatalogEntityMappers.kt:60–69,113–130,147–154,207–220`.
- Keep the wide catalogue observation independent of the status table. Joining it into that observable query recreates the problem.

**Sync**

- Extend `RemoteCatalogWriter.kt:16–29,55–64` and `RemoteCatalogRefreshPlan.kt:13–35` to distinguish structural changes from authoritative status changes.
- Apply both in the same catalogue transaction, including deletion cleanup. A status-only delta must bypass catalogue upserts and grid rebuilds.
- BookOrbit full/light and Grimmory full/refresh supply explicit status updates. Preserve the difference between absent server information and an explicit clear. Reordered siblings must not replay old statuses.
- Kavita keeps its existing structural writes and never creates overrides.
- Update bounded lookups, reader saves, uploads and paged badge resolution to obtain current overrides. Remove stale `item.setAside` fallbacks from presentation paths once the separate map is authoritative.

**Ordering risks:** an old sync response arriving after an accepted PATCH, a deleted book reappearing, or separate catalogue/status emissions temporarily describing different snapshots. Serialize conflicting source writes or revalidate stale responses against the server. Publish compatible snapshots through one repository owner. A database transaction alone does not make independently collected flows atomic.

The existing Grimmory concurrent-refresh problem is documented in `BOOKORBIT_PLAN.md:1378`.

**Tests:** migration and exported `40.json`, both prefixes, null type, grouped series, untouched Kavita and progress, removal/re-addition, unchanged sync, status-only sync, all projections, zero wide queries on status mutation.

Extend `UnifiedReaderDatabaseSchemaTest.kt:95–145` and `BookOrbitPagingTest.kt:36–55`. Follow `CLAUDE.md:169–172`; its v37 wording is stale, the implementation is v39.

I would keep overrides out of `reading_progress`. A held book can have no position. Progress gets replaced, cleared and uploaded independently. Combining them creates unnecessary preservation rules.

### B. Ordered publication

Extract a `CatalogPublicationReducer` from `RemoteCatalogRepositories.kt:175–305`. Route observation, hydration, startup seeds and accepted bounded reads through it.

- Assign a generation **before** asynchronous reads. Advance it for every authoritative Room result, including an equal result, before StateFlow conflation.
- Reject patches based on an obsolete generation. Re-read when ordering is ambiguous. Protect against an old full read completing after a newer patch too.
- Never treat arrival order or a mutex alone as database commit order.

Test `old preview read → newer equal Room result → delayed preview`, the reverse ordering, overlapping patches, deletion, hydration and cancelled reads.

This addresses the rejected CAS at `/tmp/yabai-fix/p/s1-rejected.patch:270–280`. It still spends approximately 2.63 seconds rereading and mapping books. **It fails the background-work objective.**

### C. Cheap observation

A narrow `SELECT id, remoteFileType` still invalidates on catalogue writes. Removing the status column from the existing wide SELECT also leaves table-level invalidation intact.

A viable implementation needs a reliable structural change signal, plus bounded ID reads (`RemoteCatalogDao.kt:62–66`). Every replacement, delta, removal and regroup must participate. The existing `updatedAtEpochMillis` is insufficient because partial descriptor updates bypass it.

A durable change log with transactional revisions, deletions and a full-read fallback would work. It requires handling missed/coalesced invalidations, restart, revision gaps, title reordering and concurrent syncs. Test each against a fresh full query.

I would choose A before building that infrastructure.

## 5. Removing snapshot and availability work safely

**Use separate inputs for books, reading state and files.**

| Reuse when structural inputs are unchanged | Always preserve |
|---|---|
| Combined book list, scope IDs, cache scopes, cover membership, retained series, source index, structural ordering | Current progress/session inputs, server overrides, changed summaries, series status, pile, counts, active filters, smart-list membership |
| Known downloads and availability | File completion, deletion, replacement, account/path changes, unknown state and failed-scan retry |

The existing source index already keys on catalogue identity (`LibraryDerivedStateComputer.kt:149–167,314–325`). A separate status map lets that cache work naturally.

Keep the existing coherent presentation commit. `LibraryVisibleProjection.kt:16–40` and `LibraryDerivedStateComputer.kt:80–124` must see the same effective summaries as shelves. Never publish a patched pile beside old counts.

**Progress freshness is independent.** Keep `refreshAfterSyncs()` at sync completion and on late catalogue delivery (`AppLibraryProgressRefreshCoordinator.kt:64–87`). If a status sample captured older progress, resample current inputs before applying it or discard and recompute. Validate against the reducer's latest state, including pending presentations. Preserve the existing stale-refresh guard.

**Availability is independent too.** Remove unconditional download refresh from successful progress refresh (`AppLibraryProgressRefreshCoordinator.kt:53`) once explicit file-change triggers cover it. Preserve initial scans, actual file changes, completion merging, deletion ordering and retry (`AppCatalogStateCoordinator.kt:176–189,206–295,321–345`).

`RemoteDocumentDownloadRepository.kt:89–107` lists files and can walk the entire input once per source. A status change supplies no reason to do that.

**Lists need a separate measurement.** `AppListsCatalogData.kt:68–83,108–120` starts asynchronous work from published UI state. `SmartLists.kt:84–96,134–146` filters the full pool and sorts matches for each smart list. If necessary, reuse structural lookup maps and recompute affected rules, preserving ordering and limits. Measure the actual membership publication.

## 6. Release-sized sequence

These are forecasts for the supplied single-book trace, not benchmark results.

| Stage | Independently releasable job | Expected tap → library | Required tests |
|---|---|---:|---|
| 0 | Add missing timings and work counters. Measure hold, resume, finish and reset separately. | 5.14 s | Operation attribution, coalescing, cancelled passes. Both race regressions below. |
| 1 | Separate progress refresh from unnecessary file scans. Preserve explicit file refreshes. | ~5.1 s for hold | `AppCatalogDownloadRaceTest.kt:35–163`, failed-scan retry, deletion, replacement, completion during sync. |
| 2 | Introduce an explicit structural catalogue plus effective status map at the snapshot boundary, still decoded from v39 rows. Reuse unchanged scopes and availability. Keep progress freshness checks. | **~3.0–3.5 s** if most of the second gap disappears | Equivalent output to full rebuild, no extra cache/cover/file work, imports, same-ID file changes, late progress. |
| 3 | Move sync planning to explicit status deltas while retaining v39 storage behind the DAO. | Similar to stage 2 | All three sources, omitted versus cleared status, partial sync and stale server responses. |
| 4 | Migrate to v40 and switch observation/storage to the sparse table. | **~0.4–0.7 s** | Migration, persistence, no wide SELECT or root rewrite, cold start, bounded badges, mixed sync/status transactions. |
| 5 | Optimize lists and remaining derived work only where tablet timings require it. | **<1 s including lists**, acceptance target | Pile/count/filter/series agreement, smart-list sorting and limits, Finished/Stalled, paged and unpaged presentation. |

Stage 2's optimistic arithmetic is `5,138 − 2,078 = 3,060 ms`. Stage 4 removes another `2,371 + 262 ms`, leaving **427 ms** before replacement work and any unmeasured list cost. Stage 0 determines how much of that subtraction is realistic.

### Two mandatory race tests

1. **Equal final Room result.** Start with A, suspend a bounded read of B, restore A in Room and deliver it, then release B. Assert repository and presentation remain A indefinitely, without another emission.
2. **Late catalogue after sync.** Capture a status-only snapshot with progress P0. Complete sync with P1 and run its refresh. Deliver the delayed snapshot. Assert the new status and P1 both survive, including while a derived projection is pending.

Extend `AppLibraryProgressRefreshCoordinatorTest.kt:24–35,90–110`, `AppCatalogSnapshotWorkTest.kt:161–219` and `AppOnlineReadStatusTest.kt:99–122,180–230`.

For each release, use the same tablet, library and sort, warm and idle, then repeat during sync. Record median and p95 tap-to-coherent-frame and tap-to-list-membership, plus wide-query, catalogue-pass and availability-scan counts over the following ten seconds. Require zero status-caused wide reads and full file scans in the final design.

Keep new behaviour in `core:database`, `data:repository`, source owners and the existing feature modules. Extract collaborators where necessary. No net growth in the hotspots listed in `ARCHITECTURE_RULES.md:262–281`.

## 7. Recommendation in five lines

1. Measure the unaccounted 2,078 ms and list completion first.
2. Separate file refresh from progress refresh, retaining every real file-change trigger.
3. Keep catalogue identity stable and project server-confirmed overrides through progress summaries.
4. Ship the sparse v40 table with migration, writer parity and race tests.
5. Reject preview publication, weak-reference list subclasses, blanket sync-refresh suppression and a second optimistic presentation pipeline.