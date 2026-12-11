# Slice 29 — reader persistence, progress push planning, journal reader hooks

Implemented in `AppCore`. All ten requested Kotlin files are covered. No server implementation, app wiring, Android code, signing setting, or file in the design system or port plan was changed. No third-party dependency was added. No existing Swift member needed a visibility change.

## 1. Files created or changed

Changed: `YabaiKit/Package.swift` (only the two AppCore target declarations).

Created under `YabaiKit/Sources/AppCore/`:

- `PendingProgressPush.swift`
- `ProgressPushPlan.swift`
- `ReaderSessionProgressStoreAdapter.swift`
- `ReaderProgressEntityCodec.swift`
- `ReaderBookEndHold.swift`
- `ReaderSessionEntityCodec.swift`
- `ReaderSessionHydrator.swift`
- `RoomReaderSessionStore.swift`
- `JournalRecordingAdapters.swift`
- `RemoteAwareJournalReadingSessionRecorder.swift`

Created under `YabaiKit/Tests/AppCoreTests/`:

- `RoomReaderSessionStoreTest.swift`
- `JournalRecordingAdaptersTest.swift`
- `ReaderSessionEntityCodecTest.swift`
- `RemoteAwareJournalReadingSessionRecorderTest.swift`
- `ProgressPushPlanAddedTest.swift`
- `ReaderProgressEntityCodecAddedTest.swift`
- `ReaderSessionProgressStoreAdapterAddedTest.swift`
- `ReaderPersistenceAddedTest.swift`
- `JournalRecordingAdaptersAddedTest.swift`
- `ReaderPersistenceTestSupport.swift`

Created this report, `reviews/app-reader-persistence-swift.md`. Test logs are in the ignored `YabaiKit/.build/slice29-checks/` directory.

### Dependency edges

| Added edge | Actual use |
|---|---|
| `AppCore → CoreCommon` | Caller-owned `TaskScope`; `AppStartupTasks` |
| `AppCore → CoreDatabase` | Progress/session DAOs and entities |
| `AppCore → FeatureReaderCore` | Store protocol, snapshots, locator, JSON preferences and enum codecs |
| `AppCore → FeatureReaderComics` | Comic progress protocol, preference keys, `clearComicReaderPosition` |
| `AppCoreTests → CoreDatabase` | Real in-memory schema and DAOs |
| `AppCoreTests → GRDB` | `DatabaseWriter` in recording DAO wrappers |

Existing `AppCore → CoreModel`, `DataRepository`, and `FeatureSettings` edges remain. `FeatureJournal` is **not** added: both journal recorder protocols and their input values already live in `CoreModel`. `AppCore` does not use a concrete journal implementation. No feature-to-feature dependency was added.

Reused unchanged: `ReaderSessionStore`, both reader snapshots, `ReaderLocator`, reader preference JSON helpers, `ComicReaderProgressStore`, all needed comic preference keys, `clearComicReaderPosition`, `ProgressSyncStore`, both journal recorder protocols, `SourceProfile.remoteReadingSessionSyncState`, `runSuspendCatching`, `CurrentValueFlow`, `ModelStringMap`, `ModelStringSet`, literal string helpers, both DAOs and entities, `AsyncMutex`, `decideRemoteProgressSync`, and `rethrowIfServerAddressUnreachable`. Nothing required by the brief was missing or inaccessible.

## 2. Kotlin declaration map

`S` means `source/core/src/main/java/com/example/unifiedreader/`; `A` means `app/src/main/java/com/example/unifiedreader/`, relative to the repository root. Every destination below is under `ios/YabaiKit/Sources/AppCore/`. Local variables stay local and retain the same role; this table enumerates the declared types, members, helpers and constants, including removals.

| Kotlin file and declaration | Swift destination / visibility |
|---|---|
| `S/PendingProgressPush.kt`: `PendingProgressPush` | `PendingProgressPush.swift`: public `Hashable, Sendable` enum |
| `Pushed`; `ServerNewer(serverCopy)`; `Skipped` | `.pushed`; `.serverNewer(serverCopy:)`; `.skipped` |
| `ReaderProgressSnapshot.newerServerCopy(remote, localRefinesRemote)` | Same file: public extension method, same policy call and default refinement predicate |
| `ReaderSessionStore.settlePendingProgress(progress, push)` | Same file: internal async throwing protocol extension; skipped returns; explicit unread reset is removed after push |
| `S/ProgressPushPlan.kt`: `ProgressPushPlan` | `ProgressPushPlan.swift`: public `Sendable` enum |
| `Leave`; `SettleLocally(replacement)` | `.leave`; `.settleLocally(replacement:)` |
| `Push(push, onSent, onFailed)` and its three properties/defaults | `.push(push:onSent:onFailed:)`, sendable async throwing operation and synchronous callbacks, with the same empty defaults |
| `pushDirtyProgress(readerSessionStore, planFor)` | Same file: public async throwing function returning `[any Error]`; preserves stable oldest-first order, filtering, callbacks and compare-and-replace |
| `S/ReaderSessionProgressStoreAdapter.kt`: class and `readerSessionStore` | `ReaderSessionProgressStoreAdapter.swift`: public final class, private store reference |
| `isHydratedFlow`; `progressByItemIdFlow` | Same file: public `ModelFlow` properties; hydration forwards the existing flow, progress maps on pull |
| `currentProgressByItemId()`; `getProgress(item)` | Same file: public synchronous methods with field-for-field mapping |
| `saveProgress(...)` | Same file: public forwarding method, including explicit reset, page count, timestamp and sync state |
| `replaceProgressIfCurrent(expected, replacement)` | Same file: public async throwing forwarding method, including nil replacement and Boolean result |
| `clearProgress(itemId)`; `clearItem(itemId)` | Same file: public forwarding methods |
| `clearLocalReaderPosition(item)` | Same file: public; comic uses existing clear helper and replaces its session; book only reads the session |
| Private `ReaderProgressSnapshot.toProgressSyncSnapshot()` | Same file: fileprivate extension, all nine progress fields copied |
| Private `ProgressSyncSnapshot.toReaderProgressSnapshot()` | Same file: fileprivate inverse conversion |
| Private `ProgressSyncLocator.toReaderLocator()` | Same file: fileprivate locator conversion |
| `S/ReaderProgressEntityCodec.kt`: `ReadingProgressEntity.toSnapshot()` | `ReaderProgressEntityCodec.swift`: public; existing enum helper falls back to PAGE/CLEAN |
| `ReaderProgressSnapshot.toEntity()` | Same file: public; raw enum names and every persisted field retained |
| `A/ReaderBookEndHold.kt`: `heldAtBookEnd(openItemIds)` | `ReaderBookEndHold.swift`: public extension of `ModelStringMap<ReaderProgressSnapshot>` returning ordered literal-keyed `ModelStringSet` |
| `withoutHeld(heldItemIds)` | Same file: public `[ReadableItem]` extension; input order retained |
| Private `ReaderProgressSnapshot.isAtBookEnd()`; `BookEndPercent` | Same file: fileprivate predicate, private constant `0.995` |
| `A/ReaderSessionEntityCodec.kt`: `ReaderSessionStateEntity.toSnapshot()` | `ReaderSessionEntityCodec.swift`: internal; legacy nonblank fields first, JSON fields overriding, insertion order retained |
| `ReaderSessionSnapshot.toEntity()` | Same file: internal, injectable clock with system default; legacy page remains nil |
| `ReaderSessionEntityCodecTestAccess` and its `toSnapshot` / `toEntity` | Omitted as requested: tests use `@testable import AppCore` directly |
| `A/ReaderSessionHydrator.kt`: `ReaderSessionHydrator.hydrate()` | `ReaderSessionHydrator.swift`: public Sendable protocol with async throwing requirement |
| `StartupReaderSessionCacheSeeder.seedForStartupItemIds(itemIds)` | Same file: public Sendable protocol with async throwing requirement |
| `A/RoomReaderSessionStore.kt`: class and constructor | `RoomReaderSessionStore.swift`: public final class conforming to all three existing/ported contracts |
| `readingProgressDao`; `readerSessionStateDao` | Private references to narrow public `ReaderProgressPersistence` / `ReaderSessionPersistence`; existing GRDB DAO structs conform in extensions in AppCore |
| `ioDispatcher` | No parameter: existing DAO methods already provide async database access |
| `appStartupTasks`; `writeScope` | Private existing protocol and caller-supplied `TaskScope`; default startup is private `EmptyReaderStartupTasks` |
| `progressWriteMutex`; `sessionWriteMutex`; `hydrationMutex` | Private existing `AsyncMutex` instances, held across awaited DAO calls |
| `stateMonitor`; `tombstonedItemIds` | One private `Synchronization.Mutex<ModelStringSet>` protects tombstones and all state read/modify/write sequences |
| `pendingWriteJobsMonitor`; `pendingWriteJobs` | Private mutex over an insertion-ordered `[PendingWrite]`; each entry has UUID and completion flow |
| `hydrationState` / `isHydratedFlow` | Public `CurrentValueFlow<Bool>` using the existing Swift store contract |
| `progressState` / `progressByItemIdFlow`; `sessionState` / `sessionByItemIdFlow` | Public `CurrentValueFlow<ModelStringMap<...>>`, existing Swift observable contract |
| `hydrate()` | Public async throwing; single hydration under mutex, startup first, progress read then sessions, merge then publish hydrated |
| `seedForStartupItemIds(itemIds)` | Public async throwing; distinct IDs, 900-ID chunks, independent fallback per DAO, no startup initialization and no hydrated flag |
| `getProgress(item)`; `getSession(item)` | Public current-state reads |
| `saveProgress(...)` | Public immediate memory update, queued latest-state persistence, optional session page-count update |
| `replaceProgressIfCurrent(expected, replacement)` | Public async throwing CAS in memory followed by persistence of the latest state under the progress write mutex |
| `flushPendingWrites()` | Public async throwing cancellable completion joins, repeats until the tracked set is empty |
| `requestFlushPendingWrites()` | Public; launches flush on the caller's write scope; the flush job is not itself a tracked write |
| `updateSession(itemId, pageCount, preferences)` | Public atomic merge and queued latest-state upsert; ignores tombstoned IDs |
| `replaceSession(itemId, replacement)` | Public immediate replacement followed by queued latest-state upsert/delete; ignores tombstoned IDs |
| `clearProgress(itemId)` | Public memory removal, queued delete only if no newer progress is present |
| `clearItem(itemId)` | Public atomic tombstone plus removal of both states; queued progress write/delete then session write/delete |
| `restoreItem(itemId)` | Public removal of tombstone only |
| `trackWriteJob(job)` | Private operation wrapper: register before launch, remove and signal completion from defer after success, failure or cancellation |
| `mergePersistedReaderState(persistedProgress, persistedSessions)` | Private; persisted non-tombstoned entries followed by in-memory overrides, under state monitor |
| `logStartupReaderSeedFailure(message, throwable)`; `READER_SESSION_LOG_TAG` | Android-only logging omitted, as permitted; independent failure fallback remains |
| `SQLITE_BIND_SAFE_CHUNK_SIZE` | Same file: private constant `900` |
| `A/JournalRecordingAdapters.kt`: `JournalRecordingReaderSessionStore` constructor and `delegate`, `journalEventRecorder`, `visitStartedAt`, `scope` | `JournalRecordingAdapters.swift`: public final decorator; private references and caller-supplied TaskScope; visit callback defaults to nil |
| `saveProgress(...)` | Same file: public; delegates first, captures visit synchronously, records on scope |
| `isHydratedFlow`; `progressByItemIdFlow`; `sessionByItemIdFlow` | Same file: direct public forwarding properties |
| Kotlin `ReaderSessionStore by delegate` | All remaining protocol methods forwarded explicitly, including both flush methods, session replacement, clear and restore |
| `JournalRecordingComicReaderProgressStore` constructor and four private properties | Same file: public final decorator with caller-supplied TaskScope; added injectable clock defaults to system clock |
| `savePage(...)` | Same file: original inputs go to delegate; record only a real clamped page change with a previous page; both forward and backward changes recorded |
| Kotlin `ComicReaderProgressStore by delegate` | Both flow properties, load and both flush methods forwarded explicitly |
| Private `ReaderLocator.toJournalPage()` | Same file: fileprivate extension; PAGE increments with Kotlin Int32 wrap; CFI/PERCENT retain page |
| `A/RemoteAwareJournalReadingSessionRecorder.kt`: class, constructor, `delegate` | `RemoteAwareJournalReadingSessionRecorder.swift`: public Sendable struct with private recorder reference; no Hilt |
| Unused `remoteItemLocalAvailability`; `remoteSourceConnectivityPolicy` | Dropped as explicitly requested |
| `recordReadingSession(input)` | Same file: public async throwing; copies input and defaults only a nil sync state |
| Private `JournalReadingSessionInput.remoteReadingSessionSyncState()` | Same file: fileprivate extension reading the existing source profile property |

Swift-only support: `ProgressIterator` owns each mapped-flow subscriber's iterator without a forwarding task; the two four-method persistence protocols bridge Room interfaces to concrete GRDB structs; `persistLatestProgress` and `persistLatestSession` factor the identical latest-state write/delete branches. There is no new source protocol or server-specific branch. No Stump branch existed in the specified Kotlin files, so none was omitted or introduced.

## 3. Tests

The four Kotlin files contain **26 tests: 14 + 6 + 3 + 3**. All 26 are present with their original display names and outcome assertions. No test was skipped or deferred to line 43. There are **28 additional test declarations** (one runs three push outcomes), giving **54 slice tests**, plus the existing 48 AppCore tests: **102 total**. No Kotlin fixtures are required for these Android-module files.

### Ported tests and adaptations

| Kotlin suite | Count | Swift adaptation |
|---|---:|---|
| `RoomReaderSessionStoreTest` | 14 | Recorded DAO operations now execute against `UnifiedReaderDatabaseFactory.inMemory()` through the existing DAOs. Original call-count and persistence assertions remain. TestScope/advanceUntilIdle becomes a test-owned TaskScope drained after writes. Explicit gates replace scheduler pauses. |
| `JournalRecordingAdaptersTest` | 6 | Test-owned scope drained before checking journal inputs. Comic fake retains original page-clamping behavior; session fake is replaced by the real in-memory session store. Visit, page, count, percent and no-record assertions retained. |
| `ReaderSessionEntityCodecTest` | 3 | No Robolectric/JSONObject: existing reader preference JSON helpers inspect the same keys; @testable replaces TestAccess. Added deterministic clock assertion in the third test. |
| `RemoteAwareJournalReadingSessionRecorderTest` | 3 | Same Grimmory/Kavita cases and sync-state assertions; dropped unused download/connectivity setup. The two Kavita cases remain separate named tests even though those unused arguments no longer distinguish their setup. |

The 14 persistence cases are retained individually:

1. `startup seed reads selected item progress without marking store hydrated`: real selected-ID queries with the original call assertions; startup still not called.
2. `back to back session updates persist latest merged preferences`: drain scope; inspect real persisted row and all three JSON keys.
3. `clear item removes stored progress and session`: drain before and after clear; inspect memory and both tables.
4. `flush pending writes persists queued progress`: await the production flush directly, then assert the row.
5. `request flush pending writes drains queued progress without blocking caller`: invoke synchronous request, then drain caller-owned scope.
6. `clear item drops queued session upsert instead of recreating default row`: hold startup until after clear so Swift execution matches the Kotlin test dispatcher's queued writes; assert zero inserts as well as an empty table.
7. `replace session persists cleared local reader position without dropping other preferences`: same inputs and persisted JSON assertions.
8. `save progress initializes startup tasks before persisting room data`: recording DAO's before-insert hook checks initialization; real GRDB insert follows.
9. `replace progress persists newer local snapshot when save arrives before writer runs`: second startup callback performs the same newer save and yields; assert page, DIRTY state and timestamp in GRDB.
10. `clear item wins when it lands during session merge`: Swift's concrete value map cannot override its entries getter like Kotlin's `BlockingPreferenceMap`. Two concurrent callers run for 100 fresh IDs, retaining the final-state assertions. **Limitation:** this tests the race but cannot force the exact mid-iteration pause of Kotlin's latch test; its scheduler coverage is less precise.
11. `save progress after clear item is ignored`: same tombstone and empty-table assertions.
12. `update session after clear item is ignored until item is restored`: same ignored update, restore and saved-state/count assertions.
13. `restore before queued delete drains keeps newly persisted reader state`: gate the first initialization, wait until the new progress and session have reached GRDB, then release the older deletion job.
14. `restore before queued delete drains still clears stale persisted reader state when no new writes arrive`: install the startup gate after initial writes drain, rather than at absolute initialization call 2. Swift's scope drain waits suspended jobs; Kotlin's advanceUntilIdle can return while the second initial writer is suspended. The test gates the queued delete explicitly and retains all original final assertions.

Tests 10 and 14 have the scheduling differences above; no outcome assertion was dropped. These differences are stated rather than treating the Swift executor as Kotlin's test scheduler.

### Added tests

| Swift suite | Count | Coverage |
|---|---:|---|
| `ProgressPushPlanAddedTest` | 11 | Only DIRTY/FAILED; oldest first and stable ties; Leave; SettleLocally with/without replacement; Pushed/ServerNewer/Skipped and callbacks; failure list and FAILED state with continuation; unreachable-address early propagation; newer local save during successful, server-newer and failed push; explicit unread reset deletion; CancellationError; cancelled URLSession-style error; newerServerCopy missing/undated/older/newer/refinement and tolerance boundary; heldAtBookEnd/withoutHeld finished, 99.5%, below threshold, missing, unopened and empty sets. |
| `ReaderProgressEntityCodecAddedTest` | 2 | Every locator × sync state round trip with all fields, and unknown/incorrect-case/blank enum strings falling back to PAGE/CLEAN. |
| `ReaderSessionProgressStoreAdapterAddedTest` | 4 | Hydration flow, mapped progress flow and fresh subscribers; current/get/save; compare-and-replace success, mismatch and nil; clearProgress/clearItem; comic position removal retaining other fields, book no-op (including no write), empty comic session removal. |
| `ReaderPersistenceAddedTest` | 7 | Hydration local override/tombstones/concurrent single hydrate; dedup and 900-bind chunk boundaries; independent DAO seed failure; seed cancellation; flush cancellation without writer cancellation; write-scope cancellation drains tracking; literal UTF-16 item IDs stay distinct. |
| `JournalRecordingAdaptersAddedTest` | 4 | Every non-recording session forwarding operation; comic flows/load/flush, clamping, zero count and injected clock; CFI/PERCENT page mapping with item page-count fallback; explicit sync state overrides source default. |

## 4. Concurrency, deviations and questions

| Kotlin construct / launch site | Swift mapping and owner |
|---|---|
| `saveProgress`: `writeScope.launch` | One tracked TaskScope job after immediate memory update; application caller owns the scope. Startup precedes the progress AsyncMutex and DAO upsert; current state is reread under the state monitor. Optional page count separately uses updateSession's job, as Kotlin does. |
| `updateSession`: `writeScope.launch` | Same caller scope; session AsyncMutex; reread latest snapshot, skip absent snapshot instead of inserting a default row. |
| `replaceSession`: `writeScope.launch` | Same caller scope; session AsyncMutex; latest snapshot determines write versus delete. |
| `clearProgress`: `writeScope.launch` | Same caller scope; progress AsyncMutex; delete only while progress is still absent. |
| `clearItem`: `writeScope.launch` | Same caller scope; progress work then session work, each under its own AsyncMutex. A restore/new save before the old job runs is persisted instead of deleted. |
| `requestFlushPendingWrites`: `writeScope.launch` | Caller scope owns a flush task; it is deliberately not included in the pending-write list, avoiding a self-join. |
| `trackWriteJob` / `Job.invokeOnCompletion` | Register a completion entry before launching; defer removes the entry and publishes completion on success, error or cancellation. Publish outside the tracking mutex. No detached tasks. |
| `flushPendingWrites` / `joinAll` | Await each captured completion flow, repeat the snapshot until empty. Like Job.join, joining does not turn a writer's failure into the joiner's error. Cancellation of the joining task throws and leaves application-owned writers alone. |
| `replaceProgressIfCurrent` | Runs in its caller's task, not the write scope. Memory CAS is atomic; startup can suspend, then the write lock rereads current memory so a newer save wins. Returns the original CAS result. |
| `hydrate` / hydration Mutex | Explicit async entry point in caller task; one AsyncMutex across startup and both DAO reads. No constructor launch. Persisted state is merged under the synchronous state lock, with in-memory state winning. |
| `withContext(ioDispatcher)` | Existing async GRDB DAO calls; no dispatcher replacement or new queue. |
| `seedForStartupItemIds` | Caller task; ordered distinct IDs, sequential chunks and separate cancellation-preserving Results for progress and sessions. No background work. |
| Journal session `scope.launch` | Caller TaskScope; save forwarded synchronously, visit captured before launch, journal call awaited inside the task. |
| Journal comic `scope.launch` | Caller TaskScope; only after a real page change; visit captured before launch, clock evaluated inside the task, matching Kotlin's timing. |
| `Flow.map` in progress adapter | Pull-mapped AsyncThrowingStream with a per-subscriber actor-owned iterator; caller's iteration owns the work. No TaskScope needed and no constructor collector. |
| `pushDirtyProgress` / `runSuspendCatching` | Caller task, sequential plan/push/settlement. Existing CoreModel helper reused; explicit cancellation checks prevent a cancelled URLError from being converted to a recorded failure. Only the push is caught: settlement errors propagate. |
| MutableStateFlow / synchronized | Existing CurrentValueFlow contract and literal ordered maps; a synchronous Mutex protects compound mutations. AsyncMutex protects suspension-spanning operations. |

The write locks are per **state category**, shared across items, exactly as Kotlin's two store-level mutexes; each item's operations therefore serialize too. A Swift actor alone would not preserve these critical sections across suspension.

No existing Swift behavior changed. Deliberate platform adaptations are async/throws DAO access, caller-owned tasks, the narrow DAO protocols, injectable clocks, no Android Log/Hilt/VisibleForTesting/dispatcher, and the two explicitly removed unused arguments. No iOS-only API is used. There is no simulator build in this session.

Questions / parity details retained:

- `onSent` runs for ServerNewer and Skipped too, exactly like Kotlin's successful Result branch; it is not restricted to Pushed.
- An unreachable-address failure invokes `onFailed` and propagates before marking the snapshot FAILED or processing another item.
- A session save always records journal input; the comic decorator alone filters first/restored/unchanged page saves. Backward changes pass the same visit and unfinished state so the existing journal owner can retract that visit's finish.
- The private session codec ignores the legacy `page` column when restoring, and writes it as nil, as Kotlin does.
- The two test-scheduler limitations are detailed above. No production parity deviation is known from the exercised inputs.

## 5. Commands and verification

Read `AGENTS.md`, the requested sections and decision rows of `../IOS_PORT_PLAN.md`, `../ARCHITECTURE_RULES.md`, survey sections 13 and 30, all ten Kotlin files, all four Kotlin test files, and the reused Swift contracts/implementations before writing the port. `rg` was unavailable; scoped `grep`, `find` and Python reads were used instead. No external API or dependency fetch was used.

Formatting: `xcrun swift-format format --in-place` on only the ten new source files and ten new test files.

All tests use `scripts/kit-test.sh --disable-automatic-resolution --filter <target>`; never bare swift test or the full test suite. An initial build caught the async-iterator isolation requirement; the iterator now uses `next(isolation: self)`. A later test compile caught nested Testing macros; the predicate result is now asserted separately. Both compile errors were fixed before the final passes.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "Added: startup seeding deduplicates IDs and uses 900-bind chunks" passed after 0.086 seconds.
✔ Suite ReaderPersistenceAddedTest passed after 0.087 seconds.
✔ Test run with 102 tests in 13 suites passed after 0.088 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Test "Added: shared pager flings at most one page even after a huge drag" passed after 0.765 seconds.
✔ Suite ReaderPagerStateTest passed after 0.766 seconds.
✔ Test run with 114 tests in 21 suites passed after 0.767 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test "fix round 1: a genuinely empty ZIP name is valid UTF-8" passed after 0.003 seconds.
✔ Suite FixRound1ArchiveTests passed after 0.466 seconds.
✔ Test run with 289 tests in 41 suites passed after 0.466 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test addedReadingAndShelfRenders() passed after 3.553 seconds.
✔ Suite JournalScreenRendersAddedTest passed after 3.554 seconds.
✔ Test run with 137 tests in 15 suites passed after 3.554 seconds.
Exit status: 0
```

`git diff --check`: exit 0, no output. No warnings were emitted from AppCore or AppCoreTests. SwiftPM prints an existing ZIPFoundation manifest warning about deprecated watchOS v4; its source and package pin are unchanged.

## 6. Port plan handoff

The reviewer can mark line 29 implemented and tested on macOS, with 26 Kotlin tests ported and 28 added, and link this report. Record the test-scheduler limitations above. The existing helper visibilities required no promotion; the source-facing push plans, outcomes, newer-server-copy and hold helpers are public.

Remaining integration belongs to later slices:

- **Line 36:** compose the reader store and journal decorators, supply the reader visit callback and application TaskScope, and call explicit hydration/startup seeding and flush at the owning lifecycle points. This slice does not add screen wiring or a reader coordinator.
- **Lines 40 and 41:** use public `ProgressPushPlan`, `PendingProgressPush`, `pushDirtyProgress`, `newerServerCopy`, `heldAtBookEnd` and `withoutHeld` from the server targets. No concrete server push implementation is added here.
- **Line 43:** no Kotlin test from this brief is deferred; cross-source/server integration remains that line's work.
- **Reviewer:** full-suite execution outside the sandbox, as the brief requires. The four named filtered suites are this session's verification boundary.

`../IOS_PORT_PLAN.md` was not edited. No slice-29 implementation item is intentionally left unfinished.
