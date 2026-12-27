# Brief: the last fixes before the iPhone's next version, Lists and the readers

For a fresh Codex session, 27 December 2026. A review of everything since 0.54.0 found these. Check each one in the code first; if something already prevents it, write that
in the report and change nothing. Fix the rest in one round, each with the smallest change that is right.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository.
Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. No second build folder.
No new module or dependency, no raw SwiftUI control or literal number or colour in a feature file, never raise a design baseline.
Don't edit `IOS_PORT_PLAN.md` or `parity/`.

**Files.** Another session works in `FeatureLibrary`, `FeatureLibraryShelves`, `AppCore/AppLibrary*`, `AppCore/LibraryFiltersAside.swift` and `YabaiApp/Library*` at the same time, in this same
folder: read them, don't write them, and don't be surprised by changes there. Yours are `FeatureLists`, `FeatureReaderComics`, `YabaiUI/AppListFolder.swift`, `AppCore/AppListDrafts.swift`,
`AppCore/ListsRoute.swift`, `YabaiApp/ListsRoute.swift`, `YabaiApp/ListsTab.swift`, and their tests.

## 1. Undo on a server's list never overwrites an order made elsewhere (`ListBookChange.swift`, `AppListDrafts.swift`, `ServerShelves.swift`)

Remove B from A, B, C on the phone; elsewhere the list becomes C, A; Undo sends the whole old order A, B, C, and C, A is lost.

- After the refresh, take the list's order as the server has it now. Leave the books that stayed where they are. Put each restored book behind the nearest book before it in the old order that is in the list now
  (a restored one counts), or at the front if there is none. When nothing changed elsewhere this gives exactly the old order. A pure function with its own tests: nothing changed, order changed, a book added elsewhere,
  a neighbour removed elsewhere, the first book removed, several neighbours removed, hidden ids.
- Undo after "Move to the top" (nothing removed) skips the refresh today. It refreshes too. If the server's order is still the one our own change left, the old order comes back as now; otherwise nothing is sent and the
  reader gets one plain sentence through the usual failure message: the list was changed somewhere else.

## 2. An Undo that fails halfway shows what the server has (`ListBookChange.swift`)

Kavita gets one request for each book. When the second fails, the first is back on the server and the phone still shows both as gone. On a failure that isn't cancellation: refresh the list by force; if that works, name the
books that are still missing, as the check at the end does; if it doesn't, pass on the first failure. Cancellation stays cancellation.

## 3. A server list deleted while its books are being picked (`AppCore/ListsRoute.swift`, `ListsRouteState.swift`)

`reconcilePage` calls `state.back()`, which only ends the selection, and the empty page stays. Give the vanished list its own way out: it clears the selection, the drafts of that list and the open list together, after
checking that the same list is still missing.

## 4. A list opened again while it is still closing, on the iPad (`ListFlight.swift`, `ListFlightStage.swift`, `ListPageWide.swift`, `ListPanePlaces.swift`)

The route makes a new `UserListPageState` with a new pane, but the page on screen keeps its identity, because it goes by the list's id: the new pane can stay without its pile, measurements and callbacks.
Prefer keeping the page state that is still on screen when the same list is opened again; otherwise put the pane's identity into the keys of the loading and the measuring. Test it in a real window, as
`ListFlight`'s test of a reopened list does.

## 5. The largest text on the iPad (`ListsScreen+Views.swift`, `AppListFolder.swift`)

The tablet branch always lets folders overlap and holds names to two lines, so at accessibility sizes a folder covers the words of the one above it. Use what the phone already does at those sizes: no overlap, natural
height, the covers below the words.

## 6. Select books in an empty list (`ListPageMenu.swift`, `UserListPageState.swift`)

The menu offers it when no book is shown, and then the page has no bar. One rule in `UserListPageState` for both the button and the menu; a selection ends when no shown book is left.

## 7. The comic slider searches the spreads on every step (`ComicsReaderChrome+Views.swift`, `ComicsReaderSpreadLayout.swift`)

Single pages and Scroll take the page's own index. For double pages, build the page-to-spread index once, when the layout is made.

## 8. A test that depends on how busy the Mac is

`graphiteStageFromDrawerToGrid` failed once by 0.0005 at the start of the flight. Find the comparison that asks for exact equality of a drawn value, and compare it within half a point. No other check gets looser.

## At the end

Run the package targets `FeatureListsTests`, `FeatureReaderComicsTests` and `AppCoreTests` once, together. Keep the app tests in `ios/YabaiUITests` compiling and
name the ones whose expectations change. Leave a report in `reviews/iphone-last-round-lists-swift.md`: per point what was true, what changed, which tests cover it, and what you couldn't check. No paths of this Mac in it.
