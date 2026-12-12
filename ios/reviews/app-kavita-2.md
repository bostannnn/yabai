# Slice 40 review — AppKavita part 2

## Findings

### 1. Medium — A successful dimensions response that finishes after clear changes the next lookup

**Ran** `lateSuccessAfterClear` in Swift. Kotlin result traced in `KavitaPageSource.kt:91–99, 109–129, 158–169`. Swift locations are `KavitaPageSource.swift:118–131, 147–156, 174–185`.

Request page 0 of chapter 42 with a stable active URL. Hold the first dimensions response, call `clear()`, then let the API return 800×1200 despite cancellation. Wait for the worker to finish and request the same page again. The server now reports 900×1200.

- **Kotlin** clears both maps and cancels the deferred. If the fetch still returns successfully, line 118 writes the result back. The identity check at line 126 guards only removal. The next lookup gets 800×1200 from one total API call.
- **Swift** cancels the waiter, checks cancellation after fetching and requires the request to still own its entry before writing. The next lookup fetched 900×1200. The scratch run recorded two calls.

The coder disclosed this difference. It avoids stale dimensions, but it changes observable behavior. Keep the decision open for parity review. This case requires a successful late return. An ordinary image download failure leaves previously loaded dimensions intact in both implementations.

### 2. Low — The default prefetch test accepts a different request order

**Ran** `observedOrder` in Swift. Kotlin expectation read in `KavitaPageSourceTest.kt:127–141`. Swift assertions are in `KavitaPageSourceTest.swift:83–94`.

For 12 pages settled at index 5, Kotlin compares the API log directly with `[6, 7, 8, 9, 4, 3, 2, 1]` on its test dispatcher. Swift checks a separately constructed window, then sorts the actual log. The scratch run recorded `[7, 8, 9, 3, 1, 6, 2, 4]` and both Swift checks passed. A change to the order in which the source submits the same eight pages would also pass. Check the actual submission sequence at a deterministic scheduling boundary and keep the multiset check for concurrent downloads. This is a test coverage gap. Android's test dispatcher does not establish a production network ordering guarantee.

### 3. Low — Both startup tests permit extra catalog reads and a progress write

**Ran** `startupFakeExtraCalls` with a copy of the file-private Swift fake. Kotlin cases and fake read in `RemoteSourceConnectivityStartupCoordinatorTest.kt:201–249, 298–331`. Swift uses `KavitaRemoteSourceHealthCheckTest.swift:25–44, 54–77` and inherited defaults in `KavitaAuthHelpersTest.swift:158–169`.

Run each probe with its original current or rejected token. Before checking the assertions, call `getSeries`, `getSeriesDetail` for series 12 and `updateProgress` for chapter 42 through the same API.

- **Kotlin** rejects each unexpected call with `error("Not used")`.
- **Swift** returned two empty lists and accepted the write. Both sets of assertions still passed, with library/refresh counts of 1/0 and 1/1 and the expected stored tokens.

Override those three methods in the startup fake to fail on use. The production probe made only the expected calls in the tested paths.

## Test accounting

All 40 case names matched in order. The 100 tests in `source/kavita` split into 62 from slice 39 and 38 here. Two more come from the app startup suite. The 21 Swift additions are separate.

| Kotlin suite | Faithful, including necessary adaptations | Weakened | Missing |
|---|---:|---:|---:|
| AppKavitaCoordinatorTest | 8 | 0 | 0 |
| KavitaCoverRepositoryTest | 3 | 0 | 0 |
| KavitaPageSourceTest | 26 | 1 | 0 |
| RemoteSourceConnectivityStartupCoordinatorTest, Kavita only | 0 | 2 | 0 |
| **Total** | **37** | **3** | **0** |

Of the coder's 18 adaptations, 17 preserve the applicable assertions. Swift cancellation has no message payload. The coordinator tests check the thrown type and unchanged store. The image, filesystem, task-gating and second-session-read substitutions preserve the other tested outcomes. The two startup cases retain their explicit assertions but lose the fake's rejection of extra calls.

## Scope and verification

**Only review file added** — `ios/reviews/app-kavita-2.md`. Removed the temporary `YabaiKit/Tests/AppKavitaTests/Slice40Scratch.swift`. Reviewed the tracked diff and untracked slice files, including the new request wrapper, package dependencies, test helper visibility, `KavitaTestSupport.kt` and the coder's report.

Compared all fourteen Kotlin files with their Swift counterparts, grouped here by responsibility.

- `AppKavitaCoordinator.kt`, `AppKavitaRemoteSource.kt`, `KavitaRemoteSourceHealthCheck.kt`
- `KavitaPageSource.kt`, `KavitaContentRepository.kt`, `KavitaCoverRepository.kt`, `KavitaCoverAccess.kt`, `KavitaBookDescriptionSource.kt`
- `KavitaProgressSyncService.kt`, `KavitaCollectionClientAdapter.kt`, `KavitaReadingListClientAdapter.kt`, `KavitaWantToReadAdapter.kt`, `KavitaJournalSessionClientAdapter.kt`, `KavitaSourceJournalPusher.kt`

**Wiring** — Compared the table with `KavitaSourceModule.kt:34–192` and built the listed Swift bindings in a scratch test using test secure storage and an in-memory database. Verified primary-address preference clears only the active address, reading lists precede collections, and the unconfigured probe consumes no startup budget. The report accounts for the Android page wrapper by retaining the concrete page source for cache operations. Hilt assembly stays with line 45.

**Additional probes** — Checked saved-account matching, password isolation, the HTTP backup warning, fast sync with a removed item and upload warning, and failure or cancellation during cover clearing. Exercised primary timeout followed by backup renewal for pages and health checks, saved tokens and active address, missing sessions, empty list edits, progress failure classification, journal errors, description retry, and cover and document failures. With a live caller and a cancelled page URL request, the shared reader returns `Page load was interrupted.` as in Kotlin. Cancelling the caller itself throws. The existing suite also checks cancellation during chapter lookup without falling back to bytes.

`git diff --check HEAD -- .` produced no output. Ran `scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests` with the nine temporary checks and again after removal. Both final runs exited 0.

```text
✔ Suite Slice40Scratch passed after 0.021 seconds.
✔ Test run with 151 tests in 14 suites passed after 0.049 seconds.

✔ Test "sync fetches kavita series details serially" passed after 0.046 seconds.
✔ Suite KavitaCatalogSyncServiceTest passed after 0.047 seconds.
✔ Test run with 142 tests in 13 suites passed after 0.047 seconds.
```

## What I did not check

Kotlin results are from source and test assertions. I did not execute Android, run the unfiltered package suite, contact a live server, exercise the device Keychain or assemble the iOS app. I did not re-review unchanged slice 39 internals or test every possible task interleaving.

**Suggested IOS_PORT_PLAN.md entry** — Line 40 implemented and reviewed. Keep parity open for the late dimensions response and the three weakened cases. The filtered suite passes 142 tests. Line 45 assembly and on-device verification remain open.
