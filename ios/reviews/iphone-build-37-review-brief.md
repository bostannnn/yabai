# Review before iPhone build 37

Read `ios/AGENTS.md` first. You review; you change no code and run no build or test (another job uses this Mac).

**Scope:** everything in `ios/` since build 36: `git diff 99becbfa..HEAD -- ios`. Three commits:

1. `1ca8f020` Remove download deletes the file at once; Undo downloads it again through the ordinary queue (the owner's decision).
2. `1d8dc6f5` Opening a book right after Remove download waits for the running removal.
3. `c888279c` The Library ignores hand-offs in which only a sync's progress changed (`hasSameLibraryPresentation`).

**Look for faults a reader would meet**, with the files around the change, not only the changed lines:

- A removal that throws, is cancelled, or never ends: does a later download, a batch, an open or Undo hang, fail silently or lose its message? Is every entry of `removals` released?
- Removing twice, removing a series while one of its issues downloads, Undo twice, Undo after the book was downloaded again, Undo after the source changed or signed out, the app leaving to the background during it.
- The marks (`downloadedRemoteItemIds`, `locallyAvailableRemoteItemIds`), the Downloads sheet, Lists' "Keep the next ones downloaded" and a list or book page that is open while its file goes.
- A reader that is open on the file being removed.
- `hasSameLibraryPresentation`: any change of the state that the Library, its header, its refresh ring, its empty and error pages or "Getting your library" must show and that is now skipped, or that arrives together with a progress step. What reads `library.ui` and could now be stale. The cost of the comparison itself on a library of 5,000 books.
- Main-actor work that grows with the library.

Do not report style, refactors, exotic input, what `docs/plans/IOS_REVIEW_PLAN.md` or `IOS_PORT_PLAN.md` name as known or left on purpose, or anything already there in build 36 unless this change makes it worse.

**Report** in plain English, at most 60 lines: for each finding the file and line, the exact steps to reach it, what the reader sees, how sure you are, and the smallest fix. Order by weight, P1 (blocks the build) to P3. If something on the list above holds, say so in one line. Say plainly if there is nothing that blocks.
