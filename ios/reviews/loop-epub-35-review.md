# EPUB and comics on iPhone, Loop 3.5 and 3.6

Reviewed `cc220903`, `ddd73330` and `16b33a3b` in 0.53.0. Checked `e7099a47` only for swipe versus tap. The reader code at `2239ae0b` matches the reviewed changes. File names below are relative to the corresponding module under `ios/YabaiKit/Sources` or the Kotlin source tree. Readium references are to the Swift package checkout under `Sources/Navigator/EPUB`. All runtime evidence is from Mac tests. Kotlin and iPhone-only wiring were read.

**Protect the saved reading position during note visits first (1–3).** These paths can silently overwrite progress or mark a book finished. Findings 4–5 can block recovery or completion. Each finding distinguishes Swift behavior from the Kotlin reference.

## Findings

### 1. P1 · Tapping onward at an endnote replaces the reading position with the note

From early in a paged book, use **Go to note** for a note on the last page. With **Back to page 1** showing, tap the forward edge or use the bar’s checkmark. Close Finished and leave. Both actions call completion, clear the pill and save the note’s locator with 100% and finished set. The user loses the return path even after dismissing Finished. An onward swipe at the same note is correctly ignored.

- Swift `EpubReaderScreenEffects.swift:90–101,110–117,124–128`, `EpubReaderChrome+Views.swift:34–35`. Two tests require the wrong result in `EpubCompletionPersistenceTests.swift:68–86` and `EpubScreensFixRoundOneAddedTests.swift:176–193`.
- Kotlin `EpubReaderEntry.kt:422–435,576`, `EpubReaderProgressFlush.kt:43–52`. Both paths call `record` with `visitingNote = true`. It returns false and completion never fires.
- **Ran** both Swift actions and checked the persisted locator after leaving. Apply the same note guard to every finish path.

### 2. P1 · A refused note jump can lose the return path or silently freeze progress

- **Return**. Go to a note. Tap the pill while another navigation is in flight, or leave before the return location arrives. Swift clears the origin before awaiting the result. If Readium returns false, the note stays visible without a pill. Leaving then writes the note as the resume locator. An accepted jump with no location callback yet has the same vulnerable interval.
- **Entry**. Open a note whose target cannot be reached, then keep reading the original chapter through page 4 and leave. The unseen pending jump never reaches `arrived`. No pill appears, page changes stop saving, and the exit flush saves page 1. A note in a manifest resource outside the reading order is one way for Readium to refuse the jump.
- Swift `EpubReaderScreenEffects.swift:64–73,153–162,186–200`, `EpubNoteReturn+Views.swift:15–28`, `EpubReaderScreenState.swift:221–236`. Readium `EPUBNavigatorViewController.swift:190–210,728–745` explicitly rejects overlapping jumps and non-spine targets.
- Kotlin `EpubNoteReturn.kt:96–107`, `ReadiumEpubNavigatorHost.kt:556–563` also drop the return affordance on request and ignore refusal. However, `EpubReaderEntry.kt:260–277` and `EpubReaderProgressFlush.kt:38–52,64–75` flush the last recorded text position. Merely leaving after a refused return cannot save the note there. The pending-entry risk is shared.
- **Ran** with the navigator returning false in each direction. Keep the text position until a confirmed return. Roll back a failed entry and allow the user to retry a failed return.

### 3. P1 · A small drag at a short final note can mark the book read

In Scroll, jump from page 1 to a final notes file 200 pt tall, after a 2,000 pt chapter, with a 700 pt viewport. The last screen contains both files. Drag against the bottom and release without leaving the note. With the viewport still at the same offset, the reported file switches from the focused note to the preceding chapter. The pill disappears, and the reader writes the end of the book as finished even though the user only visited a note.

- Swift `EpubContinuousController+Readium.swift:59–61,156–163,345–361,427–452`, `EpubContinuousLayout.swift:68–74,106–112,127–128`, `EpubReaderScreenState.swift:226–236`. Starting any drag drops the focus. The top file then determines the locator while the bottom determines completion.
- Kotlin `EpubContinuousReader.kt:65–84,98–105,137–146`, `EpubContinuousLayout.kt:28–49` retain the note anchor on a blocked forward move. `EpubReaderEntry.kt:508–511,536–544` suppresses the write while visiting.
- **Ran** the two layout samples at the same clamped offset through Swift pagination and the store. Read the UIKit drag callbacks. Keep the note visit alive while its target remains in view at the clamped end.

### 4. P1 · Reconnect can reopen the previous sync result with no sign-in action

Sync a server successfully. Keep its saved session, let authorization expire, then open a remote EPUB that needs fetching. On **Sign in again**, tap **Reconnect**. With the stored session and last sync still present, the destination shows **Your library is here** and **Open library**. Even **Edit details** is absent in this state. Retrying the book repeats the failure.

- Swift `AppCore/AppReaderOpening.swift:113–121,257–262`, `DataRepository/RemoteAccessSessionSupport.swift:30–39,62–69`, `YabaiApp/ReaderDestination.swift:48–51,85–88`. Both recovery callbacks select `.addSource`. The server is passed through at `YabaiApp/SourceStartRoute.swift:121–141`. In 0.53.0, `SourceStartFlow+Views.swift:172–178,397–415,427–433` (current lines 184–190, 415–434, 445–451) chooses the sync result whenever a stored session exists. See `SourceStartModel.swift:53–71`.
- Kotlin `UnifiedReaderRoute.kt:205–208,291–294`, `SourceStartFlow.kt:111–113,249` explicitly enter Reconnect and show the form even with a stored session.
- **Read only** across the reader route boundary. The allowed targets do not include the app or Settings. `ios/YabaiUITests/LoopOfflineServerTests.swift:473–504` checks the button and backs out. Extend that case to tap it and require the credentials form. No other Settings behavior was reviewed.

### 5. P1 · A fixed-layout book ending in a pair has no turn past the end

Open a three-resource fixed-layout EPUB in landscape with a centered cover and a left/right pair. Reach pages 2–3. The last visible resource is 3, but the locator belongs to 2. Swift treats this spread as nonterminal. The check is missing, a forward tap asks Readium for a nonexistent spread, the end swipe is disabled and leaving saves unfinished progress.

- Swift `EpubReaderScreenState.swift:109–112,226–236`, `EpubNavigatorSurface+Readium.swift:63–65,244–255`, `EpubNavigatorSurface.swift:19–24`, `EpubReaderScreenEffects.swift:90–93,110–128`. Readium pairs the resources in `EPUBSpread.swift:135–169,196–204`. `EPUBNavigatorViewController.swift:685–693` and `EPUBViewportAndLocationCalculator.swift:38–52,86–101` give the locator of the first resource and both resources in the viewport.
- Kotlin `ReadiumEpubNavigatorHost.kt:343–352,365–379`, `EpubNavigatorSurface.kt:184–194` likewise require a final resource or an explicitly paired ending. Android's callback was not run, so which resource its fixed spread reports is unverified.
- **Ran** the Swift end predicate and screen state for that leading locator with a refused forward turn. **Read** Readium’s spread construction. For fixed spreads check the trailing visible resource too.

### 6. P2 · A long translation covers the selected word in both orientations

Select **harbour** in the middle of the page with automatic translation enabled. Translate it to **port** with a long translated sentence. The completed card covers the selection even with a scrolling body.

- Swift `TranslationPanelContent.swift:78–87`, `ReaderTranslationOverlay.swift:153–166,223–228,244–259`, `AppAnchoredCard.swift:35–42,50–58,65–76`. The placement decision tests 240 pt before measuring. The card can then use the whole window height minus gutters, with up to 320 pt for the body alone. In 393 × 759 the centered 78 × 20 word leaves about 286 pt vertically after clearance, gap and gutter. In 667 × 375 it leaves about 243 pt on each side, below the 280 pt minimum. Clamping the card into the window moves it over the word.
- Kotlin `ReaderTranslationOverlay.kt:148–175`, `AppAnchoredCard.kt:81–100,170–181,200–209` share the fallback, with smaller clearance below. Constrain the scrolling body by the actual free rectangle after reserving the header and footer.
- **Ran** the real SwiftUI `TranslationSurface` in an AppKit host with a centered 78 × 20 pt selection, `followsSelection` on and a roughly 325-character French context translation. In the portrait rendering the card occupied y = 16…480 over a word at y = 369.5…389.5. In landscape it occupied y = 16…359 over y = 177.5…197.5. I inspected both images. The close button and footer remained inside the window. I did not exercise touch scrolling or rotation on a device.

### 7. P2 · The last spread can still say “2 left” with Finish enabled

Use ten publication positions, one in the first file and nine in the last. Lay the last file out in two spreads and turn to its second spread (range 0.5…1). The leading position is 6. The second column starts at 0.75, so the estimate is 2 + ceil(0.75 × 8) = 8. The folio says **6–8 / 10 · 2 left** and the dock stays below 100% while the navigator confirms the end. On a single page the same mismatch occurs when the last screen starts before the last position.

- Swift `EpubPageNumbers.swift:12–18`, `EpubReaderScreenState.swift:218–226`, `EpubReaderChrome.swift:37–43`, `EpubProgressLabels.swift:26–34`, `EpubPageFrame+Views.swift:25–28`. The last column’s start is used as the last visible position. Readium’s `EPUBViewportAndLocationCalculator.swift:68–79` already includes the final position when the range ends at 1.
- Kotlin `EpubPageNumbers.kt:55–70`, `EpubProgressLabels.kt:14–21,44–52`, `EpubReaderChrome.kt:71–75` give the same result with those inputs.
- **Ran** a measured viewport through the Swift location and label code. Keep the leading locator for reopening. Use the confirmed end for the remaining count and dock outside a preview.

### 8. P2 · A blank column at chapter end makes earlier spreads count only one page

Choose Spread and Slide, then open a chapter with five columns. Readium appends a blank sixth column. On spread 1 of 3 the document already contains that marker. Swift reports the second column as blank even while both columns contain text. For nine positions starting at 1, the leading label is **1 / 10 · 9 left** instead of **1–3 / 10 · 7 left**.

- Swift `EpubNavigatorSurface+Readium.swift:228–238,257`, `EpubPageNumbers.swift:12–18,44–48`, `EpubPagination.swift:11–14`. In Slide, `showsTwoColumns` can stay nil because refresh is conditional on Curl. The document-wide marker then overwrites the page flag on every spread. Readium `Scripts/src/utils.js:54–75` inserts the marker at the document end. It also removes it in one-column mode, so checking the marker alone cannot detect an actual single-column layout.
- Kotlin `ReadiumEpubNavigatorHost.kt:345–346,363–376,397` refreshes the column count independently of Curl. `EpubPageNumbers.kt:161–171` also tests computed column count and one-screen content bounds. Both scripts can see the document-wide marker when run before the last spread.
- **Ran** Swift labels with and without the flag on the same first spread. **Read** the WebKit probe. Limit the marker check to the last spread and distinguish it from the actual column count.

### 9. P2 · Catching a bouncing comic strip can finish on a downward drag

In Scroll, reach the bottom with a strong upward flick. Before the strip springs back, catch it and drag slightly down. For content height 1,000 and viewport 400, the first pull from 500 to 660 correctly does nothing. Begin again at 655 and release at 630. The second drag reduces stretch but still opens Finished. The same issue can arise with a short drag that inherits enough stretch.

- Swift `ComicsContinuousReaderSurface+Views.swift:39–46,92–97,135–139`, `ContinuousComicEndPull.swift:5–13`. Only the absolute final stretch and initial end flag are available. No direction, displacement or finger count reaches the detector.
- Kotlin `ComicsContinuousReaderSurface.kt:141–146`, `ComicEndSwipe.kt:38–56,65–88` test the current single-finger displacement and upward dominance. The second drag fails that test.
- **Ran** the phase sequence in Swift. The timing of intercepting a real iPhone bounce remains unverified. Require this gesture to move onward from its own starting point.

### 10. P2 · Leaving a one-screen EPUB or a fully visible short strip can leave it unread

- **EPUB**. Open a new one-page book, tap the center for the bars, then leave. The first location enables Finish, but no second location is required to arrive. Swift writes no progress. `EpubReaderScreenState.swift:213–236` returns before recording the first location. `EpubReaderScreenEffects.swift:64–73,107,120–126` records a touch but requires a location change to persist. Kotlin `EpubReaderEntry.kt:503–506,536–544` and `EpubReaderProgressFlush.kt:38–51,64–68` have the same opening guard. **Ran** with one location, a center tap and leave.
- **Comics**. Open Scroll on page 1 of a two-page strip with two 200 pt images and 96 pt padding in a 700 pt viewport. Both pages are fully visible. Leave without pulling. The surface sees page 2 at offset ratio 1, but the reader remains on page 1. `ComicsContinuousReaderSurface+Views.swift:48–74` only corrects a restore targeting the last index. `ComicsContinuousReaderSurface.swift:27–33,43–48` waits for scrolling. `ComicsReaderScreenState.swift:152–158,199–203` saves the reader’s old position. Kotlin `ComicsContinuousReaderSurface.kt:67–119,204–209,230–241` and `ComicsReaderEntry.kt:157–171` share that logic. **Ran** through layout, restore and reader state. **Read** the exit save. A subsequent upward pull still completes.
- These cases conflict with the brief’s leave-on-last-page rule on both platforms. Preserve the existing protection for passive reopening and unmeasured placeholders. A confirmed last screen on an actively read book needs separate coverage.

### 11. P3 · An interrupted replacement still describes the old file

Start **Download again** for a damaged copy, then let the new transfer fail after the old copy is removed. The retry remains available, but the page still says **Download damaged** and describes the old copy. The user cannot tell that the new download failed.

- Swift `ReaderOpeningLayer.swift:55–71,81–88`, `ReaderOpening.swift:6–22,40–46`. The failure flag only enables the button. The displayed failure falls back to the original status. `AppRemoteDownloadController.swift:96–108` can return false for a rejected submission or failed wait.
- Kotlin `ReaderOpening.kt:121–123,143–145,213–214,223–235` sets DownloadFailed and `ReaderOpeningLayer.kt:89–94` gives it priority. The result is **Download interrupted** with a retry.
- **Read only**. Give a failed replacement its own visible state until a new attempt or exit.

## Other checks

- The paged comic controller latches movement beyond eight points, including a finger returning to its origin. Only a short single-finger release without that movement queues a tap (`ComicsReaderGestures+Views.swift:44–87`, Kotlin `ComicsReaderGestures.kt:174–184`). **Ran** the one-page gesture controller with pager scrolling disabled in LTR and RTL. Backward and vertical drags queued no tap. The forward swipe requested completion once and a fresh tap navigated once. The movement latch on an out-and-back drag was verified by reading line 57.
- The EPUB checkmark exists at `EpubReaderChrome+Views.swift:34–35`. The comic bar has Settings, Pages and a slider. Neither comic implementation wires a Finish checkmark (`ComicsReaderChrome+Views.swift:28–52`, `ComicsReaderChrome.kt:80–116`). I interpreted “still finishes” as the existing EPUB control. In Scroll the onward action is a pull.
- The language list clears search on opening, delays a choice until dismissal and routes swap and downloads through the session. `EpubReaderEntry+Views.swift:63`, `ReaderHost+Views.swift:162–164` and `AppSheet.swift:103–110` pass the reader’s hidden status bar through to the full-screen cover. No additional failure established. I traced Back through the opening layer and session close, and checked local import, retry and replacement wiring.
- The ordinary second-note and chapter-exit cases retain and then clear the original return path as expected.
- With Auto and a 750 × 380 reflowable viewport the probe counted the leading page alone. The existing tests leave the last page open, suppress a swipe during selection and allow a fresh finish request after dismissal (`EpubEndSwipeTests.swift:46–75`, `EpubCompletionPersistenceTests.swift:123–136`, `ComicEndTurnTest.swift:10–45`). I found no double presentation from a single ordinary onward turn. The app also checks for an existing completion before resolving and before presenting (`AppReaderCoordinator.swift:134–149`).

## Test coverage

Counted **20 changed or added Kotlin unit tests** in the requested modules across the three cross-platform commits, by Kotlin test function and equivalent Swift assertions. Excluded Android instrumentation, Journal, the deleted overscroll policy, and the four Android-only Compose cases in `e7099a47` per the brief.

| Kotlin file | Faithful | Weaker | Missing |
| --- | ---: | ---: | ---: |
| AppAnchoredCardPlacementTest | 1 | 0 | 0 |
| ReaderOpeningTest | 3 | 0 | 0 |
| EpubFolioTest | 3 | 0 | 0 |
| EpubNoteReturnTest | 2 | 1 | 0 |
| EpubEndSwipeTest | 5 | 2 | 0 |
| ComicsReaderInteractionTest | 1 | 2 | 0 |
| **Total** | **15** | **5** | **0** |

- `EpubScreensAddedTests.swift:113–139,163–180` lacks the null-locator branch of the initial jump. Swift handles it at the caller.
- `EpubEndSwipeTests.swift:26–44` combines the two boundary changes. It omits the successful swipe on the same detector after cancellation and the positive case of motion starting promptly then continuing beyond the long-press timeout.
- `ComicsReaderInteractionTest.swift:163–213` and `ComicEndTurnTest.swift:26–86` cover the horizontal detector and approach to the end. Reverse RTL and the two-axis vertical drag cases have less coverage. The Scroll tests supply stretch without the finger vector.

## Verification and limits

From `ios/` I ran the requested filter through the lock.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderEPUBTests|FeatureReaderComicsTests|FeatureReaderCoreTests|FeatureTranslationTests|YabaiUITests'
```

The run of **989 tests** passed. Nine known issues in `AppThemeAddedTests` concern theme colors. Final result lines follow.

```text
━ Test run with 213 tests in 37 suites passed after 1.237 seconds with 9 known issues.
✔ Test run with 95 tests in 14 suites passed after 1.015 seconds.
✔ Test run with 241 tests in 38 suites passed after 0.930 seconds.
✔ Test run with 130 tests in 25 suites passed after 0.455 seconds.
✔ Test run with 310 tests in 47 suites passed after 0.414 seconds.
```

I also ran 12 temporary probes under the same lock. They assert the observed outcomes, including the defects. The first card probe assumed that the foreground would be brighter. Landscape was darker, so I changed the comparison to use the absolute difference, reran the probes and checked both renders visually.

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderEPUBTests.Review35|FeatureReaderComicsTests.Review35|FeatureTranslationTests.Review35' --no-parallel
```

```text
✔ Test run with 1 test in 1 suite passed after 0.155 seconds.
✔ Test run with 8 tests in 1 suite passed after 0.009 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.002 seconds.
```

I inspected each commit with `git show <commit> -- ios` and `git show <commit>`. I did not run Kotlin, Xcode, a simulator or a device. Native Readium callbacks, real Curl animations, rotation during a note visit, zoomed-page gesture routing, bounce timing, system bars, installed language packs and end-to-end server recovery remain unverified on iPhone. The server check stops at the destination of Reconnect. I excluded unrelated Settings and source behavior, library and search, visual fidelity and exotic inputs.

**Files** — Only `ios/reviews/loop-epub-35-review.md` added for this review. Removed the temporary tests and renderings. No source edits, permanent tests or commits.

**Suggested entry for `../IOS_PORT_PLAN.md`** — Independent review of Loop 3.5–3.6 and comic completion in 0.53.0 complete. Keep fixes open for note progress, Reconnect, last spreads, translation placement, Scroll completion and replacement errors. Verify with iPhone walks after fixes. Decide how active reading on a single screen should differ from passive restoration.

## What became of the findings (26 December 2026)

Claude checked them against the code. The fixes are one Codex round, `loop-review-fixes-swift.md`; the numbers are the ones above.

- **Fixed:** 1, 2, 3, 4, 5, 6, 8, 9.
- **Later, in both apps (Android does the same):** 7, the last spread can still say "2 left"; 10, a book or strip that fits one
  screen can stay unread, which also needs the owner's word on reading against merely reopening.
- **Later, iPhone:** 11, a failed "Download again" keeps the old words; the button to try again is there.
- **For Android, not looked at on a device:** the translation card's fallback can cover the word (6), and a note that the book
  refuses to open still stops the saving of later pages (2). Which page Android's fixed-layout spread reports (5) is unchecked.
