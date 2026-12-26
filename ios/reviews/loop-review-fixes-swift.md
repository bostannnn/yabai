# iPhone 0.53.1 · Settings, EPUB and comics

The ten requested fixes are in the iOS sources and tests. The last column lists **unrun** simulator checks. Variations on a named walk need the indicated action or fixture.

| Finding | Change and Mac regression | Simulator check |
| --- | --- | --- |
| 1 · E4 | Both reader routes open the server’s Reconnect form even after sync. Restore the request, replace stale success with any HTTP warning, restore saved fields on Back, close and sync once on success. `reconnectRestoresRequestAndReplacesOnlyStaleSuccess`, `readerReconnectClosesAndSyncsOnceOrRestoresOnBack` and the request round-trip matrix. | Extended `LoopOfflineServerTests.testRemoteReaderFailures` to tap Reconnect, require credentials and go Back. Also try a successful sign-in. |
| 2 · E1 | Finish ignores note visits. Corrected `endnoteVisitKeepsOriginThroughExplicitFinish` and `endTapAndCheckAtNotePreserveReturn`. Strengthened `aSwipeAtANoteOpenedFromTheTextDoesNotFinish`. | `test8EndnoteAndReturn` with tap, check and swipe at the last note. |
| 3 · E2 | Undo refused entry. Keep the text locator and return pill until a location confirms departure. `refusedNoteEntryDoesNotFreezeProgress` and `refusedOrUnconfirmedReturnKeepsOriginAndCanRetry`. | `test8EndnoteAndReturn` with overlapping Readium jumps, then leave before return settles. |
| 4 · E3 | Keep Scroll focus until the clamped offset moves. `blockedScrollAtShortEndnoteKeepsFocus`. | `test8EndnoteAndReturn` in Scroll, pulling against a short final file. |
| 5 · E5 | Use the trailing fixed page in Readium’s viewport for completion and keep the leading locator for reopening. `lastFixedPairFinishesAndReopensAtLeadingLocator`. | Manual landscape walk with a centered cover and final pair. Check Finish and reopen. |
| 6 · S3 | Ignore late field edits during Connect only. Cancel and Back retain ownership of the running request. `lateEditsCannotOrphanSignIn`. | `testConnectRetryDownloadAndAccount` with a late keyboard edit and Cancel or Back. |
| 7 · S2, S5, S6 | Consume the controller’s result once per submission. Typing cannot revive failure, a skipped busy frame cannot hide success, and a stale result cannot pop another page. `pendingEditor`, `account`, `eachConnectReportsItsOwnResultEvenWhenValidationRepeats`. | `testFirstSyncInterrupted` and `testSettingsPages` with a failed username edit, repeated validation and a fast reconnect. |
| 8 · E9 | Observe the current single finger from press to release. Require a predominantly upward drag over 48 points from the end. `aPullUpFinishesTheComicOnlyFromTheEndOfTheStrip` covers inherited bounce, short, diagonal and two-finger drags. | `test8ComicEndsOnTheNextTurn` in Scroll, catching the bounce with a downward drag. |
| 9 · E6 | Measure only the free rectangle and reserve header and footer before scrolling the body. A narrow card uses language codes and a provider icon. **iPhone-only change** to the fallback shared with Android. `longTranslationLeavesWordVisible` renders a long sentence at 393 × 759 and 667 × 375. | `testRecoveryTranslateSelection` with a long result. Rotate and scroll the body. |
| 10 · E8 | Measure CSS columns in Slide as well as Curl. Check the virtual blank only on the last spread. `slideCountsBothColumnsUntilTheBlankLastSpread` checks 1–3 of 10 with 7 left. | `test8ReflowableBook` with Spread, Slide and a five-column chapter. |

Compared the relevant Kotlin start, account, note, progress, layout, navigator, swipe and translation paths. This round adds Swift regressions and extends one iPhone walk. No Android changes, Kotlin test ports, Xcode builds or simulator runs. Suggested port-plan entry — keep native Readium, gesture and server recovery verification open for 0.53.1.

## Verification

The sandboxed Settings run passed. I stopped the stalled app test helper after sampling local imports. Three AppCore temporary-file reads failed. The serial retry outside the sandbox passed. No preferences failure appeared in these targets.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureSettingsTests|AppCoreTests|YabaiAppTests'
# Test run with 584 tests in 95 suites failed after 1.154 seconds with 3 issues.
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureSettingsTests|AppCoreTests|YabaiAppTests|FeatureReaderEPUBTests|FeatureReaderComicsTests' --no-parallel
# Test run with 584 tests in 95 suites passed after 3.760 seconds.
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureTranslationTests|YabaiUITests'
# Test run with 96 tests in 14 suites passed after 1.203 seconds.
```

The first combined run caught a literal color in the compact provider control and a render assertion sensitive to background contrast. I removed the placeholder, used a contrasting test page and checked both renders. The final run passed **1,729 tests** with nine existing theme issues.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureSettingsTests|AppCoreTests|YabaiAppTests|FeatureReaderEPUBTests|FeatureReaderComicsTests|FeatureTranslationTests|YabaiUITests' --no-parallel
```

```text
━ Test run with 213 tests in 37 suites passed after 3.015 seconds with 9 known issues.
✔ Test run with 132 tests in 22 suites passed after 17.887 seconds.
✔ Test run with 96 tests in 14 suites passed after 2.200 seconds.
✔ Test run with 147 tests in 29 suites passed after 3.086 seconds.
✔ Test run with 246 tests in 38 suites passed after 1.828 seconds.
✔ Test run with 310 tests in 47 suites passed after 0.885 seconds.
✔ Test run with 585 tests in 95 suites passed after 3.661 seconds.
```
