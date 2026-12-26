# Brief 3 of 3: Search, and one look for "nothing found" (iPhone)

For a fresh Codex session, 26 December 2026. Briefs 1 and 2 are built; read their reports (`loop-search-1-kit-swift.md`, `loop-search-2-filters-swift.md`) and use their pieces.

**Rules** as in brief 1: a personal project; no skills from your global instructions, no work tools, nothing outside this repository; read `AGENTS.md`; write only under
`ios/`; no commits, no stash, no simulator, no `xcodebuild`; builds and tests through `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '…'`; leave `YabaiUITests/ZDriverScratch.swift` alone.

**The specification** is the Kotlin: `LibrarySearchPanel.kt`, `LibrarySearchPanelParts.kt`, `LibrarySearchResults.kt`, `RecentSearchCovers.kt`, `LibraryEmptyState.kt`, `LibrarySearchPanelHost.kt` and their diff
(`git diff 93b07d8a..3cb10d36 -- ../feature/library ../app/src ../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppBookRow.kt`), then `AppSearchPanel` and `LoopEmptyMessage` in `../docs/design/system/project/components/`.

## What to build

**1. Search stays a page on the iPhone**, with its field at the top and the same rows as Android:
- Nothing typed: "Recently read", the last six books as covers, three to a row, each with title, author and how far it is read ("71% read", "Finished": `librarySearchReadState`). Today a book without a kept place says "Resume from saved location"; that goes. Rows from the text size where Android has them (`RecentRowFontScale`).
- "Filter by": up to three tags, genres or moods as `LoopJacketRow` with three covers, "Genre · 8 books" and the diagonal arrow, in place of the chips.
- "Books" with the count, rows with the larger cover and title, "Pip Hallow · 24% read" on one line, the reason of a match with the marked letters, an arrow at the end and hairlines between rows. At accessibility sizes titles wrap to two lines, never cut after a word and a half.
- "Show all 8 in All books" in the foot. The foot and the list stay above the keyboard; a drag on the list puts the keyboard away.
- "No matches" with `LoopEmptyMessage` and Clear search.
- **Covers.** A cover that the grid has not shown yet is a letter in Search today. Fetch it when its row comes into view, as in brief 2. The same `LibraryCoverIndex` serves the tag rows; it is worked out once per library, away from the main actor, and typing never waits for it.

**2. One look for nothing found.** `LoopEmptyMessage` for: no books match the filters or the search in the Library, an empty view of the heading's menu (`emptyViewCopy` keeps its words), a long section without matches, Lists' pages where Android uses it. Compare each `AppEmptyState(` in the app with
the Kotlin and say in the report which stay and why. The way back is the button the Kotlin has.

**3. App tests.** You can't run them. Go through `YabaiUITests` for everything that looks for what these three briefs changed (chips in search, tiles, letter grids, captions, "Exact pages", "Apply range", list rows, "Just started", closing a sheet) and correct it. Keep the walks' coverage; add no new walk unless a changed page has none.

## Tests

- `readState` in `FeatureLibraryTests/Fixtures/LibraryFilterOverview.json`, all cases, and the ported `LibrarySearchReadStateTest`.
- A test that a search row and a tag row ask for a cover that is not there, once.
- Render tests: nothing typed, results with a tag row, no matches, no books match; Graphite and Paper, default and accessibility size, 375 and 402 wide.
- Then the whole package once: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh`. A test with waits can fail on a busy Mac: run such a group again with `--no-parallel` before you call it a fault. One preferences test fails inside your sandbox (`AGENTS.md`).

**Report** in `reviews/loop-search-3-search-swift.md`, short, as in brief 1.
