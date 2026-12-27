# Brief: review of everything since build 33 (for build 34)

For a fresh Codex session. You are the reviewer: change nothing except your report, `reviews/iphone-build-34-review.md`. Read `AGENTS.md` first.

**Rules.** Use no skills from your global instructions, read no skill files from outside this repository, no work tools, no commits, no `git stash`, no simulator, no `xcodebuild`. Reading is enough. If a finding needs proof, one run of
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<target>'` with a scratch test that you delete again; waiting for the lock is normal. Say for each finding whether you ran it or only read it. Be done in about 20 minutes.

**What to review:** `git diff cb8f0aa9 -- .` and the new files (`git status --short`). What was wrong and what was meant is at the top of Status in `../IOS_PORT_PLAN.md` ("the owner's first look at build 33"). There is no Kotlin model for this round: judge
the behaviour. Look above all for faults that a reader would meet:

1. **Saved covers.** After a sync the app keeps the addresses of covers saved on the device (`VisibleLibraryCoverRegistry.removeAll(keepingSaved:where:)`, `RemoteCoverController.refreshSourceAfterCatalogSync`). Can a cover that did change on the server stay
   the old one, a cover that is gone stay forever, a pending request or a retry be lost, a request of before the sync publish into the state of after? `indexedThumbnailFile` now looks on the disk while its folder is unread, `warmCacheIndexes` reads the thumbnails
   first; `StoredFile.swift` replaced FileManager's attributes.
2. **Decoded covers** (`DecodedCoverCache`): the budget, trimming in the background and on a memory warning, races with a running decode.
3. **Library:** one paging view per source is kept (`LibraryGridPagingCache`): stale books after a sync, a changed sort or filter, sign-out, a cleared library; memory. `LibraryCoverImageRequests+Views.swift` keeps the picture of the same book while its
   address is missing: can a cell show another book's cover?
4. **Downloads:** `storedDocumentItemIds` reads each folder once.
5. **Start:** `AppCoverWarmup`: folders of Lists, those of the servers after the saved catalog is there; it must end, and never hold up what is on the screen.
6. **Search:** one search page; from Lists it finds lists first (`LibrarySearchPanelState`, `LibrarySearchPanelHost`, `ListsRoute.search`, `UnifiedReaderScaffold`). Leftovers of the removed search tab, Back and the swipe back, the Library's own query and filters after
   a search from Lists, an open list or a half-written list, iPad and landscape. The drawer's field no longer updates everything for each letter (`ListChanges`): does anything that depends on the words miss an update now?
7. **Journal pile** (`AppCardPile`, `JournalScreen`): cards of any height, one card, a card that changes its height or goes away while scrolled, the end of the page, VoiceOver order and taps on covered cards, the largest text, Reduce Motion, High Contrast, iPad.
8. **Settings:** the tag count runs again only when the library or the choices changed (`SettingsRoute`).

**Report:** findings, most severe first (P1 = the reader loses something or cannot go on, P2 = wrong or missing, P3 = small), each with file and line, how to get there, what happens and what should happen. Then what you looked at and found right, in a line each, and
what you did not check. No remarks about style.
