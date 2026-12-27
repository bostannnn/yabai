# Brief: Lists, the readers and the Journal after Android's two reviews

For a fresh Codex session, 27 December 2026. This is Part 2 of `reviews/iphone-review-round.md`. The Swift has been compared with the Kotlin already;
this brief lists only what is wrong. Fix all of it in one round.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository.
Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. No second build folder.
No new module or dependency, no raw SwiftUI control or literal number or colour in a feature file, never raise a design baseline.
Don't edit `IOS_PORT_PLAN.md` or `parity/`.

**Files.** Another session owns `FeatureLibrary`, `FeatureLibraryShelves` and the library files of `YabaiApp`: read them, don't write them. Yours are
`CoreDatabase/UserListDao.swift`, `FeatureLists`, `FeatureReaderCore`, `FeatureReaderComics`, `FeatureReaderPDF`, `FeatureReaderEPUB`, `AppCore`
(the files named below), `YabaiApp/ListsTab.swift`, and their tests.

The Kotlin is the specification. Read each named file and its test, and port every new test case (the names in backticks). Kotlin paths are from the repository's
root; the packages are `app/src/main/java/com/example/unifiedreader/` and `feature/<module>/src/main/java/com/example/unifiedreader/feature/…`.

## 1. Undo in a list puts back the entries as they were

Now `AppListLibraryModes.changeListBooks` rebuilds removed books from the library's catalog: a book that isn't in the library is lost, the others get today's date.

- New `FeatureLists/ListBookChange.swift`, from `ListBookChange.kt`: a value with `before`, `removed` (the entries themselves), `after`, and the two `undo` functions. Use the
  existing `UserList.changingBooks` where it already says the same as Kotlin's `after`; one rule, not two.
- `UserListDao.restoreEntries(listId:removed:positions:atEpochMillis:)` in one transaction, as in `UserListDao.kt`: the original positions, gaps included; books added since go behind them.
  Position arithmetic as in `addEntries` (Int32 wrap). Nothing happens when the list is gone. Add it to `UserListsDao`, and `restoreEntries(list:removed:)` to `UserListStore`.
- One conversion from `UserListEntry` to `UserListEntryEntity`, used by `toListEntity` as well.
- On a server: put the books back by their saved ids (also those the library doesn't have), `refreshList(force: true)`, then the order (`setOrder` for a server shelf, else `reorder` with the
  shelf's own `itemIds` from before the change, hidden ones included), then compare and throw `ListsError.illegalState("Could not restore …")` with at most three titles, then an ellipsis
  as Kotlin's `joinToString(limit = 3)` does. The reader must see that sentence in the toast: check that `shelfChangeFailedMessage` shows it.
- `AppListDrafts.restoreDraft` and `AppListsViewModel.restoreDraft` go; `changeBooks(change:)` takes their place. The serial writers already keep Undo behind a removal that is still running: keep that
  and prove it with a test. Want to read's mirror gets the removed books from the catalog as it was at the tap. The `catalog:` parameter disappears from `ListsBarActions.changeBooks` and `ListsTab.swift`.
- Tests: `ListBookChangeTest` (three cases), the new case of `UserListDaoTest`, and one in `AppCoreTests`: Undo tapped while the removal is still being written.

## 2. A comic on its last page stands at 99 % until its reader says it is finished

`AppCore/AppProgressSummaries.swift` from `AppProgressSummaries.kt`: an unfinished comic (CBZ, CBR) with a page is at most 0.99; `finished` is the reader's word or, for a book from a server, a saved
percent of exactly 1.0, for all three locator types. A PDF or EPUB is unchanged. Port the three new cases of `AppProgressSummariesTest`.

What follows from it, please check and add a case where one is missing: a list's read count, "Finished" lists, Hide finished, "keep the next 3 downloaded" and `libraryAppliedFilter…` reading status all
go through the summary. If any place in your files compares a saved page with the page count itself, report it.

## 3. A finished comic stays finished, and the Journal counts it once

- `ComicReaderProgressStore.isFinished(item:)` with the default `false`; `ComicsReaderSessionAdapter` answers from the session store.
- `ComicsReaderSessionAdapter.savePage` as in Kotlin now: the same page saved again never takes Finish back and never stamps a new date; only another page does.
- `ComicsReaderState`: `explicitlyFinished`, `finishBook()`, the cases in `onPageSettled`, `onContinuousPositionSettled`, `onContinuousRestoreLanded`, and the saved state's 22nd value (an old saved
  state without it still restores). `savedScrollOffsetRatio` and `isFinished(pageCount:)` as in `ComicReaderCompletion.kt`.
- `ComicsReaderScreenState.navigatePastEnd` now writes only a finished progress; the next save on a long last page overwrites it as unfinished. It must do what `finishBook` in `ComicsReaderEntry.kt` does:
  `finishBook()`, save the place and the resume place, then ask for the finish page. `finished` and `persistPosition` use the new functions.
- `JournalRecordingComicReaderProgressStore.savePage`: records when the page moved **or** when the book has just become finished (`finishedNow`). Exactly once, also after reopening.
- `ComicsReaderScreenState.selectPage` in paged mode goes through the spread's `settledReadingPosition`, as `goToComicPage` does: choosing the spread you are on must keep the last page's progress.
- Tests: the new cases of `ComicsReaderStateTest`, `ComicsReaderSessionAdapterTest` and `JournalRecordingAdaptersTest`, and one through the screen state: a long strip whose last page is taller than the
  screen, Finish, leave, open again: still finished, one Journal entry.

## 4. Reading time

- `PdfReaderScreenState.navigateNext` ends the timed session at Finish; reading on after the finish page is closed is never counted. Only leaving ends it (`PdfReadingPosition.next`). Comics and EPUB
  don't end it: add a case for each of the three (start, Finish, turn back, leave: one session over the whole time, with the right last page).
- `ReaderActiveSessionTracker.flushAndReset` reads `fromPage` and `fromPercent` inside the launched work, so a second start changes the first record. Build the input before launching, and drop the
  reassignment after it, as Kotlin does now. Port `catching a closing book starts a second session…` as far as the tracker goes: 100–200 with pages 1→2 and 250–400 with 2→3.
- **The next issue from a finish page.** `ReaderHost` gives each book its own view (`VisitKey`), so this should be right. Prove it, in the style of `ReaderBookSessionTest`: replace the book in a hosted
  `ReaderHost`, twice within one format and once across formats, and check that each one's place, settings and reading time are saved under its own id. If that shows a fault, fix it.

## 5. The last page alone says 100 %

`readerDockProgress` and `readerPagePercentLabel` move to `FeatureReaderCore/ReaderSlider.swift` as in `ReaderSlider.kt`. EPUB's `epubDockProgress`, the comic dock and picker and `PdfDockPosition` use them. Remove
`comicPercentLabel` when nothing needs it any more. Cases: page 199 of 200 is "99%", 200 of 200 is "100%", in a comic spread and in a PDF.

VoiceOver on the slider is right already (one swipe is one page or one spread). Add the case of a two-page book in both directions, for a comic and a PDF, so it stays right.

## 6. The flight between a folder and its list (`FeatureLists/ListFlight*.swift`, `ListPanePlaces.swift`)

Kotlin: `ListFlight.kt`, `ListFlightFolders.kt`, `ListFlightStage.kt`; tests `ListFlightBooksTest`, `ListFlightTest`.

- **Only when both show the same books.** A folder reports the ids of the covers it draws (`ListPresentation.folderBooks`) together with its place, in `FlightOrigin`. Compare them with the first three of the
  page's `coverItems`, in order, with `textEquals`. If they differ there is no plan and the page only fades. The place and the ids of a tapped folder are both taken at the tap. The page's books are already in its
  order: use them, sort nothing again.
- **A refresh during a flight changes no cover.** `FlightFlyers` looks its book, number and finished mark up in the live page, so a cover can vanish or change on the way. `ListFlightCover` carries what it
  draws from the moment the plan is made, in the phone's plan as the wide one already does with `item`. A changed title, progress or finished mark on the way changes nothing that flies.
- When the ids of the page's first three books change on the way, or the source folder's no longer match them, the plan is dropped and the page goes on fading from where it is. The spring keeps running.
  Observe it narrowly: the page and the drawer must not be rebuilt for it, and a scroll must not run it.
- **Reopened from its other folder on the way back.** A list can lie in Recent and in its own section. `request(_:)` with the same list always turns back to the old folder. When the tapped key is another
  one, the window lands at once and a new flight starts from the tapped folder, at progress 0. The page stays mounted, so its places are still known and no new geometry will arrive: measure from them. The same
  folder tapped again still turns back from where it is.
- Tests: the matching cases of `ListFlightBooksTest` (not the one about writing directions), `reopening through another folder starts a new flight from the drawer`, a folder with other books, a refresh
  that changes a title, one that changes the order, and a reopened page that still finds its name and covers.
- Keep Reduce Motion, the edge swipe, an interrupted flight and the wide pile's travelling covers as they are.

## 7. What is shown is what is picked (`UserListPageState.swift`, `UserListPageControls.swift`, `AppCore/ListsTopBar.swift`, `ListPageMenu.swift`)

- `selectAll` picks `list.entries`, so with Hide finished or a filter on, Remove takes out books you don't see. It picks the shown books. When a filter or a refresh hides a picked book, it leaves the
  selection. "Select all" is there while a shown book isn't picked: one rule in `UserListPageState`; `ListsBarActions.canSelectAllBooks` goes. Kotlin: `ListsRouteState.updateSelectableBooks`, `ListNarrowing.selectableIds`.
- The heading says "24 of 48" as soon as anything is left out, also by Hide finished alone.
- `UserList.showsDownloadSwitch` as in `ListDownloads.kt`: an empty list keeps the switch while it is on, so it can be turned off.
- Port the new cases of `ListNarrowingTest`, `ListDownloadsTest` and `ListsDrawerTest` that belong to these three points.

## At the end

Run `CoreDatabaseTests`, `FeatureListsTests`, `FeatureReaderCoreTests`, `FeatureReaderComicsTests`, `FeatureReaderPDFTests`, `FeatureReaderEPUBTests` and `AppCoreTests`, once, together. Keep the app tests in
`YabaiUITests` compiling and name the ones whose expectations change. Leave a report in `reviews/iphone-review-2-swift.md`: what changed per point, where you chose differently from Kotlin and why, which
Kotlin cases you didn't port and why, and what you couldn't check. No paths of this Mac in it.
