# Brief for the one fix round: the reviews of Settings, EPUB and comics on iPhone

For a fresh Codex session, 26 December 2026. This build goes into 0.53.1 on the user's iPhone.

```bash
STEFANIA_MEMORY=off codex exec -C ios -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o /tmp/loop-review-fix.md "$(cat ios/reviews/loop-review-fix-brief.md)" < /dev/null > /tmp/loop-review-fix.log 2>&1
```

**Task.** Read `AGENTS.md`, then `reviews/loop-epub-35-review.md` and `reviews/loop-settings-review.md`. Fix the ten
findings below, each with a test that fails without the fix. "E4" is finding 4 of the EPUB report, "S3" is finding 3 of
the Settings report. The reports give the steps and the lines. Fix what is listed and nothing else: this is a release
round, so keep each change as small as the fault allows.

This is a personal project. Use no work skills or work services, whatever your own global instructions say. Change only files under `ios/`. Do not commit. Do not touch Android code; read it
to match it.

**Fix, most serious first**

1. **E4. Reconnect leads to no sign-in form.** Android has a third start mode, `SourceStartMode.Reconnect`
   (`feature/settings/.../SourceStartFlow.kt`, `app/.../SourceStartRoute.kt` including `forRequest`,
   `SourceStartRequestRestore.kt`, the two `onReconnect` in `UnifiedReaderRoute.kt`). Port it: from a book that needs a
   sign-in, the sign-in form of that server opens even with a stored session; the title is "Reconnect"; a stale success
   message is not shown (an unencrypted-address warning is); a sign-in that works closes the flow and syncs once; Back
   closes the flow and puts the saved server back. Also extend the Reconnect case of
   `ios/YabaiUITests/LoopOfflineServerTests.swift` (it checks the button and backs out) to tap it and require the form.
   You cannot run that test; Claude does.
2. **E1. At a note, finishing saves the note's place.** As Kotlin's `finishBook` and `EpubReaderProgressFlush.kt`: at a
   note opened with Go to note, neither a tap onward, the check in the bar nor a swipe finishes the book or saves
   anything, and the way back stays. Two tests require the opposite today (the report names them): correct them.
3. **E2. A refused note jump.** The reading position is the text's until a return is confirmed. A refused return keeps
   the pill so that it can be tried again, and leaving meanwhile saves the text's position. A jump to a note that is
   refused leaves no visit behind that stops the saving of later pages.
4. **E3. Scroll, a short last file holding the notes.** A drag that does not move the view must not end the visit or
   mark the book finished.
5. **E5. A fixed-layout book that ends in a pair of pages.** The end is judged by the last page in view, not only the
   one the locator names. The saved reopening place stays as it is today.
6. **S3. A field edit that arrives after Connect leaves the server busy until a relaunch.** While a sign-in runs, a late
   edit changes nothing (the fields are disabled), so Cancel and Back still end it. A running sync behaves as today.
7. **S2, S5 and, if the same change covers it, S6. Following a sign-in.** Each follow-up acts on the result of the
   attempt that was submitted: a failed attempt is over even when no stored session matches what is typed, so typing the
   saved username back starts no sync and closes nothing; typing after the same validation error twice does not close
   Edit account. Kotlin: `SourceStartFlow.kt` (the `LaunchedEffect` around line 224), `SourceSettingsPage.kt` around
   line 105.
8. **E9. A comic in Scroll finishes on a downward drag** while the strip is still bouncing. The pull that finishes must
   itself move onward, mostly vertically, with one finger, as `ComicEndSwipe.kt` requires.
9. **E6. A long translation covers the selected word.** The card never covers it: the scrolling body takes only the
   room that is really free beside, above or below the word. Android shares the fallback; change the iPhone only and
   say so in your report. Test an upright phone and a phone on its side with a long sentence.
10. **E8. "Pages left" is wrong on earlier spreads of a chapter** in Spread with Slide. The blank column marker counts
    only on the chapter's last spread, and whether two columns are shown is measured without depending on Curl
    (Kotlin `ReadiumEpubNavigatorHost.kt`, `EpubPageNumbers.kt`).

**Not in this round** (do not fix them): S1, S4, S7, S8, S9, S10, E7, E10, E11.

**Run** only the tests of the targets you change, always through the lock, because other sessions build on this Mac:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`. Waiting for it is normal. No `xcodebuild`
and no simulator. Tests with 5-second waits fail on a busy Mac: run such a group again with `--no-parallel` before you
call it a fault. A test of the preferences fails inside your sandbox (`AGENTS.md`): report it, do not change it.

**Report** in `reviews/loop-review-fixes-swift.md`, short: for each number what you changed, the test that fails without
it, and anything you could not test on the Mac (name the walk on the simulator that would show it). Then the commands
and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
