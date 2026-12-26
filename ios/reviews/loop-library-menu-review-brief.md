# Brief for the independent review: the Library menu and the list Finished on iPhone

For a fresh Codex session, 26 December 2026. You did not write this code. Findings become one fix round.

```bash
codex exec -C ios -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o /tmp/lib-menu-review.md "$(cat ios/reviews/loop-library-menu-review-brief.md)" < /dev/null > /tmp/lib-menu-review.log 2>&1
```

**Rules.** This is a personal project. Load no skills from your own global instructions and use nothing outside this repository. Read `AGENTS.md`
("Reviewing"). Change no source file. Temporary probe tests are fine; remove them. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the
lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal.

**Compare** the Swift (`git diff HEAD -- .` and the untracked files under `ios/`) with the Kotlin
(`git diff a1710b63..1fa7a460 -- ../app/src ../core/model/src ../core/ui-components/src ../feature`). What was asked for:
`reviews/loop-library-menu-brief.md`. What the author says: `reviews/loop-library-menu-swift.md`.

**Look hardest at**

1. **One meaning of In progress.** Is there any place left that asks `hasStarted`, `isComplete`, `isFinished` or
   `isJustStarted` where the Kotlin asks `readingStatus`? Do the shelf, the menu, Filters (with the tag sections, which are counted
   apart), a smart list, a list's own filters, Stalled and Finished agree on a book opened to 0.5%, page 1 of 8, a book at 99.95% that
   was never marked, a series with one issue only opened?
2. **The heading.** The cached heading (`HeadingKey`): name an input that changes it and is not in the key. A count that is
   stale after a sync, a finished book, a download, another source, a renamed library. Counts while the library loads or pages
   from the database. The words and counts of every row in the Kotlin tests.
3. **Picking a view.** The filters after each pick, from every kind of state; a pick of the row that shows; the scroll
   position; the Filter button's number and the chips; Clear all; Filters with the Status or Library section hidden; "Save as
   list"; the search results; Filters opened for a list; adding books to a list; an empty view, an empty library with kept filters.
4. **The menu itself.** It closes on a pick, on a tap outside, when the page goes away, when the source changes or when Filters or
   a book opens; it doesn't reopen by itself; it is not closed by a sync that arrives; what happens when the heading's layout
   changes while it is open, on rotation, with a long library name on a 375 wide page and at the largest text size.
   VoiceOver's label, value, hint and traits.
5. **Finished.** Order, ties, a book in two sources, a series with one unread issue, a series whose issues are read but never
   opened here, a series with one issue, a Kavita book that is no comic, the time a series is sorted by, stars. It never folds away, whatever "Finished
   lists" says; it stands last in every sort, in All, in Your lists and in search; hiding and pinning it; a tap on a series; its own
   filters; what an open Finished page does when a book becomes unread.
6. **Cost.** What now runs for a library of 20,000 books that did not run before: on the main thread, on every update of a route,
   on every frame. `countLibraryViews`, `finishedBooks`, the heading's key, the stars.
7. **Tests.** Kotlin tests dropped or weakened; fixtures compared in full; a test that would pass with the fault in it.
8. **The app test** `YabaiUITests/LoopLibraryViewTests.swift` and the seeder: by reading, would each step find what it looks for?

Out of scope: exotic input (the tolerance is in `../IOS_PORT_PLAN.md`, Decisions), whether the look matches Loop, Android.

**Write** `reviews/loop-library-menu-review.md`: findings, most serious first (P1 a reader is misled or loses something, P2
wrong in a case readers will meet, P3 the rest), each with the steps, the Swift and Kotlin lines, both results, and whether you ran it or read it. Then
what you checked and found right, in a few lines, and what you did not check. Keep paths of this Mac and names of work
services out of it: the repository is public.
