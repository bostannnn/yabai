# Review: search, filters, sort and the new sheets on the iPhone

For a second, fresh Codex session, 26 December 2026. You did not write this code. Find what is wrong with it. Change nothing: no edits, no commits, no simulator, no `xcodebuild`.

**Rules.** A personal project: use no skills from your global instructions, no work tools, nothing outside this repository. Read `AGENTS.md` first. Write only your report.
A test run goes through `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '…'`, and only to prove a finding.

**What to review:** `git diff d6493b79 -- .` (from `ios/`). The three briefs (`reviews/loop-search-1-kit-brief.md`, `-2-filters-brief.md`, `-3-search-brief.md`) say what was asked; the three reports
(`*-swift.md` beside them) say what was built and what was left out. The specification is the Kotlin: `git diff 93b07d8a..3cb10d36 -- ../feature/library ../core/ui-components ../app/src`
and the whole current file where the diff isn't enough. `../docs/design/loop-system/implementation/STATUS.md` ("Search, filters and sort") says what Android shows.

## Look at these, in this order

1. **Behaviour a reader would notice.** Wrong counts, words or order against the Kotlin; a value, a chip or a pick that disappears; a sheet that can't be closed, closes twice, loses a pick or leaves the page behind it small, dark or
   deaf to touches; a search that shows an old answer; a cover that never arrives or is fetched again and again.
2. **The sheets** (`AppSheet`, `AppSheetStage`, `AppSheetUnderlays`, `AppSheetBackdrop`, `AppSheetMotion`, `AppSheetSurface`, `SheetPanGesture`). Follow each way one can end: Close, the shade, a drag down, a drag to the side, the owner dropping it,
   a second sheet taking its place, a sheet over a sheet, a rotation or a new window size half way, the app going to the background, Reduce Motion or High Contrast switched while it is open.
   Is every transform, shade, snapshot, observer and display link gone afterwards? Does anything hold on to a view controller? Does VoiceOver stay inside the sheet and return to the button that opened it?
3. **Work on the main actor and memory.** The cover index with 10,000 books; what is recomputed at every pick, every key and every scrolled row; tasks that outlive their screen; state updated after a view is gone.
4. **What had to stay on the iPhone:** a pick in a hidden section keeps its chip and its count; "In progress" has one meaning; the long press on a tag; the docked filter panel of wide windows; the sheet keeps its place when a section closes;
   Search's keyboard rules; the book page's own zoom and the still page behind it; the still page behind sheets over an open book.
5. **Access.** VoiceOver label, value and traits of values, rows, sliders, clear buttons; 44 pt targets; accessibility text sizes; High Contrast; contrast of dimmed values.
6. **Rules of this project.** `AGENTS.md`: module boundaries, tokens, no SF Symbols, no literal sizes, nothing left that no one uses, tests that prove what they say.

Leave out: matters of taste, exotic input (the tolerance is in `../IOS_PORT_PLAN.md`, Decisions), and the iPhone differences named in the briefs.

## Report

`reviews/loop-search-4-review.md`, in plain English. For each finding: a number, severity (**blocks** / **should fix** / **small**), file and line, what the reader sees, how to get there step by step, the Kotlin or the rule it breaks, and a
suggested fix in a sentence or two. Only findings you have followed through the code to the end: say how you know. Mark the ones you couldn't prove as such. Then a list of what you checked and found right. No padding.
