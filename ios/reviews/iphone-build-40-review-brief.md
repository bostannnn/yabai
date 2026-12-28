You are the independent reviewer before a version of the iPhone and iPad app goes out. You did not write this code. Read `AGENTS.md` in this
folder first ("Reviewing", "Known traps", "UI rules"). You are read-only: change nothing, build nothing, run no Xcode, no simulator, no Gradle.

Range: everything in `ios/` since the last reviewed version.
  git -C .. log --oneline e5aa09f3..HEAD -- ios
  git -C .. diff e5aa09f3 HEAD -- ios/YabaiKit/Sources

What it holds (details at the top of `../IOS_PORT_PLAN.md`, entries of 28 December):
1. Search is no tab any more. It is part of the Library (and a series' page) and of Lists. `YabaiUI/AppSearchPanel.swift`, `AppSearchField.swift`,
   `AppBookRow`, `AppListRow`, `FeatureLibrary/LibrarySearchPanel*`, `LibrarySearchResults+Views.swift`, `RecentSearchCovers.swift`, `LibraryFilterRow.swift`,
   `LibraryScreen.swift` (the applied search), `FeatureLists/ListsSearch.swift`, `ListsScreen*`, `ListsRouteState.swift`, `ListFlightStage.swift`,
   `YabaiApp/LibrarySearchPanelHost.swift`, `UnifiedReaderScaffold.swift`, `ListsRoute.swift`, `LibraryRoute.swift`.
   The rules: `../docs/design/system/project/components/AppSearchPanel/README.md`.
2. The value is stored before its observers are told: `AppCore/AppStatePublication.swift`, `PhoneFrame.search`, and publishing comes last in
   `AppCore/AppLibraryStateRecomputeCoordinator.swift`. Look hard at re-entry here: SwiftUI can draw from inside `withMutation`, and that draw can call
   `update` again before the outer `publish` has returned. Can an older state win, a pending computation be lost, the saved route or `states`/`items` be stale?
3. The list keeps its place as SwiftUI's scroll command: `FeatureLibrary/LibraryFoldState.swift` (`keepPlace`), `LibraryFoldScroll.swift`.
4. Build 38 and 39: every page of a Kavita library is read (`DataKavita/KavitaPagination.swift`), a journal removed during a sync stays removed
   (`JournalPull`), connectivity (`RemoteSourceConnectivityPolicy.finishChecking`), the Downloads ring over a batch, room for two title lines, the bars of a PDF
   with "Follow device" (`ScreenAppearance`), the saved theme at the start, the piles' end and the rows that stay (`AppCardPile`, `JournalPeriodRow`, `ListsScreen.tools`).

Look for what a user would notice or lose: lost or wrong data, a crash, a page that stays wrong, an action that goes to the wrong place or is replayed,
a dead end, wrong results, something unreachable with VoiceOver or at large text sizes, leaks and work that never ends, and tests that were weakened.
Realistic data only. No style remarks, no praise, no summary of the change.

Known, don't report: All in Lists has no Sort; accents are not ignored in search; 50 and 60 rows as limits; sources are still computed on the main
thread when opened; R5 (another account) is postponed; the pile on a series' page stays for now.

Report, most severe first. For each finding: severity (blocks the version / should be fixed / can wait), file and line, the steps or input, what happens and
what should happen, the smallest fix, the test that would show it, and whether you proved it by reading every caller or only suspect it.
At the end: what you did not check. If there is nothing serious, say so plainly; do not fill the list.
