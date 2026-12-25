# Settings and sources on iPhone, Loop's look • coder's report

25 December 2026. Written by Claude, not Codex: the user's choice for this part only, because Codex was out of usage.
**The independent Codex review is still open.** The brief for it is [loop-settings-review-brief.md](loop-settings-review-brief.md);
the owner had the iPhone part merged and released in 0.53.0 without waiting for it.

It ports commits `93fa6aa9` ("Give Settings, servers and adding a source Loop's look on Android") and `c7efb6c5` ("Explain
server faults in plain words and show full volume titles in Downloads"). The Swift is commit `bd8b81a0`,
with two fixes after it: `34ade99a` (the freeze) and `59d10507` (the empty page).

## 1. Kotlin covered

| Kotlin | Swift | Notes |
|---|---|---|
| `SettingsPage.kt` (`SourceTopic`, `SourceDetail`, parents, keys) | `FeatureSettings/SettingsPage.swift`, `SettingsPage+Views.swift` | Same keys. `SettingsRoute.child` is the second push: a notice, or a server's own page. |
| `SettingsScreen.kt` | `SettingsScreen.swift` | One entry per topic. |
| `RestoreAccountOnLeave.kt` | `RestoreAccountOnLeave.swift` | A modifier the app mounts on the frame, because a hidden tab's views hear nothing. The rule itself is `RestoreAccountOwner.update`. |
| `SourceSettingsPage.kt` | `SourceSettingsPage+Views.swift` | `ServerRowPresentation`, `SourceAccountOwner`. |
| `SourceActionRows.kt` (`CoversLine`, `coversLine`) | `SourceActionRows.swift` | Keeps the iPhone's monotonic `SyncBar`. |
| `CoverCachePage.kt` | `CoverCachePage.swift` | Replaces `CoverCacheSheet.swift`. |
| `ReadingDefaultsPage.kt` | `ReadingDefaultsPage.swift`, `ReadingDefaultsPage+Views.swift` | |
| `ServerConnectionForm.kt`, `ServerProblem.kt` | `ServerConnectionForm+Views.swift`, `ServerProblem.swift` | One column at every width. |
| `SourceStartPage.kt`, `ConnectionStep.kt`, `SourceStartFlow.kt`, `SyncedBooks.kt` | `SourceStartPage.swift`, `ConnectionStep.swift`, `SourceStartFlow+Views.swift` | |
| `SyncStatusSettingsPage.kt` | `SyncStatusSettingsPage.swift`, `SyncStatusSettingsPage+Views.swift`, `SyncSettingsProjection.swift` | Rows carry `itemId`, groups `sourceType`. |
| `LicensesSettingsPage.kt` | `LicensesSettingsPage+Views.swift` | |
| `SourceMark.kt`, `DrawerOrderSettingsGroup.kt` | `FeatureNavigation/SourceMark.swift`, `SourceOrderSettingsGroup.swift` | |
| `RemoteSourceConnectionController.kt` (`cancelConnect`, `savedLibraries`) | `AppCore/RemoteSourceConnectionController.swift`, `StoredSessionObservation.swift` | |
| `DownloadsSheet.kt` (`titleMaxLines`) | `FeatureDownloads/DownloadsSheet.swift` | A row's title takes two lines. |
| `LoopSettingsLayout.kt`, `LoopSecondaryAction` | `YabaiUI/LoopSettingsLayout.swift`, `LoopSecondaryAction.swift` | New files. |

New on the iPhone only: `YabaiUI/AppPageBar.swift`, the quiet page title beside Back that Android draws in its own bar;
`FieldDraft.swift` and `LiveServers.swift`, for the two faults in section 4.

## 2. Tests

- Ported: `RestoreAccountOnLeaveTest`, the two account-form cases of `RemoteSourceConnectionLifecycleTest`, the new
  cases of `SettingsPageTest`, `SettingsHubLabelsTest`, `ServerConnectionFormTest`, `SettingsLayoutTest`.
- Added: a server's row and problem, following a reconnect to its end, both syncs, the covers page's figure, details
  edited over a saved server before the first sync, the queue's covers and timing. The four new pages render at 393 points.
- Changed on purpose: the expectations that named the old sheets, "Edit"/"Done", the two-column form and the joined
  list of failed titles.
- Not ported: "turning the device keeps what was typed" (an Android activity recreate; the iPhone does not rebuild).
- `FieldDraftTest` and `LiveServersTest` cover the two iPhone faults in section 4.
- UI tests: `LoopOfflineServerTests` follows the new pages and checks that a half-typed address is dropped on Back and
  on Cancel. It also accepts a form without built-in addresses, declines iOS's offer to save the password, scrolls to a
  book under the tab bar and takes its server's port from `LOOP_FIXTURE_PORT`.
  `LoopSettingsWalkthrough` is new and photographs every page under Loop's scene names, a broken and a good file, a server
  without its password, a long downloads list, and Edit account left by the Settings tab.

## 3. Mapping decisions, for the reviewer to weigh

1. **A tap reaches the app a turn later** (`run` in the app's `SettingsRoute.swift` uses the main queue). So a
   reconnect counts as answered only when the connection changes (`SourceAccountOwner`), and over a saved account the
   first launch waits until it has seen the sign-in running (`awaitsStart` in `SourceStartOwner`).
2. **`cancelConnect` keeps the libraries** that `withStoredSession` clears, or puts back the last ones read from the
   cache, so the reading defaults don't vanish after a cancelled edit.
3. **Leaving the form**: Back restores the saved server and ends a sign-in; another tab restores it too, but lets a
   sign-in under way finish. As in Kotlin.
4. **The form's advice** is always "check the address", also when signed in, since the form is where it is changed. The
   server's page keeps "Showing what's on this device".
5. **Kept from the iPhone**: the app's `connection.unreachable` where Android reads the message, the drag handle beside
   the arrows, the sentence on Source order, the system file picker.
6. **First launch in two columns** when the height is compact or the width is 840 points or more, never at
   accessibility text sizes.

## 4. Faults found by running the app

| Fault | Where | Fix |
|---|---|---|
| Quick typing in the server form could lose letters: a key reaches the app a turn later, and the field took the older text back. In `main` too. | iPhone | `FieldDraft`: the field keeps its own text until the app has caught up. |
| After a half-typed address and Back, the server's page showed the sign-in form until something else changed, though the account was restored. SwiftUI skips a page's refresh while the page above slides off. | iPhone, new pages | `LiveServers`: open pages read the servers from an observed object. |
| Reading defaults left the server's page during a sync and after one that failed. In `main` too. | Both | `RemoteSourceConnectionController` keeps the last known libraries. The Kotlin has the same fix and test. |
| Typed text in `LoopNameField` and `LoopDescriptionField` grew twice with larger text; an address showed only "http…". Lists' rename form too. | iPhone, shared | One scale. No change at the standard size. |
| At the largest text size, words broke in two: Settings, the headlines of adding a source, Suggestions. "12 covers didn't download" was cut. | iPhone | Titles shrink, wrap or grow at a title's rate. |
| An empty source in the source menu had a bare icon instead of its mark. | Both | `SourceMark`. |
| "Choose another", after a file that can't be opened, was a button in the old flat style. | iPhone | `LoopPrimaryAction` in `LibraryImportSheet.swift`. |
| Settings' own list could show a server's old state after Edit account was left by the Settings tab. | iPhone, new pages | The list reads `LiveServers` too. |
| A server's fault showed its raw text ("503 …", "unexpected end of stream"). | Both | `ServerProblem`: "Kavita isn't working right now.", the raw text behind Details. |
| Volumes of one series looked the same in Downloads, because the title was cut before the number. | Both | Two lines. |
| The Settings tab, tapped on a second page (Edit account, or a licence's text), left an empty page with only Back on it. `main` closes a licence's text the same way. | iPhone | A page that slides off keeps old bindings and reported "back to the server" after everything had closed. `SettingsRoute.current`: the bindings ask for the app's page now. |
| **The app could freeze for good** when a page closed while its covers were loading. `AsyncMutex` woke a waiting task inside its own lock, while the task's cancellation, on the main thread, waited for that lock. In `main` too. | iPhone, shared (`DataRepository`) | Continuations are resumed after the lock, as `ComicAsyncSemaphore` already does. The new test froze on the old code in the first rounds and passes 5,000 rounds now. |

Found and left alone, because it is a shared piece: a message at the bottom lies over the tab bar and takes its taps for
up to six seconds.

## 5. Commands and results

On the final code (`59d10507`), 26 December:

| Command | Result |
|---|---|
| `scripts/kit-test.sh` | 4,024 tests in 672 suites and 28 targets, all passed on the first run (long-known theme differences count as known issues) |
| `xcodebuild build-for-testing`, iPhone 17 simulator, iOS 27.2 | TEST BUILD SUCCEEDED |
| UI walks | 16 passed, 2 failed, 2 not run; the user then asked to stop testing |

- Passed: `LoopSettingsWalkthrough` 5 of 6, and 11 of `LoopOfflineServerTests`.
- Failed, **not repeated**: `testLoadingGridPlacement` (the busy Mac used up the app's five-second limit while the test server held its
  answer; the app said it can't reach Kavita, as it should) and `CISmokeTests` (needs a new install; an earlier walk had already
  answered "Not now").
- Not run on the final code: `testRejectedListWrite` and `testLongDownloadsList`.
- These four had all passed earlier, before the last two fixes.
- `testLeavingTheFormByTheTab` had failed four times before the final code: twice on the empty page and once on the freeze (section 4),
  and once because iOS makes the tab bar small after scrolling, which the test now undoes.

## 6. Deviations and questions

- The iPhone app is upright only, so its first launch never uses the two columns. The code has them, as Kotlin does.
- Not checked: a real iPhone, VoiceOver by ear (labels are asserted), an old saved account from a released build.
- No question is open for the coder. For the owner: whether the message at the bottom should sit above the tab bar.

`IOS_PORT_PLAN.md` has its Status and Discussion log entries of 25 December; `ios/parity/journal-lists-downloads-settings.md`
has a note. No parity line is ticked.
