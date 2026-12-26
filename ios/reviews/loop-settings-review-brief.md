# Brief for the independent review: Settings and sources on iPhone

For a fresh Codex session (the owner says Codex is available again, 26 December 2026). Claude wrote this Swift, so
this review is the only independent one. The owner had the iPhone part merged and released in 0.53.0 without
waiting for it, so findings become fixes on `main`.

```bash
STEFANIA_MEMORY=off codex exec -C ios -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o /tmp/loop-settings-review.md "$(cat ios/reviews/loop-settings-review-brief.md)" < /dev/null > /tmp/loop-settings-review.log 2>&1
```

**Task.** Read `AGENTS.md`, then the coder's report `reviews/loop-settings-swift.md`. Compare the Swift with the Kotlin
it ports and write `reviews/loop-settings-review.md`: findings in priority order, each with the failing steps, the Swift
and Kotlin lines, and whether you ran it or read it. Change no source file. Temporary probe tests are fine; remove them.

**The change.** In `main`: the Kotlin is commits `93fa6aa9` and `c7efb6c5`; the
Swift is `bd8b81a0`, then two fixes, `34ade99a` and `59d10507` (`git diff c7efb6c5 59d10507 -- ios`). The files are paired in the
coder's report, section 1.

Added since: `4051cf2f` (`git show 4051cf2f`), after 0.53.0. The "Add a source" form could go on redrawing itself for up
to two minutes, because one `navigationDestination(isPresented:)` was declared inside another
(`SourceStartFlow+Views.swift`). The flow now has one list of open pages. No Kotlin pair: review it on its own.

**Look hardest at**

1. Accounts and credentials. `AppCore/RemoteSourceConnectionController.swift` `cancelConnect`: can any order of typing,
   Connect, Cancel, Back, tab change and relaunch lose a stored session, keep a typed address, or show a password?
2. `RestoreAccountOnLeave.swift` and where the app mounts it (`YabaiApp/UnifiedReaderScaffold.swift`): is every way out
   of Edit account covered, including Settings' own tab tapped twice, a swipe back that is cancelled, and Library ›
   source menu?
3. `SourceStartOwner` (`SourceStartFlow+Views.swift`): the first sync starts exactly once after a sign-in made here,
   never for a restored session, never after Cancel, and once after a reconnect from Edit details.
4. `SourceAccountOwner`: the account page closes only after its own reconnect worked.
5. Words and states against the Kotlin: `coversLine`, `serverProblem`, `uploadProblem`, the queue's timing line,
   `firstSyncState`.
6. `FieldDraft.swift`: can the field and the app's value ever stay apart, for example after a restore, a used-up password or
   very quick typing and deleting?
7. `LiveServers.swift`, `StartServer` in `SourceStartFlow+Views.swift` and the hub in `SettingsScreen.swift`: does any page still
   show a server's old state, or act on an old entry?
8. `SettingsRoute.current` (`SettingsPage+Views.swift`): two pushes closing at once, by the Settings tab, by Back held down and
   by a swipe back that is cancelled. No order may leave an empty page or open one nobody asked for.
9. `DataRepository/AsyncMutex.swift` (`34ade99a`), shared by sign-in, downloads, covers and progress: order, cancellation and the
   handed-over permit must be as before; only the moment of `resume` moved out of the lock.
10. VoiceOver labels of the rows that became buttons (Edit account, Sync now, Fast sync, Cached covers), and larger text.
11. `4051cf2f`: does the one list of pages open, close and go back as before (Add a source, Reconnect, Edit details,
    Back, a swipe back, a finished sign-in)? And can the similar pair in
    `ios/YabaiKit/Sources/FeatureSettings/SettingsScreen.swift` redraw itself the same way (a destination declared by a
    page that is itself a destination)? Say what would set it off, or why it cannot.

**Out of scope**: the readers, Translation, search, filters, sort; exotic input (the tolerance is in
`IOS_PORT_PLAN.md`, Decisions); whether the look matches Loop, which was judged on pictures in
`output/captures/loop-settings/Compare.html` and is the user's to accept.

**Run**, only these targets, and always through the lock, because other sessions build on this Mac:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureSettingsTests|FeatureNavigationTests|AppCoreTests|YabaiAppTests|YabaiUITests'`.
Every other build or test run of yours goes through `lockf -k /tmp/yabai-heavy.lock` too; waiting for it is normal. No
`xcodebuild` and no simulator. Do not commit.
