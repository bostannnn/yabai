# Slice 39 · AppKavita part 1

2026-12-12 · Ready for review. The three requested offline filters passed. The new target has 75 passing tests, including all 62 Kotlin cases in scope.

## 1. Files changed

- `YabaiKit/Package.swift` adds the library product, target and test target. No other manifest changes.
- `YabaiKit/Sources/AppKavita/` contains the ten new files below. The target imports `CoreModel`, `CoreDatabase`, `DataKavita`, `DataRepository`, `FeatureReaderCore`, `FeatureReaderEPUB`, `AppCore` and `YabaiUI`.
- `YabaiKit/Tests/AppKavitaTests/` contains the six matching test files and `KavitaAdditionsTest.swift`. The tests directly depend on `AppKavita`, `CoreModel`, `CoreDatabase`, `DataKavita`, `DataRepository`, `FeatureReaderCore`, `FeatureSettings` and `AppCore`. Neither target needs `CoreCommon`.
- `reviews/app-kavita-1-swift.md` is this report. No changes to Android, other targets, signing, the plan, or the design system.

## 2. Source coverage

Kotlin paths start at `../source/kavita/src/main/java/com/example/unifiedreader/`. Swift paths start at `YabaiKit/Sources/AppKavita/`.

| Kotlin | Swift | Scope |
|---|---|---|
| `KavitaSessionContracts.kt` | [KavitaSessionContracts.swift](../YabaiKit/Sources/AppKavita/KavitaSessionContracts.swift) | Session value, literal equality and hashing, address copy and credential store protocol |
| `SharedPreferencesKavitaCredentialStore.kt` | [KeychainKavitaCredentialStore.swift](../YabaiKit/Sources/AppKavita/KeychainKavitaCredentialStore.swift) | Shared fields and api_key in one Keychain item |
| `KavitaSessionConversions.kt` | [KavitaSessionConversions.swift](../YabaiKit/Sources/AppKavita/KavitaSessionConversions.swift) | All fields of toStoredSession, moved forward from line 40 |
| `KavitaSessionSaving.kt` | [KavitaSessionSaving.swift](../YabaiKit/Sources/AppKavita/KavitaSessionSaving.swift) | saveRenewedTokens, renewedTokensSaver and saveAfterRun |
| `KavitaAuthHelpers.kt` | [KavitaAuthHelpers.swift](../YabaiKit/Sources/AppKavita/KavitaAuthHelpers.swift) | Run tokens, stored request runner and both conversions |
| `KavitaCatalogFetch.kt` | [KavitaCatalogFetch.swift](../YabaiKit/Sources/AppKavita/KavitaCatalogFetch.swift) | Full fetch, ordered delta, progress entries, v4 fingerprints and recent markers |
| `KavitaCatalogSyncService.kt` | [KavitaCatalogSyncService.swift](../YabaiKit/Sources/AppKavita/KavitaCatalogSyncService.swift) | Factory, syncer, service, requests, results, errors and progress delivery |
| `KavitaSeriesMetadataFetch.kt` | [KavitaSeriesMetadataFetch.swift](../YabaiKit/Sources/AppKavita/KavitaSeriesMetadataFetch.swift) | Metadata enrichment and bounded ordered fetch adapter |
| `KavitaSyncSteps.kt` | [KavitaSyncSteps.swift](../YabaiKit/Sources/AppKavita/KavitaSyncSteps.swift) | Step copy, Float fractions and existing YabaiUI.appCount |
| `KavitaProgressSyncSupport.kt` | [KavitaProgressSyncSupport.swift](../YabaiKit/Sources/AppKavita/KavitaProgressSyncSupport.swift) | All three functions and missing-item policy, moved forward from line 40 |
| `AppKavitaCoordinator.kt` line 315 | [KavitaSessionSaving.swift](../YabaiKit/Sources/AppKavita/KavitaSessionSaving.swift) | Only the KavitaSyncReady type alias over AppCore's typed Ready |

Line 40 retains the rest of `AppKavitaCoordinator`, `AppKavitaRemoteSource`, `KavitaProgressSyncService`, `KavitaContentRepository`, `KavitaPageSource`, `KavitaCoverAccess`, `KavitaCoverRepository`, `KavitaBookDescriptionSource`, `KavitaCollectionClientAdapter`, `KavitaReadingListClientAdapter`, `KavitaWantToReadAdapter`, `KavitaJournalSessionClientAdapter`, `KavitaSourceJournalPusher` and `KavitaRemoteSourceHealthCheck`. `KavitaSourceModule` is outside the brief. Concrete wiring belongs to the app.

### Partial coverage of [parity/data-sync.md](../parity/data-sync.md)

| Lines | Kavita coverage |
|---|---|
| 20–26, 28–48 | Address failover, renewal and retries, full replacement and delta writes, progress conflicts and compare-and-swap settlement, off-caller sync and ordered delivery |
| 52–59, 65–74 | Login, refresh and API-key fallback through DataKavita, early renewal, library, series, metadata, chapter, progress and journal calls |
| 83–91, 202, 309, 317–318 | Full and fast sync, v4 sync groups, stripped cover key in fingerprints, marker failures, read state, serial detail requests |
| 93–96, 98–100, 184, 313 | Server page conversion, EPUB chapter index, exact local position, reset, ID fallback and whole-catalog versus subset settlement. Line 97 stays with syncItem in line 40. |
| 285–289 | Kavita field mapping and secure-storage boundary |

The tests use fakes. Live HTTP, app wiring, automatic refresh scheduling, device storage and the stand-alone progress service remain outside this verification.

## 3. Tests

The Android module contains 100 tests. This slice ports 62, with 57 faithful and 5 adapted, zero skipped in scope. Line 40 retains `AppKavitaCoordinatorTest` (8), `KavitaCoverRepositoryTest` (3), `KavitaPageSourceTest` (27) and their `KavitaTestSupport.kt`. There are no Kotlin fixtures for this Android module.

| Matching Kotlin and Swift file stem | Kotlin | Faithful | Adapted | Added |
|---|---:|---:|---:|---:|
| KavitaCatalogSyncServiceTest | 32 | 31 | 1 | 3 |
| KavitaAuthHelpersTest | 4 | 4 | 0 | 0 |
| KavitaCredentialStoreTest | 2 | 0 | 2 | 0 |
| KavitaSyncStepsTest | 3 | 3 | 0 | 0 |
| KavitaProgressSyncSupportTest | 13 | 11 | 2 | 0 |
| KavitaEpubProgressTest | 8 | 8 | 0 | 0 |
| KavitaAdditionsTest | 0 | 0 | 0 | 10 |
| **Total** | **62** | **57** | **5** | **13** |

- The caller-thread case uses MainActor isolation and the fake's main-thread observations in place of JVM thread names. It checks ordered endpoints before return.
- Both credential cases use in-memory SessionSecureStorage. They inspect JSON, omitted refresh_token, reload, deletion and a missing access_token.
- The unreachable-address case uses URLError.cannotConnectToHost for java.net.ConnectException. CancellationError has no JVM message, so the cancellation case checks its type and the unchanged dirty, unfinished snapshot.
- The EPUB cases use the same serialized locators with the existing Swift codec. The JWT helper uses Foundation Base64 with URL-safe substitutions and no padding. Shared unused API stubs and the recording reader store serve multiple test files.

The 13 additions cover all session fields and Unicode identity, partial renewal, swapped and signed-out accounts, both save paths, all sessionToSave states, a two-request renewal race, bounded ordering, failure cancellation and joining, a byte-exact fingerprint, caller isolation on failure, backup retry through a wrapped marker error and password or missing credentials on connect.

<details>
<summary>All 62 test mappings and 13 Swift additions</summary>

Kotlin names are also the Swift Testing display names. Links point to the matching Swift functions. Kotlin test paths start at `../source/kavita/src/test/java/com/example/unifiedreader/`.

**KavitaAdditionsTest.swift**

- Added [`addedToStoredSessionMapsEveryFieldAndPreservesLiteralStrings`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L26)
- Added [`addedWithTokensRetainsMissingRefreshTokenAndApiKey`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L43)
- Added [`addedSaveRenewedTokensSkipsAnotherAccountAndSignedOutStore`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L49)
- Added [`addedSaveAfterRunPersistsPasswordSignInOnlyAtCompletion`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L60)
- Added [`addedSaveAfterRunUpdatesNameAndAddressesWithoutRevertingStoredTokens`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L74)
- Added [`addedSessionToSaveForLoginRenewalAndUnchangedRun`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L92)
- Added [`addedTwoConcurrentRejectedRequestsRenewOnce`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L107)
- Added [`addedBoundedRequestsPreserveInputOrderAcrossOutOfOrderCompletions`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L133)
- Added [`addedBoundedRequestsCancelAndJoinSiblingsOnFailure`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L158)
- Added [`addedV4FingerprintPreservesSeparatorsOrderAndLiteralMarkerIdentity`](../YabaiKit/Tests/AppKavitaTests/KavitaAdditionsTest.swift#L180)

**KavitaAuthHelpersTest.kt → KavitaAuthHelpersTest.swift**

- stored session request runner retries with refreshed api key → [`storedSessionRequestRunnerRetriesWithRefreshedApiKey`](../YabaiKit/Tests/AppKavitaTests/KavitaAuthHelpersTest.swift#L12)
- stored session runner signs in with the api key when the refresh token is turned down → [`storedSessionRunnerSignsInWithTheApiKeyWhenTheRefreshTokenIsTurnedDown`](../YabaiKit/Tests/AppKavitaTests/KavitaAuthHelpersTest.swift#L38)
- stored session runner renews a token past half its life before the request → [`storedSessionRunnerRenewsATokenPastHalfItsLifeBeforeTheRequest`](../YabaiKit/Tests/AppKavitaTests/KavitaAuthHelpersTest.swift#L56)
- early renewal that fails keeps the token and waits before trying again → [`earlyRenewalThatFailsKeepsTheTokenAndWaitsBeforeTryingAgain`](../YabaiKit/Tests/AppKavitaTests/KavitaAuthHelpersTest.swift#L74)

**KavitaCatalogSyncServiceTest.kt → KavitaCatalogSyncServiceTest.swift**

- sync reuses saved api key for kavita covers → [`syncReusesSavedApiKeyForKavitaCovers`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L14)
- sync emits determinate kavita progress updates → [`syncEmitsDeterminateKavitaProgressUpdates`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L44)
- sync works off the caller's thread and reports each step on it → [`syncWorksOffTheCallersThreadAndReportsEachStepOnIt`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L84)
- fast sync with nothing changed goes from checking straight to saving → [`fastSyncWithNothingChangedGoesFromCheckingStraightToSaving`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L108)
- sync fetches kavita series details serially → [`syncFetchesKavitaSeriesDetailsSerially`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L134)
- sync skips unsupported kavita formats → [`syncSkipsUnsupportedKavitaFormats`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L162)
- sync reports kavita journal push failures → [`syncReportsKavitaJournalPushFailures`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L194)
- sync retries with refreshed api key after token refresh → [`syncRetriesWithRefreshedApiKeyAfterTokenRefresh`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L225)
- sync refreshes saved token when journal pull is unauthorized → [`syncRefreshesSavedTokenWhenJournalPullIsUnauthorized`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L261)
- sync renews a turned-down request without starting over and reports the new pair at once → [`syncRenewsATurnedDownRequestWithoutStartingOverAndReportsTheNewPairAtOnce`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L301)
- sync that fails after a renewal has already reported the new pair → [`syncThatFailsAfterARenewalHasAlreadyReportedTheNewPair`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L328)
- sync renews a saved token past half its life before the first request → [`syncRenewsASavedTokenPastHalfItsLifeBeforeTheFirstRequest`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L357)
- sync maps Kavita zero rating to unrated journal entry → [`syncMapsKavitaZeroRatingToUnratedJournalEntry`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L382)
- sync refetches unchanged kavita series details → [`syncRefetchesUnchangedKavitaSeriesDetails`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L422)
- fast sync skips unchanged kavita series details after full sync → [`fastSyncSkipsUnchangedKavitaSeriesDetailsAfterFullSync`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L460)
- fast sync reads a series again when its genres or tags change on the server → [`fastSyncReadsASeriesAgainWhenItsGenresOrTagsChangeOnTheServer`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L501)
- fast sync refetches changed kavita series and removes stale chapters → [`fastSyncRefetchesChangedKavitaSeriesAndRemovesStaleChapters`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L549)
- fast sync refetches recently updated kavita series → [`fastSyncRefetchesRecentlyUpdatedKavitaSeries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L588)
- fast sync does not repeatedly refetch stable kavita recent updates → [`fastSyncDoesNotRepeatedlyRefetchStableKavitaRecentUpdates`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L636)
- fast sync only refetches summary changes when kavita recent feed is stable → [`fastSyncOnlyRefetchesSummaryChangesWhenKavitaRecentFeedIsStable`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L700)
- fast sync removes missing kavita series → [`fastSyncRemovesMissingKavitaSeries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L768)
- fast sync pulls kavita journal for unchanged entries → [`fastSyncPullsKavitaJournalForUnchangedEntries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L808)
- fast sync skips kavita journal pull by default → [`fastSyncSkipsKavitaJournalPullByDefault`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L860)
- fast sync pulls kavita progress for unchanged entries → [`fastSyncPullsKavitaProgressForUnchangedEntries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L911)
- fast sync refetches kavita series read since the last sync and pulls their progress → [`fastSyncRefetchesKavitaSeriesReadSinceTheLastSyncAndPullsTheirProgress`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L965)
- fast sync skips unchanged progress pull by default → [`fastSyncSkipsUnchangedProgressPullByDefault`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1028)
- fast sync leaves catalog unchanged when unchanged progress pull fails → [`fastSyncLeavesCatalogUnchangedWhenUnchangedProgressPullFails`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1077)
- fast sync keeps progress journal events for unchanged entries → [`fastSyncKeepsProgressJournalEventsForUnchangedEntries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1135)
- fast sync fails when kavita recent update markers are unavailable → [`fastSyncFailsWhenKavitaRecentUpdateMarkersAreUnavailable`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1186)
- sync does not require kavita recent update markers → [`syncDoesNotRequireKavitaRecentUpdateMarkers`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1234)
- sync refetches changed kavita series → [`syncRefetchesChangedKavitaSeries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1266)
- sync removes missing kavita series → [`syncRemovesMissingKavitaSeries`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1304)
- Added [`addedFastSyncDrainsProgressOnCallerBeforeThrowing`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1722)
- Added [`addedFastSyncRetriesWrappedMarkerTransportFailureOnBackup`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1745)
- Added [`addedConnectUsesPasswordOrRejectsMissingCredentials`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1761)

**KavitaCredentialStoreTest.kt → KavitaCredentialStoreTest.swift**

- store saves and reloads the API key with the shared fields → [`storeSavesAndReloadsTheAPIKeyWithTheSharedFields`](../YabaiKit/Tests/AppKavitaTests/KavitaCredentialStoreTest.swift#L20)
- a saved sign-in without its access token reads as none → [`aSavedSignInWithoutItsAccessTokenReadsAsNone`](../YabaiKit/Tests/AppKavitaTests/KavitaCredentialStoreTest.swift#L40)

**KavitaEpubProgressTest.kt → KavitaEpubProgressTest.swift**

- epub push sends the saved chapter index instead of the readium position → [`epubPushSendsTheSavedChapterIndexInsteadOfTheReadiumPosition`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L9)
- older epub saves estimate the chapter from the book percent → [`olderEpubSavesEstimateTheChapterFromTheBookPercent`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L22)
- a chapter position pulled from Kavita is pushed back unchanged → [`aChapterPositionPulledFromKavitaIsPushedBackUnchanged`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L35)
- comic push keeps the page index → [`comicPushKeepsThePageIndex`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L47)
- remote position in the local chapter keeps the exact local spot → [`remotePositionInTheLocalChapterKeepsTheExactLocalSpot`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L62)
- remote unread keeps a local position only in the first chapter → [`remoteUnreadKeepsALocalPositionOnlyInTheFirstChapter`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L73)
- comics and older epub saves never override remote progress → [`comicsAndOlderEpubSavesNeverOverrideRemoteProgress`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L79)
- remote unread keeps a comic open on its first page → [`remoteUnreadKeepsAComicOpenOnItsFirstPage`](../YabaiKit/Tests/AppKavitaTests/KavitaEpubProgressTest.swift#L94)

**KavitaProgressSyncSupportTest.kt → KavitaProgressSyncSupportTest.swift**

- explicit unread reset uploads page zero and clears local progress → [`explicitUnreadResetUploadsPageZeroAndClearsLocalProgress`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L13)
- unbuildable Kavita progress update stays dirty for retry → [`unbuildableKavitaProgressUpdateStaysDirtyForRetry`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L56)
- newer local progress is not overwritten after Kavita upload completes → [`newerLocalProgressIsNotOverwrittenAfterKavitaUploadCompletes`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L102)
- failed Kavita upload marks progress failed for retry → [`failedKavitaUploadMarksProgressFailedForRetry`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L154)
- an unreachable server address hands the push to the backup address → [`anUnreachableServerAddressHandsThePushToTheBackupAddress`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L195)
- missing Kavita catalog item marks dirty progress clean without upload → [`missingKavitaCatalogItemMarksDirtyProgressCleanWithoutUpload`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L242)
- pending flush leaves Kavita progress outside its batch dirty → [`pendingFlushLeavesKavitaProgressOutsideItsBatchDirty`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L284)
- other sources' pending progress is left for their own sync → [`otherSourcesPendingProgressIsLeftForTheirOwnSync`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L350)
- Kavita upload uses catalog ids without fetching chapter info → [`KavitaUploadUsesCatalogIdsWithoutFetchingChapterInfo`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L406)
- a server copy read later on another device is kept instead of the queued save → [`aServerCopyReadLaterOnAnotherDeviceIsKeptInsteadOfTheQueuedSave`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L457)
- the server copy of this device's last push does not beat its next save → [`theServerCopyOfThisDevicesLastPushDoesNotBeatItsNextSave`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L491)
- finished Kavita upload fetches chapter info when catalog page count is unknown → [`finishedKavitaUploadFetchesChapterInfoWhenCatalogPageCountIsUnknown`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L524)
- cancelled Kavita upload rethrows without marking progress failed → [`cancelledKavitaUploadRethrowsWithoutMarkingProgressFailed`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L567)

**KavitaSyncStepsTest.kt → KavitaSyncStepsTest.swift**

- book details fill the bar up to the save → [`bookDetailsFillTheBarUpToTheSave`](../YabaiKit/Tests/AppKavitaTests/KavitaSyncStepsTest.swift#L10)
- steps after the save each move the bar on → [`stepsAfterTheSaveEachMoveTheBarOn`](../YabaiKit/Tests/AppKavitaTests/KavitaSyncStepsTest.swift#L21)
- saving the stored session again keeps a failed sync's error → [`savingTheStoredSessionAgainKeepsAFailedSyncsError`](../YabaiKit/Tests/AppKavitaTests/KavitaSyncStepsTest.swift#L32)

</details>

## 4. Differences and questions

No known difference in catalog, progress or auth outputs for the ported cases. The platform and implementation choices are as follows.

- The public store wraps KeychainCredentialStore with account `unified_reader_kavita_credentials` and source name `Kavita`. Keychain security replaces SharedPreferences and field encryption. The app supplies storage.
- The closure-backed factory is `ClosureKavitaApiFactory`. Protocol overloads forward omitted callbacks. Swift value types use literal string comparisons, ordered collections and the shared repository result for error identity. Swift value errors have occurrence identity across result copies.
- The sync methods keep caller isolation with `nonisolated(nonsending)`. An `@concurrent` structured child replaces workDispatcher. It finishes an unbounded AsyncStream in defer. The caller drains it before reading the result or error. Both syncs share the same opening sequence.
- AsyncMutex serializes renewal across suspension. Mutex protects token snapshots. Atomic counters and a synchronous critical section serialize progress reports. The public `fetchSeriesEntriesWithProgress` runs the ordered throwing task group for details (1), progress (6) and metadata (6). The latter two return one element per request. No lower-target implementation was copied.
- Cancellation is rethrown, including task cancellation reported by URLSession on fallback paths. The recent-update error exposes its cause through NSUnderlyingErrorKey for address failover. No iOS-only APIs were introduced.

### Questions

- Kotlin selects password login using a nonblank check, while the saving helpers check only for null. A blank non-null password with a saved token can therefore take different paths. Preserved.
- Immediate renewal skips a signed-out or swapped account. The shared final persistence helper can still restore the fallback if the current account disappeared or changed. Preserved. Should completion also guard against this?
- The Kotlin “skips unsupported kavita formats” case supplies a PDF series with no detail entries. Both versions get zero items from that fake. This case alone establishes no PDF filtering rule.

## 5. Verification

The following commands ran from `ios/` with the cached dependencies. Each exited 0. Final output lines follow.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests
✔ Test "sync fetches kavita series details serially" passed after 0.040 seconds.
✔ Suite KavitaCatalogSyncServiceTest passed after 0.040 seconds.
✔ Test run with 75 tests in 7 suites passed after 0.040 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "Added: startup seeding deduplicates IDs and uses 900-bind chunks" passed after 0.042 seconds.
✔ Suite ReaderPersistenceAddedTest passed after 0.043 seconds.
✔ Test run with 134 tests in 18 suites passed after 0.043 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.580 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.585 seconds.
✔ Test run with 155 tests in 25 suites passed after 0.586 seconds.
```

The DataRepository summary includes one opt-in skip, `realKeychainRoundTripIsolationAndAccessibility`, gated by `YABAI_KEYCHAIN_TESTS=1`. Its log lists 154 passing cases. AppKavita and AppKavitaTests emitted no warnings. The cached ZIPFoundation manifest warns about its watchOS minimum. The initial cold build also showed existing DataGrimmoryTests warnings. No full-suite or simulator run.

I used `xcrun swift-format format -i` on new Swift files, compared the Kotlin and Swift test names in order with Python, and ran `git diff --check` (no output). The first complete test compile needed two fake argument orders corrected. All final runs above include the corrections.

## 6. Proposed IOS_PORT_PLAN.md update

Mark line 39 implemented and ready for review on 2026-12-12. AppKavita part 1 includes session storage and renewal, connect, full and fast catalog sync, metadata, progress steps and Kavita progress support. Record the 62 ports, 13 additions and three green filters. Move KavitaSessionConversions, KavitaProgressSyncSupport and the KavitaSyncReady alias out of line 40. Record the dependency on the existing FeatureReaderEPUB codec and YabaiUI.appCount. Leave the coordinator, remaining source integrations and 38 tests for line 40. The reviewer owns plan edits and the full suite.

## Fix round 1

2026-12-12 · The AppKavita tests reproduced all three findings before the fix. Each fake throws `URLError(.cancelled)` from the selected call while the caller remains active. All six new AppKavita tests failed on the original code, including the additional journal push check.

### Changes by finding

Paths below are relative to `YabaiKit/Sources/`.

- **Shared cause.** [CoreModel/SuspendCatching.swift](../YabaiKit/Sources/CoreModel/SuspendCatching.swift#L5) lines 5–7 and 10–19 add public `isCancellation` and use it in `runSuspendCatching`. Every caller now gets a thrown `CancellationError` for both Swift task cancellation and URL request cancellation. Other errors still produce `.failure`.
- **1. Catalog writes and early renewal.** The existing call at `AppKavita/KavitaSeriesMetadataFetch.swift:21` now exits before metadata fallback, details or writes in both modes. [AppKavita/KavitaAuthHelpers.swift](../YabaiKit/Sources/AppKavita/KavitaAuthHelpers.swift#L55) lines 55–59 stop sync on a cancelled early renewal before the library request. [DataRepository/RemoteAccessSessionSupport.swift](../YabaiKit/Sources/DataRepository/RemoteAccessSessionSupport.swift#L34) lines 34–38 and 55–59 check cancellation before unauthorized recovery or fallback to the saved token.
- **2. Progress retry state.** The shared fix propagates cancellation from `AppKavita/KavitaProgressSyncSupport.swift:41` through `AppCore/ProgressPushPlan.swift:31` before the failure handler at lines 37–44. The pending flush test verifies the entire snapshot stays unchanged and `DIRTY`. Both files remain unchanged.
- **3. Journal and recent updates.** In [AppKavita/KavitaCatalogSyncService.swift](../YabaiKit/Sources/AppKavita/KavitaCatalogSyncService.swift#L292), the existing calls at lines 309 and 323 now stop journal pull before the upload step and propagate fast-sync cancellation before the marker error can be constructed. Lines 292–301 also normalize journal push cancellation. DataKavita passes the original URL error through on that path.

### Added tests

All ten Swift tests have the `fixRound1` prefix. Paths are relative to `YabaiKit/Tests/`.

| File | Line | Test |
|---|---:|---|
| [`CoreModelTests/SwiftParityTests.swift`](../YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift#L406) | 406 | `fixRound1SuspendCatchingRethrowsCancelledURLRequest` |
| [`CoreModelTests/SwiftParityTests.swift`](../YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift#L413) | 413 | `fixRound1SuspendCatchingReturnsTimeoutAsFailure` |
| [`AppKavitaTests/KavitaCatalogSyncServiceTest.swift`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1808) | 1808 | `fixRound1CancelledMetadataStopsBeforeCatalogWrite` |
| [`AppKavitaTests/KavitaCatalogSyncServiceTest.swift`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1819) | 1819 | `fixRound1CancelledEarlyRenewalStopsBeforeLibraries` |
| [`AppKavitaTests/KavitaCatalogSyncServiceTest.swift`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1830) | 1830 | `fixRound1CancelledRecentUpdatesPropagateWithoutMarkerError` |
| [`AppKavitaTests/KavitaCatalogSyncServiceTest.swift`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1839) | 1839 | `fixRound1CancelledJournalPullStopsBeforeUpload` |
| [`AppKavitaTests/KavitaCatalogSyncServiceTest.swift`](../YabaiKit/Tests/AppKavitaTests/KavitaCatalogSyncServiceTest.swift#L1852) | 1852 | `fixRound1CancelledJournalPushPropagatesCancellation` |
| [`AppKavitaTests/KavitaProgressSyncSupportTest.swift`](../YabaiKit/Tests/AppKavitaTests/KavitaProgressSyncSupportTest.swift#L611) | 611 | `fixRound1CancelledProgressUploadKeepsPendingSnapshotDirty` |
| [`DataRepositoryTests/RemoteAccessSessionSupportTest.swift`](../YabaiKit/Tests/DataRepositoryTests/RemoteAccessSessionSupportTest.swift#L155) | 155 | `fixRound1CancelledEarlyRenewalSkipsRequestBlock` |
| [`DataRepositoryTests/RemoteAccessSessionSupportTest.swift`](../YabaiKit/Tests/DataRepositoryTests/RemoteAccessSessionSupportTest.swift#L170) | 170 | `fixRound1CancelledRequestSkipsUnauthorizedRecovery` |

The metadata, early renewal and journal pull tests each run in both full and fast sync. The catalog fake selects the cancelled request and the writer counts both replacements and deltas. The progress fake uses its existing upload error injection. The journal push and unauthorized recovery checks cover the two additional cancellation paths in the brief.

### Verification

All six filters exited 0 with 742 passes and three existing skips. CoreModel skips two Kotlin source scanner tests and DataRepository skips the opt-in device Keychain test. No new warnings. The rebuild repeated the ZIPFoundation watchOS minimum warning and existing unnecessary `await` or `try` warnings in `GrimmoryJournalSyncSupportTest.swift:518` and `GrimmoryMagicShelfRulesTest.swift:102,129`. No full suite, simulator or live server run.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests
✔ Test "sync fetches kavita series details serially" passed after 0.041 seconds.
✔ Suite KavitaCatalogSyncServiceTest passed after 0.044 seconds.
✔ Test run with 81 tests in 7 suites passed after 0.044 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreModelTests
✔ Test kotlinFixtures() passed after 5.285 seconds.
✔ Suite JournalModelsFixtureTest passed after 5.682 seconds.
✔ Test run with 174 tests in 57 suites passed after 5.683 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.252 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.256 seconds.
✔ Test run with 157 tests in 25 suites passed after 0.256 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "Added: startup seeding deduplicates IDs and uses 900-bind chunks" passed after 0.045 seconds.
✔ Suite ReaderPersistenceAddedTest passed after 0.046 seconds.
✔ Test run with 134 tests in 18 suites passed after 0.046 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataKavitaTests
✔ Test tricklingBodyExceedsOverallDeadline(call:) with 5 test cases passed after 1.226 seconds.
✔ Suite KavitaTransportRegressionTests passed after 1.228 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.228 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataGrimmoryTests
✔ Test sessionPaginationStopsOnRepeatedPagesAndHonorsBothBounds() passed after 0.293 seconds.
✔ Suite GrimmoryPlatformTests passed after 0.294 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.295 seconds.
```

### Plan handoff

Record slice 39 as fixed and ready for re-review. The scope remains 62 of 100 Kotlin tests ported, none skipped in scope, with the other 38 reserved for line 40. AppKavita now has 19 Swift additions and 81 tests total. Four more regressions cover the shared helpers. No new Kotlin behavior differences, questions or iOS-only APIs. The reviewer owns the plan edit and full-suite run.
