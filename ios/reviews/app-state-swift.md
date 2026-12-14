# Slice 30 — AppCore app state

All in-scope declarations are ported. The macOS AppCore run passed 134 tests in 18 suites.

## 1. Files

- Changed only the `AppCore` dependency line in `YabaiKit/Package.swift`. Added `FeatureLibrary`,
  `FeatureLibraryShelves`, `FeatureDownloads` and `YabaiUI`. No new package or test edge.
- Created in `YabaiKit/Sources/AppCore/` — `AppUiState.swift`, `AppUiStateSelection.swift`,
  `AppCatalogSnapshot.swift`, `AppReaderState.swift`, `AppRemoteItemLocalState.swift`,
  `RemoteItemScopeIds.swift`, `AppConnectionState.swift`, `AppToasts.swift`,
  `AppProgressSyncNotice.swift` and `AppPendingRemoteSync.swift`.
- Created in `YabaiKit/Tests/AppCoreTests/` — `RemoteItemScopeIdsTest.swift`, `AppToastsTest.swift`,
  `AppConnectionStateTest.swift`, `AppUiStateAddedTest.swift` and `AppPendingRemoteSyncAddedTest.swift`.
- Created `reviews/app-state-swift.md`. Android, the app shell, the kit's toast implementation,
  signing settings, parity files and the port plan are unchanged.

## 2. Kotlin coverage

| Android app source | Port |
|---|---|
| `AppUiState.kt` | Full. Public catalog snapshot, destination, completion and list context, all 51 state fields and defaults, computed properties, both series-title forms, both local-state updates, scope helpers and cache. |
| `AppConnectionState.kt` | Full. Default lookup, single replacement with a Local no-op, and ordered remote lookup. |
| `AppToasts.kt` | All seven factories. Uses the existing kit messages and main-actor callbacks. |
| `AppProgressSyncNoticeController.kt:7–15` | `AppProgressSyncNotice`. The controller and private helpers belong to line 34. |
| `AppPendingRemoteSync.kt:16–92` | Item state, attempt, item with stored sort key, source group and summary including all counts and ordered gone IDs. Line 34 owns `buildPendingRemoteSyncSummary`, `withAttempts`, `isPendingRemoteSync`, `toPendingRemoteSyncItemState` and private helpers. |

The server refactor moved connection operations into their own file. Connections and series selections
use source keys. Remote ordering follows the current source cases, Kavita then Grimmory. Production
code names neither server. No Stump-specific logic was added.

## 3. Tests

The three specified Kotlin files contain 12 tests. Ported 11 (9 full and 2 partial), deferred 1,
and added 20 Swift tests. The slice contributes 31 tests.

| Kotlin test file | Ported | Deferred |
|---|---:|---|
| `RemoteItemScopeIdsTest.kt` | 2 of 2 | None. Entry identity and a per-entry computation count replace JVM set identity checks. |
| `AppToastsTest.kt` | 4 of 4 | None. The replacement test uses the real `AppToastState`. |
| `AppConnectionStateTest.kt` | 3 full and 2 partial of 6 | Tests 4 and 5 keep only `orderedRemoteConnections()`. Test 4 defers `serverSessions`, `navigationConnectedServers`, `smartListSources` and `connectedListServers`. Test 5 defers `smartListSources`. All of test 6 (`newListServers`) waits for the list adapters. |

Added 8 selection and state tests, 7 scope and refresh tests, 3 summary and sort-key tests,
and 2 toast tests. Each names its Kotlin basis. They include blank names and search, reader fallback,
literal UTF-16 identity, ordered deduplication, partial and changed scopes, and 32 concurrent readers
sharing the same lazy computations. Expectations came from reading the Android sources as requested.
No Gradle run or generated Kotlin fixtures.

## 4. Adaptations and questions

- The single-entry cache compares array content. Rebuilding an equal catalog hits until a different
  catalog replaces it. Separate mutexes protect replacement and the entry's lazy sets. Partial-list
  computations bypass the cache. Swift value equality replaces connection and Local no-op identity.
- The existing iOS theme equivalent of `SystemDynamic` is `.system`. Comic preferences come from
  `FeatureReaderPreferences`, already reachable through the existing feature dependencies.
- Key inputs on a pending item are immutable so the stored `sortKey` cannot go stale. Reconstruct
  the item to change them. Optional scope arguments distinguish omitted defaults from explicit empty sets.
- No missing dependencies, known output differences, open questions or iOS-only APIs. The simulator
  and full package suite were outside this focused check.

## 5. Verification

`scripts/kit-test.sh --filter AppCoreTests` exited 0. The dependency manifest for ZIPFoundation
warned about a deprecated watchOS target. Final output follows.

```text
✔ Test "Added: startup seeding deduplicates IDs and uses 900-bind chunks" passed after 0.044 seconds.
✔ Suite ReaderPersistenceAddedTest passed after 0.044 seconds.
✔ Test "clear item wins when it lands during session merge" passed after 0.042 seconds.
✔ Suite RoomReaderSessionStoreTest passed after 0.044 seconds.
✔ Test run with 134 tests in 18 suites passed after 0.045 seconds.
```

`git diff --check` exited 0 with no output. A read-only Python comparison of the Kotlin constructor,
Swift fields, initializer, equality and Swift test declarations printed

```text
51 state fields in Kotlin order, initialized and compared
31 slice tests, 20 added
```

## 6. Suggested port-plan update

Record line 30 as implemented and ready for review. Include `AppConnectionState.kt` in the
post-refactor scope and the four dependency additions above. The public snapshot is ready for
line 38. Line 34 retains the notice controller and pending-sync construction and updates.
Record 11 ported tests (2 scoped subsets), 20 added and 134 AppCore tests passing on macOS.
Leave device parity unchecked.
