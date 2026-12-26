# Brief for the independent review: EPUB and comics on iPhone

For a fresh Codex session. None of this Swift has had a Codex review: the slice's review stopped at the account's usage
limit, so Claude reviewed it, made the last fixes, and it was released in 0.53.0. Findings become fixes on `main`.

```bash
STEFANIA_MEMORY=off codex exec -C ios -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o /tmp/loop-epub-35-review.md "$(cat ios/reviews/loop-epub-35-review-brief.md)" < /dev/null > /tmp/loop-epub-35-review.log 2>&1
```

**Task.** Read `AGENTS.md`. Compare the Swift with the Kotlin of the same commits and write
`reviews/loop-epub-35-review.md`: findings in priority order, each with the failing steps, the Swift and Kotlin lines,
and whether you ran it or read it. Change no source file. Temporary probe tests are fine; remove them. Do not commit.

**The change** (all in `main`; read each with `git show <commit> -- ios` and, for the Kotlin, without `-- ios`):

- `cc220903`: notes, translation and recovery in the EPUB reader on Loop.
- `ddd73330`: Finished opens on the turn after an EPUB's last page, not when that page comes up.
- `16b33a3b`: the same rule for comics.
- `e7099a47` changed Android only ("a finger that has moved is no tap, as on iPhone"). Only confirm that the iPhone
  comic gestures really do that.

**Look hardest at** (the first four are Claude's own late fixes)

1. The translation card: `YabaiUI/AppAnchoredCard.swift`, `FeatureTranslation/ReaderTranslationOverlay.swift`,
   `TranslationPanelContent.swift`. One word translates in a card beside it that never covers the word, also on an
   upright phone and a phone on its side. Is there a place, size, rotation or longer answer where it covers the word,
   runs off the screen, or cannot be closed or scrolled?
2. The languages sheet: `FeatureTranslation/DeviceLanguagesContent.swift`, `TranslationLanguageMenu.swift`,
   `YabaiUI/AppSheet.swift`. Choosing, swapping, downloading and closing; the status bar stays hidden over a reader.
3. The note pill: `FeatureReaderEPUB/EpubNoteReturn*.swift`, `YabaiUI/LoopReaderPill.swift`. "Back to page N" stays
   while the reader is among the notes and always leads back to the text. Can a note's place be saved as the reading
   position, or the way back be lost or point at a note (contents, page turns, a second link, rotation, leaving the
   book and coming back)?
4. The page count: `FeatureReaderEPUB/EpubProgressLabels.swift` and its callers. Pages left count from the last page
   in view: the last spread says "0 left", a phone on its side counts the one page it shows.
5. Opening and failures: `FeatureReaderCore/ReaderOpening*.swift`, `ReaderRecovery.swift`, `ReaderHost*.swift`,
   `YabaiApp/ReaderDestination.swift` (comics and PDF use them too). Every failure offers the right one way forward
   (Download again, Import again, Reconnect, Try again) and it works; Back works while a book opens.
6. The end of a book: `FeatureReaderEPUB/EpubEndSwipe.swift`, `EpubReaderScreenEffects.swift`,
   `FeatureReaderComics/ContinuousComicEndPull.swift`, `ComicsContinuousReaderSurface+Views.swift`,
   `ComicsReaderGestures+Views.swift`, `ComicsReaderScreenState.swift`. Rules: the last page stays open to be read; a
   tap, a swipe onward, or in Scroll a pull that began at the end finishes; the swipe that reaches the last page does
   not; the check in the bar still finishes; leaving on the last page still marks the book read. Check both reading
   directions, Curl and Scroll, spreads, a one-page book, a strip shorter than the screen, selection, an enlarged page,
   a note, closing Finished and finishing again, and that nothing opens Finished twice.

**Out of scope**: Settings and sources (another review), library, search, filters, sort; exotic input (the tolerance is
in `IOS_PORT_PLAN.md`, Decisions); whether the look matches Loop, which the user accepts.

**Run**, only these targets, and always through the lock, because other sessions build on this Mac:

```bash
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderEPUBTests|FeatureReaderComicsTests|FeatureReaderCoreTests|FeatureTranslationTests|YabaiUITests'
```

Every other build or test run of yours goes through `lockf -k /tmp/yabai-heavy.lock` too; waiting for it is normal. No
`xcodebuild` and no simulator. Screen tests of these targets have 5-second waits that fail on a busy Mac: run such a
group again with `--no-parallel` before you call it a fault.
