# Slice 38 review — application state owner

**Changes requested.** The owner can lose a read-status change and can leave an unconfigured source checking after teardown. The filtered suite passes.

## Findings

I ran the Swift side of each finding in `YabaiKit/Tests/AppCoreTests/Review38Scratch.swift`, then removed it. Kotlin results below follow from the current source and the project's `Dispatchers.Main.immediate` rule. I did not run Android. Unqualified filenames refer to the Android app package or `YabaiKit/Sources/AppCore`.

### 1. P1 — Marking a book finished can be lost or overwrite a later undo

**Ran** `writePrefix`, `persistedMark`, `markThenUndo` and `startedMarkUndo`.

- **Input** — Start the owner, mark Akira CBZ issue 1 finished, then call `onCleared()` in the same main-actor turn. Drain both the owner and the independent reader-store write scope. In a separate run, mark the same issue finished and immediately mark it unread.
- **Kotlin** — `AppViewModel.kt:647–656`, `AppLibraryReadStatusController.kt:14–18`, `data/repository/…/ApplyReadStatusChangeUseCase.kt:28–38,47–61` and `RoomReaderSessionStore.kt:104–141`. The first supported item is saved as finished and dirty before the first possible journal suspension. The store already has the snapshot and owns the pending write when the owner clears. For two single-item calls, the second local write sets explicit unread.
- **Swift** — `AppViewModel.swift:176–177`, `AppOwnerBooks.swift:54–62`, `CoreCommon/TaskScope.swift:16–29`, `AppLibraryReadStatusController.swift:9–17` and `DataRepository/ApplyReadStatusChangeUseCase.swift:23–31`. Independent tasks defer even the first local write. The snapshot was nil on return and after clearing. With the real `RoomReaderSessionStore` over in-memory GRDB, the drained database held **zero rows**. A direct save through that same live store persisted one row. In the last run, **7 of 80** mark/undo pairs ended finished after draining each pair on an otherwise idle owner. I also observed reversals with startup observers running. The frequency varies.

Preserve the synchronous local write through the first suspension and the order of consecutive calls. Keep the remaining journal work cancellable. The existing test at `AppStateOwnerAddedTest.swift:140–155` waits for the toast before inspecting progress, so it misses this interval.

### 2. P2 — Explicit retry can leave a source with no session in Checking

**Ran** `noSession` and `noSessionAndClear`.

- **Input** — Select an offline Kavita source with a cached catalog and no stored session. Use a health check that immediately returns `.notConfigured`. Call `retrySelectedSourceConnection()`, read the shared policy, then clear the owner and drain its scope.
- **Kotlin** — `AppViewModel.kt:785–791`, `RemoteSourceConnectivityStartupCoordinator.kt:38–58` and `source/kavita/…/KavitaRemoteSourceHealthCheck.kt:14–15`. The session lookup returns `NotConfigured` without suspension. The same launch clears the policy back to `Unknown` before the method returns. Grimmory has the same early return at `GrimmoryRemoteSourceHealthCheck.kt:12–13`.
- **Swift** — `AppViewModel.swift:213`, `AppOwnerSync.swift:34–39` and `RemoteSourceConnectivityStartupCoordinator.swift:85–107`. Registration sets `Checking` inline. Only the scheduled task can clear it. In the last run the policy was still `Checking` on return **18 of 18** times and remained there **1 of 18** times after cancellation and drain. Without teardown it reached `Unknown`. This was the shared policy itself, independent of UI observation lag.

Allow the check to report its immediate no-session result before scheduling the part that can suspend. Keep source-specific session access in the adapter. The existing gated retry test exercises a check that really does suspend.

### 3. P3 — The owner exposes a writable cover reset counter

**Ran** `coversAndActions`.

- **Input** — Read the owner's reset generation, increment it from the caller without resetting covers, then read it back.
- **Kotlin** — `AppViewModel.kt:399–401` exposes `StateFlow<Long>`. `RemoteCoverController.kt:41–48,316` keeps the mutable flow private and returns an `asStateFlow()` view. The caller cannot perform that write.
- **Swift** — `AppViewModel.swift:35` forwards `AppLibraryActionsCoordinator.swift:41` and `RemoteCoverController.swift:45` as `CurrentValueFlow<Int64>`. Its public `set` and `update` methods (`CoreModel/CurrentValueFlow.swift:15–28`) let the scratch caller advance the shared counter from 0 to 1 without a cover action. Expose a read-only current value and sequence at the owner boundary.

### 4. P3 — The lists owner became a required dependency and public property

**Ran** `nonMemberContext` for reference identity and inspected both constructors.

- **Input** — Assemble the library owner for a host that supplies the lists model separately.
- **Kotlin** — `AppViewModel.kt:48–92` takes no lists model and exposes none. `UnifiedReaderScaffold.kt:105–113` accepts it independently and can omit it.
- **Swift** — `AppStateServices.swift:42,78,113` requires the model and `AppViewModel.swift:28` exposes it. The scratch check confirmed `app.lists === h.lists.model`. The four `ListLibraryActions` requirements at `AppListLibraryModes.swift:5–10` need only state, filters and navigation. The list actions themselves work. Lines 45 and 46 can pass the same existing lists model separately to the host without expanding the owner's API.

## Test accounting

| Kotlin suite | Cases | Faithful | Weakened | Missing from 38 | Assigned to 43 |
|---|---:|---:|---:|---:|---:|
| AppInitialUiStateFactoryTest | 4 | 4 | 0 | 0 | 0 |
| AppViewModelTest | 87 | 1 | 0 | 0 | 86 |
| AppViewModelRemoteDownloadsTest | 15 | 0 | 0 | 0 | 15 |
| **Total** | **106** | **5** | **0** | **0** | **101** |

All four factory cases retain their inputs of interest and assertions, including no construction-time hydration, route selection, stale fallback format and startup before the three one-time hydrations. The sole standalone owner case reopens the preferences store and checks the fallback ID and full item (`AppViewModelTest.kt:157–185`). I checked each test body for `createViewModel` and matched all 101 deferred names against the coder's report. That helper builds both real adapters and coordinators at `app/src/sharedTest/…/AppViewModelTestSupport.kt:369–389`. No additional case belongs here.

The 15 Swift additions assert outcomes. They exercise startup, shelves, saved routes, a composite catalog, downloads, reader and list actions, toasts, cancellation, journal sharing, recovery and invalid progress. The startup test checks the synchronous prefix and one eventual grid rebuild. The two background jobs need no fixed completion order. The cancellation checks and the read-status timing checks cover different behavior.

## Other checks and handoffs

- **Ran startup and shutdown checks.** With two Kavita issues and a Grimmory EPUB, the construction snapshot contained the expected remote IDs. The synchronous event prefix was probe budget, two source saves, settings read and save, browse read and save, then cold-order restore. Preferences, connectivity, a current journal write and restored order were visible on return. Repeating startup produced one startup initialization and one grid rebuild. Preloaded progress produced shelves while unhydrated. Progress after hydration produced no extra seed in the observation window. The existing tests also passed for later progress before hydration and the intermediate ready, local-only catalog that clears and saves the series key.
- **Ran publication and lifecycle checks.** The initial empty completion signature refreshed once. Active IDs changed independently, reordered completions skipped a refresh, and removing completions refreshed again. A local CBZ import from Settings saved the reader route. Back, trim, opening the EPUB and stop produced the expected route and cache effects. A cancelled journal write produced no toast or notice. After clear, an active full-journal consumer terminated, tracked owner tasks drained to zero, subsequent input changes left state and saves unchanged, and the application scope remained live.
- **Read both complete production files and the Swift split.** All 82 non-private Kotlin method declarations have counterparts, including both read-status overloads and the internal import/delete helpers. Swift splits the default-source filter call into two signatures and adds the requested lifecycle entry points. I checked coordinator arguments and callbacks, including retry ordering, startup errors, reader retention, paging, cover and source actions. Ordinary and seeded commits use the route-saving publisher. No changed mutex region spans an await. No other forwarding discrepancy found.
- **Lines 29–37.** Reader persistence and stop, initial state and toasts, cover actions, navigation and preference bridges, catalog observation and recompute, pending-sync summaries and notices, source observers and recovery, reader and download callbacks, and all four lists handoffs are wired. The nonthrowing updater catches invalid percentages. The task-local cache isolates the identity tests. Line 43 owns server integration, 45 owns graph construction and application observers, and 46 owns screen subscriptions, connected-source reporting, list effects and lifecycle calls.
- **Boundaries.** The largest changed coordination type is the 240-line owner file, with no additional owner extensions. No new server names or Stump code in production, package changes or edits to other targets. The only lasting reviewer change is `ios/reviews/app-state-owner.md`.

## Verification

`git status --short`, `git diff HEAD`, source and test inventory checks, and `git diff --check` were used. The whitespace check produced no output. Scratch assertions verified the observed Swift outcomes, including reproductions of the defects.

`scripts/kit-test.sh --disable-automatic-resolution --filter Review38Scratch`

```text
✔ Suite Review38Scratch passed after 0.949 seconds.
✔ Test run with 14 tests in 1 suite passed after 0.950 seconds.
```

After removing the scratch file, `scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` ended with

```text
✔ Suite CompositeComicPageSourceAddedTest passed after 0.422 seconds.
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.472 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.474 seconds.
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 0.897 seconds.
✔ Suite ListsRouteAddedTest passed after 0.899 seconds.
✔ Test run with 509 tests in 80 suites passed after 0.900 seconds.
```

Only the existing ZIPFoundation watchOS v4 manifest warning appeared.

## Limits and plan

I did not run Android, the simulator, the full Swift suite, live server integration or the two-minute journal expiration. I did not independently drive every forwarding method or force the nonthrowing invalid-percentage catch. Android startup timing for the saved series remains open.

Keep line 38 open for a fix round and focused regressions for findings 1 and 2. Resolve the two API differences before host wiring. Retain the 101 line-43 cases and the Android saved-series question. No plan or design files changed.
