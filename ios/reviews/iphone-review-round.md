# What Android's two reviews changed, on the iPhone

Everything below was found and fixed on Android on 26 and 27 December 2026 (local `main`; the reasons are in `docs/plans/LOOP_NATIVE_PLAN.md`,
"The review of everything since 0.54.0", "The review of what came after it" and "A series shows all its issues"). None of it has been
compared with the iPhone. Go through your part line by line: look at the Swift first, write "same", "was wrong, fixed" or "doesn't exist
here" behind each line in your report, and fix what is wrong. Logic is checked with fixtures generated from the Kotlin where one exists.

Two parts, for two sessions at the same time. They write different files; ask the other one before you touch its part.

## Part 1 · The Library and series (`FeatureLibrary`, the library files of `YabaiApp`)

1. **A series shows all its issues, however you got there** (`LibraryFiltersAside.kt`, `AppSeriesFiltersTest.kt`). The Library's view, filters and search wait
   outside and come back with Back, another library or a restart. On the iPhone only `openListSeries` does this.
   **Was wrong, fixed:** `LibraryFiltersAside.swift`; every change of the app's state passes through it.
2. Filters and a search picked on the series' page are for that visit: never saved, gone when you leave. The heading and Select all follow them; the
   pile and "Download 14" are always the whole series. No list's Save there while Filters is open for a smart list.
   **Was wrong, fixed:** picks were saved for the whole Library, and a list's Save stood there. The heading, Select all, the pile and Download: same.
3. "See all" on a book's page, for Local and Grimmory: the Library with that series as its only filter, and the search ended.
   **Was wrong, fixed** (`LibraryBookPageHost.swift`).
4. **The pile's button returns to the view it was pressed in:** reading status, "On this device" and library as they were, the other filters as they are now. Kept
   for each library in the app's state, so a series, a book, a search or another tab doesn't lose it; forgotten when In progress is picked in the heading's
   menu. The rules are in `LibraryPileReturn.kt`, the cases in `LibraryPileReturnTest.kt`; what Android does with Back the iPhone does with the button
   (plan, "The review of the covers that travel", "What the iPhone needs of it").
   **Was wrong, fixed:** `LibraryPileReturn.swift`, kept in `LibraryRoute` and saved with the window.
5. A series lies on the pile while an issue is being read or one follows the last finished one; an earlier gap alone doesn't bring it back.
   **Same** (`LibraryPileEntries.swift`, since slice 5).
6. Select all and Remove mean the books that are shown. The count says "24 of 48" as soon as anything is left out.
   **Same** in the Library (`LibraryGridHeading.swift`, `LibraryScreenState.swift`). The lists are checked with part 2.
7. Download names only what nobody has asked for yet. **Same** (`LibrarySeriesDownloads.swift`, since slice 5).
8. After a rotation only the issue you looked for is remembered; the first one makes room for what was read since.
   **Same:** the page and its pile stay alive while the iPhone turns (`LibraryFoldPage.update`).
9. A series' own cover stays until its issue's has loaded, but no issue's cover stands in for the next one.
   **Same** (`LibraryCoverActionCard.swift`, since slice 5).
10. "All 1 read" only while all books of the series are in view; a genre, author, tag or language spelled with other capitals is one name, in the count
    and in the books it finds; Short and Very long together, and all four lengths, show their pick; Search offers no tag, genre or author whose
    Filters section is hidden.
    **Partly wrong, fixed:** finding books by a name in other capitals was right already; the rest was not.
11. The progress of a server's first sync shows at once, not after the next start.
    **Was wrong, fixed:** the iPhone had the same gap (`refreshAfterSyncs`, `AppOwnerStartup.swift`).
12. **A full sync that ends takes nobody out of what they opened meanwhile** (`RemoteSourceConnectionForm.afterSync`, two tests in
    `RemoteSourceConnectionControllerTest`): it opens the Library only for a reader who is still in Settings. Before, it closed the open series and the
    open book, minutes after "Sync now" or the first sign-in. `RemoteSourceConnectionForm.swift` has the old rule.
    **Was wrong, fixed,** with Android's two tests.
13. The Library doesn't close when a book leaves the pile while its covers are drawn (Android: an index past the end in `PiledBooks`). Take the book out while
    In progress stands behind the pile, with reduced motion too.
    **Same:** it doesn't close. A new test takes the first, the last and all books out between two frames (`LibraryFoldHeaderTest`).
14. Right-to-left comic series lie the same way in the grid, on the pile and in the details.
    **Same** (`LibraryGridCoverCard.swift`, `LibraryBookPage+Views.swift`).

## Part 2 · Lists, the readers and the Journal (`FeatureLists`, `FeatureReader*`, `FeatureJournal`, the lists files of `YabaiApp`)

1. **Undo in a list puts back the entries as they were:** the same records, dates and places, also books that aren't in the library now
   (`ListBookChange.kt`, `ListBookChangeTest`, `UserListDaoTest`). A server's Undo checks what came back and names what is missing.
2. **A comic on its last page stands at 99% until its reader says it is finished** (`AppProgressSummaries.kt`, its test). A server's own 100% counts as before. Look
   at what follows from it: the pile, Up next, read counts, filters, downloads.
3. The Journal counts a book as finished when the reader says so, also when the page didn't change, and exactly once (`JournalRecordingAdapters.kt`).
4. The next issue opened from a finish page: the last one's place, settings and reading time are saved under the last one.
5. Reading on in a PDF, a comic or an EPUB after closing its finish page counts as reading time.
6. A list flies only while its folder and its page show the same books; a refresh during the flight changes no cover; the same list opened from its
   other folder on the way back flies from that one.
7. The slider of a two-page book moves with one VoiceOver swipe (`readerAccessiblePage`).
8. The page's ordered books are used for the flight, not sorted again.

## How

- Codex writes, you build and look, as in `docs/plans/LOOP_NATIVE_PLAN.md` ("How a stage runs"). While building only the package tests of the targets you change; at
  the end the whole package once and one look on the simulator, each behind the lock. No app tests: keep them compiling and name the ones that need a run.
- Update `IOS_PORT_PLAN.md` (what was decided, where it stopped) and the plan's lines that say "still open on the iPhone".
- Hand over with the commit, the list above with its answers, and what you didn't check.
