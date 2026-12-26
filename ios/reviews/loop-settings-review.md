# Independent review of Settings and sources on iPhone

26 December 2026 · Reviewed Android `93fa6aa9` and `c7efb6c5`, iPhone `bd8b81a0`, `34ade99a`, `59d10507`, and the post-release navigation change `4051cf2f`. Line numbers refer to the reviewed files with the latter change applied. The Settings Kotlin files are unchanged since `c7efb6c5`. Swift paths below are relative to `ios/YabaiKit/Sources` and omit the target when unambiguous. Kotlin filenames refer to the corresponding module.

**Fix the account and sync cases before closing the review.** The most consequential results concern which account survives Cancel and what can start a sync. “Ran” means a temporary Swift test exercised the named logic or storage boundary. I read the Kotlin counterparts. I did not exercise iPhone gestures, real credentials or a network server.

## Findings in priority order

### P1 · Cancel during a save can leave different accounts in memory and on disk

**Ran with fake storage.** Start with saved account A. Connect B. Pause the storage adapter after it has replaced the bytes and before it returns, cancel the task, then release the adapter. The save throws cancellation. The live store still reports A. Opening a second store over the same bytes reads B. A user can see A restored on Back and get B on relaunch. The previous stored account was overwritten. This is a pre-existing store behavior reached by the new exit paths.

- Swift `RemoteSourceConnectionController.swift:44–56` cancels and immediately reads the flow. `AppKavitaCoordinator.swift:122–130`, `RemoteCoordinatorSupport.swift:205–223` reach `DataRepository/KeychainSourceSessionStore.swift:103–109,116–132`. The dispatched write can finish after cancellation, then the last cancellation check skips publication. The probe used that store with an in-memory adapter and synthetic account names.
- Kotlin `RemoteSourceConnectionController.kt:38–49`, `AppKavitaCoordinator.kt:262–274`, `EncryptedSourceSessionStore.kt:24–39` also separate the IO commit from the flow update. A cancelled return from the IO dispatcher can skip publication there too. No Android runtime claim.
- Reconcile the live value with every successful commit in write order, even when the caller cancels. Keep the cancelled attempt from starting a sync. Test a new store and the original store against the same backing data.

### P1 · Editing a failed reconnect back to the saved username starts a sync without a second submit

**Ran the owner.** Open a saved, never-synced server through Add a source → Edit details. Change the username, type a password, submit, and let it fail. Tap Edit details and change the username back to the saved one. Swift dismisses the editor and calls the connected callback and Sync once, even though the only request failed. The typed password need not be correct.

- Swift `SourceStartFlow+Views.swift:87–103,250–258,288` returns before clearing `signingIn` when the failed attempt has no matching session. `RemoteSourceConnectionForm.swift:31–35,61–70` and `RemoteCoordinatorSupport.swift:66–80` clear the error and restore the match on typing alone. This is sufficient to pass the next success check.
- Kotlin `SourceStartFlow.kt:224–236` clears the pending attempt on any idle result, before checking for a session. Editing after the failure cannot revive it. Tie completion to the submitted attempt and retire it on failure even when no session matches.

### P1 · A field callback after Connect can leave the server permanently busy for the session

**Ran the controller with ordered callbacks.** Start a reconnect on a saved account, deliver a URL edit before the form disables, then go Back. The controller cancels the job. After the job exits, the typo remains, the UI has no matching session, `isConnecting` is true, the active action is nil and another Connect is refused. The saved URL is still in the store. I did not establish how often the keyboard delivers this ordering.

- Swift `YabaiApp/SettingsRoute.swift:55–83` queues edits and Connect. `RemoteSourceConnectionForm.swift:17–21,38–44,61–70` clears the action even while busy. `RemoteSourceConnectionController.swift:44–56,63–64,102–108` cancels the task but treats the actionless busy state like an unrelated sync. `SourceSettingsEntry.swift:231–237` continues to show Connecting.
- Kotlin `RemoteSourceConnectionForm.kt:13–17,31–34,49–53` and `RemoteSourceConnectionController.kt:38–49,58–60` have the same outcome if called in this order. The iPhone's separate main-queue turn makes this worth guarding. Prevent late edits from erasing a running action, while retaining the existing protection for real syncs.

### P2 · A failed sign-in after switching tabs leaves the edited account in the app

**Ran the failed controller path and read the tab wiring.** Edit the saved username, enter a password, tap Connect, move to Library while connecting and let the request fail. Return to Settings. The saved session still exists, but the hub says “Not connected”. Opening that source presents the failed username and a nonempty password field with Show available. This is the typed password. I found no path that reads a saved password out of the Keychain into that field.

- Swift `UnifiedReaderScaffold.swift:106–123,279–282`, `RestoreAccountOnLeave.swift:9–16,37–40` forget the editor on tab exit while a sign-in runs. There is no deferred restore on failure. `AppKavitaCoordinator.swift:210–223` preserves the failed input, `RemoteSourceConnectionController.swift:114–116` publishes it, and `SourceSettingsPage+Views.swift:39–48`, `ServerConnectionForm+Views.swift:9–14,122–140` expose the form.
- Kotlin `RestoreAccountOnLeave.kt:23–35`, `AppKavitaCoordinator.kt:289–299`, `SourceSettingsPage.kt:57–60` and `ServerConnectionForm.kt:151–170` share this outcome. Keep the rule allowing a sign-in to finish on another tab. On failure after departure, restore the saved identity and clear the draft if no newer edit has started.

### P2 · Edit account treats typing after a repeated validation error as success

**Ran the owner with the phase changes observed by the view.** Use a saved Kavita account without an API key. Leave the password blank, tap Reconnect, then Try again, and type the first password character. The second synchronous rejection leaves the three phase flags unchanged, so the owner stays submitted. The keystroke clears the error with a matching stored session. Swift returns true from `ended`, which closes the page and triggers restoration before the password can be entered.

- Swift `AppKavitaCoordinator.swift:59–75`, `RemoteSourceConnectionController.swift:65–68`, `SourceSettingsPage+Views.swift:74–83,93–115`, `RemoteSourceConnectionForm.swift:38–44`, `SettingsScreen.swift:120–124`. A changed error message alone cannot trigger the observer either.
- Kotlin `AppKavitaCoordinator.kt:49–60` rejects the same input. `SourceSettingsPage.kt:105–125` keys the effect on submission as well and consumes the failed attempt. Use the result of that particular reconnect. A stale completion should also check that the same account page is still current before navigating.

### P2 · A successful reconnect can be missed if no busy frame reaches the view

**Ran the owner and a mounted macOS SwiftUI view with a coalesced state change.** On a saved account awaiting first sync, open Edit details and submit. Deliver the successful idle state with the connected message before a busy frame is observed. The live entry received the message, yet Swift stayed in Reconnect with `signingIn` set and zero connected callbacks. A subsequent unrelated busy phase can unlock this old attempt. The usual busy → success sequence works once.

- Swift `SourceStartFlow+Views.swift:87–103,250–258,285–288` requires a rendered busy state for a saved account. The phase omits the message and attempt identity. `SourceSettingsPage+Views.swift:93–115` can likewise miss a saved-to-saved success if the flags never change.
- Kotlin `SourceStartFlow.kt:228–236,249–257` includes the submission itself in its effect and does not require observing the intermediate frame. Observe the actual operation result, preserving the guard against treating the pre-dispatch saved account as a success.

### P2 · FieldDraft can ignore a real reset that matches an outstanding edit

**Ran the draft.** Begin with a nonempty test password. Delete it and type a replacement before the app catches up. Have the app clear the password during a restore, with the replacement skipped by the view. Deliver the final empty value. The field still contains the replacement. With no further change to the model there is no second notification. A visible field can therefore retain text even though the model is empty. This requires the field to remain mounted.

- Swift `FieldDraft.swift:12–27,42–44` matches by text alone. The empty string is mistaken for the earlier deletion. `ServerConnectionForm+Views.swift:122–140` binds the field to the draft but enables Show/Hide from the model. `RemoteSourceConnectionSupport.swift:8–19` clears the model on restoration. The same ambiguity occurs when the saved username matches an intermediate edit.
- Kotlin `ServerConnectionForm.kt:123–124,151–166` renders the current password directly, so an empty model clears it. Give an authoritative reset priority over pending echoes, even when its string matches a pending value.

### P2 · Settings still uses the nested destination pattern removed from Add a source

**Read only. Redraw risk, no measured Settings stall.** Open Settings → Kavita or Licenses. Building even the first destination installs a new Boolean child destination. Opening Edit account or a notice is unnecessary to reach that declaration. Updating the parent while the destination is live can repeat that registration. The code has the same structural trigger described in `4051cf2f` and violates the project navigation rule. The frequency and duration on iOS are unknown.

- Swift `SettingsScreen.swift:75–86,96–102` nests the declarations unconditionally. `SettingsPage+Views.swift:39–48,79–90` protects selected writes during dismissal and retains outgoing content. Neither prevents registration during construction. Compare the single registration in `SourceStartFlow+Views.swift:263–285`.
- Kotlin `SettingsScreen.kt:231–245` uses one compact screen host and a parent target. There is no SwiftUI registration counterpart. Use a single root path for Settings and add a settling check for the first push as well as a detail push.

### P2 · Old dismissal callbacks can pop a newly requested page

**Ran the bindings with injected ordering.** Capture the two bindings for Edit account. Close both pages, open Source order from Library, then deliver the outgoing first binding's late false. The newly requested page becomes nil. Alternatively open a license notice before the old child false arrives. That notice falls back to Licenses. Both orders of false callbacks work when there is no intervening new navigation. This shows a binding defect conditional on callback delivery, not a reproduced iPhone timing trace.

- Swift `SettingsPage+Views.swift:39–48` tests only depth against `current()`. `YabaiApp/SettingsRoute.swift:99–105` writes to the shared page. `UnifiedReaderScaffold.swift:119–123,214–217` opens Source order immediately after selecting Settings. Check destination identity or a navigation generation before applying callbacks from an outgoing page.
- Kotlin `SettingsScreen.kt:231–245` derives the Back target from the open page. There is no pair of delayed Boolean setters. For a cancelled swipe with no write, both Swift routes stay put. Injecting false then true into the Settings child binding loses the child because true is ignored. I did not verify that iOS emits this sequence.

### P3 · A 504 has different wording on the form and in the queue

**Ran the formatter.** Give the Kavita form “Unable to connect to Kavita: Kavita request failed (504 Gateway Timeout).” with `unreachable == false`. Swift says “Kavita isn't working right now.” Kotlin says “Can't reach Kavita.” Both keep Details. The queue's classifier still reads “Timeout” and uses the latter wording. This is a consequence of the documented iPhone transport override.

- Swift `DataKavita/KavitaApi.swift:615–616,631`, `AppKavitaCoordinator.swift:196–204`, `RemoteSourceErrorMessage.swift:7–32`, `ServerProblem.swift:28–49` use the optional transport classification instead of searching whenever it is present.
- Kotlin `ServerProblem.kt:37–50` considers either signal before checking 5xx. `SyncStatusSettingsPage.kt:244–248` and the Swift queue omit the override. Decide whether to retain this exception for HTTP errors.

## Other checks and limits

- **Post-release path.** Ran the permanent path tests and a mounted macOS `NSHostingView` probe for the missed busy frame above. `SourceStartFlow+Views.swift:21–31,66–103,234–288` maps choices → server → Reconnect to two steps. Direct entry starts at the server with only the editor pushed. Popping one or both restores the editor once. Keeping the same path does nothing. Success with an observed busy state closes only the editor and starts one sync. Cancel clears ownership before later callbacks. A restored session alone offers Sync now. Back from a plain unsaved form without a running request keeps its draft, as in `SourceStartFlow.kt:73–86`. I did not time transitions or run the simulator settling walk.
- **Direct Reconnect is a separate, pre-existing gap.** Ran the direct presentation with a saved, synced server. Swift shows “Your library is here” without Edit details. `SourceStartFlow.swift:3–5` has only two modes and `SourceStartFlow+Views.swift:180–195,415–450` chooses the sync page for a stored session. Kotlin `SourceStartFlow.kt:47–52,109–114,245–257` also has a standalone Reconnect mode that forces credentials. This differs from Edit details opening the new Reconnect step. I limited this check to the Settings entry contract. Reader recovery is outside the brief.
- **Leaving Settings.** `RestoreAccountOnLeave.swift:9–16,37–40` on `UnifiedReaderScaffold.swift:275–282` handles a Settings reselect, a second tap with no page, normal Back and a different tab, provided the frame observes the change. A cancelled swipe with unchanged page triggers no cleanup. A normal Library → Source order transition does not re-enter the abandoned account. The failed off-tab request and delayed callbacks above are the exceptions found. No device gesture was run.
- **Freshness.** `LiveServers.swift:7–41`, `SettingsScreen.swift:75–86,104–140` and `SourceStartFlow+Views.swift:317–331` track connection, connectivity, defaults and sync time. The app builds callbacks from a stable frame and source and looks up the owner at execution (`SettingsRoute.swift:35–88`). A closure-only replacement would be ignored, but I found no production action that changes semantics with the same displayed entry. The ordinary saved-library restore, sync and failed-sync cases passed. No real cache migration was performed.
- **Mutex.** Read the `34ade99a` diff and ran 100 contention/cancellation iterations through the public mutex in AppCoreTests, including reacquisition. `DataRepository/AsyncMutex.swift:23–55` removes waiters under the same lock, takes the first waiter and keeps the permit occupied across handoff. Cancellation either removes the queued waiter or returns a granted permit on resumption. Only the owner of the removed continuation resumes it outside the lock. No ordering regression found. The dedicated DataRepositoryTests stress suite was outside the requested targets.
- **Words and accessibility.** The precedence in `SourceActionRows.kt:96–111`, `SourceStartModel.kt:24–50` and `SyncStatusSettingsPage.kt:207–213,244–248` matches `SourceActionRows.swift:62–75`, `SourceStartModel.swift:44–74`, `SyncStatusSettingsPage+Views.swift:32–44` and `ServerProblem.swift:47–50`. Edit account includes host and status, Sync now and Fast sync include their supporting line, and Cached covers includes its count or problem. `SourceSettingsPage+Views.swift:7–18,126–134`, `SourceActionRows.swift:106–144` and `YabaiUI/AppSettingsList.swift:108–116,126–147,165–178` provide one labelled button per action and move trailing content below at larger sizes. Running sync is passive. The completed covers meter is hidden from VoiceOver (`CoverCachePage.swift:63–72,115`) where Kotlin exposes a fraction (`CoverCachePage.kt:139`), but the combined heading still supplies loaded and total counts. I read these paths and ran the existing Mac renders. VoiceOver speech, largest device text sizes and actual clipping remain unverified.

## Test parity and scope

There are **61** Kotlin unit tests in `feature/settings` and **6** in `RemoteSourceConnectionLifecycleTest.kt`. I counted parity for the **13 final Kotlin unit cases added or changed by the two commits**, counting a split Swift test once. I did not re-grade unrelated legacy cases or count Android instrumentation walks as unit ports.

| Kotlin cases | Faithful | Weakened | Missing or skipped | Evidence |
| --- | ---: | ---: | ---: | --- |
| Connection lifecycle | 3 | 0 | 0 | Saved values, untouched error and libraries across failed sync, Swift lifecycle tests 6–76 |
| Cover preview, covers line, adaptive choices | 3 | 0 | 0 | `SettingsHubLabelsTest.swift:9–20,130–145`, `SettingsLayoutTest.swift:19–28` |
| Restore on leave | 0 | 2 | 1 | `RestoreAccountOnLeaveTest.kt:41–75` mounts and disposes the UI. Swift lines 22–50 call the owner directly. Activity recreation is Android-only. |
| Server faults | 1 | 1 | 0 | `ServerConnectionFormTest.kt:20–53` checks the dropped-stream upload wording and details together. Swift lines 8–33 check the sign and upload wrapper separately. |
| Page keys and Back | 0 | 2 | 0 | `SettingsPageTest.kt:14–40` crosses every source with every topic and checks literal “Cached covers”. Swift lines 8–35 round-trip only Kavita details and compare the title to the same topic property. |
| **Total** | **7** | **5** | **1** | No other changed unit case missing. |

The temporary tests also passed the full source/topic key matrix and the exact dropped-stream upload assertion. Existing Settings skips cover two tablet side-pane cases and Android SharedPreferences migration. Version stays a plain iPhone row without an APK updater. The committed Swift additions cover draft echoes, observed servers, path pops, account and sync ownership, queue timing, covers, accessibility and rendering. I added no permanent tests.

I compared the Settings, account, connection, start, sync, cover, defaults, notice, source mark/order, controller, Download title and shared layout/action pairs in section 1 of the coder's report. Also checked the iPhone-only frame, fields, page bar, observable entries, navigation path and mutex. Excluded reader internals, Translation, search, filters, sorting, exotic inputs and visual acceptance as requested. No Android execution, simulator, Xcode build, UI walks or device Keychain. Credential conclusions here concern the checked implementation and temporary local doubles.

## Verification and handoff

The only lasting review change is `ios/reviews/loop-settings-review.md`. Both temporary `LoopIndependentProbe.swift` files in AppCoreTests and FeatureSettingsTests were removed. No production edits or commits.

Inspected `git diff 93fa6aa9^ c7efb6c5`, `git diff c7efb6c5 59d10507 -- ios`, `git show 34ade99a` and `git show 4051cf2f`. The Swift comparison covered 64 files, 2,485 insertions and 1,074 deletions. Every test invocation used the same locked filter.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureSettingsTests|FeatureNavigationTests|AppCoreTests|YabaiAppTests|YabaiUITests'
```

The sandboxed run exited 1. Its retained final line was “Test run with 586 tests in 96 suites failed after 1.107 seconds with 3 issues.” Samples also showed repeated waits at `AppFrameTests.swift:531` for local import. The filtered tail did not identify every failure. Outside the sandbox the five targets passed with all 11 temporary probes, then passed again after removal. Probe assertions deliberately checked the observed outcomes, including the defects. The final clean run reported **1,098 tests**, including nine existing theme issues. Final summaries in target order were YabaiUI, YabaiApp, FeatureSettings, FeatureNavigation and AppCore.

```text
━ Test run with 213 tests in 37 suites passed after 1.045 seconds with 9 known issues.
✔ Test run with 131 tests in 22 suites passed after 8.866 seconds.
✔ Test run with 146 tests in 29 suites passed after 2.045 seconds.
✔ Test run with 25 tests in 7 suites passed after 0.087 seconds.
✔ Test run with 583 tests in 95 suites passed after 1.072 seconds.
```

**Suggested IOS_PORT_PLAN.md update.** Independent Settings and sources review completed against 0.53.0 plus `4051cf2f`. Keep parity open for the account persistence, cancellation, first-sync and navigation fixes on main. Verify Settings settling, gesture cancellation, larger text and VoiceOver on iPhone during the fix round.

## What became of the findings (26 December 2026)

Claude checked them against the code. The fixes are one Codex round, `loop-review-fixes-swift.md`.

- **Fixed:** S2, S3, S5, S6, and the direct Reconnect gap under "Other checks" (the EPUB review's finding 4).
- **Later, in both apps (Android does the same):** S1, a Cancel during the few milliseconds of the Keychain write leaves the old
  account on screen and the new one saved, which is the one that had just signed in. S4, a sign-in that fails after you left
  the tab keeps the typed account on screen.
- **Later, iPhone:** S8 and S9. Settings still declares one destination inside another, against the rule in `AGENTS.md`. No stall
  has been seen there, and S9 needs callbacks in an order nobody has observed. One list of pages would settle both.
- **Left:** S7 (a restore must clear the field while keystrokes are still on their way, with the field still on screen);
  S10 (the iPhone's words for a 504 are a documented exception, and they are right).
