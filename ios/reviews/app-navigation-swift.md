# Slice 32 — navigation, preferences and tag sorting

The coordination code is in `AppCore`. All six Kotlin tests in the three dedicated files were ported. The final offline filters passed 214 AppCore tests and 366 FeatureLibrary tests. CoreCommon passed 14 of 15, including the new batch-apply test. Its existing synchronous commit assertion hit the documented sandbox restriction.

## 1. Files and ownership

Paths below are relative to `ios/YabaiKit/` unless stated otherwise.

- Created ten files in `Sources/AppCore/`. The nine Kotlin files in the table each have a same-stem Swift file. `AppComicPreferenceObservation.swift` shares the two controllers’ identical observation mechanics.
- Changed `Package.swift` only to add `AppCore → FeatureNavigation` (navigation state, coordinator and connected servers) and `AppCore → FeatureReaderPreferences` (both preference stores, normalizers, resolvers and plans). No new target, package or feature-to-feature edge.
- Changed `Sources/CoreCommon/StartupPreferences.swift`. A public `StartupPreferences.apply(_:)` requirement and default forwarding to `commit` keep existing conformers working. `UserDefaultsStartupPreferences.apply(_:)` uses the same locked, ordered, key-by-key write as `commit`, without forcing a synchronous flush. Previously only single strings supported apply. The existing commit result still comes from `synchronize()`.
- Changed `Sources/FeatureLibrary/tags/LibraryTagSortingContext.swift` and `Sources/FeatureLibrary/LibraryBookPage.swift`. The already-public `onSort` closure and initializer parameter now carry `@MainActor`. The book page forwards from its main-actor sheet callback. This lets the owner publish an edit synchronously without an extra task or an unsafe actor assertion.
- Created `Tests/AppCoreTests/AppActiveRouteStoreTest.swift`, `AppComicReaderModeControllerTest.swift`, `AppComicReadingDirectionControllerTest.swift`, `AppComicPreferenceTestSupport.swift`, `AppComicPreferenceAddedTest.swift`, `AppNavigationSettingsAddedTest.swift` and `AppLibraryTagsAddedTest.swift`. Updated `Tests/AppCoreTests/AppConnectionStateTest.swift` and `Tests/CoreCommonTests/LibraryPreferencesAdditionsTest.swift`.
- Created `ios/reviews/app-navigation-swift.md`. No changes outside `ios/`, app-shell or signing changes, iOS-only APIs, screens or design-system changes.

## 2. Kotlin declarations and public surface

All Kotlin paths are in `app/src/main/java/com/example/unifiedreader/`. Each row uses the same Swift file stem unless another file is named. Public entries include their constructors where applicable. No existing internal feature member needed promotion.

| Kotlin file | Declarations | Swift destination and visibility |
|---|---|---|
| AppActiveRouteStore | `AppActiveRouteSnapshot`, `topLevel`, `selectedSource`, `selectedSeriesKeys`, `readerItemId`, `readerFormat`, `readerFallbackItem` | Public Hashable, Sendable struct, public initializer and fields. Literal UTF-16 equality for IDs and series values. Swift value copies replace generated data-class copies. |
| AppActiveRouteStore | `AppActiveRouteStore.restore`, `save`, `SharedPreferencesAppActiveRouteStore` constructor and overrides | Public Sendable protocol and final implementation with `init(preferences:)`, `restore()`, `save(snapshot:)`. |
| AppActiveRouteStore | `preferences`, `lock`, `latestSnapshot`, `loadSnapshot`, `writeSnapshot` | Private injected `StartupPreferences`, `Mutex<AppActiveRouteSnapshot?>`, static loader and instance writer. The write and cache replacement share one lock. |
| AppActiveRouteStore | `SharedPreferences.enumValueOrNull`, `String.enumValueOrNull`, `SharedPreferences.Editor.putNullableString` | Private `enumValueOrNull` on the optional raw string, local `putNullableString` appending puts or removals. |
| AppActiveRouteStore | `ReadableItem.toPersistedJson`, `String?.toReadableItemOrNull`, `JSONObject.toReadableItemOrNull`, `FormatType.defaultReadableItemKind` | File-private encoder, optional `flatMap` and private decoder using Foundation JSONSerialization. `ReadableItem.init` already defaults unknown or missing kind from format. |
| AppActiveRouteStore | `BookMetadata.toJson`, `ComicMetadata.toJson`, `JSONObject.toBookMetadata`, `JSONObject.toComicMetadata` | File-private encoders and private dictionary decoders retaining the exact route fields. |
| AppActiveRouteStore | `JSONObject.putNullable`, `optNullableString`, `optNullableInt`, `optNullableLong`, `optStringList`, `List<String>.toJsonArray` | `nullable` with NSNull, `string`, `int`, `long`, `strings`, shared `number` and `jsonString`, native arrays. Nonblank strings keep surrounding whitespace. |
| AppActiveRouteStore | `APP_ACTIVE_ROUTE_PREFERENCES_NAME`, `KEY_HAS_SNAPSHOT`, `KEY_TOP_LEVEL`, `KEY_SELECTED_SOURCE`, `KEY_READER_ITEM_ID`, `KEY_READER_FORMAT`, `KEY_READER_FALLBACK_ITEM` | Default suite `unified_reader_active_route`, keys `has_snapshot`, `top_level`, `selected_source`, `reader_item_id`, `reader_format`, `reader_fallback_item`. |
| AppActiveRouteStore | `KEY_SELECTED_KAVITA_SERIES_KEY` | Private `seriesKey(_:)` derives one key per source. See §4. |
| AppActiveRouteStore | `KEY_KAVITA_LIBRARY_SECTION`, `KEY_SELECTED_STUMP_SERIES_KEY`, `KEY_SELECTED_KAVITA_READING_LIST_ID`, `KEY_SELECTED_KAVITA_COLLECTION_ID` | Android-only cleanup omitted by decision. |
| AppActiveRouteStateBridge | `AppUiState.toActiveRouteSnapshot`, `withActiveRouteSnapshot`, `retainedSeriesKeys`, `AppUiState.itemById` | First three internal declarations become public. `itemById` stays private. A catalog match takes precedence over the fallback. Only a format match reopens the reader. |
| AppComicReaderModeController | `AppComicReaderModeController`, `preferencesStore`, `readerSessionStore`, `readableItemRepository`, `observePreferences`, `onLibraryModeSelected`, `onSeriesModeSelected`, `effectiveSeriesMode` | Public final Sendable controller, public initializer and four public methods. Three private dependencies. Uses FeatureReaderPreferences policy and FeatureReaderComics session codec and key. |
| AppComicReadingDirectionController | `AppComicReadingDirectionController`, `preferencesStore`, `readerSessionStore`, `readableItemRepository`, `observePreferences`, `onLibraryDirectionSelected`, `onSeriesDirectionSelected`, `effectiveSeriesDirection` | Same visibility and ownership, using the direction policy, codec and key. |
| Both comic controllers | Two private `Map.mapNotNullValues` functions, supervisor and three-flow `combine` blocks | Internal `ModelStringMap.comicOverrides` and `observeComicPreferences` in `AppComicPreferenceObservation.swift`, private `ComicInputs` actor. One child publishes preferences, another combines preferences, catalog and sessions. All three must emit before reconciliation. Newer complete inputs replace pending ones while applying a plan. Series writes precede item writes. A failed collector ends independently. Cancelling the caller drains both children. |
| AppNavigationController | `AppNavigationController`, `sourceNavigationStateCoordinator`, `initialState`, `moveSource`, `reorderSources`, `recordConnectedSources` | Public main-actor controller and methods. Private `coordinator` and shared `apply`. Selection changes publish immediately, then persist on caller scope. Connected sources persist synchronously on change. |
| AppNavigationStateBridge | `AppUiState.toSourceNavigationState`, `withSourceNavigationState`, `serverSessions`, `navigationConnectedServers` | All four internal declarations become public. Ordered map retains nil for unknown sessions. FeatureNavigation computes the fallback set. |
| AppSettingsController | `AppSettingsController`, `settingsStateCoordinator`, `restoreState`, `onThemeModeSelected` | Public main-actor controller and methods, private `coordinator`. Same immediate state and caller-scoped persistence split. |
| AppSettingsStateBridge | `AppUiState.toSettingsState`, `withSettingsState` | Both internal declarations become public. Only the theme changes. |
| AppLibraryTags | `AppLibraryTagsModule`, `provideLibraryTagChoiceStore` | Line 45 constructs `DatabaseLibraryTagChoiceStore` with the tag DAO. No Hilt module in Swift. |
| AppLibraryTags | `AppLibraryTagsViewModel`, `store`, `shown`, `sortings`, `init` collector, `sort` | Public `@MainActor @Observable` owner with `init(store:scope:)`, private store and caller scope, public read-only optional `sortings`, public `observeSortings() async throws` and `sort(source:changes:)`. The observable property replaces `shown`. |
| AppLibraryTags | `rememberLibraryTagSortingContext` | Public main-actor function. Returns `.Empty` without an owner. Rebuilding the context supplies the current callbacks and sorting snapshot. |
| AppLibraryTags | `rememberSettingsTagsPage`, `DefaultTagsSummary` | Public `@concurrent settingsTagsSummary(context:) async` calls `libraryTagsSummary` off the main actor, with “Where Filters shows each tag” while loading. Page assembly and the source callback stay for lines 60 and 46. |

## 3. Tests

Six dedicated Android tests, six ports, zero skipped. There are no Kotlin fixtures for these Android files. The italicized suite suffix *AddedTest* distinguishes the new AppCore cases.

| Kotlin test | Adaptation |
|---|---|
| `kavitaSeriesSelectionRoundTripsUsingTheExistingPreferenceKey` | A fresh UUID UserDefaults suite per case replaces Robolectric context and `clearPreferences`. Inspect `selected_series_key_KAVITA` instead of `selected_kavita_series_key`, then reopen. |
| `routeWrittenBy0_48_0RestoresKavitaSelectionAndPreservesBlankValues` | Seed the iOS equivalent of the route, including the empty `selected_series_key_KAVITA` value. Check the other selected source, switch back and verify the blank key and snapshot on reopen. This tests the same values without introducing an Android migration. |
| `clearingTheKavitaSelectionRemovesItsPreferenceKey` | Check the iOS key is absent, reopen, save the empty map again and reopen again. The checked-out post-removal Kotlin tests have no remaining literal Stump assertion. No obsolete key was seeded or added to Swift. |
| `libraryReaderModeChangeClearsRedundantChildOverrides` | Same Tower of God library, series and item. Check vertical scroll, empty series map and empty-string session override. |
| `libraryDirectionChangeClearsRedundantChildOverrides` | Same Akira library, series and item. Check RTL, empty series map and empty-string session override. |
| `libraryDirectionChangeReconcilesHiddenItemOverrideAfterItemsHydrate` | Wait for the preference to reach app state, verify hidden RTL, emit Akira, then verify the cleared override. |

Comic tests use CurrentValueFlow doubles for catalog and preferences and the existing in-memory GRDB reader harness for sessions. Bounded waits on observable results replace `advanceUntilIdle`. Tests cancel and join observation and drain scoped writes.

`AppConnectionStateTest` has six Kotlin tests. Line 30 already ported tests 1–3 and the ordered-connection portions of 4–5. Test 4 now checks session key order and connected-server order. Current Kotlin test 5 contains only ordered connections and smart lists. Added explicit session keys, nil values and visible-server fallback checks there. The list remainder is recorded in §6.

Added 16 AppCore tests and one CoreCommon test.

- Eight route cases cover every field and both metadata objects, every grouping source plus a second map entry, optional key removal, invalid enums, JSON nulls and omitted fields, malformed fallback handling, numeric conversions, literal Unicode identity, skipped duplicate writes, cold and hydrated series, catalog precedence and rejected readers.
- Three comic cases exercise changes in all three observed inputs for both controllers, normalized series selection and inheritance, non-containers, missing keys, cancellation and continued state publication after a failed catalog collector.
- Three navigation and settings cases cover restore, move, reorder, connected-source recording, unknown versus known sessions, missing selections, theme and no-ops.
- Two tag cases cover nil before load, absent owner, optimistic and empty edits, storage before load, subsequent emissions, callbacks, default text and both count summaries.
- `LibraryPreferencesAdditionsTest.appliedStartupBatch` checks ordered edits, removal, unrelated values and visibility after reopening through the protocol.

## 4. Refactor, deviations and questions

The file set remains §25 and the non-view portion of §33. R replaced named selections with `ModelOrderedMap<SourceType, String>` and named connection fields with ordered connection lookup. Blank series values survive. Only the selected source’s series can remain on restore, and a missing series is dropped only after its catalog hydrates. The old step 4 persistence list predates Stump removal. Current Android reads only the remaining grouping server’s legacy key and clears the obsolete one.

The two agreed iOS differences are as follows.

1. Store `selected_series_key_<SourceType.rawValue>` for every mapped source, for example `selected_series_key_KAVITA`. Remove an absent source’s iOS key and preserve an empty string.
2. Omit cleanup of `kavita_library_section`, `selected_stump_series_key`, `selected_kavita_reading_list_id` and `selected_kavita_collection_id`. No iOS install wrote them. No server name or removed-source path was added to AppCore.

The fallback uses the Android JSON schema, including explicit nulls. JSON object order and escaping are serializer-dependent. Kotlin leaves out `publishedYear`, book `moods` and `shelves`, and comic `locations`. Swift preserves those omissions. No open behavior questions. No simulator or device check.

## 5. Commands and final output

All runs used the package’s existing offline cache. No full suite or fetch. The only warning came from the cached ZIPFoundation manifest’s deprecated watchOS v4 declaration. No changed target warned. `git diff --check` returned no output.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test finding4RotatedCropIntersectsMediaAndTruncatesShortEdge() passed after 0.152 seconds.
✔ Suite DownloadedPdfCoverRendererTest passed after 0.154 seconds.
✔ Test run with 214 tests in 33 suites passed after 0.154 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 2.248 seconds.
✔ Suite LibraryScreenTopContentTest passed after 2.250 seconds.
✔ Test run with 366 tests in 68 suites passed after 2.250 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✘ Suite LibraryPreferencesAdditionsTest failed after 0.128 seconds with 1 issue.
✘ Test run with 15 tests in 3 suites failed after 0.128 seconds with 1 issue.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The failing `startupBatch` assertion at `LibraryPreferencesAdditionsTest.swift:86` checks the synchronous `commit` return. In this sandbox `UserDefaults.synchronize()` returns false as documented in `AGENTS.md`. The new apply test passed. The execution service rejected the outside-sandbox rerun with “approval request failed”. Outside-sandbox verification remains with the reviewing session.

## 6. Suggested port-plan entry and handoff

Mark line 32 implemented pending review. AppCore coordinates active routes, navigation, settings, comic preference reconciliation and observable tag sorting. Add the two dependency edges and two persistence decisions from §4. No design-system update is needed.

| Line | Remaining work |
|---|---|
| 37 | `smartListSources` in connection tests 4 and 5, `connectedListServers` in test 4 and all of test 6 (`newListServers`). |
| 38 | State owner calls the route, navigation and settings bridges, records known connections, drives selections and runs both `observePreferences(updateState:)` methods with its lifetime. |
| 45 | Construct the route singleton, stores, coordinators, scope and tag owner, including the DAO-backed choice store. Arrange caller-owned observation lifetimes. |
| 46 | Hook the owner and `observeSortings` into the host, rebuild the context on changes, supply current callbacks and connect the Settings page. |
| 60 | Settings hub and Tags page UI, initial summary, summary refresh for items or sorting changes, source selection and `LibraryTagsSettingsContent`. |
