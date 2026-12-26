# What to look at in the pile, its colour and the stacks (iPhone, slice 2 of the Library plan)

Not run on its own: since 26 December 2026 one review of everything comes before a version. This is the list for its part about slice 2, for a fresh
Codex session that did not write the code.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this
repository. Read `AGENTS.md`, "Reviewing" above all. Change nothing but your report. No commits, no simulator, no `xcodebuild`. Tests go through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`. Scratch tests in `YabaiKit/Tests/YabaiUITests/` are deleted afterwards. `LoopFoldTrial*.swift` is
a throwaway: leave it out.

**What to review:** the files of slice 2, listed in `reviews/loop-pile-1-swift.md` (`git status` and `git diff`), against `reviews/loop-pile-1-brief.md` and the Kotlin it names.

**Look hardest at:**

1. The numbers: tones, pose, turns, goal of a flick, drag at the ends of two books, rounding below zero, counting round. Compare more positions than the tests do:
   write a scratch test, and work out the Kotlin's result by hand where they could part.
2. The clock and the state: a finger that catches a moving pile; a flick before the last one landed; `turnTo` while it moves; `show` and `counts` while a finger is down or a movement
   runs; a view that goes away in the middle of a movement (does the display link end, does anything keep the state alive?); a late frame after a long pause; the pile in the background.
3. What is redrawn: does any body besides the drawing modifiers read `position`, `lean` or `distance`? Does a swipe, or `gathered`, rebuild covers, lay out, or blur a shadow again?
4. Touches: a vertical drag that begins on the covers, a diagonal one, a drag that starts while the page still scrolls, two fingers, a cancelled touch (a call, a sheet). Does the
   change to `AppHorizontalScrub` leave its other callers exactly as they were? Is a pile that a tap caught always released again?
5. Reduce Motion switched on in the middle of a movement, one and two books with it, the fade's ground, a flick during a fade.
6. The easing of a cover's colour that arrives during a swipe, and the number of books changing at that moment.
7. `comicPile` without issues: the same pixels as before for its present callers, from right to left too.
8. High Contrast, VoiceOver's value at both ends and with one book, the largest text (nothing in the pile may depend on it).
9. The Debug gallery must not reach a Release build or run beside the app's own start.

Realistic cases only; no style remarks. For each finding: file and line on both sides, what happens, what should happen, and whether you ran it or read it.
Write `reviews/loop-pile-3-review.md`, worst first, with P1 (a reader would notice or data is wrong), P2, P3, then the count of tests ported, weakened and missing, then what you did
not check. No paths of this Mac and no names of work services in it.
