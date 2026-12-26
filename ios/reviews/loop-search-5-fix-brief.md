# The one fix round: search, filters and sort on the iPhone

For a fresh Codex session, 26 December 2026. A review (`loop-search-4-review.md`) and a look at the running app found what follows. Fix these, nothing else.

**Rules** as in the earlier briefs: a personal project; no skills from your global instructions, no work tools, nothing outside this repository; read `AGENTS.md`; write only under
`ios/`; no commits, no stash, no simulator, no `xcodebuild`; builds and tests through `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '…'`; leave `YabaiUITests/ZDriverScratch.swift` alone.

**Don't touch** `AppSheet.swift`, `AppSheetStage.swift`, `AppSheetUnderlays.swift`, `AppSheetBackdrop.swift`, `AppSheetSurface.swift`, `AppSheetMotion.swift` and `AppSheetMotionTests.swift`: findings 10 and 11 are fixed there already, with a fault
found on the simulator (uncommitted, not yours).

## From the review, by its numbers

- **1.** Each step of a Length handle by VoiceOver or arrow key goes to the next or previous stop, and the value is read in pages with its open ends ("Any"). Test the adjustment itself, both ways.
- **2.** In the docked panel (an iPhone on its side is 874 wide or more, so readers get there) a second tap on the same chip opens its page again, and the Filters button hides the panel. As in the Kotlin; remove the state the screen never uses if it stays unused.
- **3.** Turning the phone keeps the open page, its query and an edited list name: one editing session above the switch between sheet and dock.
- **4.** On the iPhone a pick in a hidden section has its chip and its count, so a suggestion from a hidden section applies too. Drop the guard and test it. A shelf suggestion with nowhere to go is not offered.
- **5.** A tap on a suggestion counts only if it belongs to the library and order now on screen.
- **9.** A cancelled drag puts the handle and the number back to what applies.
- **12, 13.** Measure first, on the Mac, with 10,000 books and 5,000 authors: opening a section, one key in its search, one key in the overview's Find, one new first row while scrolling, one pick. Write the numbers down. Fix what takes more than 8 ms on the main actor, by
  working it out once per library and sorting (off the main actor where it can wait) and by mapping rows to letters directly. Same results as before: keep the fixture tests as they are. Numbers before and after in the report.
- **14.** "Include unknown length" is one switch for VoiceOver, with its value and the unknown count.
- **15.** The letter rail has a 44 pt wide target and fits the height it gets: when marks don't fit, draw every second or third one, and let the finger still reach every letter. The Library's own rail uses the same part; keep it looking as it does now when there is room.
- **17.** The Filters renders really scale their text.

Not now: 6, 7 and 8 (the same in Kotlin; they need both apps), 16 (the iPhone follows the design).

## From the running app (iPhone 17, 402 pt wide)

- **A.** Length: "Very long 3" falls alone onto a second line. The four lengths stand in one row where they fit, else two and two of equal width, never three and one. Don't shrink their text.
- **B.** The chip of a pick (`AppRemovableChip`, in Filters and in the Library) looks heavy beside Loop: its × is as large as the header's Close and the pill is 48 high. Draw the pill 40 high like `LoopFacetButton`, with a thin edge as a picked `LoopFacetButton` has, × 12 pt from the icon tokens,
  and keep the touch targets 44 high at least. Compare with `../docs/design/loop-system/screens/Yabai.html?view=refined`.
- **C.** At accessibility text sizes the names of the longer sections in the overview ("Language", "About") stay small while their values grow. They grow together.
- **D.** At accessibility sizes the text and the placeholder in the search fields (Filters, a long section, Search) stay small; on Android they grow. Grow them, the field's height with them, and shorten nothing that fits.
- **E.** At accessibility sizes "All 19" under "Genre" stands 4 pt to the right of it. One left edge.
- **F.** Length with the number keyboard up: "32 books" is hidden behind the foot. Keep the count in sight while typing, for example by scrolling it into view.

## Before you finish

`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureListsTests|YabaiAppTests|AppCoreTests|CoreModelTests'`.
Report in `reviews/loop-search-5-fix-swift.md`, short: each point with what changed and its test, the measurements, what you left out and why.
