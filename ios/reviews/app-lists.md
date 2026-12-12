# Slice 37 review — Lists integration

**Changes requested.** Six Swift scratch tests reproduced differences from the current Android implementation. Both requested test filters pass with the scratch file removed. The first three findings involve code inherited from earlier slices that the new integration calls.

Kotlin references use the file names in the app package unless a module is named. Swift files are in `YabaiKit/Sources/AppCore` unless qualified. I read the Kotlin paths and ran the Swift reproductions on macOS.

## Findings

### 1. High — Select all can hide unrelated lists after a server disconnects

**Ran `disconnectedFilter`.** Start on the Kavita chip, enter Select several, disconnect Kavita, refresh the catalog and update the route followed by the retained screen. Tap Select all, then Hide.

- **Kotlin** — `ListsRoute.kt:144–145,771–774,796–809`, FeatureLists `ListsScreen.kt:103–106` and `ListsBrowse.kt:84–90`. The screen displays All as a fallback. Selection still uses the stored Kavita filter. It picks zero IDs and Hide stays disabled.
- **Swift** — `ListsRoute.swift:97–100,154–156`, FeatureLists `ListsScreenState.swift:97–114,193,206–208` and `ListsTopBar.swift:102–108`. The route correctly sets an empty array. The screen overwrites it from the fallback All page. The preference store received Hide for **Want to read, Grimmory magic shelf 9 and Grimmory shelf 10**. A subsequent route update set the array back to empty. The result depends on update order.

Give one owner responsibility for the selection IDs. Use the route filter consistently even when the displayed chip falls back.

### 2. High — A cancelled magic-shelf refresh reports a successful save

**Ran `cancelledRefresh`** with the real `RoomServerShelfStore` and in-memory GRDB. Save Grimmory's In progress filter as a magic shelf. Creation returns shelf 9 with no sort field. Its first book fetch throws `URLError(.cancelled)` while the enclosing task remains active.

- **Kotlin** — FeatureLists `ServerShelves.kt:238–244,344–345,367`, CoreModel `SuspendCatching.kt:14–22`, `AppListsModule.kt:237–242,358–366`, `AppSmartListSave.kt:55–68`. The already inserted shelf remains in Title order. Cancellation escapes before the order write and creation callback. No toast.
- **Swift** — FeatureLists `ServerShelves.swift:313–322,417–418,429–430`, `AppListDrafts.swift:48–53`, `AppSmartListSave.swift:26–33`. The refresh catch recognizes only `CancellationError` or cancellation of the surrounding task. It returns the ID, writes **DateAdded** and shows **“Saved to Lists”**. With an explicit creation callback this path can also open the list.

Use the shared cancellation predicate or `runSuspendCatching` at the refresh catch. The outer handler cannot recover an error the store already swallowed.

### 3. Medium — A server refusal loses the reason and looks like an outage

**Ran `responseFromKavita`** through the owner and real shelf store with a client throwing a separate `LocalizedError` matching the source error's shape. I traced the production error type by inspection. Input was a reading-list create response of HTTP 403 with detail “Read only”.

- **Kotlin** — DataKavita `KavitaListsApi.kt:103–110` and `KavitaApi.kt:709–729`, `AppListsModule.kt:278–279,358–366`, FeatureLists `ServerShelves.kt:339–341`. The HTTP error is an `IllegalStateException`. The toast is “Kavita didn't save that: Kavita request failed (403 Forbidden): Read only”.
- **Swift** — DataKavita `KavitaListsApi.swift:429–436` and `KavitaApi.swift:212–216,590–616`, AppKavita `KavitaReadingListClientAdapter.swift:44–48`, `AppServerLists.swift:41–48`, FeatureLists `ServerShelves.swift:411–416`. The client propagates `KavitaError`. Only `ListsError.illegalState` gets the detailed message. Observed **“Couldn't reach Kavita, so nothing changed.”**

Map the equivalent state errors at the source boundary. Keep transport errors on the generic path. The added test double at `Tests/AppCoreTests/AppListsTestSupport.swift:49–55` already throws the mapped type, which hides this integration gap.

### 4. Medium — A retained page still allows book selection after losing ownership

**Ran `pageAfterOwnershipRefresh`.** Open the cached, owned Akira reading list with two issues. Update the same GRDB row to a public list owned by someone else, refresh the catalog, update the retained page and call `bar.synchronize`. Open the first book's menu with a library action context.

- **Kotlin** — `AppListLibraryModes.kt:187–194`, `ListsRoute.kt:276–279` and FeatureLists `UserListPage.kt:319–324`. The new list is read-only. Add books and selection are both unavailable.
- **Swift** — `ListsPresentation.swift:67–78`, `ListsTopBar.swift:80–90`, FeatureLists `UserListPageState.swift:40–44,75–91,138–161` and `UserListPage+Views.swift:209–221`. The bar removed Add books, but the page kept its original `canSelect` and callback. Its **Select** action put `kavita:item:1` in the route selection. A freshly built page correctly disabled both. No remote write was attempted.

Refresh eligibility and callbacks with the page, or have line 46 recreate the page when eligibility changes. Retaining it by list ID alone as suggested in `reviews/app-lists-swift.md:53` is insufficient.

### 5. Medium — A pending request blocks writes to an unrelated server

**Ran `independentStores`.** Hold a Kavita list creation open at the client, then create a Grimmory shelf named Dune. The second store returns immediately when called.

- **Kotlin** — `AppListsModule.kt:271–280,358–367`. Each change launches independently. While the Kavita request is suspended the Grimmory store can receive the second call and complete it.
- **Swift** — `AppServerLists.swift:11,37–50,83–92`, CoreCommon `SerialWriter.swift:13–19`. Every server uses the same tail task. A device preference write completed, but the Grimmory call log was still empty after 100 ms. Only after releasing Kavita with cancellation did Dune get created. There was no cancellation toast.

Keep writes to the same store ordered without making a different server wait for that request to finish. The coder disclosed this delay in §4.

### 6. Medium — An immediate missing-session failure arrives after return

**Ran `noSessionBeforeReturn`** with a client that throws immediately, as when a stored session disappears while New list is open. Recorded the failure callback and a marker immediately after `createServerList`.

- **Kotlin** — `AppListsModule.kt:278–279,358–366`, FeatureLists `ServerShelves.kt:229–232`, source:kavita `KavitaReadingListClientAdapter.kt:37–39,79–81`. On the main thread the missing-session check throws before network or database suspension. Order is **failure, return**.
- **Swift** — `AppServerLists.swift:37–48,87–91`, CoreCommon `SerialWriter.swift:13–19`, AppKavita `KavitaReadingListClientAdapter.swift:6–12,44–48`. Even with no prior work the check is queued and the failure hops back to the main actor. Observed **return, failure**.

The source-specific session check needs a synchronous path through the source-neutral contract if this ordering is to survive.

## Test accounting

**11 faithful in scope, 0 weakened, 0 missing.** The four Kotlin files contain 15 cases. Three connection cases were already complete. The remaining sync-settings case belongs to line 46.

| Kotlin suite | Review |
|---|---|
| AppListLibraryModesTest | 4/4 in FeatureListsTests. Same issue order, deduplication, unrelated series, unchanged single pick, magic-shelf fields and fit, and shown versus hidden removals. |
| AppListsCatalogDataTest | 2/2. Full value equality replaces JVM object identity for the book struct. The reuse test still distinguishes a copied state from a newly allocated equal catalog and rebuilds the connected set. |
| SourceListOrderTest | 2/2 due here. Reversed, disconnected and default orders survived. Case 3 is legitimately deferred with `UnifiedReaderScaffold.kt:843`. No Swift `toSyncSettingsUiState` exists. |
| AppConnectionStateTest | 3/3 due here. Cases 4 and 5 gained the deferred assertions in place. Case 6 checks exact wording and order, Local alone and Grimmory alone. |

Nine new ports and two extensions to existing tests. No case needs line 43's real server graph. All **16 added tests** assert observable behavior. Their doubles leave gaps in request timing and error propagation. The adding test checks the final rows and immediate navigation, which alone cannot prove the order of the two store calls.

The six passing scratch cases covered the delayed final shelf and shutdown of observation, ordered pin/hide/open and cancellation, removal and immediate Undo with a changed catalog, mirror refusal followed by cancellation, adding with and without seeded picks, and a partial CBL import with a local CBZ, filename fallback, trimmed rename and move ordering. The mirror kept a series with another issue present. A mirror failure left the local write intact.

## Scope, boundaries and line 46

Compared all 12 Kotlin files in the brief, including `AddToListHost.kt`, `AppBookPageLists.kt`, `AppCblImport.kt`, `AppHomeReadingOrder.kt`, `AppListDownloads.kt`, `AppListFinished.kt`, `AppListsCatalogData.kt` and `AppReaderListContextSaver.kt` in addition to the four app files cited above. Reviewed the five eager flows, draft and Undo sequences, destinations, filter save, page actions and editor decisions. No additional missing declaration found in those files.

The two new manifest edges are used by the list stores and `JournalFinishedList`. Changes stay in the reported targets. No new server names or Stump branches in AppCore, concrete app-wide state owner, detached collector or synchronous mutex held over suspension found. The main owner definition is 162 lines. Counting its six extensions as part of the type gives **299 physical lines, 269 excluding blanks and comment-only lines** across `AppListsModule.swift:12–173`, `AppCblImport.swift:20–39`, `AppHomeReadingOrder.swift:9–45`, `AppListFinished.swift:15–21`, `AppListLibraryModes.swift:123–147`, `AppListsCatalogData.swift:67–93` and `AppSmartListSave.swift:15–35`. The coder's file count alone does not establish the brief's per-owner 250-line limit. The counterpart of `AppListsModule.kt:78–369` itself was split into the owner, drafts and server work.

**Line 46 handoff is incomplete.** These are scaffold responsibilities outside the 12-file port. Add them to the host checklist in `reviews/app-lists-swift.md:42,62–63,126`.

- **Ran the input contract.** `UnifiedReaderScaffold.kt:217–248,265–313,510–511,660–661` keeps selection active into a series, allows any item and seeds each browse context once after selectable items arrive. Pass the selected and shown items in display order. With Akira 1 already present and 1 and 2 shown, `AppListLibraryModes.swift:112–120` kept both when seeded and removed 1 when given just 2. Back closes selection and returns without saving. Done clears selection after applying the change.
- **Read only.** `UnifiedReaderScaffold.kt:165–181,279–286,476,506–511,719,726–739` requests Filters for smart modes, suppresses persistence of intermediate filter changes and ends the mode if the user leaves after reaching its library. Use `AppListLibraryModes.swift:32–57,83–110` for restoration, including exit via another source. Supply the creation callback only for New smart. Ordinary saves offer Open.
- **Read only.** The coder correctly flags both bar differences. FeatureLists `ListsScreen+Views.swift:242–258` and `UserListPage+Views.swift:274–293` hard-code the empty title and Select all visibility. Binding them alone cannot apply `ListsTopBar.swift:44–49,111–114` to match `ListsRoute.kt:707–711,764–766`. The controls need those inputs or the host must compose the actions separately.

## Verification and limits

Inspected `git status --short`, `git diff HEAD` and the untracked files. `git diff --check` exited 0 with no output. Only `reviews/app-lists.md` remains from this review. Deleted `YabaiKit/Tests/AppCoreTests/Slice37ReviewTests.swift` before the two requested runs. The first scratch build could not link DataKavita from AppCoreTests, so I used a local error double without changing dependencies.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice37ReviewTests
✘ Test run with 12 tests in 1 suite failed after 0.140 seconds with 8 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite ListsRouteAddedTest passed after 0.753 seconds.
✔ Test run with 483 tests in 75 suites passed after 0.753 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Suite FeatureListsAddedTests passed after 0.446 seconds.
✔ Test run with 106 tests in 21 suites passed after 0.446 seconds.
```

The eight failed assertions belong to the six reproductions above. Both requested filters exited 0. Three existing Android content-URI cache tests were skipped. Only ZIPFoundation's watchOS manifest warning appeared in those runs.

I did not run Android, the full Swift suite, a simulator, production adapters or live servers. I inspected the security-scoped start and conditional deferred stop in `AppCblImport.swift:6–11` and exercised local URLs only. Files-provider grants, real scene restoration and the final SwiftUI host remain unverified.

**Suggested port-plan entry** — Keep line 37 open for the six findings. Record the line 46 requirements above and the deferred sync-settings test. No plan, design-system, source or existing test edits made.
