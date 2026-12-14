# Parity checklist: servers, database, domain model and background work

First pass from a read-only survey of the Android code on 2026-12-06. It may be wrong or incomplete in places:
the slice that ports an area re-reads the owning Kotlin module and corrects this file. Tick a line only when it
is verified on the phone. `(inferred)` marks what the survey did not read directly.

**Stump is removed (2026-12-11, line 63).** The servers are Kavita and Grimmory. Lines below that name Stump are kept as written: read "Kavita/Stump" as Kavita, and a Stump-only line is void. A stored Stump row (catalog, download, shelf, journal, preference) is hidden and kept on disk by the unknown-source guard, with no crash.

Paths are relative to the repo root. `app/…` is short for `app/src/main/java/com/example/unifiedreader/`. Everything below was read in the code unless marked (inferred).

## 1. Server sources

**Shared plumbing (all three)**
- **HTTP client:** `core/network/.../NetworkModule.kt`. Ktor on OkHttp, connect timeout 2 s, socket timeout 5 s (sized for LAN). Per-request overrides: Kavita reader metadata 30 s, page images 45 s, chapter download 120 s.
  iOS (2026-12-08): `CoreNetwork.buildHttpClient` maps the socket timeout only; URLSession has no connect timeout (accepted deviation, `IOS_PORT_PLAN.md` Decisions). The per-request overrides belong to the data slices.
- **JSON:** `LenientJson` ignores unknown keys, and a missing field decodes as null.
- **Timestamps:** `core/model/.../ServerTimestamps.kt` is the one parser for all servers. It accepts an ISO instant, an offset time, or a zoneless local time (read as UTC).
- **Same-origin guard:** `core/network/SameOriginUrls.kt`. Credentials are only sent to URLs with the same scheme, host and port as the base URL.
  iOS (2026-12-08): ported; 384 Kotlin-generated cases pass.
- **Address failover:** `app/RemoteServerAddressFailover.kt`.
  iOS (2026-12-08, slice 22): ported into `DataRepository` with the asset-URL rewriting; the 7 Kotlin tests pass. A cancelled task stops the failover instead of trying the next address.
  - Candidates, in order: `activeBaseUrl`, then `baseUrl`, then `backupBaseUrl`.
  - It moves to the next address only on a retryable network failure (IOException or a timeout in the cause chain; `core/network/NetworkFailureClassification.kt`).
    iOS (2026-12-08): the IOException test maps to an explicit URLError/POSIX/Cocoa table in `NetworkFailureClassification.swift`.
  - The address that answered is saved back as `activeBaseUrl`.
  - Push loops rethrow an "unreachable" error so the whole loop moves to the next address.
  - Known asset URLs are rewritten to the active address. Patterns: Kavita `/api/Image/series-cover|chapter-cover`, Stump `/(media|series)/{id}/thumbnail`, Grimmory `/api/v1/media/book/{id}/thumbnail`.
- **Token refresh:** `app/TokenRefresh.kt` (`runWithTokenRefresh`, `RefreshingTokens`). On the source's 401 exception it refreshes once, retries once, and carries the new tokens forward to be saved.
- **Catalog write:** `data/repository/.../RemoteCatalogSyncSupport.kt` (`finalizeRemoteCatalogSync`), in this order:
  1. Write the catalog. Either replace it whole (`replaceSourceCatalog`), or with `writeOnlyChanges` compute a row diff with `planRemoteCatalogRefresh` (`RemoteCatalogRefreshPlan.kt`). Rows are compared on every column except `updatedAtEpochMillis`; a null diff writes nothing.
  2. Clear local progress for items that disappeared.
  3. Apply remote progress (rules below).
  4. Push dirty progress.
- **Pull/conflict rule:** `data/repository/.../RemoteProgressSyncPolicy.kt` (`decideRemoteProgressSync`), checked in this order:
  1. A source hook `localRefinesRemote` returning true → keep local.
  2. Remote is null → keep local, unless `missingRemoteClearsLocal`. In that case a CLEAN local is cleared, and a dirty local is cleared only if `remoteClearOverridesLocal` (every source passes false).
  3. No local → apply remote.
  4. Remote has no timestamp → keep local.
  5. Otherwise newest wins. A non-CLEAN local only loses if remote is newer by more than 2 minutes (`PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS`).
- **Push:** `app/ProgressPushPlan.kt` and `app/PendingProgressPush.kt`.
  - Takes every DIRTY or FAILED snapshot, oldest first.
  - Before each push it GETs the server copy. If that copy is newer by the rule above, the push becomes `ServerNewer` and the server copy replaces local.
  - Writes back use compare-and-swap (`replaceProgressIfCurrent`), so a newer local save is never overwritten.
  - On failure the snapshot is marked FAILED.
  - A successful explicit unread reset is deleted locally.
  - 2026-12-12 (slice 29): the push run, the plans, the settlement and the book-end hold are ported into `AppCore`
    (`pushDirtyProgress`, `ProgressPushPlan`, `PendingProgressPush`, `heldAtBookEnd`); the servers' plans are lines 40 and 41.
- **Long syncs** (Kavita, Grimmory) run off the main thread and relay progress steps through a channel (`offCallerThread`).

### Kavita (`data/kavita/.../KavitaApi.kt`, `KavitaSessionRenewal.kt`, `app/KavitaCatalogSyncService.kt`, `app/KavitaCatalogFetch.kt`, `app/KavitaAuthHelpers.kt`, `app/KavitaProgressSyncService.kt`, `app/KavitaProgressSyncSupport.kt`, `app/KavitaSeriesMetadataFetch.kt`)

- iOS (2026-12-12, slice 39): session, auth, connect, full and fast catalog sync, series metadata, the sync steps and
  `KavitaProgressSyncSupport` are ported into the new target `AppKavita` (from `source/kavita/`); 62 Kotlin tests ported
  (5 adapted), 19 added. The session is a Keychain item (`unified_reader_kavita_credentials`, extra field `api_key`). A
  cancelled request (`URLError.cancelled`) counts as cancellation at every catch, as Kotlin's `CancellationException`
  does.
- iOS (2026-12-12, slice 40): the coordinator, the remote source, the health check, progress sync, content
  downloads, pages (chapter dimensions cached per server address), covers, descriptions, the list, want-to-read and
  journal adapters are ported into `AppKavita`; 40 Kotlin tests ported (18 adapted), 21 added. One accepted deviation:
  chapter dimensions that arrive after `clear()` are dropped (Decisions). The Hilt module is line 45's wiring.

**Auth**
- `POST api/Account/login` returns access token, refresh token and apiKey.
- `POST api/Account/refresh-token` with `{token, refreshToken}`.
- Fallback: `POST api/Plugin/authenticate?apiKey=&pluginName=yabai`.
- `renewSession` tries the refresh token first, then the API key. If both fail it throws the refresh error.
- Proactive renewal: the JWT is decoded (`exp`, `iat`/`nbf`) and renewed once it is past half its life, or 1 day before `exp` when there is no `iat`.
- `KavitaRunTokens` renews behind a mutex. A 401 renews and retries once. `onSessionRenewed` saves new tokens immediately.
- Requests send a Bearer token. Images and downloads also send header `x-api-key` and query `apiKey=`.

**Endpoints**

| Purpose | Endpoint |
|---|---|
| Libraries | `GET api/Library/libraries` |
| Current user id | `GET api/Account` |
| All series in one call | `POST api/Series/all-v2?PageNumber=0&PageSize=10000&context=1` (body: empty FilterV2) |
| Fast-sync change markers | `POST api/Series/recently-updated-series` |
| Chapters of a series (= items) | `GET api/Series/series-detail?seriesId` |
| Supplemental chapter info | `GET api/Reader/chapter-info?chapterId&includeDimensions`, at most 50 per series |
| Series genres/tags/people/summary | `GET api/Series/metadata?seriesId`, concurrency 6, run before fingerprints |
| Book page details | `GET api/Chapter/chapter-detail-plus` |
| Progress | `GET api/Reader/get-progress`, `POST api/Reader/progress` with `{libraryId, seriesId, volumeId, chapterId, pageNum, lastModifiedUtc}` |
| Journal | `POST api/Rating/chapter` (0–5), `POST`/`DELETE api/Review/chapter`, `GET api/Review/all?userId`, `GET api/Stats/reading-history?Libraries=&PageSize=10000` |
| Media | `GET api/Reader/image?chapterId&page`, `GET api/Reader/thumbnail?pageNum`, `GET api/Download/chapter` (streamed to file) |
| Covers | `api/Image/series-cover?seriesId=&apiKey=`, `api/Image/chapter-cover?chapterId=&apiKey=` |

Lists (`KavitaListsApi.kt`, `KavitaCollectionsApi.kt`):
- Reading lists: `api/ReadingList/lists|items|create|update|update-by-chapter|delete-item|update-position`, `DELETE api/ReadingList`.
- Want to read: `api/want-to-read/add-series|remove-series`.
- Collections: `api/Collection`, `api/Series/series-by-collection`, `api/Collection/update|update-series`.

**Catalog sync**
- Full `sync()` (Settings): libraries → series → metadata → one series-detail call per series, serially (concurrency 1) → replace the catalog whole → apply progress → push → pull the journal cache (failure ignored) → push the journal.
- Sync groups (`remote_catalog_sync_groups`): one per series, `groupId = "kavita:library:{lib}::{seriesId}"`. The fingerprint is versioned (`v4`) and joined with `\u001F`/`\u001E`. It covers id, library, title, format, pages, added date, last-chapter date, cover URL with apiKey stripped, and the sorted people/genre/tag/language lists. It adds `read,{pagesRead},{latestReadDate}` only when pagesRead > 0, plus the recently-updated marker.
- `fastSync()` is the library "Refresh" and the auto refresh:
  - Refetches series-detail only for series whose fingerprint changed or that are new.
  - Removes groups and items that are gone.
  - Writes with `applySourceCatalogDelta`.
  - Without recently-updated markers it fails and asks for a full sync.
  - `pullUnchangedProgressDuringFastSync` and `pullJournalDuringFastSync` exist but nothing in the app sets them true (inferred from grep).

**Progress mapping**
- Remote `pageNum <= 0` means unread (no progress). `pageNum >= pageCount` means finished.
- For EPUB, `pageNum` is the reading-order (chapter) index. Push converts the CFI locator to a chapter index, or estimates it from the percent.
- `kavitaLocalRefinesRemote` keeps the exact local spot when the remote is "unread" while local is on page 0, or the remote is in the same EPUB chapter.
- A pull through `syncItem` uses `missingRemoteClearsLocal = true`.
- An unread reset is pushed as page 0.
- If the item carries no ids, the push first asks `chapter-info` to build the update.
- With a whole-catalog push, a dirty item missing from the catalog is settled CLEAN locally. A subset flush leaves it alone.

### Grimmory (`data/grimmory/.../GrimmoryApi.kt`, `GrimmoryShelvesApi.kt`, `GrimmoryMagicShelvesApi.kt`, `GrimmoryProgressParsing.kt`, `GrimmoryJournalSyncSupport.kt`, `GrimmoryJournalPullScope.kt`, `GrimmoryCatalogMetadataEnrichment.kt`, `app/GrimmoryCatalogSyncService.kt`, `app/GrimmoryCatalogSyncUploads.kt`, `app/GrimmoryProgressSyncSupport.kt`, `app/GrimmoryAuthHelpers.kt`)

- iOS (2026-12-12, slice 41): the whole app side of Grimmory (`source/grimmory/`) is ported into the new target
  `AppGrimmory`: session (Keychain item `unified_reader_grimmory_credentials`), catalog sync and uploads, progress sync,
  the read cache, content, covers, descriptions, shelves, magic shelves, journal, the coordinator, the remote source and
  the health check; 51 Kotlin tests ported (17 adapted), 29 added. The Hilt module is line 45's wiring.

**Auth**
- `POST api/v1/auth/login` returns access token, refresh token and `isDefaultPassword`.
- `POST api/v1/auth/refresh {refreshToken}`.
- Bearer token on requests. Covers send the token as query `?token=`.
- A stored session must have a refresh token.

**Endpoints**

| Purpose | Endpoint |
|---|---|
| Libraries | `GET api/v1/libraries` |
| Whole catalog | `GET api/v1/books?withDescription=true&stripForListView=true` (about 3 MB per 2,000 books) |
| One book | `GET api/v1/books/{id}?withDescription=false/true` (`/libraries/{id}/book` also exists) |
| Progress | `POST api/v1/books/progress`, `POST api/v1/books/reset-progress?type=BOOKLORE` (body `[id]`) |
| Personal rating | `PUT api/v1/books/personal-rating`, `POST .../reset-personal-rating` |
| Reading sessions | `GET api/v1/reading-sessions/book/{id}` (paged, at most 1,000 pages), `POST api/v1/reading-sessions` |
| Notes | `GET/POST/PUT/DELETE api/v2/book-notes…`, `GET api/v1/notebook/export` |
| File | `GET api/v1/books/{id}/content?bookType=` |
| Cover | `api/v1/media/book/{id}/cover?v={coverUpdatedOn}` |
| Shelves | `api/v1/shelves`, `/{id}/books`, `POST api/v1/books/shelves`, `api/v1/users/me` |
| Magic shelves | `api/magic-shelves`, `api/v1/app/books/ids` |

**Catalog sync**
- Always fetches the whole list. Both `sync` and `refresh` use `writeOnlyChanges = true`.
- Up to 256 books with journal-relevant state but no genres are enriched through `GET books/{id}`.
- Only the fetch takes part in address failover. After the catalog is saved, the uploads (progress push → journal pull → journal push) run with their own failover. Their failures never fail the sync.
- Refresh vs sync: refresh pulls reading history only for books read since the last pull (`grimmoryJournalPullScope`), or skips the pull when nothing changed.

**Progress mapping**
- Uses `lastReadTime`. `dateFinished` wins unless `readStatus` says it is not READ (a reread).
- PDF/CBX pages are one-based on the server; local pages are zero-based.
- An EPUB CFI value of `"0"` means unread.
- On push, an EPUB position is sent as a real `epubcfi(...)` only. Otherwise it sends href plus a within-chapter percent.
- A comic's percent is (page + 1) / count.
- An unread reset uses the reset endpoint.

**Journal push**
- Rating is sent as 1–10.
- The review is stored as a v2 book note with a reserved title and CFI (`GRIMMORY_UNIFIED_READER_REVIEW_*`).

### Stump (`data/stump/.../StumpApi.kt`, `StumpDtos.kt`, `StumpGraphQlResponseHandling.kt`, `data/repository/.../StumpPartialCatalogFetchSupport.kt`, `app/StumpCatalogSyncService.kt`, `app/StumpProgressSyncSupport.kt`, `app/StumpAuthHelpers.kt`)

- **Base URL:** a trailing `/api` or `/api/vN` is stripped. REST lives at `/api/v2`, GraphQL at `/api/graphql`.
- **Auth:**
  - `POST api/v2/auth/login?create_session=false&generate_token=true`.
  - Refresh: `POST api/v2/auth/refresh-token` with `Authorization: Bearer {refreshToken}`.
  - A 401, or an error body containing "unauthorized", counts as unauthorized.
  - A GraphQL error counts as unauthorized by its message (several phrases) or its extension code, but only if
    its message is not blank (corrected 2026-12-08, slice 6).
- **GraphQL:**
  - `libraries(pagination:{none:{unpaginated:true}})`.
  - `series(filter:{libraryId:{eq}})`.
  - `seriesById` returns media with metadata, tags, `readProgress{page, percentageCompleted, updatedAt}` and `readHistory{completedAt}`; partial data is allowed.
  - `mediaById` for progress.
  - Mutations `updateMediaProgress(input:{paged:{page}})` (one-based) and `markMediaAsComplete`.
- **REST:** `media/{id}/page/{n}` (one-based), `media/{id}/thumbnail`, `series/{id}/thumbnail`, `media/{id}/file`.
- **iOS:** the API client is ported (`DataStump`, 2026-12-08; every request checked byte for byte against
  Kotlin fixtures). Catalog sync, progress push and auth helpers are queue lines 7, 22 and 42.
- **Catalog sync:** always full (all series, series-detail concurrency 6).
  - Keeps only CBZ/CBR.
  - Partial recovery: if a series fails or is incomplete, its cached items are preserved, explicit-unread resets are dropped for incomplete series, and a warning is returned.
  - No delta and no auto refresh.
- **Progress:**
  - A completion newer than the active progress means finished. Percent ≥ 0.999 also means finished.
  - Finished is pushed as paged progress at the last page.
  - An explicit unread reset is settled locally only and never pushed (the mutations are "unreliable"). Manual read-status actions are disabled for Stump (`supportsManualReadStatusAction`).

## 2. Local library

- **Repository:** `app/LocalDocumentRepository.kt`, `LocalDocumentStore.kt`, `LocalDocumentImportProbe.kt`, `LocalDocumentSupport.kt`, `ArchiveComicPageSource.kt`, `ComicArchiveCodecs.kt` (CBR uses junrar), `LocalCoverCache.kt`, `ImportedItemDeletionService.kt`, `AppCblImport.kt`.
- **Import:** takes a SAF URI and holds a persistable permission. The probe validates the archive, parses ComicInfo or EPUB OPF, and lists pages. Page entries skip `__MACOSX/` and dot-files; extensions are png, jpeg, jpg, webp, gif, avif, bmp, heic.
- **IDs:** `"{comic|document}-{hex(uri.toString().hashCode())}"`. sourceType LOCAL, libraryId `local-imports`. Re-importing the same URI keeps `addedAt`.
- **Storage:** records persist in `imported_comic_archives` (despite the name, it also holds EPUB/PDF): uri, display name, metadata, page entry names JSON, cover file name, summary. Local items are not in `readable_items`. (Corrected by slice 23: `CompositeCatalogRepository` in `app/RemoteCatalogRepositories.kt` merges only the sample catalog, whose items are empty and whose libraries include `local-imports`, with the remote catalog; it does not merge local items.)
- iOS (2026-12-10, slice 27): ported into `DataLocal`. Import copies the file into the app's Documents folder (shown in
  the Files app) instead of holding a URI permission; `documentUri` stores the copy's name relative to that folder and
  the id hashes that name, so a same-bytes re-import keeps the id and `addedAt`, and a different file with the same
  name gets `<stem> (2).<ext>` and its own item. Removing an imported item deletes the copy. Not ticked: nothing
  calls it yet (lines 33, 36, 45) and nothing ran on the phone.
- **Legacy migration:** a one-time copy from SharedPreferences (`ImportedComicArchiveBootstrapper.kt`, `ReaderStateBootstrapper.kt`, `BootstrapSupport.kt`). Not needed on iOS.
- **Remote item IDs:** `"{source}:item:{remoteId}"`; libraries `"{source}:library:{id}"`; series containers `kavita:series:{lib::seriesId}` and `stump:series:…`.
  - Kavita: remoteId = chapterId, remoteFileId = volumeId, remoteFileType = seriesId.
  - Stump: remoteId = mediaId, remoteFileType = seriesId.
  - Grimmory: remoteId = bookId, remoteFileId = primary file id, remoteFileType = bookType.
- **Downloaded file name:** `filesDir/{dir}/{id}-{remoteFileId}.{ext}` (`app/RemoteDocumentDownloadRepository.kt`). Grimmory's read cache is `cacheDir/grimmory-reader-documents` (`RemoteDocumentReadCache.kt`).

## 3. Database (Room v37, `core/database/.../UnifiedReaderDatabase.kt`, schema `core/database/schemas/.../37.json`, file `unified-reader.db`)

Ported 2026-12-08 (slice 4) into `CoreDatabase` on GRDB 7.12.1: every table, index and query below, the rebuilds and
the 900 chunking, checked by the ported Kotlin tests, a schema parity test and the review's probes. Not yet wired:
the file location (`unified-reader.db` on Android) and the full Paging 3 behaviour beyond limit/offset pages.

**Tables**

| Table | Purpose |
|---|---|
| `libraries` | Each source's libraries |
| `remote_library_cache_entries` | Library picker cache, PK (sourceType, baseUrl, username, libraryId) |
| `readable_items` | The remote catalog, flattened book/comic metadata (list columns stored as JSON), `updatedAtEpochMillis`; indexed on libraryId and sourceType |
| `remote_catalog_sync_groups` | Kavita fast-sync fingerprints, PK (sourceType, groupId) |
| `reading_progress` | One per item: locator, finished flag, `isExplicitUnreadReset`, `syncState`, updatedAt. This is the queue of pending pushes |
| `reader_session_state` | Per-item page, pageCount, direction, fit, spread, preferences JSON |
| `imported_comic_archives` | Local imports |
| `download_queue_entries` | Download jobs (encoded item lists, status); indexed on status and createdAt |
| `journal_reading_events`, `journal_reading_sessions`, `item_journal_entries` | Reading journal (rating 1–10, review, remote ids, syncState); indexed on (sourceType, syncState) for the dirty queries |
| `item_details` | Descriptions fetched on demand, kept apart so a sync does not wipe them |
| `user_lists`, `user_list_entries`, `finished_lists` | On-device lists (Want to read, custom, smart lists via `smartFilter`); entries keep a display snapshot |
| `server_lists`, `server_list_items` | Offline copy of Kavita reading lists/collections and Grimmory shelves/magic shelves (`rules` JSON); orderMode and hideFinished stay local |
| `library_tag_choices` | Per-device place/time classification of tags |
| `list_preferences`, `list_settings` | Pin, hide, last opened; key/value settings |

**Projection tables for library paging** (`RemoteCatalogDao.kt`, derivation in `core/model/.../LibrarySeriesRoots.kt` and `LibraryRootFacets.kt`)
- `library_grid_roots` is the grid's root set: standalone items plus one synthetic series container per series key (Kavita and Stump; Grimmory and Local roots are the items themselves). Description is truncated to 512 characters. Precomputed `sortTitleKey`, `sortAuthorKey`, `sortSeriesKey` (trimmed and lowercased, `librarySortIndexKey` in `LibraryFilters.kt`).
- `library_root_facets` holds rows (rootId, dimension, value) for FORMAT, LIBRARY, AUTHOR, SERIES, PUBLISHER, GENRE, TAG, LANGUAGE. File location stays a runtime value.
- `library_root_members` maps rootId to member itemIds.
- **Rebuild, inside the catalog write transaction:**
  - `replaceSourceCatalog` rebuilds the whole source.
  - `applySourceCatalogDelta` first records the affected libraryIds, including the libraries items lived in before the write, then rebuilds only those libraries. A series never spans libraries.
  - `rebuildAllGridRootsIfEmpty` runs at launch.
  - Bind lists are chunked at 900.
- **Queries a port must keep:**
  - Paging by sort key plus `title COLLATE NOCASE`.
  - DATE_ADDED ordered by `addedAt DESC`.
  - LAST_READ: LEFT JOIN of MAX(progress.updatedAt) per root, excluding unread resets, nulls last.
  - Alphabet rail buckets: `substr(sortKey,1,1)`, COUNT, grouped.
  - Filtered paging: one `EXISTS` on facets per active dimension (`LibraryFilteredGridRootsQuery.kt`).
  - Shelves input: items sharing a root with any progressed item.
  - Window badge projection by rootIds.
  - Room re-runs queries when their observed tables change; GRDB `ValueObservation` over whole tables plays that role (ported).

## 4. Domain model (`core/model/…`)

- **Core types** (`DomainModels.kt`):
  - Enums `SourceType`, `FormatType`, `ReadableItemKind`, `LocatorType` (PAGE, CFI, PERCENT), `SyncState` (CLEAN, DIRTY, SYNCING, FAILED, LOCAL_ONLY).
  - `Library`, `ReadableItem`, `ReadingProgress`.
  - Series key and container helpers, `supportsManualReadStatusAction`.
- **Metadata:** `ItemMetadata.kt` (`BookMetadata`, `ComicMetadata`, `facetMetadata`).
- **Progress contract:** `progress/ProgressSyncStore.kt` (`ProgressSyncSnapshot`, CAS `replaceProgressIfCurrent`). It is implemented by `ReaderSessionStore` in feature:reader-core through `app/ReaderSessionProgressStoreAdapter.kt`; that implementation was not read.
- **Library browsing:**
  - `LibraryFilters.kt`: `LibraryFilterState` (formats, libraries, file locations, statuses, page range, authors/series/publishers/genres/tags/languages/places/times/moods) and `LibrarySortMode` (DATE_ADDED, LAST_READ, AUTHOR, TITLE, SERIES, ISSUE_COUNT, PAGES).
  - Also `LibraryRootFacets`, `LibraryFilterFacetCounts`, `LibraryTagKinds`/`LibraryPlaceCountries` (tag → place/era), `LibraryAlphabetRail`, `LibrarySearchMatches`, `LibraryPageFilter`, `LibraryBrowse`.
- **Lists and journal:** `ListRules.kt` (smart-list and magic-shelf rule model), `journal/JournalModels.kt` (events, sessions, entries, `JournalRepository`), `SourceConnectivityState`.

## 5. App-level orchestration

**Startup**
- `AppStartupInitializer.kt` runs once behind a mutex: local document bootstrap → reader state bootstrap → `remoteDownloadQueueController.ensureScheduled`.
- `AppViewModel` init:
  - `checkConfiguredSources()`.
  - Restore settings, browse state and the cold-start view.
  - Seed shelves from the DB once progress has loaded.
  - `rebuildGridRootsIfEmpty`.
  - `observeDirtyProgress`, `observeNewConnections`, `retryAfterHydration`, `observeCatalog`.
- **Startup probe:** the health checks (Kavita `getLibraries`, then renew on 401; Stump and Grimmory refresh tokens) only run if `consumeStartupProbeBudget()` is true. Its default is false and only a test overrides it, so no probe runs at launch in production. Reachability starts as Unknown (inferred from code; verify).
- iOS (2026-12-12, slice 35): the startup initializer (download recovery only; the legacy bootstraps are not ported),
  the state hydrator (startup tasks, then remote, local and reader hydration, joined in that order), the startup
  connectivity coordinator over `RemoteSourceHealthCheck` (budget, parallel probes, Offline versus source error), the
  new-network reset and the keyed connection controller and form are ported into `AppCore`. The Kavita and Grimmory
  health checks are ported in lines 40 and 41. Not wired until lines 38 and 46.

**Connectivity** (`RemoteSourceConnectivityPolicy.kt`)
- Per-source state: Unknown, Checking, Online, Offline.
- Progress sync, cover fetch and download scheduling need Online. Reader content may also run when Unknown.
- A retryable failure marks the source Offline; any other result marks it Online.
- Online is set by a successful sync, reader content or a progress pull before open (`AppReaderCoordinator.kt`).
- iOS (2026-12-08, slice 22): `RemoteSourceConnectivityPolicy` ported into `DataRepository`, every gate tested over all sources and states. The network monitor is `NWPathMonitor`; its network identity is a hash of the first interface and the gateways (accepted deviation, `IOS_PORT_PLAN.md` Decisions).

**Automatic work**
- **Dirty-progress flush** (`AppPendingProgressFlushCoordinator.kt`):
  - Combines progress, journal state, catalog, reachability and catalog readiness, with a 1.5 s debounce.
  - Holds back a book still open at its end.
  - Gated by `AppRemoteArtifactAutoFlushPolicy.kt`: per source and per fingerprint of pending keys, a 15 s throttle and a 60 s backoff after a failure. A source is not retried with the same fingerprint after success.
  - Calls `FlushPendingRemoteArtifactsUseCase` (`data/repository/.../RemoteArtifactSync.kt`): progress first; a source whose progress failure "blocks dependent artifacts" (unreachable or 401) skips its journal and session push.
- **Startup retry** (`AppProgressSyncStartupRetryCoordinator.kt`): waits until the reader sessions and the catalog have loaded, then flushes eligible pending items once.
- iOS (2026-12-12, slice 34): the flush, its observation (1.5 s debounce, latest wins), the auto-flush policy, the startup
  retry, the pending summary and keys, the sync notices and the failure reporting are ported into `AppCore` over an
  injected clock and sleeper. An explicit flush reserves its attempt before it returns when the journal has a current
  value, as Kotlin's main-immediate launch does. A cancelled push (including `URLError(.cancelled)`) is cancellation in
  both `DataRepository` push paths and reports nothing. Not wired until lines 38 and 46.
- **Library auto refresh** (`AppLibraryAutoRefreshCoordinator.kt`):
  - Runs each time the library shows, for Kavita (fast sync) and Grimmory (refresh) only.
  - Due once 15 minutes have passed since the last success or the last attempt.
  - Skipped when the source is not connected, is connecting, or is Offline.
  - Last-sync times are kept in SharedPreferences `source_sync_times` (`SourceSyncTimes.kt`).
    iOS (2026-12-08, slice 28): `SourceSyncTimeStore` in `AppCore`, a UserDefaults suite `source_sync_times` with the same keys; it also publishes the times as a flow for the settings page. The auto-refresh coordinator is line 33.
- **New network** (`AppNetworkChangeCoordinator.kt`): clears every `activeBaseUrl` so the primary address is tried first again, then retries pending sync for Offline sources.
- **Server lists:** refreshed at most every 5 minutes (`ShelfRefreshCooldownMillis`, feature:lists). A failure keeps the cached copy (`app/AppListsModule.kt`).

**Background work**
- Downloads only: a WorkManager unique `OneTimeWorkRequest` with policy KEEP and a CONNECTED constraint; Stopped returns retry (`app/RemoteDownloadQueueWorkSupport.kt`).
- No periodic sync job.

**Credential storage** (`app/EncryptedCredentialStore.kt`, `EncryptedSourceSessionStore.kt`, `GrimmoryCredentialStore.kt`, `SharedPreferencesKavitaCredentialStore.kt`, `SharedPreferencesStumpCredentialStore.kt`, `SourceSessionContracts.kt`)
- Each field is encrypted with AES-GCM using one Android Keystore key shared by all three sources, then stored in SharedPreferences.
- Session fields: displayName, baseUrl, backupBaseUrl, activeBaseUrl, username, accessToken, refreshToken, plus apiKey for Kavita.
- A read failure keeps the stored data. A read never creates a key. Key creation is serialized.
- iOS (2026-12-08, slice 22): no cipher; one Keychain item per server holding the field map as JSON with the same key names (`KeychainSourceSessionStore`, `KeychainCredentialStore` in `DataRepository`). A read failure keeps the item. The per-server stores (Kavita's `apiKey` and the rest) come with `AppKavita`, `AppGrimmory`, `AppStump`.

## 6. Module dependency order (from `build.gradle.kts`)

1. `core:model` (coroutines only)
2. `core:network` (Ktor, serialization)
3. `core:database` → model
4. `data:kavita`, `data:grimmory`, `data:stump` → model, network
5. `data:repository` → model, database, data:stump
6. Feature modules, then `app` → everything

The sync services, auth helpers and coordinators live in `app`. `ReaderSessionStore` lives in feature:reader-core and `JournalStore` in feature:journal; both sit outside the requested scope but the sync calls them.

## (a) Android/JVM mechanisms that need a different approach on iOS
- Credentials: Keystore + SharedPreferences → Keychain. Sync times, cold-start order and first-launch flags in SharedPreferences → UserDefaults.
- Room `PagingSource`, `@RawQuery` and Flow invalidation → GRDB paging plus `ValueObservation`. `@Transaction` → GRDB write transactions.
- WorkManager downloads → background `URLSession`. ConnectivityManager → `NWPathMonitor`.
- Coroutines (Semaphore concurrency of 6 or 1, Mutex, StateFlow, debounce) → Swift concurrency, actors and AsyncSequence.
- SAF persistable URIs → security-scoped bookmarks. The ID `uri.hashCode()` is a JVM String hash and must be reproduced if IDs are to stay stable (inferred).
- `org.json` / `Uri.decode` in the Grimmory EPUB position code. CBR via junrar → a RAR library. Readium EPUB locator JSON is stored in the `cfi` field.
- Kavita's apiKey is baked into stored cover URLs (it is stripped only for the fingerprint).

## (b) Non-obvious rules (from tests or comments)
- A pending local save loses only to a server copy newer by more than 2 minutes; this device's own previous push must not beat its next save.
- Kavita: page 0 means unread. An EPUB's server position is a chapter index. A position in the same chapter keeps the precise local spot.
- With whole-catalog pushes, dirty items or journal entries missing from the catalog are settled CLEAN. Subset flushes leave them.
- A Stump unread reset is settled locally only. Stump is excluded from auto refresh because it reloads every series.
- Grimmory keeps `dateFinished` across rereads; `readStatus != READ` means use the current place.
- A Kavita fast sync with no recently-updated markers fails on purpose. Fingerprint v2 and v3 forced one full reread each. A series with pagesRead > 0 changes its fingerprint on every read anywhere.
- Kavita series-detail calls run serially on purpose (a test checks it).
- A refresh that finds no changes writes nothing, so covers and the grid stay put; a full sync always replaces the catalog.
- The keystore can fail briefly after a reboot, so a failed read must not wipe stored sessions.

## (c) Could not determine
- The internals of `ReaderSessionStore`/`RoomReaderSessionStore` (in-memory hydration, the SYNCING transitions), the `JournalStore` write rules, and how journal events are recorded; these are in feature modules or were only skimmed.
- `DownloadQueueDao` details and the download runner's queue logic (feature:downloads). (Read and ported in slice 24, 2026-12-09, with all 48 Kotlin tests; see `ios/reviews/feature-downloads.md`.)
- The Grimmory notebook-export use. (The Kavita reading-history and journal pull mapping in `KavitaJournalSyncSupport.kt` was ported in slice 3, 2026-12-08, with its 19 Kotlin tests; the review checked its private converters, see `ios/reviews/data-kavita.md`.)
- Whether the never-true fast-sync flags and the disabled startup probe are intentional.
- The magic-shelf rule evaluation (`GrimmoryMagicShelfRules.kt`, `ListRules.kt`) was not read in detail.
