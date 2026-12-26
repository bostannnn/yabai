# Brief for the fix round: the Library menu and the list Finished on iPhone

For a fresh Codex session, 26 December 2026. One round: the confirmed findings of the review and what the app showed on a
simulator.

```bash
codex exec -C ios -s workspace-write -c model_provider=openai -m gpt-6.3-astra -c model_reasoning_effort=high -o /tmp/lib-menu-fix.md "$(cat ios/reviews/loop-library-menu-fix-brief.md)" < /dev/null > /tmp/lib-menu-fix.log 2>&1
```

**Rules.** This is a personal project. Load no skills from your own global instructions and use nothing outside this repository. Read `AGENTS.md` first. Write only under `ios/`. No commits, no `git stash`, no
simulator, no `xcodebuild`. Every build or test goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh
--filter '<targets>'`; waiting for it is normal. Remove your log files at the end.

**Read** `reviews/loop-library-menu-brief.md` (what was asked for), `reviews/loop-library-menu-swift.md` (what was built) and
`reviews/loop-library-menu-review.md` (the findings). The Kotlin is `git diff a1710b63..1fa7a460`.

## Seen on the simulator

1. **The heading jumps to two lines and to the right.** After a pick of In progress the heading "In progress 8" is drawn with
   the count on a second line and about 20 points right of the covers' edge, on a 402 wide page where one line fits. "All
   titles 21" is right. Likely cause, not proven: `LoopCommandPair` measures the heading with no proposal, then hands it
   exactly that width; `ViewThatFits` in `AppSectionHeading` decides again, a rounding error makes the one line "not fit", and
   the shorter two-line form is centred in the slot. A heading measured on one line must be drawn on one line, and it always starts at the
   leading edge. Test it by drawing the pair: every view's title with 8, 21, 257 and 1,474, "In progress 2 of 8", at 343, 361, 370
   and 408 wide (375 to 440 pages without their margins), at three type sizes. The first ink stands on the leading edge, and the
   row is one line high wherever the heading, the gap and the commands fit.
2. **The menu's ground.** A strip of about 4 points along the top edge, and the outline around it, show the system's coloured glass
   over the covers. The menu's own ground must fill the popover to its edges: drop the top padding and the second rounded shape
   with its stroke and shadow, and use the ground as the popover's background. Only the small arrow stays glass (known, accepted).
   Black and High Contrast keep their raised ground and a visible edge.
3. **The count stands too high** beside its name in a menu row. Align both on the first text baseline.
4. **The width.** The menu is always 320 wide. It should be as wide as its longest row needs, from 214 to 320, as on Android
   (`LoopMenu.kt`), and it still scrolls when it is higher than the space.
5. `YabaiUITests/LoopJournalListsWalkthrough.swift:370` opens the fold by its old name "Finished". It is "Read through" now, and
   "Finished" would open the new list.
6. `countLibraryViews` changes a map entry for every book. Count in local integers and build the map once, as the Kotlin does.
7. **A list's page.** "Star Courier" with its one-line title stands about 10 points lower than the books beside it in Finished.
   `UserListPage+Views.swift:161` needs `alignment: .top`, as `LibraryScreen.swift` has it.
8. `LoopLibraryViewTests`: with large text the tab has no identifier, only its label, so `launch(large: true)` does not find
   `loop-dock-library`. Find it by the label "Library" there. The test already starts Grimmory in a second library of its own, because
   the source list offers only signed-in servers: leave that as it is.

## From the review

Numbers continue the list above. Android shares 9 to 12; they are fixed on the iPhone now and noted for Android by the session
that runs this. Keep each fix small: no new state that is saved, no change to what the filters mean.

9. **P1, a pick in a hidden section stays silent.** A filter whose section is hidden in Settings (Library) and that is not what the
   heading names must still have a chip, count on the Filter button, and be removable; "Clear all" in the sheet shows for it. So
   `appliedLibraryFilters` gets the shown panels, then the hidden ones that hold a pick. The summary of rules on "Save as list"
   names it too. A tap on such a chip opens Filters at its start, because its section is not there.
10. **P2, a finished series opens empty.** A series opened from a list (Finished, a collection) must show all its issues, whatever the
    Library shows at that time. Open it with the source's filters set aside, not saved (`persist: false`), and put them back when
    the reader leaves the series (Back, another tab's series, another source), unless they changed the filters there. Nothing is
    written to the saved filters. A series opened from the Library's own grid keeps today's behaviour. Test it through the route's
    own closure, not only its callback; and change the walk: leave the Library on In progress before going to Lists, check the
    four issues, then Back in the Library shows "In progress 8" again.
11. **P2, counts while loading.** Until the catalog's count is known (the same condition as the heading's own number), the rows have no
    count and none is greyed.
12. **P2, the picked library is empty after a sync.** It keeps its row, with 0 and the check, as long as it is picked. If its name is not
    known, the heading and the row say "Library", never the id.
13. **P2, an unchanged Finished page is rebuilt on every update.** Reuse the page's books while the list, the catalog data and the
    progress are the same (compare identities or revisions, not 10,000 books), before anything is sorted or mapped. The same for the
    facets while Filters is open. A test counts the rebuilds over three unrelated updates: none.
14. **P3, Covers sorted by name.** Finished starts a row of its own after the last letter.

**Left as it is:** search in Lists sorts by name, Finished included, as on Android. A tie between two libraries with the same name.

**Then** run the changed targets, then the whole package once: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh`. Every fix has a
test that fails without it (say how you know). Add a section "Fix round" to `reviews/loop-library-menu-swift.md`: each number, what
changed, the test; what you did not do and why; the last lines of the test output.
