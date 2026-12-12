# Slice 43 · App integration tests, part 1

**Request changes.** All 55 cases pass as submitted. Four tests lose coverage through timing changes. Two of those changes hide reproducible bugs in the existing Swift production code. The other findings concern the shared test graph and fakes.

Every finding below was run in a temporary `YabaiKit/Tests/AppIntegrationTests/Review43.swift`. Kotlin results come from the cited code and test expectations. I did not run Android. Swift test paths are relative to `YabaiKit/Tests/AppIntegrationTests/`, production paths to `YabaiKit/Sources/`. The Kotlin support file is in `app/src/sharedTest`, the suites in `app/src/test` and the owner code in `app/src/main`, under `java/com/example/unifiedreader/`.

## Findings

### 1. High · Waiting between catalog events hides loss of the saved series

**Ran the original sequence.** In `AppViewModelTest.kt:304–314`, after the partial catalog containing only `other-book`, Kotlin sends chapter 1 and readiness back to back. It expects the saved series key and exactly `[chapter-1]`. `AppViewModelTest.swift:124–133` waits at line 129 for the UI to show the issue before it sends readiness. Removing only this barrier lost the key in **3 of 80 recreations**, both in the UI and the saved route. The grid showed `kavita:series:kavita:library:k-comics::series-7` instead of the chapter.

**Swift production bug.** `DataRepository/RemoteCatalogRepositories.swift:95–107` sets items and then readiness without waiting for UI consumption. `AppCore/ObserveAppCatalogSnapshotsUseCase.swift:65–70,121–140` collects them in separate tasks. A ready snapshot can still contain the partial list. `AppCore/AppCatalogSnapshotMerge.swift:59–63` and `AppCore/AppActiveRouteStateBridge.swift:40–48` then discard the key. Later snapshots cannot recover it. Kotlin combines the flows in `ObserveAppCatalogSnapshotsUseCase.kt:23–34` and applies the same retention rule in `AppCatalogStateCoordinator.kt:146–151` and `AppActiveRouteStateBridge.kt:68–82`. Restore adjacent sends and wait for the final hydrated catalog.

### 2. High · Waiting for the delete action hides a stale Local filter

**Ran the owner and an isolated recompute.** `AppViewModelRemoteDownloadsTest.kt:588–607` selects Grimmory and deletes the stored EPUB as soon as the downloaded IDs equal the singleton. It expects empty IDs and `[SERVER]`. `AppViewModelRemoteDownloadsTest.swift:261–273` also requires the Local facet, a completed refresh and the delete action before deletion. With the original trigger, Grimmory was selected, refresh was idle and the action was absent. IDs cleared, but the facet was still `[LOCAL]` after **10 seconds**.

**Swift production bug.** `AppCore/AppRemoteDownloadController.swift:149–159` removes the IDs optimistically. In `AppCore/AppLibraryStateRecomputeCoordinator.swift:74–82,112–119`, the quick Local presentation can be visible while the last fully computed signature still describes Server. Deletion returns to that signature, cancels the pending work and copies the visible Local presentation. A same-turn Server → Local → delete reproduction yielded Local while a fresh computation on the same final state yielded Server. Kotlin has analogous branches in `AppRemoteDownloadController.kt:179–190` and `AppLibraryStateRecomputeCoordinator.kt:126–144,209–238`. The Android test requires Server. I did not establish whether Android can hit the same race. Keep the final combined wait and remove the extra preconditions.

### 3. Medium · The startup no-notice assertion can pass before failure reporting

**Ran a failure control.** `AppViewModelTest.kt:1117–1135` drains the looper before checking no notice and one push. `AppViewModelTest.swift:546–554` waits only for the push counter. `ProgressFakes.swift:96–99` increments it before returning. The owner processes the result later in `AppCore/AppProgressSyncStartupRetryCoordinator.swift:76–84`, corresponding to `AppProgressSyncStartupRetryCoordinator.kt:63–94`.

Keeping the downloaded comic and dirty page 10, I substituted the existing immediate non-network failure fake (`ProgressFakes.swift:153–166`). In **20 of 20** runs both submitted assertions passed, then the owner published “Couldn't send your progress to Kavita”. The original success fake returns no failures in both languages. The control demonstrates a false pass if reporting regresses. Wait for startup retry completion, including notice handling, before the negative check.

### 4. Medium · The reconnect case can exercise only a network handoff

**Ran with a delayed consumer.** `AppViewModelTest.kt:915–930` idles after going offline before restoring connectivity. `AppViewModelTest.swift:448–458` sends both changes consecutively. `ServerFakes.swift:268–283` uses `CoreModel/CurrentValueFlow.swift:29–35`, which buffers only the newest value. Reading the fake before and after the pair produced available network 0 then available network 2. Relaying just those observed values to the real owner passed the initial zero counts and final Online, one check and one push. The ID change alone qualifies under `DataRepository/AppNetworkConnectivityMonitor.swift:12–15` and `AppNetworkConnectivityMonitor.kt:26–29`. Require delivery of the offline event before sending the return event so this case stays distinct from the handoff test.

### 5. Medium · Omitted health checks change explicit retry results

**Ran both servers and an empty-list control.** `AppViewModelTestSupport.kt:113,231–234` defaults to no checks. Retrying an offline source returns `NoHealthCheck` and leaves it Offline (`RemoteSourceConnectivityStartupCoordinator.kt:38–43`). `AppViewModelTestSupport.swift:72,124–130` installs two real probes over API stubs. Without a session, retry changed both servers to Unknown. With a saved Kavita session it changed Kavita to Online because the API stub returns a successful empty library list. Passing `[]` preserved Offline. The coder disclosed this default, but declining startup probes does not preserve explicit retry behavior. Default to the empty list.

### 6. Medium · A shared reader coordinator suppresses a pending push

**Ran with startup retry held off by unhydrated readiness.** Open a reader lease for a Kavita comic, save dirty finished progress at 100%, explicitly flush, close the lease and flush again. `AppViewModelTestSupport.kt:335–350,367,445` leaves the pending coordinator's own reader tracker at its fresh default (`AppPendingProgressFlushCoordinator.kt:33,137–144`). It sees no active lease and admits both pushes. `AppViewModelTestSupport.swift:154,164,204` shares the owner's tracker. `AppCore/AppPendingProgressFlushCoordinator.swift:136–138` excluded the open item. Cumulative push counts were **0 then 1** instead of **1 then 2**. The first, hydrated scratch run also allowed startup work, so I isolated the explicit flush before drawing this conclusion.

### 7. Medium · Manual read status writes to an extra journal dependency

**Ran with a recording journal.** Marking `kavita-cbz` read produced one journal progress call. `AppViewModelTestSupport.kt:315–319` supplies only the progress store, so Kotlin makes zero journal calls (`data/repository/…/ApplyReadStatusChangeUseCase.kt:19,69–71`). `AppViewModelTestSupport.swift:190` supplies the journal too (`DataRepository/ApplyReadStatusChangeUseCase.swift:36–42`). The ordinary fake ignores that call. Omit the journal only from this use case. Findings 6 and 7 are unlisted differences in test assembly.

### 8. Low · Reusing a fake's backing collection loses changes

**Ran with two instances given the same storage.** Kotlin keeps the supplied mutable collections in `AppViewModelTestSupport.kt:966–997,1000–1036,1115–1151`. Deleting the same stored Grimmory EPUB through the two repositories returns true then false. A Kavita download is visible to the second source, and removing a local import clears its list entry and URI for the second repository's direct getters. Swift copies the initial values in `DownloadFakes.swift:164–179,196–209` and `CatalogFakes.swift:68–78,89–101`. Both deletes returned true, the second source missed the download and the second local repository retained the document and URI. The 55 cases do not reuse those collections.

### 9. Low · The comic page fake silently accepts a negative page count

**Ran with a count of −1 for the comic.** `AppViewModelTestSupport.kt:1154–1163` constructs `List(-1)`, which throws `IllegalArgumentException`. `ReaderFakes.swift:25–32` clamps it to zero and returned an empty list. Since the Swift page-source protocol is nonthrowing, the fake can reject invalid fixture data at construction. No submitted case supplies a negative count.

## Coverage and verification

| Kotlin suite | In scope | Faithful | Weakened | Missing | Disabled | Extra |
|---|---:|---:|---:|---:|---:|---:|
| AppViewModelRemoteDownloadsTest | 15 | 14 | 1 | 0 | 0 | 0 |
| AppViewModelTest | 40 | 37 | 3 | 0 | 0 | 0 |
| Total | 55 | 51 | 4 | 0 | 0 | 0 |

Counts classify each case once by its steps and assertions. Findings 5–9 cover shared support separately. All display names matched in order. I compared the inputs and checks case by case and verified the counts by script, including 44 download and 161 owner assertions. The four weakened cases retain their assertion text. The change is when those assertions can pass or which event sequences they cover. The owner file has 87 Kotlin cases. The slice 38 preferences case and 46 later cases are excluded. No Stump case or extra Swift case was added.

The real owner, both real remote sources and their real coordinators are present. I also exercised unsupported and failing downloads, cancellation of the first blocked download, rejection of a wrong import URI and teardown of two owners with blocked selections. Both selections ended on cleanup. All 55 tests defer cleanup, and the graph retains owners before starting them (`AppViewModelTestSupport.swift:29–39,209–212`). The UI poll fails after ten seconds (`ProgressFakes.swift:13–21`). I found no unbounded wall-time poll.

I reviewed `git diff HEAD -- .`, the untracked files and the coder report. `git diff --check HEAD -- .` passed. The scratch runs used the same filter as the submitted suite. The first run exposed the deletion timeout and the startup interference described above. The isolated controls passed. I deleted the scratch file and reran the submitted target.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.947 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.949 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.950 seconds.
```

**Plan recommendation.** Keep line 43 open for the four timing corrections and shared support differences. Track the two AppCore bugs separately from this tests-only change. Leave line 64 for the remaining 46 cases. Only `ios/reviews/app-integration-1.md` was added by this review.

## What I did not check

I did not run Robolectric, the full Swift package, the simulator or live servers. I did not test physical file deletion after toast dismissal or establish how often either race occurs on a device. I compared all shared fakes by source and exercised the paths above, without independently executing every unused fake method.
