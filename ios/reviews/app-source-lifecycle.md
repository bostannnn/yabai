# Slice 35 review — source lifecycle and startup

**Keep line 35 open for cancellation fixes.** Four differences reproduced in Swift, plus one test-double discrepancy. I derived the Android results from the current Kotlin and coroutine control flow. I did not run Android. The isolated cancellations below came from test collaborators. I did not establish how often the production stores independently cancel an operation.

## Findings

### P2 · A cancelled reader hydration can leave a populated catalog ready but empty

**Ran two scratch tests.** Kotlin `AppStateHydrator.kt:17–26`, `RemoteCatalogRepositories.kt:190–214`. Swift `AppStateHydrator.swift:25–38`, `DataRepository/RemoteCatalogRepositories.swift:91–112`.

Seed two Kavita Akira issues in the real in-memory database. Hold its queue for 200 ms. Start remote hydration, let local hydration finish, then have the reader throw `CancellationError` after 30 ms while the parent remains active.

- Kotlin awaits remote, local, then reader. A child ending with `CancellationException` by itself leaves its parent running. Remote can finish loading both items before the reader await propagates cancellation. An ordinary child failure cancels siblings immediately.
- Swift's throwing `group.next()` surfaces the reader cancellation while waiting for remote. The group cancels remote. The repository's existing `defer` marks it hydrated and the next hydrate returns early. I observed **ready = true, 0 items** both before and after retry. A separate delayed remote double recorded `reader cancelled → remote cancelled`. The test ran without the separate live DAO observers.

Preserve child cancellations until the corresponding await position while retaining prompt parent cancellation and ordinary failure propagation.

### P2 · An independently cancelled library lookup stops future session updates

**Ran a scratch test.** Kotlin `RemoteSourceConnectionController.kt:80–100`. Swift `StoredSessionObservation.swift:69–108`.

Start with a saved Kavita account and backup URL. Have its first cache lookup throw `CancellationError` while the observation and its scope remain active. Then clear the stored session.

- Kotlin's `collectLatest` runs each action in a child. Cancellation of that action alone leaves collection active. The null session clears the stored flag and libraries.
- Swift checks the task's cancellation bit, then finishes the entire changes stream with the thrown error. The observation exited before logout. **The form still had `hasStoredSession == true`** after the session became nil. The ordinary replacement case in `addedSignedOutSessionCancelsOldLibraryReadBeforeApplyingLogout` cancels the lookup task itself, so it takes a different path.

Keep lookup-only cancellation local to the lookup. Preserve termination on owner cancellation and genuine read errors.

### P2 · A queued session update can publish after its scope is cancelled

**Ran a scratch test.** Kotlin `RemoteSourceConnectionController.kt:80–87`. Swift `StoredSessionObservation.swift:21–30, 51–56, 69–79`.

Run the public observer in a separate `Task.immediate` with the supplied `TaskScope`, as in the added immediate-observation test. Clear Kavita's session during a cache read. Pause the old read's cancellation cleanup, cancel the scope, then release cleanup.

- Kotlin's collector belongs to that scope. Cancellation interrupts the join of the old action before the logout transform runs.
- Swift checks the scope only at entry. After joining the old lookup it checks the still-active observer task. **One further state update** ran after scope cancellation. This reproducer depends on the caller task having a separate lifetime. Check both lifetimes before applying queued values.

### P3 · Sync cancellation can discard progress already reported on the main actor

**Ran a scratch test.** Kotlin `RemoteSourceConnectionController.kt:162–178`, `KavitaCatalogSyncService.kt:108–124`. Swift `RemoteSourceConnectionController.swift:140–157, 170–185`.

During Kavita sync, report “Reading progress” at 0.6 on the main actor and cancel the scope immediately after the callback returns in the same turn. Kotlin applies the callback synchronously and retains “Reading progress” at 0.6. Swift had “Connecting” at callback return and still had “Connecting” after draining. Its extra stream consumer checks cancellation before applying the queued update. Both leave the sync busy without an error. The normal terminal path did drain reports in order.

### P3 · The connection double returns a successful retry marked as an error

**Ran a scratch test and a control with Kotlin-shaped results.** Kotlin `AppKavitaCoordinator.kt:274–285`, `AppGrimmoryCoordinator.kt:243–251`. Swift `AppCoreTests/RemoteSourceTestFixture.swift:93–96, 105–116`, `RemoteSourceConnectionController.swift:79–85, 198–204`.

Fail a sign-in, renew the session, sign out, restore the session and retry without editing the form. Both Kotlin success results clear the error flag. Both Swift doubles returned “Connected” with `isError == true`, including when called directly. They copy the old connection and only overwrite the message on success. A double returning the Kotlin fields confirmed that the shared controller preserves the correct result. Fix the fixture and cover a retry without an intervening form edit.

## Test audit

Compared the five Kotlin test files and fixture against the eight new Swift test files, including the assertions. **26 Kotlin cases, 22 with equivalent shared assertions, 1 weakened, 3 justified deferrals, 0 unexplained omissions.** All 23 Swift counterparts ran. The 19 additions also ran.

| Kotlin test group | Count | Assessment |
|---|---:|---|
| RemoteSourceConnectionControllerTest | 6 | Full, fast, in-place, Grimmory dispatch, local no-op and missing session retain their assertions. Typed request recordings replace syncer calls. |
| RemoteSourceConnectionLifecycleTest | 2 | Stored sessions, restored cache, both renewals, keyed connects, navigation and page assertions survive. Waits for observable state replace scheduler advances. |
| RemoteSourceConnectionFormTest | 5 | All five edits exercise both keys. Whole-state and untouched connection equality preserve isolation. Kotlin reference identity has no equivalent for a Swift struct. |
| RemoteSourceConnectivityStartupCoordinatorTest | 7 | The original single-check doubles retain budget, online, timeout, retry message, unauthorized error identity, unconfigured and once-only assertions. |
| Same, configured APIs without budget | 1 | **Weakened, read and ran.** Kotlin lines 158–197 use both real checks and assert zero Kavita library calls and zero refreshes for each server. Swift lines 105–116 assert zero entries into two zero-budget doubles and the same empty state. A change to a real check's budget or API use would escape this test. Repeat the three counters on line 43. |
| Same, direct server checks | 3 | Lines 201–249, “kavita startup health check accepts current access token before refreshing” and “kavita startup health check refreshes after rejected access token” belong on 40. Lines 252–272, “grimmory startup health check refreshes its session without fetching catalogs” belongs on 41. These directly assert API use and token persistence. |
| AppNetworkChangeCoordinatorTest | 2 | All transition cases and both ordered retry sequences survive the finite monitor adaptation. |

Line 43 also owns integration of the 13 connection cases with the real two-server fixture. AppCore's doubles test routing and state handling. They supply the server messages, action choices and execution results themselves.

The **19 additions** assert observable behavior. Ten cover forms, overlap, requests, progress, failure, cancellation, account changes, collector independence, lookup and initial order. Three cover probe cancellation, retry and concurrent startup. One checks both primary resets and repeated networks. Five cover recovery, policy, hydration ordering, ordinary failure and saved series. The missing-key test only checks required lookup. The separate Kotlin-derived local-refresh test covers the optional lookup.

## Other checks

- **Connection lifecycle, ran.** Tested both sources with primary and backup addresses. Initialization and edits stayed keyed. Renewals kept an earlier error and cleared the password. Logout is a nil session emission in these files. There is no separate disconnect method. Missing-session refresh issued no sync. A source-shaped unauthorized failure kept the saved account, cleared the action and retained the password. Retry cleared the error and password. Kavita connect replaced libraries, cleared pages, then published success. Full sync published progress, marked sync time, replaced libraries, cleared pages, then published success. The cancelled HTTP connect test left the pending state unchanged.
- **Startup and network, ran.** Held both probes open simultaneously, called startup again, then released a 401 and a timeout. Each budget was consulted once. Only the timeout became offline. The errors sequence emitted empty, the identical 401 object, then empty on successful manual retry without further budget use. Delayed address preferences ran in enum order before retry, with one callback for network IDs 100, 100, 200, 200.
- **Throwing startup, ran.** `AppStartupInitializer.kt:11–13, 27–42` and `AppStartupInitializer.swift:20–28` set the guard only after recovery succeeds. Making the in-memory queue table temporarily unavailable caused a read error and zero schedules. Restoring it and retrying with 24 callers scheduled Grimmory once and paused Kavita. `CoreCommon/AppStartupTasks.swift:2` needs `async throws` to expose recovery and lock errors. Existing nonthrowing providers still work.
- **Store callers, ran and read.** Kotlin `RoomReaderSessionStore.kt:54, 134, 165, 219, 247, 266, 285` and Swift lines 65, 131, 152, 190, 208, 215, 231 keep the same ordering. Failed startup prevented hydration reads. Queued progress and session changes stayed in memory without DAO writes and flush joined completion. Compare-and-replace mutated memory before propagating failure. Kotlin `LocalDocumentStore.kt:27, 54, 63` and Swift lines 37, 54, 61 propagate startup failure before hydration, insert or delete. A missing record still bypasses startup. The old Swift protocol could not express these failures. No regression found for the existing providers.
- **Akira, ran.** `AppStartupAddedTest.swift:122–185` restores a saved route, uses a real database repository under `CompositeCatalogRepository` for both catalog streams, and passes the underlying repository to `AppStateHydrator` for hydration. Line 33's `AppCatalogStateCoordinator.swift:89–104` applies `AppCatalogSnapshotMerge.swift:59–64`. The local document input is a double and the driver disables downstream recomputation. I observed one local item, unready, selected → one local item, ready, cleared → three items, ready, cleared. The test checks each publication and also permits retention when matching items arrive first. This matches `AppCatalogStateCoordinator.kt:144–151` and `AppActiveRouteStateBridge.kt:68–82` for these inputs. It does not force the race or change behavior.
- **Boundaries, read.** Checked the eight requested Kotlin files, the library-list pair, page-cache requirement and the two store call sites. No named server in AppCore, Stump addition, package change, or unrelated target change. Android bootstrap migrations are deliberately omitted. The remaining page-cache methods belong to 36.

## Verification and limits

Ran `git status --short`, `git diff HEAD` and `git diff --check` and inspected untracked files directly. The whitespace check was clean. Test commands used offline resolution with Git restricted to local files. The only build warning seen was ZIPFoundation's watchOS v4 deprecation.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.288 seconds.
✔ Test run with 395 tests in 61 suites passed after 0.289 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✘ Suite LibraryPreferencesAdditionsTest failed after 0.159 seconds with 1 issue.
✘ Test run with 18 tests in 4 suites failed after 0.159 seconds with 1 issue.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)

scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests
Build complete! (1,30 secs)
Stopped after 65 seconds without completion.

scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests --no-parallel
✔ Suite LocalDocumentComicWriterTest passed after 0.001 seconds.
✔ Test run with 54 tests in 7 suites passed after 1.467 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter addedOpenQuestionStartupCanDropTheSavedSeriesSelection
✔ Test run with 1 test in 1 suite passed after 0.032 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests.Slice35ReviewScratch --no-parallel
✘ Test run with 12 tests in 1 suite failed after 0.328 seconds with 5 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests.Slice35ReviewScratchLocal --no-parallel
✔ Test run with 1 test in 1 suite passed after 0.002 seconds.
```

The five scratch failures cover the first four findings, including two reproductions of the hydration issue. The fixture control asserted the observed stale flag. CoreCommon's sole failure was the documented sandbox `startup.commit` at `LibraryPreferencesAdditionsTest.swift:86`. I removed both scratch files and repeated AppCore and serial DataLocal. Only this review was added. No existing tests or production files edited.

I did not run the full suite, simulator, Android, live servers, platform handoff or full application startup. The Android snapshot sequence remains open. **Suggested plan update** — keep line 35 in review pending cancellation fixes and retry coverage. Retain the composite startup check for 38, the direct health checks for 40 and 41 and the real two-server assertions for 43. No plan or design files changed.
